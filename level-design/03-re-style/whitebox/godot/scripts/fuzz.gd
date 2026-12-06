extends Node
## 可达性 / 软锁测试：--fuzz --report=文件
## 用玩家同一套胶囊和 move_and_slide，从起点一格一格往 12 个方向走（不按 E，只开“这一阶段开得了”的门），
## 得到每个阶段真正走得到的房间，以及走进去之后走不回来的地方。自动通关只走固定路线，测不出穿模和越级。

const DIRS := 8
const STEPS := 16
const CELL := 0.8
var p
var B
var out: Array = []
var pos_of := {}      # cell -> Vector3
var fwd := {}         # cell -> {cell:true}
var rev := {}
var tele: Array = []


func _ready() -> void:
	await get_tree().create_timer(1.0).timeout
	p = Game.player
	B = Game.level
	p.set_physics_process(false)
	var start: Vector3 = p.global_position
	# 每阶段允许打开的门类型 / 通电线路
	var stages := [
		["S0 没通电（钥匙、撬棍、绿卡都有）", ["plain", "staff", "crow", "green", "crouch", "oneway"], []],
		["S1 西翼通电 + 蓝卡", ["plain", "staff", "crow", "green", "crouch", "oneway", "blue"], ["west"]],
		["S2 东翼通电 + 曲柄 + 金卡", ["plain", "staff", "crow", "green", "crouch", "oneway", "blue", "crank", "gold"], ["west", "east"]],
		["S3 地下通电", ["plain", "staff", "crow", "green", "crouch", "oneway", "blue", "crank", "gold"], ["west", "east", "b1"]],
	]
	for s in stages:
		if OS.get_cmdline_user_args().has("--fuzz-s0") and not s[0].begins_with("S0"):
			break
		await _stage(s[0], s[1], s[2], start)
	get_tree().quit()


func _key(v: Vector3) -> Vector3i:
	return Vector3i(roundi(v.x / CELL), roundi(v.y / 0.4), roundi(v.z / CELL))


func _fk(v: Vector3) -> String:
	return "B1" if v.y < -1.5 else ("1F" if v.y < 4.0 else "2F")


func _add(from, v: Vector3, queue: Array) -> Vector3i:
	var k := _key(v)
	if not pos_of.has(k):
		pos_of[k] = v
		fwd[k] = {}
		rev[k] = {}
		queue.append(k)
	if from != null and from != k:
		fwd[from][k] = true
		rev[k][from] = true
	return k


func _walk(k: Vector3i, queue: Array) -> void:
	for i in DIRS:
		var a := TAU * i / DIRS
		var d := Vector3(cos(a), 0, sin(a))
		p.global_position = pos_of[k]
		p.velocity = Vector3.ZERO
		var cur: Vector3i = k
		for n in STEPS:
			p.velocity.x = d.x * 4.5
			p.velocity.z = d.z * 4.5
			if not p.is_on_floor():
				p.velocity.y -= 9.8 / 60.0
			else:
				p.velocity.y = 0.0
			p.move_and_slide()
			if n % 4 == 3 and p.is_on_floor():
				cur = _add(cur, p.global_position, queue)
		# 还在空中（从高处掉下来）：等落地
		var g := 0
		while not p.is_on_floor() and g < 180:
			p.velocity.x = 0.0
			p.velocity.z = 0.0
			p.velocity.y -= 9.8 / 60.0
			p.move_and_slide()
			g += 1
		if p.is_on_floor():
			_add(cur, p.global_position, queue)
		else:
			out.append("  !! 掉出世界：从 %s 方向 %d 到 %s" % [pos_of[k], i, p.global_position])


func _stage(title: String, types: Array, pw: Array, start: Vector3) -> void:
	# 门开了不会再关：后一阶段接着前一阶段的图继续走
	var queue: Array = []
	var s0 := _add(null, start, queue)
	var opened: Array = []
	var done_doors := 0
	var t0 := Time.get_ticks_msec()
	while true:
		var c := 0
		await get_tree().physics_frame   # move_and_slide 只有在物理帧里才用固定步长
		while queue.size() > 0:
			_walk(queue.pop_back(), queue)
			c += 1
			if c % 150 == 0:
				await get_tree().physics_frame
		# 走得到跟前的、这一阶段开得了的门：打开，从门口继续
		var any := false
		for door in B.doors.values():
			if door.is_open or not (door.dtype in types or (door.dtype == "power" and door.cfg.get("power", "") in pw)):
				continue
			for k in pos_of:
				var v: Vector3 = pos_of[k]
				var rel: Vector3 = v - door.global_position
				if absf(rel.y) < 1.0 and absf(rel.dot(door.normal)) < 1.2 and absf(rel.dot(door.along)) < door.w / 2.0 + 0.2:
					if door.dtype == "oneway" and not (rel.dot(Vector3(door.cfg.dir[0], 0, door.cfg.dir[1])) < 0.0):
						continue
					door.open(null)
					opened.append(door.id)
					any = true
					break
		if not any:
			break
		var near: Array = opened.slice(done_doors)
		done_doors = opened.size()
		for i in 4:
			await get_tree().physics_frame
		for k in pos_of:
			for door in B.doors.values():
				if door.id in near and pos_of[k].distance_to(door.global_position) < 2.0 + door.w / 2.0 and not k in queue:
					queue.append(k)
					break
	var rooms := {}
	for k in pos_of:
		var v: Vector3 = pos_of[k]
		var r: String = B.room_at(v, _fk(v)) + "·" + _fk(v)
		rooms[r] = rooms.get(r, 0) + 1
	# 走不回起点的格子
	var ok := {s0: true}
	var st: Array = [s0]
	while st.size() > 0:
		for q in rev[st.pop_back()]:
			if not ok.has(q):
				ok[q] = true
				st.append(q)
	var bad := {}
	for k in pos_of:
		if not ok.has(k):
			var v: Vector3 = pos_of[k]
			var r: String = B.room_at(v, _fk(v)) + "·" + _fk(v)
			if not bad.has(r):
				bad[r] = []
			bad[r].append(v)
	for k in pos_of:
		if not ok.has(k):
			for q in rev[k]:
				if ok.has(q):
					out.append("  >> 单向入口：%s(%s) → %s(%s)" % [pos_of[q], B.room_at(pos_of[q], _fk(pos_of[q])), pos_of[k], B.room_at(pos_of[k], _fk(pos_of[k]))])
	out.append("== %s  格子 %d  用时 %d ms" % [title, pos_of.size(), Time.get_ticks_msec() - t0])
	out.append("  新开的门：" + "、".join(PackedStringArray(opened)))
	var names: Array = rooms.keys()
	names.sort()
	for nm in ["海洋馆·1F", "演讲厅·2F", "员工后廊·1F", "装箱间·1F"]:
		var mx := -999.0
		for k in pos_of:
			var v: Vector3 = pos_of[k]
			if B.room_at(v, _fk(v)) + "·" + _fk(v) == nm:
				mx = maxf(mx, v.x)
		out.append("  %s 最东走到 x=%.1f" % [nm, mx])
	out.append("  走得到：" + "，".join(PackedStringArray(names)))
	for r in bad:
		out.append("  !! 走不回起点：%s  %d 格  例 %s" % [r, bad[r].size(), str(bad[r].slice(0, 3))])
	print("[FUZZ] ", title, " ", pos_of.size())
	var f := FileAccess.open(Game.report_path, FileAccess.WRITE)
	f.store_string("
".join(PackedStringArray(out)))
	f.close()
