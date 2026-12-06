extends CanvasLayer
class_name HUD
## 屏幕信息尽量少：平时只有准星、[E] 动作提示和一行会淡出的消息。
## 进新区域时地名淡入淡出；背包和目标收进 Tab 菜单；文件是纸张样式；密码箱是数字键盘。
## （room_label / obj_label / inv_label / prompt_label / popup / code_panel 这些名字盲测接口也在用。）

var font: SystemFont
var serif: SystemFont
var root: Control
var room_label: Label
var obj_label: Label
var inv_label: Label
var prompt_box: HBoxContainer
var prompt_key: Label
var prompt_label: Label
var msg_label: Label
var help_label: Label
var cross: ColorRect
var popup: PanelContainer
var popup_title: Label
var popup_text: Label
var code_panel: PanelContainer
var code_display: Label
var code_buf := ""
var code_target = null
var menu: PanelContainer
var slots: GridContainer
var map_hint: Label
var title: VBoxContainer
var timer_label: Label
var end_card: Label
var _area := ""
var _area_t := 0.0
var _msg_t := 0.0
var _help_t := 6.0
var _visited := {}
var msg_bg: ColorRect


func _ready() -> void:
	font = SystemFont.new()
	font.font_names = PackedStringArray(["Microsoft YaHei UI", "Microsoft YaHei", "Noto Sans CJK SC", "sans-serif"])
	serif = SystemFont.new()
	serif.font_names = PackedStringArray(["SimSun", "Songti SC", "Noto Serif CJK SC", "serif"])
	var theme := Theme.new()
	theme.default_font = font
	theme.default_font_size = 18
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = theme
	add_child(root)
	# 准星：一个暗淡的小点
	cross = ColorRect.new()
	cross.color = Color(1, 1, 1, 0.45)
	_center(cross, Vector2(3, 3), Vector2.ZERO)
	root.add_child(cross)
	# 动作提示：[E] 拾取
	prompt_box = HBoxContainer.new()
	prompt_box.add_theme_constant_override("separation", 8)
	prompt_box.anchor_left = 0.5
	prompt_box.anchor_right = 0.5
	prompt_box.anchor_top = 0.5
	prompt_box.anchor_bottom = 0.5
	prompt_box.offset_left = -150
	prompt_box.offset_right = 150
	prompt_box.offset_top = 46
	prompt_box.alignment = BoxContainer.ALIGNMENT_CENTER
	prompt_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(prompt_box)
	var keybg := PanelContainer.new()
	var ks := StyleBoxFlat.new()
	ks.bg_color = Color(0.9, 0.88, 0.82, 0.85)
	ks.set_corner_radius_all(3)
	ks.content_margin_left = 7
	ks.content_margin_right = 7
	ks.content_margin_top = 1
	ks.content_margin_bottom = 1
	keybg.add_theme_stylebox_override("panel", ks)
	prompt_box.add_child(keybg)
	prompt_key = Label.new()
	prompt_key.add_theme_font_size_override("font_size", 15)
	prompt_key.add_theme_color_override("font_color", Color(0.08, 0.08, 0.08))
	keybg.add_child(prompt_key)
	prompt_label = _label(prompt_box, 17, Color(0.92, 0.9, 0.86, 0.95))
	prompt_box.visible = false
	# 消息：屏幕下方一行，几秒后淡出（半透明底条）
	msg_bg = ColorRect.new()
	msg_bg.color = Color(0, 0, 0, 0.45)
	msg_bg.anchor_left = 0.5
	msg_bg.anchor_right = 0.5
	msg_bg.anchor_top = 1.0
	msg_bg.anchor_bottom = 1.0
	msg_bg.offset_left = -440
	msg_bg.offset_right = 440
	msg_bg.offset_top = -156
	msg_bg.offset_bottom = -104
	msg_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	msg_bg.modulate.a = 0.0
	root.add_child(msg_bg)
	msg_label = _label(root, 20, Color(0.92, 0.9, 0.86))
	msg_label.anchor_left = 0.5
	msg_label.anchor_right = 0.5
	msg_label.anchor_top = 1.0
	msg_label.anchor_bottom = 1.0
	msg_label.offset_left = -520
	msg_label.offset_right = 520
	msg_label.offset_top = -164
	msg_label.offset_bottom = -104
	msg_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	msg_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	msg_label.modulate.a = 0.0
	msg_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# 地名：进新区域时淡入
	room_label = _label(root, 24, Color(0.9, 0.86, 0.78))
	room_label.anchor_left = 0.5
	room_label.anchor_right = 0.5
	room_label.offset_left = -300
	room_label.offset_right = 300
	room_label.offset_top = 70
	room_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	room_label.modulate.a = 0.0
	# 计时（只在守点时出现）
	timer_label = _label(root, 20, Color(0.95, 0.85, 0.7))
	timer_label.anchor_left = 0.5
	timer_label.anchor_right = 0.5
	timer_label.offset_left = -200
	timer_label.offset_right = 200
	timer_label.offset_top = 24
	timer_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	timer_label.visible = false
	# 操作说明：开局显示几秒，之后 F1 呼出
	help_label = _label(root, 15, Color(0.85, 0.83, 0.78, 0.7))
	help_label.anchor_top = 1.0
	help_label.anchor_bottom = 1.0
	help_label.offset_left = 24
	help_label.offset_top = -96
	help_label.text = "WASD 移动　Shift 跑　Ctrl 蹲　E 交互　Tab 背包"
	help_label.visible = false
	# 俯视图提示
	map_hint = _label(root, 18, Color(0.9, 0.9, 0.9))
	map_hint.anchor_left = 0.5
	map_hint.anchor_right = 0.5
	map_hint.offset_left = -300
	map_hint.offset_right = 300
	map_hint.offset_top = 16
	map_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	map_hint.visible = false
	_build_menu()
	_build_popup()
	_build_keypad()
	_build_title()
	end_card = _label(root, 40, Color(0.92, 0.88, 0.8))
	_center(end_card, Vector2(800, 120), Vector2.ZERO)
	end_card.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	end_card.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	end_card.visible = false
	Game.message.connect(_on_message)
	Game.inventory_changed.connect(_refresh)
	Game.state_changed.connect(_refresh)
	_refresh()


