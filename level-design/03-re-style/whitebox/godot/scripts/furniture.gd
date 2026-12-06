extends RefCounted
class_name Furniture
## 陈设家具（只有外观；碰撞由 size() 给出的盒子负责，参与导航烘焙）。
## 参考视频里每个房间都按用途摆了几件家具，白盒用基本几何拼出可辨认的轮廓。


static func _wood() -> StandardMaterial3D:
	return Models.mat(Color(0.24, 0.14, 0.08), 0.0, 0.55)


static func bench(length := 1.6) -> Node3D:
	var r := Node3D.new()
	var w := _wood()
	Models.box(r, Vector3(length, 0.06, 0.42), Vector3(0, 0.45, 0), w)
	Models.box(r, Vector3(length, 0.4, 0.05), Vector3(0, 0.7, -0.2), w, Vector3(-8, 0, 0))
	for sx in [-1.0, 1.0]:
		Models.box(r, Vector3(0.06, 0.45, 0.4), Vector3(sx * (length / 2.0 - 0.1), 0.225, 0), Models.mat(Color(0.12, 0.12, 0.12), 0.6, 0.4))
	return r


static func counter(length := 2.0) -> Node3D:
	var r := Node3D.new()
	Models.box(r, Vector3(length, 0.95, 0.55), Vector3(0, 0.475, 0), _wood())
	Models.box(r, Vector3(length + 0.06, 0.05, 0.62), Vector3(0, 0.975, 0.02), Models.mat(Color(0.35, 0.22, 0.12), 0.0, 0.4))
	Models.box(r, Vector3(length - 0.1, 0.12, 0.02), Vector3(0, 0.1, 0.28), Models.mat(Color(0.1, 0.07, 0.05)))
	return r


static func bookshelf(length := 1.2) -> Node3D:
	var r := Node3D.new()
	var w := _wood()
	Models.box(r, Vector3(length, 2.0, 0.04), Vector3(0, 1.0, -0.18), w)
	for sx in [-1.0, 1.0]:
		Models.box(r, Vector3(0.04, 2.0, 0.38), Vector3(sx * length / 2.0, 1.0, 0), w)
	var cols := [Color(0.45, 0.15, 0.1), Color(0.2, 0.3, 0.35), Color(0.5, 0.42, 0.25), Color(0.15, 0.2, 0.12)]
	for i in 5:
		var y := 0.05 + i * 0.45
		Models.box(r, Vector3(length, 0.03, 0.38), Vector3(0, y, 0), w)
		if i < 4:
			var x := -length / 2.0 + 0.08
			var k := 0
			while x < length / 2.0 - 0.1:
				var bw := 0.04 + 0.03 * ((k * 7 + i * 3) % 3)
				var bh := 0.26 + 0.04 * ((k * 5 + i) % 3)
				Models.box(r, Vector3(bw, bh, 0.24), Vector3(x + bw / 2.0, y + 0.015 + bh / 2.0, 0.02), Models.mat(cols[(k + i) % 4]))
				x += bw + 0.01
				k += 1
	return r


static func lockers(n := 3) -> Node3D:
	var r := Node3D.new()
	var m := Models.mat(Color(0.38, 0.42, 0.44), 0.6, 0.45)
	for i in n:
		var x := (i - (n - 1) / 2.0) * 0.46
		Models.box(r, Vector3(0.44, 1.85, 0.48), Vector3(x, 0.925, 0), m)
		for j in 3:
			Models.box(r, Vector3(0.3, 0.015, 0.01), Vector3(x, 1.6 - j * 0.03, 0.245), Models.mat(Color(0.15, 0.15, 0.15)))
		Models.box(r, Vector3(0.03, 0.12, 0.02), Vector3(x + 0.15, 1.0, 0.25), Models.mat(Color(0.2, 0.2, 0.2), 0.8, 0.3))
	return r


