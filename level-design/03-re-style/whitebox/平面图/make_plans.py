# -*- coding: utf-8 -*-
"""生成博物馆白盒三层平面图（SVG）。单位：米，上北下南，x 向东，y 向南。
改布局时只改下面的 FLOORS 数据，再运行：python make_plans.py
"""
import os, math

S = 11          # 像素/米
PAD = 40        # 外边距（像素）
OUT = os.path.dirname(os.path.abspath(__file__))

ZONE = {   # 区域底色（与“白盒视觉标记规范”一致）
    "old":   ("#f2c9b3", "老馆"),
    "oldst": ("#d9a58c", "老馆员工区"),
    "new":   ("#c9d7e6", "新馆"),
    "newst": ("#a9bcd1", "新馆员工区"),
    "b1":    ("#cfcfcf", "地下"),
    "save":  ("#e4d6f3", "存档室"),
    "stair": ("#ffffff", "楼梯"),
    "void":  ("none",    "挑空（下层空间）"),
}
DOOR = {   # 门框色（与“门的标记”表一致）
    "plain": ("#b08a5a", "无锁门"),
    "staff": ("#e6c229", "员工钥匙"),
    "green": ("#2e9e4f", "绿卡"),
    "blue":  ("#2f63c9", "蓝卡"),
    "gold":  ("#c9961a", "金卡"),
    "crow":  ("#6b3f1f", "撬棍木板"),
    "power": ("url(#stripe)", "供电卷帘 / 升降机"),
    "crank": ("#7a7a7a", "曲柄"),
    "oneway": ("#d0312d", "单向（三角指向可通行方向）"),
    "crouch": ("#e08a2e", "卡住的卷帘（蹲行）"),
    "window": ("#7fb3d5", "观察窗（只看不能过）"),
}
ITEM = {
    "key":   ("#2f63c9", "主线钥匙道具"),
    "goal":  ("#d0312d", "供电点 / 出口"),
    "clue":  ("#ffffff", "线索"),
    "gun":   ("#e08a2e", "武器 / 可选物资"),
}