func _center(c: Control, size: Vector2, off: Vector2) -> void:
	c.anchor_left = 0.5
	c.anchor_right = 0.5
	c.anchor_top = 0.5
	c.anchor_bottom = 0.5
	c.offset_left = -size.x / 2.0 + off.x
	c.offset_right = size.x / 2.0 + off.x
	c.offset_top = -size.y / 2.0 + off.y
	c.offset_bottom = size.y / 2.0 + off.y
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _label(parent: Control, size: int, col: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.7))
	l.add_theme_constant_override("shadow_offset_x", 1)
	l.add_theme_constant_override("shadow_offset_y", 1)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


func _panel_style(bg: Color, border := Color(0, 0, 0, 0)) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1 if border.a > 0 else 0)
	sb.set_content_margin_all(28)
	return sb


func _build_menu() -> void:
	menu = PanelContainer.new()
	menu.add_theme_stylebox_override("panel", _panel_style(Color(0.03, 0.03, 0.035, 0.88)))
	menu.set_anchors_preset(Control.PRESET_FULL_RECT)
	menu.visible = false
	root.add_child(menu)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 18)
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	menu.add_child(vb)
	obj_label = _label(vb, 20, Color(0.88, 0.8, 0.62))
	obj_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var cap := _label(vb, 15, Color(0.6, 0.58, 0.55))
	cap.text = "物品"
	cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var cc := CenterContainer.new()
	vb.add_child(cc)
	slots = GridContainer.new()
	slots.columns = 4
	slots.add_theme_constant_override("h_separation", 8)
	slots.add_theme_constant_override("v_separation", 8)
	cc.add_child(slots)
	inv_label = _label(vb, 1, Color(0, 0, 0, 0))   # 只给盲测接口读文字用
	var hint := _label(vb, 14, Color(0.5, 0.5, 0.5))
	hint.text = "Tab 关闭"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


func _build_popup() -> void:
	popup = PanelContainer.new()
	popup.add_theme_stylebox_override("panel", _panel_style(Color(0.86, 0.83, 0.75, 0.97)))
	_center(popup, Vector2(620, 420), Vector2.ZERO)
	popup.visible = false
	root.add_child(popup)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 14)
	popup.add_child(vb)
	popup_title = Label.new()
	popup_title.add_theme_font_override("font", serif)
	popup_title.add_theme_font_size_override("font_size", 22)
	popup_title.add_theme_color_override("font_color", Color(0.15, 0.12, 0.1))
	vb.add_child(popup_title)
	popup_text = Label.new()
	popup_text.add_theme_font_override("font", serif)
	popup_text.add_theme_font_size_override("font_size", 19)
	popup_text.add_theme_color_override("font_color", Color(0.2, 0.17, 0.14))
	popup_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	popup_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(popup_text)
	var hint := Label.new()
	hint.text = "E / Esc"
	hint.add_theme_font_size_override("font_size", 13)
	hint.add_theme_color_override("font_color", Color(0.45, 0.42, 0.38))
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	vb.add_child(hint)


