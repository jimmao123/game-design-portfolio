extends Node3D
class_name LevelBuilder
## 读 data/level.json，运行时生成整关白盒：
## 墙（CSG：房间外扩壳 − 房间内缩 − 门洞，烘成静态网格 + 碰撞）、地面、天花板、楼梯、护栏、地标、门、道具、灯光、敌人占位。

# 分区色（文档“老馆 / 新馆 / 地下”）：老馆砖红，新馆冷灰，地下深灰褐；员工区比展区暗一档
const WALL := {"old": "6e3626", "oldst": "55473c", "new": "5f6469", "newst": "4f5358", "b1": "4e4642",
	"save": "a39581", "stair": "9a3e26", "void": "9a3e26"}
const FLOORC := {"old": "45454b", "oldst": "434349", "new": "46464c", "newst": "434349", "b1": "3e3e43",
	"save": "47444a", "stair": "45454b", "void": "45454b"}
const CEILC := "2a2a2c"
const FRAME := {"plain": "b08a5a", "staff": "e6c229", "green": "2e9e4f", "blue": "2f63c9", "gold": "c9961a",
	"crow": "6b3f1f", "power": "f2c200", "crank": "7a7a7a", "oneway": "d0312d", "crouch": "e08a2e", "lift": "f2c200"}

var data: Dictionary
var levels := {}
var floor_roots := {}
var doors := {}
var lift_opened := false
var power_lights: Array = []   # [供电, 灯]：通电后才亮的房间主光
var sound_zones: Array = []   # [floor_key, Rect2]：积水等踩上去会出声的地面
var items := {}
var shelves := {}
var lift: Lift
var rooms: Array = []        # {floor, key, name, shape, lvl, inner}
var lights := {}             # power -> [OmniLight3D]
var emergency: Array = []
var font: SystemFont
var mats := {}
var grid_shader: Shader
var stalker: Node3D
var appear_nodes: Array = []   # 东翼通电后才出现的敌人：[节点, 调查碰撞体]
var _t := 0.0
var pending: Array = []
var grid_mats: Array = []
var grid_strength := 0.75
var swayers: Array = []	  # 站着的丧尸：身体轻微前后晃
var power_dim: Array = []    # [供电, 灯, 通电后的亮度]
var sconce_req: Array = []   # [root, 墙面点, 朝向(房间内), 供电组, 光照半径, 楼层]


func _init() -> void:
	font = SystemFont.new()
	font.font_names = PackedStringArray(["Microsoft YaHei", "Microsoft YaHei UI", "SimHei", "Noto Sans CJK SC", "sans-serif"])


func gmat(col: Color, stripes := false, grid := false, zone := 0, major := 0.5) -> ShaderMaterial:
	# 纯色材质；grid = true 时带 1 m / 0.25 m 网格（只用于墙、地、天花板，方便数格子读尺寸）
	var key := col.to_html() + ("s" if stripes else "") + ("g" if grid else "") + "z%d_%.1f" % [zone, major]
	if mats.has(key):
		return mats[key]
	var m := ShaderMaterial.new()
	m.shader = grid_shader
	m.set_shader_parameter("base_color", col)
	var lum := col.get_luminance()
	var grey: bool = col.s < 0.15
	m.set_shader_parameter("line_color", col.lightened(0.28 if grey else 0.45) if lum < 0.55 else col.darkened(0.22))
	m.set_shader_parameter("stripes", 1.0 if stripes else 0.0)
	m.set_shader_parameter("grid", grid_strength if grid else 0.0)
	m.set_shader_parameter("zone", float(zone))
	m.set_shader_parameter("major", major)
	if grid:
		grid_mats.append(m)
	mats[key] = m
	return m


func arch(col: Color) -> ShaderMaterial:
	return gmat(col, false, true)


## 墙面材质：按分区带墙裙 / 分缝
func warch(zn: String) -> ShaderMaterial:
	var z: int = {"old": 1, "void": 1, "new": 2, "newst": 2, "b1": 3}.get(zn, 0)
	return gmat(Color(WALL[zn]), false, true, z)


## 地面材质：公共区大格、员工区小格
func farch(zn: String, fk: String) -> ShaderMaterial:
	if fk == "B1":
		return gmat(Color(FLOORC["b1"]), false, true, 0, 0.5)
	var mj: float = {"old": 1.0, "new": 2.0, "save": 0.5, "void": 1.0}.get(zn, 0.5)
	return gmat(Color(FLOORC.get(zn, "3c3c3f")), false, true, 0, mj)


func set_grid_strength(v: float) -> void:
	grid_strength = v
	for m in grid_mats:
		m.set_shader_parameter("grid", v)


func floor_for_z(z: float) -> String:
	if z < -0.5:
		return "B1"
	if z < 4.9:
		return "1F"
	return "2F"