# 房间：(名称, 区域, 形状) 形状为 ("r", x0,y0,x1,y1) / ("c", cx,cy,r) / ("ring", cx,cy,r0,r1) / ("p", [(x,y)...])
# 门：(x, y, 方向 'h'=开在东西向墙上 / 'v'=开在南北向墙上, 类型, 宽度m, 单向方向(dx,dy)或None, 标注)
# 道具：(x, y, 类型, 名称)
FLOORS = {
"1F": {
  "title": "1F 平面图（标高 0）",
  "rooms": [
    ("售票大厅", "old", ("r", -6, 9, 6, 17)),
    ("衣帽间", "oldst", ("r", -6, 17, -1, 21)),
    ("礼品店", "old", ("r", 6, 11, 14, 21)),
    ("员工走廊", "oldst", ("r", -10, 21, 2, 22.8)),
    ("安保室", "save", ("r", -14, 19, -10, 24)),
    ("", "oldst", ("r", 3, 24.6, 5, 26.4)),
    ("收发室", "oldst", ("r", -3, -14.4, 3, -9.0)),
    ("员工后廊", "oldst", ("r", -9, -16, 8, -14.4)),
    ("化石大厅", "old", ("r", -31, -4, -11, 8)),
    ("", "old", ("r", -11, -1.5, -8.6, 1.5)),
    ("", "old", ("r", -38.4, 4.8, -31, 7.2)),
    ("标本长廊", "old", ("r", -38.4, -11.2, -36, 7.2)),
    ("", "old", ("r", -38.4, -11.2, -27, -8.8)),
    ("暗房", "save", ("r", -42, -3, -38.4, 1)),
    ("储藏间", "old", ("r", -42, 2, -38.4, 6)),
    ("剥制工作室", "old", ("r", -27, -14.4, -19, -6)),
    ("员工楼梯", "stair", ("r", -34, -8.8, -27, -4)),
    ("圆厅", "old", ("c", 0, 0, 9)),
    ("下B1", "stair", ("r", -2, -3, 2, 3)),
    ("", "new", ("r", 8.6, -1.5, 11, 1.5)),
    ("海洋馆", "new", ("p", [(11, -6), (23, -6), (27, -2), (27, 6), (11, 6)])),
    ("沉船展厅", "new", ("r", 27, -5, 45, 5)),
    ("咖啡厅", "save", ("r", 31, -13, 41, -5)),
    ("厨房", "newst", ("r", 20, -16, 31, -8)),
    ("东侧楼梯", "stair", ("r", 35, 5, 42, 10)),
    ("装箱间", "oldst", ("r", -19, -18, -9, -14.4)),
    ("", "oldst", ("r", -27, -16, -19, -14.4)),
    ("员工休息室", "oldst", ("r", 8, -18, 15, -14.4)),
    ("", "oldst", ("r", 15, -16, 20, -14.4)),
    ("票务室", "oldst", ("r", -10, 11, -6, 15)),
    ("器材室", "oldst", ("r", -17, -14.4, -10, -10.4)),
    ("珍本室", "oldst", ("r", -42.4, -8, -38.4, -4.4)),
    ("", "oldst", ("r", 0.2, 22.8, 7.8, 24.6)),
    ("", "oldst", ("r", 6, 21, 14, 22.8)),
    ("标本龛", "old", ("r", -36, -1.2, -31, 2.2)),
  ],
  "deco": [("ellipse", 36, 0, 7, 2, ""), ("rect", 13, 1, 19, 5, "积水")],
  "doors": [
    (-10, 21.9, "v", "plain", 1, None, ""),
    (-3.5, 21, "h", "plain", 1.2, None, ""),
    (10, 21, "h", "staff", 1.2, None, ""),
    (6, 14, "v", "oneway", 3, (-1, 0), "卷帘"),
    (0, 9, "h", "crow", 2, None, ""),
    (0, -9.0, "h", "oneway", 1.2, (0, 1), ""),
    (0, -14.4, "h", "plain", 1, None, ""),
    (-9.8, 0, "v", "crouch", 3, None, ""),
    (-31, 6, "v", "plain", 2, None, ""),
    (-38.4, -1, "v", "plain", 0.9, None, ""),
    (-38.4, 3.6, "v", "crow", 1.2, None, ""),
    (-27, -10, "v", "plain", 1.2, None, ""),
    (-23, -14.4, "h", "oneway", 1.2, (0, -1), ""),
    (-28, -8.8, "h", "green", 1.2, None, ""),
    (9.8, 0, "v", "power", 3, None, "西翼供电"),
    (27, 1, "v", "plain", 2, None, ""),
    (36, -5, "h", "crow", 1.2, None, ""),
    (31, -10.5, "v", "plain", 0.9, None, ""),
    (20, -15.2, "v", "oneway", 1.6, (-1, 0), "防火卷帘（只能从厨房拉起）"),
    (41.2, 5, "h", "blue", 1.2, None, ""),
    (0, 3, "h", "power", 3, None, "_东翼供电"),
    (4, 24.6, "h", "staff", 0.9, None, "清洁间"),
    (-6, 13, "v", "green", 1.0, None, "票务室"),
    (-6, 14.3, "v", "window", 1.0, None, "售票窗"),
    (-12, -14.4, "h", "green", 1.0, None, "器材室"),
    (-38.4, -6.2, "v", "blue", 1.0, None, "珍本室"),
    (41.4, 2.0, "h", "oneway", 0.9, (0, 1), "船长舱舷门"),
    (-31, 0.5, "v", "window", 2.4, None, "观察窗"),
    (-2.6, 17, "h", "window", 1.4, None, "小窗"),
    (-1.5, -14.4, "h", "window", 1.4, None, "递件窗"),
    (31, -12.0, "v", "window", 1.6, None, "送餐窗"),
  ],
  "items": [
    (-5.3, 20.3, "key", "员工钥匙"), (10, 16.8, "key", "撬棍"), (-23.5, -10, "key", "绿卡"),
    (1.2, -5.5, "goal", "供电面板 0/3"), (22, 3, "clue", "铭牌"), (41, 0, "key", "蓝卡（船长舱）"),
    (34, -7, "gun", "霰弹枪"), (-41.3, 5.3, "gun", "弹药"),
  ],
  "notes": ["南侧单层起始区：安保室 → 衣帽间 → 礼品店 → 售票大厅 → 圆厅",
            "西翼内环：圆厅 → 收发室 → 员工后廊 ← 剥制工作室 ← 标本长廊 ← 化石大厅 ← 圆厅"],
},
"2F": {
  "title": "2F 平面图（标高 +500，起始区为单层）",
  "rooms": [
    ("圆厅回廊", "old", ("ring", 0, 0, 6.5, 9)),
    ("化石大厅（挑空）", "void", ("r", -31, -4, -11, 8)),
    ("员工楼梯", "stair", ("r", -34, -8.8, -27, -4)),
    ("化石栈道", "old", ("r", -31, -4, -11, -2)),
    ("", "old", ("r", -31, -4, -29, 8)),
    ("", "old", ("r", -11, -4, -8.1, -1)),
    ("鸟类馆", "old", ("r", -45, -2, -31, 8)),
    ("昆虫标本室", "old", ("r", -38, 8, -27, 14)),
    ("档案室", "oldst", ("r", -44, -10, -34, -2)),
    ("演讲厅", "new", ("p", [(13, -6), (27, -6), (27, 4), (23, 6), (13, 6)])),
    ("", "new", ("r", 8.7, -1.5, 13, 1.5)),
    ("行政走廊", "newst", ("r", 13, -8.4, 29, -6)),
    ("馆长办公室", "newst", ("r", 29, -12, 37, -5)),
    ("修复室", "new", ("r", 37, -12, 45, -3)),
    ("东翼 2F 走廊", "new", ("r", 27, 2.6, 42, 5)),
    ("", "new", ("r", 38.5, -3, 40.5, 2.6)),
    ("东侧楼梯", "stair", ("r", 35, 5, 42, 10)),
    ("", "stair", ("r", 43, -12, 45, -10)),
    ("沉船展厅（挑空）", "void", ("p", [(27, -5), (37, -5), (37, -3), (38.5, -3), (38.5, 2.6), (27, 2.6)])),
  ],
  "deco": [("rect", -41, 1, -35, 5, "立体布景"), ("rect", 15, -5, 25, -1.5, "环形座位")],
  "doors": [
    (-27.8, -4, "h", "plain", 1.2, None, ""),
    (-31, 3, "v", "plain", 2, None, ""),
    (-35, 8, "h", "plain", 1.6, None, ""),
    (-30, 8, "h", "plain", 1.6, None, ""),
    (-20, -2, "h", "oneway", 2, (0, 1), "_破损护栏 跳下"),
    (-9.8, -2.5, "v", "power", 3, None, "西翼供电"),
    (-39, -2, "h", "crank", 2, None, "手摇卷帘"),
    (-34, -6.5, "v", "oneway", 1.2, (1, 0), ""),
    (10.9, 0, "v", "power", 3, None, "东翼供电"),
    (20, -6, "h", "gold", 1.2, None, ""),
    (29, -7.2, "v", "plain", 1.2, None, ""),
    (37, -8.5, "v", "oneway", 1, (1, 0), ""),
    (39.5, -3, "h", "plain", 1.2, None, ""),
    (27, 3.3, "v", "plain", 1.2, None, ""),
    (41.2, 5, "h", "plain", 1.2, None, ""),
    (44, -10, "h", "power", 1.6, None, "升降机"),
    (31, -5, "h", "window", 2.4, None, "观察窗"),
    (37.2, 5, "h", "window", 1.8, None, "观察窗"),
  ],
  "items": [
    (-44, -0.5, "goal", "西翼配电"), (-43, 6.5, "clue", "索引卡"), (-32, 12, "gun", "腰包（展柜）"),
    (-42, -5.75, "key", "金卡（密集架）"), (33, -10, "key", "启动钥匙"), (38, -6.2, "key", "曲柄"),
    (38, -4.4, "goal", "东翼配电"), (19, 4.5, "key", "保险丝"),
  ],
  "notes": ["西翼小环：栈道 → 鸟类馆 → 昆虫标本室 → 栈道；档案室推柜单向通员工楼梯",
            "东翼环：演讲厅 → 行政走廊（金卡）→ 馆长办公室 → 侧门 → 修复室 → 走廊 → 演讲厅"],
},
"B1": {
  "title": "B1 平面图（标高 -450，楼梯位于圆厅正下方）",
  "rooms": [
    ("上1F", "stair", ("r", -2, -3, 2, 3)),
    ("地下走廊", "b1", ("r", -3, 3, 14, 5)),
    ("", "b1", ("r", 12, 5, 14, 14)),
    ("", "b1", ("r", 12, 12, 32, 14)),
    ("藏品库房", "b1", ("r", -40, -2, -28, 10)),
    ("洗消间", "b1", ("r", 3, -5, 8, 3)),
    ("发电机房", "b1", ("r", 8, -7, 16, 3)),
    ("收货间", "b1", ("r", 37, -12, 45, -3)),
    ("", "b1", ("r", 28, -5, 37, -3)),
    ("", "b1", ("r", 28, -5, 30, 12)),
    ("卸货平台", "b1", ("r", 32, 10, 48, 24)),
    ("", "stair", ("r", 43, -12, 45, -10)),
    ("管道间", "b1", ("r", 16, -1.5, 28, 0.5)),
    ("冷藏标本库", "b1", ("r", 14, 5, 28, 12)),
    ("锅炉间", "b1", ("r", -20, 3, -11, 9)),
    ("", "b1", ("r", -28, 3, -20, 5)),
    ("", "b1", ("r", -11, 6.4, -5, 8.4)),
    ("", "b1", ("r", -5, 3, -3, 8.4)),
    ("出口货梯", "b1", ("r", 44.5, 24, 47.5, 26.8)),
    ("检修管沟", "b1", ("r", -28, 7.2, -20, 8.4)),
  ],
  "deco": [("rect", -38, -1, -30, 3, "密集架"), ("rect", 10, -6, 14, -3.5, "发电机"), ("rect", 36, 16, 40, 19, "吊挂货箱")],
  "doors": [
    (0, 3, "h", "plain", 3, None, ""),
    (-28, 4, "v", "plain", 1.2, None, ""),
    (5.5, 3, "h", "gold", 1.2, None, ""),
    (8, -1, "v", "plain", 1.2, None, ""),
    (13.0, 5, "h", "plain", 1.5, None, "下 3 级台阶"),
    (-28, 7.8, "v", "crouch", 1.0, None, "检修管沟"),
    (32, 13, "v", "power", 1.8, None, "地下供电"),
    (37, -4, "v", "plain", 1.2, None, ""),
    (12, 3, "h", "window", 3.0, None, "观察窗"),
    (46, 24, "h", "power", 2.6, None, "货梯门"),
    (44, -10, "h", "power", 1.6, None, "升降机"),
    (16, -0.5, "v", "oneway", 1.2, (1, 0), "管道间（只能从发电机房开）"),
    (28, -0.5, "v", "plain", 1.2, None, "管道间"),
    (14, 8.5, "v", "window", 2.4, None, "观察窗"),
    (28, 8.5, "v", "window", 2.4, None, "观察窗"),
    (21, 12, "h", "plain", 1.2, None, "冷藏标本库"),
    (28, 6.2, "v", "oneway", 1.0, (1, 0), "冷库东门"),
  ],
  "items": [(-37, 8, "key", "燃料（密集架后）"), (9.4, 1.8, "goal", "地下配电"), (45, 22, "goal", "出口货梯")],
  "notes": ["燃料在西端库房，发电机在中段，出口在东南角卸货平台",
            "库房西侧爬梯通 1F 暗房（检修盖只能从下面打开，之后双向）"],
},
}

