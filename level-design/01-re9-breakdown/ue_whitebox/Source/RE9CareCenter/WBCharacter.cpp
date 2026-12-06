#include "WBCharacter.h"

#include "Camera/CameraComponent.h"
#include "Components/CapsuleComponent.h"
#include "Components/SkeletalMeshComponent.h"
#include "Components/SpotLightComponent.h"
#include "Components/StaticMeshComponent.h"
#include "Engine/SkeletalMesh.h"
#include "Engine/StaticMesh.h"
#include "Animation/AnimInstance.h"
#include "GameFramework/CharacterMovementComponent.h"
#include "GameFramework/PlayerController.h"
#include "GameFramework/SpringArmComponent.h"
#include "Materials/MaterialInstanceDynamic.h"
#include "InputCoreTypes.h"
#include "UObject/ConstructorHelpers.h"

AWBCharacter::AWBCharacter()
{
	PrimaryActorTick.bCanEverTick = true;
	GetCapsuleComponent()->InitCapsuleSize(38.f, 90.f);

	bUseControllerRotationPitch = false;
	bUseControllerRotationYaw = false;
	bUseControllerRotationRoll = false;

	UCharacterMovementComponent* CM = GetCharacterMovement();
	CM->bOrientRotationToMovement = true;
	CM->RotationRate = FRotator(0.f, 540.f, 0.f);
	CM->MaxWalkSpeed = WalkSpeed;
	CM->MaxWalkSpeedCrouched = CrouchSpeed;
	CM->JumpZVelocity = 420.f;
	CM->AirControl = 0.3f;
	CM->BrakingDecelerationWalking = 2000.f;
	CM->MaxStepHeight = 45.f;
	CM->SetWalkableFloorAngle(50.f);
	CM->NavAgentProps.bCanCrouch = true;
	CM->SetCrouchedHalfHeight(58.f);

	CameraBoom = CreateDefaultSubobject<USpringArmComponent>(TEXT("CameraBoom"));
	CameraBoom->SetupAttachment(RootComponent);
	CameraBoom->TargetArmLength = ThirdPersonArmLength;
	CameraBoom->SocketOffset = FVector(0.f, 45.f, 55.f);   // over-the-shoulder
	CameraBoom->bUsePawnControlRotation = true;
	CameraBoom->ProbeSize = 10.f;

	FollowCamera = CreateDefaultSubobject<UCameraComponent>(TEXT("FollowCamera"));
	FollowCamera->SetupAttachment(CameraBoom, USpringArmComponent::SocketName);
	FollowCamera->bUsePawnControlRotation = false;
	FollowCamera->SetFieldOfView(75.f);

	Flashlight = CreateDefaultSubobject<USpotLightComponent>(TEXT("Flashlight"));
	Flashlight->SetupAttachment(FollowCamera);
	Flashlight->SetMobility(EComponentMobility::Movable);
	Flashlight->SetRelativeLocation(FVector(10.f, 0.f, -10.f));
	Flashlight->SetIntensityUnits(ELightUnits::Candelas);
	Flashlight->SetIntensity(600.f);
	Flashlight->SetInnerConeAngle(12.f);
	Flashlight->SetOuterConeAngle(28.f);
	Flashlight->SetAttenuationRadius(2500.f);
	Flashlight->SetCastShadows(true);
	Flashlight->SetVisibility(false);

	static ConstructorHelpers::FObjectFinder<USkeletalMesh> Manny(TEXT("/Game/Characters/Mannequins/Meshes/SKM_Manny_Simple.SKM_Manny_Simple"));
	static ConstructorHelpers::FClassFinder<UAnimInstance> Abp(TEXT("/Game/Characters/Mannequins/Anims/Unarmed/ABP_Unarmed"));
	if (Manny.Succeeded())
	{
		GetMesh()->SetSkeletalMesh(Manny.Object);
		GetMesh()->SetRelativeLocationAndRotation(FVector(0.f, 0.f, -90.f), FRotator(0.f, -90.f, 0.f));
		if (Abp.Succeeded()) GetMesh()->SetAnimInstanceClass(Abp.Class);
		bHasMannequin = true;
	}

	FallbackBody = CreateDefaultSubobject<UStaticMeshComponent>(TEXT("FallbackBody"));
	FallbackBody->SetupAttachment(RootComponent);
	FallbackBody->SetCollisionEnabled(ECollisionEnabled::NoCollision);
	static ConstructorHelpers::FObjectFinder<UStaticMesh> Cyl(TEXT("/Engine/BasicShapes/Cylinder.Cylinder"));
	if (Cyl.Succeeded()) FallbackBody->SetStaticMesh(Cyl.Object);
	FallbackBody->SetRelativeScale3D(FVector(0.45f, 0.35f, 1.75f));
	FallbackBody->SetRelativeLocation(FVector(0.f, 0.f, -2.f));
	FallbackBody->SetVisibility(!bHasMannequin);
}

