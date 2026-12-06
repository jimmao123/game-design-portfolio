extends Node3D
class_name Door
## 白盒门。普通门是深色木门（镶板 + 黄铜把手），开门时绕合页转开贴墙；卷帘向上收起。
## 锁的状态尽量用实物表达：员工门有锁牌，门禁门旁有读卡器（指示灯颜色 = 卡色），断电卷帘旁有控制盒（红灯 / 绿灯），
## 单向门锁住的一侧没有把手。门后房间名写在墙上的小门牌上。靠近 3 m 内才浮出一两个字的提示。
## 门体在碰撞层 2（导航烘焙时算障碍，开门后关闭碰撞）。

## 门上不再浮字：锁的状态靠实物（木板、读卡器灯色、控制盒、卷帘缝里的光）和按 E 后的那一句话表达
const SHOW_LABELS := false
const CARD_COLOR := {"green": Color(0.15, 0.85, 0.3), "blue": Color(0.2, 0.45, 1.0), "gold": Color(1.0, 0.75, 0.15)}

var cfg: Dictionary
var id := ""
var dtype := ""
var floor_key := ""
var is_open := false
var unlocked := false
var w := 1.0
var h := 2.3
var along := Vector3.RIGHT
var normal := Vector3.BACK
var slab_body: StaticBody3D
var slab_shape: CollisionShape3D
var low_parts: Array = []
var moving_parts: Array = []   # 卷帘 / 木板：开门时上移消失
var pivot: Node3D               # 木门：开门时绕合页旋转
var pivot2: Node3D              # 双开门的另一扇
var is_door := false
var labels: Array = []
var leds: Array = []
var lift = null
var power_pick: StaticBody3D = null
var dest_full := ["", ""]       # 同上，但不因为旁边已有指路牌而省略（准星提示用）
var dest_names := ["", ""]      # 从 +normal 一侧 / -normal 一侧看过去，门后是哪个房间
var builder


func setup(d: Dictionary, lvl: float, b) -> void:
	cfg = d
	builder = b
	id = d.id
	dtype = d.type
	floor_key = d.floor
	w = float(d.w)
	h = float(d.h)
	name = id
	position = Vector3(float(d.x), lvl, float(d.y))
	if d.o == "h":
		along = Vector3(1, 0, 0)
		normal = Vector3(0, 0, 1)
	else:
		along = Vector3(0, 0, 1)
		normal = Vector3(1, 0, 0)
	_build()
	if dtype == "power":
		Game.power_changed.connect(_on_power)
	_refresh_labels()


func _sz(a: float, up: float, n: float) -> Vector3:
	return (along * a + normal * n).abs() + Vector3(0, up, 0)


