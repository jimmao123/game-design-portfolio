extends RefCounted
## 第 39 轮补的房间身份道具：礼品店、演讲厅、卸货平台、锅炉间、装箱间。只有外观，碰撞尺寸见 SIZE。

const SIZE := {
	"postcard_rack": Vector3(0.6, 1.6, 0.6), "plush_pile": Vector3(1.1, 0.8, 1.1), "boiler": Vector3(1.9, 2.6, 3.2),
	"forklift": Vector3(1.2, 2.0, 2.6), "container": Vector3(2.4, 2.5, 5.0), "packing_crate": Vector3(1.7, 2.3, 1.7),
	"vending": Vector3(0.95, 1.9, 0.8),
}


static func size(kind: String, arg: float) -> Vector3:
	match kind:
		"gondola":
			return Vector3(arg if arg > 0 else 2.0, 1.45, 0.8)
		"cold_cabinet":
			return Vector3(arg if arg > 0 else 3.0, 2.0, 0.8)
		"restoration_rig":
			return Vector3(2.8, 2.4, 1.6)
		"collapse":
			return Vector3(2.4, 2.2, 0.9)
		"bunk":
			return Vector3(1.9, 0.9, 0.7)
		"tank_column":
			return Vector3(1.3, 4.4, 1.3)
		"screen_case":
			return Vector3(arg, 2.1, 0.3)
		"mammoth":
			return Vector3(2.0, 2.4, 1.8)
		"bighead":
			return Vector3(1.2, 2.0, 0.8)
		"projector":
			return Vector3(0.7, 1.4, 0.7)
		"chart_table":
			return Vector3(0.9, 0.85, 0.5)
		"pallet_rack":
			return Vector3(arg if arg > 0 else 3.0, 2.8, 1.0)
	return SIZE.get(kind, Vector3.ZERO)


static func make(kind: String, arg: float) -> Node3D:
	match kind:
		"gondola": return gondola(arg if arg > 0 else 2.0)
		"postcard_rack": return postcard_rack()
		"plush_pile": return plush_pile()
		"register": return register()
		"boiler": return boiler()
		"pallet_rack": return pallet_rack(arg if arg > 0 else 3.0)
		"forklift": return forklift()
		"container": return container()
		"screen": return screen(arg if arg > 0 else 5.0)
		"collapse": return collapse()
		"stand_panel": return stand_panel(arg, 2.0, 0.35)
		"stand_low": return stand_panel(arg, 1.3, 0.45)
		"cart": return cart(arg)
		"planks": return planks(arg)
		"bunk": return bunk()
		"tank_column": return tank_column()
		"foot_lamp": return foot_lamp()
		"screen_case": return screen_case(arg)
		"mammoth": return mammoth()
		"bighead": return bighead()
		"fallen_cabinet": return fallen_cabinet(arg)
		"projector": return projector()
		"chart_table": return chart_table()
		"breach": return breach(arg if arg > 0 else 2.4)
		"packing_crate": return packing_crate()
		"vending": return vending()
		"cold_cabinet": return cold_cabinet(arg if arg > 0 else 3.0)
		"restoration_rig": return restoration_rig()
		"genset": return genset()
		"covered_beast": return covered_beast()
		"skylight": return skylight()
		"skylight_broken": return skylight(true)
		"glass_debris": return glass_debris()
		"pterosaur_hung": return pterosaur(true)
		"tall_window": return tall_window()
		"diorama": return diorama()
		"pterosaur": return pterosaur()
	return null


static func _m(c: Color, me := 0.0, ro := 0.7) -> StandardMaterial3D:
	return Models.mat(c, me, ro)


## 双面货架：中间背板，两面三层小货（长 x，深 0.8）
static func gondola(l: float) -> Node3D:
	var r := Node3D.new()
	var fr := _m(Color(0.17, 0.17, 0.18), 0.5, 0.5)
	Models.box(r, Vector3(l, 1.4, 0.04), Vector3(0, 0.72, 0), fr)
	Models.box(r, Vector3(l, 0.12, 0.78), Vector3(0, 0.06, 0), fr)
	var cols := [Color(0.34, 0.2, 0.12), Color(0.16, 0.22, 0.26), Color(0.3, 0.27, 0.17), Color(0.24, 0.12, 0.12), Color(0.16, 0.2, 0.14)]
	for s in [-1, 1]:
		for j in 3:
			var y := 0.14 + j * 0.44
			Models.box(r, Vector3(l, 0.025, 0.36), Vector3(0, y, s * 0.2), fr)
			var x := -l / 2.0 + 0.06
			var k: int = j * 2 + s + 1
			while x < l / 2.0 - 0.2:
				var w := 0.14 + 0.05 * ((k * 5 + j) % 3)
				if (k * 3 + j) % 7 != 0:   # 留几处空位，像被翻过
					var h := 0.16 + 0.06 * ((k * 7 + j) % 3)
					Models.box(r, Vector3(w, h, 0.22), Vector3(x + w / 2.0, y + h / 2.0 + 0.013, s * 0.2), _m(cols[(k + j) % 5]))
				x += w + 0.03
				k += 1
	return r


static func postcard_rack() -> Node3D:
	var r := Node3D.new()
	Models.cyl(r, 0.03, 1.6, Vector3(0, 0.8, 0), _m(Color(0.2, 0.2, 0.2), 0.7, 0.4))
	Models.cyl(r, 0.28, 0.04, Vector3(0, 0.02, 0), _m(Color(0.2, 0.2, 0.2), 0.7, 0.4))
	var cols := [Color(0.3, 0.26, 0.2), Color(0.2, 0.26, 0.3), Color(0.28, 0.2, 0.16)]
	for f in 4:
		var b := Basis(Vector3.UP, f * PI / 2.0 + 0.3)
		for j in 5:
			for i in 2:
				var p := Models.box(r, Vector3(0.16, 0.2, 0.01), b * Vector3(-0.09 + i * 0.18, 0.55 + j * 0.24, 0.2), _m(cols[(f + i + j) % 3]))
				p.basis = b * Basis(Vector3.RIGHT, deg_to_rad(-12))
	return r


