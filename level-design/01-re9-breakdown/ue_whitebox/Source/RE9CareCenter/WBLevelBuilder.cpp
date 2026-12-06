#include "WBLevelBuilder.h"

#include "ProceduralMeshComponent.h"
#include "Components/TextRenderComponent.h"
#include "Components/PointLightComponent.h"
#include "Materials/MaterialInterface.h"
#include "Materials/MaterialInstanceDynamic.h"
#include "Engine/CollisionProfile.h"
#include "Misc/FileHelper.h"
#include "Misc/Paths.h"
#include "Dom/JsonObject.h"
#include "Serialization/JsonReader.h"
#include "Serialization/JsonSerializer.h"

DEFINE_LOG_CATEGORY_STATIC(LogRE9Whitebox, Log, All);

// ---------------------------------------------------------------------------------------------
// Coordinates: data is in metres on a 2D plan (x, z) like the Unity version (Unity: X right, Z forward, Y up).
// UE (cm, Z up): X = x*100, Y = -z*100, Z = y*100. This is a pure rotation, so the plan is not mirrored
// and the UE top view looks exactly like the Unity top view / the SVG plans.
// ---------------------------------------------------------------------------------------------
namespace
{
	struct FMB
	{
		TArray<FVector> V;
		TArray<int32> T;
		TArray<FVector> N;
		TArray<FVector2D> UV;
		float ZBase = 0.f; // metres

		FVector P(const FVector2D& Q, float Y) const { return FVector(Q.X * 100.0, -Q.Y * 100.0, (ZBase + Y) * 100.0); }

		static FVector2D PlanarUV(const FVector& P, const FVector& Nrm)
		{
			const FVector A = Nrm.GetAbs();
			if (A.Z >= A.X && A.Z >= A.Y) return FVector2D(P.X, P.Y) / 100.0;
			if (A.X >= A.Y) return FVector2D(P.Y, -P.Z) / 100.0;
			return FVector2D(P.X, -P.Z) / 100.0;
		}

		// UE front face: Cross(v1-v0, v2-v0) points AWAY from the normal (same as UKismetProceduralMeshLibrary::GenerateBoxMesh).
		void Tri(FVector A, FVector B, FVector C, const FVector& Want)
		{
			const FVector Cr = FVector::CrossProduct(B - A, C - A);
			if (Cr.SizeSquared() < 1e-8) return;
			if (FVector::DotProduct(Cr, Want) > 0) Swap(B, C);
			const FVector Nn = Want.GetSafeNormal();
			const int32 I = V.Num();
			for (const FVector& Pt : { A, B, C }) { V.Add(Pt); N.Add(Nn); UV.Add(PlanarUV(Pt, Nn)); }
			T.Add(I); T.Add(I + 1); T.Add(I + 2);
		}
		void Quad(const FVector& A, const FVector& B, const FVector& C, const FVector& D, const FVector& Want)
		{
			Tri(A, B, C, Want); Tri(A, C, D, Want);
		}
		void Face(const FVector& A, const FVector& B, const FVector& C, const FVector& D, const FVector& Center)
		{
			FVector Nn = FVector::CrossProduct(B - A, D - A).GetSafeNormal();
			if (FVector::DotProduct(Nn, (A + B + C + D) * 0.25 - Center) < 0) Nn = -Nn;
			Quad(A, B, C, D, Nn);
		}
		// Box whose base is the plan segment a->b, thickness th (m), from y0 to y1 (m, relative to ZBase)
		void Box(const FVector2D& A, const FVector2D& B, float Th, float Y0, float Y1)
		{
			FVector2D D = B - A; const float L = D.Size(); if (L < 1e-4f || Y1 <= Y0) return; D /= L;
			const FVector2D Nn = FVector2D(-D.Y, D.X) * (Th * 0.5f);
			const FVector2D C0 = A - Nn, C1 = B - Nn, C2 = B + Nn, C3 = A + Nn;
			const FVector B0 = P(C0, Y0), B1 = P(C1, Y0), B2 = P(C2, Y0), B3 = P(C3, Y0);
			const FVector T0 = P(C0, Y1), T1 = P(C1, Y1), T2 = P(C2, Y1), T3 = P(C3, Y1);
			const FVector Ctr = (B0 + B2 + T0 + T2) * 0.25;
			Face(B0, B1, T1, T0, Ctr); Face(B1, B2, T2, T1, Ctr); Face(B2, B3, T3, T2, Ctr); Face(B3, B0, T0, T3, Ctr);
			Face(T0, T1, T2, T3, Ctr); Face(B0, B1, B2, B3, Ctr);
		}
	};