func _box(size: Vector3, pos: Vector3, mat: Material, parent: Node3D = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	(parent if parent else self).add_child(mi)
	return mi


func _yaw_for(dir: Vector3) -> float:
	return atan2(dir.x, dir.z)


func _build() -> void:
	if dtype == "window":
		_build_window()
		return
	var bottom: float = 1.1 if dtype == "crouch" else float(cfg.get("gap", 0.0))
	var ph := h - bottom
	is_door = not cfg.get("shutter", false) and dtype != "power" and dtype != "lift" and dtype != "crouch"
	var wood := Models.mat(Color(0.27, 0.16, 0.09), 0.0, 0.55)
	var wood_in := Models.mat(Color(0.21, 0.12, 0.07), 0.0, 0.6)
	var metal := Models.mat(Color(0.42, 0.43, 0.44), 0.6, 0.45)
	var style := "old"
	if floor_key == "B1":
		style = "b1"
		wood = Models.mat(Color(0.2, 0.23, 0.22), 0.6, 0.55)
		wood_in = Models.mat(Color(0.26, 0.29, 0.28), 0.6, 0.5)
	elif global_position.x > 10.0 and not (floor_key == "1F" and global_position.z > 10.0):
		style = "new"
		wood = Models.mat(Color(0.34, 0.37, 0.39), 0.2, 0.6)
		wood_in = Models.mat(Color(0.3, 0.33, 0.35), 0.2, 0.6)
	var brass := Models.mat(Color(0.55, 0.45, 0.25), 0.7, 0.4)
	# 碰撞
	slab_body = StaticBody3D.new()
	slab_body.collision_layer = 2
	slab_body.collision_mask = 0
	slab_body.set_meta("interact", self)
	slab_shape = CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = _sz(w, ph, 0.14)
	slab_shape.shape = bs
	slab_shape.position = Vector3(0, bottom + ph / 2.0, 0)
	slab_body.add_child(slab_shape)
	add_child(slab_body)
	# 门洞整块都能对准（不只靠门板那条射线）；门开了就关掉
	if dtype != "window":
		var pb := StaticBody3D.new()
		pb.collision_layer = 4
		pb.collision_mask = 0
		pb.set_meta("interact", self)
		var pcs := CollisionShape3D.new()
		var pbs := BoxShape3D.new()
		pbs.size = _sz(w + (1.2 if dtype == "crank" else 0.2), minf(h + 0.4, 3.0), 0.5)
		pcs.shape = pbs
		pcs.position = Vector3(0, minf(h + 0.4, 3.0) / 2.0, 0)
		pb.add_child(pcs)
		add_child(pb)
		power_pick = pb
	if is_door:
		# 木门：挂在合页上
		var double := w >= 1.8
		var lw := w / 2.0 if double else w
		pivot = Node3D.new()
		pivot.position = -along * (w / 2.0)
		add_child(pivot)
		var c := along * (lw / 2.0)
		_box(_sz(lw - 0.02, ph, 0.06), c + Vector3(0, ph / 2.0, 0), wood, pivot)
		if double:
			pivot2 = Node3D.new()
			pivot2.position = along * (w / 2.0)
			add_child(pivot2)
			_box(_sz(lw - 0.02, ph, 0.06), -c + Vector3(0, ph / 2.0, 0), wood, pivot2)
			for s2 in [-1.0, 1.0]:
				for yy in ([0.3, 0.7] if style == "old" else [0.3]):
					_box(_sz(lw * 0.6, ph * 0.3, 0.02), -c + normal * s2 * 0.035 + Vector3(0, ph * yy, 0), wood_in, pivot2)
				Models.sphere(pivot2, 0.03, -c - along * (lw / 2.0 - 0.1) + normal * s2 * 0.07 + Vector3(0, 1.0, 0), brass)
		# 新馆：竖条夹丝玻璃 + 推手横杆；地下：观察孔 + 加强筋
		for pv in ([[pivot, c], [pivot2, -c]] if double else [[pivot, c]]):
			for s3 in [-1.0, 1.0]:
				if style == "new":
					_box(_sz(0.14, ph * 0.5, 0.012), pv[1] + along * (lw * 0.22) * (1.0 if pv[0] == pivot else -1.0) + normal * s3 * 0.05 + Vector3(0, ph * 0.64, 0), Models.mat(Color(0.5, 0.6, 0.66), 0.4, 0.15), pv[0])
					_box(_sz(lw * 0.7, 0.05, 0.04), pv[1] + normal * s3 * 0.07 + Vector3(0, 1.0, 0), metal, pv[0])
				elif style == "b1":
					_box(_sz(0.3, 0.16, 0.012), pv[1] + normal * s3 * 0.045 + Vector3(0, ph * 0.74, 0), Models.mat(Color(0.5, 0.56, 0.5), 0.4, 0.2), pv[0])
					for yy2 in [0.12, 0.5, 0.9]:
						_box(_sz(lw - 0.1, 0.07, 0.02), pv[1] + normal * s3 * 0.045 + Vector3(0, ph * yy2, 0), metal, pv[0])
		var full_w := w
		w = lw
		var dv := Vector3.ZERO
		if dtype == "oneway":
			dv = Vector3(cfg.dir[0], 0, cfg.dir[1])
		for s in [-1.0, 1.0]:
			for yy in ([0.3, 0.7] if style == "old" else [0.3]):
				_box(_sz(w * 0.6, ph * 0.3, 0.02), c + normal * s * 0.035 + Vector3(0, ph * yy, 0), wood_in, pivot)
			# 单向门：锁住的那一侧（通行方向的前方）没有把手
			if dtype == "oneway" and (normal * s).dot(dv) > 0.0:
				_box(_sz(w - 0.08, ph - 0.1, 0.02), c + normal * s * 0.06 + Vector3(0, ph / 2.0, 0), metal, pivot)
				continue
			var k := Models.sphere(pivot, 0.03, c + along * (w / 2.0 - 0.12) + normal * s * 0.07 + Vector3(0, 1.0, 0), brass)
			k.scale = Vector3(1, 1, 1)
			if dtype == "staff":
				_box(_sz(0.06, 0.16, 0.012), c + along * (w / 2.0 - 0.12) + normal * s * 0.04 + Vector3(0, 1.12, 0), brass, pivot)
		w = full_w
	else:
		# 卷帘：灰色金属板 + 横向板条
		var pm := metal
		if dtype == "crouch":
			pm = Models.mat(Color(0.36, 0.34, 0.32), 0.5, 0.5)
		moving_parts.append(_box(_sz(w, ph, 0.06), Vector3(0, bottom + ph / 2.0, 0), pm))
		for i in int(ph / 0.22):
			moving_parts.append(_box(_sz(w, 0.025, 0.09), Vector3(0, bottom + 0.11 + i * 0.22, 0), Models.mat(Color(0.25, 0.25, 0.26), 0.5, 0.5)))
		if dtype != "crouch":
			moving_parts.append(_box(_sz(w + 0.02, 0.12, 0.1), Vector3(0, bottom + 0.06, 0), Models.mat(Color(0.2, 0.2, 0.2), 0.6, 0.4)))
		# 卷帘箱
		var hb := _box(_sz(w + 0.2, 0.32, 0.36), Vector3(0, h + 0.16, 0), Models.mat(Color(0.3, 0.3, 0.32), 0.5, 0.5))
		if h < 1.9:
			low_parts.append(hb)   # 矮卷帘（下 B1）：升起后卷帘箱一起收走，不然横在人身上
	# 门框：与门同材质的木框（卷帘是金属导轨）
	var fmat: Material = wood if is_door else Models.mat(Color(0.3, 0.3, 0.32), 0.5, 0.5)
	for s in [-1.0, 1.0]:
		_box(_sz(0.08, h + 0.08, 0.3), along * s * (w / 2.0 + 0.04) + Vector3(0, (h + 0.08) / 2.0, 0), fmat)
	if is_door:
		_box(_sz(w + 0.16, 0.08, 0.3), Vector3(0, h + 0.04, 0), fmat)
		# 门套：两面墙上各一圈压线（走廊一侧也看得到门框）
		var trim: Material = Models.mat(Color(0.22, 0.13, 0.07), 0.0, 0.6) if style == "old" else wood
		for s in [-1.0, 1.0]:
			for e in [-1.0, 1.0]:
				_box(_sz(0.1, h + 0.1, 0.03), along * e * (w / 2.0 + 0.1) + normal * s * 0.165 + Vector3(0, (h + 0.1) / 2.0, 0), trim)
			_box(_sz(w + 0.3, 0.1, 0.03), normal * s * 0.165 + Vector3(0, h + 0.1, 0), trim)
	# 门禁读卡器 / 断电控制盒（门两侧墙上）
	if dtype in ["green", "blue", "gold", "power"]:
		for s in [-1.0, 1.0]:
			var pos: Vector3 = along * (w / 2.0 + 0.32) + normal * s * 0.14 + Vector3(0, 1.3, 0)
			_box(_sz(0.12, 0.18, 0.05), pos, Models.mat(Color(0.12, 0.12, 0.13), 0.4, 0.5))
			# 读卡器 / 控制盒本身也能对准调查（和对门按 E 一样）
			var rb := StaticBody3D.new()
			rb.collision_layer = 4
			rb.collision_mask = 0
			rb.set_meta("interact", self)
			var rcs := CollisionShape3D.new()
			var rbs := BoxShape3D.new()
			rbs.size = Vector3(0.3, 0.4, 0.3)
			rcs.shape = rbs
			rcs.position = pos
			rb.add_child(rcs)
			add_child(rb)
			var led_col: Color = CARD_COLOR.get(dtype, Color(0.9, 0.1, 0.05))
			var led := _box(Vector3(0.05, 0.035, 0.02), pos + normal * s * 0.03 + Vector3(0, 0.05, 0), Models.emissive(led_col if dtype != "power" else Color(1.0, 0.55, 0.08), 1.6))
			var ll := OmniLight3D.new()
			ll.light_color = led_col if dtype != "power" else Color(1.0, 0.55, 0.08)
			ll.light_energy = 0.35
			ll.omni_range = 1.1
			ll.position = pos + normal * s * 0.15
			add_child(ll)
			leds.append(led)
	# 读卡器门：门楣上一条卡色灯带 + 一盏小灯，远处就能认出“这是要某种卡的门”
	if dtype in ["green", "blue", "gold"] and not unlocked:
		for s in [-1.0, 1.0]:
			_box(_sz(w * 0.8, 0.05, 0.03), normal * s * 0.19 + Vector3(0, h + 0.08, 0), Models.emissive(CARD_COLOR[dtype], 1.3))
			var cl := OmniLight3D.new()
			cl.light_color = CARD_COLOR[dtype]
			cl.light_energy = 0.4
			cl.omni_range = 1.8
			cl.position = normal * s * 0.6 + Vector3(0, h + 0.2, 0)
			add_child(cl)
	# 卡住的卷帘：下沿透出暖光，两侧暖灯把玩家引过来（文档“灯光语言”）
	if cfg.get("lamp", false):
		for s in [-1.0, 1.0]:
			var lamp := OmniLight3D.new()
			lamp.light_color = Color(1.0, 0.7, 0.35)
			lamp.light_energy = 1.4
			lamp.omni_range = 5.0
			lamp.shadow_enabled = true
			lamp.position = normal * s * 1.4 + Vector3(0, 2.4, 0)
			add_child(lamp)
	# 撬棍木板：门洞两面钉 3 条横木
	if dtype == "crow":
		var bmat := Models.mat(Color(0.62, 0.46, 0.28), 0.0, 0.8)
		for s in [-1.0, 1.0]:
			var k := 0
			for y in [0.6, 1.25, 1.9]:
				var b := _box(_sz(w + 0.34, 0.16, 0.04), normal * s * 0.21 + Vector3(0, min(y, h - 0.2), 0), bmat)
				b.basis = Basis(normal, deg_to_rad(6.0 if k % 2 == 0 else -5.0))
				moving_parts.append(b)
				k += 1
	# 曲柄插口
	if dtype == "crank":
		for s in [-1.0, 1.0]:
			_box(Vector3(0.16, 0.16, 0.16), normal * s * 0.14 + along * (w / 2.0 + 0.3) + Vector3(0, 1.1, 0), Models.mat(Color(0.15, 0.15, 0.15), 0.6, 0.4))
	# 浮字（靠近 3 m 才出现，玩家这一侧）
	for s in [1.0, -1.0]:
		var l := Label3D.new()
		l.font = builder.font
		l.font_size = 24
		l.outline_size = 5
		l.outline_modulate = Color(0, 0, 0, 0.6)
		l.pixel_size = 0.0028
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.no_depth_test = true
		l.position = normal * s * 0.35 + Vector3(0, 1.55, 0)
		l.visibility_range_end = 4.0 if dtype == "crouch" else 2.6
		l.visibility_range_end_margin = 0.4
		l.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		l.modulate = Color(0.93, 0.9, 0.84, 0.9)
		add_child(l)
		labels.append(l)


## 观察窗：铁框 + 竖向铁条 + 一层很淡的脏玻璃。只能看，不能过，不能交互。
func _build_window() -> void:
	var sill := float(cfg.get("sill", 1.0))
	var iron := Models.mat(Color(0.16, 0.16, 0.17), 0.6, 0.45)
	slab_body = StaticBody3D.new()
	slab_body.collision_layer = 1
	slab_body.collision_mask = 0
	slab_shape = CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = _sz(w, h, 0.2)
	slab_shape.shape = bs
	slab_shape.position = Vector3(0, sill + h / 2.0, 0)
	slab_body.add_child(slab_shape)
	add_child(slab_body)
	for s in [-1.0, 1.0]:
		_box(_sz(0.08, h + 0.08, 0.3), along * s * (w / 2.0 + 0.04) + Vector3(0, sill + h / 2.0, 0), iron)
	for yy in [sill - 0.04, sill + h + 0.04]:
		_box(_sz(w + 0.16, 0.08, 0.3), Vector3(0, yy, 0), iron)
	var n := int(w / 0.18)
	for i in n:
		_box(_sz(0.025, h, 0.025), along * (-w / 2.0 + (i + 0.5) * w / n) + Vector3(0, sill + h / 2.0, 0), iron)
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.5, 0.55, 0.5, 0.12)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.roughness = 0.2
	_box(_sz(w, h, 0.01), Vector3(0, sill + h / 2.0, 0), glass)