static func plush_pile() -> Node3D:
	var r := Node3D.new()
	Models.box(r, Vector3(1.1, 0.34, 1.1), Vector3(0, 0.17, 0), _m(Color(0.2, 0.13, 0.08)))
	var cols := [Color(0.22, 0.27, 0.2), Color(0.3, 0.24, 0.17), Color(0.2, 0.24, 0.3)]
	for i in 14:
		var a := i * 2.4
		var d := 0.42 * sqrt(float(i) / 14.0)
		var p := Vector3(cos(a) * d, 0.42 + 0.22 * (1.0 - d / 0.42), sin(a) * d)
		var m := _m(cols[i % 3], 0.0, 0.95)
		Models.sphere(r, 0.12, p, m)
		Models.sphere(r, 0.075, p + Vector3(0, 0.14, 0.04), m)
	return r


static func register() -> Node3D:
	var r := Node3D.new()
	var m := _m(Color(0.13, 0.13, 0.14), 0.3, 0.5)
	Models.box(r, Vector3(0.36, 0.14, 0.36), Vector3(0, 0.07, 0), m)
	Models.box(r, Vector3(0.34, 0.03, 0.2), Vector3(0, 0.17, 0.06), m, Vector3(18, 0, 0))
	Models.box(r, Vector3(0.22, 0.12, 0.03), Vector3(0, 0.27, -0.14), m)
	Models.box(r, Vector3(0.3, 0.06, 0.2), Vector3(0.02, 0.05, 0.26), _m(Color(0.2, 0.2, 0.2), 0.4, 0.5))   # 抽屉被拉开
	return r


## 卧式锅炉：罐体沿 z，长 3.2，带支座、法兰、管线、压力表
static func boiler() -> Node3D:
	var r := Node3D.new()
	var shell := _m(Color(0.2, 0.21, 0.2), 0.5, 0.55)
	var rust := _m(Color(0.26, 0.15, 0.09), 0.3, 0.8)
	var dark := _m(Color(0.1, 0.1, 0.1), 0.6, 0.5)
	Models.cyl(r, 0.9, 3.0, Vector3(0, 1.35, 0), shell, Vector3(90, 0, 0))
	for z in [-1.45, -0.5, 0.5, 1.45]:
		Models.cyl(r, 0.94, 0.08, Vector3(0, 1.35, z), rust, Vector3(90, 0, 0))
	for z in [-1.0, 1.0]:
		Models.box(r, Vector3(1.5, 0.6, 0.3), Vector3(0, 0.3, z), dark)
	Models.cyl(r, 0.34, 0.12, Vector3(0, 1.0, 1.54), dark, Vector3(90, 0, 0))
	Models.box(r, Vector3(0.36, 0.05, 0.02), Vector3(0, 0.98, 1.61), Models.emissive(Color(1.0, 0.45, 0.1), 2.0))
	var fire := OmniLight3D.new()
	fire.light_color = Color(1.0, 0.5, 0.18)
	fire.light_energy = 1.0
	fire.omni_range = 2.6
	fire.position = Vector3(0, 1.0, 1.9)
	r.add_child(fire)
	for x in [-0.4, 0.0, 0.4]:
		Models.cyl(r, 0.07, 0.04, Vector3(x, 1.75, 1.53), _m(Color(0.5, 0.48, 0.42)), Vector3(90, 0, 0))
	Models.cyl(r, 0.14, 1.3, Vector3(0, 2.8, -0.9), rust)
	Models.cyl(r, 0.08, 1.2, Vector3(0.5, 2.7, 0.6), dark)
	return r


## 重型货架：两层横梁，放箱子（长 x，深 1.0，高 2.8）
static func pallet_rack(l: float) -> Node3D:
	var r := Node3D.new()
	var up := _m(Color(0.16, 0.2, 0.26), 0.5, 0.5)
	var beam := _m(Color(0.36, 0.22, 0.08), 0.4, 0.5)
	for x in [-l / 2.0 + 0.05, l / 2.0 - 0.05]:
		for z in [-0.45, 0.45]:
			Models.box(r, Vector3(0.08, 2.8, 0.08), Vector3(x, 1.4, z), up)
	for y in [0.15, 1.45, 2.6]:
		for z in [-0.45, 0.45]:
			Models.box(r, Vector3(l, 0.1, 0.06), Vector3(0, y, z), beam)
		Models.box(r, Vector3(l - 0.1, 0.03, 0.9), Vector3(0, y + 0.06, 0), _m(Color(0.2, 0.15, 0.1)))
	var n := int(l / 0.85)
	for j in 2:
		for i in n:
			if (i * 3 + j) % 5 == 4:
				continue
			var h := 0.6 + 0.15 * ((i + j) % 3)
			Models.box(r, Vector3(0.72, h, 0.75), Vector3(-l / 2.0 + (i + 0.5) * l / n, 0.22 + j * 1.3 + h / 2.0, 0), _m(Color(0.25, 0.18, 0.11) if (i + j) % 2 == 0 else Color(0.2, 0.2, 0.18)))
	return r


static func forklift() -> Node3D:
	var r := Node3D.new()
	var body := _m(Color(0.42, 0.3, 0.06), 0.3, 0.5)
	var dark := _m(Color(0.08, 0.08, 0.08), 0.3, 0.6)
	Models.box(r, Vector3(1.1, 0.65, 1.3), Vector3(0, 0.6, 0.45), body)
	Models.box(r, Vector3(1.1, 0.5, 0.45), Vector3(0, 1.05, 0.85), body)
	Models.box(r, Vector3(0.5, 0.12, 0.45), Vector3(0, 0.98, 0.3), dark)
	for x in [-0.5, 0.5]:
		for z in [-0.1, 0.95]:
			Models.box(r, Vector3(0.06, 1.1, 0.06), Vector3(x, 1.5, z), dark)
			Models.cyl(r, 0.26, 0.2, Vector3(x, 0.26, z), dark, Vector3(0, 0, 90))
		Models.box(r, Vector3(0.1, 1.95, 0.12), Vector3(x * 0.7, 1.0, -0.3), dark)
		Models.box(r, Vector3(0.12, 0.05, 1.1), Vector3(x * 0.6, 0.12, -0.85), dark)
	Models.box(r, Vector3(1.1, 0.05, 1.15), Vector3(0, 2.05, 0.42), dark)
	return r