static func coat_rack() -> Node3D:
	var r := Node3D.new()
	var w := _wood()
	Models.cyl(r, 0.03, 1.8, Vector3(0, 0.9, 0), w)
	Models.cyl(r, 0.2, 0.04, Vector3(0, 0.02, 0), w)
	for a in [45.0, 165.0, 285.0]:
		var hk := Models.box(r, Vector3(0.03, 0.03, 0.2), Vector3(0, 1.7, 0), w, Vector3(-30, a, 0))
		hk.position += Basis(Vector3.UP, deg_to_rad(a)) * Vector3(0, 0, 0.08)
	# 挂在钩子外侧的大衣：肩 + 下摆两块，略微倾斜
	var coat := Models.mat(Color(0.24, 0.23, 0.26), 0.0, 0.9)
	Models.box(r, Vector3(0.36, 0.3, 0.12), Vector3(0.0, 1.5, 0.22), coat, Vector3(4, 0, 3))
	Models.box(r, Vector3(0.42, 0.6, 0.1), Vector3(0.01, 1.08, 0.25), coat, Vector3(-4, 0, 2))
	return r


static func chair() -> Node3D:
	var r := Node3D.new()
	var w := _wood()
	Models.box(r, Vector3(0.44, 0.05, 0.44), Vector3(0, 0.46, 0), w)
	Models.box(r, Vector3(0.44, 0.45, 0.04), Vector3(0, 0.7, -0.2), w)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			Models.box(r, Vector3(0.04, 0.46, 0.04), Vector3(sx * 0.19, 0.23, sz * 0.19), w)
	return r


static func round_table() -> Node3D:
	var r := Node3D.new()
	Models.cyl(r, 0.45, 0.04, Vector3(0, 0.74, 0), Models.mat(Color(0.12, 0.3, 0.2), 0.0, 0.8))
	Models.cyl(r, 0.05, 0.72, Vector3(0, 0.36, 0), _wood())
	Models.cyl(r, 0.25, 0.04, Vector3(0, 0.02, 0), _wood())
	return r


static func barrel() -> Node3D:
	var r := Node3D.new()
	Models.cyl(r, 0.28, 0.88, Vector3(0, 0.44, 0), Models.mat(Color(0.32, 0.2, 0.1)))
	for y in [0.12, 0.76]:
		Models.cyl(r, 0.29, 0.05, Vector3(0, y, 0), Models.mat(Color(0.2, 0.2, 0.2), 0.7, 0.4))
	return r


static func crates() -> Node3D:
	var r := Node3D.new()
	var m := Models.mat(Color(0.45, 0.32, 0.18))
	Models.box(r, Vector3(0.6, 0.6, 0.6), Vector3(-0.2, 0.3, 0), m, Vector3(0, 8, 0))
	Models.box(r, Vector3(0.5, 0.5, 0.5), Vector3(0.32, 0.25, 0.08), m, Vector3(0, -12, 0))
	Models.box(r, Vector3(0.45, 0.4, 0.45), Vector3(-0.15, 0.8, 0.02), m, Vector3(0, 20, 0))
	return r


static func trash_bin() -> Node3D:
	var r := Node3D.new()
	Models.cyl(r, 0.18, 0.55, Vector3(0, 0.275, 0), Models.mat(Color(0.2, 0.22, 0.2), 0.5, 0.5), Vector3.ZERO, 0.2)
	return r


