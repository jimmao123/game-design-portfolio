using UnrealBuildTool;
using System.Collections.Generic;

public class RE9CareCenterTarget : TargetRules
{
	public RE9CareCenterTarget(TargetInfo Target) : base(Target)
	{
		Type = TargetType.Game;
		DefaultBuildSettings = BuildSettingsVersion.Latest;
		IncludeOrderVersion = EngineIncludeOrderVersion.Latest;
		ExtraModuleNames.Add("RE9CareCenter");
	}
}