## 集装箱：长沿 z 5 m，瓦楞侧板
static func container() -> Node3D:
	var r := Node3D.new()
	var m := _m(Color(0.26, 0.33, 0.3), 0.2, 0.6)
	var rib := _m(Color(0.17, 0.23, 0.21), 0.2, 0.6)
	Models.box(r, Vector3(2.3, 2.5, 4.9), Vector3(0, 1.25, 0), m)
	for i in 14:
		for s in [-1.0, 1.0]:
			Models.box(r, Vector3(0.06, 2.2, 0.16), Vector3(s * 1.17, 1.25, -2.2 + i * 0.34), rib)
	for x in [-1.15, 1.15]:
		for z in [-2.42, 2.42]:
			Models.box(r, Vector3(0.14, 2.5, 0.14), Vector3(x, 1.25, z), rib)
	for x in [-0.8, -0.3, 0.3, 0.8]:
		Models.cyl(r, 0.025, 2.2, Vector3(x, 1.25, 2.48), _m(Color(0.4, 0.4, 0.4), 0.8, 0.4))
	return r


## 投影幕 + 两侧幕布：原点在墙面，面朝 +Z
static func screen(w: float) -> Node3D:
	var r := Node3D.new()
	var cl := _m(Color(0.2, 0.09, 0.08), 0.0, 0.95)
	var ht := 1.5 + w * 0.56
	Models.box(r, Vector3(w, w * 0.56, 0.04), Vector3(0, 1.3 + w * 0.28, 0.06), _m(Color(0.42, 0.41, 0.38), 0.0, 0.9))
	Models.box(r, Vector3(w + 2.4, 0.5, 0.2), Vector3(0, ht + 0.1, 0.12), cl)
	for s in [-1.0, 1.0]:
		for i in 5:
			Models.cyl(r, 0.12, ht, Vector3(s * (w / 2.0 + 0.15 + i * 0.2), ht / 2.0, 0.14 + 0.05 * (i % 2)), cl)
	return r


## 敌人入口：被撞弯的卷帘，缝里透红光（原点在墙面，面朝 +Z）
static func breach(w: float) -> Node3D:
	var r := Node3D.new()
	var m := _m(Color(0.2, 0.2, 0.21), 0.6, 0.5)
	Models.box(r, Vector3(w + 0.3, 0.3, 0.25), Vector3(0, 2.75, 0.12), m)
	for x in [-w / 2.0 - 0.08, w / 2.0 + 0.08]:
		Models.box(r, Vector3(0.14, 2.6, 0.2), Vector3(x, 1.3, 0.1), m)
	for i in 8:
		Models.box(r, Vector3(w, 0.22, 0.04), Vector3(0, 0.75 + i * 0.25, 0.08 + 0.12 * sin(i * 0.9)), m, Vector3(8.0 if i % 2 == 0 else -6.0, 0, 3.0 if i < 3 else 0.0))
	Models.box(r, Vector3(w, 0.5, 0.02), Vector3(0, 0.3, 0.02), Models.emissive(Color(0.5, 0.03, 0.02), 0.7))
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.12, 0.08)
	l.light_energy = 1.1
	l.omni_range = 4.5
	l.position = Vector3(0, 0.5, 0.7)
	r.add_child(l)
	return r


static func packing_crate() -> Node3D:
	var r := Node3D.new()
	var w := _m(Color(0.3, 0.21, 0.12))
	var d := _m(Color(0.2, 0.14, 0.08))
	Models.box(r, Vector3(1.6, 2.2, 1.6), Vector3(0, 1.1, 0), w)
	for s in [-1.0, 1.0]:
		for y in [0.1, 1.1, 2.1]:
			Models.box(r, Vector3(1.7, 0.16, 0.05), Vector3(0, y, s * 0.82), d)
			Models.box(r, Vector3(0.05, 0.16, 1.7), Vector3(s * 0.82, y, 0), d)
		for x in [-0.75, 0.75]:
			Models.box(r, Vector3(0.16, 2.2, 0.05), Vector3(x, 1.1, s * 0.82), d)
			Models.box(r, Vector3(0.05, 2.2, 0.16), Vector3(s * 0.82, 1.1, x), d)
	return r


static func vending() -> Node3D:
	var r := Node3D.new()
	Models.box(r, Vector3(0.95, 1.9, 0.75), Vector3(0, 0.95, 0), _m(Color(0.14, 0.16, 0.2), 0.3, 0.5))
	Models.box(r, Vector3(0.6, 1.1, 0.02), Vector3(-0.1, 1.2, 0.385), _m(Color(0.06, 0.07, 0.08), 0.1, 0.15))
	Models.box(r, Vector3(0.14, 0.3, 0.02), Vector3(0.34, 1.25, 0.385), _m(Color(0.3, 0.3, 0.3)))
	Models.box(r, Vector3(0.6, 0.2, 0.02), Vector3(-0.1, 0.35, 0.385), _m(Color(0.04, 0.04, 0.04)))
	return r


## 鸟类立体布景：玻璃罩 + 枯树 + 草丛 + 上方一只展翅大鸟（原点在底座中心地面，底座 6×4×0.6）
static func diorama() -> Node3D:
	var r := Node3D.new()
	var frame := _m(Color(0.16, 0.12, 0.07), 0.4, 0.5)
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.5, 0.6, 0.6, 0.08)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.roughness = 0.1
	for s in [-1.0, 1.0]:
		Models.box(r, Vector3(6.0, 2.0, 0.02), Vector3(0, 1.6, s * 2.0), glass)
		Models.box(r, Vector3(0.02, 2.0, 4.0), Vector3(s * 3.0, 1.6, 0), glass)
		Models.box(r, Vector3(6.1, 0.08, 0.08), Vector3(0, 2.6, s * 2.0), frame)
		Models.box(r, Vector3(0.08, 0.08, 4.1), Vector3(s * 3.0, 2.6, 0), frame)
		for t in [-1.0, 1.0]:
			Models.box(r, Vector3(0.08, 2.0, 0.08), Vector3(s * 3.0, 1.6, t * 2.0), frame)
	var bark := _m(Color(0.2, 0.15, 0.1), 0.0, 0.95)
	for tr in [[-1.9, 0.8, 1.7], [0.4, -0.9, 2.1], [2.0, 0.9, 1.4]]:
		var base := Vector3(tr[0], 0.6, tr[1])
		Models.cyl(r, 0.1, tr[2], base + Vector3(0, tr[2] / 2.0, 0), bark)
		for i in 5:
			var a := i * 1.9 + float(tr[0])
			var d := Vector3(cos(a), 0.9, sin(a)).normalized()
			var b := Models.cyl(r, 0.035, 0.9, base + Vector3(0, tr[2] * (0.5 + 0.1 * i), 0) + d * 0.4, bark)
			b.basis = Basis(Quaternion(Vector3.UP, d))
	var moss := _m(Color(0.12, 0.16, 0.1), 0.0, 0.95)
	for i in 10:
		Models.sphere(r, 0.22, Vector3(-2.5 + 0.55 * i, 0.62, 1.3 * sin(i * 2.3)), moss, Vector3(1.4, 0.5, 1.2))
	var dark := _m(Color(0.28, 0.26, 0.22), 0.0, 0.9)
	for p in [Vector3(-1.9, 2.15, 0.8), Vector3(0.7, 1.9, -0.6), Vector3(1.7, 1.75, 0.6), Vector3(-0.6, 0.85, 0.9)]:
		_small_bird(r, p, dark)
	_big_bird(r, Vector3(0, 3.45, 0), 4.2)
	return r


