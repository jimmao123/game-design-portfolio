extends Node3D
## 入口：建关卡、放玩家、HUD、俯视图；命令行 -- --autotest 跑自动通关，-- --shots=目录 出截图。

var builder: LevelBuilder
var player: Player
var hud: HUD
var env: Environment
var map_mode := false
var map_cam: Camera3D
var map_floor := "1F"
var marker: MeshInstance3D
var fullbright := false
var debug_vis := false


func _init() -> void:
	_bind("move_forward", [KEY_W, KEY_UP])
	_bind("move_back", [KEY_S, KEY_DOWN])
	_bind("move_left", [KEY_A, KEY_LEFT])
	_bind("move_right", [KEY_D, KEY_RIGHT])
	_bind("run", [KEY_SHIFT])
	_bind("crouch", [KEY_CTRL])
	_bind("crouch_toggle", [KEY_C])
	_bind("interact", [KEY_E])
	_bind("map", [KEY_F5])
	_bind("gamemap", [KEY_M])
	_bind("help", [KEY_F1])
	_bind("fullbright", [KEY_F2])
	_bind("debugvis", [KEY_F3])
	_bind("gridtoggle", [KEY_F4])
	_bind("inventory", [KEY_TAB, KEY_I])
	_bind("floor_up", [KEY_PAGEUP])
	_bind("floor_down", [KEY_PAGEDOWN])


func _bind(action: String, keys: Array) -> void:
	if InputMap.has_action(action):
		return
	InputMap.add_action(action)
	for k in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = k
		InputMap.action_add_event(action, ev)


func _ready() -> void:
	var t0 := Time.get_ticks_msec()
	var txt := FileAccess.get_file_as_string("res://data/level.json")
	var data = JSON.parse_string(txt)
	builder = LevelBuilder.new()
	builder.name = "Level"
	add_child(builder)
	Game.level = builder
	await builder.build(data)
	print("[BUILD] level built in %d ms" % (Time.get_ticks_msec() - t0))
	_setup_env()
	player = Player.new()
	player.name = "Player"
	add_child(player)
	var st: Dictionary = data.start
	player.global_position = Vector3(st.x, float(data.levels[st.floor]) + 0.05, st.y)
	player.set_yaw_deg(float(st.yaw))
	Game.player = player
	hud = HUD.new()
	add_child(hud)
	Game.hud = hud
	map_cam = Camera3D.new()
	map_cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	map_cam.size = 45.0
	map_cam.far = 400.0
	map_cam.rotation_degrees = Vector3(-90, 0, 0)
	add_child(map_cam)
	marker = MeshInstance3D.new()
	var pm := PrismMesh.new()
	pm.size = Vector3(1.6, 2.2, 0.4)
	marker.mesh = pm
	var mm := StandardMaterial3D.new()
	mm.albedo_color = Color(0.1, 1.0, 0.3)
	mm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	marker.material_override = mm
	marker.visible = false
	add_child(marker)
	if Game.shots_dir != "" or Game.agent_dir != "" or Game.autotest:
		hud.title.visible = false
	if Game.agent_dir != "":
		var ag = load("res://scripts/agent_play.gd").new()
		ag.name = "AgentPlay"
		add_child(ag)
	elif Game.autotest:
		var bot = load("res://scripts/bot.gd").new()
		bot.name = "Bot"
		add_child(bot)
	elif Game.fuzz:
		add_child(load("res://scripts/fuzz.gd").new())
	elif Game.shots_dir != "":
		_run_shots()
	else:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _setup_env() -> void:
	var we := WorldEnvironment.new()
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.02, 0.02, 0.025)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.72, 0.66, 0.62)
	env.ambient_light_energy = 0.14
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	we.environment = env
	add_child(we)