BOUNDS = (-47, -18, 50, 28)   # 三层统一画幅，方便叠图对位


def X(x): return PAD + (x - BOUNDS[0]) * S
def Y(y): return PAD + 34 + (y - BOUNDS[1]) * S


def esc(t): return t.replace("&", "&amp;").replace("<", "&lt;")


def shape_svg(shp, fill, dashed=False):
    st = 'stroke="#333" stroke-width="2"' + (' stroke-dasharray="6 4"' if dashed else "")
    k = shp[0]
    if k == "r":
        x0, y0, x1, y1 = shp[1:]
        return f'<rect x="{X(x0):.1f}" y="{Y(y0):.1f}" width="{(x1-x0)*S:.1f}" height="{(y1-y0)*S:.1f}" fill="{fill}" {st}/>'
    if k == "c":
        cx, cy, r = shp[1:]
        return f'<circle cx="{X(cx):.1f}" cy="{Y(cy):.1f}" r="{r*S:.1f}" fill="{fill}" {st}/>'
    if k == "ring":
        cx, cy, r0, r1 = shp[1:]
        return (f'<circle cx="{X(cx):.1f}" cy="{Y(cy):.1f}" r="{r1*S:.1f}" fill="{fill}" {st}/>'
                f'<circle cx="{X(cx):.1f}" cy="{Y(cy):.1f}" r="{r0*S:.1f}" fill="#fafafa" stroke="#333" stroke-width="2" stroke-dasharray="6 4"/>')
    if k == "p":
        pts = " ".join(f"{X(x):.1f},{Y(y):.1f}" for x, y in shp[1])
        return f'<polygon points="{pts}" fill="{fill}" {st}/>'


