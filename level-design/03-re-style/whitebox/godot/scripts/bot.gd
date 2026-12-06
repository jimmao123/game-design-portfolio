extends Node
## 自动通关测试：烘焙导航网格，驱动玩家（同一套胶囊体与物理）按主线走完四次探索。
## 交互走真实路径：转头看向目标 → 射线 → 交互，所以门洞、台面、射线被墙挡住都会被测出来。
## 用法：godot --headless --path <工程> --fixed-fps 60 -- --autotest --report=<文件>

const F := {"B1": -4.5, "1F": 0.0, "2F": 5.0}

var p
var B
var steps: Array = []
var si := -1
var mode := ""
var path := PackedVector3Array()
var pidx := 0
var goal := Vector3.ZERO
var stop_dist := 1.2
var on_arrive: Callable
var step_t := 0.0
var total_t := 0.0
var prog_pos := Vector3.ZERO
var prog_t := 0.0
var repaths := 0
var wait_left := 0.0
var wait_cond: Callable
var results: Array = []
var failed := false
var finished := false
var ready_nav := false
var nav_map: RID
var crank_left := 0
var crank_item = null
var nav_region: NavigationRegion3D
var bakes := 0
var nudge_t := 0.0
var nudge_dir := Vector3.ZERO


func P(x: float, y: float, f: String) -> Vector3:
	return Vector3(x, F[f], y)


func _ready() -> void:
	p = Game.player
	B = Game.level
	p.bot_active = true
	var t0 := Time.get_ticks_msec()
	_bake_nav()
	_log("导航网格烘焙 %d ms" % (Time.get_ticks_msec() - t0))
	steps = _route()
	for i in 300:
		await get_tree().physics_frame
		var cp := NavigationServer3D.map_get_closest_point(nav_map, p.global_position)
		if cp != Vector3.ZERO:
			_log("导航地图就绪（等了 %d 帧）" % (i + 1))
			break
	_log("导航地图：区域 %d，迭代 %d，map %s，世界 map %s" % [NavigationServer3D.map_get_regions(nav_map).size(),
		NavigationServer3D.map_get_iteration_id(nav_map), str(nav_map), str(B.get_world_3d().navigation_map)])
	ready_nav = true
	_next()


func _bake_nav() -> void:
	var nm := NavigationMesh.new()
	nm.cell_size = 0.05
	nm.cell_height = 0.05
	nm.agent_height = 1.7
	nm.agent_radius = 0.4
	nm.agent_max_climb = 0.3
	nm.agent_max_slope = 46.0
	nm.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nm.geometry_collision_mask = 1 | 2   # 关着的门和密集架也算障碍；门开了就重烘
	var src := NavigationMeshSourceGeometryData3D.new()
	NavigationServer3D.parse_source_geometry_data(nm, src, B)
	NavigationServer3D.bake_from_source_geometry_data(nm, src)
	if nav_region == null:
		nav_region = NavigationRegion3D.new()
		B.add_child(nav_region)
	nav_region.navigation_mesh = nm
	nav_map = nav_region.get_navigation_map()
	NavigationServer3D.map_set_cell_size(nav_map, 0.05)
	NavigationServer3D.map_set_cell_height(nav_map, 0.05)
	_log("导航多边形数 %d" % nm.get_polygon_count())


