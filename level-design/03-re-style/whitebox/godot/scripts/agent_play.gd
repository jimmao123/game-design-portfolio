extends Node
## 盲测接口：外部测试者只能看第一人称截图和屏幕文字，只能发玩家能做的动作。
## 通过目录里的 cmd.json / obs.json 通信；每步写截图 shot_<id>.png，并把完整状态记到 log.jsonl（只给分析用，测试者看不到）。
## 启动：godot --path . --windowed --resolution 960x540 -- --agent=<目录>

var dir := ""
var last_id := -1
var busy := false
var p
var B
var msg_seen := 0
var t := 0.0


func _ready() -> void:
	dir = Game.agent_dir
	DirAccess.make_dir_recursive_absolute(dir)
	p = Game.player
	B = Game.level
	p.bot_active = true
	p.bot_run = false
	Engine.max_fps = 30
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(Vector2i(1024, 576))
	if Game.hud:
		Game.hud.help_label.visible = false
	for i in 10:
		await get_tree().process_frame
	_apply_checkpoint(Game.checkpoint)
	for i in 30:
		await get_tree().process_frame
	await _write_obs({"id": 0, "act": "start"}, {"ok": true, "info": "游戏开始"})
	last_id = 0


# 盲测存档点：直接从第二次 / 第三次探索开头开始，覆盖后半关
const CHECKPOINTS := {
	"east": {"items": ["员工钥匙", "撬棍", "手枪弹 ×4", "绿卡"], "power": ["west"],
		"doors": ["d_security", "d_cloak", "d_gift_staff", "d_gift_shutter", "d_ticket_boards", "d_fossil_west",
			"d_storage_boards", "d_darkroom", "d_taxidermy", "d_taxidermy_back", "d_green", "d_stair_2f", "d_bird_w",
			"d_mail_back", "d_mail_front"],
		"picked": ["key_staff", "key_crowbar", "ammo_storage", "key_green"],
		"pos": Vector3(0, 0, 6.5), "yaw": 0.0},
	"third": {"items": ["员工钥匙", "撬棍", "手枪弹 ×4", "绿卡", "蓝卡", "霰弹枪", "曲柄", "展柜钥匙"], "power": ["west", "east"],
		"doors": ["d_security", "d_cloak", "d_gift_staff", "d_gift_shutter", "d_ticket_boards", "d_fossil_west",
			"d_storage_boards", "d_darkroom", "d_taxidermy", "d_taxidermy_back", "d_green", "d_stair_2f", "d_bird_w",
			"d_mail_back", "d_mail_front", "d_ship", "d_cafe_boards", "d_blue", "d_eaststair_2f", "d_restore_s", "d_lecture_e"],
		"picked": ["key_staff", "key_crowbar", "ammo_storage", "key_green", "weapon_shotgun", "key_crank", "key_showcase", "key_fuse"],
		"safe": true, "pos": Vector3(40.5, 5, -6.5), "yaw": 90.0},
	# 最后一段：金卡和启动钥匙已到手，从暗房存档室开始（地下库房 → 发电机 → 守点，此前没有盲测员走到过）
	"final": {"items": ["手枪弹 ×4", "霰弹枪", "曲柄", "展柜钥匙", "启动钥匙", "金卡"], "power": ["west", "east"],
		"doors": ["d_security", "d_cloak", "d_gift_staff", "d_gift_shutter", "d_ticket_boards", "d_fossil_west",
			"d_storage_boards", "d_darkroom", "d_taxidermy", "d_taxidermy_back", "d_green", "d_stair_2f", "d_bird_w",
			"d_mail_back", "d_mail_front", "d_ship", "d_cafe_boards", "d_blue", "d_eaststair_2f", "d_restore_s", "d_lecture_e",
			"d_archive_crank", "d_archive_push"],
		"picked": ["key_staff", "key_crowbar", "ammo_storage", "key_green", "weapon_shotgun", "key_crank", "key_showcase", "key_fuse", "key_start", "key_gold"],
		"flags": ["read_restore_log", "read_guide_map"],
		"safe": true, "pos": Vector3(-39.9, 0, -1.2), "yaw": -90.0},
}


