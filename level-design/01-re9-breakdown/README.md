# 《生化危机9：安魂曲》疗养院关卡反拆与白盒复刻

| 项目 | 内容 |
| --- | --- |
| 对象 | 《Resident Evil Requiem》Rhodes Hill 慢性病疗养中心（Care Center） |
| 引擎 | Unreal Engine 5.8（C++）、Unity 6（C# 编辑器工具）、Python 数据管线 |
| 类型 | 关卡反拆 + 数据驱动白盒复刻 |
| 规模 | 4 层（1F / 2F / 3F / B1）、106 个房间、109 条连接、近 20 种门锁条件 |
| 年份 | 2026 |
| 角色 | 个人作品（研究、数据整理、工具开发、白盒搭建） |

![UE 5.8 白盒：Grace 出生点](media/ue_grace_start.jpg)

## 概述

疗养院是《生化危机9》里被普遍评价为“RPD 警察局式”的箱庭关卡：一个中央大厅做枢纽，东西两翼各自成环，用钥匙卡、三级腕带和单向门把同一栋楼反复“重新打开”。

这个项目分两部分：

1. **关卡反拆**：从公开攻略地图和流程资料中整理出全部房间、连接与门锁，重新描摹四层平面示意图，梳理主线动线、锁钥依赖、敌人和存档点分布，并结合 B 站白盒拆解视频提炼设计手法。
2. **白盒复刻**：把整理出的数据做成机器可读格式，写了一条 Python → Unity / UE 的生成管线，一键生成带墙体、门洞、楼梯、天花板、房间标签、门锁标签和氛围灯的可行走白盒，并配了第一 / 第三人称角色用来跑流程。

## 流程视频

[![流程视频预览（点击观看完整 6 分钟视频）](media/walkthrough_preview.gif)](media/walkthrough_720p.mp4)

**[▶ 完整流程视频（6 分钟，720p MP4）](media/walkthrough_720p.mp4)**

在 Unity 白盒里按 Grace 的黄金路径走一遍，每到关键房间停下，字幕标出这里用到的设计手法（参考 B 站龙孑酱《白盒拆解》的分析框架，做了简化）：

| 段落 | 路线 | 看点 |
| --- | --- | --- |
| 序章 · 中央大厅 | 大厅 → 警卫室 → 药房 | 三晶石大门把整关切成三段；第一安全屋；西侧门禁卡 |
| 第一段 · 西翼（月） | 西南走廊 → 厨房 → 餐厅 → 档案室 → 冷藏室 → 西北楼梯 → 酒吧 → 画廊 → 理事长办公室 → 二层回廊 → 大楼梯 → 会客厅 | 信息控制、恐惧循环、前景空间、风险/奖励、回环收束 |
| 第二段 · 东翼（日） | 东翼大堂 → 检查室 → 血液实验室 → 候诊室 → 护士走廊 → 首席研究员办公室 → 会议室 | 风格与灯光转向冷峻医疗；伏笔；特殊敌人制造峰值 |
| 第二阶段 · 回收伏笔 | 管理员办公室 → 车库 → 西南楼梯 → 办公室 → 茶水间捷径 → 冷藏室 → 检查室 → 隔离病区 | 三层权限门；捷径回环；收缩堡垒式结尾 |

| 1F 路线 | 2F 路线 |
| --- | --- |
| ![1F 路线](media/walkthrough_route_1F.jpg) | ![2F 路线](media/walkthrough_route_2F.jpg) |

**制作方式**：视频不是手动录屏，而是一条可复现的自动管线——`walkthrough_route.json` 写下要经过的房间、停留时间和字幕；Unity 编辑器脚本 `WalkthroughRenderer.cs` 在 batchmode 下对白盒做物理采样生成可行走网格，用 A* 找出房间之间的路线、拉直并圆滑转角，按速度曲线驱动第一人称镜头离屏渲染，直接推给 ffmpeg 编码；最后 `compose_walkthrough.py` 叠加房间名、段落标题、字幕、实时小地图和结尾的黄金路径总图。改路线只需要改 JSON 重跑。