func _route() -> Array:
	var r := []
	# ---------------- 第一次探索：起始区 + 西翼
	r += [["door", "d_security"], ["try_locked", "d_gift_staff"], ["door", "d_cloak"], ["pick", "key_staff"], ["door", "d_closet"],
		["door", "d_gift_staff"], ["pick", "key_crowbar"], ["door", "d_gift_shutter"], ["door", "d_ticket_boards"],
		["use", "guide_map"], ["use", "panel"], ["goto", P(-4.6, -4.8, "2F")],
		["check", func(): return p.floor_name() == "2F", "圆厅主楼梯上到 2F 回廊"], ["goto", P(-1.0, -4.5, "1F")],
		["check", func(): return p.floor_name() == "1F", "主楼梯下回 1F"], ["try_locked", "d_east_shutter"], ["try_locked", "d_mail_front"],
		["goto", P(-7.6, 0.0, "1F")], ["walk", P(-12.6, 0.0, "1F"), "蹲行钻过卡住的西翼卷帘"],
		["check", func(): return B.room_at(p.global_position, "1F") == "化石大厅", "到达化石大厅"],
		["door", "d_fossil_west"], ["door", "d_storage_boards"], ["pick", "ammo_storage"],
		["door", "d_darkroom"], ["use", "save_dark"],
		["try_locked", "d_green"], ["door", "d_taxidermy"], ["door", "d_taxidermy_back"], ["door", "d_mail_back"], ["pick", "key_green"], ["door", "d_mail_front"],
		["goto", P(-7.6, 0.0, "1F")], ["walk", P(-12.6, 0.0, "1F"), "绕回化石大厅"],
		["goto", P(-23, -15.2, "1F")], ["door", "d_green"], ["use", "west_map"], ["door", "d_stair_2f"],
		["door", "d_bird_w"], ["use", "clue_index"], ["try_locked", "d_archive_crank"], ["use", "power_west"],
		["check", func(): return Game.power.west and B.doors.d_ring_west.is_open and B.doors.d_east_shutter.is_open, "西翼供电 → 两扇卷帘升起"],
		["check", func(): return B.doors.d_mail_front.is_open, "从收发室一侧打开单向门，西翼内环接回圆厅"],
		["goto", P(-20, -2.9, "2F")], ["walk", P(-20, 1.0, "1F"), "从破损护栏跳下（先落展台再落地）"],
		["check", func(): return p.global_position.y < 0.3, "跳回 1F 化石大厅地面"],
		["goto", P(-12.6, 0.0, "1F")], ["walk", P(-7.6, 0.0, "1F"), "长廊塌了，蹲行卷帘回圆厅"]]
	# ---------------- 第二次探索：东翼
	r += [
		["use", "clue_plaque"], ["door", "d_ship"], ["code", "safe", "1027"],
		["check", func(): return Game.has_item("蓝卡"), "密码箱给出蓝卡"],
		["door", "d_cafe_boards"], ["pick", "weapon_shotgun"], ["pick", "key_showcase"], ["use", "save_cafe"],
		["door", "d_blue"], ["door", "d_eaststair_2f"],
		["check", func(): return p.floor_name() == "2F", "东侧楼梯上到 2F"],
		["door", "d_restore_s"], ["try_locked", "d_office_side"], ["pick", "key_crank"], ["use", "power_east"],
		["check", func(): return not Game.power.east, "没有保险丝，东翼闸合不上"], ["door", "d_lecture_e"], ["pick", "key_fuse"], ["use", "power_east"],
		["check", func(): return Game.power.east and B.doors.d_b1_shutter.is_open \
			and B.doors.d_ring_east.is_open and not B.doors.d_lift_2f.is_open, "东翼供电 → 防火卷帘、地下卷帘、回廊东卷帘；升降机还锁在地下"],
		["try_locked", "d_lift_2f"]]
	# ---------------- 第三次探索：金卡 → 启动钥匙；燃料
	r += [["door", "d_archive_crank"], ["crank", "crank_archive", 3],
		["check", func(): return B.shelves.archive.open_aisle == 4, "密集架摇 3 次，第 4 列过道打开"],
		["walk", P(-35.1, -5.75, "2F"), "走进密集架前"], ["walk", P(-41.3, -5.75, "2F"), "进入第 4 列过道"],
		["pick_here", "key_gold"], ["walk", P(-35.1, -5.75, "2F"), "退出过道"],
		["door", "d_archive_push"], ["walk", P(-33.3, -6.5, "2F"), "推柜进入员工楼梯西端平台"],
		["door", "d_insect_b"], ["use", "case_insect"],
		["door", "d_gold_admin"], ["door", "d_office"], ["pick", "key_start"], ["door", "d_office_side"],
		["door", "d_b1_stair_bottom"], ["door", "d_steps"], ["door", "d_receiving"], ["lift", "2F"],
		["check", func(): return B.doors.d_lift_2f.is_open and B.room_at(p.global_position, "2F") == "修复室" or p.floor_name() == "2F", "从收货间把升降机开上二层，捷径打通"],
		["lift", "B1"],
		["door", "d_receiving"], ["door", "d_steps"], ["door", "d_storage_room"], ["crank", "crank_storage", 1],
		["walk", P(-32.3, 7.4, "B1"), "绕到密集架北侧"], ["walk", P(-32.3, 9.0, "B1"), "到滑开的空当"],
		["walk", P(-36.2, 9.0, "B1"), "钻过空当"], ["pick_here", "key_fuel"],
		["use", "ladder"],
		["check", func(): return p.floor_name() == "1F" and B.room_at(p.global_position, "1F") == "暗房", "库房爬梯上到 1F 暗房（存档室）"],
		["use", "hatch"],
		["check", func(): return p.floor_name() == "B1", "检修盖已从下面打开，可从暗房爬回库房"],
		["walk", P(-36.2, 9.0, "B1"), "回到密集架空当"], ["walk", P(-32.3, 9.0, "B1"), "钻回东侧"], ["walk", P(-32.3, 7.4, "B1"), "退回"],
		["door", "d_decon_gold"], ["door", "d_gen"], ["use", "generator"],
		["check", func(): return Game.power.b1 and B.doors.d_dock_gate.is_open, "地下供电 → 卸货平台闸门"],
		["door", "d_pipe_w"], ["door", "d_pipe_e"],
		["check", func(): return B.room_at(p.global_position, "B1") in ["管道间", "货运通道"], "发电机房经管道间接到货运通道（B1 回环）"]]
	# ---------------- 第四次探索：守点
	r += [["use", "exit"], ["wait_until", func(): return Game.lift_here, 100.0, "守点 90 秒，货梯到了"],
		["goto", P(46.0, 25.4, "B1")], ["wait_until", func(): return Game.won, 5.0, "走进货梯通关"]]
	return r


