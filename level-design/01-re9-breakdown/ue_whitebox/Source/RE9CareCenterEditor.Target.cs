using UnrealBuildTool;
using System.Collections.Generic;

public class RE9CareCenterEditorTarget : TargetRules
{
	public RE9CareCenterEditorTarget(TargetInfo Target) : base(Target)
	{
		Type = TargetType.Editor;
		DefaultBuildSettings = BuildSettingsVersion.Latest;
		IncludeOrderVersion = EngineIncludeOrderVersion.Latest;
		ExtraModuleNames.Add("RE9CareCenter");
	}
}