## 墙上的门牌（门后房间名）。由关卡生成器在知道房间后调用。
func add_name_plates() -> void:
	for i in 2:
		var nm: String = str(dest_names[i]).replace("2F ", "二层")
		if "（" in nm:
			nm = nm.substr(0, nm.find("（"))
		if nm == "" or not is_door and not dtype in ["crouch", "crank"]:
			continue
		var s := 1.0 if i == 0 else -1.0
		var face := normal * s
		var plate := Node3D.new()
		plate.position = face * 0.19 + Vector3(0, h + 0.25, 0)
		plate.rotation.y = _yaw_for(face)
		add_child(plate)
		var wpl := 0.2 * nm.length() + 0.14
		Models.box(plate, Vector3(wpl, 0.2, 0.015), Vector3.ZERO, Models.mat(Color(0.1, 0.09, 0.08), 0.3, 0.5))
		var t := Label3D.new()
		t.font = builder.font
		t.text = nm
		t.font_size = 40
		t.pixel_size = 0.0035
		t.outline_size = 0
		t.double_sided = false
		t.modulate = Color(0.95, 0.88, 0.66)
		t.position = Vector3(0, 0, 0.01)
		t.visibility_range_end = 16.0
		plate.add_child(t)


func _cond_text(side: float) -> String:
	match dtype:
		"staff":
			return "员工专用"
		"green", "blue", "gold":
			return "需要%s" % cfg.key
		"crow":
			return "钉死了"
		"power":
			return "%s断电" % {"west": "西翼", "east": "东翼", "b1": "地下"}.get(cfg.power, "")
		"crank":
			return "手摇卷帘"
		"crouch":
			return "卡住了"
		"lift":
			return lift.label_text(self) if lift else ""
	return ""