static func plinth(kind := "bust") -> Node3D:
	var r := Node3D.new()
	Models.box(r, Vector3(0.55, 1.0, 0.55), Vector3(0, 0.5, 0), Models.mat(Color(0.36, 0.33, 0.3), 0.0, 0.8))
	Models.box(r, Vector3(0.6, 0.05, 0.6), Vector3(0, 1.025, 0), Models.mat(Color(0.28, 0.26, 0.24)))
	var stone := Models.mat(Color(0.82, 0.8, 0.76), 0.0, 0.7)
	match kind:
		"bust":
			Models.box(r, Vector3(0.32, 0.18, 0.2), Vector3(0, 1.14, 0), stone)
			Models.sphere(r, 0.11, Vector3(0, 1.35, 0), stone, Vector3(0.9, 1.1, 1.0))
		"bird":
			Models.cyl(r, 0.015, 0.3, Vector3(0, 1.2, 0), Models.mat(Color(0.2, 0.15, 0.1)))
			Models.sphere(r, 0.09, Vector3(0, 1.4, 0), Models.mat(Color(0.4, 0.35, 0.28)), Vector3(1.4, 0.9, 0.8))
			Models.sphere(r, 0.05, Vector3(0.12, 1.47, 0), Models.mat(Color(0.4, 0.35, 0.28)))
		"vase":
			Models.sphere(r, 0.14, Vector3(0, 1.2, 0), Models.mat(Color(0.35, 0.3, 0.45), 0.2, 0.3), Vector3(1, 1.3, 1))
			Models.cyl(r, 0.05, 0.15, Vector3(0, 1.42, 0), Models.mat(Color(0.35, 0.3, 0.45), 0.2, 0.3))
	return r


static func sink() -> Node3D:
	var r := Node3D.new()
	var white := Models.mat(Color(0.88, 0.88, 0.86), 0.1, 0.25)
	Models.box(r, Vector3(0.55, 0.18, 0.42), Vector3(0, 0.8, 0), white)
	Models.cyl(r, 0.08, 0.7, Vector3(0, 0.35, -0.05), white)
	Models.box(r, Vector3(0.03, 0.12, 0.03), Vector3(0, 0.96, -0.15), Models.mat(Color(0.7, 0.7, 0.72), 0.9, 0.2))
	Models.box(r, Vector3(0.45, 0.6, 0.02), Vector3(0, 1.4, -0.2), Models.mat(Color(0.5, 0.55, 0.6), 0.9, 0.05))
	return r


static func workbench(length := 2.0) -> Node3D:
	var r := Node3D.new()
	var w := Models.mat(Color(0.4, 0.3, 0.2))
	Models.box(r, Vector3(length, 0.07, 0.75), Vector3(0, 0.88, 0), w)
	Models.box(r, Vector3(length - 0.1, 0.04, 0.65), Vector3(0, 0.25, 0), w)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			Models.box(r, Vector3(0.07, 0.86, 0.07), Vector3(sx * (length / 2.0 - 0.08), 0.43, sz * 0.3), w)
	Models.box(r, Vector3(0.3, 0.12, 0.2), Vector3(-length / 4.0, 0.98, 0.1), Models.mat(Color(0.25, 0.25, 0.27), 0.6, 0.4))
	Models.cyl(r, 0.06, 0.18, Vector3(length / 4.0, 1.0, -0.1), Models.mat(Color(0.6, 0.55, 0.45)))
	Models.box(r, Vector3(length, 0.9, 0.03), Vector3(0, 1.5, -0.36), Models.mat(Color(0.35, 0.28, 0.2)))
	return r


static func desk() -> Node3D:
	var r := Node3D.new()
	var w := _wood()
	Models.box(r, Vector3(1.4, 0.05, 0.7), Vector3(0, 0.75, 0), w)
	Models.box(r, Vector3(0.4, 0.72, 0.65), Vector3(0.48, 0.36, 0), w)
	Models.box(r, Vector3(0.04, 0.72, 0.65), Vector3(-0.68, 0.36, 0), w)
	Models.box(r, Vector3(0.42, 0.34, 0.32), Vector3(-0.2, 0.95, -0.15), Models.mat(Color(0.82, 0.8, 0.72)))
	Models.box(r, Vector3(0.34, 0.24, 0.01), Vector3(-0.2, 0.96, 0.012), Models.emissive(Color(0.1, 0.18, 0.15), 0.6))
	Models.box(r, Vector3(0.44, 0.03, 0.15), Vector3(-0.2, 0.79, 0.15), Models.mat(Color(0.75, 0.73, 0.66)))
	return r