func build(d: Dictionary) -> void:
	data = d
	grid_shader = load("res://shaders/grid.gdshader")
	levels = d.levels
	for p in ["start", "west", "east", "b1", "save"]:
		lights[p] = []
	for fk in ["B1", "1F", "2F"]:
		var n := Node3D.new()
		n.name = "Floor_" + fk
		add_child(n)
		floor_roots[fk] = n
	for fk in d.floors:
		_build_floor(fk, d.floors[fk])
	# CSG 网格在下一帧才生成，等一帧再烘成静态网格
	await get_tree().process_frame
	await get_tree().process_frame
	for pd in pending:
		_bake(pd[0], pd[1], pd[2])
	pending.clear()
	for b in d.boxes:
		_build_box(b)
		if b.get("group", "") == "sound":
			sound_zones.append([floor_for_z(float(b.z[0]) + 0.05), Rect2(float(b.c[0]) - float(b.s[0]) / 2.0, float(b.c[1]) - float(b.s[1]) / 2.0, float(b.s[0]), float(b.s[1]))])
	for r in d.ramps:
		_build_ramp(r)
	for dd in d.doors:
		_build_door(dd)
	for door in doors.values():
		for i in 2:
			var s := 1.0 if i == 0 else -1.0
			var behind: Vector3 = door.global_position - door.normal * s * 1.2
			var here: Vector3 = door.global_position + door.normal * s * 1.2
			var fk: String = door.floor_key
			var a := room_at(behind, fk)
			var b := room_at(here, fk)
			if a == "化石大厅（挑空）":   # 二层那一圈叫栈道
				a = "化石栈道"
			var corridor: bool = a.ends_with("走廊") or a.ends_with("通道") or a.ends_with("后廊") or a == "标本长廊" or a == "清洁间"
			if a != "" and a != "通道" and a != b:
				door.dest_full[i] = a
			if a != "" and a != "通道" and a != b and not corridor and not _sign_near(door.global_position, fk, a):
				door.dest_names[i] = a
		if door.id == "d_decon_gold":
			for i in 2:
				if door.dest_names[i] == "洗消间":
					door.dest_names[i] = "洗消间 · 发电机房"
		door._refresh_labels()
		door.add_name_plates()
	for it in d.items:
		var n := Interactable.new()
		floor_roots[it.floor].add_child(n)
		n.setup(it, float(levels[it.floor]) + float(it.get("dz", 0.0)), self)
		items[it.id] = n
	for k in d.shelves:
		var c: Dictionary = d.shelves[k]
		var s := Shelves.new()
		floor_roots[c.floor].add_child(s)
		s.setup(k, c, float(levels[c.floor]), self)
		shelves[k] = s
	for it in items.values():
		if it.kind == "shelves":
			it.target = shelves[it.cfg.target]
	lift = Lift.new()
	add_child(lift)
	lift.setup(d.lift, self)
	for did in d.lift.doors:
		lift.register_door(doors[did])
	var lad: Dictionary = d.ladder
	var li := Interactable.new()
	floor_roots[lad.from.floor].add_child(li)
	li.setup({"id": "ladder", "kind": "ladder", "x": lad.from.x, "y": lad.from.y, "to": lad.to}, float(levels[lad.from.floor]), self)
	items["ladder"] = li
	if lad.has("down"):
		var hi := Interactable.new()
		floor_roots[lad.down.floor].add_child(hi)
		hi.setup({"id": "hatch", "kind": "hatch", "x": lad.down.x, "y": lad.down.y, "to": lad.back}, float(levels[lad.down.floor]), self)
		items["hatch"] = hi
	_build_enemies()
	for ln in d.get("lanterns", []):
		var lan := Models.wall_lantern()
		lan.position = Vector3(ln.x, float(levels[ln.floor]) + float(ln.z), ln.y)
		lan.rotation_degrees.y = float(ln.yaw)
		floor_roots[ln.floor].add_child(lan)
		var ll := OmniLight3D.new()
		# 分区灯色：老馆暖橙、新馆中性白、地下冷绿白、员工区低饱和
		var lc := Color(1.0, 0.72, 0.4)
		var le := 1.8
		if ln.get("cold", false):
			lc = Color(0.72, 0.86, 1.0)
		elif ln.floor == "B1":
			lc = Color(0.84, 0.93, 0.76)
			le = 1.4
		elif float(ln.x) > 19.5:
			lc = Color(0.86, 0.92, 1.0)
			le = 1.4
		elif ln.floor == "1F" and (float(ln.y) > 20.5 or float(ln.y) < -14.0):
			lc = Color(1.0, 0.84, 0.64)
			le = 1.3
		if lc != Color(1.0, 0.72, 0.4):
			lan.get_child(2).material_override = Models.emissive(lc, 1.0)
		ll.light_color = lc
		ll.light_energy = le
		# 地下 / 东翼的常亮灯：没电时是应急电（三成亮），通电后才全亮
		var circ: String = "b1" if ln.floor == "B1" else ("east" if float(ln.x) > 19.5 else "")
		if circ != "" and not ln.get("cold", false):
			ll.light_energy = le * (0.38 if circ == "b1" else 0.6)
			power_dim.append([circ, ll, le])
		ll.omni_range = 7.0
		ll.position = lan.position + lan.basis * Vector3(0, -0.1, -0.35)
		floor_roots[ln.floor].add_child(ll)
	for sg in d.get("signs", []):
		var k_small: float = 0.6 if sg.get("small", false) else (1.45 if sg.get("big", false) else 1.0)
		var board := Furniture.sign_board((0.17 * str(sg.text).length() + 0.3) * k_small, 0.34 * k_small)
		board.position = Vector3(sg.x, float(levels[sg.floor]) + float(sg.z), sg.y)
		board.rotation_degrees.y = float(sg.get("yaw", 0.0))
		floor_roots[sg.floor].add_child(board)
		var l := Label3D.new()
		l.font = font
		l.text = sg.text
		l.font_size = int(44 * k_small)
		l.outline_size = 0
		l.pixel_size = 0.0035
		l.double_sided = false
		l.position = Vector3(0, 0, 0.025)
		l.modulate = Color(0.9, 0.82, 0.6)
		board.add_child(l)
	for dc in d.get("decor", []):
		var kind: String = dc.kind
		var arg := float(dc.get("arg", 0.0))
		if kind in ["painting", "clock"] and _near_door(Vector3(dc.x, 0, dc.y), dc.floor, 0.5 + arg / 2.0):
			continue
		if not kind in ["painting", "clock", "rug", "desk_lamp", "computer", "radio", "books", "bottles", "coffee", "whale", "fire_door"] \
				and _blocks_door(Vector3(dc.x, 0, dc.y), dc.floor):
			push_warning("陈设挡门，已跳过：%s (%.1f, %.1f)" % [kind, dc.x, dc.y])
			print("[LAYOUT] 陈设挡门，已跳过：", kind, " ", dc.x, ",", dc.y)
			continue
		var node := Furniture.make(kind, arg)
		var lvl0 := float(levels[dc.floor]) + float(dc.get("dz", 0.0))
		node.position = Vector3(dc.x, lvl0, dc.y)
		node.rotation_degrees.y = float(dc.get("yaw", 0.0))
		floor_roots[dc.floor].add_child(node)
		if kind == "dino" or kind == "whale":
			# 主展品：一盏从上方打下的窄角聚光灯，让骨架成为暗厅里的焦点
			var sp := SpotLight3D.new()
			sp.light_color = Color(1.0, 0.86, 0.68)
			sp.light_energy = 3.0 if kind == "dino" else 1.6
			sp.spot_range = 14.0
			sp.spot_angle = 26.0
			sp.shadow_enabled = true
			sp.position = node.position + (Vector3(1.0, 8.5, 2.5) if kind == "dino" else Vector3(0.0, 0.6, 5.0))
			floor_roots[dc.floor].add_child(sp)
			sp.look_at(node.position + Vector3(0, 3.2 if kind == "dino" else 3.8, 0))
		var sz := Furniture.size(kind, arg)
		if sz != Vector3.ZERO:
			var sb := StaticBody3D.new()
			sb.collision_layer = 1
			sb.collision_mask = 0
			var cs := CollisionShape3D.new()
			var bs := BoxShape3D.new()
			bs.size = sz
			cs.shape = bs
			cs.position = Vector3(0, sz.y / 2.0, 0)
			sb.add_child(cs)
			sb.position = node.position
			sb.rotation = node.rotation
			floor_roots[dc.floor].add_child(sb)
			if dc.get("on", "") != "":
				sb.collision_layer = 0
				appear_nodes.append([node, sb, dc.on, true, 1])
			if dc.get("off", "") != "":
				appear_nodes.append([node, sb, dc.off, false, 0])
		elif dc.get("on", "") != "":
			appear_nodes.append([node, null, dc.on, true, 0])
		elif dc.get("off", "") != "":
			appear_nodes.append([node, null, dc.off, false, 0])
		if dc.get("on", "") != "":
			node.visible = false
	for pl in d.get("power_lights", []):
		var o: Light3D
		if pl.has("to"):
			var sp2 := SpotLight3D.new()
			sp2.spot_range = float(pl.get("range", 9.0))
			sp2.spot_angle = float(pl.get("angle", 32.0))
			sp2.shadow_enabled = true
			o = sp2
		else:
			var om := OmniLight3D.new()
			om.omni_range = float(pl.get("range", 7.0))
			o = om
		o.light_color = Color(pl.get("color", "#ffd9a0"))
		o.light_energy = float(pl.get("energy", 2.0))
		floor_roots[pl.floor].add_child(o)
		o.position = Vector3(pl.x, float(levels[pl.floor]) + float(pl.z), pl.y)
		if pl.has("to"):
			var tt := Vector3(pl.to[0], float(levels[pl.floor]) + float(pl.to[2]), pl.to[1])
			o.look_at(tt, Vector3.UP if absf((tt - o.position).normalized().y) < 0.98 else Vector3.RIGHT)
		o.visible = pl.power == "always"
		power_lights.append([pl.power, o, float(pl.get("delay", 0.0))])
	_place_sconces()
	# 圆厅穹顶天窗洒下的一束冷光（地标主光，也让圆厅中心在远处就能被认出）
	var moon := SpotLight3D.new()
	moon.light_color = Color(0.62, 0.7, 0.9)
	moon.light_energy = 2.2
	moon.spot_range = 16.0
	moon.spot_angle = 22.0
	moon.shadow_enabled = true
	moon.position = Vector3(0.6, 11.5, 0.8)
	floor_roots["1F"].add_child(moon)
	moon.look_at(Vector3(0, 0, 0))
	for pp in d.get("pipes", []):
		var pn := Furniture.pipes(float(pp.len))
		pn.position = Vector3(pp.x, float(levels[pp.floor]) + float(pp.get("dz", 0.0)) + float(pp.z), pp.y)
		pn.rotation_degrees.y = float(pp.get("yaw", 0.0))
		floor_roots[pp.floor].add_child(pn)
	for lb in d.get("labels", []):
		var l := Label3D.new()
		l.font = font
		l.text = lb.text
		l.font_size = 40
		l.outline_size = 10
		l.pixel_size = 0.0035
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.position = Vector3(lb.x, float(levels[lb.floor]) + float(lb.z), lb.y)
		l.visibility_range_end = float(lb.range)
		l.modulate = Color(lb.color)
		l.add_to_group("debug_vis")
		l.visible = false
		floor_roots[lb.floor].add_child(l)
	Game.power_changed.connect(_on_power)
	Game.inventory_changed.connect(func():
		if Game.flags.get("got_柴油", false) and not Game.flags.get("fuel_event", false):
			Game.flags["fuel_event"] = true
			_on_power("fuel")
		if Game.flags.get("got_绿卡", false) and not Game.flags.get("green_event", false):
			Game.flags["green_event"] = true
			_on_power("green")
		if Game.flags.get("got_保险丝", false) and not Game.flags.get("fuse_event", false):
			Game.flags["fuse_event"] = true
			_on_power("fuse"))
	_apply_lights()