static func _small_bird(r: Node3D, p: Vector3, m: Material) -> void:
	Models.sphere(r, 0.13, p, m, Vector3(0.8, 0.9, 1.4))
	Models.sphere(r, 0.075, p + Vector3(0, 0.13, 0.14), m)
	Models.box(r, Vector3(0.02, 0.02, 0.09), p + Vector3(0, 0.12, 0.24), _m(Color(0.4, 0.32, 0.12)))
	Models.box(r, Vector3(0.1, 0.02, 0.2), p + Vector3(0, -0.02, -0.24), m)


static func _big_bird(r: Node3D, p: Vector3, span: float) -> void:
	var m := _m(Color(0.34, 0.31, 0.26), 0.0, 0.9)
	Models.sphere(r, 0.26, p, m, Vector3(0.8, 0.8, 2.0))
	Models.sphere(r, 0.16, p + Vector3(0, 0.1, 0.6), m)
	Models.box(r, Vector3(0.06, 0.08, 0.26), p + Vector3(0, 0.06, 0.8), _m(Color(0.45, 0.35, 0.12)))
	for s in [-1.0, 1.0]:
		Models.box(r, Vector3(span * 0.26, 0.05, 0.62), p + Vector3(s * span * 0.15, 0.1, 0.0), m, Vector3(0, 0, s * 12))
		Models.box(r, Vector3(span * 0.26, 0.04, 0.5), p + Vector3(s * span * 0.38, 0.12, -0.08), m, Vector3(0, s * 12, s * -8))
		for i in 4:
			Models.box(r, Vector3(0.1, 0.025, 0.42), p + Vector3(s * (span * 0.34 + i * 0.16), 0.05, -0.42), m, Vector3(0, s * 10, 0))
	Models.box(r, Vector3(0.4, 0.04, 0.6), p + Vector3(0, 0.0, -0.75), m)
	for x in [-0.5, 0.5]:
		Models.cyl(r, 0.008, 1.2, p + Vector3(x, 0.65, 0), _m(Color(0.05, 0.05, 0.05)))


## 圆厅中庭吊着的翼龙骨架：翼展约 8 m，俯冲姿态（头低、翼上扬），从一层和二层回廊都看得到
static func pterosaur(hung := false) -> Node3D:
	var r := Node3D.new()
	var rig := Node3D.new()
	rig.position = Vector3(0, 5.2, 0)
	rig.rotation_degrees = Vector3(26, 0, 10)
	if hung:   # 断了一根吊索，歪着垂下来
		rig.position = Vector3(0.6, 4.3, 0.2)
		rig.rotation_degrees = Vector3(38, 10, 48)
	r.add_child(rig)
	var bone := _m(Color(0.68, 0.62, 0.5), 0.0, 0.8)
	var mem := StandardMaterial3D.new()
	mem.albedo_color = Color(0.3, 0.2, 0.14)
	mem.cull_mode = BaseMaterial3D.CULL_DISABLED
	mem.roughness = 0.95
	for i in 7:
		Models.sphere(rig, 0.2 - 0.015 * i, Vector3(0, 0, 0.5 - i * 0.24), bone)
	for i in 4:
		for s in [-1.0, 1.0]:
			Models.capsule(rig, 0.03, 0.5, Vector3(s * 0.2, -0.16, 0.35 - i * 0.2), bone, Vector3(0, 0, s * 35))
	_rod(rig, Vector3(0, 0.05, 0.6), Vector3(0, 0.45, 1.35), 0.1, bone)
	_rod(rig, Vector3(0, 0.45, 1.35), Vector3(0, 0.2, 2.75), 0.09, bone)      # 长喙
	_rod(rig, Vector3(0, 0.3, 1.4), Vector3(0, -0.05, 2.5), 0.05, bone)        # 下颌
	_rod(rig, Vector3(0, 0.5, 1.4), Vector3(0, 1.0, 0.6), 0.06, bone)          # 头冠
	for s in [-1.0, 1.0]:
		var sh := Vector3(s * 0.25, 0.05, 0.35)
		var el := Vector3(s * 1.15, 0.55, 0.15)
		var wr := Vector3(s * 1.9, 0.75, 0.75)
		var md := Vector3(s * 3.1, 0.95, 0.35)
		var tp := Vector3(s * 4.1, 0.75, -0.75)
		var hip := Vector3(s * 0.22, -0.05, -1.0)
		_rod(rig, sh, el, 0.085, bone)
		_rod(rig, el, wr, 0.07, bone)
		_rod(rig, wr, md, 0.05, bone)
		_rod(rig, md, tp, 0.03, bone)
		_rod(rig, hip, hip + Vector3(s * 0.35, -0.3, -0.9), 0.05, bone)
		for k in 3:
			_rod(rig, wr, wr + Vector3(s * 0.1 * k, -0.12, 0.28), 0.02, bone)
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var poly := [sh, el, wr, md, tp, Vector3(s * 2.9, 0.45, -0.55), Vector3(s * 1.5, 0.1, -0.75), hip]
		for k in range(1, poly.size() - 1):
			for v in [poly[0], poly[k], poly[k + 1]]:
				st.add_vertex(v)
		st.generate_normals()
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.material_override = mem
		rig.add_child(mi)
		Models.cyl(r, 0.012, 2.6, Vector3(s * 1.1, 6.6, 0.1), _m(Color(0.05, 0.05, 0.05)))
	return r


