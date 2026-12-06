#pragma once

#include "CoreMinimal.h"
#include "GameFramework/GameModeBase.h"
#include "WBGameMode.generated.h"

class AWBLevelBuilder;

/** Spawns the whitebox player at the "Grace start" marker. If the level has no AWBLevelBuilder, one is spawned. */
UCLASS()
class RE9CARECENTER_API AWBGameMode : public AGameModeBase
{
	GENERATED_BODY()
public:
	AWBGameMode();
	virtual AActor* ChoosePlayerStart_Implementation(AController* Player) override;
	virtual APawn* SpawnDefaultPawnFor_Implementation(AController* NewPlayer, AActor* StartSpot) override;
private:
	AWBLevelBuilder* GetBuilder();
};