def center(shp):
    k = shp[0]
    if k == "r": return ((shp[1]+shp[3])/2, (shp[2]+shp[4])/2)
    if k in ("c", "ring"): return (shp[1], shp[2] - (7.7 if k == "ring" else 0))
    xs = [p[0] for p in shp[1]]; ys = [p[1] for p in shp[1]]
    return (sum(xs)/len(xs), sum(ys)/len(ys))


def door_svg(d):
    x, y, o, t, w, ow, lab = d
    col = DOOR[t][0]
    th = 0.7
    if o == "h":
        rx, ry, rw, rh = X(x - w/2), Y(y - th/2), w*S, th*S
    else:
        rx, ry, rw, rh = X(x - th/2), Y(y - w/2), th*S, w*S
    out = [f'<rect x="{rx:.1f}" y="{ry:.1f}" width="{rw:.1f}" height="{rh:.1f}" fill="{col}" stroke="#111" stroke-width="1"/>']
    if t == "crow":
        out.append(f'<line x1="{rx:.1f}" y1="{ry:.1f}" x2="{rx+rw:.1f}" y2="{ry+rh:.1f}" stroke="#fff" stroke-width="1.5"/>')
    if ow:
        dx, dy = ow
        cx, cy = X(x) + dx*S*1.1, Y(y) + dy*S*1.1
        a = 0.55*S
        px, py = -dy, dx
        pts = [(cx + dx*a, cy + dy*a), (cx - dx*a*0.4 + px*a*0.7, cy - dy*a*0.4 + py*a*0.7),
               (cx - dx*a*0.4 - px*a*0.7, cy - dy*a*0.4 - py*a*0.7)]
        out.append('<polygon points="' + " ".join(f"{a_:.1f},{b_:.1f}" for a_, b_ in pts) + '" fill="#d0312d"/>')
    if lab:
        below = lab.startswith("_"); lab = lab.lstrip("_")
        lx, ly = X(x) + (1.0*S if o == "v" else 0), Y(y) + ((1.9*S if below else -0.9*S) if o == "h" else 0)
        anchor = "start" if o == "v" else "middle"
        out.append(f'<text x="{lx:.1f}" y="{ly:.1f}" font-size="10" text-anchor="{anchor}" fill="#222" '
                   f'stroke="#fff" stroke-width="3" paint-order="stroke">{esc(lab)}</text>')
    return "".join(out)