static func _rod(r: Node3D, a: Vector3, b: Vector3, rad: float, m: Material) -> void:
	var c := Models.cyl(r, rad, a.distance_to(b), (a + b) / 2.0, m)
	c.basis = Basis(Quaternion(Vector3.UP, (b - a).normalized()))
	Models.sphere(r, rad * 1.25, b, m)


static func cold_cabinet(l: float) -> Node3D:
	var r := Node3D.new()
	var m := _m(Color(0.46, 0.48, 0.49), 0.2, 0.5)
	var n := maxi(1, int(round(l)))
	for i in n:
		var x := -l / 2.0 + (i + 0.5) * l / n
		Models.box(r, Vector3(l / n - 0.04, 1.95, 0.76), Vector3(x, 1.0, 0), m)
		for s in [-1.0, 1.0]:
			Models.box(r, Vector3(l / n - 0.14, 1.5, 0.02), Vector3(x, 1.1, s * 0.385), _m(Color(0.24, 0.26, 0.27), 0.5, 0.4))
			Models.box(r, Vector3(0.03, 0.5, 0.04), Vector3(x + l / n * 0.35, 1.1, s * 0.41), _m(Color(0.55, 0.55, 0.55), 0.8, 0.3))
	return r


## 修复室中央：脚手架里一头正在修复的大型标本，四周可绕
static func restoration_rig() -> Node3D:
	var r := Node3D.new()
	var st := _m(Color(0.22, 0.22, 0.24), 0.6, 0.5)
	for x in [-1.35, 1.35]:
		for z in [-0.75, 0.75]:
			Models.box(r, Vector3(0.07, 2.4, 0.07), Vector3(x, 1.2, z), st)
	for y in [0.35, 2.35]:
		for z in [-0.75, 0.75]:
			Models.box(r, Vector3(2.8, 0.06, 0.06), Vector3(0, y, z), st)
		for x in [-1.35, 1.35]:
			Models.box(r, Vector3(0.06, 0.06, 1.6), Vector3(x, y, 0), st)
	Models.box(r, Vector3(2.6, 0.06, 1.4), Vector3(0, 0.32, 0), _m(Color(0.25, 0.18, 0.11)))
	var sk := _m(Color(0.42, 0.36, 0.28), 0.0, 0.95)
	var bl := Kit.exhibit("res://assets/quaternius/bull.glb", 2.3, Color(0.4, 0.33, 0.25))
	bl.position.y = 0.35
	bl.rotation_degrees.y = 90.0
	r.add_child(bl)
	return r


## 圆厅天窗：一圈冷色玻璃和窗棂（原点在天花板高度）
static func skylight(broken := false) -> Node3D:
	var r := Node3D.new()
	for i in 12:      # 十二片扇格；碎掉的时候西南四片没了，露出黑洞
		if broken and i in [4, 5, 6, 7]:
			continue
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_normal(Vector3.DOWN)
		for k in 4:
			var a0 := TAU * (i + k / 4.0) / 12.0
			var a1 := TAU * (i + (k + 1) / 4.0) / 12.0
			for v in [Vector3.ZERO, Vector3(cos(a0), 0, sin(a0)) * 3.2, Vector3(cos(a1), 0, sin(a1)) * 3.2, Vector3.ZERO, Vector3(cos(a1), 0, sin(a1)) * 3.2, Vector3(cos(a0), 0, sin(a0)) * 3.2]:
				st.add_vertex(v)
		var sm := MeshInstance3D.new()
		sm.mesh = st.commit()
		sm.position.y = -0.05
		sm.material_override = Models.emissive(Color(0.16, 0.22, 0.34), 0.9)
		r.add_child(sm)
	if broken:   # 断掉的窗棂斜挂下来，边上挂着碎片
		for k in 3:
			var a := 2.3 + k * 0.55
			Models.box(r, Vector3(1.9, 0.08, 0.08), Vector3(cos(a) * 2.2, -0.6, sin(a) * 2.2), _m(Color(0.08, 0.08, 0.09), 0.5, 0.5), Vector3(0, -rad_to_deg(a), -34))
			Models.box(r, Vector3(0.3, 0.5, 0.02), Vector3(cos(a) * 2.8, -0.35, sin(a) * 2.8), Models.emissive(Color(0.12, 0.17, 0.26), 0.5), Vector3(20, k * 40.0, 30))
	var fr := _m(Color(0.08, 0.08, 0.09), 0.5, 0.5)
	for i in 12:
		if broken and i in [5, 6, 7]:
			continue
		var af := TAU * i / 12.0
		Models.box(r, Vector3(3.2, 0.16, 0.12), Vector3(cos(af) * 1.6, -0.12, sin(af) * 1.6), fr, Vector3(0, -rad_to_deg(af), 0))
	for k in 24:
		var a := TAU * k / 24.0
		Models.box(r, Vector3(0.9, 0.3, 0.16), Vector3(cos(a) * 3.25, -0.15, sin(a) * 3.25), fr, Vector3(0, -rad_to_deg(a) + 90.0, 0))
	return r


## 高窗：冷色月光玻璃 + 窗棂（原点在墙面、窗底，面朝 +Z，1.1 × 2.6）
static func tall_window() -> Node3D:
	var r := Node3D.new()
	var fr := _m(Color(0.12, 0.11, 0.1), 0.3, 0.6)
	Models.box(r, Vector3(1.1, 2.6, 0.02), Vector3(0, 1.3, 0.03), Models.emissive(Color(0.15, 0.2, 0.3), 1.0))
	for x in [-0.58, 0.0, 0.58]:
		Models.box(r, Vector3(0.08, 2.7, 0.1), Vector3(x, 1.3, 0.06), fr)
	for y in [0.0, 0.9, 1.8, 2.64]:
		Models.box(r, Vector3(1.24, 0.08, 0.1), Vector3(0, y, 0.06), fr)
	var l := OmniLight3D.new()
	l.light_color = Color(0.6, 0.72, 1.0)
	l.light_energy = 0.5
	l.omni_range = 3.4
	l.position = Vector3(0, 1.2, 0.7)
	r.add_child(l)
	return r