static func sofa() -> Node3D:
	var r := Node3D.new()
	var m := Models.mat(Color(0.3, 0.12, 0.1), 0.0, 0.85)
	Models.box(r, Vector3(1.8, 0.4, 0.8), Vector3(0, 0.2, 0), m)
	Models.box(r, Vector3(1.8, 0.45, 0.2), Vector3(0, 0.62, -0.3), m)
	for sx in [-1.0, 1.0]:
		Models.box(r, Vector3(0.2, 0.3, 0.8), Vector3(sx * 0.8, 0.5, 0), m)
	return r


static func lectern() -> Node3D:
	var r := Node3D.new()
	var w := _wood()
	Models.box(r, Vector3(0.5, 1.0, 0.4), Vector3(0, 0.5, 0), w)
	Models.box(r, Vector3(0.6, 0.04, 0.45), Vector3(0, 1.08, 0.03), w, Vector3(18, 0, 0))
	return r


static func display_case() -> Node3D:
	var r := Node3D.new()
	Models.box(r, Vector3(1.2, 0.8, 0.6), Vector3(0, 0.4, 0), _wood())
	var g := StandardMaterial3D.new()
	g.albedo_color = Color(0.7, 0.9, 1.0, 0.15)
	g.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	g.roughness = 0.05
	Models.box(r, Vector3(1.15, 0.6, 0.55), Vector3(0, 1.1, 0), g)
	for i in 3:
		Models.box(r, Vector3(0.18, 0.05, 0.12), Vector3(-0.35 + i * 0.35, 0.83, 0), Models.mat(Color(0.5 + i * 0.1, 0.4, 0.25)))
	return r


static func pipes(length: float) -> Node3D:
	var r := Node3D.new()
	Models.cyl(r, 0.08, length, Vector3.ZERO, Models.mat(Color(0.3, 0.32, 0.3), 0.6, 0.5), Vector3(0, 0, 90))
	Models.cyl(r, 0.05, length, Vector3(0, -0.05, 0.22), Models.mat(Color(0.3, 0.24, 0.18), 0.6, 0.5), Vector3(0, 0, 90))
	return r


static func shelf_unit(size: Vector3) -> Node3D:
	# 密集架 / 储物架：立柱 + 层板 + 纸箱，原点在底面中心
	if size.z > size.x:   # 长边沿 z：按长边朝 x 造好再转 90°，开口面朝过道
		var t := Node3D.new()
		var in_ := shelf_unit(Vector3(size.z, size.y, size.x))
		in_.rotation_degrees.y = 90.0
		t.add_child(in_)
		return t
	var r := Node3D.new()
	var m := Models.mat(Color(0.42, 0.44, 0.45), 0.6, 0.45)
	for sx in [-1.0, 1.0]:   # 端板外侧的小手轮
		for q in 8:
			var a := TAU * q / 8.0
			Models.box(r, Vector3(0.02, 0.03, 0.08), Vector3(sx * (size.x / 2.0 + 0.04), 1.15 + sin(a) * 0.16, cos(a) * 0.16), Models.mat(Color(0.15, 0.15, 0.15), 0.6, 0.4), Vector3(rad_to_deg(a), 0, 0))
	Models.box(r, Vector3(size.x, 0.04, size.z), Vector3(0, size.y - 0.02, 0), m)
	for i in 5:
		var y := 0.1 + i * (size.y - 0.2) / 4.0
		Models.box(r, Vector3(size.x, 0.03, size.z), Vector3(0, y, 0), m)
		if i < 4:
			var x := -size.x / 2.0 + 0.2
			var k := 0
			while x < size.x / 2.0 - 0.3:
				var c := Color(0.62, 0.5, 0.33) if (k + i) % 3 != 0 else Color(0.75, 0.72, 0.65)
				Models.box(r, Vector3(0.32, 0.26, size.z * 0.7), Vector3(x + 0.16, y + 0.145, 0), Models.mat(c))
				x += 0.4 + 0.1 * ((k + i) % 2)
				k += 1
	for sx in [-1.0, 1.0]:
		Models.box(r, Vector3(0.05, size.y, size.z), Vector3(sx * (size.x / 2.0 - 0.025), size.y / 2.0, 0), m)
	return r