func _refresh_labels() -> void:
	for i in labels.size():
		var side := 1.0 if i == 0 else -1.0
		labels[i].text = "" if is_open else _cond_text(side)
		labels[i].visible = labels[i].text != ""


func _process(_d: float) -> void:
	# 只显示玩家这一侧的浮字，避免门两面的字叠在一起
	var pl = Game.player
	if pl == null:
		return
	var s: float = (pl.global_position - global_position).dot(normal)
	for i in labels.size():
		labels[i].visible = SHOW_LABELS and labels[i].text != "" and ((s >= 0.0) == (i == 0))


func side_open(p: Node3D) -> bool:
	var rel := p.global_position - global_position
	return rel.dot(Vector3(cfg.dir[0], 0, cfg.dir[1])) < 0.0


## 站在 p 这一侧，门后是哪个房间
func _beyond(p) -> String:
	if p == null:
		return ""
	var s: float = (p.global_position - global_position).dot(normal)
	var res := str(dest_full[0 if s >= 0.0 else 1])
	# 兜底：算出来的“门后”如果就是玩家所在的房间，换另一侧；两侧都一样就不说
	if Game.level and p.has_method("floor_name"):
		var mine: String = Game.level.room_at(p.global_position, p.floor_name())
		if res == mine:
			res = str(dest_full[1 if s >= 0.0 else 0])
			if res == mine:
				res = ""
	if "（" in res:
		res = res.substr(0, res.find("（"))
	return res.replace("2F ", "二层").replace("下B1", "地下楼梯").replace("上1F", "一层圆厅")


