extends Control
## 玩家地图（M 键）：读到导览图 / 员工通道图 / 地下示意图后画出对应楼层的房间轮廓；
## 走过的房间填色，看到过的锁按颜色标，没读到图的楼层只画走过的房间。PgUp / PgDn 换层。

const FL := ["B1", "1F", "2F"]
const COL := {"green": Color(0.2, 0.85, 0.35), "blue": Color(0.3, 0.55, 1.0), "gold": Color(1.0, 0.78, 0.2), "staff": Color(0.95, 0.9, 0.6),
	"crow": Color(0.62, 0.36, 0.14), "power": Color(1.0, 0.55, 0.1), "crank": Color(0.7, 0.7, 0.7), "oneway": Color(0.85, 0.3, 0.3), "crouch": Color(0.3, 0.85, 0.85)}
var hud
var floor_key := "1F"


func _input(e: InputEvent) -> void:
	if not visible:
		return
	var i := FL.find(floor_key)
	if e.is_action_pressed("floor_up") and i < 2:
		floor_key = FL[i + 1]
		queue_redraw()
	elif e.is_action_pressed("floor_down") and i > 0:
		floor_key = FL[i - 1]
		queue_redraw()


func _known() -> bool:
	if floor_key == "B1":
		return Game.flags.get("read_b1_map", false)
	return Game.flags.get("read_guide_map", false) or Game.flags.get("read_west_map", false) or (Game.flags.get("read_east_map", false) and floor_key == "2F")


## 导览图只画对游客开放的展厅；员工区要员工通道图（西翼）才有
func _room_known(r: Dictionary) -> bool:
	if floor_key == "B1":
		return Game.flags.get("read_b1_map", false)
	if Game.flags.get("read_guide_map", false) and r.zone in ["old", "new", "stair", "void"] and not str(r.name) in ["储藏间", "剥制工作室"]:
		return true
	if Game.flags.get("read_east_map", false) and floor_key == "2F" and float(r.shape.get("x0", r.shape.pts[0][0] if r.shape.has("pts") else 0.0)) > 10.0:
		return true
	return Game.flags.get("read_west_map", false) and float(r.shape.get("x1", r.shape.get("cx", 99.0))) < -9.0


func _pt(x: float, y: float) -> Vector2:
	var s := minf(size.x / 100.0, size.y / 52.0)
	return Vector2(size.x / 2.0 + (x - 1.5) * s, size.y / 2.0 + (y - 4.0) * s)


func _outline(sh: Dictionary) -> PackedVector2Array:
	var o := PackedVector2Array()
	match sh.type:
		"rect":
			for c in [[sh.x0, sh.y0], [sh.x1, sh.y0], [sh.x1, sh.y1], [sh.x0, sh.y1]]:
				o.append(_pt(c[0], c[1]))
		"poly":
			for c in sh.pts:
				o.append(_pt(c[0], c[1]))
		_:
			var r: float = sh.get("r", sh.get("r1", 0.0))
			for k in 40:
				o.append(_pt(sh.cx + cos(TAU * k / 40.0) * r, sh.cy + sin(TAU * k / 40.0) * r))
	return o