func _build_keypad() -> void:
	code_panel = PanelContainer.new()
	code_panel.add_theme_stylebox_override("panel", _panel_style(Color(0.08, 0.08, 0.09, 0.95), Color(0.3, 0.3, 0.3)))
	_center(code_panel, Vector2(300, 380), Vector2.ZERO)
	code_panel.visible = false
	code_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(code_panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	code_panel.add_child(vb)
	var ct := _label(vb, 16, Color(0.75, 0.72, 0.66))
	ct.text = "四位数字锁"
	ct.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	code_display = _label(vb, 34, Color(0.8, 0.95, 0.8))
	code_display.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	vb.add_child(grid)
	for k in ["1", "2", "3", "4", "5", "6", "7", "8", "9", "清除", "0", "确定"]:
		var b := Button.new()
		b.text = k
		b.custom_minimum_size = Vector2(70, 52)
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(_key_pressed.bind(k))
		grid.add_child(b)
	var hint := _label(vb, 13, Color(0.5, 0.5, 0.5))
	hint.text = "数字键输入　Enter 确定　Esc 离开"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


func _build_title() -> void:
	title = VBoxContainer.new()
	_center(title, Vector2(900, 160), Vector2(0, -60))
	title.alignment = BoxContainer.ALIGNMENT_CENTER
	root.add_child(title)
	var t1 := _label(title, 38, Color(0.92, 0.88, 0.8))
	t1.text = "灰港自然历史博物馆"
	t1.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var t2 := _label(title, 18, Color(0.7, 0.66, 0.6))
	t2.text = "闭馆之夜"
	t2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var tw := create_tween()
	tw.tween_interval(2.5)
	tw.tween_property(title, "modulate:a", 0.0, 1.5)


func _key_pressed(k: String) -> void:
	if k == "清除":
		code_buf = ""
	elif k == "确定":
		submit_code(code_buf)
		return
	elif code_buf.length() < 4:
		code_buf += k
	code_display.text = (code_buf + "____").substr(0, 4)


var _msg_queue: Array = []
var _msg_shown := 0.0


func _on_message(t: String) -> void:
	_msg_queue.append(t)
	if _msg_queue.size() > 6:
		_msg_queue.pop_front()


func _pump_messages(d: float) -> void:
	_msg_shown += d
	if _msg_queue.is_empty() or Game.ui_open and not code_panel.visible and not Game.autotest:
		return
	if _msg_t > 0.0 and _msg_shown < 2.2:
		return
	var t: String = _msg_queue.pop_front()
	_msg_shown = 0.0
	msg_label.text = t
	msg_label.modulate.a = 1.0
	msg_bg.modulate.a = 1.0
	_msg_t = 3.0 + t.length() * 0.06


func _refresh() -> void:
	obj_label.text = Game.objective()
	var inv := PackedStringArray(Game.inventory)
	inv_label.text = "背包：" + ("、".join(inv) if inv.size() > 0 else "（空）")
	if slots == null:
		return
	for c in slots.get_children():
		c.queue_free()
	for i in maxi(8 + 2 * int(Game.flags.get("pouch", 0)), inv.size()):
		var slot := PanelContainer.new()
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.12, 0.12, 0.13, 0.9)
		sb.border_color = Color(0.35, 0.33, 0.3)
		sb.set_border_width_all(1)
		sb.set_content_margin_all(6)
		slot.add_theme_stylebox_override("panel", sb)
		slot.custom_minimum_size = Vector2(130, 70)
		var l := Label.new()
		l.text = inv[i] if i < inv.size() else ""
		l.add_theme_font_size_override("font_size", 15)
		l.add_theme_color_override("font_color", Color(0.9, 0.88, 0.82))
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		slot.add_child(l)
		slots.add_child(slot)
	if Game.won:
		end_card.text = "离开了博物馆"
		end_card.visible = true


var map_panel: Control
var seen_doors := {}
var walked := {}
var _seen_t := 0.0


func toggle_map() -> void:
	if popup.visible or code_panel.visible or menu.visible:
		return
	if map_panel == null:
		map_panel = load("res://scripts/map_view.gd").new()
		map_panel.hud = self
		map_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
		add_child(map_panel)
		map_panel.visible = false
	map_panel.visible = not map_panel.visible
	map_panel.floor_key = Game.player.floor_name()
	map_panel.queue_redraw()
	Game.ui_open = map_panel.visible


## 走过的房间、看到过的锁（8 m 内、在视野里、没有墙挡）
func _track_map(d: float, p, fk: String) -> void:
	_seen_t -= d
	if _seen_t > 0.0 or Game.level == null:
		return
	_seen_t = 0.3
	for r in Game.level.rooms:
		if r.floor == fk and Game.level._inside(r.shape, Vector2(p.global_position.x, p.global_position.z)):
			walked[r.floor + r.key] = true
	var eye: Vector3 = p.cam.global_position
	for door in Game.level.doors.values():
		if seen_doors.has(door.id) or door.floor_key != fk:
			continue
		var c: Vector3 = door.global_position + Vector3(0, 1.2, 0)
		if eye.distance_to(c) > 14.0 or (c - eye).normalized().dot(-p.cam.global_transform.basis.z) < 0.5:
			continue
		var q := PhysicsRayQueryParameters3D.create(eye, c, 1)
		var hit: Dictionary = p.get_world_3d().direct_space_state.intersect_ray(q)
		if hit.is_empty() or hit.position.distance_to(c) < 0.8:
			seen_doors[door.id] = true