# ------------------------------------------------------------------ 步骤调度
func _log(t: String) -> void:
	var line := "[%7.1fs] %s" % [total_t, t]
	results.append(line)
	print("[BOT] ", line)


func _next():
	si += 1
	step_t = 0.0
	repaths = 0
	p.bot_dir = Vector3.ZERO
	if si >= steps.size():
		_finish()
		return
	var s: Array = steps[si]
	var op: String = s[0]
	mode = ""
	await _ensure_nav()
	match op:
		"door", "try_locked":
			var d = B.doors.get(s[1])
			if d == null:
				return _fail("没有这扇门 " + s[1])
			if d.is_open and op == "door":
				_nav_to(d.global_position, 0.6, func(): _ok("经过已开的门 " + d.id))
				return
			var ap := _door_approach(d)
			if ap == Vector3.INF:
				return _fail("门 %s 两侧都走不到" % d.id)
			_nav_to(ap, 0.3, func(): _do_door(d, op == "try_locked"))
		"use", "pick", "code":
			var it = B.items.get(s[1])
			if it == null:
				return _fail("没有这个道具 " + s[1])
			_nav_to(it.global_position, 1.35, func(): _do_use(it, s))
		"pick_here":
			_do_use(B.items[s[1]], ["pick", s[1]])
		"goto":
			_nav_to(s[1], 0.6, func(): _ok("到达 %s" % _fmt(s[1])))
		"walk":
			mode = "walk"
			goal = s[1]
		"check":
			var c: Callable = s[1]
			if c.call():
				_ok("检查通过：" + s[2])
			else:
				_fail("检查失败：" + s[2])
		"wait_until":
			mode = "wait"
			wait_cond = s[1]
			wait_left = s[2]
		"crank":
			crank_item = B.items[s[1]]
			crank_left = int(s[2])
			_nav_to(crank_item.global_position, 1.35, func(): _do_crank())
		"lift":
			var c := Vector3((B.lift.cfg.x0 + B.lift.cfg.x1) / 2.0, B.lift.cab.global_position.y, (B.lift.cfg.y0 + B.lift.cfg.y1) / 2.0)
			_nav_to(c, 0.35, func(): _do_lift(s[1]))


func _fmt(v: Vector3) -> String:
	return "(%.1f, %.1f, %.1f)" % [v.x, v.z, v.y]


func _ok(t: String) -> void:
	_log("✓ %d %s" % [si, t])
	mode = ""
	call_deferred("_next")


func _fail(t: String):
	_log("✗ 第 %d 步失败：%s  位置 %s 所在 %s %s" % [si, t, _fmt(p.global_position), p.floor_name(),
		B.room_at(p.global_position, p.floor_name())])
	failed = true
	mode = ""
	_finish()


func _ensure_nav() -> void:
	if not Game.nav_dirty:
		return
	Game.nav_dirty = false
	var it := NavigationServer3D.map_get_iteration_id(nav_map)
	_bake_nav()
	bakes += 1
	for i in 300:
		await get_tree().physics_frame
		if NavigationServer3D.map_get_iteration_id(nav_map) > it + 1:
			break