func _apply_checkpoint(name: String) -> void:
	if not CHECKPOINTS.has(name):
		return
	var c: Dictionary = CHECKPOINTS[name]
	for it in c.items:
		Game.inventory.append(it)
	for pid in c.picked:
		if B.items.has(pid):
			B.items[pid]._finish()
	if c.get("safe", false):
		B.items["safe"]._finish()
	for did in c.doors:
		if B.doors.has(did):
			B.doors[did].open()
	for fl in c.get("flags", []):
		Game.flags[fl] = true
	for w in c.power:
		Game.set_power(w)
		for it in B.items.values():
			if it.kind == "power" and it.cfg.power == w and it.status_light:
				it.status_light.light_color = Color(0.2, 1.0, 0.3)
				it.status_light.light_energy = 0.4
				it.status_light.omni_range = 1.5
	for r in B.rooms:
		var cx: float = B._center(r.shape).x
		var east_zone: bool = r.zone in ["new", "newst"]
		if r.floor == "1F" and (not east_zone or Game.power.east) or r.floor == "2F" and (cx < -9.0 and Game.power.west or Game.power.east and r.zone == "new"):
			if r.zone != "stair" and r.name != "通道" and not r.name in ["票务室", "咖啡厅", "器材室", "珍本室", "厨房", "员工休息室", "档案室", "下B1"]:
				Game.hud.walked[r.floor + r.key] = true
	Game.flags["read_guide_map"] = true
	Game.flags["corridor_fell"] = true
	p.global_position = c.pos + Vector3(0, 0.05, 0)
	p.yaw = deg_to_rad(c.yaw)
	Game.log_lines.clear()
	Game.inventory_changed.emit()
	print("[AGENT] checkpoint ", name)


func _process(delta: float) -> void:
	t += delta
	if busy:
		return
	var f := dir + "/cmd.json"
	if not FileAccess.file_exists(f):
		return
	var c = JSON.parse_string(FileAccess.get_file_as_string(f))
	if c == null or typeof(c) != TYPE_DICTIONARY or int(c.get("id", -1)) <= last_id:
		return
	last_id = int(c.id)
	busy = true
	var res = await _exec(c)
	await _write_obs(c, res)
	busy = false


func _dir_vec(name: String) -> Vector3:
	var fwd := Vector3(-sin(p.yaw), 0, -cos(p.yaw))
	var right := Vector3(cos(p.yaw), 0, -sin(p.yaw))
	match name:
		"forward":
			return fwd
		"back":
			return -fwd
		"left":
			return -right
		"right":
			return right
	return Vector3.ZERO


func _exec(c: Dictionary) -> Dictionary:
	var act: String = c.get("act", "")
	if Game.hud and Game.hud.menu.visible and act != "menu" and act != "observe":
		Game.hud.toggle_menu()
	match act:
		"menu":
			Game.hud.toggle_menu()
			return {"ok": true, "info": "打开了 Tab 菜单（再发一次 menu 收起）" if Game.hud.menu.visible else "收起了 Tab 菜单"}
		"turn":
			var deg := clampf(float(c.get("arg", 0)), -180, 180)
			p.yaw -= deg_to_rad(deg)
			return {"ok": true, "info": "转向 %+.0f°" % deg}
		"look":
			var deg := clampf(float(c.get("arg", 0)), -70, 70)
			p.pitch = deg_to_rad(deg)
			return {"ok": true, "info": "抬头/低头到 %+.0f°" % deg}
		"move":
			var parts := str(c.get("arg", "forward 2")).split(" ", false)
			var dname: String = parts[0] if parts.size() > 0 else "forward"
			var meters := clampf(float(parts[1]) if parts.size() > 1 else 2.0, 0.3, 10.0)
			var dv := _dir_vec(dname)
			if dv == Vector3.ZERO:
				return {"ok": false, "info": "方向只能是 forward / back / left / right"}
			var start: Vector3 = p.global_position
			var last: Vector3 = start
			var stall := 0.0
			var blocked := false
			var blocked_by := ""
			var limit := meters / (Player.CROUCH_SPEED if p.crouching else Player.WALK) + 2.0
			var tt := 0.0
			while true:
				p.bot_dir = _dir_vec(dname)
				await get_tree().physics_frame
				tt += 1.0 / 60.0
				var moved := Vector2(p.global_position.x - start.x, p.global_position.z - start.z).length()
				if moved >= meters:
					break
				var step := Vector2(p.global_position.x - last.x, p.global_position.z - last.z).length()
				stall = stall + 1.0 / 60.0 if step < 0.005 else 0.0
				last = p.global_position
				if stall > 0.4:
					blocked = true
					for ci in p.get_slide_collision_count():
						var cc = p.get_slide_collision(ci).get_collider()
						if cc and cc.has_meta("interact"):
							var who = cc.get_meta("interact")
							if is_instance_valid(who) and who.has_method("get_prompt") and "人影" in str(who.get_prompt(p)):
								blocked_by = "，被人影挡住了"
					break
				if tt > limit:
					break
			p.bot_dir = Vector3.ZERO
			for i in 6:
				await get_tree().physics_frame
			var d := Vector2(p.global_position.x - start.x, p.global_position.z - start.z).length()
			return {"ok": true, "info": "移动了 %.1f m%s" % [d, (blocked_by if blocked_by != "" else "，被挡住了") if blocked else ""]}
		"map":
			if Game.hud.map_panel != null and Game.hud.map_panel.visible and str(c.get("arg", "")) in ["up", "down"]:
				var fl: Array = ["B1", "1F", "2F"]
				var fi: int = clampi(fl.find(Game.hud.map_panel.floor_key) + (1 if str(c.arg) == "up" else -1), 0, 2)
				Game.hud.map_panel.floor_key = fl[fi]
				Game.hud.map_panel.queue_redraw()
				return {"ok": true, "info": "地图换到" + {"B1": "地下", "1F": "一层", "2F": "二层"}[fl[fi]]}
			Game.hud.toggle_map()
			var on: bool = Game.hud.map_panel != null and Game.hud.map_panel.visible
			return {"ok": true, "info": "打开了地图（再发一次 map 收起）" if on else "收起了地图"}
		"crouch":
			p.bot_crouch = str(c.get("arg", "on")) != "off"
			for i in 20:
				await get_tree().physics_frame
			if p.crouching and not p.bot_crouch:
				return {"ok": true, "info": "还蹲着（头顶太低，站不起来）"}
			return {"ok": true, "info": "蹲下了" if p.crouching else "站起来了"}
		"interact":
			if Game.ui_open:
				return {"ok": false, "info": "有窗口打开着，先 close（或用 code 输入密码）"}
			var before := Game.log_lines.size()
			var hit = p.try_interact()
			for i in 40:
				await get_tree().physics_frame
			if hit == null:
				return {"ok": false, "info": "准星前面没有可以调查的东西"}
			return {"ok": true, "info": "交互了"}
		"close":
			if Game.hud and Game.ui_open:
				Game.hud.close_popup()
				return {"ok": true, "info": "关闭了窗口"}
			return {"ok": false, "info": "没有打开的窗口"}
		"code":
			if Game.hud and Game.hud.code_panel.visible:
				Game.hud.submit_code(str(c.get("arg", "")))
				return {"ok": true, "info": "输入了 %s" % str(c.get("arg", ""))}
			return {"ok": false, "info": "没有打开的密码界面"}
		"wait":
			var s := clampf(float(c.get("arg", 1)), 0.5, 30.0)
			var n := int(s * 60)
			for i in n:
				await get_tree().physics_frame
			return {"ok": true, "info": "等了 %.0f 秒" % s}
		"observe":
			return {"ok": true, "info": "观察"}
	return {"ok": false, "info": "未知动作。可用：turn / look / move / crouch / interact / close / code / wait / observe"}