> 白盒数据里有几处连接还没打通（2F 西北楼梯顶部、酒吧↔画廊走廊、东楼梯和二层东侧几个房间），视频在这些地方用淡入淡出转场衔接；后续修正数据后去掉对应的 `cut` 即可重新渲染。

## 白盒总览

| Unity 白盒等距总览（四层） | 1F 俯视 |
| --- | --- |
| ![等距总览](media/unity_overview_iso.jpg) | ![1F 俯视](media/unity_top_Floor_1F.jpg) |

| 2F 俯视 | 3F 俯视 | B1 俯视 |
| --- | --- | --- |
| ![2F](media/unity_top_Floor_2F.jpg) | ![3F](media/unity_top_Floor_3F.jpg) | ![B1](media/unity_top_Floor_B1.jpg) |

---

## 一、研究方法

| 步骤 | 做法 | 产出 |
| --- | --- | --- |
| 1. 空间数据 | 从 Evil Resource 交互地图抓取每个房间的热区坐标、房间之间的连接和门锁条件 | 106 个房间多边形、109 条连接 |
| 2. 尺度换算 | 攻略地图走廊宽约 22–27 px，按 RE 系列室内走廊净宽 2.6–2.8 m 反推比例（1F ≈ 0.12 m/px），再用中央大厅、楼梯间等多层共用空间做楼层对齐 | 米制几何 [`data/rooms_geometry.csv`](data/rooms_geometry.csv) |
| 3. 流程与锁钥 | 对照 PowerPyx 全收集攻略、评测和中文攻略，按游戏顺序整理主线、钥匙、谜题、敌人和存档点，每条信息标注【确认】或【推测】 | [`research/疗养院白盒参考.md`](research/疗养院白盒参考.md) |
| 4. 视频对照 | 逐段阅读 B 站 UP 主龙孑酱的 UE 1:1 白盒拆解视频，记录空间序列、引导手法，并用来修正流程顺序 | [`research/B站视频笔记_龙孑酱白盒拆解.md`](research/B站视频笔记_龙孑酱白盒拆解.md) |
| 5. 示意平面 | 根据坐标数据重新描摹四层平面，标出房间、连接和上锁门 | [`floorplans/`](floorplans/) |
| 6. 白盒生成 | 数据 → 几何 → 引擎，生成可行走白盒，用来验证动线与尺度 | Unity / UE 两套白盒 |

> 所有平面图都是根据坐标重新绘制的示意图，仓库中不包含任何游戏原版美术、地图截图或其他受版权保护的资源。

## 二、关卡结构分析

### 2.1 总体骨架

```
               北
       [中庭 / 出口]  ← 三石英门（月 / 日 / 星）
              |
 西翼 ── [中央大厅：1F+2F 挑空，中轴对称大楼梯] ── 东翼
（西翼钥匙卡）  |                                  （东翼钥匙卡）
         警卫室（第一个安全屋）  电梯走廊 → B1 地下室
```

- **中央大厅是绝对枢纽**：明亮、宽敞、安全。玩家每次往返东西两翼都会经过它，完成一次“紧张 → 放松”的情绪切换。
- **西翼**是维多利亚 / 哥特式豪宅，灯光偏暖；**东翼**是冰冷的现代医疗空间，灯光克制、大量用红光。两翼的风格对比让玩家不看地图也知道自己在哪。
- **3F** 由两块互不相连的区域组成（院长区、阁楼区），都要从 2F 上去；**B1** 是一个靠“接头插件”逐个通电开门的独立小箱庭。

| 1F 示意平面 | 2F 示意平面 |
| --- | --- |
| ![1F](floorplans/floor_1F.png) | ![2F](floorplans/floor_2F.png) |

| 3F 示意平面 | B1 示意平面 |
| --- | --- |
| ![3F](floorplans/floor_3F.png) | ![B1](floorplans/floor_B1.png) |