	FVector2D V2(const TSharedPtr<FJsonObject>& O, const FString& F)
	{
		const TArray<TSharedPtr<FJsonValue>>* A;
		if (O->TryGetArrayField(F, A) && A->Num() >= 2) return FVector2D((*A)[0]->AsNumber(), (*A)[1]->AsNumber());
		return FVector2D::ZeroVector;
	}
	TArray<double> Nums(const TSharedPtr<FJsonObject>& O, const FString& F)
	{
		TArray<double> R; const TArray<TSharedPtr<FJsonValue>>* A;
		if (O->TryGetArrayField(F, A)) for (const auto& X : *A) R.Add(X->AsNumber());
		return R;
	}
	FString Str(const TSharedPtr<FJsonObject>& O, const FString& F) { FString S; O->TryGetStringField(F, S); return S; }
	FLinearColor C(float R, float G, float B) { return FLinearColor(FColor(uint8(R * 255), uint8(G * 255), uint8(B * 255))); } // sRGB -> linear

	struct FFloorBuild
	{
		float Z = 0; // metres
		TMap<FName, FMB> Solid; // with collision
		TMap<FName, FMB> Decor; // no collision
		FMB& S(FName K) { FMB& M = Solid.FindOrAdd(K); M.ZBase = Z; return M; }
		FMB& D(FName K) { FMB& M = Decor.FindOrAdd(K); M.ZBase = Z; return M; }
	};

	const TMap<FString, FLinearColor>& LockColors()
	{
		static TMap<FString, FLinearColor> M = {
			{TEXT("oneway"), C(0.95f, 0.95f, 0.95f)}, {TEXT("quartz"), C(1.f, 0.78f, 0.1f)},
			{TEXT("keycard_west"), C(0.15f, 0.45f, 1.f)}, {TEXT("keycard_east"), C(1.f, 0.5f, 0.05f)},
			{TEXT("wrist1"), C(0.1f, 0.8f, 0.95f)}, {TEXT("wrist2"), C(0.4f, 0.85f, 0.2f)}, {TEXT("wrist3"), C(0.65f, 0.2f, 0.85f)},
			{TEXT("jointplug"), C(0.95f, 0.2f, 0.2f)}, {TEXT("key"), C(0.9f, 0.2f, 0.55f)},
			{TEXT("elevator"), C(0.5f, 0.3f, 0.9f)}, {TEXT("ladder"), C(0.5f, 0.3f, 0.9f)},
		};
		return M;
	}
}

AWBLevelBuilder::AWBLevelBuilder()
{
	PrimaryActorTick.bCanEverTick = false;
	Root = CreateDefaultSubobject<USceneComponent>(TEXT("Root"));
	RootComponent = Root;
	Root->SetMobility(EComponentMobility::Static);
	bRunConstructionScriptOnDrag = false;
}

void AWBLevelBuilder::OnConstruction(const FTransform& Transform)
{
	Super::OnConstruction(Transform);
	bInConstruction = true;
	Rebuild();
	bInConstruction = false;
}

void AWBLevelBuilder::BeginPlay()
{
	Super::BeginPlay();
	bool bHasGeo = false;
	for (const auto& G : Generated) if (IsValid(G) && G->IsA<UProceduralMeshComponent>()) { bHasGeo = true; break; }
	if (!bHasGeo) Rebuild();
}

template <class T> T* AWBLevelBuilder::NewComp(const FString& Name)
{
	const FName N = MakeUniqueObjectName(this, T::StaticClass(), FName(*Name));
	T* Comp = NewObject<T>(this, N);
	Comp->CreationMethod = bInConstruction ? EComponentCreationMethod::UserConstructionScript : EComponentCreationMethod::Instance;
	if (USceneComponent* SC = Cast<USceneComponent>(Comp)) SC->SetupAttachment(Root);
	Generated.Add(Comp);
	return Comp;
}

void AWBLevelBuilder::ClearGenerated()
{
	for (UActorComponent* G : Generated)
		if (IsValid(G)) G->DestroyComponent();
	Generated.Empty();
}

UMaterialInterface* AWBLevelBuilder::M(FName Key) const
{
	if (const TObjectPtr<UMaterialInterface>* F = Mats.Find(Key)) return *F;
	return nullptr;
}

