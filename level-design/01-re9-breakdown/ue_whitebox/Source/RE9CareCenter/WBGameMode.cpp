#include "WBGameMode.h"
#include "WBCharacter.h"
#include "WBLevelBuilder.h"
#include "EngineUtils.h"
#include "GameFramework/PlayerStart.h"

AWBGameMode::AWBGameMode()
{
	DefaultPawnClass = AWBCharacter::StaticClass();
}

AWBLevelBuilder* AWBGameMode::GetBuilder()
{
	for (TActorIterator<AWBLevelBuilder> It(GetWorld()); It; ++It) return *It;
	FActorSpawnParameters P;
	P.SpawnCollisionHandlingOverride = ESpawnActorCollisionHandlingMethod::AlwaysSpawn;
	return GetWorld()->SpawnActor<AWBLevelBuilder>(FVector::ZeroVector, FRotator::ZeroRotator, P);
}

AActor* AWBGameMode::ChoosePlayerStart_Implementation(AController* Player)
{
	// A PlayerStart placed by hand wins; otherwise use the builder (spawn marker).
	for (TActorIterator<APlayerStart> It(GetWorld()); It; ++It)
		if (It->GetName().Contains(TEXT("Manual"))) return *It;
	return GetBuilder();
}

APawn* AWBGameMode::SpawnDefaultPawnFor_Implementation(AController* NewPlayer, AActor* StartSpot)
{
	if (AWBLevelBuilder* B = Cast<AWBLevelBuilder>(StartSpot))
	{
		if (!B->bHasSpawn) B->Rebuild();
		const FTransform T(FRotator(0.f, 180.f, 0.f), B->SpawnLocation);
		return SpawnDefaultPawnAtTransform(NewPlayer, T);
	}
	return Super::SpawnDefaultPawnFor_Implementation(NewPlayer, StartSpot);
}