## 这间房里还有没拿的东西 / 没合的闸 / 没开的箱子
func _left_in(r: Dictionary) -> bool:
	for it in Game.level.items.values():
		if it.kind == "clue" and it.cfg.get("floor", "") == floor_key and not Game.flags.get("read_" + it.id, false) \
				and Game.level._inside(r.shape, Vector2(it.global_position.x, it.global_position.z)):
			return true
		if it.cfg.get("floor", "") != floor_key or it.done:
			continue
		if not it.kind in ["pickup", "showcase", "safe", "power", "generator"]:
			continue
		if it.kind == "power" and Game.power.get(it.cfg.power, false) or it.kind == "generator" and Game.power.b1:
			continue
		if Game.level._inside(r.shape, Vector2(it.global_position.x, it.global_position.z)):
			return true
	return false


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.03, 0.03, 0.035, 0.94))
	var f: Font = Game.level.font
	var known := _known()
	var title := {"B1": "地下", "1F": "一层", "2F": "二层"}[floor_key] as String
	draw_string(f, Vector2(40, 46), "地图 · " + title + ("" if known else "（还没找到这一层的图，只有走过的地方）"), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(0.85, 0.82, 0.74))
	var named := {}
	var biggest := {}   # 同名房间里最大的那一间写名字
	for r in Game.level.rooms:
		if r.floor == floor_key and r.name != "":
			var bb := Rect2()
			for v in _outline(r.shape):
				bb = Rect2(v, Vector2.ZERO) if bb == Rect2() else bb.expand(v)
			if not biggest.has(r.name) or bb.get_area() > biggest[r.name][0]:
				biggest[r.name] = [bb.get_area(), r.key]
	for r in Game.level.rooms:
		if r.floor != floor_key:
			continue
		var been: bool = hud.walked.has(r.floor + r.key)
		if not been and not _room_known(r):
			continue
		var o := _outline(r.shape)
		if been and r.zone != "void":
			var left := _left_in(r)
			draw_colored_polygon(o, Color(0.42, 0.14, 0.11, 0.8) if left else Color(0.13, 0.27, 0.29, 0.8))
		var line := o.duplicate()
		line.append(o[0])
		draw_polyline(line, Color(0.75, 0.7, 0.6) if been else Color(0.4, 0.39, 0.37), 1.6)
		if r.name != "" and (not r.inner or r.name == "下B1") and r.name != "通道" and not named.has(r.name) and biggest[r.name][1] == r.key:
			named[r.name] = true
			var c := Vector2.ZERO
			for v in o:
				c += v / o.size()
			var nm: String = str(r.name).replace("2F ", "二层").replace("下B1", "地下楼梯").replace("上1F", "上一层")
			if "（" in nm:
				nm = nm.substr(0, nm.find("（"))
			draw_string(f, c + Vector2(-nm.length() * 6.5, 5 - (58 if nm == "圆厅" else 0)), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.9, 0.87, 0.8) if been else Color(0.6, 0.58, 0.55))
	for door in Game.level.doors.values():
		if door.floor_key != floor_key or door.dtype == "window" or not hud.seen_doors.has(door.id):
			continue
		var p := door.global_position as Vector3
		var h: Vector3 = door.along * maxf(door.w / 2.0, 0.5)
		var col: Color = Color(0.34, 0.34, 0.34, 0.9) if door.is_open or door.dtype == "plain" else COL.get(door.dtype, Color.WHITE)
		draw_line(_pt(p.x - h.x, p.z - h.z), _pt(p.x + h.x, p.z + h.z), col, 5.0)
	if Game.player and Game.player.floor_name() == floor_key:
		var pp: Vector3 = Game.player.global_position
		var c2 := _pt(pp.x, pp.z)
		var fw := Vector2(-sin(Game.player.yaw), -cos(Game.player.yaw))
		draw_colored_polygon(PackedVector2Array([c2 + fw * 10, c2 + fw.orthogonal() * 5 - fw * 5, c2 - fw.orthogonal() * 5 - fw * 5]), Color(0.95, 0.9, 0.6))
	for lg in [["没搜完", Color(0.42, 0.14, 0.11)], ["搜完了", Color(0.13, 0.27, 0.29)]]:
		var lx := size.x - (210.0 if lg[0] == "没搜完" else 110.0)
		draw_rect(Rect2(lx, 32, 16, 16), lg[1])
		draw_string(f, Vector2(lx + 22, 46), lg[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(0.85, 0.82, 0.74))
	var x := 40.0
	for it in [["绿卡", "green"], ["蓝卡", "blue"], ["金卡", "gold"], ["员工钥匙", "staff"], ["木板", "crow"], ["断电", "power"], ["手摇", "crank"], ["只能从一侧开", "oneway"], ["能蹲过去", "crouch"]]:
		draw_line(Vector2(x, size.y - 30), Vector2(x + 18, size.y - 30), COL[it[1]], 5.0)
		draw_string(f, Vector2(x + 24, size.y - 25), it[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.8, 0.78, 0.72))
		x += 60.0 + str(it[0]).length() * 14.0