（红色虚线为上锁门。SVG 矢量版在 [`floorplans/`](floorplans/)。）

### 2.2 三颗石英切出三段节奏

开场在大厅就看到三石英大门，“集齐三颗石英”看似只是收集目标，实际上把整个关卡切成三段：

| 阶段 | 区域 | 关键事件 | 结果 |
| --- | --- | --- | --- |
| 一 | 西翼 | 西翼钥匙卡 → 厨房主厨 → 餐厅 → 酒吧歌手 → 理事长会客室 | **月石英** + 红宝石 → 会客厅 → 东翼钥匙卡 |
| 二 | 东翼 | 检查室（缺器官的尸体）→ 血液实验室 → 候诊室 → 更衣室拿腕带 Lv1，Chunk 登场 → 会议室腐蚀剂 → 首席研究员办公室 | **日石英** + 车库密码；Victor 剧情宣告第二阶段 |
| 三 | 两翼重走 | Lv1 门 → 管理员室（第二安全屋）→ 车库人工肺 / 冷藏室人工心 → 检查室换 Lv2 → 隔离病区 Lv3 → 护送 Emily | **星石英**，回到大厅 |

### 2.3 锁钥依赖树

一共近 20 种门控条件，我把它们当成关卡的“依赖树”来读：

- **钥匙卡（西 / 东）**：第一阶段，用两道门禁保证玩家必然先进西翼。
- **三级腕带（Lv1 / Lv2 / Lv3）**：第二、三阶段。Lv1 门在两翼一共 4 扇，有的放在第一次探索的必经之路上（提前给目标），有的正好在拿到关键道具后的回程路上。到玩家拿到 Lv1 时，这种门已经见过 3 次以上，伏笔已经埋足。
- **单向门（4 扇）**：全部是“从深处回到枢纽”的捷径，典型的 RE 箱庭解锁节奏。
- **物品钥匙**：红宝石、食品储藏室钥匙、扳手、腐蚀剂、人工心 / 肺等，把支线串进主线。

