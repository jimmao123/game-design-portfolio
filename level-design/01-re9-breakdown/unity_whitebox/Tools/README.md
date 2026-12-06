# RE9 疗养院白盒：数据管线

1. `python build.py out.json`：从 `src/`（或环境变量 `RE9_SRC` 指定的目录）的 care_center_layout.json + connections.csv 生成米制几何（楼层对齐、墙去重、门洞、楼梯）。
   同目录下可选 `overrides.json` 用来校正：
   ```json
   {
     "floor_transform": {"2F": [1.101, 19.15, 1.095, -6.73]},
     "doors": {"1F|Central Hall|Courtyard": {"t": 0.5, "width": 2.4}},
     "stairs": {"1F|North West Stairway": {"start": [x, z], "end": [x, z], "width": 1.6, "uturn": true}},
     "grand_stair": [{"start": [x, z], "end": [x, z], "width": 2.0, "uturn": false}]
   }
   ```
   door key = `楼层|房间A|房间B`（与 JSON 里 doors[].key 一致），t = 门中心在所在墙段上的位置(0..1)。
2. `python flatten.py out.json ../Assets/RE9Whitebox/Data/care_center_whitebox.json`：转成 Unity JsonUtility 能读的格式。
3. `python furnish.py flat.json out.json`：按房间类型生成家具/遮挡、引导光源和敌人占位，关键位置的手工布置在 `interiors.json`（`at` 为房间包围盒比例，`xz` 为绝对坐标，`door`+`off` 为贴门放置）。把结果复制到 `../Assets/RE9Whitebox/Data/care_center_whitebox.json`。
4. Unity：Tools > RE9 Whitebox > Generator... > 生成（或 batchmode `-executeMethod RE9Whitebox.CareCenterWhiteboxGenerator.BatchGenerate -force-d3d11`）。
5. 流程视频：`bash render_walkthrough.sh [每N帧预览] [宽] [高]` → `python compose_walkthrough.py`。路线在 `walkthrough_route.json`，每站可写 `unlock`（开锁的门，锁着的门在寻路里不可通行）和 `lights`（开灯的灯组）。