# ------------------------------------------------------------------ CSG
func _csg(shape: Dictionary, delta: float, z0: float, z1: float, mat: Material) -> CSGShape3D:
	var h := z1 - z0
	match shape.type:
		"rect":
			var b := CSGBox3D.new()
			b.size = Vector3(shape.x1 - shape.x0 + 2.0 * delta, h, shape.y1 - shape.y0 + 2.0 * delta)
			b.position = Vector3((shape.x0 + shape.x1) / 2.0, (z0 + z1) / 2.0, (shape.y0 + shape.y1) / 2.0)
			b.material = mat
			return b
		"circle", "ring":
			var c := CSGCylinder3D.new()
			c.radius = float(shape.get("r", shape.get("r1", 1.0))) + delta
			c.height = h
			c.sides = 72
			c.position = Vector3(shape.cx, (z0 + z1) / 2.0, shape.cy)
			c.material = mat
			return c
		"poly":
			var pts := PackedVector2Array()
			for p in shape.pts:
				pts.append(Vector2(p[0], p[1]))
			if delta != 0.0:
				var res := Geometry2D.offset_polygon(pts, delta, Geometry2D.JOIN_MITER)
				pts = res[0]
			var pg := CSGPolygon3D.new()
			pg.polygon = pts
			pg.mode = CSGPolygon3D.MODE_DEPTH
			pg.depth = h
			pg.rotation_degrees = Vector3(90, 0, 0)
			pg.position = Vector3(0, z0, 0)
			pg.material = mat
			return pg
	return null


func _cut_box(center: Vector3, size: Vector3, mat: Material) -> CSGBox3D:
	var b := CSGBox3D.new()
	b.size = size
	b.position = center
	b.material = mat
	b.operation = CSGShape3D.OPERATION_SUBTRACTION
	return b


func _bake(csg: CSGShape3D, parent: Node3D, nm: String, collide := true) -> void:
	var mesh: ArrayMesh = csg.bake_static_mesh()
	var mi := MeshInstance3D.new()
	mi.name = nm
	mi.mesh = mesh
	parent.add_child(mi)
	if collide:
		var shp: ConcavePolygonShape3D = csg.bake_collision_shape()
		var sb := StaticBody3D.new()
		sb.name = nm + "_col"
		sb.collision_layer = 1
		sb.collision_mask = 0
		var cs := CollisionShape3D.new()
		cs.shape = shp
		sb.add_child(cs)
		parent.add_child(sb)
	parent.remove_child(csg)
	csg.free()