func _set_fullbright(on: bool) -> void:
	fullbright = on
	env.ambient_light_energy = 1.25 if on else 0.14


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and not Game.ui_open and not Game.autotest:
		if map_mode and (e.button_index == MOUSE_BUTTON_WHEEL_UP or e.button_index == MOUSE_BUTTON_WHEEL_DOWN):
			map_cam.size = clamp(map_cam.size * (0.9 if e.button_index == MOUSE_BUTTON_WHEEL_UP else 1.1), 10.0, 120.0)
		elif Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if e.is_action_pressed("ui_cancel") and not Game.ui_open:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if e.is_action_pressed("map") and not Game.ui_open:
		_set_map(not map_mode, player.floor_name())
	if map_mode and e.is_action_pressed("floor_up"):
		_set_map(true, {"B1": "1F", "1F": "2F", "2F": "2F"}[map_floor])
	if map_mode and e.is_action_pressed("floor_down"):
		_set_map(true, {"B1": "B1", "1F": "B1", "2F": "1F"}[map_floor])
	if e.is_action_pressed("fullbright"):
		_set_fullbright(not fullbright)
	if e.is_action_pressed("debugvis"):
		debug_vis = not debug_vis
		for n in get_tree().get_nodes_in_group("debug_vis"):
			n.visible = debug_vis
	if e.is_action_pressed("gridtoggle"):
		var steps := [0.35, 0.0, 0.8]
		var i := steps.find(builder.grid_strength)
		builder.set_grid_strength(steps[(i + 1) % steps.size()])
		Game.msg("墙地网格：%s" % ["淡", "关", "强"][(i + 1) % steps.size()])
	if e.is_action_pressed("help"):
		hud.help_label.visible = not hud.help_label.visible


func _set_map(on: bool, fk: String) -> void:
	map_mode = on
	map_floor = fk
	var order := ["B1", "1F", "2F"]
	for n in get_tree().get_nodes_in_group("ceiling"):
		n.visible = not on
	for n in get_tree().get_nodes_in_group("map_label"):
		n.visible = on and n.get_parent() == builder.floor_roots[fk]
	for k in order:
		builder.floor_roots[k].visible = (not on) or k == fk
	map_cam.current = on
	player.cam.current = not on
	marker.visible = on
	hud.map_hint.visible = on
	hud.map_hint.text = "俯视图 · %s（PgUp/PgDn 换层，滚轮缩放，M 返回）" % fk
	env.ambient_light_energy = 1.25 if (on or fullbright) else 0.14


func _process(_d: float) -> void:
	if map_mode and Game.shots_dir == "":
		var p := player.global_position
		var lvl := float(builder.levels[map_floor])
		map_cam.global_position = Vector3(p.x, lvl + 40.0, p.z)
		marker.global_position = Vector3(p.x, lvl + 3.0, p.z)
		marker.rotation = Vector3(-PI / 2.0, player.yaw, 0)