## 展架：金属框、两条腿、下面漏光，板上几张照片
static func stand_panel(l: float, h: float, gap: float) -> Node3D:
	var r := Node3D.new()
	var fr := _m(Color(0.14, 0.14, 0.15), 0.6, 0.4)
	var bd := _m(Color(0.3, 0.36, 0.4))
	for x in [-l / 2.0 + 0.04, l / 2.0 - 0.04]:
		Models.box(r, Vector3(0.06, h, 0.06), Vector3(x, h / 2.0, 0), fr)
		Models.box(r, Vector3(0.06, 0.04, 0.5), Vector3(x, 0.02, 0), fr)
	for y in [gap, h - 0.03]:
		Models.box(r, Vector3(l, 0.05, 0.06), Vector3(0, y, 0), fr)
	Models.box(r, Vector3(l - 0.1, h - gap - 0.1, 0.03), Vector3(0, (h + gap) / 2.0, 0), bd)
	for s in [-1.0, 1.0]:
		for k in 3:
			Models.box(r, Vector3(0.26, 0.2 + 0.06 * (k % 2), 0.01), Vector3(-l / 2.0 + 0.25 + k * (l - 0.5) / 2.0, gap + 0.35 + 0.28 * (k % 2), s * 0.022), _m(Color(0.62, 0.58, 0.5) if k % 2 == 0 else Color(0.42, 0.4, 0.36)))
	return r


## 轨道矿车（翻斗）
static func cart(l: float) -> Node3D:
	var r := Node3D.new()
	var st := _m(Color(0.24, 0.17, 0.12), 0.5, 0.7)
	var dk := _m(Color(0.1, 0.1, 0.1), 0.6, 0.5)
	Models.box(r, Vector3(0.6, 0.12, l), Vector3(0, 0.32, 0), dk)
	for z in [-l / 2.0 + 0.3, l / 2.0 - 0.3]:
		for x in [-0.26, 0.26]:
			Models.cyl(r, 0.16, 0.06, Vector3(x, 0.16, z), dk, Vector3(0, 0, 90))
	Models.box(r, Vector3(0.05, 0.75, l), Vector3(-0.3, 0.75, 0), st, Vector3(0, 0, 10))
	Models.box(r, Vector3(0.05, 0.75, l), Vector3(0.3, 0.75, 0), st, Vector3(0, 0, -10))
	for z in [-l / 2.0, l / 2.0]:
		Models.box(r, Vector3(0.62, 0.75, 0.05), Vector3(0, 0.75, z), st)
	for k in 4:
		Models.box(r, Vector3(0.34, 0.26, 0.34), Vector3(0.06 * (k % 2) - 0.03, 1.0 + 0.05 * (k % 2), -l / 2.0 + 0.3 + k * (l - 0.6) / 3.0), _m(Color(0.36, 0.29, 0.2)), Vector3(8 * k, 20 * k, 0))
	return r


## 靠墙的画框和木板垛
static func planks(l: float) -> Node3D:
	var r := Node3D.new()
	for k in 5:
		Models.box(r, Vector3(0.05, 1.2 - 0.12 * (k % 3), l - 0.18 * k), Vector3(-0.22 + k * 0.1, 0.62, 0.04 * k), _m(Color(0.3 + 0.03 * k, 0.21 + 0.02 * k, 0.13)), Vector3(0, 0, 6))
	Models.box(r, Vector3(0.5, 0.12, l), Vector3(0, 0.06, 0), _m(Color(0.16, 0.12, 0.08)))
	Models.box(r, Vector3(0.04, 0.9, 0.7), Vector3(0.28, 0.6, 0), _m(Color(0.45, 0.34, 0.14), 0.5, 0.5), Vector3(0, 0, 12))
	Models.box(r, Vector3(0.045, 0.7, 0.5), Vector3(0.29, 0.6, 0), _m(Color(0.12, 0.14, 0.13)), Vector3(0, 0, 12))
	return r


## 胶片投影机（镜头朝 +Z）
static func projector() -> Node3D:
	var r := Node3D.new()
	var st := _m(Color(0.2, 0.22, 0.23), 0.6, 0.45)
	for k in 3:
		var a := TAU * k / 3.0
		Models.box(r, Vector3(0.05, 0.95, 0.05), Vector3(cos(a) * 0.2, 0.46, sin(a) * 0.2), st, Vector3(sin(a) * 12, 0, -cos(a) * 12))
	Models.box(r, Vector3(0.34, 0.42, 0.6), Vector3(0, 1.1, 0), st)
	Models.cyl(r, 0.07, 0.24, Vector3(0, 1.12, 0.4), _m(Color(0.1, 0.1, 0.1), 0.7, 0.3), Vector3(90, 0, 0))
	for z in [-0.16, 0.2]:
		Models.cyl(r, 0.22, 0.05, Vector3(0.0, 1.5, z), _m(Color(0.32, 0.3, 0.26), 0.6, 0.4), Vector3(0, 0, 90))
	Models.box(r, Vector3(0.03, 0.12, 0.14), Vector3(0.19, 1.0, -0.12), _m(Color(0.04, 0.04, 0.04)))
	return r


## 竖立的昆虫标本屏：木框、浅底、两面针插标本
static func screen_case(l: float) -> Node3D:
	var r := Node3D.new()
	var w := _m(Color(0.24, 0.15, 0.09))
	Models.box(r, Vector3(l, 2.1, 0.12), Vector3(0, 1.05, 0), w)
	Models.box(r, Vector3(l, 0.12, 0.4), Vector3(0, 0.06, 0), w)
	for s in [-1.0, 1.0]:
		Models.box(r, Vector3(l - 0.2, 1.5, 0.02), Vector3(0, 1.2, s * 0.06), _m(Color(0.55, 0.5, 0.4)))
		for i in int(l / 0.3):
			for j in 4:
				var c := Color(0.2, 0.3, 0.22) if (i + j) % 3 == 0 else (Color(0.36, 0.22, 0.12) if (i + j) % 3 == 1 else Color(0.18, 0.2, 0.3))
				Models.box(r, Vector3(0.13, 0.08, 0.02), Vector3(-l / 2.0 + 0.28 + i * 0.3, 0.66 + j * 0.36, s * 0.075), _m(c), Vector3(0, 0, 14.0 * ((i + j) % 3 - 1)))
	return r