func _build_floor(fk: String, fl: Dictionary) -> void:
	var lvl := float(fl.level)
	var root: Node3D = floor_roots[fk]
	var by_key := {}
	for r in fl.rooms:
		by_key[r.key] = r
		rooms.append({"zone": r.zone, "floor": fk, "key": r.key, "name": r.name, "shape": r.shape, "lvl": lvl, "inner": r.inner})
	# ---- 墙
	var walls := CSGCombiner3D.new()
	root.add_child(walls)
	# 两遍：先把所有房间的外扩墙体加上，再统一挖掉所有房间内部，这样每面墙朝向房间的一侧都用该房间的颜色。
	# 嵌套在大房间里的楼梯井、升降机井最后单独处理。
	for pass_inner in [false, true]:
		for g in fl.groups:
			if by_key[g.rooms[0]].inner != pass_inner:
				continue
			for k in g.rooms:
				var r: Dictionary = by_key[k]
				var rl := lvl + float(r.get("dz", 0.0))
				var s := _csg(r.shape, 0.1, rl, rl + r.wall_h, warch(r.wall_zone))
				s.operation = CSGShape3D.OPERATION_UNION
				walls.add_child(s)
			if pass_inner:
				_subtract_group(walls, g, by_key, lvl)
		if not pass_inner:
			for g in fl.groups:
				if not by_key[g.rooms[0]].inner:
					_subtract_group(walls, g, by_key, lvl)
	for d in data.doors:
		if d.floor != fk or d.type in ["drop", "ladder"] or not d.get("cut", true):
			continue
		var hh: float = d.h + 0.1
		var depth: float = d.cut_depth
		var cw: float = float(d.w) + (0.16 if d.type != "window" else 0.0)
		var size := Vector3(cw, hh, depth) if d.o == "h" else Vector3(depth, hh, cw)
		var dl := lvl + float(d.get("dz", 0.0)) + float(d.get("sill", 0.0))
		if float(d.get("sill", 0.0)) > 0.0:
			dl += 0.1
			hh = float(d.h)
			size = Vector3(d.w, hh, depth) if d.o == "h" else Vector3(depth, hh, d.w)
		walls.add_child(_cut_box(Vector3(d.x, dl - 0.1 + hh / 2.0, d.y), size,
			gmat(Color("2b2622"))))
	pending.append([walls, root, "Walls_" + fk])
	# ---- 地面
	var fl_csg := CSGCombiner3D.new()
	root.add_child(fl_csg)
	var any_floor := false
	for r in fl.rooms:
		if not r.floor:
			continue
		any_floor = true
		var m := farch(r.floor_zone, fk)
		var rl := lvl + float(r.get("dz", 0.0))
		var s := _csg(r.shape, 0.0, rl - 0.2, rl, m)
		s.operation = CSGShape3D.OPERATION_UNION
		fl_csg.add_child(s)
		if r.shape.type == "ring":
			var hole := CSGCylinder3D.new()
			hole.radius = float(r.shape.r0)
			hole.height = 0.6
			hole.sides = 72
			hole.position = Vector3(r.shape.cx, lvl - 0.1, r.shape.cy)
			hole.operation = CSGShape3D.OPERATION_SUBTRACTION
			hole.material = m
			fl_csg.add_child(hole)
	for hb in fl.holes:
		fl_csg.add_child(_cut_box(Vector3((hb[0] + hb[2]) / 2.0, lvl - 0.1, (hb[1] + hb[3]) / 2.0),
			Vector3(hb[2] - hb[0], 0.6, hb[3] - hb[1]), arch(Color(FLOORC["old"]))))
	if any_floor:
		pending.append([fl_csg, root, "Floor_" + fk])
	else:
		fl_csg.free()
	# ---- 天花板（单独一组，俯视时隐藏）
	var cm := arch(Color(CEILC))
	for r in fl.rooms:
		if r.ceil_h == null:
			continue
		var y: float = lvl + float(r.get("dz", 0.0)) + float(r.ceil_h)
		var mi := MeshInstance3D.new()
		var sh: Dictionary = r.shape
		match sh.type:
			"rect":
				var bm := BoxMesh.new()
				bm.size = Vector3(sh.x1 - sh.x0, 0.05, sh.y1 - sh.y0)
				mi.mesh = bm
				mi.position = Vector3((sh.x0 + sh.x1) / 2.0, y + 0.025, (sh.y0 + sh.y1) / 2.0)
			"circle", "ring":
				var cyl := CylinderMesh.new()
				var rr := float(sh.get("r", sh.get("r1", 1.0)))
				cyl.top_radius = rr
				cyl.bottom_radius = rr
				cyl.height = 0.05
				cyl.radial_segments = 72
				mi.mesh = cyl
				mi.position = Vector3(sh.cx, y + 0.025, sh.cy)
			"poly":
				mi.mesh = _poly_mesh(sh.pts)
				mi.position = Vector3(0, y, 0)
		mi.material_override = cm
		mi.add_to_group("ceiling")
		root.add_child(mi)
	# ---- 灯光与俯视标签
	for r in fl.rooms:
		_room_lights(r, lvl + float(r.get("dz", 0.0)), root)
		if r.name != "":
			var c := _center(r.shape)
			var l := Label3D.new()
			l.font = font
			l.text = r.name
			l.font_size = 96
			l.outline_size = 24
			l.pixel_size = 0.008
			l.rotation_degrees = Vector3(-90, 0, 0)
			if r.shape.type in ["circle", "ring"]:
				c += Vector2(-4.5, 6.5) if r.shape.type == "circle" else Vector2(0, -7.7)
			l.position = Vector3(c.x, lvl + 0.15 + (0.3 if fk == "2F" else 0.0), c.y)
			l.modulate = Color(1, 1, 1)
			l.add_to_group("map_label")
			l.visible = false
			root.add_child(l)


func _subtract_group(walls: Node3D, g: Dictionary, by_key: Dictionary, lvl: float) -> void:
	for k in g.rooms:
		var r: Dictionary = by_key[k]
		var rl := lvl + float(r.get("dz", 0.0))
		var s := _csg(r.shape, -0.1, rl - 0.1, rl + r.wall_h + 0.05, warch(r.wall_zone))
		s.operation = CSGShape3D.OPERATION_SUBTRACTION
		walls.add_child(s)
	for c in g.touch_cuts:
		var hh: float = c.h + 0.1
		var cl := lvl + float(c.get("dz", 0.0))
		var len: float = c.hi - c.lo - 0.2
		var mid: float = (c.lo + c.hi) / 2.0
		var m := warch(by_key[g.rooms[0]].wall_zone)
		if c.o == "v":
			walls.add_child(_cut_box(Vector3(c.at, cl - 0.1 + hh / 2.0, mid), Vector3(0.6, hh, len), m))
		else:
			walls.add_child(_cut_box(Vector3(mid, cl - 0.1 + hh / 2.0, c.at), Vector3(len, hh, 0.6), m))


func _poly_mesh(pts: Array) -> ArrayMesh:
	var p2 := PackedVector2Array()
	for p in pts:
		p2.append(Vector2(p[0], p[1]))
	var idx := Geometry2D.triangulate_polygon(p2)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.DOWN)
	for i in idx:
		st.add_vertex(Vector3(p2[i].x, 0, p2[i].y))
	var rev := idx.duplicate()      # 两面都要：单面时从下面看不到多边形房间的天花板
	rev.reverse()
	for i in rev:
		st.add_vertex(Vector3(p2[i].x, 0, p2[i].y))
	var m := st.commit()
	return m