static func sign_board(w: float, h: float) -> Node3D:
	var r := Node3D.new()
	Models.box(r, Vector3(w, h, 0.04), Vector3.ZERO, Models.mat(Color(0.12, 0.1, 0.08), 0.2, 0.6))
	Models.box(r, Vector3(w + 0.04, 0.02, 0.05), Vector3(0, h / 2.0, 0), Models.mat(Color(0.55, 0.45, 0.25), 0.8, 0.35))
	Models.box(r, Vector3(w + 0.04, 0.02, 0.05), Vector3(0, -h / 2.0, 0), Models.mat(Color(0.55, 0.45, 0.25), 0.8, 0.35))
	return r


static func dino() -> Node3D:
	# 恐龙骨架：脊椎一串椎骨、成对肋骨、两段式腿骨、长颈、头骨、渐细的尾巴（原点在底座顶面中心，头朝 +x）
	var r := Node3D.new()
	var bone := Models.mat(Color(0.86, 0.82, 0.72), 0.0, 0.75)
	var pts: Array = []
	for i in 13:
		var t := i / 12.0
		pts.append(Vector3(-4.2 + t * 7.0, 3.0 + sin(t * PI) * 0.45, 0))
	for i in pts.size():
		Models.sphere(r, 0.16 - abs(i - 6) * 0.006, pts[i], bone, Vector3(1.0, 1.3, 0.9))
		if i >= 3 and i <= 9:
			for s in [-1.0, 1.0]:
				var rib := Models.capsule(r, 0.035, 1.3 - abs(i - 6) * 0.12, pts[i] + Vector3(0, -0.45, s * 0.38), bone, Vector3(s * 22.0, 0, 0))
	for i in 9:
		var t := i / 8.0
		Models.sphere(r, 0.13 - t * 0.09, Vector3(-4.2 - t * 3.0, 2.95 - t * 1.4, 0), bone)
	for i in 6:
		var t := i / 5.0
		Models.sphere(r, 0.12, Vector3(2.9 + t * 1.3, 3.2 + t * 1.3, 0), bone)
	# 头骨：后脑 + 渐窄的吻部 + 下颌，侧面开眼窝
	var dark := Models.mat(Color(0.1, 0.09, 0.08))
	Models.box(r, Vector3(0.42, 0.36, 0.32), Vector3(4.35, 4.6, 0), bone, Vector3(0, 0, -8))
	Models.box(r, Vector3(0.55, 0.22, 0.22), Vector3(4.82, 4.52, 0), bone, Vector3(0, 0, -14))
	Models.box(r, Vector3(0.7, 0.07, 0.2), Vector3(4.7, 4.3, 0), bone, Vector3(0, 0, -22))
	for s in [-1.0, 1.0]:
		Models.box(r, Vector3(0.12, 0.1, 0.02), Vector3(4.42, 4.66, s * 0.16), dark)
	for lx in [-2.6, 1.6]:
		for s in [-1.0, 1.0]:
			Models.capsule(r, 0.09, 1.6, Vector3(lx, 2.2, s * 0.4), bone, Vector3(0, 0, 12))
			Models.capsule(r, 0.07, 1.5, Vector3(lx - 0.15, 0.8, s * 0.4), bone, Vector3(0, 0, -10))
			Models.box(r, Vector3(0.45, 0.08, 0.22), Vector3(lx - 0.05, 0.04, s * 0.4), bone)
	return r


