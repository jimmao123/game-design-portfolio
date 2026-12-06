extends RefCounted
class_name Kit
## 成品素材（Kenney 家具包 / 生存包，CC0）。
## Kenney 家具约为真实尺寸的一半，这里统一放大；模型原点在角上，这里改成“底面中心”。
## 颜色统一压暗、去饱和，和白盒的暗调对得上。

const F := "res://assets/kenney_furniture/"
const S := "res://assets/kenney_survival/"

static var _scenes := {}
static var _mats := {}


static func _scene(path: String) -> PackedScene:
	if not _scenes.has(path):
		_scenes[path] = load(path)
	return _scenes[path]


## 读一个模型：底面中心为原点；sc = 每轴缩放；tint = 压暗程度
static func model(path: String, sc: Vector3, dark := 0.35) -> Node3D:
	var inst: Node3D = _scene(path).instantiate()
	var acc := [null]
	_aabb(inst, Transform3D.IDENTITY, acc)
	var a: AABB = acc[0]
	var holder := Node3D.new()
	holder.add_child(inst)
	inst.position = -Vector3(a.position.x + a.size.x / 2.0, a.position.y, a.position.z + a.size.z / 2.0)
	holder.scale = sc
	_restyle(inst, dark)
	var r := Node3D.new()
	r.add_child(holder)
	return r


## 模型在缩放前的尺寸
static func raw_size(path: String) -> Vector3:
	var inst: Node3D = _scene(path).instantiate()
	var acc := [null]
	_aabb(inst, Transform3D.IDENTITY, acc)
	inst.free()
	return acc[0].size


## 沿 x 方向排一排同一模块，凑够长度（柜台、吧台）
static func row(path: String, length: float, s: float, dark := 0.35) -> Node3D:
	var w := raw_size(path).x * s
	var n := maxi(1, int(round(length / w)))
	var k := length / (n * w)
	var r := Node3D.new()
	for i in n:
		var m := model(path, Vector3(s * k, s, s), dark)
		m.position.x = -length / 2.0 + (i + 0.5) * length / n
		r.add_child(m)
	return r


static func _aabb(n: Node, xf: Transform3D, acc: Array) -> void:
	var t := xf
	if n is Node3D:
		t = xf * (n as Node3D).transform
	if n is MeshInstance3D and n.mesh:
		var a: AABB = t * n.mesh.get_aabb()
		acc[0] = a if acc[0] == null else acc[0].merge(a)
	for c in n.get_children():
		_aabb(c, t, acc)


static func _restyle(n: Node, dark: float) -> void:
	if n is MeshInstance3D and n.mesh:
		var mi := n as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			var m := mi.get_active_material(i)
			if m is StandardMaterial3D:
				var key := str(m.get_rid().get_id()) + "_" + str(dark)
				if not _mats.has(key):
					var d: StandardMaterial3D = m.duplicate()
					var c: Color = d.albedo_color
					var g := c.get_luminance()
					c = c.lerp(Color(g, g, g), 0.35).darkened(dark)
					# 白色 / 浅色部件压到中低亮度，免得在暗场景里发亮
					var lum := c.get_luminance()
					if lum > 0.32:
						c = Color(c.r * 0.32 / lum, c.g * 0.32 / lum, c.b * 0.32 / lum, c.a)
					d.albedo_color = c
					d.roughness = max(d.roughness, 0.7)
					d.metallic_specular = 0.3
					_mats[key] = d
				mi.set_surface_override_material(i, _mats[key])
	for c in n.get_children():
		_restyle(c, dark)


## 展品：按最长边缩放到 length 米，整件换成单色材质
static func exhibit(path: String, length: float, col: Color) -> Node3D:
	var sz := raw_size(path)
	var k: float = length / max(sz.x, sz.z)
	var r := model(path, Vector3.ONE * k, 0.0)
	var m := Models.mat(col, 0.0, 0.8)
	for mi in r.find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count():
			mi.set_surface_override_material(i, m)
	return r


## 同上，按高度缩放
static func exhibit_h(path: String, height: float, col: Color) -> Node3D:
	var sz := raw_size(path)
	var r := model(path, Vector3.ONE * (height / sz.y), 0.0)
	var m := Models.mat(col, 0.0, 0.85)
	for mi in r.find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count():
			mi.set_surface_override_material(i, m)
	return r