UMaterialInterface* AWBLevelBuilder::GridMat(FName Key, const FLinearColor& Surface, const FLinearColor& Grid)
{
	UMaterialInterface* Parent = LoadObject<UMaterialInterface>(nullptr, TEXT("/Game/LevelPrototyping/Materials/MI_PrototypeGrid_Gray.MI_PrototypeGrid_Gray"));
	if (!Parent) return FlatMat(Key, Surface);
	UMaterialInstanceDynamic* MI = UMaterialInstanceDynamic::Create(Parent, this, MakeUniqueObjectName(this, UMaterialInstanceDynamic::StaticClass(), FName(*(TEXT("MID_") + Key.ToString()))));
	const FLinearColor Sub = FMath::Lerp(Surface, Grid, 0.35f);
	MI->SetVectorParameterValue(TEXT("SurfaceColor"), Surface);
	MI->SetVectorParameterValue(TEXT("TopSurfaceColor"), Surface);
	MI->SetVectorParameterValue(TEXT("GridColor"), Grid);
	MI->SetVectorParameterValue(TEXT("TopGridColor"), Grid);
	MI->SetVectorParameterValue(TEXT("SubGridColor"), Sub);
	MI->SetVectorParameterValue(TEXT("TopSubGridGridColor"), Sub);
	Mats.Add(Key, MI);
	return MI;
}

UMaterialInterface* AWBLevelBuilder::FlatMat(FName Key, const FLinearColor& Color)
{
	UMaterialInterface* Parent = LoadObject<UMaterialInterface>(nullptr, TEXT("/Game/LevelPrototyping/Materials/M_FlatCol.M_FlatCol"));
	if (!Parent) Parent = LoadObject<UMaterialInterface>(nullptr, TEXT("/Engine/BasicShapes/BasicShapeMaterial.BasicShapeMaterial"));
	if (!Parent) return nullptr;
	UMaterialInstanceDynamic* MI = UMaterialInstanceDynamic::Create(Parent, this, MakeUniqueObjectName(this, UMaterialInstanceDynamic::StaticClass(), FName(*(TEXT("MID_") + Key.ToString()))));
	MI->SetVectorParameterValue(TEXT("Base Color"), Color);
	MI->SetVectorParameterValue(TEXT("Color"), Color);
	Mats.Add(Key, MI);
	return MI;
}

void AWBLevelBuilder::SetupMaterials()
{
	Mats.Empty();
	const bool VS = bVideoStyle;
	const FLinearColor Orange = C(0.80f, 0.42f, 0.18f);
	const FLinearColor OrangeLine = C(0.98f, 0.80f, 0.62f);
	GridMat("floor", VS ? C(0.20f, 0.22f, 0.26f) : C(0.38f, 0.38f, 0.40f), VS ? C(0.42f, 0.44f, 0.48f) : C(0.6f, 0.6f, 0.6f));
	GridMat("ceiling", VS ? C(0.26f, 0.26f, 0.28f) : C(0.5f, 0.5f, 0.5f), C(0.4f, 0.4f, 0.42f));
	GridMat("wall", VS ? Orange : C(0.72f, 0.72f, 0.72f), VS ? OrangeLine : C(0.9f, 0.9f, 0.9f));
	GridMat("wall_west", VS ? Orange : C(0.62f, 0.30f, 0.22f), VS ? OrangeLine : C(0.85f, 0.6f, 0.5f));
	GridMat("wall_east", VS ? C(0.76f, 0.45f, 0.24f) : C(0.70f, 0.74f, 0.78f), VS ? OrangeLine : C(0.9f, 0.92f, 0.95f));
	GridMat("stairs", VS ? C(0.62f, 0.36f, 0.20f) : C(0.55f, 0.55f, 0.58f), C(0.85f, 0.7f, 0.55f));
	GridMat("outdoor", C(0.45f, 0.55f, 0.45f), C(0.6f, 0.7f, 0.6f));
	FlatMat("railing", C(0.85f, 0.38f, 0.12f));
	FlatMat("frame", C(0.18f, 0.18f, 0.19f));
	FlatMat("marker", C(0.5f, 0.3f, 0.9f));
	FlatMat("save", C(0.2f, 0.9f, 0.3f));
	for (const auto& KV : LockColors()) FlatMat(FName(*(TEXT("lock_") + KV.Key)), KV.Value);
}