func _door_approach(d) -> Vector3:
	# 门两侧各取一点，选从当前位置走得到、路径最短的一侧
	var best := Vector3.INF
	var best_len := INF
	for s in [1.0, -1.0]:
		var pt: Vector3 = d.global_position + d.normal * s * 0.95
		var cp := NavigationServer3D.map_get_closest_point(nav_map, pt)
		if Vector2(cp.x - pt.x, cp.z - pt.z).length() > 0.7 or absf(cp.y - pt.y) > 0.6:
			continue
		var from := NavigationServer3D.map_get_closest_point(nav_map, p.global_position)
		var pth := NavigationServer3D.map_get_path(nav_map, from, cp, true)
		if pth.size() == 0 or pth[pth.size() - 1].distance_to(cp) > 0.4:
			_log("  · 门 %s 侧 %d：目标 %s 吸附 %s，起点 %s，路径 %d 点，终点 %s" % [d.id, int(s), _fmt(pt), _fmt(cp), _fmt(from), pth.size(), _fmt(pth[pth.size() - 1]) if pth.size() > 0 else "-"])
			continue
		var ln := 0.0
		for i in range(1, pth.size()):
			ln += pth[i].distance_to(pth[i - 1])
		if ln < best_len:
			best_len = ln
			best = cp
	return best


func _nav_to(target: Vector3, sd: float, cb: Callable) -> void:
	goal = target
	stop_dist = sd
	on_arrive = cb
	mode = "nav"
	prog_pos = p.global_position
	prog_t = 0.0
	_repath()


func _repath() -> void:
	var from := NavigationServer3D.map_get_closest_point(nav_map, p.global_position)
	var to := NavigationServer3D.map_get_closest_point(nav_map, goal)
	path = NavigationServer3D.map_get_path(nav_map, from, to, true)
	pidx = 0
	if path.size() == 0:
		_log("  ! 找不到路径 %s → %s" % [_fmt(from), _fmt(to)])


# ------------------------------------------------------------------ 交互
func _look_and_interact(target_pos: Vector3):
	p.look_at_point(target_pos)
	return p.try_interact()


func _do_door(d, expect_locked: bool):
	p.bot_dir = Vector3.ZERO
	if d.is_open and not expect_locked:
		_ok("门已开：" + d.id)
		return
	var hit = _look_and_interact(d.global_position + Vector3(0, 1.2, 0))
	if hit != d:
		return _fail("射线没打到门 %s（打到 %s）" % [d.id, str(hit.name) if hit else "无"])
	if expect_locked:
		if d.is_open:
			return _fail("门 %s 本应锁着却打开了" % d.id)
		_ok("确认锁住：%s（%s）" % [d.id, Game.log_lines.back()])
	elif d.is_open:
		_ok("开门：%s" % d.id)
	else:
		_fail("门 %s 打不开：%s" % [d.id, Game.log_lines.back()])


func _do_use(it, s: Array):
	p.bot_dir = Vector3.ZERO
	var hit = _look_and_interact(it.body.global_position)
	if hit != it:
		return _fail("射线没打到 %s（打到 %s）" % [it.id, str(hit.name) if hit else "无"])
	if Game.ui_open and s[0] == "code":
		Game.hud.submit_code(s[2])
	elif Game.ui_open:
		Game.hud.close_popup()
	if (s[0] == "pick" or s[0] == "code") and not it.done:
		return _fail("%s 没有拿到：%s" % [it.id, Game.log_lines.back()])
	_ok("%s %s" % [s[0], it.id])


func _do_crank():
	p.bot_dir = Vector3.ZERO
	var hit = _look_and_interact(crank_item.body.global_position)
	if hit != crank_item:
		return _fail("射线没打到手摇台")
	crank_left -= 1
	if crank_left > 0:
		mode = "wait"
		wait_left = 1.5
		wait_cond = func(): return false
		await get_tree().create_timer(1.5).timeout
		mode = ""
		_do_crank()
	else:
		await get_tree().create_timer(1.6).timeout
		_ok("摇动 %s" % crank_item.id)


func _do_lift(dest: String):
	p.bot_dir = Vector3.ZERO
	var hit = _look_and_interact(B.lift.console.body.global_position)
	if hit != B.lift.console:
		return _fail("射线没打到升降机按钮（打到 %s）" % (str(hit.name) if hit else "无"))
	mode = "wait"
	wait_left = 20.0
	wait_cond = func(): return not B.lift.moving and B.lift.current == dest and p.floor_name() == dest


