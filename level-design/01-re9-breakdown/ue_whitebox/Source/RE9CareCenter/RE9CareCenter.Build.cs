using UnrealBuildTool;

public class RE9CareCenter : ModuleRules
{
	public RE9CareCenter(ReadOnlyTargetRules Target) : base(Target)
	{
		PCHUsage = PCHUsageMode.UseExplicitOrSharedPCHs;
		PublicDependencyModuleNames.AddRange(new string[] {
			"Core", "CoreUObject", "Engine", "InputCore", "ProceduralMeshComponent", "Json"
		});
	}
}