void AWBLevelBuilder::Rebuild()
{
	ClearGenerated();
	BuildSummary.Reset();

	FString Path = DataFile;
	if (FPaths::IsRelative(Path)) Path = FPaths::Combine(FPaths::ProjectDir(), Path);
	FString Json;
	if (!FFileHelper::LoadFileToString(Json, *Path))
	{
		BuildSummary = FString::Printf(TEXT("Cannot read %s"), *Path);
		UE_LOG(LogRE9Whitebox, Error, TEXT("%s"), *BuildSummary);
		return;
	}
	TSharedPtr<FJsonObject> L;
	if (!FJsonSerializer::Deserialize(TJsonReaderFactory<>::Create(Json), L) || !L.IsValid())
	{
		BuildSummary = TEXT("JSON parse error");
		UE_LOG(LogRE9Whitebox, Error, TEXT("%s"), *BuildSummary);
		return;
	}

	SetupMaterials();
	const float H = StoreyHeight, Slab = SlabThickness, Wt = WallThickness, WallTop = H - Slab;

	TSet<FString> Only;
	{
		TArray<FString> Parts; OnlyFloors.ParseIntoArray(Parts, TEXT(","), true);
		for (FString& P : Parts) Only.Add(P.TrimStartAndEnd());
	}
	auto Want = [&](const FString& F) { return Only.Num() == 0 || Only.Contains(F); };

	TMap<FString, FFloorBuild> Floors;
	TMap<FString, int32> Levels;
	TArray<FString> FloorOrder;
	for (const auto& FV : L->GetArrayField(TEXT("floors")))
	{
		const auto O = FV->AsObject();
		const FString Id = Str(O, TEXT("id"));
		const int32 Lv = (int32)O->GetNumberField(TEXT("level"));
		Levels.Add(Id, Lv);
		FloorOrder.Add(Id);
		Floors.FindOrAdd(Id).Z = Lv * H;
	}
	auto Z = [&](const FString& F) { return Floors.Contains(F) ? Floors[F].Z : 0.f; };

	const auto& Rooms = L->GetArrayField(TEXT("rooms"));
	float HubX = 0;
	for (const auto& RV : Rooms)
	{
		const auto R = RV->AsObject();
		if (Str(R, TEXT("floor")) == TEXT("1F") && Str(R, TEXT("name")) == TEXT("Central Hall")) HubX = V2(R, TEXT("labelPos")).X;
	}

	int32 NumRooms = 0, NumWalls = 0, NumDoors = 0, NumStairs = 0;

	// ---------------- rooms: floor slabs, ceilings, labels, lights ----------------
	for (const auto& RV : Rooms)
	{
		const auto R = RV->AsObject();
		const FString Fl = Str(R, TEXT("floor"));
		if (!Want(Fl) || !Floors.Contains(Fl)) continue;
		FFloorBuild& FB = Floors[Fl];
		const FString Name = Str(R, TEXT("name")), Cat = Str(R, TEXT("cat"));
		double Area = 0; R->TryGetNumberField(TEXT("area"), Area);
		double FOff = 0; R->TryGetNumberField(TEXT("floorOffset"), FOff);
		const FVector2D LP = V2(R, TEXT("labelPos"));
		NumRooms++;

		FMB& Mb = FB.S(Cat == TEXT("outdoor") ? "outdoor" : "floor");
		for (const auto& MV : R->GetArrayField(TEXT("meshes")))
		{
			const auto Mo = MV->AsObject();
			const TArray<double> Vs = Nums(Mo, TEXT("verts")), Ts = Nums(Mo, TEXT("tris")), Re = Nums(Mo, TEXT("ringEnds"));
			const int32 Nv = Vs.Num() / 2;
			TArray<FVector> Top, Bot;
			for (int32 i = 0; i < Nv; i++)
			{
				Top.Add(Mb.P(FVector2D(Vs[2 * i], Vs[2 * i + 1]), FOff));
				Bot.Add(Mb.P(FVector2D(Vs[2 * i], Vs[2 * i + 1]), FOff - Slab));
			}
			for (int32 i = 0; i + 2 < Ts.Num(); i += 3)
			{
				const int32 a = (int32)Ts[i], b = (int32)Ts[i + 1], c = (int32)Ts[i + 2];
				if (a >= Nv || b >= Nv || c >= Nv) continue;
				Mb.Tri(Top[a], Top[b], Top[c], FVector::UpVector);
				Mb.Tri(Bot[a], Bot[b], Bot[c], FVector::DownVector);
			}
			int32 Start = 0;
			for (double EndD : Re)
			{
				const int32 End = FMath::Min((int32)EndD, Nv);
				for (int32 i = Start; i < End; i++)
				{
					const int32 j = (i + 1 < End) ? i + 1 : Start;
					const FVector E = Top[j] - Top[i];
					const FVector Out = FVector(E.Y, -E.X, 0).GetSafeNormal();
					Mb.Quad(Top[i], Top[j], Bot[j], Bot[i], Out);   // both sides: cheap and orientation-proof
					Mb.Quad(Top[i], Top[j], Bot[j], Bot[i], -Out);
				}
				Start = End;
			}
		}

		if (bCeilings)
		{
			FMB& Cb = FB.D("ceiling");
			for (const auto& MV : R->GetArrayField(TEXT("ceilings")))
			{
				const auto Mo = MV->AsObject();
				const TArray<double> Vs = Nums(Mo, TEXT("verts")), Ts = Nums(Mo, TEXT("tris"));
				const int32 Nv = Vs.Num() / 2;
				TArray<FVector> Cv;
				for (int32 i = 0; i < Nv; i++) Cv.Add(Cb.P(FVector2D(Vs[2 * i], Vs[2 * i + 1]), WallTop - 0.03f));
				for (int32 i = 0; i + 2 < Ts.Num(); i += 3)
				{
					const int32 a = (int32)Ts[i], b = (int32)Ts[i + 1], c = (int32)Ts[i + 2];
					if (a >= Nv || b >= Nv || c >= Nv) continue;
					Cb.Tri(Cv[a], Cv[b], Cv[c], FVector::DownVector);
				}
			}
		}

		const FVector LabelP(LP.X * 100, -LP.Y * 100, (FB.Z + FOff + 0.03) * 100);
		if (bRoomLabels)
		{
			UTextRenderComponent* Tx = NewComp<UTextRenderComponent>(FString::Printf(TEXT("Label_%s_%s"), *Fl, *Name));
			Tx->SetText(FText::FromString(Name));
			Tx->SetWorldSize(FMath::Clamp(FMath::Sqrt(FMath::Max(Area, 1.0)) / 10.0, 0.22, 1.1) * 100.0);
			Tx->SetHorizontalAlignment(EHTA_Center);
			Tx->SetVerticalAlignment(EVRTA_TextCenter);
			Tx->SetTextRenderColor(FColor(255, 255, 255, 220));
			Tx->SetCastShadow(false);
			Tx->SetRelativeLocationAndRotation(LabelP, FRotator(90, 180, 0));
			Tx->RegisterComponent();
		}
		if (bMoodLights && Cat != TEXT("outdoor"))
		{
			UPointLightComponent* Li = NewComp<UPointLightComponent>(FString::Printf(TEXT("Light_%s_%s"), *Fl, *Name));
			Li->SetMobility(EComponentMobility::Movable);
			Li->SetRelativeLocation(FVector(LP.X * 100, -LP.Y * 100, (FB.Z + FOff + WallTop - 0.4) * 100));
			const bool West = LP.X < HubX - 8, East = LP.X > HubX + 8;
			FLinearColor Col = Name == TEXT("Waiting Room") ? FLinearColor(1.f, 0.15f, 0.12f)
				: Cat == TEXT("hub") ? FLinearColor(1.f, 0.95f, 0.85f)
				: (Fl == TEXT("1F") || Fl == TEXT("2F")) && West ? FLinearColor(1.f, 0.72f, 0.45f)
				: East ? FLinearColor(0.75f, 0.85f, 1.f) : FLinearColor(0.9f, 0.9f, 0.9f);
			Li->SetLightColor(Col);
			Li->SetIntensityUnits(ELightUnits::Candelas);
			Li->SetIntensity((Cat == TEXT("hub") ? 60.f : (Cat == TEXT("corridor") ? 12.f : 20.f)) * LightIntensityScale);
			Li->SetAttenuationRadius(FMath::Clamp(FMath::Sqrt(Area) * 1.3, 5.0, 18.0) * 100.0);
			Li->SetCastShadows(false);
			Li->RegisterComponent();
		}
	}

	// ---------------- walls ----------------
	const auto& Walls = L->GetArrayField(TEXT("walls"));
	TMap<FString, int32> EndCount;
	auto EK = [](const FString& F, const FVector2D& P) { return FString::Printf(TEXT("%s|%d,%d"), *F, FMath::RoundToInt(P.X * 50), FMath::RoundToInt(P.Y * 50)); };
	for (const auto& WV : Walls)
	{
		const auto W = WV->AsObject(); const FString F = Str(W, TEXT("floor"));
		EndCount.FindOrAdd(EK(F, V2(W, TEXT("a"))))++;
		EndCount.FindOrAdd(EK(F, V2(W, TEXT("b"))))++;
	}
	for (const auto& WV : Walls)
	{
		const auto W = WV->AsObject();
		const FString Fl = Str(W, TEXT("floor"));
		if (!Want(Fl) || !Floors.Contains(Fl)) continue;
		FFloorBuild& FB = Floors[Fl];
		const FString Kind = Str(W, TEXT("kind"));
		FString OwnerRoom;
		const TArray<TSharedPtr<FJsonValue>>* Rs;
		if (W->TryGetArrayField(TEXT("rooms"), Rs) && Rs->Num() > 0)
		{
			TArray<FString> Names; for (const auto& X : *Rs) Names.Add(X->AsString());
			Names.Sort([](const FString& A, const FString& B) { return FCString::Strcmp(*A, *B) < 0; });
			OwnerRoom = Names[0];
		}
		FVector2D A = V2(W, TEXT("a")), B = V2(W, TEXT("b"));
		const FVector2D D = (B - A).GetSafeNormal();
		NumWalls++;
		if (Kind == TEXT("railing")) { FB.S("railing").Box(A, B, 0.08f, 0.f, RailingHeight); continue; }
		FName Mat = "wall";
		if (Kind == TEXT("outdoor")) Mat = "outdoor";
		else if ((Fl == TEXT("1F") || Fl == TEXT("2F")) && OwnerRoom != TEXT("Central Hall"))
		{
			const float Mx = (A.X + B.X) * 0.5f;
			Mat = Mx < HubX - 8 ? FName("wall_west") : (Mx > HubX + 8 ? FName("wall_east") : FName("wall"));
		}
		if (EndCount.FindRef(EK(Fl, V2(W, TEXT("a")))) >= 2) A -= D * Wt * 0.5f;
		if (EndCount.FindRef(EK(Fl, V2(W, TEXT("b")))) >= 2) B += D * Wt * 0.5f;
		const float Top = Kind == TEXT("tall") ? 2 * H - Slab : (Kind == TEXT("outdoor") ? 1.2f * H : WallTop);
		FB.S(Mat).Box(A, B, Wt, -Slab, Top);
	}

	// ---------------- doors ----------------
	for (const auto& DV : L->GetArrayField(TEXT("doors")))
	{
		const auto Dd = DV->AsObject();
		const FString Fl = Str(Dd, TEXT("floor"));
		if (!Want(Fl) || !Floors.Contains(Fl)) continue;
		FFloorBuild& FB = Floors[Fl];
		NumDoors++;
		const FVector2D Cc = V2(Dd, TEXT("center")), U = V2(Dd, TEXT("dir")).GetSafeNormal();
		const FVector2D Nrm(-U.Y, U.X);
		const float Wd = (float)Dd->GetNumberField(TEXT("width"));
		const float Hw = Wd * 0.5f;
		const float Dh = Wd >= 1.9f ? DoubleDoorHeight : DoorHeight;
		FB.S("wall").Box(Cc - U * (Hw + Wt * 0.5f), Cc + U * (Hw + Wt * 0.5f), Wt, Dh, WallTop); // lintel
		const float Ft = Wt + 0.06f, Fw = 0.08f;
		FMB& Fr = FB.D("frame");
		Fr.Box(Cc - U * (Hw + Fw), Cc - U * Hw, Ft, 0.f, Dh + Fw);
		Fr.Box(Cc + U * Hw, Cc + U * (Hw + Fw), Ft, 0.f, Dh + Fw);
		Fr.Box(Cc - U * Hw, Cc + U * Hw, Ft, Dh, Dh + Fw);

		const FString LockCat = Str(Dd, TEXT("lockCat"));
		const FName LockKey(*(TEXT("lock_") + LockCat));
		if (LockCat != TEXT("none") && !LockCat.IsEmpty() && Mats.Contains(LockKey))
		{
			FMB& Pb = bLockedDoorsBlock ? FB.S(LockKey) : FB.D(LockKey);
			Pb.Box(Cc - U * (Hw - 0.04f), Cc + U * (Hw - 0.04f), 0.06f, 0.f, Dh - 0.02f);
			FString Txt = Str(Dd, TEXT("lockEn"));
			if (Txt.IsEmpty()) Txt = Str(Dd, TEXT("lock"));
			if (bDoorLockLabels && !Txt.IsEmpty())
			{
				const FColor LC = LockColors()[LockCat].ToFColor(true);
				for (float Side : { 1.f, -1.f })
				{
					const FVector2D P2 = Cc + Nrm * Side * (Wt * 0.5f + 0.02f);
					const FVector2D Look = Nrm * Side;
					UTextRenderComponent* Tx = NewComp<UTextRenderComponent>(FString::Printf(TEXT("Lock_%s"), *Str(Dd, TEXT("key"))));
					Tx->SetText(FText::FromString(Txt));
					Tx->SetWorldSize(22.f);
					Tx->SetHorizontalAlignment(EHTA_Center);
					Tx->SetVerticalAlignment(EVRTA_TextCenter);
					Tx->SetTextRenderColor(LC);
					Tx->SetCastShadow(false);
					// text faces +X of the component; point +X along the UE-space side normal
					const FVector UeLook(Look.X, -Look.Y, 0);
					Tx->SetRelativeLocationAndRotation(FVector(P2.X * 100, -P2.Y * 100, (FB.Z + Dh + 0.3) * 100), UeLook.Rotation());
					Tx->RegisterComponent();
				}
			}
		}
	}

	// ---------------- stairs ----------------
	for (const auto& SV : L->GetArrayField(TEXT("stairs")))
	{
		const auto St = SV->AsObject();
		const FString From = Str(St, TEXT("from")), To = Str(St, TEXT("to"));
		if (!Floors.Contains(From) || !Levels.Contains(To) || !Want(From)) continue;
		FFloorBuild& FB = Floors[From];
		NumStairs++;
		const float Rise = (Levels[To] - Levels[From]) * H;
		const float Wd = (float)St->GetNumberField(TEXT("width"));
		bool bU = false; St->TryGetBoolField(TEXT("uturn"), bU);
		const FVector2D A = V2(St, TEXT("start")), B = V2(St, TEXT("end"));
		FVector2D Dir = B - A; const float Run = Dir.Size(); Dir /= FMath::Max(Run, 1e-4f);
		const FVector2D Side(-Dir.Y, Dir.X);
		FMB& Mb = FB.S("stairs");
		if (!bU)
		{
			const int32 N = FMath::Max(1, FMath::CeilToInt(Rise / StepRise)); const float Dep = Run / N;
			for (int32 i = 0; i < N; i++)
			{
				const FVector2D Mid = A + Dir * ((i + 0.5f) * Dep);
				Mb.Box(Mid - Side * Wd * 0.5f, Mid + Side * Wd * 0.5f, Dep, -Slab, (i + 1) * Rise / N);
			}
			FMB& Rb = FB.D("railing");
			for (float Sd : { -1.f, 1.f })
			{
				const FVector2D O = Side * Sd * (Wd * 0.5f - 0.04f);
				const int32 Seg = 12;
				for (int32 i = 0; i < Seg; i++)
				{
					const FVector2D Q0 = A + O + Dir * (Run * i / Seg), Q1 = A + O + Dir * (Run * (i + 1) / Seg);
					const float Y = Rise * (i + 0.5f) / Seg;
					Rb.Box(Q0, Q1, 0.06f, Y + 0.85f, Y + 0.95f); // handrail
					if (i % 3 == 0) { const FVector2D Pq = Q0 + (Q1 - Q0) * 0.5f; Rb.Box(Pq - Dir * 0.025f, Pq + Dir * 0.025f, 0.05f, Y, Y + 0.9f); } // baluster
				}
			}
		}
		else
		{
			const float Half = Rise * 0.5f; const int32 N = FMath::Max(1, FMath::CeilToInt(Half / StepRise)); const float Dep = Run / N;
			const FVector2D Off = Side * (Wd * 0.5f + 0.05f);
			for (int32 i = 0; i < N; i++)
			{
				const FVector2D M1 = A - Off + Dir * ((i + 0.5f) * Dep);
				Mb.Box(M1 - Side * Wd * 0.5f, M1 + Side * Wd * 0.5f, Dep, -Slab, (i + 1) * Half / N);
				const FVector2D M2 = B + Off - Dir * ((i + 0.5f) * Dep);
				Mb.Box(M2 - Side * Wd * 0.5f, M2 + Side * Wd * 0.5f, Dep, -Slab, Half + (i + 1) * Half / N);
			}
			const FVector2D Lc = B + Dir * (Wd * 0.5f);
			Mb.Box(Lc - Side * (Wd + 0.05f), Lc + Side * (Wd + 0.05f), Wd, -Slab, Half); // landing
		}
	}

	// ---------------- markers ----------------
	for (const auto& MV : L->GetArrayField(TEXT("markers")))
	{
		const auto Mk = MV->AsObject();
		const FString Fl = Str(Mk, TEXT("floor")), Type = Str(Mk, TEXT("type"));
		if (!Floors.Contains(Fl)) continue;
		FFloorBuild& FB = Floors[Fl];
		const FVector2D P = V2(Mk, TEXT("pos"));
		if (Type == TEXT("spawn"))
		{
			SpawnLocation = GetActorTransform().TransformPosition(FVector(P.X * 100, -P.Y * 100, (FB.Z + 1.0) * 100));
			bHasSpawn = true;
		}
		if (!Want(Fl)) continue;
		if (Type == TEXT("elevator")) FB.S("marker").Box(P - FVector2D(1.1, 0), P + FVector2D(1.1, 0), 2.2f, 0.f, 0.05f);
		else if (Type == TEXT("ladder")) FB.S("marker").Box(P - FVector2D(0.3, 0), P + FVector2D(0.3, 0), 0.08f, 0.f, H);
		else if (Type == TEXT("column")) FB.S("wall").Box(P - FVector2D(0.35, 0), P + FVector2D(0.35, 0), 0.7f, -Slab, 2 * H - Slab);
		else if (Type == TEXT("save")) FB.S("save").Box(P - FVector2D(0.4, 0), P + FVector2D(0.4, 0), 0.6f, 0.f, 0.9f);
		else if (Type != TEXT("spawn")) FB.D("marker").Box(P - FVector2D(0.25, 0), P + FVector2D(0.25, 0), 0.5f, 0.f, 0.05f);
		else FB.D("save").Box(P - FVector2D(0.3, 0), P + FVector2D(0.3, 0), 0.6f, 0.f, 0.02f);

		FString Txt = Str(Mk, TEXT("labelEn"));
		if (bRoomLabels && !Txt.IsEmpty())
		{
			UTextRenderComponent* Tx = NewComp<UTextRenderComponent>(FString::Printf(TEXT("Marker_%s_%s"), *Fl, *Type));
			Tx->SetText(FText::FromString(Txt));
			Tx->SetWorldSize(30.f);
			Tx->SetHorizontalAlignment(EHTA_Center);
			Tx->SetVerticalAlignment(EVRTA_TextCenter);
			Tx->SetTextRenderColor(FColor::White);
			Tx->SetCastShadow(false);
			Tx->SetRelativeLocationAndRotation(FVector(P.X * 100, -P.Y * 100, (FB.Z + 2.4) * 100), FRotator(0, 180, 0));
			Tx->RegisterComponent();
		}
	}

	// ---------------- emit meshes: one collidable + one decor procedural mesh per floor ----------------
	for (const FString& Id : FloorOrder)
	{
		FFloorBuild& FB = Floors[Id];
		for (int32 Pass = 0; Pass < 2; Pass++)
		{
			TMap<FName, FMB>& Set = Pass == 0 ? FB.Solid : FB.Decor;
			if (Set.Num() == 0) continue;
			UProceduralMeshComponent* PM = NewComp<UProceduralMeshComponent>(FString::Printf(TEXT("Floor_%s_%s"), *Id, Pass == 0 ? TEXT("Solid") : TEXT("Decor")));
			PM->bUseAsyncCooking = true;
			PM->SetCollisionEnabled(Pass == 0 ? ECollisionEnabled::QueryAndPhysics : ECollisionEnabled::NoCollision);
			if (Pass == 0) PM->SetCollisionProfileName(UCollisionProfile::BlockAll_ProfileName);
			int32 Sec = 0;
			for (auto& KV : Set)
			{
				FMB& Mb = KV.Value;
				if (Mb.T.Num() == 0) continue;
				PM->CreateMeshSection_LinearColor(Sec, Mb.V, Mb.T, Mb.N, Mb.UV, TArray<FLinearColor>(), TArray<FProcMeshTangent>(), Pass == 0);
				PM->SetMaterial(Sec, M(KV.Key));
				Sec++;
			}
			PM->RegisterComponent();
		}
	}

	BuildSummary = FString::Printf(TEXT("%d rooms, %d wall pieces, %d doors, %d stairs"), NumRooms, NumWalls, NumDoors, NumStairs);
	UE_LOG(LogRE9Whitebox, Log, TEXT("[RE9Whitebox] Built %s. Spawn %s"), *BuildSummary, *SpawnLocation.ToString());
}