def build(key, fl):
    W = (BOUNDS[2]-BOUNDS[0])*S + PAD*2 + 230
    H = (BOUNDS[3]-BOUNDS[1])*S + PAD*2 + 34 + 40
    o = [f'<svg xmlns="http://www.w3.org/2000/svg" width="{W:.0f}" height="{H:.0f}" viewBox="0 0 {W:.0f} {H:.0f}" '
         f'font-family="Microsoft YaHei, PingFang SC, Noto Sans CJK SC, sans-serif">',
         '<defs><pattern id="stripe" width="6" height="6" patternUnits="userSpaceOnUse" patternTransform="rotate(45)">'
         '<rect width="6" height="6" fill="#f2c200"/><rect width="3" height="6" fill="#111"/></pattern>'
         '<pattern id="stairs" width="6" height="6" patternUnits="userSpaceOnUse"><rect width="6" height="6" fill="#fff"/>'
         '<line x1="0" y1="0" x2="6" y2="0" stroke="#888" stroke-width="2"/></pattern></defs>',
         f'<rect width="{W:.0f}" height="{H:.0f}" fill="#fafafa"/>',
         f'<text x="{PAD}" y="{PAD}" font-size="20" font-weight="bold" fill="#111">{esc(fl["title"])}</text>']
    # 10 m 网格
    for gx in range(-40, 51, 10):
        o.append(f'<line x1="{X(gx):.1f}" y1="{Y(BOUNDS[1]):.1f}" x2="{X(gx):.1f}" y2="{Y(BOUNDS[3]):.1f}" stroke="#e6e6e6"/>')
    for gy in range(-10, 28, 10):
        o.append(f'<line x1="{X(BOUNDS[0]):.1f}" y1="{Y(gy):.1f}" x2="{X(BOUNDS[2]):.1f}" y2="{Y(gy):.1f}" stroke="#e6e6e6"/>')
    for name, z, shp in fl["rooms"]:
        fill = "url(#stairs)" if z == "stair" else ZONE[z][0]
        o.append(shape_svg(shp, fill, dashed=(z == "void")))
    for d in fl.get("deco", []):
        if d[0] == "ellipse":
            _, cx, cy, rx, ry, lab = d
            o.append(f'<ellipse cx="{X(cx):.1f}" cy="{Y(cy):.1f}" rx="{rx*S:.1f}" ry="{ry*S:.1f}" fill="none" stroke="#555" stroke-dasharray="4 3"/>')
        else:
            _, x0, y0, x1, y1, lab = d
            cx, cy = (x0+x1)/2, (y0+y1)/2
            o.append(f'<rect x="{X(x0):.1f}" y="{Y(y0):.1f}" width="{(x1-x0)*S:.1f}" height="{(y1-y0)*S:.1f}" fill="none" stroke="#555" stroke-dasharray="4 3"/>')
        o.append(f'<text x="{X(cx):.1f}" y="{Y(cy)+4:.1f}" font-size="9" fill="#555" text-anchor="middle">{esc(lab)}</text>')
    for name, z, shp in fl["rooms"]:
        if not name: continue
        cx, cy = center(shp)
        if name == "标本长廊": cx, cy = -37.2, -2  # 竖排在长廊里
        if name == "圆厅": cx, cy = -4.5, 6.2
        if name == "档案室": cx, cy = -39, -8.3
        if name in ("标本长廊",):
            o.append(f'<text x="{X(cx):.1f}" y="{Y(cy):.1f}" font-size="11" font-weight="bold" fill="#111" text-anchor="middle" writing-mode="tb">{esc(name)}</text>')
            continue
        fs = 13 if name in ("圆厅", "化石大厅", "海洋馆", "沉船展厅", "演讲厅", "卸货平台", "圆厅回廊") else 11
        dy = -6 if name == "沉船展厅" else 0
        o.append(f'<text x="{X(cx):.1f}" y="{Y(cy)+4+dy:.1f}" font-size="{fs}" font-weight="bold" fill="#111" text-anchor="middle" '
                 f'stroke="#fafafa" stroke-width="3" paint-order="stroke">{esc(name)}</text>')
    for d in fl["doors"]:
        o.append(door_svg(d))
    for x, y, t, lab in fl["items"]:
        o.append(f'<circle cx="{X(x):.1f}" cy="{Y(y):.1f}" r="5" fill="{ITEM[t][0]}" stroke="#111" stroke-width="1.2"/>')
        o.append(f'<text x="{X(x)+7:.1f}" y="{Y(y)+4:.1f}" font-size="10" fill="#111" stroke="#fff" stroke-width="3" paint-order="stroke">{esc(lab)}</text>')
    # 北向与比例尺
    nx, ny = X(BOUNDS[2]) - 10, Y(BOUNDS[1]) + 10
    o.append(f'<polygon points="{nx},{ny-12} {nx-7},{ny+8} {nx+7},{ny+8}" fill="#111"/><text x="{nx}" y="{ny+22}" font-size="12" text-anchor="middle">N</text>')
    sx, sy = X(BOUNDS[0]), Y(BOUNDS[3]) + 22
    o.append(f'<rect x="{sx}" y="{sy}" width="{10*S}" height="5" fill="#111"/><text x="{sx+10*S+6}" y="{sy+6}" font-size="11">10 m（底图网格 = 10 m）</text>')
    if fl.get("notes"):
        o.append(f'<text x="{sx+330}" y="{sy+6}" font-size="11" fill="#333">{esc("；".join(fl["notes"]))}</text>')
    # 图例
    lx, ly = X(BOUNDS[2]) + 20, Y(BOUNDS[1])
    o.append(f'<text x="{lx}" y="{ly}" font-size="12" font-weight="bold">区域</text>'); ly += 8
    for k in ("old", "oldst", "new", "newst", "b1", "save", "stair", "void"):
        fill = "url(#stairs)" if k == "stair" else ZONE[k][0]
        o.append(f'<rect x="{lx}" y="{ly}" width="16" height="11" fill="{fill}" stroke="#333"' + (' stroke-dasharray="3 2"' if k == "void" else "") + '/>'
                 f'<text x="{lx+22}" y="{ly+10}" font-size="11">{ZONE[k][1]}</text>'); ly += 16
    ly += 10; o.append(f'<text x="{lx}" y="{ly}" font-size="12" font-weight="bold">门（门框色）</text>'); ly += 8
    for k, (c, lab) in DOOR.items():
        o.append(f'<rect x="{lx}" y="{ly+2}" width="16" height="7" fill="{c}" stroke="#111"/><text x="{lx+22}" y="{ly+10}" font-size="11">{esc(lab)}</text>'); ly += 16
    ly += 10; o.append(f'<text x="{lx}" y="{ly}" font-size="12" font-weight="bold">道具点</text>'); ly += 8
    for k, (c, lab) in ITEM.items():
        o.append(f'<circle cx="{lx+8}" cy="{ly+6}" r="5" fill="{c}" stroke="#111"/><text x="{lx+22}" y="{ly+10}" font-size="11">{esc(lab)}</text>'); ly += 16
    ly += 6
    o.append(f'<text x="{lx}" y="{ly+10}" font-size="10" fill="#555">虚线框 = 大件地标/布景</text>')
    o.append(f'<text x="{lx}" y="{ly+24}" font-size="10" fill="#555">尺寸为白盒初版，可在测试中调</text>')
    o.append("</svg>")
    p = os.path.join(OUT, f"{key}.svg")
    open(p, "w", encoding="utf-8").write("\n".join(o))
    return p, W, H


if __name__ == "__main__":
    for k, fl in FLOORS.items():
        p, W, H = build(k, fl)
        print(k, int(W), int(H))
