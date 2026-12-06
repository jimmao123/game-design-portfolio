# -*- coding: utf-8 -*-
"""把 平面图/make_plans.py 的房间、门、道具坐标导出成 Godot 白盒用的 data/level.json。

坐标约定：平面图单位米，x 向东，y 向南；Godot 中 X = x，Z = y，Y 向上。
楼层标高：B1 = -4.5，1F = 0，2F = +5.0（文档“白盒尺度规范”）。

改布局：改 make_plans.py 的 FLOORS，然后运行
    python tools/export_level.py
本文件只补平面图里没有的 3D 信息（层高、合并关系、门的逻辑、楼梯、护栏、地标、敌人占位）。
白盒为了能走通而对平面图做的修正都集中在 OVERRIDES 里，并写明原因。
"""
import os, sys, json, math

HERE = os.path.dirname(os.path.abspath(__file__))
PROJ = os.path.dirname(HERE)
ROOT = os.path.dirname(PROJ)
sys.path.insert(0, os.path.join(ROOT, "平面图"))
import make_plans  # noqa: E402

LEVEL = {"B1": -4.5, "1F": 0.0, "2F": 5.0}

# ---------------------------------------------------------------- 房间补充信息
EXTRA_ROOMS = {  # 平面图没画、白盒需要的空间
    "1F": [("", "stair", ("r", 43, -12, 45, -10))],   # 作品升降机井穿过 1F
}

ROOM_NAMES = {
    ("1F", "#5"): "清洁间", ("1F", "#9"): "化石大厅", ("1F", "#19"): "海洋馆",
    ("2F", "#5"): "化石栈道", ("2F", "#10"): "演讲厅", ("1F", "#10"): "标本长廊", ("1F", "#12"): "标本长廊",
    ("2F", "#4"): "化石栈道", ("2F", "#15"): "东翼 2F 走廊",
    ("1F", "#26"): "员工后廊", ("1F", "#32"): "员工走廊", ("1F", "#33"): "员工走廊", ("1F", "#28"): "员工后廊", ("B1", "#15"): "地下走廊", ("B1", "#16"): "地下走廊", ("B1", "#17"): "地下走廊",
    ("B1", "#2"): "货运通道", ("B1", "#3"): "货运通道", ("B1", "#8"): "货运通道", ("B1", "#9"): "货运通道",
}

ROOM_OVERRIDES = {
    # 需要临时修正平面图时写在这里：("楼层", 房间键): {"shape": (...)}。11-08 起平面图本身已修好，暂时为空。
}

# B1 东南段（发电机房旁“下 3 级台阶”之后）整体比 B1 低 0.54 m：3 级 × 18 cm
B1_STEP = -0.54
ROOM_DZ = {("B1", k): B1_STEP for k in ["#2", "#3", "#8", "#9", "收货间", "卸货平台", "#11", "冷藏标本库", "出口货梯"]}

ROOM_DZ[("1F", "器材室")] = -0.36

# 同组内的房间之间不生成隔墙（无名连接段与它连着的房间）
GROUPS = {
    "1F": [["化石大厅", "#9", "圆厅", "#19", "海洋馆"], ["标本长廊", "#10", "#12", "标本龛"], ["员工后廊", "装箱间", "员工休息室", "#26", "#28"], ["员工走廊", "#32", "#33"]],
    "2F": [["圆厅回廊", "化石大厅（挑空）", "化石栈道", "#4", "#5", "#10", "演讲厅"], ["东翼 2F 走廊", "#15", "沉船展厅（挑空）"]],
    "B1": [["#2", "#3", "#8", "#9"], ["地下走廊", "锅炉间", "#15", "#16", "#17", "检修管沟"]],
}
# 嵌在大房间里面、最后处理的房间（楼梯井、升降机井）
INNER = {"1F": ["下B1", "#35"], "2F": ["#17"], "B1": ["#11"]}

# 层高（离本层地面的高度，米）。None = 不做天花板（挑空 / 楼梯井）
CEIL = {
    "1F": {"安保室": 2.8, "衣帽间": 2.8, "标本龛": 3.5, "员工走廊": 2.4, "#5": 2.4, "收发室": 2.8, "员工后廊": 2.8, "装箱间": 3.3, "员工休息室": 2.8, "票务室": 2.4, "器材室": 3.36, "珍本室": 2.5, "#26": 2.8, "#28": 2.8, "#32": 2.4, "#33": 2.4,
           "售票大厅": 4.75, "礼品店": 3.5, "化石大厅": None, "#9": 3.5, "#10": 3.5, "标本长廊": 3.5,
           "#12": 3.5, "暗房": 3.0, "储藏间": 3.0, "剥制工作室": 3.5, "员工楼梯": None, "圆厅": None,
           "下B1": None, "#19": 3.5, "海洋馆": 4.75, "沉船展厅": None, "咖啡厅": 3.0, "厨房": 3.0,
           "东侧楼梯": None, "#35": None},
    "2F": {"圆厅回廊": 7.0, "化石大厅（挑空）": 4.5, "员工楼梯": 3.5, "化石栈道": 4.5, "#4": 4.5, "#5": 3.5,
           "鸟类馆": 4.5, "昆虫标本室": 3.5, "档案室": 3.0, "演讲厅": 6.0, "#10": 3.5, "行政走廊": 2.8,
           "馆长办公室": 3.0, "修复室": 3.0, "东翼 2F 走廊": 3.0, "#15": 3.0, "沉船展厅（挑空）": 4.5, "东侧楼梯": 3.5, "#17": 3.0},
    "B1": {"上1F": None, "管道间": 2.6, "地下走廊": 2.6, "#2": 2.6, "#3": 3.4, "藏品库房": 3.5, "洗消间": 2.5, "发电机房": 3.5,
           "收货间": 3.5, "#8": 2.6, "#9": 3.4, "卸货平台": 7.0, "#11": None, "冷藏标本库": 3.0, "锅炉间": 3.6, "#15": 2.6, "#16": 2.6, "#17": 2.6, "出口货梯": 2.8, "检修管沟": 1.3},
}
WALL_TOP = {"1F": 4.98, "B1": 4.48}           # 1F 墙一直到 2F 楼板；B1 楼梯井/升降机井的墙到 1F 楼板
WALL_SPECIAL = {("1F", "下B1"): 1.1, ("B1", "卸货平台"): 7.0}
NO_FLOOR = {("1F", "下B1"), ("1F", "#35"), ("2F", "化石大厅（挑空）"), ("2F", "沉船展厅（挑空）"), ("2F", "员工楼梯"), ("2F", "东侧楼梯"),
            ("2F", "#17")}
HOLES = {"1F": [(-2, -3, 2, 2), (15, -4.3, 20.5, 6)], "2F": [(43, -12, 45, -10)], "B1": [(25.6, -1.5, 28, 0.5)]}
WALL_ZONE = {("1F", "员工楼梯"): "oldst", ("2F", "员工楼梯"): "oldst", ("1F", "东侧楼梯"): "newst",
             ("2F", "东侧楼梯"): "newst", ("1F", "下B1"): "old", ("B1", "上1F"): "b1", ("1F", "#35"): "newst",
             ("2F", "#17"): "newst", ("B1", "#11"): "b1", ("2F", "化石大厅（挑空）"): "old", ("2F", "沉船展厅（挑空）"): "new", ("B1", "收货间"): "save"}
FLOOR_ZONE = {"save": "old", "stair": "oldst"}
POWER = {  # 每个房间灯光属于哪一路供电；start = 一直有电，save = 存档室常亮
    "1F": {"售票大厅": "start", "衣帽间": "start", "礼品店": "start", "员工走廊": "start", "安保室": "save",
           "#5": "start", "#32": "start", "#33": "start", "圆厅": "start", "票务室": "start", "下B1": "east", "暗房": "save", "咖啡厅": "save",
           "#19": "east", "海洋馆": "east", "沉船展厅": "east", "厨房": "east", "东侧楼梯": "east", "#35": "none"},
    "2F": {"演讲厅": "east", "#10": "east", "行政走廊": "east", "馆长办公室": "east", "修复室": "east",
           "东翼 2F 走廊": "east", "#15": "east", "沉船展厅（挑空）": "east", "东侧楼梯": "east", "#17": "none"},
    "B1": {},
}
POWER_DEFAULT = {"1F": "west", "2F": "west", "B1": "b1"}

# ---------------------------------------------------------------- 门的逻辑
# (楼层, x, y) -> 门信息。平面图里的每扇门都必须在这里出现（漏写会报错）。
KEYNAME = {"staff": "员工钥匙", "green": "绿卡", "blue": "蓝卡", "gold": "金卡", "crow": "撬棍", "crank": "曲柄"}
DOORS = {
    ("1F", -10, 21.9): {"id": "d_security", "h": 2.0},
    ("1F", -3.5, 21): {"id": "d_cloak", "h": 2.0},
    ("1F", 10, 21): {"id": "d_gift_staff", "label": "礼品店员工门", "h": 2.0},
    ("1F", 6, 14): {"id": "d_gift_shutter", "label": "礼品店卷帘", "shutter": True},
    ("1F", 0, 9): {"id": "d_ticket_boards", "label": "圆厅大门", "w": 2.0, "swing": 1},
    ("1F", 0, -9.0): {"id": "d_mail_front", "label": "收发室门（从收发室一侧打开）"},
    ("1F", 0, -14.4): {"id": "d_mail_back"},
    ("1F", -9.8, 0): {"id": "d_fossil_crouch", "label": "西翼 · 化石大厅", "shutter": True, "cut": False, "lamp": True},
    ("1F", -31, 6): {"id": "d_fossil_west"},
    ("1F", -38.4, -1): {"id": "d_darkroom", "label": "暗房（存档）"},
    ("1F", -38.4, 3.6): {"id": "d_storage_boards", "label": "储藏间"},
    ("1F", -27, -10): {"id": "d_taxidermy"},
    ("1F", -23, -14.4): {"id": "d_taxidermy_back", "swing": 1, "label": "剥制工作室后门"},
    ("1F", -28, -8.8): {"id": "d_green", "label": "员工楼梯 · 绿卡门"},
    ("1F", 9.8, 0): {"id": "d_east_shutter", "power": "west", "label": "通往东翼海洋馆\n恢复西翼供电后开启", "shutter": True, "cut": False},
    ("1F", 27, 1): {"id": "d_ship"},
    ("1F", 36, -5): {"id": "d_cafe_boards", "label": "咖啡厅"},
    ("1F", 31, -10.5): {"id": "d_cafe_kitchen"},
    ("1F", 20, -15.2): {"id": "d_fire_shutter", "label": "厨房防火卷帘", "shutter": True},
    ("1F", 41.2, 5): {"id": "d_blue", "swing": -1, "label": "东侧楼梯 · 蓝卡门"},
    ("1F", 0, 3): {"id": "d_b1_shutter", "power": "east", "label": "通往地下\n恢复东翼供电后开启", "shutter": True, "h": 1.1},
    ("1F", 4, 24.6): {"id": "d_closet", "label": "清洁间", "h": 2.0},
    ("1F", -31, 0.5): {"id": "w_niche", "label": "标本龛观察窗", "h": 1.5, "sill": 0.9},
    ("1F", -2.6, 17): {"id": "w_cloak", "label": "衣帽间小窗", "h": 1.0, "sill": 1.1},
    ("1F", 31, -12.0): {"id": "w_hatch", "label": "送餐窗", "h": 1.0, "sill": 1.0},
    ("1F", -1.5, -14.4): {"id": "w_mail", "label": "收发室递件窗", "h": 1.0, "sill": 1.0},
    ("1F", -6, 13): {"id": "d_booth", "label": "票务室", "h": 2.0},
    ("1F", -6, 14.3): {"id": "w_booth", "label": "售票窗", "h": 1.0, "sill": 1.0},
    ("1F", -12, -14.4): {"id": "d_gear", "label": "器材室"},
    ("1F", -38.4, -6.2): {"id": "d_rare", "label": "珍本室", "h": 2.1},
    ("1F", 41.4, 2.0): {"id": "d_cabin", "label": "船长舱舷门", "h": 1.9, "swing": -1},
    ("2F", -27.8, -4): {"id": "d_stair_2f", "swing": -1},
    ("2F", -31, 3): {"id": "d_bird_w"},
    ("2F", -35, 8): {"id": "d_insect_a", "opens_on": "west"},
    ("2F", -30, 8): {"id": "d_insect_b"},
    ("2F", -20, -2): {"id": "drop_railing", "drop": True},
    ("2F", -9.8, -2.5): {"id": "d_ring_west", "power": "west", "label": "通往化石栈道\n恢复西翼供电后开启", "shutter": True, "cut": False},
    ("2F", -39, -2): {"id": "d_archive_crank", "label": "档案室手摇卷帘", "shutter": True},
    ("2F", -34, -6.5): {"id": "d_archive_push", "label": "档案柜（可推开）"},
    ("2F", 10.9, 0): {"id": "d_ring_east", "power": "east", "label": "通往东翼演讲厅\n恢复东翼供电后开启", "shutter": True, "cut": False},
    ("2F", 20, -6): {"id": "d_gold_admin", "label": "行政走廊 · 金卡门"},
    ("2F", 29, -7.2): {"id": "d_office"},
    ("2F", 37, -8.5): {"id": "d_office_side", "label": "馆长办公室侧门"},
    ("2F", 39.5, -3): {"id": "d_restore_s", "label": "修复室", "swing": -1},
    ("2F", 27, 3.3): {"id": "d_lecture_e", "label": "演讲厅东门", "swing": 1, "angle": 165.0},
    ("2F", 41.2, 5): {"id": "d_eaststair_2f"},
    ("2F", 37.2, 5): {"id": "w_stair_e", "label": "东侧楼梯观察窗", "h": 1.4, "sill": 0.9},
    ("2F", 31, -5): {"id": "w_office", "label": "馆长办公室观察窗", "h": 1.4, "sill": 0.9},
    ("2F", 44, -10): {"id": "d_lift_2f", "lift": "lift", "label": "作品升降机"},
    ("B1", 0, 3): {"id": "d_b1_stair_bottom", "swing": 1, "angle": 172.0, "h": 2.3},
    ("B1", -28, 4): {"id": "d_storage_room"},
    ("B1", 5.5, 3): {"id": "d_decon_gold", "label": "洗消间 · 金卡门"},
    ("B1", 8, -1): {"id": "d_gen"},
    ("B1", -28, 7.8): {"id": "d_duct", "label": "检修管沟", "shutter": True, "h": 1.2, "cut_depth": 0.5},
    ("B1", 13.0, 5): {"id": "d_steps", "h": 2.2, "note": "门后下 3 级台阶（0.54 m）"},
    ("B1", 32, 13): {"id": "d_dock_gate", "gap": 0.2, "dz": B1_STEP, "power": "b1", "label": "通往卸货平台\n恢复地下供电后开启", "shutter": True},
    ("B1", 37, -4): {"id": "d_receiving", "dz": B1_STEP},
    ("B1", 16, -0.5): {"id": "d_pipe_w", "label": "管道间西门"},
    ("B1", 28, -0.5): {"id": "d_pipe_e", "label": "管道间东门", "dz": B1_STEP},
    ("B1", 12, 3): {"id": "w_gen", "label": "发电机房观察窗", "h": 1.1, "sill": 1.0},
    ("B1", 14, 8.5): {"id": "w_cold_w", "label": "冷藏标本库观察窗", "h": 1.1, "sill": 1.0, "dz": B1_STEP},
    ("B1", 28, 8.5): {"id": "w_cold_e", "label": "冷藏标本库观察窗", "h": 1.1, "sill": 1.0, "dz": B1_STEP},
    ("B1", 21, 12): {"id": "d_cold", "dz": B1_STEP},
    ("B1", 28, 6.2): {"id": "d_cold_e", "dz": B1_STEP, "label": "冷藏标本库东门"},
    ("B1", 46, 24): {"id": "d_exit_lift", "dz": B1_STEP, "power": "exit", "label": "出口货梯", "shutter": True},
    ("B1", 44, -10): {"id": "d_lift_b1", "dz": B1_STEP, "lift": "lift", "label": "作品升降机"},
}

# ---------------------------------------------------------------- 道具与可交互物
PLAQUE = ("“灰港号”蒸汽货轮\n\n1911 年 10 月 27 日夜，在灰港外海触礁沉没。\n"
          "船体残骸与船长舱于 1958 年 6 月 3 日打捞上岸，现陈列于沉船展厅。")
INDEX_CARD = ("鸟类部 · 临时寄存\n\n馆长的门禁卡（金）暂存档案室密集架，\n4 号和 5 号架之间的过道里。\n\n"
              "——开卷帘的曲柄在修复室。")
GEN_SIGN = ("柴油：地下藏品库房领取　钥匙：馆长办公室保管\n\n备用发电机 · 启动步骤\n\n1. 加注燃料\n2. 插入启动钥匙\n3. 打开燃油阀\n4. 拉下启动杆\n\n启动后噪音很大，请佩戴耳罩。")
GUIDE_MAP = ("灰港自然历史博物馆 · 导览\n\n西翼（老馆）　化石大厅　标本长廊　鸟类馆（二层）　昆虫标本室（二层）\n"
             "东翼（新馆）　海洋馆　沉船展厅　演讲厅（二层）　修复室（二层）\n"
             "地下　藏品库房　发电机房（洗消间后）　卸货平台\n\n"
             "夜班须知：全馆停电时，依次检查西翼、东翼配电箱及地下备用发电机。\n"
             "圆厅主楼梯通二层回廊；回廊两侧卷帘随各翼供电开启。货运电梯位于地下卸货平台。")