func _center(sh: Dictionary) -> Vector2:
	match sh.type:
		"rect":
			return Vector2((sh.x0 + sh.x1) / 2.0, (sh.y0 + sh.y1) / 2.0)
		"circle", "ring":
			return Vector2(sh.cx, sh.cy)
		"poly":
			var s := Vector2.ZERO
			for p in sh.pts:
				s += Vector2(p[0], p[1])
			return s / sh.pts.size()
	return Vector2.ZERO


func _room_lights(r: Dictionary, lvl: float, root: Node3D) -> void:
	var pw: String = r.power
	if pw == "none":
		return
	var sh: Dictionary = r.shape
	var ch: float = r.ceil_h if r.ceil_h != null else 4.0
	var y: float = lvl + min(ch, 4.2) - 0.35
	var spots: Array = []
	var rng := 5.0
	match sh.type:
		"rect":
			var w: float = sh.x1 - sh.x0
			var dd: float = sh.y1 - sh.y0
			if r.ceil_h != null:
				# 有天花板的房间：沿长边墙挂壁灯（左右交替），灯与灯之间留暗区；大房间中间再补吊灯
				var lx := w >= dd
				var ln: float = max(w, dd)
				var narrow: bool = min(w, dd) <= 2.6
				var ns := clampi(int(ceil(ln / (9.0 if narrow else 7.0))), 1, 5)
				var sh_y: float = lvl + min(float(r.ceil_h) - 0.45, 2.45)
				for i in ns:
					var t := (i + 0.5) / ns
					var side := 0 if narrow else i % 2
					var wp: Vector3
					var dir: Vector3
					if lx:
						wp = Vector3(sh.x0 + w * t, sh_y, sh.y0 if side == 0 else sh.y1)
						dir = Vector3(0, 0, 1 if side == 0 else -1)
					else:
						wp = Vector3(sh.x0 if side == 0 else sh.x1, sh_y, sh.y0 + dd * t)
						dir = Vector3(1 if side == 0 else -1, 0, 0)
					var lo: float = (sh.x0 if lx else sh.y0) + 0.6
					var hi: float = (sh.x1 if lx else sh.y1) - 0.6
					sconce_req.append([root, wp, dir, pw, 3.4 if narrow else clamp(min(w, dd) * 1.4 + 2.0, 4.0, 7.5), r.get("floor", ""), lx, lo, hi, {"new": "new", "newst": "new", "b1": "b1"}.get(str(r.get("wall_zone", "")), "")])
				if min(w, dd) <= 6.5:
					return
			var n := clampi(int(ceil(max(w, dd) / 9.0)), 1, 4)
			for i in n:
				var t := (i + 0.5) / n
				if w >= dd:
					spots.append(Vector2(sh.x0 + w * t, (sh.y0 + sh.y1) / 2.0))
				else:
					spots.append(Vector2((sh.x0 + sh.x1) / 2.0, sh.y0 + dd * t))
			rng = clamp(max(min(w, dd), max(w, dd) / n) * 0.85, 3.5, 11.0)
		"circle", "ring":
			var rr := float(sh.get("r", sh.get("r1", 5.0)))
			if sh.type == "ring":
				for i in 4:
					var a := PI / 4.0 + i * PI / 2.0
					spots.append(Vector2(sh.cx + cos(a) * 7.8, sh.cy + sin(a) * 7.8))
				rng = 7.0
			else:
				spots.append(Vector2(sh.cx, sh.cy))
				rng = rr * 1.3
		"poly":
			spots.append(_center(sh))
			spots.append(_center(sh) + Vector2(-4, 0))
			rng = 9.0
	for s in spots:
		var l := OmniLight3D.new()
		l.position = Vector3(s.x, y, s.y)
		l.omni_range = rng
		l.omni_attenuation = 1.6
		l.shadow_enabled = false
		root.add_child(l)
		l.set_meta("emer", lights[pw].size() % 7 == 0)
		lights[pw].append(l)
		if r.ceil_h != null:
			var lamp := Models.pendant_lamp(0.25)
			lamp.position = Vector3(s.x, lvl + float(r.ceil_h), s.y)
			root.add_child(lamp)
			var bulb: MeshInstance3D = lamp.get_child(lamp.get_child_count() - 1)
			l.set_meta("bulb", bulb)
			l.position.y = lvl + float(r.ceil_h) - 0.5


func _apply_lights() -> void:
	for pw in lights:
		var on: bool = pw == "start" or pw == "save" or Game.power.get(pw, false)
		for l in lights[pw]:
			if l.has_meta("bulb"):
				var emer: bool = l.get_meta("emer", false)
				if on or pw == "save":
					var bc := ({"new": Color(0.85, 0.92, 1.0), "b1": Color(0.86, 0.95, 0.78)}.get(str(l.get_meta("zone", "")), Color(1.0, 0.62, 0.3)) as Color) if l.has_meta("sconce") else Color(1.0, 0.85, 0.65)
					l.get_meta("bulb").material_override = Models.emissive(bc, 0.55 if l.has_meta("sconce") else 1.6)
				elif emer:
					l.get_meta("bulb").material_override = Models.emissive(Color(0.85, 0.48, 0.12), 0.8)
				else:
					l.get_meta("bulb").material_override = Models.mat(Color(0.12, 0.11, 0.1), 0.0, 0.4)
			l.shadow_enabled = true
			if pw == "save":
				l.light_color = Color(1.0, 0.93, 0.8)
				l.light_energy = 0.9
			elif on:
				l.light_color = {"new": Color(0.82, 0.9, 1.0), "b1": Color(0.86, 0.95, 0.78)}.get(str(l.get_meta("zone", "")), Color(1.0, 0.8, 0.58))
				l.light_energy = (0.6 if pw == "start" else 1.0) * ((0.6 if str(l.get_meta("zone", "")) != "" else 0.75) if l.has_meta("sconce") else 1.0)
				emergency.erase(l)
			else:
				if l.get_meta("emer", false):
					l.light_color = Color(0.85, 0.48, 0.12)
					l.light_energy = 0.18
					if not emergency.has(l):
						emergency.append(l)
				else:
					l.light_color = Color(0.45, 0.5, 0.62)
					l.light_energy = 0.0 if l.has_meta("sconce") else 0.2


## 附近已有写着这个名字的大标牌时，门上就不再挂小门牌（避免同一出口两块牌子）
func _sign_near(p: Vector3, fk: String, nm: String) -> bool:
	for sg in data.get("signs", []):
		if sg.floor == fk and nm in str(sg.text) and Vector2(float(sg.x) - p.x, float(sg.y) - p.z).length() < 4.0:
			return true
	return false