完整的钥匙 → 获得地点 → 打开对象表见 [参考文档第 4 节](research/疗养院白盒参考.md#4-锁与钥匙门控结构确认)，所有连接和锁在 [`data/connections.csv`](data/connections.csv)。

### 2.4 可以借鉴的设计手法

1. **信息控制**：西南走廊先是一个 T 形路口，右边是单向门，昏暗壁灯把玩家往左引；之后连续三个直角弯制造视觉死角，途中一定会路过上锁的会客厅。玩家同时拿到“确定”（地图、上锁的门）和“不确定”（弯道后面有什么）的信息。
2. **恐惧循环**：声音 → 想象 → 看见 → 行动。厨房门外先听到剁肉声；车库反常地安静，然后推土机破墙。
3. **峰终定律**：特殊敌人分散在不同区域并反复出现。主厨在西翼三个阶段都会出现，歌手几乎总在捷径解锁时再遇到，Chunk 的巡逻路线横穿第二阶段主线，最后由 The Girl 收尾。
4. **把敌人当作建筑**：固定位置的敌人起引导作用。餐厅后走廊的僵尸把视线引向左侧缺口，2F 出现的僵尸提示“上面有路”。
5. **克制的安全屋**：存档点只放在阶段转换的位置（警卫室、管理员室），配合空间序列的情绪转换。
6. **奖励节奏**：变强手段（酒吧手枪、会客厅钱币、血液实验室的采血器）出现在难度刚好升一级的时候，风险略高于玩家当时的能力。
7. **拓扑设计**：候诊室是“8 字形”拓扑，可以绕两个环躲避盲人僵尸。

## 三、白盒管线

```
 攻略地图坐标 + 连接 + 门锁
            │  （整理、换算成米）
            ▼
 data/care_center_layout.json + connections.csv
            │  unity_whitebox/Tools/build.py
            │  楼层对齐 · 墙体去重 · 按连接开门洞 · 楼梯生成 · overrides.json 手动校正
            ▼
 几何 JSON ── flatten.py ──▶ Unity：CareCenterWhiteboxGenerator（编辑器菜单一键生成）
            │
            └─ make_ue_json.py（加英文标签）──▶ UE 5.8：AWBLevelBuilder（C++ ProceduralMesh）
                                                 └─ make_level.py 无界面生成关卡
```

生成结果：4 层、106 个房间、1174 段墙、106 个门洞、7 组楼梯、16 个标记点（存档点、电梯、梯子、出生点等）。

### 3.1 Python 数据层（`unity_whitebox/Tools/`）

- `build.py`：用 shapely 把房间多边形对齐到统一坐标，合并相邻房间的共用墙，按 `connections.csv` 在共用墙上开门洞（单开 1.2 m、双开 2 m），生成楼梯和电梯、梯子等标记。2F、3F 和 1F 的对齐系数单独标定（例如 2F 实测 ≈ 0.119 m/px，以 1F 为基准做 x1.101 / y1.095 缩放加平移）。
- 可选的 `overrides.json` 用来逐项手动校正：门在墙上的位置和宽度、楼梯起止点和是否 U 形、中央大楼梯形式等。
- `flatten.py`：转成 Unity `JsonUtility` 能直接读的扁平结构。

### 3.2 Unity 白盒（`unity_whitebox/Assets/RE9Whitebox/`）

- `Editor/CareCenterWhiteboxGenerator.cs`：菜单 `Tools > RE9 Whitebox > Generator / Quick Regenerate`，生成地面、墙体、门洞、楼梯、天花板、3D 房间标签、门锁标签和氛围灯；按区域着色（候诊室红光等）；支持批处理模式导出俯视图和人视截图。
- `Runtime/WhiteboxFPSController.cs`：用来跑流程的第一人称控制器。
- 风格参考了视频里的 UE 白盒：橙色网格墙、深灰网格地面。

### 3.3 UE 5.8 白盒（`ue_whitebox/`）

- `AWBLevelBuilder`（C++）：读取 JSON，每层生成一个碰撞网格和一个装饰网格（ProceduralMeshComponent），在构造时自动生成，Details 面板有 **Rebuild** 按钮；层高、墙厚、门高、踏步高、是否生成天花板 / 标签 / 氛围灯、上锁门是否阻挡、只生成某几层，都能在面板里调。
- `AWBCharacter`：模板小人染成橙色，WASD 移动、Shift 跑、Ctrl/C 蹲、Space 跳、F 手电、V 切换第一 / 第三人称。
- `AWBGameMode`：让角色从 Grace 的起点出生。
- `Tools/make_level.py` + `build_headless.bat`：命令行编译模块并无界面生成关卡 `/Game/RE9Whitebox/Maps/CareCenter_Whitebox`，不用打开编辑器。

## 四、白盒截图

| | |
| --- | --- |
| ![中央大厅北望](media/unity_eye_1F_central_hall_north.jpg) | ![中央大厅南望](media/unity_eye_1F_central_hall_south.jpg) |
| **1F 中央大厅（北望中庭）**：两侧挑空墙和大楼梯位置，玩家的第一个枢纽。 | **1F 中央大厅（南望）**：南侧延伸段连接警卫室和电梯走廊。 |
| ![西走廊](media/unity_eye_1F_west_corridor.jpg) | ![餐厅](media/unity_eye_1F_dining.jpg) |
| **1F 西走廊**：连续直角弯和视觉死角。 | **1F 餐厅**：西翼第一个开阔“前景空间”。 |
| ![候诊室](media/unity_eye_1F_waiting_room.jpg) | ![画廊](media/unity_eye_2F_gallery.jpg) |
| **1F 候诊室**：东翼的红光区域，8 字形拓扑。 | **2F 画廊走廊**：右侧栏杆俯瞰中央大厅挑空，单向门通回大厅。 |
| ![护士走廊](media/unity_eye_2F_nurses_corridor.jpg) | ![UE 白盒](media/ue_grace_start.jpg) |
| **2F 护士走廊**：Grace 开场的病房区。 | **UE 5.8**：第三人称角色在 Grace 起点。 |

## 五、已知待校正项

数据来自攻略地图，地图会把多层空间压在一张平面上，所以下面这些地方目前是推测，需要对照实机录像逐个校正：

- **中央大厅大楼梯的形式**：目前按两侧直跑楼梯处理，实际可能是弧形楼梯。
- **门洞的具体位置**：数据只记录“两个房间相连”，门洞默认放在共用墙中点，需要逐个对照实机调整（`overrides.json` 已预留接口）。
- **东南楼梯**：1F 和 2F 的楼梯间对不齐，目前只生成了下半段。
- **西南走廊 ↔ 西南楼梯**：数据里两者不相邻，需要确认真实连接方式。
- **整体尺度**：比例是按走廊宽度反推的估算值，下一步打算用实机截图里的门（约 2.1 m）做一次统一修正。
- **车库高差**：视频里说“往下进入车库”，车库可能比 1F 低一截，白盒里还没有做。

## 六、目录结构

```
01-re9-breakdown/
├── README.md                 本页
├── research/                 研究文档：参考资料汇总、B 站视频笔记
├── data/                     结构化数据：房间多边形、连接与门锁、合并 JSON
├── floorplans/               重新描摹的四层示意平面（PNG + SVG）
├── media/                    白盒截图
├── unity_whitebox/
│   ├── Tools/                Python 数据管线（build.py / flatten.py / preview.py）
│   └── Assets/RE9Whitebox/   Unity 生成器、运行时脚本、数据、标签着色器
└── ue_whitebox/              UE 5.8 C++ 项目（只含源码、配置、数据和脚本）
```

## 七、如何运行

**重新生成数据**（需要 Python 3、numpy、shapely、mapbox_earcut）：

```bash
cd unity_whitebox/Tools
python build.py out.json                 # 默认读取 ../../data/
python flatten.py out.json ../Assets/RE9Whitebox/Data/care_center_whitebox.json
python ../../ue_whitebox/Tools/make_ue_json.py ../Assets/RE9Whitebox/Data/care_center_whitebox.json ../../ue_whitebox/Data/care_center_whitebox_ue.json
```

**Unity**（6000.3，内置渲染管线）：把 `unity_whitebox/Assets/RE9Whitebox/` 拷进任意 Unity 项目，菜单 `Tools > RE9 Whitebox > Generator` 生成。

**UE 5.8**：项目依赖第三人称模板里的 Manny 角色、动画蓝图和 LevelPrototyping 网格材质，这些引擎自带资源没有放进仓库。用 UE 5.8 新建一个第三人称 C++ 模板项目，把 `ue_whitebox/` 里的 `Source/`、`Config/`、`Data/`、`Tools/` 和 `.uproject` 覆盖进去，然后运行 `Tools/build_headless.bat`（里面的引擎路径按本机修改）。项目路径最好用纯英文，中文路径可能让 UBT 和着色器编译出错。

## 八、来源与说明

- Evil Resource 交互地图（房间、连接、门锁、物品和敌人）：<https://www.evilresource.com/resident-evil-requiem/maps/rhodes-hill-care-center>
- PowerPyx Care Center / Basement 全收集攻略（流程顺序、谜题、钥匙）
- AOL 转载评测《Rhodes Hill Is the Ultimate RPD Remake》（设计分析）
- B 站 龙孑酱《【关卡白盒】万字拆解 | 为什么疗养院是生化9中的神级关卡？？》：<https://www.bilibili.com/video/BV1QE586kEhE/>。设计手法部分很大程度上参考了这期视频，视频笔记是我自己的整理，观点归原作者。
- 完整来源列表见 [参考文档第 10 节](research/疗养院白盒参考.md#10-来源)。

本项目仅用于个人学习与作品展示，与 Capcom 无关。《生化危机》及相关名称、角色归 Capcom 所有；仓库中不含任何游戏原版资源。