WEST_MAP = ("西翼 · 员工通道图\n\n一层　化石大厅　标本长廊　暗房　储藏间　剥制工作室　员工楼梯（绿卡）\n"
            "二层　化石栈道　鸟类馆（配电箱）　昆虫标本室　档案室\n\n"
            "档案室卷帘为手摇式。")

ITEMS = {  # (楼层, 平面图名称) -> 信息；平面图里的每个道具点都必须出现
    ("1F", "员工钥匙"): {"id": "key_staff", "kind": "pickup", "give": "员工钥匙", "table": True, "support": 1, "at": (-2.6, 17.45)},
    ("1F", "撬棍"): {"id": "key_crowbar", "kind": "pickup", "give": "撬棍", "table": True},
    ("1F", "绿卡"): {"id": "key_green", "kind": "pickup", "give": "绿卡", "table": True, "support": 1, "at": (-1.7, -9.9), "note": "绿卡背面贴着手写标签：员工区通用。"},
    ("1F", "供电面板 0/3"): {"id": "panel", "kind": "panel", "name": "供电状态面板"},
    ("1F", "铭牌"): {"id": "clue_plaque", "kind": "clue", "name": "铭牌", "text": PLAQUE, "at": (26.2, 5.0), "yaw": -135},
    ("1F", "蓝卡（船长舱）"): {"id": "safe", "kind": "safe", "name": "船长舱密码箱", "give": "蓝卡", "code": "1027", "hint": "箱盖上刻着一行字：谨记灰港号沉没之夜。", "note": "里面是一张蓝卡，正面烫着一只船锚。",
                         "at": (42.2, 0), "yaw": -90},
    ("1F", "霰弹枪"): {"id": "weapon_shotgun", "kind": "pickup", "give": "霰弹枪", "table": True, "cat": "gun"},
    ("1F", "弹药"): {"id": "ammo_storage", "kind": "pickup", "give": "手枪弹 ×4", "cat": "ammo"},
    ("2F", "西翼配电"): {"id": "power_west", "kind": "power", "power": "west", "name": "西翼配电箱", "at": (-44.6, -0.4), "yaw": 90},
    ("2F", "索引卡"): {"id": "clue_index", "kind": "clue", "name": "索引卡", "text": INDEX_CARD, "table": True, "at": (-41.3, -1.3)},
    ("2F", "腰包（展柜）"): {"id": "case_insect", "kind": "showcase", "give": "腰包（+2 格）", "name": "展柜"},
    ("2F", "金卡（密集架）"): {"id": "key_gold", "kind": "pickup", "give": "金卡", "note": "金卡背面贴着一张标签：“馆长办公室（演讲厅北门，发电机的启动钥匙在那儿）／地下 · 洗消间”。"},
    ("2F", "启动钥匙"): {"id": "key_start", "kind": "pickup", "give": "启动钥匙", "table": True, "support": 1, "at": (35.8, -10.9), "note": "钥匙牌上写着：备用发电机。"},
    ("2F", "曲柄"): {"id": "key_crank", "kind": "pickup", "give": "曲柄", "table": True, "note": "曲柄一头是方榫。"},
    ("2F", "东翼配电"): {"id": "power_east", "kind": "power", "power": "east", "at": (44.6, -4.6), "yaw": -90, "need": "保险丝",
                     "name": "东翼配电箱"},
    ("2F", "保险丝"): {"id": "key_fuse", "kind": "pickup", "give": "保险丝", "table": True, "support": 1, "at": (18.5, -1.2), "note": "管身印着：60 A。"},
    ("B1", "燃料（密集架后）"): {"id": "key_fuel", "kind": "pickup", "give": "柴油", "at": (-37.0, 8.4), "note": "一桶柴油。发电机用得上。"},
    ("B1", "地下配电"): {"id": "generator", "kind": "generator", "power": "b1", "name": "发电机启动台", "at": (12.0, -4.0), "yaw": 180},
    ("B1", "出口货梯"): {"id": "exit", "kind": "exit", "name": "出口货梯", "dz": B1_STEP},
}
EXTRA_ITEMS = [
    {"id": "guide_map", "floor": "1F", "x": 1.9, "y": 6.0, "kind": "clue", "name": "导览图", "text": GUIDE_MAP, "table": True, "support": 2},
    {"id": "west_map", "floor": "1F", "x": -27.4, "y": -5.4, "kind": "clue", "name": "员工通道图", "text": WEST_MAP, "table": True, "support": 1},
    {"id": "gen_sign", "floor": "B1", "x": 9.6, "y": 3.35, "kind": "clue", "name": "操作牌", "text": GEN_SIGN},
    {"id": "archive_log", "floor": "2F", "x": -34.45, "y": -7.5, "kind": "clue", "name": "寄存登记", "table": True, "support": 1,
     "text": "档案室 · 寄存登记\n\n10 月 25 日　鸟类部　馆长门禁卡（金）一张。\n位置写在鸟类部的索引卡上（卷帘外面左手的小桌）。\n\n手轮摇一次，换开下一条过道。一次只开一条。"},
    {"id": "ammo_closet", "floor": "1F", "x": 3.4, "y": 26.0, "kind": "pickup", "give": "手枪弹 ×4"},
    {"id": "ammo_freight", "floor": "B1", "dz": B1_STEP, "x": 30.9, "y": 12.5, "kind": "pickup", "give": "手枪弹 ×6"},
    {"id": "key_showcase", "floor": "1F", "x": 40.3, "y": -10.4, "kind": "pickup", "give": "展柜钥匙", "table": True, "support": 1, "note": "挂绳上别着讲解员的胸牌。"},
    {"id": "east_map", "floor": "2F", "x": 41.5, "y": 2.95, "yaw": 0, "kind": "clue", "name": "东翼导览板",
     "text": "东翼二层\n\n修复室　　走廊拐角往北，短廊尽头\n演讲厅　　走廊西端\n馆长办公室　　演讲厅北门，经行政走廊（员工区）"},
    {"id": "guide_note", "floor": "1F", "x": -40.6, "y": 5.5, "kind": "clue", "name": "讲解员的便条", "table": True, "support": 0,
     "text": "讲解组\n\n展柜钥匙我又忘在咖啡厅了，挂绳上有胸牌。\n礼品店、化石大厅、船展、昆虫室的小展柜都是这一把。"},
    {"id": "herb_ticket", "floor": "1F", "x": -5.3, "y": 15.3, "kind": "pickup", "give": "绿色草药"},
    {"id": "ammo_pipe", "floor": "B1", "x": 21.5, "y": -1.05, "kind": "pickup", "give": "手枪弹 ×4"},
    {"id": "work_note", "floor": "1F", "x": -23.4, "y": -9.6, "kind": "clue", "name": "工作台便条", "table": True, "support": 0,
     "text": "绿卡夹在退件单里，送去收发室了（后门出去，走廊中间那间）。\n楼梯门要靠它，记得要回来。"},
    {"id": "dark_note", "floor": "1F", "x": -39.2, "y": -2.45, "kind": "clue", "name": "洗印登记", "table": True, "support": 1,
     "text": "暗房 · 洗印登记\n\n剥制工作室送来两卷，记在绿卡名下。\n卡在他们手上，用完记得送回票务室。"},
    {"id": "ammo_booth", "floor": "1F", "x": -9.2, "y": 12.0, "kind": "pickup", "give": "霰弹 ×4", "table": True, "support": 2},
    {"id": "pouch_gear", "floor": "1F", "dz": -0.36, "x": -15.6, "y": -13.4, "kind": "pickup", "give": "腰包（+2 格）", "table": True, "support": 1},
    {"id": "herb_gear", "floor": "1F", "dz": -0.36, "x": -16.2, "y": -11.2, "kind": "pickup", "give": "绿色草药", "table": True, "support": 0},
    {"id": "ammo_rare", "floor": "1F", "dz": 0.36, "x": -41.6, "y": -5.4, "kind": "pickup", "give": "手枪弹 ×8", "table": True, "support": 2},
    {"id": "rare_note", "floor": "1F", "dz": 0.36, "x": -41.6, "y": -7.3, "kind": "clue", "name": "借阅登记", "table": True, "support": 1,
     "text": "珍本室 · 借阅登记\n\n10 月 2 日　馆长　海图一册　未还\n10 月 9 日　修复室　曲柄一根（档案室卷帘用）　未还\n\n外借人请把蓝卡交回船长舱展区。"},
    {"id": "patrol_note", "floor": "2F", "x": 1.7, "y": 8.25, "kind": "clue", "name": "巡更本", "table": True, "support": 1,
     "text": "夜班巡更本\n\n22:00　圆厅、回廊正常。\n23:10　标本师来借暗房的钥匙，没还。\n23:40　鸟类馆有动静，像翅膀拍玻璃。没敢进。\n00:05　跳闸。"},
    {"id": "ammo_ring", "floor": "2F", "x": 6.02, "y": -6.02, "yaw": -45, "kind": "pickup", "give": "手枪弹 ×4", "table": True, "support": 1},
    {"id": "herb_dark", "floor": "1F", "x": -41.5, "y": 0.6, "kind": "pickup", "give": "绿色草药"},
    {"id": "herb_cafe", "floor": "1F", "x": 40.4, "y": -12.4, "kind": "pickup", "give": "绿色草药"},
    {"id": "herb_bird", "floor": "2F", "x": -44.4, "y": 7.4, "kind": "pickup", "give": "绿色草药"},
    {"id": "herb_storage", "floor": "B1", "x": -39.4, "y": 6.5, "kind": "pickup", "give": "绿色草药"},
    {"id": "herb_dock", "floor": "B1", "x": 26.9, "y": 6.0, "dz": B1_STEP, "kind": "pickup", "give": "绿色草药"},
    {"id": "ammo_workshop", "floor": "1F", "x": -19.6, "y": -13.6, "kind": "pickup", "give": "手枪弹 ×6"},
    {"id": "ammo_bird", "floor": "2F", "x": -32.0, "y": 7.4, "kind": "pickup", "give": "手枪弹 ×8"},
    {"id": "shells_restore", "floor": "2F", "x": 44.4, "y": -3.6, "kind": "pickup", "give": "霰弹 ×4"},
    {"id": "spray_office", "floor": "2F", "x": 30.6, "y": -11.4, "kind": "pickup", "give": "急救喷雾"},
    {"id": "shift_note", "floor": "1F", "x": -11.0, "y": 19.3, "kind": "clue", "name": "交接班记录", "table": True, "support": 1,
     "text": "夜班交接\n\n全馆停电，备用电闸在三处，圆厅的导览图上写了顺序。\n圆厅大门不知被谁从售票大厅这一侧钉死了。礼品店和清洁间共用一把员工钥匙，我挂回衣帽间了。"},
    {"id": "closet_note", "floor": "1F", "x": 4.6, "y": 25.9, "kind": "clue", "name": "便条", "table": True, "support": 1,
     "text": "清洁班留言\n\n圆厅进门右手边的导览台上有全馆图，夜班须知也写在那里。\n别去碰售票大厅里那个人。"},
    {"id": "b1_map", "floor": "2F", "x": 33.0, "y": -10.4, "kind": "clue", "name": "地下示意图", "table": True,
     "text": "地下设备层 · 示意图（馆长室存档）\n\n圆厅楼梯 —— 地下走廊 —— 洗消间（金卡）—— 发电机房\n地下走廊西端：藏品库房（手摇密集架），西墙爬梯通一层暗房\n东段：货运通道 —— 卸货平台 —— 出口货梯（需发电机供电）"},
    {"id": "restore_log", "floor": "2F", "x": 37.6, "y": -4.1, "yaw": 90, "kind": "clue", "name": "工作日志",
     "text": "修复室 · 工作日志\n\n曲柄用完放回这张桌上。西翼二层档案室那道手摇卷帘（鸟类馆里）离了它开不了。\n馆长那张金卡也归档案室管，地下的读卡器只认它。"},
    {"id": "save_security", "floor": "1F", "x": -13.2, "y": 20.0, "kind": "save", "name": "打字机（存档）", "table": True},
    {"id": "save_dark", "floor": "1F", "x": -41.2, "y": -2.2, "kind": "save", "name": "打字机（存档）", "table": True},
    {"id": "save_receiving", "floor": "B1", "x": 44.2, "y": -6.6, "dz": B1_STEP, "kind": "save", "name": "打字机（存档）", "table": True},
    {"id": "save_cafe", "floor": "1F", "x": 39.6, "y": -12.0, "kind": "save", "name": "打字机（存档）", "table": True},
    {"id": "case_fossil", "floor": "1F", "x": -13.0, "y": 6.6, "kind": "showcase", "give": "手枪弹 ×10", "name": "展柜"},
    {"id": "case_gift", "floor": "1F", "x": 13.45, "y": 11.6, "kind": "showcase", "give": "霰弹 ×4", "name": "展柜"},
    {"id": "case_ship", "floor": "1F", "x": 44.2, "y": 3.9, "kind": "showcase", "give": "手榴弹", "name": "展柜"},
    {"id": "crank_archive", "floor": "2F", "x": -34.6, "y": -2.9, "kind": "shelves", "target": "archive",
     "name": "密集架手摇台"},
    {"id": "crank_storage", "floor": "B1", "x": -32.2, "y": 2.6, "yaw": 90, "kind": "shelves", "target": "storage",
     "name": "密集架手摇台"},
]

START = {"floor": "1F", "x": -12.3, "y": 23.3, "yaw": -25}

# ---------------------------------------------------------------- 工具
COL = {
    "wood": "#8a6a45", "rail": "#9c4426", "stairs": "#45454a", "landmark": "#d8d2c0", "bone": "#e8e0c8",
    "hull": "#4a3a32", "seat": "#4a4440", "gen": "#4a5246", "crate": "#6e5638", "shelf": "#707070",
    "water": "#2b4a5c", "pedestal": "#3e2c22", "divider": "#55473c",
}


def box(x0, y0, x1, y1, z0, z1, color, collide=True, name="", group="prop", yaw=0.0, alpha=1.0, floor=None):
    b = {"c": [round((x0 + x1) / 2, 3), round((y0 + y1) / 2, 3)], "s": [round(abs(x1 - x0), 3), round(abs(y1 - y0), 3)],
         "z": [round(z0, 3), round(z1, 3)], "yaw": yaw, "color": color, "collide": collide, "name": name,
         "group": group, "alpha": alpha}
    if floor:
        b["floor"] = floor
    return b


def seg_box(x0, y0, x1, y1, z0, z1, color, thick=0.08, collide=True, group="rail"):
    cx, cy = (x0 + x1) / 2, (y0 + y1) / 2
    ln = math.hypot(x1 - x0, y1 - y0)
    yaw = -math.degrees(math.atan2(y1 - y0, x1 - x0))  # Godot 绕 Y 轴：+X 转向 -Z 为正
    return {"c": [round(cx, 3), round(cy, 3)], "s": [round(ln, 3), thick], "z": [round(z0, 3), round(z1, 3)],
            "yaw": round(yaw, 3), "color": color, "collide": collide, "name": "", "group": group, "alpha": 1.0}


def rail(x0, y0, x1, y1, z, h=1.0):
    return seg_box(x0, y0, x1, y1, z, z + h, COL["rail"])


def ramp(c0, c1, a, b, za, zb, axis="y", guard=()):
    """楼梯：沿 axis（"x" 或 "y"）从 a 端（高 za）到 b 端（高 zb）；c0~c1 是横向范围。"""
    return {"x0": c0, "x1": c1, "a": a, "b": b, "za": za, "zb": zb, "axis": axis, "guard": list(guard)}


def slab(x0, y0, x1, y1, z, color=COL["stairs"]):
    return box(x0, y0, x1, y1, z - 0.2, z, color, group="stairs")


def room_key(name, idx):
    return name if name else f"#{idx}"


def shape_dict(shp):
    k = shp[0]
    if k == "r":
        x0, y0, x1, y1 = shp[1:]
        return {"type": "rect", "x0": x0, "y0": y0, "x1": x1, "y1": y1}
    if k == "c":
        return {"type": "circle", "cx": shp[1], "cy": shp[2], "r": shp[3]}
    if k == "ring":
        return {"type": "ring", "cx": shp[1], "cy": shp[2], "r0": shp[3], "r1": shp[4]}
    if k == "p":
        return {"type": "poly", "pts": [[x, y] for x, y in shp[1]]}
    raise ValueError(shp)


def edges(sd):
    """返回 [(p0, p1, 外法线)]，只用于轴向边的贴合判断。"""
    if sd["type"] == "rect":
        x0, y0, x1, y1 = sd["x0"], sd["y0"], sd["x1"], sd["y1"]
        return [((x0, y0), (x1, y0), (0, -1)), ((x1, y0), (x1, y1), (1, 0)),
                ((x1, y1), (x0, y1), (0, 1)), ((x0, y1), (x0, y0), (-1, 0))]
    if sd["type"] == "poly":
        pts = [tuple(p) for p in sd["pts"]]
        cx = sum(p[0] for p in pts) / len(pts); cy = sum(p[1] for p in pts) / len(pts)
        out = []
        for i in range(len(pts)):
            a, b = pts[i], pts[(i + 1) % len(pts)]
            nx, ny = (b[1] - a[1]), -(b[0] - a[0])
            mx, my = (a[0] + b[0]) / 2 - cx, (a[1] + b[1]) / 2 - cy
            if nx * mx + ny * my < 0:
                nx, ny = -nx, -ny
            ln = math.hypot(nx, ny) or 1.0
            out.append((a, b, (round(nx / ln), round(ny / ln))))
        return out
    return []