## 家具种类 -> 成品模型；返回 null 表示继续用程序拼的模型
static func make(kind: String, arg: float) -> Node3D:
	match kind:
		"bench":
			var l := arg if arg > 0 else 1.6
			var w := raw_size(F + "benchCushion.glb").x * 2.0
			return model(F + "benchCushion.glb", Vector3(l / w * 2.0, 2.0, 2.2))
		"bookshelf":
			var l := arg if arg > 0 else 1.2
			var w := raw_size(F + "bookcaseClosedWide.glb").x * 2.4
			return model(F + "bookcaseClosedWide.glb", Vector3(l / w * 2.4, 2.4, 1.7))
		"counter":
			return row(F + "kitchenBar.glb", arg if arg > 0 else 2.0, 2.3, 0.45)
		"coat_rack":
			var r := model(F + "coatRackStanding.glb", Vector3.ONE * 2.2)
			# 挂着两件大衣
			var coat := Models.mat(Color(0.2, 0.19, 0.22), 0.0, 0.9)
			for k in 2:
				var a := k * PI * 0.9 + 0.4
				var d := Vector3(sin(a), 0, cos(a))
				var c := Models.box(r, Vector3(0.36, 0.85, 0.1), d * 0.2 + Vector3(0, 1.1, 0), coat)
				c.rotation.y = a
				c.rotation.x = 0.06
			return r
		"chair":
			return model(F + "chairCushion.glb", Vector3.ONE * 2.0)
		"round_table":
			return model(F + "tableRound.glb", Vector3(1.25, 2.0, 1.1))
		"barrel":
			var bar := model(S + "barrel.glb", Vector3.ONE * 2.6, 0.3)
			# 油桶刷成灰蓝：红色只留给危险
			for mi in bar.find_children("*", "MeshInstance3D", true, false):
				for i in mi.mesh.get_surface_count():
					mi.set_surface_override_material(i, Models.mat(Color(0.2, 0.25, 0.28) if i % 2 == 0 else Color(0.14, 0.16, 0.17), 0.4, 0.6))
			return bar
		"crates":
			var r := Node3D.new()
			var a := model(S + "box-large.glb", Vector3(3.6, 2.6, 1.6), 0.3)
			a.position = Vector3(-0.05, 0, 0)
			r.add_child(a)
			var b := model(S + "box.glb", Vector3.ONE * 1.8, 0.3)
			b.position = Vector3(0.1, 0.65, 0.05)
			b.rotation_degrees.y = 14.0
			r.add_child(b)
			return r
		"plain_table":
			return model(F + "table.glb", Vector3(1.19, 2.4, 1.34))
		"bin":
			return model(F + "trashcan.glb", Vector3.ONE * 1.8)
		"sink":
			return model(F + "bathroomSink.glb", Vector3.ONE * 1.7)
		"desk":
			return model(F + "desk.glb", Vector3(1.9, 2.0, 1.8))
		"sofa":
			return model(F + "loungeSofa.glb", Vector3(1.85, 2.0, 2.0))
		"side_table":
			return model(F + "sideTableDrawers.glb", Vector3(1.15, 1.95, 2.0))
		"workbench":
			var l := arg if arg > 0 else 2.0
			return model(S + "workbench.glb", Vector3(l / 0.325652, 3.2, 2.6), 0.3)
		# 只做外观的杂物（无碰撞）
		"computer":
			var r := Node3D.new()
			var sc := model(F + "computerScreen.glb", Vector3.ONE * 1.6)
			sc.position.z = -0.1
			r.add_child(sc)
			var kb := model(F + "computerKeyboard.glb", Vector3.ONE * 1.6)
			kb.position.z = 0.18
			r.add_child(kb)
			return r
		"tv":
			return model(F + "televisionVintage.glb", Vector3.ONE * 1.5)
		"radio":
			return model(F + "radio.glb", Vector3.ONE * 1.2)
		"books":
			return model(F + "books.glb", Vector3.ONE * 1.6)
		"cardboard":
			return model(F + "cardboardBoxClosed.glb", Vector3.ONE * 2.0, 0.3)
		"cardboard_open":
			return model(F + "cardboardBoxOpen.glb", Vector3.ONE * 2.0, 0.3)
		"rug":
			return model(F + "rugRectangle.glb", Vector3(arg if arg > 0 else 1.2, 1.0, 1.2), 0.45)
		"plant":
			return model(F + "pottedPlant.glb", Vector3.ONE * 2.0, 0.45)
		"fridge":
			return model(F + "kitchenFridge.glb", Vector3.ONE * 2.0)
		"stove":
			return model(F + "kitchenStove.glb", Vector3.ONE * 2.0)
		"kitchen_cabinet":
			return row(F + "kitchenCabinet.glb", arg if arg > 0 else 0.9, 2.0)
		"coffee":
			return model(F + "kitchenCoffeeMachine.glb", Vector3.ONE * 1.5)
		"lounge_chair":
			return model(F + "loungeChair.glb", Vector3.ONE * 2.0)
		"bucket":
			return model(S + "bucket.glb", Vector3.ONE * 2.2, 0.3)
		"bottles":
			var r := Node3D.new()
			for i in 3:
				var b := model(S + ("bottle.glb" if i % 2 == 0 else "bottle-large.glb"), Vector3.ONE * 1.6, 0.3)
				b.position = Vector3(-0.12 + i * 0.12, 0, (i % 2) * 0.06)
				r.add_child(b)
			return r
		# 展品（Quaternius，CC0）：统一刷成骨白色，当作复原模型
		"dino":
			return exhibit("res://assets/quaternius/trex.glb", 23.0, Color(0.72, 0.68, 0.6))
		"whale":
			var w := exhibit("res://assets/quaternius/whale.glb", 9.0, Color(0.62, 0.62, 0.6))
			w.get_child(0).position.y = 2.3  # 吊在半空（外层位置会被摆放覆盖）
			return w
		"chest":
			return model(S + "chest.glb", Vector3.ONE * 2.4, 0.3)
	return null