void AWBCharacter::BeginPlay()
{
	Super::BeginPlay();
	bHasMannequin = GetMesh()->GetSkeletalMeshAsset() != nullptr;
	FallbackBody->SetVisibility(!bHasMannequin);

	// orange mannequin like the video
	USkinnedMeshComponent* Target = bHasMannequin ? (USkinnedMeshComponent*)GetMesh() : nullptr;
	if (Target)
	{
		for (int32 i = 0; i < Target->GetNumMaterials(); i++)
			if (UMaterialInstanceDynamic* MID = Target->CreateAndSetMaterialInstanceDynamic(i))
				MID->SetVectorParameterValue(TEXT("Paint Tint"), MannequinTint);
	}
	else if (UMaterialInstanceDynamic* MID = FallbackBody->CreateAndSetMaterialInstanceDynamic(0))
	{
		MID->SetVectorParameterValue(TEXT("Color"), MannequinTint);
	}

	if (APlayerController* PC = Cast<APlayerController>(GetController()))
	{
		PC->SetInputMode(FInputModeGameOnly());
		PC->bShowMouseCursor = false;
	}
	SetFirstPerson(bFirstPerson);
}

void AWBCharacter::SetFirstPerson(bool bFP)
{
	bFirstPerson = bFP;
	UCharacterMovementComponent* CM = GetCharacterMovement();
	if (bFP)
	{
		CameraBoom->TargetArmLength = 0.f;
		CameraBoom->SocketOffset = FVector::ZeroVector;
		CameraBoom->SetRelativeLocation(FVector(12.f, 0.f, 68.f)); // eyes ~1.6 m
		CameraBoom->bDoCollisionTest = false;
		bUseControllerRotationYaw = true;
		CM->bOrientRotationToMovement = false;
		GetMesh()->SetOwnerNoSee(true);
		FallbackBody->SetOwnerNoSee(true);
	}
	else
	{
		CameraBoom->TargetArmLength = ThirdPersonArmLength;
		CameraBoom->SocketOffset = FVector(0.f, 45.f, 55.f);
		CameraBoom->SetRelativeLocation(FVector::ZeroVector);
		CameraBoom->bDoCollisionTest = true;
		bUseControllerRotationYaw = false;
		CM->bOrientRotationToMovement = true;
		GetMesh()->SetOwnerNoSee(false);
		FallbackBody->SetOwnerNoSee(false);
	}
}

void AWBCharacter::Tick(float DeltaSeconds)
{
	Super::Tick(DeltaSeconds);
	APlayerController* PC = Cast<APlayerController>(GetController());
	if (!PC || !PC->IsLocalController()) return;

	// look
	float Dx = 0.f, Dy = 0.f;
	PC->GetInputMouseDelta(Dx, Dy);
	FRotator R = PC->GetControlRotation();
	R.Yaw += Dx * MouseSensitivity;
	R.Pitch = FMath::Clamp(FRotator::NormalizeAxis(R.Pitch + Dy * MouseSensitivity), -80.f, 80.f);
	R.Roll = 0.f;
	PC->SetControlRotation(R);

	// move
	const float F = (PC->IsInputKeyDown(EKeys::W) || PC->IsInputKeyDown(EKeys::Up) ? 1.f : 0.f) - (PC->IsInputKeyDown(EKeys::S) || PC->IsInputKeyDown(EKeys::Down) ? 1.f : 0.f);
	const float Rt = (PC->IsInputKeyDown(EKeys::D) || PC->IsInputKeyDown(EKeys::Right) ? 1.f : 0.f) - (PC->IsInputKeyDown(EKeys::A) || PC->IsInputKeyDown(EKeys::Left) ? 1.f : 0.f);
	const FRotator Yaw(0.f, R.Yaw, 0.f);
	AddMovementInput(FRotationMatrix(Yaw).GetUnitAxis(EAxis::X), F);
	AddMovementInput(FRotationMatrix(Yaw).GetUnitAxis(EAxis::Y), Rt);

	const bool bCrouchKey = PC->IsInputKeyDown(EKeys::LeftControl) || PC->IsInputKeyDown(EKeys::C);
	if (bCrouchKey && !bIsCrouched) Crouch();
	else if (!bCrouchKey && bIsCrouched) UnCrouch();
	const bool bRun = PC->IsInputKeyDown(EKeys::LeftShift) && !bIsCrouched;
	GetCharacterMovement()->MaxWalkSpeed = bRun ? RunSpeed : WalkSpeed;
	GetCharacterMovement()->MaxWalkSpeedCrouched = CrouchSpeed;

	if (PC->WasInputKeyJustPressed(EKeys::SpaceBar)) Jump();
	if (PC->WasInputKeyJustReleased(EKeys::SpaceBar)) StopJumping();
	if (PC->WasInputKeyJustPressed(EKeys::F)) Flashlight->SetVisibility(!Flashlight->IsVisible());
	if (PC->WasInputKeyJustPressed(EKeys::V)) SetFirstPerson(!bFirstPerson);
}