def touch_segments(a, b):
    """两个房间背靠背共用的一段轴向边（外法线相反）。同侧的重合边是外墙，不能开。"""
    out = []
    for (p0, p1, na) in edges(a):
        for (q0, q1, nb) in edges(b):
            if na[0] != -nb[0] or na[1] != -nb[1]:
                continue
            if abs(p0[0] - p1[0]) < 1e-6 and abs(q0[0] - q1[0]) < 1e-6 and abs(p0[0] - q0[0]) < 1e-6:
                lo = max(min(p0[1], p1[1]), min(q0[1], q1[1])); hi = min(max(p0[1], p1[1]), max(q0[1], q1[1]))
                if hi - lo > 0.05:
                    out.append(("v", p0[0], lo, hi))
            if abs(p0[1] - p1[1]) < 1e-6 and abs(q0[1] - q1[1]) < 1e-6 and abs(p0[1] - q0[1]) < 1e-6:
                lo = max(min(p0[0], p1[0]), min(q0[0], q1[0])); hi = min(max(p0[0], p1[0]), max(q0[0], q1[0]))
                if hi - lo > 0.05:
                    out.append(("h", p0[1], lo, hi))
    return out


def door_height(w, typ):
    if w < 1.0: h = 2.1
    elif w < 1.5: h = 2.3
    elif w < 1.9: h = 2.5
    elif w < 2.6: h = 2.8
    else: h = 3.0
    return h