# ------------------------------------------------------------------ 截图（验证用）
func _run_shots() -> void:
	DirAccess.make_dir_recursive_absolute(Game.shots_dir)
	await get_tree().process_frame
	await get_tree().process_frame
	for fk in ["B1", "1F", "2F"]:
		_set_map(true, fk)
		map_cam.size = 54.0
		var lvl := float(builder.levels[fk])
		await get_tree().process_frame
		map_cam.global_position = Vector3(1.5, lvl + 40.0, 5.0)
		marker.visible = false
		for i in 4:
			await get_tree().process_frame
		_save(Game.shots_dir + "/top_%s.png" % fk)
	_set_map(false, "1F")
	_set_fullbright(false)
	if OS.get_cmdline_user_args().has("--power"):   # 通电后的样子
		for w in ["west", "east", "b1"]:
			Game.set_power(w)
	var views := [
		["fp_start", Vector3(-12.4, 0, 21.6), -90.0, -5.0],
		["fp_corridor", Vector3(-8.5, 0, 21.9), -90.0, 0.0],
		["fp_calcified", Vector3(38.4, 0, 3.7), -90.0, 0.0],
		["fp_bird_e", Vector3(-31.6, 5, 3.0), 90.0, 0.0],
		["fp_taxi_s", Vector3(-24.0, 0, -7.4), -40.0, 0.0],
		["fp_insect", Vector3(-37.2, 5, 9.0), -110.0, 0.0],
		["fp_restore2", Vector3(39.5, 5, -3.6), 0.0, 0.0],
		["fp_gen2", Vector3(8.6, -4.5, 1.5), -60.0, 0.0],
		["fp_spec_end", Vector3(-34.0, 0, 6.0), 90.0, 0.0],
		["fp_ticket2", Vector3(0, 0, 16.0), 0.0, 0.0],
		["fp_nichemouth", Vector3(-37.8, 0, 0.5), -90.0, 0.0],
		["fp_proj", Vector3(13.6, 5, -1.4), -120.0, 0.0],
		["fp_stair_exit2", Vector3(41.2, 5, 6.0), 0.0, 0.0],
		["fp_b1stairdoor", Vector3(1.0, -4.5, 1.2), 180.0, 0.0],
		["fp_gallery", Vector3(28.2, 5, 3.6), -60.0, -14.0],
		["fp_gallery_e", Vector3(39.4, 5, 0.6), 80.0, -14.0],
		["fp_shiphall", Vector3(27.8, 0, -3.6), -60.0, 18.0],
		["fp_officewin", Vector3(31.0, 5, -6.4), 180.0, -8.0],
		["fp_taxi", Vector3(-26.4, 0, -10.0), -90.0, 0.0],
		["fp_ocean_se", Vector3(22, 0, 1.0), -130.0, 25.0],
		["fp_ocean_w", Vector3(16, 0, 0.0), 90.0, 15.0],
		["fp_cabin", Vector3(40.4, 0, 0.0), -90.0, 0.0],
		["fp_cabin_out", Vector3(41.4, 0, 3.8), 0.0, 0.0],
		["fp_gear", Vector3(-12, 0, -14.0), 180.0, -5.0],
		["fp_stair_top", Vector3(-3.2, 5, -8.4), 180.0, 0.0],
		["fp_staffz", Vector3(0.8, 0, 23.7), -90.0, 0.0],
		["fp_cloakwin", Vector3(-2.6, 0, 18.4), 0.0, 0.0],
		["fp_spec_s", Vector3(-37.2, 0, 6.4), 0.0, 0.0],
		["fp_spec_n", Vector3(-37.2, 0, -8.6), 180.0, 0.0],
		["fp_niche", Vector3(-35.6, 0, 0.5), -90.0, 0.0],
		["fp_duct", Vector3(-30.2, -4.5, 7.8), -90.0, 0.0],
		["fp_ring_e", Vector3(9.6, 5, 0.0), 90.0, -18.0],
		["fp_e2f_west", Vector3(38.0, 5, 3.8), 90.0, 0.0],
		["fp_freight_w", Vector3(15.0, -5.04, 13.0), -90.0, 0.0],
		["fp_ticket", Vector3(4.5, 0, 14.5), 75.0, 0.0],
		["fp_rotunda", Vector3(0, 0, 8.0), 0.0, 8.0],
		["fp_rotunda_w", Vector3(1.0, 0, 7.5), 55.0, 3.0],
		["fp_fossil", Vector3(-12, 0, 6), 60.0, 12.0],
		["fp_zombie", Vector3(5.0, 0, 13.6), 60.0, -3.0],
		["fp_cafe", Vector3(35.4, 0, -8.6), 135.0, -28.0],
		["fp_calc", Vector3(20, 5, 1.2), 0.0, -5.0],
		["fp_crowbar", Vector3(10, 0, 19.4), 0.0, -22.0],
		["fp_walkway", Vector3(-28, 5, -3), -90.0, -12.0],
		["fp_ocean", Vector3(12, 0, 0), -90.0, 0.0],
		["fp_ship", Vector3(28, 0, 3.5), -80.0, 0.0],
		["fp_stair_w", Vector3(-27.5, 0, -7.6), 90.0, 18.0],
		["fp_stair_w2f", Vector3(-27.6, 5, -5.0), 90.0, -20.0],
		["fp_stair_e", Vector3(41.6, 0, 6.0), 135.0, 12.0],
		["fp_east2f", Vector3(39.5, 5, 4.0), 0.0, 0.0],
		["fp_b1steps", Vector3(13.0, -4.5, 3.6), 180.0, -8.0],
		["fp_archive", Vector3(-34.6, 5, -8.6), 70.0, 0.0],
		["fp_lecture", Vector3(14, 5, 3), -60.0, 0.0],
		["fp_b1", Vector3(-20, -4.5, 4), -90.0, 0.0],
		["fp_dock", Vector3(33.5, -4.5, 13), -110.0, 5.0],
		["fp_rot_stair", Vector3(2.5, 0, 2.5), 48.0, 12.0],
		["fp_ship_bow", Vector3(27.7, 0, 0.0), -90.0, 0.0],
		["fp_genwin", Vector3(12, -4.5, 4.6), 0.0, 0.0],
		["fp_coldwin", Vector3(13.0, -5.04, 8.5), -90.0, -5.0],
		["fp_packing", Vector3(-9.5, 0, -15.2), 90.0, 0.0],
		["fp_hull", Vector3(31.4, 0, 0.5), -95.0, 0.0],
		["fp_kitchen", Vector3(30.4, 0, -10.4), 95.0, 0.0],
		["fp_restore", Vector3(37.8, 5, -4.2), -60.0, 0.0],
		["fp_receiving", Vector3(44.0, -5.04, -9.4), 160.0, 0.0],
		["fp_freight", Vector3(29.0, -5.04, -3.6), 180.0, 0.0],
		["fp_dome", Vector3(0.0, 0, 8.0), 0.0, 42.0],
		["fp_genroom", Vector3(8.6, -4.5, 1.5), -70.0, 0.0],
		["fp_storage", Vector3(-28.8, -4.5, 4.0), 90.0, 0.0],
		["fp_bird", Vector3(-31.8, 5, 3.0), 90.0, 0.0],
		["fp_bird2", Vector3(-44.0, 5, 7.2), -55.0, 3.0],
		["fp_fossil_s", Vector3(-10.6, 0, -0.5), 88.0, 2.0],
		["fp_booth", Vector3(-6.6, 0, 13.0), 95.0, 0.0],
		["fp_rare", Vector3(-38.9, 0, -6.2), 90.0, 0.0],
		["fp_b1door", Vector3(0.0, -4.5, 3.3), 180.0, 0.0],
		["fp_rot_pow", Vector3(0.0, 0, 8.0), 0.0, 14.0],
		["fp_lecture_w", Vector3(13.8, 5, 0.8), -75.0, 2.0],
		["fp_break", Vector3(8.4, 0, -15.2), -90.0, 0.0],
		["fp_boiler", Vector3(-11.6, -4.5, 4.0), 100.0, 0.0],
		["fp_boiler2", Vector3(-19.6, -4.5, 7.4), -75.0, 0.0],
		["fp_gift", Vector3(10.0, 0, 20.4), 10.0, -3.0],
		["fp_lecture_u", Vector3(14.0, 5, 0.0), -100.0, 0.0],
		["fp_dock2", Vector3(33.0, -5.04, 13.0), -120.0, 3.0],
		["fp_dock3", Vector3(46.0, -5.04, 22.6), 60.0, 3.0],
		["fp_anchor", Vector3(27.5, 0, 3.6), -60.0, 6.0],
		["fp_fossil_in", Vector3(-10.5, 0, 0.3), 95.0, 6.0],
		["fp_darkroom", Vector3(-38.9, 0, -2.6), 167.0, -30.0],
		["fp_backhall", Vector3(-20.0, 0, -15.2), -90.0, 0.0],
		["fp_b1mid", Vector3(-24.0, -4.5, 4.0), -90.0, 0.0],
	]
	for v in views:
		player.global_position = v[1] + Vector3(0, 0.05, 0)
		player.set_yaw_deg(v[2])
		player.pitch = deg_to_rad(v[3])
		player.cam.rotation.x = player.pitch
		for i in 6:
			await get_tree().process_frame
		_save(Game.shots_dir + "/%s.png" % v[0])
	_set_fullbright(true)
	for v in [["fb_fossil", Vector3(-12, 0, 6), 60.0, 12.0], ["fb_ship", Vector3(28, 0, 3.5), -80.0, 0.0]]:
		player.global_position = v[1] + Vector3(0, 0.05, 0)
		player.set_yaw_deg(v[2])
		player.pitch = deg_to_rad(v[3])
		player.cam.rotation.x = player.pitch
		for i in 6:
			await get_tree().process_frame
		_save(Game.shots_dir + "/%s.png" % v[0])
	print("[SHOTS] done")
	get_tree().quit(0)


func _save(path: String) -> void:
	var img := get_viewport().get_texture().get_image()
	img.save_png(path)
	print("[SHOTS] ", path)