## 这个点是否落在某扇门（含卷帘）门口的净空区里
func _blocks_door(p: Vector3, fk: String) -> bool:
	for door in doors.values():
		if door.floor_key != fk or door.dtype == "window":
			continue
		var rel: Vector3 = p - door.global_position
		var a: float = absf(rel.dot(door.along))
		var n: float = absf(rel.dot(door.normal))
		if a < door.w / 2.0 + 0.25 and n < 1.3:
			return true
	return false


## 有没有门离这个点很近（壁灯、挂画避开门洞）
func _near_door(p: Vector3, fk: String, r: float) -> bool:
	for door in doors.values():
		if door.floor_key != fk:
			continue
		var dp: Vector3 = door.global_position
		if Vector2(dp.x - p.x, dp.z - p.z).length() < r + door.w / 2.0:
			return true
	return false


func _near_sign(p: Vector3, fk: String) -> bool:
	for dc in data.get("decor", []):
		if dc.kind == "tall_window" and dc.floor == fk and Vector2(float(dc.x) - p.x, float(dc.y) - p.z).length() < 1.2:
			return true
	for sg in data.get("signs", []):
		if sg.floor == fk and Vector2(float(sg.x) - p.x, float(sg.y) - p.z).length() < 0.6 + 0.09 * str(sg.text).length():
			return true
	return false


