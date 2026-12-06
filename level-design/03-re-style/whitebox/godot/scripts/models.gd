extends RefCounted
class_name Models
## 用 Godot 基本几何拼的简易模型（白盒阶段的“默认资产”）：人体假人、枪、钥匙、门禁卡、撬棍、摇柄、
## 油桶、打字机、桌椅、灯具等。全部是程序生成，不依赖外部资源。

static var _mats := {}


static func mat(c: Color, metal := 0.0, rough := 0.7) -> StandardMaterial3D:
	var key := "%s_%.2f_%.2f" % [c.to_html(), metal, rough]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.metallic = metal
	m.roughness = rough
	_mats[key] = m
	return m


static func emissive(c: Color, energy := 2.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = energy
	return m


static func box(parent: Node3D, size: Vector3, pos: Vector3, m: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = m
	mi.position = pos
	mi.rotation_degrees = rot
	parent.add_child(mi)
	return mi


static func cyl(parent: Node3D, r: float, h: float, pos: Vector3, m: Material, rot := Vector3.ZERO, r2 := -1.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r if r2 < 0.0 else r2
	cm.bottom_radius = r
	cm.height = h
	cm.radial_segments = 16
	cm.rings = 1
	mi.mesh = cm
	mi.material_override = m
	mi.position = pos
	mi.rotation_degrees = rot
	parent.add_child(mi)
	return mi


static func sphere(parent: Node3D, r: float, pos: Vector3, m: Material, scale := Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	sm.radial_segments = 16
	sm.rings = 8
	mi.mesh = sm
	mi.material_override = m
	mi.position = pos
	mi.scale = scale
	parent.add_child(mi)
	return mi


static func capsule(parent: Node3D, r: float, h: float, pos: Vector3, m: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CapsuleMesh.new()
	cm.radius = r
	cm.height = max(h, r * 2.0)
	cm.radial_segments = 12
	cm.rings = 4
	mi.mesh = cm
	mi.material_override = m
	mi.position = pos
	mi.rotation_degrees = rot
	parent.add_child(mi)
	return mi


static func _limb(parent: Node3D, a: Vector3, b: Vector3, r: float, m: Material) -> void:
	# 从关节 a 到关节 b 的一段肢体（胶囊）
	var mid := (a + b) / 2.0
	var d := b - a
	var mi := capsule(parent, r, d.length() + r * 2.0, mid, m)
	var up := d.normalized()
	var side := up.cross(Vector3.FORWARD)
	if side.length() < 0.01:
		side = up.cross(Vector3.RIGHT)
	side = side.normalized()
	mi.basis = Basis(side, up, side.cross(up)).orthonormalized()


## 人体假人（类似引擎默认人偶）。pose: stand / lurch（前倾、双臂前伸，丧尸） / crouch（蹲着啃食） / sit（靠墙坐） / down（倒地）
static func humanoid(col: Color, pose := "stand", s := 1.0, joint := Color(0.25, 0.25, 0.27)) -> Node3D:
	var root := Node3D.new()
	var body := Node3D.new()
	root.add_child(body)
	var m := mat(col, 0.1, 0.45)
	var jm := mat(joint, 0.3, 0.5)
	# 关节坐标（站姿，单位 m，身高约 1.8，面朝 -Z）
	var hip := Vector3(0, 0.95, 0)
	var chest := Vector3(0, 1.38, 0)
	var neck := Vector3(0, 1.52, 0)
	var head := Vector3(0, 1.66, 0)
	var sh := [Vector3(-0.2, 1.45, 0), Vector3(0.2, 1.45, 0)]
	var el := [Vector3(-0.24, 1.17, 0.02), Vector3(0.24, 1.17, 0.02)]
	var wr := [Vector3(-0.25, 0.92, 0.04), Vector3(0.25, 0.92, 0.04)]
	var hp := [Vector3(-0.1, 0.92, 0), Vector3(0.1, 0.92, 0)]
	var kn := [Vector3(-0.11, 0.5, -0.02), Vector3(0.11, 0.5, -0.02)]
	var an := [Vector3(-0.11, 0.08, 0.02), Vector3(0.11, 0.08, 0.02)]
	match pose:
		"lurch":
			chest = Vector3(0, 1.34, -0.12)
			neck = Vector3(0, 1.46, -0.18)
			head = Vector3(0.04, 1.57, -0.24)
			sh = [Vector3(-0.2, 1.4, -0.12), Vector3(0.2, 1.4, -0.12)]
			el = [Vector3(-0.22, 1.32, -0.42), Vector3(0.23, 1.28, -0.4)]
			wr = [Vector3(-0.2, 1.3, -0.68), Vector3(0.22, 1.22, -0.66)]
			kn = [Vector3(-0.12, 0.5, -0.08), Vector3(0.11, 0.5, 0.04)]
			an = [Vector3(-0.12, 0.08, -0.04), Vector3(0.12, 0.08, 0.14)]
		"crouch":
			hip = Vector3(0, 0.5, 0.15)
			chest = Vector3(0, 0.85, -0.12)
			neck = Vector3(0, 0.95, -0.28)
			head = Vector3(0, 0.98, -0.45)
			sh = [Vector3(-0.2, 0.9, -0.18), Vector3(0.2, 0.9, -0.18)]
			el = [Vector3(-0.26, 0.6, -0.36), Vector3(0.26, 0.6, -0.36)]
			wr = [Vector3(-0.2, 0.3, -0.55), Vector3(0.22, 0.28, -0.52)]
			hp = [Vector3(-0.1, 0.48, 0.15), Vector3(0.1, 0.48, 0.15)]
			kn = [Vector3(-0.16, 0.55, -0.3), Vector3(0.16, 0.5, -0.28)]
			an = [Vector3(-0.14, 0.08, 0.05), Vector3(0.14, 0.08, 0.02)]
		"sit":
			hip = Vector3(0, 0.25, 0.1)
			chest = Vector3(0, 0.68, 0.18)
			neck = Vector3(0, 0.82, 0.18)
			head = Vector3(0.12, 0.92, 0.12)
			sh = [Vector3(-0.2, 0.75, 0.18), Vector3(0.2, 0.75, 0.18)]
			el = [Vector3(-0.3, 0.48, 0.1), Vector3(0.3, 0.48, 0.08)]
			wr = [Vector3(-0.32, 0.22, -0.05), Vector3(0.3, 0.2, -0.1)]
			hp = [Vector3(-0.1, 0.22, 0.1), Vector3(0.1, 0.22, 0.1)]
			kn = [Vector3(-0.14, 0.38, -0.3), Vector3(0.14, 0.12, -0.38)]
			an = [Vector3(-0.15, 0.06, -0.65), Vector3(0.16, 0.06, -0.8)]
	# 躯干：骨盆、腰、胸
	sphere(body, 0.15, hip + Vector3(0, 0.04, 0), m, Vector3(1.15, 0.8, 0.8))
	_limb(body, hip + Vector3(0, 0.08, 0), chest, 0.12, m)
	sphere(body, 0.17, chest, m, Vector3(1.25, 1.0, 0.75))
	_limb(body, chest, neck, 0.05, jm)
	sphere(body, 0.11, head, m, Vector3(0.9, 1.12, 1.0))
	for i in 2:
		sphere(body, 0.055, sh[i], jm)
		_limb(body, sh[i], el[i], 0.045, m)
		sphere(body, 0.042, el[i], jm)
		_limb(body, el[i], wr[i], 0.04, m)
		sphere(body, 0.05, wr[i] + (wr[i] - el[i]).normalized() * 0.07, m, Vector3(0.8, 1.2, 0.6))
		_limb(body, hp[i], kn[i], 0.065, m)
		sphere(body, 0.055, kn[i], jm)
		_limb(body, kn[i], an[i], 0.052, m)
		box(body, Vector3(0.1, 0.07, 0.24), an[i] + Vector3(0, -0.03, -0.07), m)
	if pose == "down":
		body.rotation_degrees = Vector3(-90, 0, 0)
		body.position = Vector3(0, 0.16, 0.9)
	root.scale = Vector3.ONE * s
	return root


static func shotgun() -> Node3D:
	var r := Node3D.new()
	var metal := mat(Color(0.12, 0.12, 0.13), 0.8, 0.35)
	var wood := mat(Color(0.36, 0.2, 0.1), 0.0, 0.6)
	cyl(r, 0.024, 0.62, Vector3(0.18, 0.03, 0), metal, Vector3(0, 0, 90))          # 枪管
	cyl(r, 0.016, 0.48, Vector3(0.12, -0.01, 0), metal, Vector3(0, 0, 90))         # 弹仓管
	box(r, Vector3(0.18, 0.06, 0.065), Vector3(0.14, -0.015, 0), wood)              # 护木（泵）
	box(r, Vector3(0.22, 0.09, 0.055), Vector3(-0.17, 0.0, 0), metal)               # 机匣
	box(r, Vector3(0.05, 0.05, 0.012), Vector3(-0.2, -0.05, 0), metal, Vector3(0, 0, 20))  # 扳机护圈
	box(r, Vector3(0.32, 0.1, 0.05), Vector3(-0.42, -0.04, 0), wood, Vector3(0, 0, 8))    # 枪托
	return r


static func handgun_ammo() -> Node3D:
	var r := Node3D.new()
	box(r, Vector3(0.16, 0.07, 0.1), Vector3(0, 0.035, 0), mat(Color(0.75, 0.62, 0.2)))
	box(r, Vector3(0.162, 0.02, 0.102), Vector3(0, 0.06, 0), mat(Color(0.25, 0.2, 0.12)))
	return r


static func shells() -> Node3D:
	var r := Node3D.new()
	box(r, Vector3(0.16, 0.06, 0.1), Vector3(0, 0.03, 0), mat(Color(0.6, 0.14, 0.12)))
	for i in 3:
		cyl(r, 0.012, 0.06, Vector3(-0.04 + i * 0.04, 0.09, 0), mat(Color(0.75, 0.15, 0.12)))
	return r


static func grenade() -> Node3D:
	var r := Node3D.new()
	sphere(r, 0.045, Vector3(0, 0.05, 0), mat(Color(0.25, 0.3, 0.18), 0.2, 0.6), Vector3(1, 1.25, 1))
	box(r, Vector3(0.015, 0.06, 0.02), Vector3(0.03, 0.1, 0), mat(Color(0.5, 0.5, 0.5), 0.8, 0.3), Vector3(0, 0, -15))
	return r


static func pouch() -> Node3D:
	var r := Node3D.new()
	box(r, Vector3(0.2, 0.12, 0.08), Vector3(0, 0.06, 0), mat(Color(0.3, 0.32, 0.22)))
	box(r, Vector3(0.21, 0.05, 0.085), Vector3(0, 0.11, 0.0), mat(Color(0.25, 0.27, 0.18)))
	return r


static func key(c := Color(0.75, 0.62, 0.3)) -> Node3D:
	var r := Node3D.new()
	var m := mat(c, 0.85, 0.3)
	var t := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.018
	tm.outer_radius = 0.032
	t.mesh = tm
	t.material_override = m
	t.position = Vector3(-0.06, 0.01, 0)
	r.add_child(t)
	box(r, Vector3(0.09, 0.008, 0.012), Vector3(0.0, 0.01, 0), m)
	box(r, Vector3(0.012, 0.008, 0.025), Vector3(0.035, 0.01, 0.014), m)
	box(r, Vector3(0.012, 0.008, 0.018), Vector3(0.018, 0.01, 0.011), m)
	return r


static func card(c: Color) -> Node3D:
	var r := Node3D.new()
	box(r, Vector3(0.085, 0.004, 0.055), Vector3(0, 0.002, 0), mat(Color(0.92, 0.92, 0.9)))
	box(r, Vector3(0.086, 0.005, 0.02), Vector3(0, 0.003, -0.012), mat(c))
	box(r, Vector3(0.02, 0.005, 0.015), Vector3(-0.025, 0.003, 0.012), mat(Color(0.75, 0.65, 0.3), 0.8, 0.3))
	return r


static func crowbar() -> Node3D:
	var r := Node3D.new()
	var m := mat(Color(0.3, 0.3, 0.32), 0.7, 0.4)
	cyl(r, 0.017, 0.62, Vector3(0, 0.017, 0), m, Vector3(0, 0, 90))
	cyl(r, 0.017, 0.12, Vector3(0.34, 0.05, 0), m, Vector3(0, 0, 40))
	box(r, Vector3(0.04, 0.01, 0.03), Vector3(-0.32, 0.016, 0), m, Vector3(0, 0, -15))
	return r


static func crank() -> Node3D:
	var r := Node3D.new()
	var m := mat(Color(0.35, 0.35, 0.37), 0.8, 0.4)
	cyl(r, 0.012, 0.3, Vector3(0, 0.012, 0), m, Vector3(0, 0, 90))
	cyl(r, 0.012, 0.12, Vector3(0.15, 0.012, 0.06), m, Vector3(90, 0, 0))
	cyl(r, 0.018, 0.08, Vector3(0.15, 0.05, 0.12), mat(Color(0.2, 0.1, 0.05)), Vector3(0, 0, 0))
	box(r, Vector3(0.03, 0.03, 0.03), Vector3(-0.15, 0.012, 0), m)
	return r


static func fuel_can() -> Node3D:
	var r := Node3D.new()
	var m := mat(Color(0.6, 0.12, 0.1), 0.3, 0.5)
	box(r, Vector3(0.28, 0.36, 0.14), Vector3(0, 0.18, 0), m)
	box(r, Vector3(0.18, 0.03, 0.03), Vector3(-0.02, 0.39, 0), mat(Color(0.2, 0.2, 0.2)))
	cyl(r, 0.02, 0.06, Vector3(0.11, 0.39, 0), mat(Color(0.2, 0.2, 0.2)), Vector3(0, 0, -30))
	return r


static func typewriter() -> Node3D:
	var r := Node3D.new()
	var body := mat(Color(0.1, 0.1, 0.1), 0.3, 0.4)
	box(r, Vector3(0.42, 0.1, 0.32), Vector3(0, 0.05, 0), body)
	box(r, Vector3(0.36, 0.06, 0.12), Vector3(0, 0.11, -0.08), body, Vector3(-15, 0, 0))
	cyl(r, 0.035, 0.46, Vector3(0, 0.16, 0.08), mat(Color(0.15, 0.15, 0.15), 0.6, 0.4), Vector3(0, 0, 90))
	box(r, Vector3(0.22, 0.16, 0.005), Vector3(0, 0.25, 0.1), mat(Color(0.92, 0.9, 0.84)), Vector3(-10, 0, 0))
	return r


static func paper() -> Node3D:
	var r := Node3D.new()
	box(r, Vector3(0.21, 0.003, 0.29), Vector3(0, 0.0015, 0), mat(Color(0.9, 0.88, 0.8)), Vector3(0, 12, 0))
	return r


static func table(w := 1.0, d := 0.6, h := 0.8) -> Node3D:
	var r := Node3D.new()
	var m := mat(Color(0.3, 0.18, 0.1), 0.0, 0.55)
	box(r, Vector3(w, 0.05, d), Vector3(0, h - 0.025, 0), m)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			box(r, Vector3(0.05, h - 0.05, 0.05), Vector3(sx * (w / 2.0 - 0.06), (h - 0.05) / 2.0, sz * (d / 2.0 - 0.06)), m)
	box(r, Vector3(w - 0.12, 0.08, 0.02), Vector3(0, h - 0.09, d / 2.0 - 0.07), m)
	return r


static func pendant_lamp(drop := 0.6) -> Node3D:
	var r := Node3D.new()
	cyl(r, 0.006, drop, Vector3(0, -drop / 2.0, 0), mat(Color(0.1, 0.1, 0.1)))
	cyl(r, 0.06, 0.18, Vector3(0, -drop - 0.06, 0), mat(Color(0.15, 0.13, 0.1), 0.5, 0.5), Vector3(180, 0, 0), 0.22)
	sphere(r, 0.045, Vector3(0, -drop - 0.12, 0), emissive(Color(1.0, 0.85, 0.6), 3.0))
	no_shadow(r)
	return r


## 灯具本身不投影（否则灯罩在天花板 / 墙上留一块黑影）
static func no_shadow(n: Node) -> void:
	for c in n.get_children():
		if c is GeometryInstance3D:
			c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		no_shadow(c)


static func wall_lantern() -> Node3D:
	var r := Node3D.new()
	var m := mat(Color(0.12, 0.1, 0.08), 0.6, 0.4)
	box(r, Vector3(0.08, 0.12, 0.04), Vector3(0, 0, 0), m)
	box(r, Vector3(0.03, 0.03, 0.18), Vector3(0, 0.02, -0.09), m)
	box(r, Vector3(0.11, 0.16, 0.11), Vector3(0, -0.04, -0.18), emissive(Color(1.0, 0.75, 0.45), 1.0))
	box(r, Vector3(0.14, 0.025, 0.14), Vector3(0, 0.05, -0.18), m)
	no_shadow(r)
	return r


static func power_cabinet() -> Node3D:
	var r := Node3D.new()
	var m := mat(Color(0.42, 0.44, 0.45), 0.5, 0.5)
	box(r, Vector3(0.9, 1.6, 0.35), Vector3(0, 1.0, 0), m)
	box(r, Vector3(0.84, 1.5, 0.02), Vector3(0, 1.0, 0.18), mat(Color(0.48, 0.5, 0.5), 0.5, 0.45))
	box(r, Vector3(0.04, 0.2, 0.04), Vector3(0.3, 1.1, 0.21), mat(Color(0.1, 0.1, 0.1)))
	box(r, Vector3(0.3, 0.2, 0.01), Vector3(-0.15, 1.5, 0.195), mat(Color(0.9, 0.75, 0.1)))
	for sx in [-0.35, 0.35]:
		box(r, Vector3(0.06, 0.2, 0.06), Vector3(sx, 0.1, 0), m)
	return r


static func generator() -> Node3D:
	var r := Node3D.new()
	var m := mat(Color(0.25, 0.32, 0.2), 0.4, 0.55)
	box(r, Vector3(3.6, 0.2, 2.2), Vector3(0, 0.1, 0), mat(Color(0.2, 0.2, 0.2), 0.5, 0.6))
	box(r, Vector3(2.0, 1.3, 1.6), Vector3(-0.6, 0.85, 0), m)
	cyl(r, 0.55, 1.4, Vector3(1.0, 0.75, 0), m, Vector3(0, 0, 90))
	cyl(r, 0.1, 1.2, Vector3(-1.2, 2.0, 0.4), mat(Color(0.15, 0.15, 0.15), 0.6, 0.5))
	box(r, Vector3(0.6, 0.4, 0.05), Vector3(-0.6, 1.0, 0.82), mat(Color(0.1, 0.1, 0.1)))
	return r


static func glass_case() -> Node3D:
	var r := Node3D.new()
	var wood := mat(Color(0.28, 0.17, 0.1))
	box(r, Vector3(0.9, 0.85, 0.9), Vector3(0, 0.425, 0), wood)
	box(r, Vector3(0.95, 0.05, 0.95), Vector3(0, 0.875, 0), wood)
	var g := StandardMaterial3D.new()
	g.albedo_color = Color(0.7, 0.9, 1.0, 0.18)
	g.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	g.roughness = 0.05
	g.metallic_specular = 1.0
	box(r, Vector3(0.85, 0.6, 0.85), Vector3(0, 1.2, 0), g)
	box(r, Vector3(0.9, 0.03, 0.9), Vector3(0, 1.515, 0), wood)
	return r


static func safe_box() -> Node3D:
	var r := Node3D.new()
	var m := mat(Color(0.2, 0.2, 0.22), 0.7, 0.4)
	box(r, Vector3(0.6, 0.6, 0.55), Vector3(0, 0.7, 0), m)
	box(r, Vector3(0.7, 0.4, 0.65), Vector3(0, 0.2, 0), mat(Color(0.3, 0.2, 0.12)))
	cyl(r, 0.08, 0.04, Vector3(0, 0.72, 0.29), mat(Color(0.75, 0.7, 0.55), 0.9, 0.3), Vector3(90, 0, 0))
	box(r, Vector3(0.03, 0.12, 0.03), Vector3(0.2, 0.72, 0.29), mat(Color(0.6, 0.6, 0.6), 0.8, 0.3))
	return r


static func console_post(c := Color(0.25, 0.25, 0.27)) -> Node3D:
	var r := Node3D.new()
	box(r, Vector3(0.35, 1.0, 0.3), Vector3(0, 0.5, 0), mat(c, 0.4, 0.5))
	box(r, Vector3(0.38, 0.08, 0.34), Vector3(0, 1.04, 0), mat(Color(0.15, 0.15, 0.15)))
	return r


static func plaque_stand() -> Node3D:
	var r := Node3D.new()
	cyl(r, 0.03, 1.0, Vector3(0, 0.5, 0), mat(Color(0.15, 0.15, 0.15), 0.6, 0.4))
	box(r, Vector3(0.5, 0.35, 0.03), Vector3(0, 1.1, 0), mat(Color(0.55, 0.45, 0.3), 0.6, 0.35), Vector3(-25, 0, 0))
	box(r, Vector3(0.44, 0.29, 0.005), Vector3(0, 1.112, 0.016), mat(Color(0.88, 0.85, 0.75)), Vector3(-25, 0, 0))
	return r


## 绿色草药：小陶盆 + 几片叶子
static func herb() -> Node3D:
	var r := Node3D.new()
	cyl(r, 0.07, 0.1, Vector3(0, 0.05, 0), mat(Color(0.45, 0.25, 0.15), 0.0, 0.8), Vector3.ZERO, 0.09)
	var leaf := mat(Color(0.18, 0.45, 0.15), 0.0, 0.7)
	for i in 5:
		var a := i * TAU / 5.0
		var l := box(r, Vector3(0.05, 0.16, 0.012), Vector3(cos(a) * 0.04, 0.17, sin(a) * 0.04), leaf)
		l.rotation = Vector3(0.0, -a, 0.45)
	return r
