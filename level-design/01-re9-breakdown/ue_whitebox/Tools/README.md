# RE9 疗养院白盒 - UE 5.8 版

- 数据：`Data/care_center_whitebox_ue.json`，由 Unity 版的 `care_center_whitebox.json` 经 `Tools/make_ue_json.py` 生成（只加了英文标签字段）。改 Unity 管线（build.py/overrides.json → flatten.py）后，重跑 make_ue_json.py，然后在 UE 里选中 RE9_CareCenter_Whitebox，Details 面板点 **Rebuild**。
- 生成器：`Source/RE9CareCenter/WBLevelBuilder.*`（C++ Actor，ProceduralMesh 每层一个碰撞网格 + 一个装饰网格），Details 里可调层高、墙厚、门高、是否天花板/标签/氛围灯、只生成某几层（OnlyFloors）。
- 角色：`WBCharacter`（模板 Manny 小人染橙色）。WASD 移动、鼠标视角、Shift 跑、Ctrl/C 蹲、Space 跳、F 手电、V 第一/第三人称。
- 关卡：`/Game/RE9Whitebox/Maps/CareCenter_Whitebox`，由 `Tools/make_level.py` 无界面生成。
- 后台重建（不开编辑器窗口）：`Tools/build_headless.bat`。