func get_prompt(p) -> String:
	if is_open:
		return ""
	match dtype:
		"plain":
			var bn := _beyond(p)
			return "E:打开" + (" · " + bn if bn != "" else "")
		"staff", "green", "blue", "gold", "crow", "crank":
			if unlocked or Game.has_item(cfg.key):
				return {"crow": "E:撬开 · 木板", "crank": "E:摇起 · 卷帘"}.get(dtype, ("E:打开" if unlocked else ("E:用员工钥匙打开" if dtype == "staff" else "E:刷" + str(cfg.key))) + (" · " + _beyond(p) if _beyond(p) != "" else ""))
			return {"staff": "E:调查 · 员工门", "crow": "E:调查 · 钉死的门", "crank": "E:调查 · 手摇卷帘"}.get(dtype, "E:调查 · 读卡器")
		"oneway":
			return ("E:打开" if side_open(p) else "E:调查") + (" · " + (_beyond(p) if _beyond(p) != "" else str(cfg.get("label", "门")).get_slice("（", 0)))  + ("" if side_open(p) else ("（从里面拉起）" if cfg.get("shutter", false) else "（没有把手）"))
		"power":
			return "E:调查 · 卷帘控制盒"
		"crouch":
			return "" if p and p.crouching else "Ctrl:蹲下钻过去"
		"lift":
			return lift.prompt_for(self) if lift else ""
	return ""