## 半组装的猛犸头骨：底座、脚手架、两根弯牙
static func mammoth() -> Node3D:
	var r := Node3D.new()
	var bone := _m(Color(0.62, 0.57, 0.46), 0.0, 0.85)
	var st := _m(Color(0.2, 0.2, 0.22), 0.6, 0.5)
	Models.box(r, Vector3(2.0, 0.5, 1.8), Vector3(0, 0.25, 0), _m(Color(0.24, 0.16, 0.1)))
	for x in [-0.95, 0.95]:
		Models.box(r, Vector3(0.06, 2.6, 0.06), Vector3(x, 1.3, -0.8), st)
	Models.box(r, Vector3(1.96, 0.06, 0.06), Vector3(0, 2.6, -0.8), st)
	Models.box(r, Vector3(0.06, 0.7, 0.06), Vector3(0, 0.85, -0.2), st)
	Models.sphere(r, 0.62, Vector3(0, 1.7, -0.2), bone, Vector3(0.95, 1.15, 0.85))
	Models.sphere(r, 0.42, Vector3(0, 2.2, -0.3), bone, Vector3(1.0, 0.8, 0.9))
	Models.box(r, Vector3(0.42, 0.7, 0.4), Vector3(0, 1.2, 0.2), bone, Vector3(14, 0, 0))
	for s in [-1.0, 1.0]:
		var p := Vector3(s * 0.26, 1.15, 0.4)
		var a := 0.0
		for k in 7:
			var dirv := Vector3(s * (0.35 - 0.12 * k), -0.75 + 0.26 * k, 0.75).normalized()
			var q := p + dirv * 0.24
			var seg := Models.capsule(r, 0.085 - 0.007 * k, 0.34, (p + q) / 2.0, bone)
			seg.basis = Basis(Quaternion(Vector3.UP, dirv))
			p = q
			a += 1.0
	return r


## 长廊口的大型鹿头标本：高座 + 大角
static func bighead() -> Node3D:
	var r := Node3D.new()
	Models.box(r, Vector3(1.2, 0.7, 0.8), Vector3(0, 0.35, 0), _m(Color(0.24, 0.14, 0.08)))
	var st := Kit.exhibit_h("res://assets/quaternius/stag.glb", 2.1, Color(0.36, 0.27, 0.18))
	st.position.y = 0.7
	r.add_child(st)
	return r


## 倒在地上的票柜
static func fallen_cabinet(l: float) -> Node3D:
	var r := Node3D.new()
	var w := _m(Color(0.26, 0.17, 0.1))
	Models.box(r, Vector3(l * 0.8, 1.9, 0.5), Vector3(-0.05, 0.95, 0), w, Vector3(0, 0, 9))
	Models.box(r, Vector3(l, 0.5, 0.45), Vector3(0.1, 0.3, 0.1), _m(Color(0.2, 0.13, 0.08)), Vector3(0, 12, -8))
	for k in 3:
		Models.box(r, Vector3(l * 0.7, 0.03, 0.02), Vector3(-0.05, 0.5 + 0.5 * k, 0.26), _m(Color(0.12, 0.08, 0.05)), Vector3(0, 0, 9))
	Models.box(r, Vector3(0.5, 0.04, 0.7), Vector3(0.3, 0.05, 0.5), w, Vector3(0, 24, 0))
	for k in 7:
		Models.box(r, Vector3(0.16, 0.01, 0.1), Vector3(-0.5 + k * 0.18, 0.01, 0.45 + 0.14 * (k % 3)), _m(Color(0.6, 0.56, 0.46)), Vector3(0, k * 40.0, 0))
	return r


## 贴墙的应急脚灯（朝 +Z）
static func foot_lamp() -> Node3D:
	var r := Node3D.new()
	Models.box(r, Vector3(0.34, 0.16, 0.06), Vector3(0, 0.26, 0.0), _m(Color(0.14, 0.14, 0.14), 0.6, 0.4))
	Models.box(r, Vector3(0.26, 0.08, 0.02), Vector3(0, 0.26, 0.035), Models.emissive(Color(1.0, 0.78, 0.5), 1.6))
	return r


## 通高的圆柱水族缸
static func tank_column() -> Node3D:
	var r := Node3D.new()
	var fr := _m(Color(0.12, 0.14, 0.15), 0.5, 0.5)
	Models.cyl(r, 0.8, 0.5, Vector3(0, 0.25, 0), fr)
	Models.cyl(r, 0.8, 0.5, Vector3(0, 4.45, 0), fr)
	var g := StandardMaterial3D.new()
	g.albedo_color = Color(0.2, 0.42, 0.48, 0.5)
	g.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	g.roughness = 0.05
	g.emission_enabled = true
	g.emission = Color(0.03, 0.1, 0.12)
	Models.cyl(r, 0.7, 3.7, Vector3(0, 2.35, 0), g)
	for k in 5:
		Models.capsule(r, 0.03, 0.9 + 0.3 * (k % 2), Vector3(cos(k * 1.3) * 0.35, 1.0, sin(k * 1.3) * 0.35), _m(Color(0.1, 0.2, 0.14)), Vector3(6 * k, 0, 5))
	var l := OmniLight3D.new()
	l.light_color = Color(0.45, 0.8, 0.85)
	l.light_energy = 0.6
	l.omni_range = 3.6
	l.position = Vector3(0, 1.6, 0)
	r.add_child(l)
	return r


## 船舱铺位
static func bunk() -> Node3D:
	var r := Node3D.new()
	var w := _m(Color(0.22, 0.13, 0.08))
	Models.box(r, Vector3(1.9, 0.45, 0.7), Vector3(0, 0.23, 0), w)
	Models.box(r, Vector3(1.8, 0.14, 0.62), Vector3(0, 0.52, 0), _m(Color(0.4, 0.38, 0.33)), Vector3(0, 0, 1))
	Models.box(r, Vector3(0.4, 0.12, 0.5), Vector3(-0.65, 0.64, 0), _m(Color(0.55, 0.53, 0.47)), Vector3(0, 6, 4))
	Models.box(r, Vector3(1.9, 0.25, 0.04), Vector3(0, 0.62, 0.34), w)
	for x in [-0.93, 0.93]:
		Models.box(r, Vector3(0.06, 1.7, 0.06), Vector3(x, 0.85, 0.32), w)
	return r