## 陈设的碰撞尺寸（宽 x, 高 y, 深 z），原点在底面中心
static func size(kind: String, arg: float) -> Vector3:
	match kind:
		"bench":
			return Vector3(arg if arg > 0 else 1.6, 0.9, 0.5)
		"counter":
			return Vector3(arg if arg > 0 else 2.0, 1.0, 0.62)
		"bookshelf":
			return Vector3(arg if arg > 0 else 1.2, 2.0, 0.42)
		"lockers":
			return Vector3(0.46 * (arg if arg > 0 else 3.0), 1.9, 0.5)
		"coat_rack", "bin":
			return Vector3(0.4, 1.6, 0.4)
		"chair":
			return Vector3(0.45, 0.9, 0.45)
		"round_table":
			return Vector3(0.9, 0.75, 0.9)
		"barrel":
			return Vector3(0.58, 0.9, 0.58)
		"crates":
			return Vector3(1.0, 1.0, 0.7)
		"plinth_bust", "plinth_bird", "plinth_vase":
			return Vector3(0.6, 1.0, 0.6)
		"sink":
			return Vector3(0.55, 0.9, 0.45)
		"workbench":
			return Vector3(arg if arg > 0 else 2.0, 0.95, 0.78)
		"desk":
			return Vector3(1.4, 0.8, 0.7)
		"sofa":
			return Vector3(1.8, 0.85, 0.8)
		"lectern":
			return Vector3(0.6, 1.1, 0.5)
		"display_case":
			return Vector3(1.2, 1.4, 0.6)
		"side_table":
			return Vector3(1.0, 0.75, 0.45)
		"fridge":
			return Vector3(0.86, 1.84, 0.6)
		"stove":
			return Vector3(0.86, 0.9, 0.9)
		"kitchen_cabinet":
			return Vector3(arg if arg > 0 else 0.9, 0.9, 0.9)
		"lounge_chair":
			return Vector3(0.98, 0.9, 0.82)
		"chest":
			return Vector3(0.65, 0.62, 0.68)
	return preload("res://scripts/props.gd").size(kind, arg)


static func make(kind: String, arg: float) -> Node3D:
	var k := Kit.make(kind, arg)
	if k:
		return k
	if kind == "ship_dress":
		return preload("res://scripts/props_ship.gd").make()
	k = preload("res://scripts/props.gd").make(kind, arg)
	if k:
		return k
	match kind:
		"bench":
			return bench(arg if arg > 0 else 1.6)
		"counter":
			return counter(arg if arg > 0 else 2.0)
		"bookshelf":
			return bookshelf(arg if arg > 0 else 1.2)
		"lockers":
			return lockers(int(arg) if arg > 0 else 3)
		"coat_rack":
			return coat_rack()
		"bin":
			return trash_bin()
		"chair":
			return chair()
		"round_table":
			return round_table()
		"barrel":
			return barrel()
		"crates":
			return crates()
		"plinth_bust":
			return plinth("bust")
		"plinth_bird":
			return plinth("bird")
		"plinth_vase":
			return plinth("vase")
		"sink":
			return sink()
		"workbench":
			return workbench(arg if arg > 0 else 2.0)
		"desk":
			return desk()
		"sofa":
			return sofa()
		"lectern":
			return lectern()
		"display_case":
			return display_case()
		"painting":
			return painting(arg if arg > 0 else 1.0)
		"clock":
			return wall_clock()
		"desk_lamp":
			return desk_lamp()
		"side_table":
			return side_table()
		"seat_row":
			return seat_row(arg if arg > 0 else 4.0)
		"whale":
			return whale()
		"stanchions":
			return stanchions(arg if arg > 0 else 4.0)
		"fire_door":
			return fire_door(arg if arg > 0 else 1.6)
		"dino":
			return dino()
	return Node3D.new()


## 挂画：原点在墙面、底边离地 1.2 m，面朝 +Z。arg = 画宽
static func painting(wd: float) -> Node3D:
	var r := Node3D.new()
	var ht := wd * 0.72
	var frame := Models.mat(Color(0.3, 0.22, 0.12), 0.3, 0.5)
	Models.box(r, Vector3(wd, ht, 0.05), Vector3(0, 1.2 + ht / 2.0, 0.025), frame)
	# 画面：暗色两块色面，看着像一幅风景 / 肖像即可
	var k := int(wd * 10.0) % 3
	var c1: Color = [Color(0.22, 0.25, 0.2), Color(0.28, 0.2, 0.15), Color(0.18, 0.2, 0.26)][k]
	Models.box(r, Vector3(wd - 0.12, ht - 0.12, 0.01), Vector3(0, 1.2 + ht / 2.0, 0.055), Models.mat(c1, 0.0, 0.9))
	Models.box(r, Vector3(wd - 0.12, (ht - 0.12) * 0.4, 0.01), Vector3(0, 1.26 + (ht - 0.12) * 0.2, 0.058), Models.mat(c1.darkened(0.35), 0.0, 0.9))
	return r


