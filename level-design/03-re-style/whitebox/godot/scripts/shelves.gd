extends Node3D
class_name Shelves
## 移动密集架。
## archive：档案室 6 排密集架，同一时间只开一条过道，每摇一次曲柄换一条（发声）；金卡在第 4 列过道。
## storage：藏品库房一排密集架把库房隔开，摇一次南端一节滑开，露出燃料。

var cfg: Dictionary
var mode := ""
var lvl := 0.0
var units: Array = []
var open_aisle := 0
var moved := false
var busy := false
var builder
var aisle_light: OmniLight3D


func setup(m: String, c: Dictionary, level: float, b) -> void:
	mode = m
	cfg = c
	lvl = level
	builder = b
	name = "Shelves_" + m
	if mode == "archive":
		open_aisle = int(c.open_aisle)
		for i in int(c.count):
			var u := _unit(Vector3(c.x1 - c.x0, c.height, c.depth))
			units.append(u)
			# 架子朝东（走道一侧）的端板上写架号
			var t := Label3D.new()
			t.font = b.font
			t.text = "%d" % (i + 1)
			t.font_size = 60
			t.pixel_size = 0.004
			t.outline_size = 0
			t.modulate = Color(0.9, 0.85, 0.7)
			t.double_sided = false
			t.rotation_degrees.y = 90.0
			t.position = Vector3((c.x1 - c.x0) / 2.0 + 0.02, 0.5, 0)
			u.add_child(t)
		for rx in [0.25, 0.75]:   # 地面轨道
			var rail := Models.box(self, Vector3(0.1, 0.02, c.count * c.depth + c.aisle), Vector3(lerpf(c.x0, c.x1, rx), lvl + 0.01, c.y_north + (c.count * c.depth + c.aisle) / 2.0), Models.mat(Color(0.35, 0.35, 0.36), 0.8, 0.35))
			rail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# 开着的那条过道顶上亮一盏灯：摇完一眼看到哪条开了
		aisle_light = OmniLight3D.new()
		aisle_light.light_color = Color(1.0, 0.8, 0.5)
		aisle_light.light_energy = 1.6
		aisle_light.omni_range = 3.2
		add_child(aisle_light)
		aisle_light.position = Vector3(c.x1 - 1.2, lvl + 2.3, aisle_center_y(open_aisle))
		_layout(false)
	else:
		var n := int(round((c.y1 - c.y0) / c.unit))
		for i in n:
			var u := _unit(Vector3(c.x1 - c.x0, c.height, c.unit - 0.04))
			u.position = Vector3((c.x0 + c.x1) / 2.0, lvl + c.height / 2.0, c.y0 + c.unit * (i + 0.5))
			units.append(u)


func _unit(size: Vector3) -> StaticBody3D:
	var sb := StaticBody3D.new()
	sb.collision_layer = 2
	sb.collision_mask = 0
	var cs := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = size
	cs.shape = s
	sb.add_child(cs)
	var vis := Furniture.shelf_unit(size)
	vis.position = Vector3(0, -size.y / 2.0, 0)
	sb.add_child(vis)
	add_child(sb)
	return sb


func unit_center_y(i: int, a: int) -> float:
	var y_top: float = cfg.y_north + i * cfg.depth + (cfg.aisle if i >= a else 0.0)
	return y_top + cfg.depth / 2.0


func aisle_center_y(a: int) -> float:
	return cfg.y_north + a * cfg.depth + cfg.aisle / 2.0


func aisle_text() -> String:
	if open_aisle == 0:
		return "（现在开着：最里面）"
	if open_aisle == int(cfg.count):
		return "（现在开着：最外面）"
	return "（现在开着：%d–%d 号之间）" % [open_aisle, open_aisle + 1]


func _layout(animate: bool) -> void:
	var x: float = (cfg.x0 + cfg.x1) / 2.0
	for i in units.size():
		var p := Vector3(x, lvl + cfg.height / 2.0, unit_center_y(i, open_aisle))
		if animate:
			create_tween().tween_property(units[i], "position", p, 1.2)
		else:
			units[i].position = p


func crank(p) -> void:
	if not Game.has_item("曲柄"):
		Game.msg("曲柄的插口是空的。")
		return
	if busy:
		Game.msg("架子还在挪。")
		return
	if mode == "archive":
		var pp: Vector3 = p.global_position
		var total: float = cfg.count * cfg.depth + cfg.aisle
		if pp.x < cfg.safe_x and pp.z > cfg.y_north - 0.2 and pp.z < cfg.y_north + total + 0.2:
			Game.msg("先从架子中间出来。")
			return
		open_aisle = (open_aisle + 1) % (int(cfg.count) + 1)
		_layout(true)
		create_tween().tween_property(aisle_light, "position:z", aisle_center_y(open_aisle), 1.2)
		Game.nav_dirty = true
		busy = true
		get_tree().create_timer(1.3).timeout.connect(func(): busy = false)
		Game.noise("archive_crank")
		Game.flags["archive_cranks"] = Game.flags.get("archive_cranks", 0) + 1
		var where := "1 号架和里墙之间" if open_aisle == 0 else ("%d 号架外侧" % int(cfg.count) if open_aisle == int(cfg.count) else "%d 号和 %d 号架之间" % [open_aisle, open_aisle + 1])
		Game.msg("密集架隆隆地挪动，%s的过道打开了。" % where)
	else:
		if moved:
			return
		moved = true
		Game.nav_dirty = true
		var u: StaticBody3D = units[int(cfg.move_unit)]
		var gap := OmniLight3D.new()
		gap.light_color = Color(1.0, 0.8, 0.5)
		gap.light_energy = 1.4
		gap.omni_range = 3.0
		gap.position = Vector3(u.position.x, lvl + 2.3, u.position.z)
		add_child(gap)
		create_tween().tween_property(u, "position:x", u.position.x + cfg.slide, 1.5)
		Game.noise("storage_crank")
		Game.msg("左手尽头那节架子隆隆地滑了出来，它原来的位置露出一条通道。")