# ---------------------------------------------------------------- 主体
def build():
    out = {"levels": LEVEL, "floors": {}, "doors": [], "items": [], "boxes": [], "ramps": [], "enemies": [],
           "lights": [], "notes": [], "start": START, "shelves": {}, "lift": {}}
    used_doors, used_items = set(), set()
    for fk, fl in make_plans.FLOORS.items():
        lvl = LEVEL[fk]
        rooms_src = list(fl["rooms"]) + EXTRA_ROOMS.get(fk, [])
        rooms = []
        for i, (name, zone, shp) in enumerate(rooms_src):
            key = room_key(name, i)
            name = ROOM_NAMES.get((fk, key), name)
            ov = ROOM_OVERRIDES.get((fk, key), {})
            shp = ov.get("shape", shp)
            sd = shape_dict(shp)
            if (fk, key) in ROOM_OVERRIDES:
                out["notes"].append(f"{fk} 房间 {key} 形状修正为 {shp}")
            ceil = CEIL[fk].get(key, "default")
            if ceil == "default":
                ceil = {"old": 3.5, "oldst": 2.8, "new": 3.0, "newst": 2.8, "b1": 3.5, "save": 3.0,
                        "stair": None, "void": 4.5}[zone]
            if fk == "1F":
                wall_h = WALL_TOP["1F"]
            elif fk == "B1":
                wall_h = ceil if ceil else WALL_TOP["B1"]
            else:
                wall_h = max(ceil or 3.5, 3.0)
            wall_h = WALL_SPECIAL.get((fk, key), wall_h)
            wz = WALL_ZONE.get((fk, key), zone)
            if wz == "void": wz = "old"
            fz = FLOOR_ZONE.get(zone, zone)
            if fk == "B1": fz = "b1"
            rooms.append({"key": key, "name": name, "zone": zone, "dz": ROOM_DZ.get((fk, key), 0.0), "wall_zone": wz, "floor_zone": fz, "shape": sd,
                          "wall_h": wall_h, "ceil_h": ceil, "floor": (fk, key) not in NO_FLOOR,
                          "power": POWER[fk].get(key, POWER_DEFAULT[fk]), "inner": key in INNER.get(fk, [])})
        keys = {r["key"]: r for r in rooms}
        assert len(keys) == len(rooms), "房间键重名：" + fk   # 重名会让墙和门洞错位
        for g in GROUPS.get(fk, []):
            for k in g:
                assert k in keys, (fk, k)
        # 处理顺序：按列表顺序，同组房间在组内第一个房间的位置一起处理；嵌套房间最后
        order, seen = [], set()
        group_of = {}
        for gi, g in enumerate(GROUPS.get(fk, [])):
            for k in g: group_of[k] = gi
        for r in rooms:
            k = r["key"]
            if k in seen or r["inner"]: continue
            if k in group_of:
                members = GROUPS[fk][group_of[k]]
                seen.update(members)
                cuts = []
                for a in range(len(members)):
                    for b in range(a + 1, len(members)):
                        ra, rb = keys[members[a]], keys[members[b]]
                        for t in touch_segments(ra["shape"], rb["shape"]):
                            cuts.append({"o": t[0], "at": t[1], "lo": t[2], "hi": t[3], "dz": min(ra["dz"], rb["dz"]),
                                         "h": min(ra["wall_h"], rb["wall_h"])})
                order.append({"rooms": members, "touch_cuts": cuts})
            else:
                seen.add(k)
                order.append({"rooms": [k], "touch_cuts": []})
        for r in rooms:
            if r["inner"]: order.append({"rooms": [r["key"]], "touch_cuts": []})
        out["floors"][fk] = {"level": lvl, "rooms": rooms, "groups": order, "holes": HOLES[fk],
                             "deco": [list(d) for d in fl.get("deco", [])]}
        # 门
        for (x, y, o, t, w, ow, lab) in fl["doors"]:
            k = (fk, x, y)
            assert k in DOORS, f"门没有逻辑定义: {k} {t} {lab}"
            used_doors.add(k)
            info = dict(DOORS[k])
            if info.get("skip"):
                out["notes"].append(f"{fk} 门 ({x},{y}) 省略：{info.get('note','')}")
                continue
            if info.get("at"):
                x, y, o = info["at"]
                out["notes"].append(f"{fk} 门 {info['id']} 位置修正到 ({x},{y})：{info.get('note','')}")
            w = info.get("w", w)
            d = {"id": info["id"], "floor": fk, "x": x, "y": y, "o": o, "type": t, "w": w,
                 "h": info.get("h", door_height(w, t)), "dir": list(ow) if ow else None, "lamp": info.get("lamp", False),
                 "label": info.get("label", ""), "power": info.get("power"), "shutter": info.get("shutter", False),
                 "key": KEYNAME.get(t), "plan_label": lab.lstrip("_"), "cut_depth": info.get("cut_depth", 1.4), "cut": info.get("cut", True), "dz": info.get("dz", 0.0),
                 "sill": info.get("sill", 0.0), "swing": info.get("swing", 0), "opens_on": info.get("opens_on", ""), "gap": info.get("gap", 0.0), "angle": info.get("angle", 100.0)}
            if info.get("drop"): d["type"] = "drop"
            if info.get("ladder"): d["type"] = "ladder"
            if info.get("lift"): d["type"] = "lift"
            if d["type"] == "power" and not d["power"]:
                raise ValueError(f"供电门缺少 power: {k}")
            if info.get("note"): d["note"] = info["note"]
            out["doors"].append(d)
        # 道具
        for (x, y, t, lab) in fl["items"]:
            k = (fk, lab)
            assert k in ITEMS, f"道具没有逻辑定义: {k}"
            used_items.add(k)
            info = dict(ITEMS[k])
            if "at" in info:
                x, y = info.pop("at")
            it = {"floor": fk, "x": x, "y": y, "plan_label": lab, "cat": info.get("cat", t)}
            it.update(info)
            it.setdefault("name", info.get("give", lab))
            out["items"].append(it)
    missing = set(DOORS) - used_doors
    assert not missing, f"DOORS 里有平面图不存在的门: {missing}"
    missing = set(ITEMS) - used_items
    assert not missing, f"ITEMS 里有平面图不存在的道具: {missing}"
    for it in EXTRA_ITEMS:
        it = dict(it); it.setdefault("cat", it["kind"]); out["items"].append(it)

    B = out["boxes"]; R = out["ramps"]
    F1, F2, FB = LEVEL["1F"], LEVEL["2F"], LEVEL["B1"]
    # ------------------------------------------------ 楼梯
    # 楼梯按文档“踏步高 18、深 30，两跑”：每跑 14 级、水平 3.9 m，中间平台 1.5 m。
    # 西翼员工楼梯 (-34,-8.8)~(-27,-4)，东西向两跑：
    #   1F 绿卡门在北墙东端 → 东端落地平台 → 北半跑向西上到 2.5 → 西端中间平台 → 南半跑向东上到 5.0 → 东端顶平台
    #   2F：东端顶平台（南墙开门到化石栈道）+ 北侧挑台 + 西端平台（档案室推柜门落在这里）
    R.append(ramp(-8.8, -6.45, -28.6, -32.5, F1, F1 + 2.5, axis="x"))
    B.append(slab(-34, -8.8, -32.5, -4.0, F1 + 2.5))
    R.append(ramp(-6.35, -4.0, -32.5, -28.6, F1 + 2.5, F2, axis="x"))
    B.append(slab(-28.6, -8.8, -27, -4.0, F2))
    B.append(slab(-34, -8.8, -28.6, -6.45, F2))
    B.append(slab(-34, -6.45, -32.5, -4.0, F2))
    B.append(box(-32.5, -6.45, -28.6, -6.35, F1, F2 + 1.0, COL["divider"], group="stairs"))
    B.append(rail(-32.5, -6.35, -32.5, -4.0, F2))
    # 东侧楼梯 (35,5)~(42,10)，东西向两跑：
    #   1F 蓝卡门在北墙东端 → 东端落地平台 → 南半跑向西上到 2.5 → 西端中间平台 → 北半跑向东上到 5.0 → 东端顶平台 → 北门出到东翼 2F 走廊
    R.append(ramp(7.55, 10, 40.4, 36.5, F1, F1 + 2.5, axis="x"))
    B.append(slab(35, 5, 36.5, 10, F1 + 2.5))
    R.append(ramp(5, 7.45, 36.5, 40.4, F1 + 2.5, F2, axis="x"))
    B.append(slab(40.4, 5, 42, 10, F2))
    B.append(box(36.5, 7.45, 40.4, 7.55, F1, F2 + 1.0, "#4f5358", group="rail"))
    B.append(rail(40.4, 7.55, 40.4, 10, F2))
    # 器材室：进门下两级
    R.append(ramp(-12.7, -11.3, -14.4, -13.3, F1, F1 - 0.36))
    # B1 发电机房旁：门后下 3 级台阶
    R.append(ramp(12.0, 14.0, 5.1, 5.95, FB, FB + B1_STEP))
    # 管道间东端下 3 级台阶接货运通道：发电机房 - 管道间 - 货运通道 - 收货间 / 卸货平台，B1 第一个回环
    R.append(ramp(-1.5, 0.5, 25.6, 27.95, FB, FB + B1_STEP, axis="x"))
    # 圆厅中央下 B1 的楼梯 (-2,-3)~(2,3)：1F 南平台 → 西半跑向北下到 -2.25 → 北平台 → 东半跑向南下到 -4.5
    R.append(ramp(-2, -0.05, 2.0, -2.0, F1, (F1 + FB) / 2))
    B.append(slab(-2, -3, 2, -2, (F1 + FB) / 2))
    R.append(ramp(0.05, 2, -2.0, 2.0, (F1 + FB) / 2, FB))
    B.append(box(-0.05, -2.0, 0.05, 2.0, FB, F1 + 1.0, COL["divider"], group="stairs"))
    B.append(rail(0.05, 2.0, 2, 2.0, F1))
    for _x in (-1.75, 1.75):
        B.append(box(_x - 0.06, 2.96, _x + 0.06, 3.08, F1, F1 + 2.16, "#2c2c30", name="下 B1 门架"))
    B.append(box(-1.81, 2.96, 1.81, 3.08, F1 + 2.06, F1 + 2.16, "#2c2c30", collide=False))
    # 沉船展厅挑空：二层走廊北沿、短廊西沿的护栏；没被二层盖住的东端补顶板
    B.append(rail(27.1, 2.6, 38.5, 2.6, F2)); B.append(rail(38.5, -2.9, 38.5, 2.6, F2))
    for (_x0, _y0, _x1, _y1) in ((40.5, -3.0, 45.0, 2.6), (42.0, 2.6, 45.0, 5.0)):
        B.append(box(_x0, _y0, _x1, _y1, F1 + 4.75, F1 + 4.95, "#2a2a2c", collide=False, floor="2F", group="plain"))
    B.append(box(38.45, -3.0, 38.55, 2.6, F1 + 4.7, F2, "#4f5358", collide=False, floor="1F", group="plain"))
    B.append(box(27.0, 2.55, 38.5, 2.65, F1 + 4.7, F2, "#4f5358", collide=False, floor="1F", group="plain"))
    # ------------------------------------------------ 护栏
    # 化石栈道临空边，破损护栏 x∈[-21,-19] 处留缺口（单向跳下）
    B.append(rail(-29, -2, -21, -2, F2)); B.append(rail(-19, -2, -11, -2, F2))
    B.append(rail(-29, -2, -29, 8, F2))
    B.append(rail(-11, -2, -11, -1, F2))
    B.append(box(-21, -2, -19, 0, F1, F1 + 2.0, COL["pedestal"], name="展台（跳下缓冲 2 m）"))
    # 跳下点两端的断护栏头
    B.append(box(-21.15, -2.1, -21.0, -1.9, F2, F2 + 0.6, "#c8643c", group="rail"))
    B.append(box(-19.0, -2.1, -18.85, -1.9, F2, F2 + 0.6, "#c8643c", group="rail"))
    # 圆厅 2F 回廊内圈护栏
    n = 36
    for i in range(n):
        if i in (23, 24):   # 主楼梯顶部开口（230°~250°，正好是楼梯两侧 x=-4.2 / -2.2）
            continue
        a0, a1 = 2 * math.pi * i / n, 2 * math.pi * (i + 1) / n
        B.append(rail(6.5 * math.cos(a0), 6.5 * math.sin(a0), 6.5 * math.cos(a1), 6.5 * math.sin(a1), F2))
    # 圆厅主楼梯：一跑直上（约 34°），起步在 y=2.6 正对南门，顶端停在回廊内缘之前，再用平台接回廊
    # 楼梯下面按 1 m 一段做阶梯状实心座（没有能钻进去的空当），两侧有挡板
    SX0, SX1, SY0, SY1 = -4.2, -2.2, 2.6, -4.8
    R.append(ramp(SX0, SX1, SY0, SY1, F1, F2))
    B.append(slab(SX0, -6.3, SX1, SY1, F2))
    B.append(rail(SX1, SY1, SX1, -6.12, F2)); B.append(rail(SX0, SY1, SX0, -4.98, F2))
    _yy = SY1
    while _yy < SY0 - 0.01:
        _y2 = min(_yy + 1.0, SY0)
        _h = (F2 - F1) * (SY0 - _y2) / (SY0 - SY1) - 0.05
        if _h > 0.1:
            B.append(box(SX0 + 0.08, _yy, SX1 - 0.08, _y2, F1, F1 + _h, COL["stairs"], group="stairs"))
        _yy = _y2
    B.append(box(SX0, -6.3, SX1, SY1, F1, F2 - 0.2, COL["stairs"], group="stairs"))
    # 主楼梯两侧的护栏碰撞（看得见的是扶手）：每 0.5 m 一段，顶面比坡面高 1 m。不能跳，所以翻不出去。
    # 没有它时能从东侧走上下 B1 井口的矮墙、掉进井里，绕过东翼供电（t61 / t62、fuzz 测试）
    _n = int(round((SY0 - SY1) / 0.5 + 0.499))
    for _i in range(_n):
        _a = SY1 + (SY0 - SY1) * _i / _n
        _b = SY1 + (SY0 - SY1) * (_i + 1) / _n
        _hi = (F2 - F1) * (SY0 - _a) / (SY0 - SY1)
        _lo = (F2 - F1) * (SY0 - _b) / (SY0 - SY1)
        for _x in (SX0, SX1):
            B.append(box(_x - 0.05, _a, _x + 0.05, _b, F1 + max(0.0, _lo - 0.1), F1 + _hi + 1.0, "#34343a", group="rail"))
    # ------------------------------------------------ 地标与家具（三类：台面 / 改变动线的遮挡 / 记忆点）
    # 圆厅：供电面板底座与导览总图由道具生成
    # 化石大厅：恐龙骨架（模型见 Furniture.dino，底座有碰撞），整体放在大厅中部偏南，给跳下点留出落地空间
    DY = 1.5
    B.append(box(-26, 0.5 + DY, -16, 3.5 + DY, F1, F1 + 0.4, COL["pedestal"], name="恐龙骨架底座"))
    B.append(box(-13.75, 3.2, -13.25, 5.6, F1, F1 + 0.85, "#4a3626", name="矮展台", group="plain"))
    for _k in range(4):
        B.append(box(-13.65, 3.4 + _k * 0.55, -13.35, 3.75 + _k * 0.55, F1 + 0.85, F1 + 1.0 + 0.08 * (_k % 2), "#8a7a5c", collide=False, floor="1F", group="plain"))
    B.append(box(36.2, 18.2, 36.8, 18.8, FB + B1_STEP, FB + B1_STEP + 7.0, "#45454b", name="立柱", floor="B1"))
    B.append(box(43.2, 17.2, 43.8, 17.8, FB + B1_STEP, FB + B1_STEP + 7.0, "#45454b", floor="B1"))
    # 鸟类馆：中央立体布景（可绕一圈）
    B.append(box(-41, 1, -35, 5, F2, F2 + 0.6, COL["pedestal"], name="鸟类立体布景底座"))
    B.append(box(-41, 1, -35, 5, F2 + 0.6, F2 + 2.6, "#000000", name="布景玻璃（只有碰撞）", group="invis"))
    # 海洋馆：鲸骨吊架（不挡路）+ 积水区（发声）
    B.append(box(15, -4.3, 20.5, 6, F1 - 0.55, F1 - 0.35, "#26343c", name="", floor="1F"))
    B.append(box(15, -4.4, 20.5, -4.3, F1 - 0.55, F1 - 0.02, "#31505c", floor="1F", group="plain"))
    R.append(ramp(-4.3, 6, 15.0, 16.1, F1, F1 - 0.35, axis="x")); R.append(ramp(-4.3, 6, 20.5, 19.4, F1, F1 - 0.35, axis="x"))
    B.append(box(15.3, -4.3, 20.2, 6, F1 - 0.12, F1 - 0.09, COL["water"], collide=False, name="积水（踩入发声）",
                 group="sound", alpha=0.6, floor="1F"))
    # 沉船展厅：船体 14×4（x 29~43，y -2~2），南侧西段开口，东端隔出 3×3 船长舱
    hz = (F1, F1 + 2.6)
    # 船壳：下半截、上半截通长，中间一条按舷窗留洞（洞宽 0.8、高 0.7，能互看不能钻）
    for (_y0, _y1) in ((-2.1, -1.9), (1.9, 2.1)):
        _xe = 43 if _y0 < 0 else 40.9      # 南舷在 x 40.9~41.9 留出舱门
        B.append(box(30.5, _y0, _xe, _y1, F1, F1 + 1.2, COL["hull"], name="沉船船体" if _y0 < 0 else "", group="plain"))
        if _y0 > 0:
            B.append(box(41.9, _y0, 43, _y1, F1, F1 + 1.9, COL["hull"], group="plain"))
        B.append(box(30.5, _y0, 43, _y1, F1 + 1.9, F1 + 2.6, COL["hull"], group="plain"))
        _px = 30.5
        for _cx in (32.0, 34.4, 36.8, 41.4):
            if _cx > 41 and _y0 > 0:
                break
            B.append(box(_px, _y0, _cx - 0.4, _y1, F1 + 1.2, F1 + 1.9, COL["hull"], group="plain"))
            B.append(box(_cx - 0.4, _y0, _cx + 0.4, _y1, F1 + 1.2, F1 + 1.9, "#4a3a32", group="invis"))   # 舷窗玻璃（挡住伸手）
            _px = _cx + 0.4
        B.append(box(_px, _y0, _xe, _y1, F1 + 1.2, F1 + 1.9, COL["hull"], group="plain"))
    # 舱内两道错开的半截舱壁：走成 S 形，正中留一条缝还能看到船长舱的灯
    B.append(box(33.4, -1.9, 33.55, -0.55, *hz, COL["hull"], name="半截舱壁", group="plain"))
    B.append(box(36.0, 0.55, 36.15, 1.9, *hz, COL["hull"], group="plain"))
    B.append(box(29.6, -1.9, 42.9, 1.9, F1, F1 + 0.015, "#4a3622", collide=False, floor="1F", group="plain"))
    for _k in range(9):
        B.append(box(29.6, -1.9 + _k * 0.42, 42.9, -1.88 + _k * 0.42, F1, F1 + 0.02, "#241a10", collide=False, floor="1F", group="plain"))
    # 船头开口（y -0.7~0.7）正对展厅大门 d_ship (27,1)，从门口一眼看穿船体走廊到船长舱的灯
    # 船首收尖：两片斜板从 (30.5, ±2) 收到 (29.2, ±0.75)，门前空出 2 m 以上
    B.append(box(42.9, -2.1, 43.1, 2.1, *hz, COL["hull"], group="plain"))
    B.append(box(39.9, -2.1, 40.1, -0.6, *hz, COL["hull"], name="船长舱", group="plain"))
    B.append(box(39.9, 0.6, 40.1, 2.1, *hz, COL["hull"], group="plain"))
    # 演讲厅：环形阶梯座位（三排，可绕圈观察钙化者）
    for i, z in enumerate([0.35, 0.7, 1.05, 1.4, 1.75]):
        y1 = -1.75 - i * 0.85
        # 中间留 1.6 m 过道，正对北墙金卡门
        B.append(box(15, y1 - 0.85, 19.2, y1, F2, F2 + z, COL["seat"], name="阶梯座位" if i == 0 else ""))
        B.append(box(20.8, y1 - 0.85, 25, y1, F2, F2 + z, COL["seat"]))
    # U 形的两条边：西侧短、东侧长，留出西入口和东门；讲台是 8 cm 的低台（只有外观）
    B.append(box(13.1, -5.9, 15.0, -1.9, F2, F2 + 0.45, COL["seat"]))
    B.append(box(25.0, -5.9, 26.9, 1.4, F2, F2 + 0.45, COL["seat"]))
    B.append(box(17.6, 3.3, 24.2, 5.9, F2, F2 + 0.08, COL["seat"], collide=False, name="讲台"))
    for _x in (-4.2, 4.2):
        B.append(box(_x - 0.25, 12.35, _x + 0.25, 12.85, F1, F1 + 4.7, "#5c2a1c", name="售票厅方柱"))
    B.append(box(-23.7, -4.0, -23.4, 0.5, F1, F1 + 2.6, "#7a5844", name="展墙（动线折成 S）"))
    B.append(box(-28.1, -1.6, -27.6, 4.4, F1, F1 + 0.85, "#4a3626", group="plain"))
    for _k in range(9):
        B.append(box(-28.0, -1.4 + _k * 0.64, -27.7, -1.0 + _k * 0.64, F1 + 0.85, F1 + 1.02 + 0.1 * (_k % 3), "#8a7a5c", collide=False, floor="1F", group="plain"))
    for (_x0, _x1) in ((-6.0, -2.3), (-1.1, 1.1), (2.3, 6.0)):
        B.append(box(_x0, 11.55, _x1, 11.85, F1, F1 + 1.0, "#6a4a30", name="检票台" if _x0 < -5 else "", group="plain"))
        B.append(box(_x0, 11.5, _x1, 11.9, F1 + 1.0, F1 + 1.06, "#2c1c12", collide=False, floor="1F", group="plain"))
    B.append(box(1.1, 11.4, 2.3, 12.0, F1, F1 + 1.9, "#4a4038", name="倒下的票柜", group="invis"))
    for _x in (-2.3, -1.1, 1.1, 2.3):
        B.append(box(_x - 0.06, 11.64, _x + 0.06, 11.76, F1, F1 + 1.5, "#b08a3c", collide=False, floor="1F", group="plain"))
    for _d in (33, 57, 123, 147, 213, 237, 303, 327):
        _a = math.radians(_d)
        B.append(box(8.72 * math.cos(_a) - 0.16, 8.72 * math.sin(_a) - 0.3, 8.72 * math.cos(_a) + 0.16, 8.72 * math.sin(_a) + 0.3,
                     F1, F1 + 4.75, "#6a2c1c", yaw=-_d, name="圆厅壁柱"))
    B.append(box(-0.2, -5.9, 2.6, -5.1, F1, F1 + 0.6, "#2c2c30", name="供电面板底座", group="plain"))
    B.append(box(-25.0, -14.4, -24.85, -8.9, F1, F1 + 1.45, "#4a3024", name="工作室隔断", group="invis"))
    B.append(box(-25.0, -14.4, -24.85, -8.9, F1, F1 + 0.5, "#3a2a1e", collide=False, floor="1F", group="plain"))
    B.append(box(-25.0, -14.4, -24.85, -8.9, F1 + 1.37, F1 + 1.45, "#3a2a1e", collide=False, floor="1F", group="plain"))
    for _k in range(19):
        B.append(box(-24.96, -14.4 + _k * 0.3, -24.89, -14.32 + _k * 0.3, F1 + 0.5, F1 + 1.4, "#4a3628", collide=False, floor="1F", group="plain"))
    B.append(box(33.0, -8.7, 33.15, -5.0, F2, F2 + 3.0, "#4a4e52", name="办公室隔断"))
    B.append(box(-32.6, 8.0, -32.45, 11.7, F2, F2 + 3.5, "#4a3024", name="昆虫室展墙"))
    B.append(box(33.2, -9.6, 33.35, -6.2, F1, F1 + 1.2, "#3c4a50", name="咖啡厅卡座隔断", group="plain"))
    B.append(box(36.6, 5.0, 40.3, 7.4, F1, F1 + 2.2, "#6a665c", name="东侧楼梯下封实", group="invis"))
    for _k in range(9):
        B.append(box(40.26, 5.05 + _k * 0.29, 40.3, 5.09 + _k * 0.29, F1, F1 + 2.2, "#2c2c30", collide=False, group="plain"))
    for _z in (0.1, 1.1, 2.1):
        B.append(box(40.25, 5.05, 40.31, 7.4, F1 + _z, F1 + _z + 0.06, "#2c2c30", collide=False, group="plain"))
    for (_x0, _x1) in ((15.0, 16.9), (18.6, 20.5)):   # 破损水槽的残墙：干路和水面之间
        B.append(box(_x0, -4.45, _x1, -4.3, F1, F1 + 2.4, "#31505c", alpha=0.6, name="破水槽残墙"))
    B.append(box(35.0, 9.84, 42.0, 9.9, F1, F1 + 2.1, "#4f5358", collide=False, floor="1F", name="盖住地下平台探上来的墙头"))
    # 层高不同的房间相接处，门洞上方补封板（不然看得到外面）
    for (_hx, _hy0, _hy1, _z0, _z1, _fk) in ((-9.0, -16.0, -14.4, 2.75, 3.4, "1F"), (-19.0, -16.0, -14.4, 2.75, 3.4, "1F"), (-20.0, 3.0, 5.0, 2.5, 3.7, "B1"), (11.0, -1.5, 1.5, 3.5, 4.95, "1F"), (-11.0, -1.5, 1.5, 3.5, 4.95, "1F"), (-31.0, 4.8, 7.2, 3.5, 4.95, "1F"), (-11.0, 6.4, 8.4, 2.5, 3.7, "B1")):
        _fl = F1 if _fk == "1F" else FB
        B.append(box(_hx - 0.1, _hy0, _hx + 0.1, _hy1, _fl + _z0, _fl + _z1, ("#5f6469" if _hx > 5 else ("#4a3c30" if _hy0 < -14 else "#5a2a1c")) if _fk == "1F" else "#4e4642", collide=False, floor=_fk, name="门洞上封板"))
    B.append(box(-44.0, -9.9, -43.78, -3.4, F2, F2 + 2.4, "#4a4c4e", name="密集架端头封板"))
    for _y in (-1.95, 9.85):
        B.append(box(-34.2, _y, -33.0, _y + 0.1, FB, FB + 2.4, "#4a4c4e", collide=False, floor="B1"))
    # 标本长廊：两道半墙，把直段切开
    B.append(box(-38.4, -4.5, -37.15, -4.3, F1, F1 + 3.5, "#5a2a1c", name="长廊垛墙"))
    # 剥制工作室：第二道工作台隔断
    B.append(box(-22.6, -9.0, -19.0, -8.85, F1, F1 + 1.3, "#4a3024", name="工作台隔断"))
    for _y in (0.05, 0.9):
        B.append(box(-39.99, _y, -39.85, _y + 0.07, FB, FB + 4.4, "#6b5a3a", collide=False, group="landmark", floor="B1", name="爬梯立杆"))
    # 发电机房：发电机
    B.append(box(10, -3.4, 14, -0.9, FB, FB + 1.8, COL["gen"], name="备用发电机（碰撞）", group="invis"))
    for _k in range(6):
        B.append(box(9.4, -0.6 + _k * 0.16, 14.6, -0.52 + _k * 0.16, FB, FB + 0.02, "#3a3c36", collide=False, floor="B1", group="plain"))
    B.append(box(8.1, -2.4, 10.0, -2.2, FB + 1.9, FB + 2.1, "#5a3a20", collide=False, floor="B1", group="plain")); B.append(box(14.0, -2.4, 15.9, -2.2, FB + 1.9, FB + 2.1, "#5a3a20", collide=False, floor="B1", group="plain"))
    FB2 = FB + B1_STEP
    # 卸货平台：中心障碍（货盘）+ 吊挂货箱
    B.append(box(38, 15, 41, 18, FB2, FB2 + 1.5, COL["crate"], name="货盘（可绕行）"))
    B.append(box(38.2, 15.8, 40.8, 17.8, FB2 + 4.4, FB2 + 5.4, "#4a3a28", collide=False, name="吊挂货箱", floor="B1"))
    B.append(box(32.0, 16.6, 48.0, 17.0, FB2 + 6.55, FB2 + 6.95, "#2f3033", collide=False, name="行车横梁", floor="B1"))
    B.append(box(39.1, 16.4, 39.9, 17.2, FB2 + 6.0, FB2 + 6.55, "#b08a1c", collide=False, name="电动葫芦", floor="B1"))
    for (cx, cy) in [(38.4, 16.0), (40.6, 16.0), (38.4, 17.6), (40.6, 17.6)]:
        B.append(box(cx - 0.035, cy - 0.035, cx + 0.035, cy + 0.035, FB2 + 5.4, FB2 + 6.0, "#222222", collide=False, floor="B1"))
    for _k in range(10):
        for (_x0, _y0, _x1, _y1) in ((37.4 + _k * 0.42, 14.5, 37.6 + _k * 0.42, 14.7), (37.4 + _k * 0.42, 18.3, 37.6 + _k * 0.42, 18.5), (37.3, 14.5 + _k * 0.4, 37.5, 14.7 + _k * 0.4), (41.5, 14.5 + _k * 0.4, 41.7, 14.7 + _k * 0.4)):
            B.append(box(_x0, _y0, _x1, _y1, FB2, FB2 + 0.012, "#8a6d10", collide=False, floor="B1", group="plain"))
    # 沉船展厅入口地标：铁锚（立在底座上）
    IR = "#2c2d30"
    B.append(box(28.6, -4.3, 30.6, -3.3, F1, F1 + 0.3, COL["pedestal"], name="铁锚底座"))
    B.append(box(29.5, -3.9, 29.7, -3.7, F1 + 0.3, F1 + 3.0, IR, collide=False, name="铁锚"))
    B.append(box(28.9, -3.9, 30.3, -3.7, F1 + 2.65, F1 + 2.8, IR, collide=False))
    B.append(box(28.8, -3.9, 30.4, -3.7, F1 + 0.3, F1 + 0.48, IR, collide=False))
    B.append(box(28.8, -3.9, 28.98, -3.7, F1 + 0.3, F1 + 1.1, IR, collide=False))
    B.append(box(30.22, -3.9, 30.4, -3.7, F1 + 0.3, F1 + 1.1, IR, collide=False))
    B.append(box(29.45, -3.95, 29.75, -3.65, F1 + 3.0, F1 + 3.25, IR, collide=False))
    R.append(ramp(21.9, 23.8, 39.4, 36.6, FB2, FB2 + 1.0, axis="x"))
    B.append(slab(33.2, 21.9, 36.6, 23.8, FB2 + 1.0, COL["crate"]))
    B.append(box(33.2, 21.9, 36.6, 23.8, FB2, FB2 + 0.8, COL["crate"], name="装卸高台", floor="B1"))
    for (_x0, _y0, _x1, _y1) in ((28.0, 1.6, 28.65, 3.2), (29.35, 4.6, 30.0, 6.2), (28.0, 9.9, 28.65, 11.2), (16.6, 12.0, 18.4, 12.65), (23.6, 13.35, 25.4, 14.0)):
        B.append(box(_x0, _y0, _x1, _y1, FB2, FB2 + 1.35, "#3d4246", name="管线堆", floor="B1", group="invis"))
    B.append(box(12.0, 4.94, 14.0, 5.12, FB + 2.22, FB + 2.75, "#3a342f", collide=False, name="台阶门上方封板", floor="B1"))
    B.append(box(11.95, 5.1, 14.05, 5.8, FB + 2.0, FB + 2.5, "#3a342f", collide=False, floor="B1", group="plain"))
    # 出口货梯门框
    for _k in range(8):   # 货梯门口的黄黑地贴
        B.append(box(44.7 + _k * 0.35, 23.0, 44.95 + _k * 0.35, 23.7, FB2, FB2 + 0.012, "#8a6d10" if _k % 2 == 0 else "#151515", collide=False, floor="B1"))
    # 藏品库房：装饰用密集架（平面图虚线框），不挡路
    B.append(box(-38, -1.5, -35, 2.5, FB, FB + 2.4, COL["shelf"], name="盖布标本（碰撞）", group="invis"))
    # 库房西侧通 1F 暗房的爬梯（贴西墙）
    for i in range(10):
        B.append(box(-39.97, 0.1, -39.87, 0.9, FB + 0.3 + i * 0.42, FB + 0.36 + i * 0.42, "#6b5a3a",
                     collide=False, group="landmark", floor="B1"))
    # ------------------------------------------------ 走廊的截面特征（只有外观，不进碰撞，另注明的除外）
    def portal(fk, axis, at, lo, hi, z0, h, col, t=0.14, post=0.14, lint=0.22):
        """一道门架：两侧贴墙的立柱 + 顶上的梁。axis='x' 表示走廊沿 x 走，at 是门架所在的 x。"""
        fl2 = fk
        def bb(a0, b0, a1, b1, za, zb):
            if axis == "x":
                B.append(box(a0, b0, a1, b1, za, zb, col, collide=False, floor=fl2, group="plain"))
            else:
                B.append(box(b0, a0, b1, a1, za, zb, col, collide=False, floor=fl2, group="plain"))
        bb(at - t / 2, lo, at + t / 2, lo + post, z0, z0 + h)
        bb(at - t / 2, hi - post, at + t / 2, hi, z0, z0 + h)
        bb(at - t / 2, lo, at + t / 2, hi, z0 + h - lint, z0 + h)
    # 员工走廊：压低到 2.4 m，露出木梁
    for _x in (-8.4, -6.0, -1.4, 0.6):
        B.append(box(_x - 0.09, 21.0, _x + 0.09, 22.8, F1 + 2.2, F1 + 2.4, "#2c1c12", collide=False, floor="1F", group="plain"))
    for _x in (1.6, 3.0, 5.6):
        B.append(box(_x - 0.09, 22.8, _x + 0.09, 24.6, F1 + 2.2, F1 + 2.4, "#2c1c12", collide=False, floor="1F", group="plain"))
    for _x in (7.6, 11.6, 13.2):
        B.append(box(_x - 0.09, 21.0, _x + 0.09, 22.8, F1 + 2.2, F1 + 2.4, "#2c1c12", collide=False, floor="1F", group="plain"))
    # 标本长廊：拱肋（南北段），标本龛口的门套
    for _y in (-7.4, -2.6, 4.6):
        portal("1F", "y", _y, -38.4, -36.0, F1, 3.5, "#4a2416", 0.3, 0.16, 0.5)
    for _y in (-1.2, 2.04):
        B.append(box(-36.1, _y, -35.9, _y + 0.16, F1, F1 + 3.5, "#4a2416", collide=False, floor="1F", group="plain"))
    B.append(box(-36.1, -1.2, -35.9, 2.2, F1 + 2.9, F1 + 3.5, "#4a2416", collide=False, floor="1F", group="plain"))
    # 货运通道：钢支撑架 + 地上一道轨道
    for _x in (15.2, 19.6, 22.4, 27.0):
        portal("B1", "x", _x, 12.0, 14.0, FB2, 3.35, "#3a3a34", 0.2, 0.12, 0.26)
    for _y in (-2.6, 1.0, 7.4):
        portal("B1", "y", _y, 28.0, 30.0, FB2, 3.35, "#3a3a34", 0.2, 0.12, 0.26)
    for _y in (12.7, 13.3):        # 顶上的行车轨和吊钩
        B.append(box(14.2, _y - 0.05, 31.8, _y + 0.05, FB2 + 3.0, FB2 + 3.14, "#2a2a28", collide=False, floor="B1", group="plain"))
    for _x in (18.2, 25.6):
        B.append(box(_x - 0.02, 12.98, _x + 0.02, 13.02, FB2 + 2.5, FB2 + 3.0, "#1a1a1a", collide=False, floor="B1", group="plain"))
    for _y in (12.75, 13.25):
        B.append(box(14.0, _y - 0.03, 31.6, _y + 0.03, FB2, FB2 + 0.05, "#5a5650", collide=False, floor="B1", group="plain"))
    for _x in range(15, 32):
        B.append(box(_x - 0.1, 12.5, _x + 0.1, 13.5, FB2, FB2 + 0.025, "#2c241c", collide=False, floor="B1", group="plain"))
    B.append(box(-34.4, -10.1, -33.3, -8.8, F1, F1 + 2.3, "#6e5238", name="标本柜", group="plain"))
    B.append(box(-31.4, -11.2, -30.3, -9.95, F1, F1 + 2.3, "#6e5238", group="plain"))
    for (_x0, _y0, _x1, _y1) in ((-34.44, -10.14, -33.26, -8.8), (-31.44, -11.2, -30.26, -9.91)):     # 柜子的深色线脚
        for _z in (0.0, 0.75, 1.5, 2.2):
            B.append(box(_x0, _y0, _x1, _y1, F1 + _z, F1 + _z + 0.1, "#2c1c12", collide=False, floor="1F", group="plain"))
    # 铁栅：票务室的保险栏、收货间的货笼（碰撞是一整片，外观是竖条）
    def grille(x0, y0, x1, y1, z0, h, fk):
        B.append(box(min(x0, x1) - 0.04, min(y0, y1) - 0.04, max(x0, x1) + 0.04, max(y0, y1) + 0.04, z0, z0 + h, "#2c2c30", floor=fk, group="invis"))
        ln = max(abs(x1 - x0), abs(y1 - y0)); n2 = max(1, int(ln / 0.2))
        for k2 in range(n2 + 1):
            cx, cy = x0 + (x1 - x0) * k2 / n2, y0 + (y1 - y0) * k2 / n2
            w2 = 0.05 if k2 in (0, n2) else 0.02
            B.append(box(cx - w2, cy - w2, cx + w2, cy + w2, z0, z0 + h, "#2c2c30", collide=False, floor=fk, group="plain"))
        for zz in (0.08, h * 0.5, h - 0.06):
            B.append(box(min(x0, x1) - 0.03, min(y0, y1) - 0.03, max(x0, x1) + 0.03, max(y0, y1) + 0.03, z0 + zz, z0 + zz + 0.05, "#2c2c30", collide=False, floor=fk, group="plain"))
    grille(-8.2, 11.0, -8.2, 13.0, F1, 2.4, "1F")
    grille(40.9, -8.7, 43.2, -8.7, FB2, 3.0, "B1"); grille(40.9, -9.4, 40.9, -8.7, FB2, 3.0, "B1")
    # 珍本室：里半间抬高两级，像个书阁
    B.append(box(-42.4, -8.0, -40.9, -4.4, F1, F1 + 0.36, "#4a3024", floor="1F", group="stairs"))
    R.append(ramp(-7.0, -5.4, -40.0, -40.9, F1, F1 + 0.36, axis="x"))
    for _y in (-7.2, -5.2):
        B.append(box(-41.0, _y - 0.08, -40.8, _y + 0.08, F1, F1 + 2.5, "#2c1c12", collide=False, floor="1F", group="plain"))
    B.append(box(-41.0, -8.0, -40.8, -4.4, F1 + 2.15, F1 + 2.5, "#2c1c12", collide=False, floor="1F", group="plain"))
    # 厨房：岛台上方的吊架
    for _y in (-14.0, -13.1, -12.2):
        B.append(box(22.4, _y - 0.02, 22.5, _y + 0.02, F1 + 2.1, F1 + 3.0, "#2c2c30", collide=False, floor="1F", group="plain"))
    B.append(box(22.1, -14.0, 22.8, -12.2, F1 + 2.25, F1 + 2.32, "#2c2c30", collide=False, floor="1F", group="plain"))
    for _k in range(7):
        B.append(box(22.25 + 0.25 * (_k % 2), -13.9 + _k * 0.25, 22.4 + 0.25 * (_k % 2), -13.75 + _k * 0.25, F1 + 2.0, F1 + 2.25, "#4a4c4e", collide=False, floor="1F", group="plain"))
    B.append(box(22.3, -2.2, 22.6, 1.4, F1, F1 + 2.2, "#31505c", alpha=0.6, name="水族缸"))
    B.append(box(22.2, -2.3, 22.7, 1.5, F1, F1 + 0.35, "#2a3236", collide=False, floor="1F", group="plain"))
    B.append(box(22.2, -2.3, 22.7, 1.5, F1 + 2.2, F1 + 2.35, "#2a3236", collide=False, floor="1F", group="plain"))
    # 演讲厅：幕布桁架掉了一截，横在台前
    for _z, _dy in ((0.15, 0.0), (0.85, 0.12)):
        B.append(box(18.4, 1.75 + _dy, 23.2, 1.9 + _dy, F2 + _z, F2 + _z + 0.14, "#1c2024", collide=False, floor="2F", group="plain", yaw=11))
    B.append(box(18.4, 1.6, 23.2, 2.1, F2, F2 + 1.0, "#1c2024", floor="2F", group="invis", yaw=11))
    for _k in range(7):
        B.append(box(18.8 + _k * 0.65, 1.75, 18.9 + _k * 0.65, 1.95, F2 + 0.2, F2 + 0.9, "#1c2024", collide=False, floor="2F", group="plain", yaw=11 + 20 * (_k % 2)))
    # 厨房岛台（两段）
    B.append(box(22.0, -14.0, 22.9, -12.2, F1, F1 + 0.95, "#6a6e70", name="厨房岛台", group="plain"))
    # 海洋馆：水面四周一道浅色池沿（8 mm 高，只有外观）
    for (_x0, _y0, _x1, _y1) in ((15.0, -4.3, 15.14, 6.0), (20.36, -4.3, 20.5, 6.0)):
        B.append(box(_x0, _y0, _x1, _y1, F1, F1 + 0.04, "#a8b8b4", collide=False, floor="1F", group="plain"))
    # 地下走廊西段：吊着的风管，压低视线
    B.append(box(-28.0, 3.05, -20.0, 3.65, FB + 2.0, FB + 2.55, "#4a4c48", collide=False, floor="B1", group="plain"))
    for _x in (-26.5, -24.0, -21.5):
        B.append(box(_x - 0.06, 3.0, _x + 0.06, 3.7, FB + 1.95, FB + 2.6, "#2c2c2c", collide=False, floor="B1", group="plain"))
    # 东翼二层走廊：两块错开的展板，走成 S 形；南墙开大窗
    # 演讲厅：顶上的钢桁架
    for _y in (-4.4, -1.4, 1.6, 4.4):
        _xe = 26.0 if _y > 4 else 27.0
        B.append(box(13.0, _y - 0.08, _xe, _y + 0.08, F2 + 5.1, F2 + 5.26, "#1c2024", collide=False, floor="2F", group="plain"))
        B.append(box(13.0, _y - 0.08, _xe, _y + 0.08, F2 + 5.7, F2 + 5.86, "#1c2024", collide=False, floor="2F", group="plain"))
        for _i in range(8):
            _x = 13.8 + _i * 1.6
            B.append(box(_x - 0.05, _y - 0.05, _x + 0.05, _y + 0.05, F2 + 5.26, F2 + 5.7, "#1c2024", collide=False, floor="2F", group="plain"))
    # 圆厅二层主楼梯口：门架 + 牌，从回廊一侧看得到往下走的口
    B.append(box(-2.13, -6.33, -2.07, -6.27, F2, F2 + 1.75, "#2c2c30", collide=False, floor="2F", group="plain"))
    for _x in (-28.5, -23.5, -18.5, -13.5):
        for _y0, _y1 in ((-4.0, -3.72), (7.72, 8.0)):
            B.append(box(_x - 0.25, _y0, _x + 0.25, _y1, F1, F1 + 9.4, "#4a2416", collide=False, floor="1F", group="plain"))
            B.append(box(_x - 0.34, _y0 - 0.02, _x + 0.34, _y1 + 0.02, F1, F1 + 0.5, "#2c1810", collide=False, floor="1F", group="plain"))
        B.append(box(_x - 0.12, -4.0, _x + 0.12, 8.0, F2 + 4.05, F2 + 4.4, "#2c1810", collide=False, floor="2F", group="plain"))
        B.append(box(_x - 0.08, -4.0, _x + 0.08, 8.0, F2 + 3.2, F2 + 3.34, "#2c1810", collide=False, floor="2F", group="plain"))
        for _k in range(6):
            B.append(box(_x - 0.05, -3.2 + _k * 2.0, _x + 0.05, -3.1 + _k * 2.0, F2 + 3.34, F2 + 4.05, "#2c1810", collide=False, floor="2F", group="plain"))
    for (_x0, _y0, _x1, _y1) in ((-45.0, -2.0, -31.0, 0.4), (-45.0, 5.6, -31.0, 8.0), (-45.0, 0.4, -41.6, 5.6), (-34.4, 0.4, -31.0, 5.6)):
        B.append(box(_x0, _y0, _x1, _y1, F2 + 3.35, F2 + 3.5, "#2a2624", collide=False, floor="2F", group="plain"))
    for (_x0, _y0, _x1, _y1) in ((-41.7, 0.3, -41.6, 5.7), (-34.4, 0.3, -34.3, 5.7), (-41.7, 0.3, -34.3, 0.4), (-41.7, 5.6, -34.3, 5.7)):
        B.append(box(_x0, _y0, _x1, _y1, F2 + 3.2, F2 + 4.5, "#3a2016", collide=False, floor="2F", group="plain"))
    for _x in (13.5, 17.0, 22.5, 25.5):       # 海洋馆露明混凝土梁
        B.append(box(_x - 0.2, -6.0, _x + 0.2, 6.0, F1 + 4.3, F1 + 4.75, "#3c4246", collide=False, floor="1F", group="plain"))
    for _y in (-3.6, 3.6):                     # 沉船展厅东半边的梁
        B.append(box(40.6, _y - 0.18, 45.0, _y + 0.18, F1 + 4.3, F1 + 4.75, "#3c4246", collide=False, floor="1F", group="plain"))
    # 售票大厅 / 圆厅：方柱柱础
    for _x in (-4.2, 4.2):
        B.append(box(_x - 0.34, 12.26, _x + 0.34, 12.94, F1, F1 + 0.45, "#2c1810", collide=False, floor="1F", group="plain"))
    # ------------------------------------------------ 动态机关
    out["shelves"] = {
        "archive": {"floor": "2F", "x0": -43.8, "x1": -36.2, "y_north": -9.9, "depth": 0.9, "count": 6,
                    "aisle": 1.1, "open_aisle": 1, "target_aisle": 4, "height": 2.4,
                    "safe_x": -36.0, "note": "6 排密集架，同一时间只开一条过道；金卡在第 4 列过道"},
        "storage": {"floor": "B1", "x0": -34.2, "x1": -33.0, "y0": -2.0, "y1": 10.0, "unit": 2.0,
                    "move_unit": 5, "slide": 2.6, "height": 2.4, "note": "一排密集架隔断库房，摇动后南端一节滑开"},
    }
    out["lift"] = {"id": "lift", "x0": 43.1, "y0": -11.9, "x1": 44.9, "y1": -10.1, "levels": ["2F", "B1"],
                   "start": "B1", "power": "east", "doors": ["d_lift_2f", "d_lift_b1"], "speed": 1.8,
                   "dz": {"B1": B1_STEP}}
    out["ladder"] = {"from": {"floor": "B1", "x": -39.6, "y": 0.5}, "to": {"floor": "1F", "x": -39.0, "y": 0.0},
                     "down": {"floor": "1F", "x": -39.6, "y": 0.5}, "back": {"floor": "B1", "x": -39.0, "y": 1.0}}
    # ------------------------------------------------ 敌人占位（静态，不动；M3 阶段再接 AI）
    E = out["enemies"]
    E += [
        {"floor": "1F", "x": -2.95, "y": 10.4, "yaw": 10, "type": "zombie", "pose": "stand", "note": "第一次看到丧尸：视线尽头，背对玩家"},
        {"floor": "1F", "x": -19.6, "y": -3.45, "yaw": 180, "type": "zombie", "pose": "sit", "note": "靠墙坐着的尸体", "until": "green"},
        {"floor": "1F", "x": -17.2, "y": -0.6, "yaw": 70, "type": "zombie", "pose": "stand", "note": "拿到绿卡绕回来：坐着的那只已经站在箱堆旁", "appear": "green", "until2": "west"},
        {"floor": "1F", "x": -13.2, "y": 1.2, "yaw": 90, "type": "zombie", "pose": "stand", "note": "通电回来时已经站起来，堵在蹲行卷帘口内", "appear": "west"},
        {"floor": "1F", "x": -29.6, "y": -10.5, "yaw": 120, "type": "zombie", "pose": "crouch", "note": "第二只标本柜后面：绕过去才看到"},
        {"floor": "1F", "x": -22.2, "y": -13.1, "yaw": 200, "type": "zombie", "pose": "crouch", "note": "蹲着啃食"},
        {"floor": "1F", "x": 18.0, "y": -4.0, "yaw": 180, "type": "zombie", "pose": "stand", "note": "守着干路；走水路会响"},
        {"floor": "1F", "x": 25, "y": -12, "type": "zombie", "pose": "down", "note": ""},
        {"floor": "1F", "x": 37.6, "y": 0.9, "yaw": 0, "type": "zombie", "pose": "crouch", "note": "船体内：第二道舱壁后面，从舷窗先看到"},
        {"floor": "2F", "x": -36.0, "y": 7.35, "type": "zombie", "pose": "stand", "note": "通电前站在昆虫室门口", "until": "west"},
        {"floor": "2F", "x": -43.5, "y": 3.5, "type": "zombie", "pose": "stand", "note": "通电前", "until": "west"},
        {"floor": "2F", "x": -41.9, "y": 1.4, "yaw": 150, "type": "zombie", "pose": "stand", "note": "通电后：贴着布景围过来", "appear": "west"},
        {"floor": "2F", "x": -35.2, "y": 9.2, "yaw": 0, "type": "zombie", "pose": "stand", "note": "通电后：从昆虫室涌出", "appear": "west"},
        {"floor": "2F", "x": -33.9, "y": 6.6, "yaw": 20, "type": "zombie", "pose": "stand", "note": "通电后", "appear": "west"},
        {"floor": "2F", "x": -27.6, "y": -7.3, "yaw": 180, "type": "zombie", "pose": "stand", "note": "通电后：站在员工楼梯顶平台里侧，开门就看见", "appear": "west"},
        {"floor": "1F", "x": 39.3, "y": 3.6, "yaw": 100, "type": "calcified", "pose": "stand", "note": "钙化者单独教学：船体外环，可绕圈观察"},
        {"floor": "1F", "x": -37.0, "y": -9.6, "yaw": 60, "type": "zombie", "pose": "stand", "note": "东翼通电后出现：西翼回访变化", "appear": "east"},
        {"floor": "B1", "x": -12.0, "y": 4.2, "yaw": 90, "type": "zombie", "pose": "down", "note": ""},
        {"floor": "B1", "x": -24.6, "y": 4.5, "yaw": 90, "type": "zombie", "pose": "stand", "note": "拿到柴油回来时堵在短廊：硬挤，或者蹲行管沟绕开", "appear": "fuel"},
        {"floor": "2F", "x": 22.2, "y": -2.2, "dz": 0.35, "yaw": 180, "type": "zombie", "pose": "sit", "note": "演讲厅：坐在前排，背对入口看不清", "until": "fuse"},
        {"floor": "2F", "x": 24.0, "y": 2.0, "yaw": -80, "type": "zombie", "pose": "stand", "note": "取下保险丝回头时，前排那只站起来了", "appear": "fuse"},
        {"floor": "2F", "x": 18.2, "y": 0.6, "yaw": 80, "type": "zombie", "pose": "down", "note": "演讲厅：趴在过道"},
        {"floor": "2F", "x": 40.05, "y": 0.8, "yaw": 200, "type": "zombie", "pose": "stand", "note": "合闸后堵在修复室外的短廊：走它还是坐升降机", "appear": "east"},
        {"floor": "2F", "x": 16.0, "y": 2.6, "yaw": 200, "type": "zombie", "pose": "stand", "note": "合闸后：演讲厅里站起来的那只", "appear": "east"},
        {"floor": "2F", "x": 33.6, "y": 4.45, "yaw": 90, "type": "zombie", "pose": "stand", "note": "查过缺保险丝的配电箱之后，看台上多了一只", "appear": "needfuse"},
        {"floor": "B1", "x": 27.2, "y": 13.5, "yaw": 90, "dz": B1_STEP, "type": "zombie", "pose": "stand", "note": ""},
        {"floor": "B1", "x": 16.2, "y": 7.2, "dz": B1_STEP, "yaw": 90, "type": "zombie", "pose": "stand", "note": "冷藏库里，隔着观察窗先看到"},
        {"floor": "1F", "x": -5.4, "y": 3.0, "yaw": -120, "type": "stalker", "pose": "stand", "note": "东翼通电后出现",
         "appear": "east"},
    ]
    # 圆厅与 2F 回廊的出口标牌（玩家可见，远处就能读到）
    SIGN = "#ffe2a8"
    D = []
    def dec(fk, kind, x, y, yaw=0, arg=0, dz=0.0, on="", off=""):
        D.append({"floor": fk, "kind": kind, "x": x, "y": y, "yaw": yaw, "arg": arg, "dz": dz, "on": on, "off": off})
    # 1F 起始区
    dec("1F", "desk", -13.55, 22.6, 90); dec("1F", "chair", -12.85, 22.6, -90); dec("1F", "lockers", -11.2, 23.7, 180, 2)
    dec("1F", "lockers", -4.3, 17.3, 0, 4); dec("1F", "coat_rack", -5.55, 17.9); dec("1F", "coat_rack", -1.4, 18.2)
    dec("1F", "counter", 2.5, 16.6, 180, 4.0); dec("1F", "bench", 4.6, 10.6, 180, 1.6); dec("1F", "plinth_vase", -5.3, 16.3)
    dec("1F", "bookshelf", 13.75, 14.6, -90, 1.6); dec("1F", "bookshelf", 13.75, 18.2, -90, 1.6); dec("1F", "counter", 7.0, 19.4, 90, 1.8)
    dec("B1", "cart", 28.33, 2.4, 0, 1.6, B1_STEP); dec("B1", "planks", 29.67, 5.4, 0, 1.6, B1_STEP); dec("B1", "planks", 28.33, 10.55, 0, 1.3, B1_STEP)
    dec("B1", "cart", 17.5, 12.33, 90, 1.8, B1_STEP); dec("B1", "planks", 24.5, 13.67, 90, 1.8, B1_STEP)
    # 船长舱：铺位、海图桌、停了的钟
    dec("1F", "bunk", 41.5, -1.5, 0, 1.9); dec("1F", "chart_table", 42.55, 1.2, -90, 0.9)
    dec("2F", "projector", 17.3, -1.15, -25); dec("2F", "lounge_chair", 13.6, 3.0, 60)
    dec("1F", "fallen_cabinet", 1.7, 11.7, 8, 1.4)
    dec("2F", "screen_case", -36.6, 10.6, 90, 1.6); dec("2F", "screen_case", -34.6, 12.2, 90, 1.6); dec("2F", "screen_case", -30.8, 11.0, 90, 1.6); dec("2F", "screen_case", -29.0, 12.4, 90, 1.4)
    dec("1F", "bighead", -37.9, 6.0, 90)
    dec("2F", "tall_window", 26.94, -5.0, -90, 0, 2.5); dec("2F", "tall_window", 14.2, 5.94, 180, 0, 2.5)
    dec("2F", "collapse", -33.3, -0.5, 90, 2.3, off="west")
    dec("1F", "foot_lamp", 14.2, -5.93); dec("1F", "foot_lamp", 18.0, -5.93); dec("1F", "foot_lamp", 21.6, -5.93)
    dec("B1", "packing_crate", -30.2, 0.2, 14)
    dec("1F", "collapse", -6.0, -15.2, 90, 2.3, on="green")
    dec("1F", "tank_column", 13.4, 2.9); dec("1F", "tank_column", 22.6, 3.4)
    # 标本龛：两侧展柜、一张对着窗的长凳；西翼通电那一下，长廊南段的柜子塌下来堵死，之后回暗房要走后廊或员工楼梯
    dec("1F", "display_case", -34.6, -0.8, 0); dec("1F", "display_case", -32.6, 1.8, 180); dec("1F", "plinth_bird", -34.9, 1.7)
    dec("1F", "collapse", -37.2, 2.5, 0, 2.3, on="west")
    # 东翼二层走廊：朝外的大窗
    dec("2F", "tall_window", 29.4, 4.94, 180, 0, 0.2); dec("2F", "tall_window", 32.8, 4.94, 180, 0, 0.2)
    # 圆厅
    dec("1F", "bench", -5.6, 5.4, 134, 2.0)
    dec("1F", "lockers", 5.4, 5.6, -135, 4); dec("1F", "lockers", -6.6, -4.6, 35, 3); dec("1F", "plinth_vase", 6.0, -4.6)
    # 西翼
    dec("1F", "dino", -21.0, 3.5, 105, 0, 0.4)
    dec("1F", "bench", -22.0, 7.62, 180, 2.4); dec("1F", "bench", -15.0, -3.62, 0, 2.4); dec("1F", "plinth_vase", -29.6, -3.4)
    dec("1F", "restoration_rig", -21.6, -11.2, 0); dec("1F", "workbench", -21.5, -6.45, 180, 2.4); dec("1F", "bookshelf", -19.25, -12.0, -90, 1.6); dec("1F", "crates", -25.6, -13.7)
    dec("1F", "bookshelf", -2.75, -11.6, 90, 1.6); dec("1F", "crates", 2.2, -12.8)
    # 装箱间：中间一道大木箱截断视线，走廊要从北侧绕；休息室用一排储物柜截断
    dec("1F", "packing_crate", -14.0, -15.3); dec("1F", "pallet_rack", -10.4, -17.4, 0, 2.4)
    dec("1F", "cardboard", -16.2, -17.5, 12); dec("1F", "cardboard", -9.6, -15.6, 25); dec("1F", "bin", -9.8, -14.75)
    dec("1F", "lockers", 11.5, -15.2, 90, 3); dec("1F", "round_table", 9.6, -17.0); dec("1F", "chair", 9.6, -16.2, 180); dec("1F", "chair", 10.4, -17.2, -90)
    dec("1F", "vending", 14.3, -17.5, 0)
    # 长走廊分段：员工后廊、地下走廊中段的常开防火门洞 + 门旁一盏灯
    dec("1F", "fire_door", -8.0, -15.2, 90, 1.6); dec("1F", "fire_door", 7.4, -15.2, 90, 1.6)
    dec("1F", "cardboard", -7.2, -15.75, 20); dec("1F", "cardboard_open", 14.2, -14.9, 40)
    # 锅炉间：两台锅炉横在走廊中线上，必须往南绕
    dec("B1", "boiler", -17.2, 4.75, 0); dec("B1", "boiler", -13.4, 7.2, 180); dec("B1", "workbench", -16.6, 8.5, 180, 1.6)
    # 大厅补陈设：海洋馆沿墙展柜、沉船展厅展台与杂物、售票大厅休息区
    dec("1F", "display_case", 24.0, 5.4, 180); dec("1F", "display_case", 11.6, -4.0, 90); dec("1F", "display_case", 11.6, 4.0, 90)
    dec("1F", "plinth_vase", 25.0, -3.6); dec("1F", "bench", 23.8, 5.5, 180, 2.0)
    dec("1F", "plinth_vase", 27.6, 4.5)
    dec("1F", "lounge_chair", 5.1, 16.3, -135); dec("1F", "side_table", 5.4, 10.0, -90)
    dec("1F", "sink", -41.73, -0.3, 90); dec("1F", "crates", -41.4, 2.75); dec("1F", "barrel", -39.0, 5.45)
    dec("1F", "display_case", -36.35, -7.6, -90)
    dec("1F", "bookshelf", -39.6, -7.75, 0, 1.4); dec("1F", "bookshelf", -39.6, -4.65, 180, 1.4); dec("1F", "lockers", -8.6, 14.65, 180, 2); dec("1F", "counter", -6.5, 11.6, -90, 0.9)
    dec("1F", "pallet_rack", -13.6, -10.95, 0, 3.0, -0.36); dec("1F", "crates", -10.7, -12.0, 90, 0, -0.36); dec("1F", "barrel", -16.5, -13.8, 0, 0, -0.36)
    # 东翼 1F
    dec("1F", "bench", 21.0, 5.65, 180, 2.0); pass
    dec("1F", "round_table", 38.6, -7.2); dec("1F", "chair", 39.45, -7.2, -90); dec("1F", "chair", 37.75, -7.2, 90)
    dec("1F", "round_table", 36.0, -11.4); dec("1F", "chair", 36.0, -10.55, 180)
    dec("1F", "counter", 33.0, -12.62, 0, 2.4); dec("1F", "sofa", 31.6, -6.6, 90); dec("1F", "sofa", 34.4, -6.6, -90); dec("1F", "counter", 37.2, -9.9, 0, 2.6)
    dec("1F", "counter", 25.5, -8.33, 180, 4.0)
    # 2F
    dec("2F", "plinth_bird", -34.6, -1.5); dec("2F", "plinth_bird", -38.0, 7.45); dec("2F", "plinth_bird", -44.3, 3.0)
    dec("2F", "display_case", -36.0, 13.6, 180); dec("2F", "display_case", -29.5, 13.6, 180)
    dec("2F", "bench", 35.4, 4.65, 180, 2.0); dec("2F", "painting", 34.0, 4.97, 180, 1.6)
    dec("2F", "lectern", 21.8, 3.9, 180); dec("2F", "screen", 21.0, 5.96, 180, 4.6)
    dec("2F", "seat_row", 13.6, -2.7, 90, 1.5, 0.45); dec("2F", "seat_row", 26.4, -1.0, -90, 4.6, 0.45)
    dec("2F", "bench", 24.0, -8.13, 0, 1.6)
    dec("2F", "bookshelf", 31.0, -11.75, 0, 1.6); dec("2F", "sofa", 35.2, -5.45, 180); dec("2F", "desk", 32.5, -5.4, 180)
    dec("2F", "workbench", 44.6, -6.5, -90, 2.4); dec("2F", "crates", 41.0, -11.55)
    # B1
    pass
    dec("B1", "genset", 12.0, -2.15, 90); dec("B1", "covered_beast", -36.5, 0.5); dec("B1", "crates", -39.3, 9.35); dec("B1", "barrel", -29.0, -1.4)
    dec("B1", "sink", 4.2, -4.75); dec("B1", "sink", 5.4, -4.75)
    dec("B1", "barrel", 15.4, -6.4); dec("B1", "barrel", 15.4, 2.4)
    dec("B1", "crates", 39.0, -11.5, 0, 0, B1_STEP); dec("B1", "crates", 41.2, -11.5, 0, 0, B1_STEP)
    # 冷藏标本库：沿北墙一排标本柜、中间一张解剖台，南门进来是一条中线通道
    for _x in (16.0, 23.0):
        dec("B1", "display_case", _x, 5.45, 0, 0, B1_STEP)
    dec("B1", "cold_cabinet", 19.0, 6.4, 0, 2.0, B1_STEP); dec("B1", "cold_cabinet", 25.2, 8.2, 90, 2.6, B1_STEP); dec("B1", "cold_cabinet", 19.2, 10.1, 90, 2.8, B1_STEP); dec("B1", "cold_cabinet", 23.0, 10.4, 90, 2.2, B1_STEP)
    dec("B1", "workbench", 21.0, 8.0, 0, 2.0, B1_STEP); dec("B1", "lockers", 27.55, 11.0, -90, 1.6, B1_STEP)
    dec("B1", "crates", 15.0, 11.2, 0, 0, B1_STEP); dec("B1", "barrel", 26.9, 9.3, 0, 0, B1_STEP)
    dec("B1", "container", 35.2, 18.6, 72, 0, B1_STEP); dec("B1", "container", 43.6, 13.0, 16, 0, B1_STEP); dec("B1", "pallet_rack", 37.0, 11.8, 0, 4.2, B1_STEP); dec("B1", "forklift", 41.6, 20.8, 35, 0, B1_STEP)
    dec("B1", "breach", 47.94, 18.0, -90, 2.4, B1_STEP); dec("B1", "breach", 40.5, 10.06, 0, 2.4, B1_STEP); dec("B1", "crates", 47.3, 15.0, 90, 0, B1_STEP); dec("B1", "barrel", 47.3, 20.5, 0, 0, B1_STEP)
    # 墙上：挂画 / 挂钟（离门太近的会自动跳过）
    dec("1F", "painting", -5.97, 12.6, 90, 1.4); dec("1F", "painting", 5.97, 13.4, -90, 1.2)
    dec("1F", "vending", 7.35, 23.9, -90); dec("1F", "painting", 10.5, 21.03, 0, 1.0)
    dec("1F", "clock", -13.97, 20.6, 90); dec("1F", "desk_lamp", -13.75, 22.15, 90, 0, 0.8)

    dec("1F", "painting", -26.0, 7.97, 180, 1.8); dec("1F", "painting", -16.0, 7.97, 180, 1.8)
    dec("1F", "clock", -2.97, -11.7, 90); dec("1F", "side_table", 2.6, -10.0, -90)
    dec("1F", "painting", 40.97, -9.0, -90, 1.2); dec("1F", "clock", 31.03, -7.0, 90)
    dec("1F", "side_table", 40.6, -6.0, -90)
    dec("2F", "painting", 29.03, -8.5, 90, 1.4); dec("2F", "desk_lamp", 32.2, -5.6, 180, 0, 0.8)
    dec("2F", "painting", 36.97, -8.0, -90, 1.0); dec("2F", "clock", -38.0, -9.97, 0)
    dec("2F", "painting", -35.0, 13.97, 180, 1.2)
    dec("2F", "painting", 16.5, -5.97, 0, 1.4); dec("2F", "painting", 23.5, -5.97, 0, 1.4)
    for i, z in enumerate([0.35, 0.7, 1.05, 1.4, 1.75]):
        for cx in (17.1, 22.9):
            dec("2F", "seat_row", cx, -1.75 - i * 0.85 - 0.45, 0, 3.9, z)
    dec("1F", "whale", 18.2, 1.4, 24); dec("1F", "ship_dress", 36.0, 0.0); dec("2F", "diorama", -38.0, 3.0); dec("1F", "pterosaur", 1.2, 0.4, 25, off="east"); dec("1F", "pterosaur_hung", 4.2, -1.2, 70, on="east")
    dec("2F", "skylight", 0, 0, 0, 0, 6.95, off="east"); dec("2F", "skylight_broken", 0, 0, 0, 0, 6.95, on="east"); dec("1F", "glass_debris", -4.9, 3.6, on="east"); dec("1F", "glass_debris", -0.2, 5.2, 60, on="east")
    for _d in (22, 68, 112, 150, 213, 248, 292, 338):
        _a = math.radians(_d)
        dec("2F", "tall_window", 8.82 * math.cos(_a), 8.82 * math.sin(_a), -_d - 90, 0, 3.4)
    for _x in (-26.5, -21.0, -15.5):
        dec("1F", "tall_window", _x, 7.94, 180, 0, 5.6)


    dec("1F", "gondola", 11.0, 13.4, 0, 2.4); dec("1F", "gondola", 12.6, 17.6, 0, 2.0); dec("1F", "postcard_rack", 8.6, 11.8); dec("1F", "plush_pile", 7.0, 16.8)
    dec("1F", "register", 7.0, 19.0, 90, 0, 1.0); dec("1F", "painting", 9.4, 11.03, 0, 1.6)
    pass
    dec("B1", "crates", 40.0, 22.2, 8, 0, B1_STEP); dec("B1", "barrel", 36.4, 12.6, 0, 0, B1_STEP)
    dec("1F", "display_case", -29.6, 7.45, 180); dec("1F", "display_case", -18.6, 7.45, 180); dec("1F", "display_case", -27.6, -3.6, 0)
    dec("1F", "stanchions", 1.2, 15.0, 0, 3.0); dec("1F", "stanchions", 1.2, 14.0, 0, 3.0)
    dec("B1", "barrel", 42.6, 19.6, 0, 0, B1_STEP)
    # 成品素材杂物（Kenney，CC0）：电脑、收音机、地毯、盆栽、纸箱、厨具、瓶罐
    dec("1F", "computer", -13.6, 22.95, 90, 0, 0.78); dec("1F", "radio", -13.65, 22.0, 90, 0, 0.78); dec("1F", "rug", -12.0, 21.6, 0, 1.4)
    dec("1F", "plinth_vase", -5.4, 16.4); dec("1F", "rug", -1.7, 11.7, 90, 2.2)
    dec("1F", "cardboard", 13.3, 20.4, 10); dec("1F", "cardboard", 12.7, 20.5, -6); dec("1F", "cardboard_open", 13.3, 19.7, 80)
    # 厨房：两排冷柜围出 U 形路；修复室：中央一台正在修复的大标本架；收货间：木箱折线
    dec("1F", "cold_cabinet", 24.4, -10.9, 0, 4.0); dec("1F", "cold_cabinet", 28.0, -14.1, 90, 3.0); dec("1F", "cold_cabinet", 25.0, -14.6, 90, 2.4)
    dec("2F", "mammoth", 41.0, -8.2, -90); dec("2F", "desk_lamp", 44.6, -7.1, -90, 0, 0.95)
    dec("B1", "packing_crate", 41.0, -5.9, 6, 0, B1_STEP); dec("B1", "pallet_rack", 39.4, -9.0, 0, 3.0, B1_STEP)
    # 货运通道：左右交替的管线堆，直道走成 S 形
    dec("1F", "fridge", 30.4, -15.6, 0); dec("1F", "stove", 29.2, -15.5, 0); dec("1F", "kitchen_cabinet", 27.4, -15.5, 0, 1.8)
    dec("1F", "coffee", 32.4, -12.6, 0, 0, 0.97); dec("1F", "bottles", 33.6, -12.6, 0, 0, 0.97)
    dec("1F", "cardboard", -2.4, -13.85, 5); dec("1F", "cardboard", -1.7, -13.95, -12); dec("1F", "cardboard_open", -2.35, -13.15, 30)
    dec("1F", "bucket", -26.4, -13.8); dec("1F", "bottles", -21.5, -6.45, 180, 0, 0.95)
    dec("2F", "rug", 33.0, -8.6, 0, 1.6); dec("2F", "lounge_chair", 30.1, -11.2, 40)
    dec("2F", "bottles", 44.6, -6.9, -90, 0, 0.95)
    dec("B1", "cardboard", 44.2, -3.6, 0, 0, B1_STEP); dec("B1", "cardboard", 43.6, -3.55, 15, 0, B1_STEP); dec("B1", "cardboard_open", 44.25, -4.3, 0, 0, B1_STEP)
    dec("1F", "stanchions", -21.0, 5.7, 0, 10.0)
    dec("1F", "display_case", 13.2, -5.55, 0); dec("1F", "display_case", 22.4, -5.55, 0)
    dec("1F", "display_case", 32.2, -4.6, 0); dec("1F", "display_case", 33.0, 4.6, 180)
    out["decor"] = D
    out["power_lights"] = [
        {"floor": "B1", "x": 30.6, "y": 13.0, "z": 1.5, "power": "always", "energy": 1.1, "range": 3.2, "color": "#ff9a30"},
        {"floor": "B1", "x": 32.6, "y": 13.0, "z": 0.0, "power": "always", "energy": 1.6, "range": 2.2, "color": "#ff3020"},
        {"floor": "B1", "x": 39.5, "y": 14.0, "z": 2.6, "power": "always", "energy": 1.0, "range": 6.0, "color": "#8fa8d0"},
        {"floor": "B1", "x": 45.5, "y": 20.5, "z": 2.4, "power": "always", "energy": 0.8, "range": 5.0, "color": "#ffb050"},
        {"floor": "B1", "x": -39.2, "y": 0.5, "z": 3.4, "to": [-39.2, 0.6, 0.0], "power": "always", "energy": 5.0, "range": 5.0, "angle": 16, "color": "#ffd9a0"},
        # 地下分段灯色：库房冷青、货运冷白
        {"floor": "B1", "x": -34.0, "y": 4.0, "z": 3.0, "power": "always", "energy": 0.7, "range": 8.0, "color": "#9fd0d8"},
        {"floor": "B1", "x": -24.0, "y": 4.0, "z": 2.2, "power": "b1", "energy": 1.2, "range": 5.0, "color": "#9fd0d8"},
        {"floor": "B1", "x": 29.0, "y": 8.0, "z": 1.6, "power": "b1", "energy": 1.4, "range": 5.0, "color": "#cfe0ff"},
        {"floor": "B1", "x": 21.0, "y": 13.0, "z": 1.6, "power": "b1", "energy": 1.4, "range": 6.0, "color": "#cfe0ff"},
        {"floor": "B1", "x": 39.5, "y": 16.5, "z": 3.6, "to": [39.5, 16.6, -0.54], "power": "always", "energy": 1.2, "range": 6.0, "angle": 50, "color": "#a8c0e8"},
        # 厨房：半开冷柜的冷光
        {"floor": "1F", "x": 22.6, "y": -15.0, "z": 1.4, "power": "always", "energy": 0.9, "range": 3.6, "color": "#bcd8ff"},
        {"floor": "1F", "x": 29.0, "y": -10.0, "z": 2.4, "power": "always", "energy": 0.7, "range": 5.0, "color": "#ffd9a0"},
        # 东翼通电：天窗破洞漏下的月光柱，标本师站在里面
        {"floor": "1F", "x": -3.0, "y": 1.8, "z": 11.4, "to": [-5.4, 3.0, 0.4], "power": "east", "energy": 60.0, "range": 16.0, "angle": 12, "color": "#a9c4ff"},
        {"floor": "1F", "x": -6.6, "y": 4.2, "z": 2.0, "power": "east", "energy": 1.2, "range": 3.5, "color": "#a9c4ff"},
        # 标本龛：窗口冷光；化石大厅那一侧给恐龙一点侧光
        {"floor": "1F", "x": -33.0, "y": 0.5, "z": 2.8, "power": "always", "energy": 0.6, "range": 4.0, "color": "#ffcf94"},
        {"floor": "1F", "x": 15.9, "y": -4.1, "z": 1.2, "power": "always", "energy": 0.9, "range": 2.2, "color": "#6fd0d8"},
        {"floor": "1F", "x": 19.6, "y": -4.1, "z": 1.2, "power": "always", "energy": 0.9, "range": 2.2, "color": "#6fd0d8"},
        {"floor": "1F", "x": 15.9, "y": -4.7, "z": 1.4, "power": "west", "energy": 1.6, "range": 3.2, "color": "#6fd0d8"},
        {"floor": "1F", "x": 19.6, "y": -4.7, "z": 1.4, "power": "west", "energy": 1.6, "range": 3.2, "color": "#6fd0d8"},
        # 海洋馆：干路的应急地脚灯（不通电也亮）、通电后的水面冷光
        {"floor": "1F", "x": 14.2, "y": -5.6, "z": 0.25, "power": "always", "energy": 2.0, "range": 3.2, "color": "#ffc98a"},
        {"floor": "1F", "x": 18.0, "y": -5.75, "z": 0.25, "power": "always", "energy": 2.0, "range": 3.2, "color": "#ffc98a"},
        {"floor": "1F", "x": 21.6, "y": -5.75, "z": 0.25, "power": "always", "energy": 2.0, "range": 3.2, "color": "#ffc98a"},
        {"floor": "1F", "x": 17.5, "y": 3.4, "z": 1.2, "power": "west", "energy": 1.3, "range": 5.0, "color": "#6fa8d8"},
        # 沉船外舷：贴地的侧光，把船壳板的轮廓打出来
        {"floor": "1F", "x": 28.0, "y": -1.6, "z": 0.3, "to": [30.5, 0.0, 4.2], "power": "always", "energy": 4.0, "range": 8.0, "angle": 36, "color": "#9fc4e0"},
        {"floor": "1F", "x": 33.0, "y": -3.6, "z": 0.4, "power": "always", "energy": 0.9, "range": 4.0, "color": "#9fc4e0"},
        {"floor": "1F", "x": 37.5, "y": 4.4, "z": 0.4, "power": "always", "energy": 0.9, "range": 4.0, "color": "#9fc4e0"},
        # 演讲厅：两角冷色轮廓光
        {"floor": "2F", "x": 14.0, "y": 5.2, "z": 3.4, "power": "always", "energy": 0.7, "range": 7.0, "color": "#7f9fd0"},
        {"floor": "2F", "x": 26.2, "y": -5.2, "z": 3.6, "power": "always", "energy": 0.7, "range": 7.0, "color": "#7f9fd0"},
        # 沉船展厅挑空：高处斜下来的一束，打在船头和桅杆上
        {"floor": "1F", "x": 28.4, "y": -3.6, "z": 9.0, "to": [34.0, 0.0, 2.6], "power": "always", "energy": 7.0, "range": 13.0, "angle": 34, "color": "#9fb8e0"},
        {"floor": "1F", "x": 37.6, "y": -2.0, "z": 9.0, "to": [33.0, 0.5, 2.0], "power": "east", "energy": 9.0, "range": 13.0, "angle": 40, "color": "#ffe0b8"},
        # 东翼通电：从修复室门口一盏一盏亮到演讲厅
        {"floor": "2F", "x": 39.5, "y": -1.6, "z": 2.6, "power": "east", "energy": 2.0, "range": 4.5, "color": "#ffd9a0", "delay": 0.5},
        {"floor": "2F", "x": 39.5, "y": 1.4, "z": 2.6, "power": "east", "energy": 2.0, "range": 4.5, "color": "#ffd9a0", "delay": 1.1},
        {"floor": "2F", "x": 36.0, "y": 4.0, "z": 2.6, "power": "east", "energy": 1.8, "range": 4.5, "color": "#ffd9a0", "delay": 1.7},
        {"floor": "2F", "x": 32.0, "y": 4.0, "z": 2.6, "power": "east", "energy": 1.8, "range": 4.5, "color": "#ffd9a0", "delay": 2.3},
        {"floor": "2F", "x": 28.4, "y": 4.0, "z": 2.6, "power": "east", "energy": 1.8, "range": 4.5, "color": "#ffd9a0", "delay": 2.9},
        {"floor": "1F", "x": 38.5, "y": 8.6, "z": 6.6, "power": "east", "energy": 2.0, "range": 6.0, "color": "#ffd9a0", "delay": 3.2},
        # 东翼二层走廊：窗外的月光
        {"floor": "2F", "x": 29.4, "y": 4.2, "z": 1.6, "power": "always", "energy": 0.8, "range": 3.6, "color": "#a9c4ff"},
        {"floor": "2F", "x": 32.8, "y": 4.2, "z": 1.6, "power": "always", "energy": 0.8, "range": 3.6, "color": "#a9c4ff"},
        # 发电机房：从走廊的铁栅窗看得见；冷库那只丧尸背后的冷光
        {"floor": "B1", "x": 12.0, "y": 1.2, "z": 2.4, "power": "always", "energy": 0.7, "range": 4.5, "color": "#ff5a36"},
        {"floor": "B1", "x": 10.0, "y": -5.0, "z": 2.8, "power": "b1", "energy": 2.2, "range": 7.0, "color": "#e8f0d8"},
        {"floor": "B1", "x": 13.5, "y": 1.0, "z": 2.8, "power": "b1", "energy": 2.2, "range": 7.0, "color": "#e8f0d8"},
        {"floor": "B1", "x": 18.0, "y": 7.2, "z": 0.8, "power": "always", "energy": 1.5, "range": 3.0, "color": "#9fd0ff"},
        # 检修管沟：两头各一点光
        {"floor": "B1", "x": -24.0, "y": 7.8, "z": 0.9, "power": "always", "energy": 0.5, "range": 2.6, "color": "#ffb060"},
        # 冷库门：门缝漏出的冷蓝光；货运通道中段
        {"floor": "B1", "x": 21.0, "y": 12.5, "z": 0.2, "power": "always", "energy": 1.6, "range": 3.0, "color": "#7fb8ff"},
        {"floor": "B1", "x": 26.0, "y": 13.0, "z": 1.2, "power": "always", "energy": 0.5, "range": 4.0, "color": "#ffb060"},
        {"floor": "B1", "x": 29.0, "y": 2.4, "z": 1.2, "power": "always", "energy": 0.5, "range": 4.0, "color": "#ffb060"},
        {"floor": "B1", "x": 28.6, "y": 6.2, "z": 0.2, "power": "always", "energy": 1.2, "range": 2.4, "color": "#7fb8ff"},
        {"floor": "1F", "x": -32.4, "y": -10.0, "z": 2.8, "power": "always", "energy": 0.6, "range": 4.0, "color": "#ffcf94"},
        {"floor": "1F", "x": -37.0, "y": -5.6, "z": 2.8, "power": "always", "energy": 0.5, "range": 3.5, "color": "#ffcf94"},
        {"floor": "2F", "x": -6.2, "y": -5.2, "z": 1.6, "power": "always", "energy": 0.6, "range": 5.0, "color": "#8fa8d0"},
        {"floor": "1F", "x": -13.6, "y": -12.6, "z": 2.4, "power": "always", "energy": 0.6, "range": 4.0, "color": "#ffd9b0"},
        {"floor": "1F", "x": -41.6, "y": -6.2, "z": 2.0, "power": "always", "energy": 0.7, "range": 2.6, "color": "#a9c4ff"},
        {"floor": "B1", "x": 43.9, "y": -9.2, "z": 1.8, "power": "always", "energy": 0.8, "range": 3.4, "color": "#ffd9a0"},
        {"floor": "2F", "x": 44.0, "y": -4.6, "z": 2.3, "power": "always", "energy": 0.9, "range": 3.0, "color": "#ffb050"},
        {"floor": "1F", "x": 0.6, "y": -11.6, "z": 2.0, "power": "always", "energy": 0.6, "range": 4.0, "color": "#ffcf94"},
        # 圆厅二层回廊：沿护栏脚下的弱光
        {"floor": "2F", "x": 5.6, "y": 5.4, "z": 0.5, "power": "always", "energy": 0.5, "range": 4.5, "color": "#8fa8d0"},
        {"floor": "2F", "x": -5.6, "y": 5.4, "z": 0.5, "power": "always", "energy": 0.5, "range": 4.5, "color": "#8fa8d0"},
        {"floor": "2F", "x": 5.6, "y": -5.4, "z": 0.5, "power": "always", "energy": 0.5, "range": 4.5, "color": "#8fa8d0"},
        # 化石大厅入口：木箱和矮展板的轮廓
        {"floor": "1F", "x": -14.6, "y": 2.2, "z": 1.8, "power": "always", "energy": 0.9, "range": 6.0, "color": "#ffcf94"},
        {"floor": "1F", "x": -19.0, "y": -2.2, "z": 2.0, "power": "always", "energy": 0.6, "range": 5.0, "color": "#ffcf94"},
        # 员工休息室：北侧凸出处的顶光
        {"floor": "1F", "x": 11.5, "y": -17.0, "z": 2.7, "to": [11.5, -17.2, 0.0], "power": "always", "energy": 4.0, "range": 4.0, "angle": 40, "color": "#a9c4ff"},
        # 沉船展厅大门旁的铭牌射灯
        {"floor": "1F", "x": 25.4, "y": 4.2, "z": 2.8, "to": [26.2, 5.0, 1.0], "power": "always", "energy": 5.0, "range": 4.0, "angle": 28, "color": "#ffe0b0"},
        # 演讲厅：银幕侧背光，照出座椅阶
        {"floor": "2F", "x": 21.0, "y": 4.6, "z": 1.6, "power": "always", "energy": 0.8, "range": 8.0, "color": "#9fb8e0"},
        # 洗消间金卡门口
        {"floor": "B1", "x": 5.5, "y": 3.9, "z": 2.0, "power": "always", "energy": 0.9, "range": 2.6, "color": "#ffc23a"},
        # 圆厅：每通一路亮一组，第三路打亮翼龙
        {"floor": "1F", "x": 6.6, "y": 0, "z": 4.3, "power": "west", "energy": 2.2, "range": 7.5},
        {"floor": "1F", "x": 9.8, "y": 0, "z": 2.6, "power": "west", "energy": 1.8, "range": 4.0},
        {"floor": "1F", "x": 0, "y": 6.6, "z": 4.3, "power": "west", "energy": 1.4, "range": 7.0},
        {"floor": "1F", "x": -6.6, "y": 0.5, "z": 4.3, "power": "east", "energy": 2.2, "range": 7.5},
        {"floor": "1F", "x": 0, "y": -0.5, "z": 1.6, "power": "east", "energy": 1.6, "range": 4.0},
        {"floor": "2F", "x": 8.8, "y": 0, "z": 2.6, "power": "east", "energy": 1.6, "range": 5.0},
        {"floor": "1F", "x": 0, "y": -6.6, "z": 4.3, "power": "b1", "energy": 2.2, "range": 8.0},
        {"floor": "2F", "x": 4.5, "y": 4.5, "z": 5.6, "to": [1.2, 0.4, 0.3], "power": "b1", "energy": 7.0, "range": 11.0, "angle": 34},
        # 后廊、厨房、沉船：通电要看得出来
        {"floor": "1F", "x": -14, "y": -16.8, "z": 2.9, "power": "west", "energy": 1.6, "range": 6.0},
        {"floor": "1F", "x": 11, "y": -16.5, "z": 2.5, "power": "west", "energy": 1.6, "range": 5.0},
        {"floor": "1F", "x": 25.5, "y": -12, "z": 2.8, "power": "east", "energy": 2.0, "range": 8.0},
        {"floor": "2F", "x": 41.2, "y": -7.6, "z": 2.8, "power": "east", "energy": 2.0, "range": 6.0},
        # 鸟类馆：布景内灯 + 四角吊灯，通电那一刻整间亮起来
        {"floor": "2F", "x": -38, "y": 3, "z": 2.4, "power": "west", "energy": 2.6, "range": 5.0, "color": "#ffe2b0"},
        {"floor": "2F", "x": -38, "y": 0.2, "z": 4.2, "to": [-38, 3, 3.2], "power": "west", "energy": 5.0, "range": 9.0, "angle": 38},
        {"floor": "2F", "x": -43, "y": -0.5, "z": 3.4, "power": "west", "energy": 1.8, "range": 6.0},
        {"floor": "2F", "x": -33, "y": 6.5, "z": 3.4, "power": "west", "energy": 1.8, "range": 6.0},
        {"floor": "2F", "x": -43, "y": 6.5, "z": 3.4, "power": "west", "energy": 1.6, "range": 6.0},
        {"floor": "1F", "x": -21, "y": 3.5, "z": 8.2, "to": [-21, 3.5, 2.0], "power": "west", "energy": 5.0, "range": 10.0, "angle": 34},
        # 演讲厅：投影光打在幕布上 + 讲台
        {"floor": "2F", "x": 17.4, "y": -0.75, "z": 1.15, "to": [21, 5.9, 2.6], "power": "east", "energy": 18.0, "range": 11.0, "angle": 20, "color": "#cfe0ff"},
        {"floor": "2F", "x": 20, "y": 1.0, "z": 5.4, "power": "east", "energy": 1.4, "range": 8.0},
        # 海洋馆：鲸腹下冷光 + 去沉船展厅的门
        {"floor": "1F", "x": 19, "y": -0.8, "z": 4.5, "to": [19, -0.8, 0.0], "power": "west", "energy": 3.0, "range": 7.0, "angle": 48, "color": "#bcd4ff"},
        {"floor": "1F", "x": 25.6, "y": 1.0, "z": 3.2, "power": "west", "energy": 1.6, "range": 4.5},
        # 卸货平台：吊箱下冷白顶光（视觉中心）+ 货梯门 + 高台
        {"floor": "B1", "x": 39.5, "y": 16.5, "z": 3.7, "to": [39.5, 16.6, -0.54], "power": "b1", "energy": 7.0, "range": 8.0, "angle": 66, "color": "#dfe8ff"},
        {"floor": "B1", "x": 34.5, "y": 13.0, "z": 5.4, "power": "b1", "energy": 2.0, "range": 10.0},
        {"floor": "B1", "x": 44.5, "y": 19.0, "z": 5.4, "power": "b1", "energy": 2.0, "range": 10.0},
        {"floor": "B1", "x": 46.0, "y": 23.0, "z": 3.0, "power": "always", "energy": 1.2, "range": 4.5, "color": "#50ff90"},
        {"floor": "B1", "x": 47.4, "y": 18.0, "z": 3.4, "power": "always", "energy": 1.0, "range": 3.4, "color": "#ff3020"},
        {"floor": "B1", "x": 40.5, "y": 10.8, "z": 3.4, "power": "always", "energy": 1.0, "range": 3.4, "color": "#ff3020"},
        {"floor": "B1", "x": 46.0, "y": 22.6, "z": 2.6, "power": "b1", "energy": 2.4, "range": 5.0},
        {"floor": "B1", "x": 35.0, "y": 22.6, "z": 3.4, "power": "b1", "energy": 1.6, "range": 5.0},
    ]
    out["pipes"] = [
        {"floor": "B1", "x": 5.0, "y": 4.72, "z": 2.38, "len": 12.0},
        {"floor": "B1", "x": 21.5, "y": -1.25, "z": 2.0, "len": 11.0},
        {"floor": "B1", "x": 22.0, "y": 13.7, "z": 2.3, "len": 19.0, "dz": B1_STEP},
    ]
    out["lanterns"] = [
                {"floor": "1F", "x": 1.88, "y": 22.5, "z": 1.9, "yaw": 90},        # 员工走廊折角
        {"floor": "1F", "x": -21.8, "y": -14.28, "z": 2.4, "yaw": 180},    # 剥制工作室后门
        {"floor": "B1", "x": 28.12, "y": 8.2, "z": 1.9 - 0.54, "yaw": -90},
        {"floor": "1F", "x": 20.12, "y": -13.9, "z": 2.3, "yaw": -90},     # 厨房：防火卷帘旁
        {"floor": "2F", "x": 40.6, "y": 5.12, "z": 2.5, "yaw": 180},       # 东侧楼梯二层出口
        {"floor": "B1", "x": -11.12, "y": 4.4, "z": 2.2, "yaw": 90},       # 锅炉间东口（回地下走廊）
        {"floor": "B1", "x": -37.0, "y": 9.88, "z": 2.2, "yaw": 0},        # 库房油桶
        {"floor": "1F", "x": 1.5, "y": 9.12, "z": 2.5, "yaw": 180},        # 售票大厅：钉板的圆厅大门旁
        {"floor": "1F", "x": -30.88, "y": 7.6, "z": 2.4, "yaw": -90},      # 化石大厅：去标本长廊的门旁
        {"floor": "B1", "x": 29.88, "y": 3.9, "z": 1.9 - 0.54, "yaw": 90}, # 货运通道东段
        {"floor": "B1", "x": -1.75, "y": 4.88, "z": 2.1, "yaw": 0},          # 下地下后正对的墙：照亮指路牌
        {"floor": "B1", "x": 1.88, "y": 2.2, "z": 2.0, "yaw": 90},          # 楼梯底的门旁（楼梯井一侧）
        {"floor": "B1", "x": 28.12, "y": -4.0, "z": 2.0 - 0.54, "yaw": -90},   # 货运通道拐角
        {"floor": "B1", "x": -19.88, "y": 4.0, "z": 2.2, "yaw": -90},      # 锅炉间西口（通藏品库房）
        {"floor": "1F", "x": 8.9, "y": 21.12, "z": 1.9, "yaw": 180},      # 礼品店员工门旁
        {"floor": "1F", "x": 6.12, "y": 11.9, "z": 2.3, "yaw": -90},       # 礼品店卷帘旁（店内）
        {"floor": "2F", "x": -30.88, "y": 1.5, "z": 2.4, "yaw": -90},      # 鸟类馆门旁
        {"floor": "2F", "x": -28.9, "y": -4.12, "z": 2.4, "yaw": 0},       # 员工楼梯 2F 出口（楼梯间内）
        {"floor": "B1", "x": 13.88, "y": 5.6, "z": 1.2, "yaw": 90},        # 下 3 级台阶
        {"floor": "1F", "x": 40.0, "y": 5.12, "z": 2.4, "yaw": 180},       # 东侧楼梯进门
        {"floor": "1F", "x": 38.6, "y": 9.88, "z": 2.4, "yaw": 0},         # 东侧楼梯第一跑起步
        {"floor": "1F", "x": -2.4, "y": 21.12, "z": 1.9, "yaw": 180},      # 员工走廊：衣帽间门
        {"floor": "2F", "x": 42.7, "y": -9.88, "z": 2.5, "yaw": 180},      # 修复室货梯
        {"floor": "1F", "x": -29.4, "y": -8.92, "z": 2.5, "yaw": 0},       # 员工楼梯绿卡门
        {"floor": "B1", "x": 21.0, "y": 5.12, "z": 2.3 + B1_STEP, "yaw": 180, "cold": True},    # 冷藏标本库（隔窗可见）
        {"floor": "1F", "x": -33.88, "y": -6.0, "z": 4.3, "yaw": 90},      # 员工楼梯中间平台
        {"floor": "1F", "x": 35.12, "y": 6.8, "z": 4.3, "yaw": 90},        # 东侧楼梯中间平台
        {"floor": "1F", "x": 30.45, "y": 2.0, "z": 2.0, "yaw": 90},        # 船头入口（两侧舷灯）

        {"floor": "1F", "x": -41.88, "y": 0.5, "z": 2.0, "yaw": -90},      # 暗房地板检修盖上方
        {"floor": "1F", "x": 30.45, "y": -2.0, "z": 2.0, "yaw": 90},
        {"floor": "2F", "x": 40.3, "y": -2.95, "z": 2.6, "yaw": 180},      # 修复室南门上方（楼梯口看得见）
        {"floor": "2F", "x": -44.88, "y": -1.4, "z": 2.8, "yaw": -90},     # 西翼配电箱
        {"floor": "B1", "x": -28.12, "y": 6.0, "z": 2.4, "yaw": 90},       # 库房手摇台
        {"floor": "B1", "x": 37.12, "y": -5.2, "z": 2.6 + B1_STEP, "yaw": -90},  # 收货间出口
        {"floor": "B1", "x": 12.0, "y": -6.88, "z": 2.6, "yaw": 180},      # 发电机房（从观察窗看得见）
        {"floor": "B1", "x": -8.0, "y": 6.52, "z": 2.0, "yaw": 180},       # 地下走廊折角
        {"floor": "B1", "x": -4.88, "y": 4.0, "z": 2.0, "yaw": -90},
        {"floor": "B1", "x": -17.4, "y": 8.88, "z": 2.4, "yaw": 0},        # 锅炉间南墙：绕行路上的光
        {"floor": "1F", "x": -14.0, "y": -17.88, "z": 2.3, "yaw": 180},    # 装箱间北墙：绕行路上的光
        {"floor": "1F", "x": -7.3, "y": -14.52, "z": 2.2, "yaw": 0},       # 员工后廊防火门
        {"floor": "1F", "x": 9.7, "y": -14.52, "z": 2.2, "yaw": 0},
        {"floor": "B1", "x": 22.0, "y": 0.38, "z": 2.0, "yaw": 0},         # 管道间
        {"floor": "1F", "x": 41.5, "y": -1.88, "z": 2.0, "yaw": 0},        # 船长舱内
        {"floor": "B1", "x": 46.0, "y": 23.55, "z": 3.4 + B1_STEP, "yaw": 0}, # 出口货梯门上
        {"floor": "1F", "x": -36.15, "y": -10.0, "z": 2.4, "yaw": 90},     # 标本长廊北端拐角，照向东侧短廊
        {"floor": "1F", "x": -36.15, "y": 4.0, "z": 2.4, "yaw": 90},
        {"floor": "1F", "x": -27.15, "y": -11.05, "z": 2.0, "yaw": 90},     # 剥制工作室门旁
    ]
    # 标牌：挂在出口上方的墙上（有底板，面朝来人）
    out["signs"] = [
        {"floor": "1F", "x": -8.85, "y": 0.0, "z": 3.3, "yaw": 90, "text": "西翼 · 化石大厅", "big": True},
        {"floor": "1F", "x": 8.85, "y": 0.0, "z": 3.3, "yaw": -90, "text": "东翼 · 海洋馆", "big": True},
        {"floor": "1F", "x": -1.0, "y": 3.11, "z": 2.1, "yaw": 0, "text": "↓ 地下", "small": True},
        {"floor": "2F", "x": -7.5, "y": -2.5, "z": 3.4, "yaw": 90, "text": "西翼 · 化石栈道", "big": True},
        {"floor": "2F", "x": 8.6, "y": 0.0, "z": 3.4, "yaw": -90, "text": "东翼 · 演讲厅", "big": True},
        {"floor": "1F", "x": -3.2, "y": 2.85, "z": 2.9, "yaw": 0, "text": "↑ 二层回廊"},
        {"floor": "2F", "x": -30.88, "y": -2.6, "z": 2.4, "yaw": 90, "text": "← 鸟类馆"},
        {"floor": "B1", "x": 31.86, "y": 13.0, "z": 2.0 - 0.54, "yaw": -90, "text": "卸货平台 · 出口货梯", "small": True},
        {"floor": "B1", "x": -39.86, "y": 1.6, "z": 1.8, "yaw": 90, "text": "↑ 一层暗房", "small": True},
        {"floor": "B1", "x": 46.0, "y": 23.86, "z": 2.75 - 0.54, "yaw": 180, "text": "出口货梯"},
        {"floor": "1F", "x": -23.35, "y": -1.6, "z": 1.2, "yaw": 90, "text": "← 标本长廊", "small": True},
        {"floor": "B1", "x": 0.0, "y": 4.88, "z": 2.1, "yaw": 180, "text": "← 洗消间", "small": True},
        {"floor": "B1", "x": 0.0, "y": 4.88, "z": 1.84, "yaw": 180, "text": "← 货运通道", "small": True},
        {"floor": "B1", "x": 6.62, "y": 3.4, "z": 2.3, "yaw": 90, "text": "洗消间", "small": True},
        {"floor": "B1", "x": 6.58, "y": 3.4, "z": 2.3, "yaw": -90, "text": "洗消间", "small": True},
        {"floor": "B1", "x": 12.0, "y": 3.13, "z": 2.4, "yaw": 0, "text": "发电机房", "small": True},
        {"floor": "2F", "x": -2.1, "y": -6.36, "z": 1.6, "yaw": 180, "text": "↓ 一层", "small": True},
        {"floor": "2F", "x": -27.12, "y": -5.3, "z": 2.1, "yaw": -90, "text": "化石栈道 · 鸟类馆 →", "small": True},
        {"floor": "B1", "x": -12.4, "y": 7.3, "z": 2.95, "yaw": 90, "text": "藏品库房（锅炉后面）", "small": True},
        {"floor": "B1", "x": -19.86, "y": 7.8, "z": 1.65, "yaw": 90, "text": "检修管沟 · 藏品库房", "small": True},
        {"floor": "B1", "x": 28.14, "y": 0.75, "z": 1.4, "yaw": 90, "text": "检修用 · 只出不进", "small": True},
        {"floor": "1F", "x": 1.86, "y": 21.7, "z": 1.7, "yaw": -90, "text": "礼品店 →", "small": True},
        {"floor": "1F", "x": -24.82, "y": -10.0, "z": 0.3, "yaw": 90, "text": "标本长廊", "small": True},
        {"floor": "B1", "x": 0.0, "y": 4.88, "z": 1.58, "yaw": 180, "text": "锅炉间 · 藏品库房 →", "small": True},
        {"floor": "B1", "x": 28.12, "y": 11.0, "z": 1.9 - 0.54, "yaw": 90, "text": "收货间", "small": True},
        {"floor": "B1", "x": -19.88, "y": 6.4, "z": 2.0, "yaw": 90, "text": "藏品库房 →", "small": True},
        {"floor": "B1", "x": -11.12, "y": 5.6, "z": 2.0, "yaw": -90, "text": "地下走廊 · 圆厅 →", "small": True},
        
        {"floor": "1F", "x": -37.2, "y": 7.08, "z": 2.4, "yaw": 180, "text": "← 化石大厅 · 圆厅", "small": True},
        {"floor": "2F", "x": -27.12, "y": -7.6, "z": 2.1, "yaw": -90, "text": "↓ 一层（不通地下）", "small": True},
        {"floor": "1F", "x": -22.6, "y": -15.88, "z": 1.7, "yaw": 0, "text": "收发室 →", "small": True},
        {"floor": "2F", "x": -38.2, "y": -2.7, "z": 2.55, "yaw": 0, "text": "手轮 · 1–6 号架 →", "small": True},
        {"floor": "1F", "x": -30.88, "y": 3.6, "z": 2.4, "yaw": 90, "text": "← 标本长廊 · 员工楼梯"},
        {"floor": "1F", "x": 30.35, "y": 0.0, "z": 2.42, "yaw": -90, "text": "灰港号"},
        {"floor": "2F", "x": 38.42, "y": 2.2, "z": 2.5, "yaw": -90, "text": "← 修复室", "small": True},
        {"floor": "2F", "x": 44.0, "y": -9.86, "z": 2.75, "yaw": 0, "text": "货梯", "small": True},
        {"floor": "1F", "x": -37.2, "y": -11.08, "z": 2.4, "yaw": 0, "text": "剥制工作室 →"},
        # 中间平台：每段楼梯口上方各一块，箭头指的就是脚下这一段
        {"floor": "1F", "x": 41.2, "y": 9.86, "z": 2.0, "yaw": 180, "text": "二层 →", "small": True},
        {"floor": "1F", "x": 30.0, "y": 4.88, "z": 2.6, "yaw": 180, "text": "← 东侧楼梯"},
    ]
    for sg in out["signs"]:
        sg["color"] = SIGN
    out["labels"] = [
        {"floor": "2F", "x": 39.5, "y": -1.2, "z": 2.2, "range": 7.0, "color": "#ffd27a",
         "text": "【假设】第二次探索可从东侧楼梯直达修复室（文档未定）"},
        {"floor": "2F", "x": 38.0, "y": -4.4, "z": 2.6, "range": 7.0, "color": "#ffd27a",
         "text": "【假设】东翼配电箱放在修复室"},
    ]
    for (x, y) in [(33.2, 13), (47, 11.2), (40, 23)]:
        B.append(box(x - 0.8, y - 0.8, x + 0.8, y + 0.8, FB2, FB2 + 2.2, "#ff2020", collide=False,
                     name="守点刷怪口", group="trigger", alpha=0.25))
    return out


if __name__ == "__main__":
    data = build()
    os.makedirs(os.path.join(PROJ, "data"), exist_ok=True)
    p = os.path.join(PROJ, "data", "level.json")
    with open(p, "w", encoding="utf-8") as f:
        json.dump(data, f, ensure_ascii=False, indent=1)
    nr = sum(len(f["rooms"]) for f in data["floors"].values())
    print("rooms", nr, "doors", len(data["doors"]), "items", len(data["items"]), "boxes", len(data["boxes"]),
          "ramps", len(data["ramps"]))
    for n in data["notes"]:
        print("NOTE", n.encode("ascii", "backslashreplace").decode())
