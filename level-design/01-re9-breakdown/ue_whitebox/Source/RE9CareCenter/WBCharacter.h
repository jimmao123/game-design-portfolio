// Whitebox test walker: WASD move, mouse look, Shift run, Ctrl crouch, Space jump, F flashlight, V first/third person.
// Uses the UE template mannequin (SKM_Manny_Simple + ABP_Unarmed), tinted orange like the reference video.
// Input is polled directly so no Input Action / Mapping Context assets are needed.
#pragma once

#include "CoreMinimal.h"
#include "GameFramework/Character.h"
#include "WBCharacter.generated.h"

class USpringArmComponent;
class UCameraComponent;
class USpotLightComponent;
class UStaticMeshComponent;

UCLASS()
class RE9CARECENTER_API AWBCharacter : public ACharacter
{
	GENERATED_BODY()

public:
	AWBCharacter();
	virtual void BeginPlay() override;
	virtual void Tick(float DeltaSeconds) override;

	UPROPERTY(VisibleAnywhere, BlueprintReadOnly, Category = "Whitebox") TObjectPtr<USpringArmComponent> CameraBoom;
	UPROPERTY(VisibleAnywhere, BlueprintReadOnly, Category = "Whitebox") TObjectPtr<UCameraComponent> FollowCamera;
	UPROPERTY(VisibleAnywhere, BlueprintReadOnly, Category = "Whitebox") TObjectPtr<USpotLightComponent> Flashlight;
	/** Fallback body shown only if the template mannequin is missing. */
	UPROPERTY(VisibleAnywhere, BlueprintReadOnly, Category = "Whitebox") TObjectPtr<UStaticMeshComponent> FallbackBody;

	UPROPERTY(EditAnywhere, Category = "Whitebox|Movement") float WalkSpeed = 220.f;   // RE-style slow walk (cm/s)
	UPROPERTY(EditAnywhere, Category = "Whitebox|Movement") float RunSpeed = 480.f;
	UPROPERTY(EditAnywhere, Category = "Whitebox|Movement") float CrouchSpeed = 120.f;
	UPROPERTY(EditAnywhere, Category = "Whitebox|Camera") float MouseSensitivity = 1.2f;
	UPROPERTY(EditAnywhere, Category = "Whitebox|Camera") bool bFirstPerson = false;
	UPROPERTY(EditAnywhere, Category = "Whitebox|Camera") float ThirdPersonArmLength = 260.f;
	UPROPERTY(EditAnywhere, Category = "Whitebox|Look") FLinearColor MannequinTint = FLinearColor(0.85f, 0.30f, 0.04f);

	UFUNCTION(BlueprintCallable, Category = "Whitebox") void SetFirstPerson(bool bFP);

private:
	bool bHasMannequin = false;
};