func interact(p) -> void:
	if is_open:
		return
	match dtype:
		"plain":
			open(p)
		"staff", "green", "blue", "gold", "crow", "crank":
			var k: String = cfg.key
			if unlocked or Game.has_item(k):
				if not unlocked:
					unlocked = true
					match dtype:
						"staff":
							Game.msg("用了员工钥匙。")
						"crow":
							Game.msg("用撬棍撬下了木板。")
						"crank":
							Game.msg("插上曲柄，卷帘吱嘎作响地升了上去。曲柄拔下来收好，还能再用。")
							Game.noise(id)
						_:
							Game.msg("刷了%s。" % k)
							for led in leds:
								led.material_override = Models.emissive(Color(0.15, 1.0, 0.3), 1.2)
				open(p)
				_discard_if_spent(k)
			else:
				match dtype:
					"crow":
						Game.msg("门被木板钉死了。徒手拆不下来。")
					"crank":
						var bn3 := _beyond(p)
						Game.msg(("通往%s的" % bn3 if bn3 != "" else "") + "手摇卷帘，不靠电。旁边的曲柄插口是空的，得找一根曲柄。")
					"staff":
						Game.msg("锁着。锁牌上刻着“员工”。")
					_:
						var bn := _beyond(p)
						var card_hint: String = {"金卡": "读卡器上印着档案室的柜号。", "蓝卡": "读卡器上印着一只船锚，和船头牌子上的一样。", "绿卡": "读卡器上印着剥制工作室的鹿头标记，下面手写着“用卡找工作台”。"}.get(k, "")
						Game.flags["need_" + k] = true
						Game.state_changed.emit()
						Game.msg(("通往%s的门锁着。" % bn if bn != "" else "") + "读卡器亮着灯，需要%s。" % k + card_hint)
		"oneway":
			if side_open(p):
				open(p)
			else:
				Game.msg("这一侧没有把手。打不开。")
		"power":
			if cfg.power == "exit":
				Game.msg("货梯门关着。旁边台柱上有呼叫按钮。")
				return
			var circuit: String = {"west": "西翼", "east": "东翼", "b1": "地下", "exit": "出口货梯"}.get(cfg.power, "")
			var bn2 := _beyond(p)
			if Game.flags.get("power_seen_" + str(cfg.power), false):
				Game.msg(("通往%s的" % bn2 if bn2 != "" else "") + "卷帘也是%s线路，没电。" % {"west": "西翼", "east": "东翼", "b1": "地下"}.get(cfg.power, ""))
				return
			Game.flags["power_seen_" + str(cfg.power)] = true
			var box_at: String = {"west": "鸟类馆", "east": "修复室", "b1": "发电机房"}.get(cfg.power, "")
			Game.msg(("通往%s的" % bn2 if bn2 != "" else "") + "卷帘纹丝不动。控制盒亮着黄灯，铭牌写着“%s线路（%s配电）”。" % [circuit, box_at])
		"crouch":
			Game.msg("卷帘卡在半截，底下留着一道缝。")
		"lift":
			if lift:
				lift.call_from_door(self)


