// RE Requiem - Rhodes Hill Chronic Care Center whitebox builder (UE port of the Unity generator).
// Reads Data/care_center_whitebox_ue.json (same data as the Unity version) and builds floors, walls,
// ceilings, door frames, lock-coloured door panels, stairs + handrails, hall columns, markers, labels and lights.
// Place one in a level (or let AWBGameMode spawn it). Click "Rebuild" in the Details panel after changing settings.
#pragma once

#include "CoreMinimal.h"
#include "GameFramework/Actor.h"
#include "WBLevelBuilder.generated.h"

class UProceduralMeshComponent;
class UMaterialInterface;
class UMaterialInstanceDynamic;

UCLASS()
class RE9CARECENTER_API AWBLevelBuilder : public AActor
{
	GENERATED_BODY()

public:
	AWBLevelBuilder();

	virtual void OnConstruction(const FTransform& Transform) override;
	virtual void BeginPlay() override;

	/** JSON produced from the Unity pipeline (Tools/make_ue_json.py). Relative to the project folder, or absolute. */
	UPROPERTY(EditAnywhere, Category = "Whitebox|Data")
	FString DataFile = TEXT("Data/care_center_whitebox_ue.json");

	/** Comma separated floor ids to build, e.g. "1F,2F". Empty = all floors. */
	UPROPERTY(EditAnywhere, Category = "Whitebox|Data")
	FString OnlyFloors;

	UPROPERTY(EditAnywhere, Category = "Whitebox|Dimensions (m)") float StoreyHeight = 4.5f;
	UPROPERTY(EditAnywhere, Category = "Whitebox|Dimensions (m)") float SlabThickness = 0.3f;
	UPROPERTY(EditAnywhere, Category = "Whitebox|Dimensions (m)") float WallThickness = 0.2f;
	UPROPERTY(EditAnywhere, Category = "Whitebox|Dimensions (m)") float DoorHeight = 2.2f;
	UPROPERTY(EditAnywhere, Category = "Whitebox|Dimensions (m)") float DoubleDoorHeight = 2.6f;
	UPROPERTY(EditAnywhere, Category = "Whitebox|Dimensions (m)") float RailingHeight = 1.0f;
	UPROPERTY(EditAnywhere, Category = "Whitebox|Dimensions (m)") float StepRise = 0.18f;

	UPROPERTY(EditAnywhere, Category = "Whitebox|Options") bool bCeilings = true;
	UPROPERTY(EditAnywhere, Category = "Whitebox|Options") bool bRoomLabels = true;
	UPROPERTY(EditAnywhere, Category = "Whitebox|Options") bool bDoorLockLabels = true;
	UPROPERTY(EditAnywhere, Category = "Whitebox|Options") bool bLockedDoorsBlock = false;
	UPROPERTY(EditAnywhere, Category = "Whitebox|Options") bool bMoodLights = true;
	/** Orange grid walls / dark grid floors like the reference video. Off = neutral grey. */
	UPROPERTY(EditAnywhere, Category = "Whitebox|Options") bool bVideoStyle = true;
	UPROPERTY(EditAnywhere, Category = "Whitebox|Options") float LightIntensityScale = 1.0f;

	UFUNCTION(CallInEditor, BlueprintCallable, Category = "Whitebox")
	void Rebuild();

	/** World-space player start (Grace start marker), filled by Rebuild. */
	UPROPERTY(VisibleAnywhere, BlueprintReadOnly, Category = "Whitebox|Result") FVector SpawnLocation = FVector(0, 0, 200);
	UPROPERTY(VisibleAnywhere, BlueprintReadOnly, Category = "Whitebox|Result") bool bHasSpawn = false;
	UPROPERTY(VisibleAnywhere, BlueprintReadOnly, Category = "Whitebox|Result") FString BuildSummary;

private:
	UPROPERTY() TObjectPtr<USceneComponent> Root;
	UPROPERTY() TArray<TObjectPtr<UActorComponent>> Generated;
	UPROPERTY() TMap<FName, TObjectPtr<UMaterialInterface>> Mats;
	bool bInConstruction = false;

	void ClearGenerated();
	void SetupMaterials();
	UMaterialInterface* GridMat(FName Key, const FLinearColor& Surface, const FLinearColor& Grid);
	UMaterialInterface* FlatMat(FName Key, const FLinearColor& Color);
	UMaterialInterface* M(FName Key) const;
	template <class T> T* NewComp(const FString& Name);
};