## 挂钟：原点在墙面、离地 2.2 m，面朝 +Z
static func wall_clock() -> Node3D:
	var r := Node3D.new()
	Models.cyl(r, 0.2, 0.05, Vector3(0, 2.2, 0.025), Models.mat(Color(0.15, 0.12, 0.1), 0.2, 0.5), Vector3(90, 0, 0))
	Models.cyl(r, 0.17, 0.01, Vector3(0, 2.2, 0.052), Models.mat(Color(0.82, 0.78, 0.68), 0.0, 0.8), Vector3(90, 0, 0))
	var hand := Models.mat(Color(0.08, 0.08, 0.08))
	Models.box(r, Vector3(0.015, 0.12, 0.005), Vector3(0.02, 2.24, 0.06), hand, Vector3(0, 0, -25))
	Models.box(r, Vector3(0.012, 0.15, 0.005), Vector3(-0.05, 2.18, 0.062), hand, Vector3(0, 0, 115))
	return r


## 台灯：放在桌面上（dz = 桌高），自带一盏小暖光
static func desk_lamp() -> Node3D:
	var r := Node3D.new()
	var m := Models.mat(Color(0.12, 0.2, 0.14), 0.4, 0.4)
	Models.cyl(r, 0.08, 0.03, Vector3(0, 0.015, 0), m)
	Models.cyl(r, 0.012, 0.32, Vector3(0, 0.18, 0), m)
	Models.cyl(r, 0.06, 0.12, Vector3(0.0, 0.36, 0.04), m, Vector3(-35, 0, 0), 0.03)
	Models.sphere(r, 0.03, Vector3(0, 0.33, 0.07), Models.emissive(Color(1.0, 0.85, 0.6), 2.0))
	Models.no_shadow(r)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.78, 0.5)
	l.light_energy = 0.9
	l.omni_range = 2.6
	l.shadow_enabled = true
	l.position = Vector3(0, 0.25, 0.12)
	r.add_child(l)
	return r


static func side_table() -> Node3D:
	var r := Node3D.new()
	var m := Models.mat(Color(0.3, 0.2, 0.12), 0.0, 0.6)
	Models.box(r, Vector3(0.6, 0.04, 0.45), Vector3(0, 0.73, 0), m)
	for sx in [-0.26, 0.26]:
		for sz in [-0.18, 0.18]:
			Models.box(r, Vector3(0.04, 0.71, 0.04), Vector3(sx, 0.355, sz), m)
	Models.box(r, Vector3(0.5, 0.12, 0.38), Vector3(0, 0.6, 0), m)
	return r


## 观众席一排座椅（放在阶梯台面上，只做视觉，碰撞由台阶负责）。面朝 +Z，arg = 排长
static func seat_row(length: float) -> Node3D:
	var r := Node3D.new()
	var cloth := Models.mat(Color(0.32, 0.12, 0.1), 0.0, 0.85)
	var frame := Models.mat(Color(0.15, 0.15, 0.16), 0.5, 0.5)
	var n := int(length / 0.58)
	for i in n:
		var x := -length / 2.0 + 0.29 + i * (length / n)
		Models.box(r, Vector3(0.48, 0.08, 0.42), Vector3(x, 0.42, 0.05), cloth)
		Models.box(r, Vector3(0.48, 0.5, 0.07), Vector3(x, 0.7, -0.18), cloth, Vector3(-8, 0, 0))
	for i in n + 1:
		var x := -length / 2.0 + i * (length / n)
		Models.box(r, Vector3(0.05, 0.62, 0.45), Vector3(x, 0.31, 0.0), frame)
	return r