func _write_obs(c: Dictionary, res: Dictionary) -> void:
	for i in 3:
		await get_tree().process_frame
	var id := int(c.get("id", 0))
	var shot := dir + "/shot_%04d.png" % id
	var img := get_viewport().get_texture().get_image()
	if img.get_width() > 1024:
		img.resize(1024, int(1024.0 * img.get_height() / img.get_width()), Image.INTERPOLATE_BILINEAR)
	img.save_png(shot)
	var h = Game.hud
	var new_msgs: Array = Game.log_lines.slice(msg_seen)
	msg_seen = Game.log_lines.size()
	var popup := ""
	if h and h.popup.visible:
		popup = h.popup_text.text
	var obs := {
		"id": id,
		"result": res.get("info", ""),
		"screen": {
			"location": h.room_label.text if h else "",
			"objective": (h.obj_label.text if h.menu.visible else "（目标和背包在 Tab 菜单里：menu）") if h else "",
			"inventory": (h.inv_label.text if h.menu.visible else "") if h else "",
			"crosshair_prompt": h.prompt_label.text if h else "",
			"new_messages": new_msgs,
			"popup_text": popup,
			"code_dial_open": h.code_panel.visible if h else false,
			"crouching": p.crouching,
		},
		"screenshot": shot,
	}
	var f := FileAccess.open(dir + "/obs.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(obs, "  "))
	f.close()
	var pos: Vector3 = p.global_position
	var lg := {"id": id, "t": snappedf(t, 0.1), "act": c.get("act", ""), "arg": c.get("arg", ""), "result": res.get("info", ""),
		"pos": [snappedf(pos.x, 0.1), snappedf(pos.z, 0.1), snappedf(pos.y, 0.1)], "floor": p.floor_name(),
		"room": B.room_at(pos, p.floor_name()) + " · " + p.floor_name(), "yaw": snappedf(rad_to_deg(p.yaw), 1), "inv": Game.inventory.size(),
		"power": Game.power_count(), "won": Game.won, "msgs": new_msgs, "prompt": h.prompt_label.text if h else ""}
	var lf := FileAccess.open(dir + "/log.jsonl", FileAccess.READ_WRITE if FileAccess.file_exists(dir + "/log.jsonl") else FileAccess.WRITE)
	lf.seek_end()
	lf.store_line(JSON.stringify(lg))
	lf.close()