## 海图桌
static func chart_table() -> Node3D:
	var r := Node3D.new()
	var w := _m(Color(0.24, 0.14, 0.08))
	Models.box(r, Vector3(0.9, 0.06, 0.5), Vector3(0, 0.82, 0), w)
	for x in [-0.4, 0.4]:
		Models.box(r, Vector3(0.06, 0.8, 0.45), Vector3(x, 0.4, 0), w)
	Models.box(r, Vector3(0.7, 0.01, 0.4), Vector3(0.03, 0.86, 0), _m(Color(0.6, 0.55, 0.42)), Vector3(0, 8, 0))
	Models.cyl(r, 0.03, 0.5, Vector3(-0.1, 0.89, 0.12), _m(Color(0.55, 0.5, 0.38)), Vector3(0, 0, 90))
	return r


## 塌下来堵住走廊的标本柜：两只斜倒的柜子、断梁、散落的抽屉
static func collapse() -> Node3D:
	var r := Node3D.new()
	var w1 := _m(Color(0.26, 0.15, 0.09))
	var w2 := _m(Color(0.19, 0.11, 0.07))
	var pale := _m(Color(0.5, 0.45, 0.36))
	Models.box(r, Vector3(2.3, 0.9, 0.55), Vector3(0.0, 0.5, 0.1), w1, Vector3(4, 0, 3))
	Models.box(r, Vector3(1.0, 2.3, 0.5), Vector3(-0.45, 1.15, -0.1), w2, Vector3(0, 8, 38))
	Models.box(r, Vector3(0.9, 2.1, 0.45), Vector3(0.6, 1.2, 0.1), w1, Vector3(0, -6, -31))
	Models.box(r, Vector3(0.2, 3.2, 0.2), Vector3(0.1, 1.7, 0.3), w2, Vector3(12, 0, 52))
	Models.box(r, Vector3(0.18, 2.8, 0.18), Vector3(-0.2, 2.0, -0.25), w2, Vector3(-10, 0, -47))
	for k in 6:
		Models.box(r, Vector3(0.4, 0.14, 0.3), Vector3(-0.9 + k * 0.36, 0.08 + 0.1 * (k % 2), 0.45 - 0.16 * (k % 3)), pale if k % 2 == 0 else w1, Vector3(0, k * 37.0, 6))
	return r


## 一地碎玻璃（天窗掉下来的）
static func glass_debris() -> Node3D:
	var r := Node3D.new()
	var g := StandardMaterial3D.new()
	g.albedo_color = Color(0.5, 0.6, 0.75)
	g.metallic = 0.5
	g.roughness = 0.12
	for i in 46:
		var a := i * 2.399
		var d := 0.16 * sqrt(float(i)) * 1.9
		var s := 0.06 + 0.05 * (i % 4)
		Models.box(r, Vector3(s, 0.012, s * 0.7), Vector3(cos(a) * d, 0.01 + 0.01 * (i % 3), sin(a) * d), g, Vector3(6.0 * (i % 3), i * 37.0, 0))
	return r


## 柴油发电机组：圆柱机体 + 散热器 + 飞轮 + 排气管，底座黄黑边（长沿 z 4 m，宽 2.5）
static func genset() -> Node3D:
	var r := Node3D.new()
	var g := _m(Color(0.2, 0.27, 0.2), 0.3, 0.55)
	var dk := _m(Color(0.1, 0.1, 0.1), 0.5, 0.5)
	Models.box(r, Vector3(2.4, 0.35, 4.0), Vector3(0, 0.18, 0), dk)
	for k in 10:
		Models.box(r, Vector3(0.02, 0.16, 0.2), Vector3(1.21, 0.25, -1.8 + k * 0.4), _m(Color(0.55, 0.42, 0.05)))
		Models.box(r, Vector3(0.02, 0.16, 0.2), Vector3(-1.21, 0.25, -1.8 + k * 0.4), _m(Color(0.55, 0.42, 0.05)))
	Models.cyl(r, 0.72, 1.5, Vector3(0, 1.1, -1.0), g, Vector3(90, 0, 0))
	Models.box(r, Vector3(1.1, 1.05, 1.7), Vector3(0, 0.95, 0.6), g)
	for k in 6:
		Models.cyl(r, 0.09, 0.3, Vector3(-0.35 if k % 2 == 0 else 0.35, 1.6, 0.05 + 0.5 * (k / 2)), dk)
	Models.box(r, Vector3(1.6, 1.5, 0.3), Vector3(0, 1.1, 1.75), dk)
	for k in 7:
		Models.box(r, Vector3(1.4, 0.03, 0.04), Vector3(0, 0.55 + k * 0.18, 1.92), _m(Color(0.3, 0.3, 0.3), 0.5, 0.4))
	Models.cyl(r, 0.62, 0.12, Vector3(0, 1.05, -0.2), _m(Color(0.3, 0.3, 0.3), 0.7, 0.4), Vector3(90, 0, 0))
	Models.cyl(r, 0.12, 2.0, Vector3(0.45, 2.5, 0.6), _m(Color(0.26, 0.15, 0.09), 0.3, 0.8))
	Models.cyl(r, 0.4, 1.4, Vector3(-0.75, 1.9, -0.9), _m(Color(0.3, 0.17, 0.09), 0.3, 0.7), Vector3(90, 0, 0))
	return r


## 盖着防尘布的大型标本：能看出背脊和头的轮廓（3 × 4 × 2.4）
static func covered_beast() -> Node3D:
	var r := Node3D.new()
	var cl := _m(Color(0.42, 0.4, 0.36), 0.0, 0.95)
	Models.box(r, Vector3(3.0, 0.3, 4.0), Vector3(0, 0.15, 0), _m(Color(0.2, 0.14, 0.09)))
	Models.sphere(r, 0.95, Vector3(0, 1.15, 0.2), cl, Vector3(1.15, 1.0, 1.5))
	Models.sphere(r, 0.6, Vector3(0, 1.75, -0.9), cl, Vector3(0.9, 0.9, 1.2))
	Models.sphere(r, 0.5, Vector3(0, 1.2, 1.4), cl, Vector3(1.0, 0.9, 1.2))
	for k in 12:
		var a := TAU * k / 12.0
		Models.box(r, Vector3(0.7, 0.95, 0.06), Vector3(cos(a) * 1.15, 0.7, 0.2 + sin(a) * 1.6), cl, Vector3(12, -rad_to_deg(a) + 90.0, 0))
	return r
