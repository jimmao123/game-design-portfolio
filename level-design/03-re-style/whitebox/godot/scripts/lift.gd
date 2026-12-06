extends Node3D
class_name Lift
## 作品升降机：修复室（2F）↔ 收货间（B1），东翼供电后可用。
## 轿厢到哪层，哪层的门才开；乘客随轿厢一起移动。

var cfg: Dictionary
var builder
var cab: StaticBody3D
var console
var current := "2F"
var target_floor := ""
var moving := false
var doors := {}   # 楼层 -> Door


func setup(c: Dictionary, b) -> void:
	cfg = c
	builder = b
	name = "Lift"
	current = c.start
	cab = StaticBody3D.new()
	cab.collision_layer = 1
	cab.collision_mask = 0
	var size := Vector3(c.x1 - c.x0, 0.2, c.y1 - c.y0)
	var cs := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = size
	cs.shape = s
	cs.position.y = -0.1
	cab.add_child(cs)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position.y = -0.1
	mi.material_override = builder.gmat(Color("f2c200"), true)
	cab.add_child(mi)
	cab.position = Vector3((c.x0 + c.x1) / 2.0, _y(current), (c.y0 + c.y1) / 2.0)
	add_child(cab)
	console = Interactable.new()
	cab.add_child(console)
	console.setup({"id": "lift_console", "kind": "lift_console", "x": 0.0, "y": 0.0, "name": "升降机按钮"}, 0.0, b)
	console.position = Vector3(0.0, 0.0, -(c.y1 - c.y0) / 2.0 + 0.25)
	console.scale = Vector3(1.0, 1.25, 1.0)   # 按钮面板到胸口高度，平视就能对准
	console.target = self
	Game.power_changed.connect(func(_w): _update_doors())


func _y(f: String) -> float:
	return float(builder.levels[f]) + float(cfg.get("dz", {}).get(f, 0.0)) + 0.02


func register_door(d) -> void:
	doors[d.floor_key] = d
	d.lift = self
	_update_doors()


func powered() -> bool:
	return Game.power[cfg.power]


func _update_doors() -> void:
	for f in doors:
		var d = doors[f]
		d.set_lift_open(powered() and not moving and current == f)
		d._refresh_labels()


func label_text(_d) -> String:
	if not powered():
		return "断电"
	return ""


func prompt_for(d) -> String:
	if moving:
		return ""
	if not powered():
		return "E:调查 · 货梯卷帘"
	if current != d.floor_key:
		return "E:呼叫 · 货梯"
	return ""


func prompt_console() -> String:
	if moving:
		return ""
	if not powered():
		return "E:按下"
	return "E:下降 · 地下收货间" if _other(current) == "B1" else "E:上升 · 二层修复室"


func _other(f: String) -> String:
	var l: Array = cfg.levels
	return l[1] if f == l[0] else l[0]


func call_from_door(d) -> void:
	if not powered():
		Game.msg("货梯卷帘。接的是东翼线路，没电。")
	elif moving:
		pass
	elif d.floor_key == "2F" and not Game.flags.get("lift_unlocked", false):
		Game.msg("呼叫灯不亮。牌子上写着：轿厢停在地下收货间，由收货间开锁。")
	elif current == d.floor_key:
		Game.msg("货梯就停在这一层，站上去按立柱上的按钮。")
	elif current != d.floor_key:
		Game.msg("井道里传来缆绳的声音。")
		go_to(d.floor_key)


func ride() -> void:
	if not powered():
		Game.msg("按钮没有反应。")
		return
	if moving:
		return
	var pl = Game.player
	if pl:
		var lp: Vector3 = pl.global_position - cab.global_position
		if absf(lp.x) > (cfg.x1 - cfg.x0) / 2.0 + 0.05 or absf(lp.z) > (cfg.y1 - cfg.y0) / 2.0 + 0.05:
			Game.msg("得先站到升降台上。")
			return
	Game.msg("升降台嗡地一声，开始移动。")
	Game.flags["lift_unlocked"] = true
	go_to(_other(current))


func go_to(f: String) -> void:
	target_floor = f
	moving = true
	_update_doors()


func _physics_process(delta: float) -> void:
	if not moving:
		return
	var ty := _y(target_floor)
	var y := cab.position.y
	var ny := move_toward(y, ty, float(cfg.speed) * delta)
	var dy := ny - y
	var p = Game.player
	if p:
		var pp: Vector3 = p.global_position
		if pp.x > cfg.x0 - 0.1 and pp.x < cfg.x1 + 0.1 and pp.z > cfg.y0 - 0.1 and pp.z < cfg.y1 + 0.1 \
				and pp.y > y - 0.6 and pp.y < y + 1.2:
			p.global_position.y += dy
			p.velocity.y = 0.0
	cab.position.y = ny
	if is_equal_approx(ny, ty):
		moving = false
		current = target_floor
		Game.nav_dirty = true
		_update_doors()
		pass
