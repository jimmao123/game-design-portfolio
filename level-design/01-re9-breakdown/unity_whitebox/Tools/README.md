# RE9 疗养院白盒：数据管线

1. `python build.py out.json`：从 `../../data/` 的 care_center_layout.json + connections.csv 生成米制几何（楼层对齐、墙去重、门洞、楼梯）。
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
3. Unity：Tools > RE9 Whitebox > Generator... > 生成。