func open(p = null) -> void:
	if is_open:
		return
	is_open = true
	Game.nav_dirty = true
	slab_shape.set_deferred("disabled", true)
	slab_body.collision_layer = 0
	if power_pick:
		power_pick.collision_layer = 0
	_refresh_labels()
	for lp in low_parts:
		lp.visible = false
	var tw := create_tween().set_parallel(true)
	if pivot:
		# 朝离开玩家的一侧转开约 100°，贴到墙边
		var who = p if p else Game.player
		var side := 1.0
		if who:
			side = signf((who.global_position - global_position).dot(normal))
			if side == 0.0:
				side = 1.0
		# 门扇转进空间更大的那一侧（不横在窄走廊里）；两侧差不多时朝离开玩家的方向
		var fa := _free(normal)
		var fb := _free(-normal)
		if absf(fa - fb) > 0.6:
			side = -1.0 if fa > fb else 1.0
		if cfg.get("swing", 0) != 0:   # 指定：门扇转进 normal（+1）或 -normal（-1）那一侧
			side = -float(cfg.swing)
		var ang := deg_to_rad(float(cfg.get("angle", 100.0)))
		var test := Basis(Vector3.UP, 0.1) * along
		var k := signf(test.dot(normal))
		tw.tween_property(pivot, "rotation:y", -side * k * ang, 0.7).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		if pivot2:
			tw.tween_property(pivot2, "rotation:y", side * k * ang, 0.7).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	for m in moving_parts:
		tw.tween_property(m, "position:y", 0.06 if dtype == "crow" else m.position.y + h, 0.35 if dtype == "crow" else 0.8)
	tw.chain().tween_callback(func():
		for m in moving_parts:
			m.visible = false)


func _discard_if_spent(k: String) -> void:
	if k == "曲柄" or not Game.has_item(k):
		return
	for d in builder.doors.values():
		if d != self and d.cfg.get("key") == k and not d.unlocked and not d.is_open:
			return
	Game.inventory.erase(k)
	Game.inventory_changed.emit()
	if k.ends_with("卡"):
		Game.msg("%s能开的门都开过了，随手搁在了读卡器上。" % k)
	elif k == "撬棍":
		Game.msg("撬棍弯得不成样子，扔了。")
	else:
		Game.msg("%s能开的门都开过了，留在了锁上。" % k)


func _free(dir: Vector3) -> float:
	var from := global_position + Vector3(0, 1.2, 0) + dir * 0.3
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * 3.0, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return 3.0 if hit.is_empty() else from.distance_to(hit.position)


func set_lift_open(o: bool) -> void:
	if o == is_open:
		return
	is_open = o
	Game.nav_dirty = true
	slab_shape.set_deferred("disabled", o)
	slab_body.collision_layer = 0 if o else 2
	for m in moving_parts:
		m.visible = not o
	_refresh_labels()


func _on_power(which: String) -> void:
	if which == cfg.power and not is_open:
		for led in leds:
			led.material_override = Models.emissive(Color(0.15, 1.0, 0.3), 1.2)
		open()