func toggle_menu() -> void:
	if popup.visible or code_panel.visible:
		return
	menu.visible = not menu.visible
	_refresh()
	Game.ui_open = menu.visible


func show_text(t: String, body: String) -> void:
	popup_title.text = t
	popup_text.text = body
	popup.visible = true
	Game.ui_open = true


func close_popup() -> void:
	popup.visible = false
	code_panel.visible = false
	code_target = null
	Game.ui_open = false
	if not Game.autotest and Game.shots_dir == "" and Game.agent_dir == "":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func open_code(target) -> void:
	code_target = target
	code_buf = ""
	code_display.text = "____"
	code_panel.visible = true
	Game.ui_open = true
	if not Game.autotest and Game.agent_dir == "":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func submit_code(s: String) -> void:
	var t = code_target
	close_popup()
	if t == null:
		return
	if s == str(t.cfg.code):
		Game.msg("咔哒一声，箱子开了。" + str(t.cfg.get("note", "")))
		Game.add_item(t.cfg.give)
		t._finish()
	else:
		Game.msg("拨盘转回了原位。打不开。")


func _unhandled_input(e: InputEvent) -> void:
	if code_panel.visible and e is InputEventKey and e.pressed:
		var kc: int = e.keycode
		if kc >= KEY_0 and kc <= KEY_9:
			_key_pressed(str(kc - KEY_0))
		elif kc == KEY_BACKSPACE:
			_key_pressed("清除")
		elif kc == KEY_ENTER or kc == KEY_KP_ENTER:
			_key_pressed("确定")
		elif kc == KEY_ESCAPE:
			close_popup()
		get_viewport().set_input_as_handled()
		return
	if popup.visible and (e.is_action_pressed("interact") or e.is_action_pressed("ui_cancel")):
		close_popup()
		get_viewport().set_input_as_handled()
	elif e.is_action_pressed("gamemap") or (map_panel and map_panel.visible and e.is_action_pressed("ui_cancel")):
		toggle_map()
		get_viewport().set_input_as_handled()
	elif e.is_action_pressed("inventory"):
		toggle_menu()
		get_viewport().set_input_as_handled()
	elif menu.visible and e.is_action_pressed("ui_cancel"):
		toggle_menu()
		get_viewport().set_input_as_handled()


func _process(d: float) -> void:
	_help_t -= d
	if _help_t <= 0.0 and _help_t > -1.0 and help_label.visible:
		help_label.visible = false
		_help_t = -2.0
	_pump_messages(d)
	if _msg_t > 0.0:
		_msg_t -= d
		if _msg_t < 0.8:
			msg_label.modulate.a = max(_msg_t / 0.8, 0.0)
			msg_bg.modulate.a = msg_label.modulate.a
	var p = Game.player
	if p == null:
		return
	var fk: String = p.floor_name()
	_track_map(d, p, fk)
	var rn := ""
	if Game.level:
		rn = Game.level.room_at(p.global_position, fk)
	if rn == "化石大厅（挑空）":
		rn = "化石栈道"
	var area: String = rn if rn != "" and rn != "通道" else _area
	if "（" in area:
		area = area.substr(0, area.find("（"))
	if area == "下B1" or area == "上1F":
		area = "地下楼梯"
	if area != _area and area != "":
		_area = area
		room_label.text = area.replace("2F ", "二层")
		if not _visited.has(area):
			_visited[area] = true
			if Game.shots_dir == "":
				_area_t = 2.5
	if _area_t > 0.0:
		_area_t -= d
		room_label.modulate.a = clamp(min(3.0 - _area_t, _area_t) / 0.6, 0.0, 1.0)
	var pr := ""
	if p.focus and not Game.ui_open:
		pr = p.focus.get_prompt(p)
	if pr != "" and ":" in pr:
		var parts := pr.split(":", true, 1)
		prompt_key.text = parts[0]
		prompt_label.text = parts[1]
		prompt_box.visible = true
	else:
		prompt_label.text = ""
		prompt_box.visible = false
	cross.visible = not Game.ui_open
	if Game.hold_time_left > 0.0:
		timer_label.visible = true
		var s := int(ceil(Game.hold_time_left))
		timer_label.text = "货梯　%d:%02d" % [s / 60, s % 60]
	else:
		timer_label.visible = false