## 鲸骨吊架：脊椎一串、成对肋骨弯向下方，几根吊索（原点在地面，骨架悬在 3.4~4.2 m）
static func whale() -> Node3D:
	var r := Node3D.new()
	var bone := Models.mat(Color(0.8, 0.76, 0.66), 0.0, 0.8)
	var n := 22
	for i in n:
		var t := i / float(n - 1)
		var p := Vector3(-6.0 + t * 12.0, 4.05 - sin(t * PI) * 0.15, 0)
		var rad: float = lerp(0.2, 0.06, t) if t > 0.2 else lerp(0.14, 0.2, t / 0.2)
		Models.sphere(r, rad, p, bone, Vector3(0.8, 1.0, 1.0))
		if t > 0.15 and t < 0.6 and i % 2 == 0:
			var span: float = 1.2 - abs(t - 0.37) * 2.5
			for s in [-1.0, 1.0]:
				Models.capsule(r, 0.035, span, p + Vector3(0, -span * 0.38, s * span * 0.32), bone, Vector3(-s * 40.0, 0, 0))
	# 头骨（长而扁）
	Models.box(r, Vector3(1.6, 0.3, 0.7), Vector3(-6.9, 4.0, 0), bone, Vector3(0, 0, 6))
	Models.box(r, Vector3(1.5, 0.08, 0.5), Vector3(-6.9, 3.78, 0), bone, Vector3(0, 0, -4))
	# 吊索
	var cable := Models.mat(Color(0.12, 0.12, 0.12), 0.6, 0.4)
	for x in [-5.0, -1.0, 3.0]:
		Models.box(r, Vector3(0.015, 0.8, 0.015), Vector3(x, 4.55, 0), cable)
	Models.no_shadow(r)
	return r


## 展品围栏：黄铜立柱 + 红绳（只做视觉）。沿 x 方向，arg = 长度
static func stanchions(length: float) -> Node3D:
	var r := Node3D.new()
	var brass := Models.mat(Color(0.5, 0.4, 0.22), 0.7, 0.4)
	var rope := Models.mat(Color(0.45, 0.08, 0.07), 0.0, 0.8)
	var n := maxi(1, int(round(length / 1.4)))
	for i in n + 1:
		var x := -length / 2.0 + i * length / n
		Models.cyl(r, 0.025, 0.9, Vector3(x, 0.45, 0), brass)
		Models.cyl(r, 0.12, 0.03, Vector3(x, 0.015, 0), brass)
		Models.sphere(r, 0.04, Vector3(x, 0.92, 0), brass)
		if i < n:
			Models.cyl(r, 0.012, length / n, Vector3(x + length / n / 2.0, 0.8, 0), rope, Vector3(0, 0, 90))
	return r


## 走廊中段的防火门洞（门扇常开、贴在两侧）：把一条长直走廊切成几段，挡住一眼望穿的视线。
## 原点在地面中心，门洞宽度沿本地 x；只做外观，门柱很薄，不影响通行。
static func fire_door(w: float) -> Node3D:
	var r := Node3D.new()
	var frame := Models.mat(Color(0.22, 0.22, 0.23), 0.5, 0.5)
	var leaf := Models.mat(Color(0.32, 0.12, 0.08), 0.3, 0.6)
	for s in [-1.0, 1.0]:
		Models.box(r, Vector3(0.1, 2.3, 0.3), Vector3(s * (w / 2.0 - 0.05), 1.15, 0), frame)
		# 门扇开到 90° 贴着走廊墙
		Models.box(r, Vector3(0.05, 2.1, 0.6), Vector3(s * (w / 2.0 - 0.04), 1.05, 0.45), leaf)
		Models.box(r, Vector3(0.02, 0.3, 0.3), Vector3(s * (w / 2.0 - 0.08), 1.6, 0.45), Models.mat(Color(0.75, 0.75, 0.7)))
	Models.box(r, Vector3(w, 0.5, 0.3), Vector3(0, 2.55, 0), frame)
	Models.box(r, Vector3(0.5, 0.14, 0.02), Vector3(0, 2.55, 0.16), Models.emissive(Color(0.15, 0.6, 0.25), 0.8))
	return r