# ------------------------------------------------------------------ 每帧
func _physics_process(delta: float):
	if not ready_nav or finished:
		return
	total_t += delta
	step_t += delta
	var near_crouch := false
	for d in B.doors.values():
		if d.dtype == "crouch":
			var dd: Vector3 = d.global_position - p.global_position
			if Vector2(dd.x, dd.z).length() < 2.4 and absf(dd.y) < 1.5:
				near_crouch = true
	p.bot_crouch = near_crouch
	if step_t > 160.0 and mode != "wait":
		return _fail("超时")
	match mode:
		"nav":
			_follow(delta)
		"walk":
			var d: Vector3 = goal - p.global_position
			var h := Vector2(d.x, d.z)
			if h.length() < 0.3:
				p.bot_dir = Vector3.ZERO
				if not p.is_on_floor():
					return
				_ok(steps[si][2] if steps[si].size() > 2 else "直走到 %s" % _fmt(goal))
				return
			p.bot_dir = Vector3(h.x, 0, h.y).normalized()
			p.yaw = atan2(-h.x, -h.y)
			if step_t > 20.0:
				_fail("直走卡住：" + _fmt(goal))
		"wait":
			wait_left -= delta
			if wait_cond.is_valid() and wait_cond.call():
				var desc: String = steps[si][3] if steps[si][0] == "wait_until" else "到达"
				_ok(desc if steps[si][0] == "wait_until" else "乘升降机到 %s" % steps[si][1])
			elif wait_left <= 0.0 and steps[si][0] != "crank":
				_fail("等待超时")


func _follow(delta: float):
	var pos: Vector3 = p.global_position
	var hd := Vector2(pos.x - goal.x, pos.z - goal.z).length()
	if hd < stop_dist and absf(pos.y - goal.y) < 1.6:
		p.bot_dir = Vector3.ZERO
		mode = ""
		on_arrive.call()
		return
	if nudge_t > 0.0:
		nudge_t -= delta
		p.bot_dir = nudge_dir
		return
	prog_t += delta
	if prog_t > 2.5:
		if pos.distance_to(prog_pos) < 0.5:
			repaths += 1
			var pts := []
			for i in range(pidx, min(pidx + 5, path.size())):
				pts.append(_fmt(path[i]))
			var cols := []
			for ci in p.get_slide_collision_count():
				var kc = p.get_slide_collision(ci)
				var cn = kc.get_collider()
				cols.append("%s n=%s at=%s" % [str(cn.get_parent().name) + "/" + str(cn.name) if cn else "?", str(kc.get_normal().snapped(Vector3.ONE * 0.01)), _fmt(kc.get_position())])
			_log("  ! 卡住，重新寻路（%d）于 %s，路径 %s 余下 %s；碰撞 %s；dir %s" % [repaths, _fmt(pos), path.size(), " ".join(PackedStringArray(pts)), str(cols), str(p.bot_dir)])
			if repaths > 5:
				return _fail("寻路卡住，目标 %s" % _fmt(goal))
			_repath()
			var fwd: Vector3 = p.bot_dir if p.bot_dir != Vector3.ZERO else Vector3.FORWARD
			nudge_dir = (Vector3(-fwd.z, 0, fwd.x) * (1.0 if repaths % 2 == 1 else -1.0) - fwd * 0.5).normalized()
			nudge_t = 0.5
		prog_pos = pos
		prog_t = 0.0
	if pidx >= path.size():
		if path.size() == 0 or hd > stop_dist + 0.8:
			_repath()
			if path.size() == 0:
				return _fail("无路可走到 %s" % _fmt(goal))
		else:
			var h := Vector2(goal.x - pos.x, goal.z - pos.z)
			p.bot_dir = Vector3(h.x, 0, h.y).normalized()
		return
	var tp := path[pidx]
	var d := Vector2(tp.x - pos.x, tp.z - pos.z)
	if d.length() < 0.35 and absf(tp.y - pos.y) < 1.3:
		pidx += 1
		return
	p.bot_dir = Vector3(d.x, 0, d.y).normalized()
	p.yaw = atan2(-d.x, -d.y)


func _finish() -> void:
	if finished:
		return
	finished = true
	p.bot_dir = Vector3.ZERO
	var ok := not failed and Game.won
	var lines := PackedStringArray()
	lines.append("博物馆白盒 自动通关测试：" + ("通过" if ok else "失败"))
	lines.append("游戏内用时 %.1f 秒，水平行走 %.0f 米，噪音事件 %d 次" % [total_t, p.distance, Game.noise_count])
	lines.append("供电：西翼 %s，东翼 %s，地下 %s；通关 %s" % [Game.power.west, Game.power.east, Game.power.b1, Game.won])
	lines.append("背包：" + "、".join(PackedStringArray(Game.inventory)))
	lines.append("")
	for r in results:
		lines.append(r)
	lines.append("")
	lines.append("—— 游戏消息 ——")
	for m in Game.log_lines:
		lines.append(m)
	var txt := "\n".join(lines)
	var rp: String = Game.report_path if Game.report_path != "" else "user://autotest_report.txt"
	var f := FileAccess.open(rp, FileAccess.WRITE)
	if f:
		f.store_string(txt)
		f.close()
	print("[BOT] RESULT ", "PASS" if ok else "FAIL")
	get_tree().quit(0 if ok else 1)