## 墙上这一点后面是实墙吗（不是门洞 / 打通的开口）
func _wall_behind(wp: Vector3, dir: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(wp + dir * 0.6, wp - dir * 0.25, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return not hit.is_empty()


func _place_sconces() -> void:
	for rq in sconce_req:
		var root: Node3D = rq[0]
		var wp: Vector3 = rq[1]
		var dir: Vector3 = rq[2]
		var pw: String = rq[3]
		var fk: String = floor_for_z(wp.y - 1.0)
		var u := Vector3(1, 0, 0) if rq[6] else Vector3(0, 0, 1)
		var ok := false
		for off in [0.0, 1.2, -1.2, 2.4, -2.4]:
			var p: Vector3 = wp + u * off
			var a: float = p.x if rq[6] else p.z
			if a < rq[7] or a > rq[8]:
				continue
			if _near_door(p, fk, 0.8) or _near_sign(p, fk) or not _wall_behind(p, dir):
				continue
			wp = p
			ok = true
			break
		if not ok:
			continue
		var lan := Models.wall_lantern()
		lan.position = wp
		lan.rotation.y = atan2(-dir.x, -dir.z)
		root.add_child(lan)
		var l := OmniLight3D.new()
		l.position = wp + dir * 0.4 + Vector3(0, -0.12, 0)
		l.omni_range = rq[4]
		l.omni_attenuation = 2.4
		l.set_meta("bulb", lan.get_child(2))
		l.set_meta("sconce", true)
		l.set_meta("zone", rq[9])
		l.set_meta("emer", lights[pw].size() % 7 == 0)
		root.add_child(l)
		lights[pw].append(l)
	sconce_req.clear()
	_apply_lights()


func _on_power(which: String) -> void:
	_apply_lights()
	for pdm in power_dim:
		if pdm[0] == which:
			pdm[1].light_energy = pdm[2]
	for pl in power_lights:
		if pl[0] == which:
			if pl[2] > 0.0:
				var lamp: Light3D = pl[1]
				get_tree().create_timer(pl[2]).timeout.connect(func(): lamp.visible = true)
			else:
				pl[1].visible = true
	for dd in doors.values():
		if dd.cfg.get("opens_on", "") == which:
			dd.open()
	for an in appear_nodes:
		if an[2] == which:
			an[0].visible = an[3]
			if an[1]:
				an[1].collision_layer = an[4] if an[3] else 0
				Game.nav_dirty = true


func _process(delta: float) -> void:
	_t += delta
	if Game.power.west and not Game.flags.get("corridor_fell", false) and Game.player:
		var cp: Vector3 = Game.player.global_position
		if cp.y > 3.0 and cp.x > -30.6 and cp.x < -9.0:      # 走出鸟类馆，到了栈道上
			Game.flags["corridor_fell"] = true
			Game.msg("楼下轰的一声。标本长廊那头扬起一片灰。")
	if Game.lift_here and not lift_opened and doors.has("d_exit_lift"):   # 货梯到了：门升起，轿厢里亮灯
		lift_opened = true
		doors["d_exit_lift"].open()
		var cab := OmniLight3D.new()
		cab.light_color = Color(1.0, 0.95, 0.85)
		cab.light_energy = 3.0
		cab.omni_range = 6.0
		cab.position = doors["d_exit_lift"].global_position + Vector3(0, 2.3, 1.4)
		add_child(cab)
		Game.msg("货梯到了，门升了起来。")
	var k := 0
	for l in emergency:
		k += 1
		l.light_energy = 0.16 + 0.04 * sin(_t * 5.0 + k * 1.7) + (0.08 if fmod(_t * 2.0 + k, 7.0) < 0.12 else 0.0)
	for sw in swayers:
		sw[0].rotation.x = 0.04 * sin(_t * 0.9 + sw[1])
		sw[0].rotation.z = 0.025 * sin(_t * 0.6 + sw[1] * 1.3)


# ------------------------------------------------------------------ 道具盒子 / 楼梯
func _build_box(b: Dictionary) -> void:
	var z0: float = b.z[0]
	var z1: float = b.z[1]
	var size := Vector3(b.s[0], z1 - z0, b.s[1])
	var pos := Vector3(b.c[0], (z0 + z1) / 2.0, b.c[1])
	var root: Node3D = floor_roots[b.get("floor", floor_for_z(z1 - 0.05))]
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = pos
	mi.rotation.y = deg_to_rad(float(b.yaw))
	if float(b.alpha) < 1.0:
		var sm := StandardMaterial3D.new()
		sm.albedo_color = Color(b.color)
		sm.albedo_color.a = 0.85
		sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		sm.roughness = 0.05
		sm.metallic = 0.4
		sm.metallic_specular = 0.9
		if b.group == "sound":   # 积水：没灯也能看出水面
			sm.emission_enabled = true
			sm.emission = Color(0.04, 0.1, 0.13)
		mi.material_override = sm
	else:
		var big: bool = max(size.x, max(size.y, size.z)) >= 1.5 and min(size.x, size.z) >= 0.15
		mi.material_override = arch(Color(b.color)) if (b.group == "stairs" or (big and b.group != "plain")) else gmat(Color(b.color))
	root.add_child(mi)
	if b.group == "invis":
		mi.visible = false
	if "跳下缓冲" in str(b.name):
		# 破损护栏下面堆着的货箱（碰撞仍是整块 2×2×2）
		mi.visible = false
		var k := 0
		for ix in 2:
			for iz in 2:
				for iy in 2:
					var c := Kit.model(Kit.S + "box-large.glb", Vector3(4.0, 4.0, 2.0), 0.3)
					c.position = pos + Vector3(-0.5 + ix, -1.0 + iy, -0.5 + iz)
					c.rotation_degrees.y = [0.0, 4.0, -3.0, 6.0, -5.0, 2.0, 7.0, -2.0][k]
					root.add_child(c)
					k += 1
	if b.group == "rail" and size.y >= 0.5:
		mi.visible = false
		var rm := Models.mat(Color(0.32, 0.2, 0.12), 0.3, 0.5)
		var rn := Node3D.new()
		rn.position = pos
		rn.rotation.y = mi.rotation.y
		root.add_child(rn)
		for hy in [size.y / 2.0 - 0.03, 0.0]:
			Models.box(rn, Vector3(size.x, 0.05 if hy > 0.0 else 0.03, 0.05 if hy > 0.0 else 0.03), Vector3(0, hy, 0), rm)
		var np := maxi(1, int(round(size.x / 1.0)))
		for k in np + 1:
			Models.box(rn, Vector3(0.04, size.y, 0.04), Vector3(-size.x / 2.0 + k * size.x / np, 0, 0), rm)
	if b.group == "trigger":
		mi.add_to_group("debug_vis")
		mi.visible = false
	if b.collide:
		var sb := StaticBody3D.new()
		sb.collision_layer = 1
		sb.collision_mask = 0
		var cs := CollisionShape3D.new()
		var s := BoxShape3D.new()
		s.size = size
		cs.shape = s
		sb.add_child(cs)
		sb.position = pos
		sb.rotation.y = mi.rotation.y
		root.add_child(sb)
	if b.name != "":
		var l := Label3D.new()
		l.font = font
		l.text = b.name
		l.font_size = 36
		l.outline_size = 10
		l.pixel_size = 0.0035
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.position = Vector3(pos.x, z1 + 0.35, pos.z)
		l.visibility_range_end = 7.0
		l.visibility_range_end_margin = 1.0
		l.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		l.modulate = Color(0.85, 0.9, 1.0)
		l.add_to_group("debug_vis")
		l.visible = false
		root.add_child(l)


func _build_ramp(r: Dictionary) -> void:
	# 楼梯：沿 axis（x 或 y）从 a 端（高 za）到 b 端（高 zb）；x0~x1 是横向范围。碰撞是斜面，踏步只做视觉。
	var c0: float = r.x0
	var c1: float = r.x1
	var a: float = r.a
	var b: float = r.b
	var za: float = r.za
	var zb: float = r.zb
	# 高端略高于平台、低端略低于地面：避免坡顶与平台边缘共面，角色胶囊会被边缘当成墙卡住
	if za > zb:
		za += 0.03
		zb -= 0.03
	else:
		za -= 0.03
		zb += 0.03
	var along_x: bool = r.get("axis", "y") == "x"
	var u := Vector3(1, 0, 0) if along_x else Vector3(0, 0, 1)
	var v := Vector3(0, 0, 1) if along_x else Vector3(1, 0, 0)
	var w := c1 - c0
	var run := absf(b - a)
	var rise := zb - za
	var root: Node3D = floor_roots[floor_for_z(min(za, zb) + 0.05)]
	var zaxis := (u * (b - a) + Vector3.UP * rise).normalized()
	var xaxis := v
	var yaxis := zaxis.cross(xaxis)
	if yaxis.y < 0:
		yaxis = -yaxis
		xaxis = -xaxis
	var hyp := sqrt(run * run + rise * rise)
	var mid := v * ((c0 + c1) / 2.0) + u * ((a + b) / 2.0) + Vector3.UP * ((za + zb) / 2.0)
	var sb := StaticBody3D.new()
	sb.collision_layer = 1
	sb.collision_mask = 0
	var cs := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = Vector3(w, 0.2, hyp + 0.06)
	cs.shape = s
	sb.transform = Transform3D(Basis(xaxis, yaxis, zaxis), mid - yaxis * 0.1)
	sb.add_child(cs)
	root.add_child(sb)
	var n := maxi(2, int(round(absf(rise) / 0.18)))
	var m := arch(Color("4a4a4f"))
	for i in n:
		var s0 := a + (b - a) * i / n
		var s1 := a + (b - a) * (i + 1) / n
		var h0 := za + rise * i / n
		var h1 := za + rise * (i + 1) / n
		var top: float = max(h0, h1)
		var bot: float = min(h0, h1) - 0.12
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		var tl := absf(s1 - s0)
		bm.size = Vector3(tl, top - bot, w) if along_x else Vector3(w, top - bot, tl)
		mi.mesh = bm
		mi.position = v * ((c0 + c1) / 2.0) + u * ((s0 + s1) / 2.0) + Vector3.UP * ((top + bot) / 2.0)
		mi.material_override = m
		root.add_child(mi)
	if absf(rise) < 1.0:
		return
	for e in r.get("guard", []):
		var gb := StaticBody3D.new()
		gb.collision_layer = 1
		gb.collision_mask = 0
		var gcs := CollisionShape3D.new()
		var gbs := BoxShape3D.new()
		# 挡板是斜放的，两端各缩 0.6 m：否则低端的上沿会探出坡脚，挡住上楼的人
		gbs.size = Vector3(0.06, 1.0, maxf(0.5, hyp - 1.2))
		gcs.shape = gbs
		gb.add_child(gcs)
		gb.transform = Transform3D(Basis(xaxis, yaxis, zaxis), v * e + u * ((a + b) / 2.0) + Vector3.UP * ((za + zb) / 2.0 + 0.55))
		root.add_child(gb)
	var under := MeshInstance3D.new()
	var ub := BoxMesh.new()
	ub.size = Vector3(w, 0.22, hyp)
	under.mesh = ub
	under.material_override = m
	under.transform = Transform3D(Basis(xaxis, yaxis, zaxis), mid - yaxis * 0.3)
	root.add_child(under)
	var rail_m := Models.mat(Color(0.22, 0.14, 0.08), 0.2, 0.5)
	var post_m := Models.mat(Color(0.18, 0.18, 0.19), 0.6, 0.4)
	for e in [c0 + 0.06, c1 - 0.06]:
		var bar := MeshInstance3D.new()
		var bb := BoxMesh.new()
		bb.size = Vector3(0.05, 0.05, hyp)
		bar.mesh = bb
		bar.material_override = rail_m
		var c: Vector3 = v * e + u * ((a + b) / 2.0) + Vector3.UP * ((za + zb) / 2.0 + 0.9)
		bar.transform = Transform3D(Basis(xaxis, yaxis, zaxis), c)
		root.add_child(bar)
		for k in 4:
			var t := (k + 0.5) / 4.0
			var ps := MeshInstance3D.new()
			var pm := BoxMesh.new()
			pm.size = Vector3(0.03, 0.9, 0.03)
			ps.mesh = pm
			ps.material_override = post_m
			ps.position = v * e + u * (a + (b - a) * t) + Vector3.UP * (za + rise * t + 0.45)
			root.add_child(ps)


func _build_door(d: Dictionary) -> void:
	var lvl := float(levels[d.floor]) + float(d.get("dz", 0.0))
	var root: Node3D = floor_roots[d.floor]
	if d.type == "drop":
		var l := Label3D.new()
		l.font = font
		l.text = "破损护栏 · 单向跳下"
		l.add_to_group("debug_vis")
		l.visible = false
		l.font_size = 40
		l.outline_size = 10
		l.pixel_size = 0.0035
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.position = Vector3(d.x, lvl + 1.4, d.y - 0.4)
		l.visibility_range_end = 4.0
		l.modulate = Color(1, 0.6, 0.5)
		root.add_child(l)
		return
	if d.type == "ladder":
		return
	var door := Door.new()
	root.add_child(door)
	door.setup(d, lvl, self)
	doors[d.id] = door


func _build_enemies() -> void:
	# 人体假人占位（参考视频里的默认人偶）：丧尸暗红、钙化者灰白戴硬壳、标本师黑色放大 1.45 倍。
	# 说明文字只在 F3 设计标注层显示。
	var colors := {"zombie": Color(0.5, 0.55, 0.46), "calcified": Color(0.62, 0.6, 0.56), "stalker": Color(0.07, 0.07, 0.08)}
	var names := {"zombie": "丧尸", "calcified": "钙化者", "stalker": "标本师（追猎者）"}
	var pose_map := {"stand": "lurch", "sit": "sit", "down": "down", "crouch": "crouch"}
	for e in data.enemies:
		var lvl := float(levels[e.floor]) + float(e.get("dz", 0.0))
		var n := Node3D.new()
		n.position = Vector3(e.x, lvl, e.y)
		n.set_script(load("res://scripts/enemy_dummy.gd"))
		var desc := {"stand": "它摇晃着站在那里，还没注意到我。最好绕开。", "sit": "靠墙坐着，一动不动。说不准还会不会起来。",
			"down": "倒在地上的尸体。", "crouch": "它蹲在地上啃着什么，没有抬头。"}
		n.set("text", "全身覆着一层灰白的硬壳，像雕像。可胸口还在起伏。" if e.type == "calcified" else desc.get(e.pose, ""))
		var ib := StaticBody3D.new()
		var solid: bool = e.type != "stalker" and e.pose in ["stand", "crouch"]   # 站着、蹲着的占位挡路
		ib.collision_layer = 6 if solid else 4
		ib.collision_mask = 0
		ib.set_meta("interact", n)
		var ics := CollisionShape3D.new()
		var cap := CapsuleShape3D.new()
		cap.radius = 0.28
		cap.height = 1.0 if e.pose in ["down", "sit", "crouch"] else 1.8
		ics.shape = cap
		ics.position.y = cap.height / 2.0
		ib.add_child(ics)
		n.add_child(ib)
		if e.type == "stalker":
			ib.collision_layer = 0
		n.rotation_degrees.y = float(e.get("yaw", (int(e.x * 37.0) % 360)))
		floor_roots[e.floor].add_child(n)
		var scale := 1.45 if e.type == "stalker" else 1.0
		var pose: String = pose_map.get(e.pose, "stand")
		if e.type != "zombie":
			pose = "stand"
		n.add_child(Mannequin.create(colors[e.type], pose, scale))
		if e.type == "calcified":
			# 头部罩着一层钙化硬壳
			# 文档：钙化者头上罩着一块方形硬壳
			var shell: StandardMaterial3D = Models.mat(Color(0.62, 0.62, 0.6), 0.0, 0.95)
			shell.emission_enabled = true
			shell.emission = Color(0.3, 0.32, 0.34)
			shell.emission_energy_multiplier = 0.5
			var mq: Node3D = n.get_child(n.get_child_count() - 1)
			var skl := mq.find_children("*", "Skeleton3D", true, false)
			if skl.size() > 0:
				var ba := BoneAttachment3D.new()
				ba.bone_name = "head"
				skl[0].add_child(ba)
				Models.box(ba, Vector3(0.23, 0.25, 0.24), Vector3(0.0, 0.08, 0.02), shell, Vector3(4, 10, 3))
				for kk in 5:
					Models.box(ba, Vector3(0.09, 0.08, 0.09), Vector3(0.1 * cos(kk * 1.3), -0.04 + 0.05 * kk, 0.1 * sin(kk * 1.3)), shell, Vector3(kk * 30.0, kk * 50.0, 10))
		var l := Label3D.new()
		l.font = font
		var note: String = e.get("note", "")
		l.text = "%s · %s%s" % [names[e.type], e.pose, ("\n" + note) if note != "" else ""]
		l.font_size = 32
		l.outline_size = 6
		l.pixel_size = 0.003
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.position.y = 2.2 * scale
		l.modulate = Color(1, 0.6, 0.6)
		l.add_to_group("debug_vis")
		l.visible = false
		n.add_child(l)
		if e.get("until2", "") != "":
			appear_nodes.append([n, ib, e.until2, false, 0])
		if e.get("until", "") != "":   # 这一路通电后就不在原地了
			appear_nodes.append([n, ib, e.until, false, 0])
		if e.get("appear", "") != "":
			n.visible = false
			appear_nodes.append([n, ib if e.type != "stalker" else null, e.appear, true, 6 if solid else 4])
			ib.collision_layer = 0
			if e.type == "stalker":
				stalker = n


# ------------------------------------------------------------------ 房间查询（HUD 用）
func room_at(p: Vector3, fk: String) -> String:
	var best := ""
	for pass_inner in [true, false]:
		for r in rooms:
			if r.floor != fk or r.inner != pass_inner:
				continue
			if _inside(r.shape, Vector2(p.x, p.z)):
				if r.name != "":
					return r.name
				if best == "":
					best = "通道"
	return best


func _inside(sh: Dictionary, q: Vector2) -> bool:
	match sh.type:
		"rect":
			return q.x >= sh.x0 and q.x <= sh.x1 and q.y >= sh.y0 and q.y <= sh.y1
		"circle", "ring":
			return q.distance_to(Vector2(sh.cx, sh.cy)) <= float(sh.get("r", sh.get("r1", 0.0)))
		"poly":
			var pts := PackedVector2Array()
			for p in sh.pts:
				pts.append(Vector2(p[0], p[1]))
			return Geometry2D.is_point_in_polygon(q, pts)
	return false
