extends Node3D
class_name Interactable
## 可交互物：拾取物、文件、供电箱、密码箱、展柜、打字机、发电机、出口、密集架摇台、梯子、升降机按钮。
## 外观用 Models 里的简易模型；物品上方只挂一行小字名称（参考视频的做法），其余信息靠交互后的短句。
## get_prompt 返回 "按键:动作"，HUD 画成 [E] 拾取 这样的提示。

const ITEM_MODEL := {"员工钥匙": "key_brass", "撬棍": "crowbar", "绿卡": "card_green", "蓝卡": "card_blue",
	"金卡": "card_gold", "霰弹枪": "shotgun", "手枪弹 ×10": "ammo", "曲柄": "crank", "展柜钥匙": "key_small",
	"启动钥匙": "key_iron", "柴油": "fuel", "腰包（+2 格）": "pouch", "霰弹 ×4": "shells", "手榴弹": "grenade",
	"手枪弹 ×4": "ammo", "手枪弹 ×6": "ammo", "手枪弹 ×8": "ammo", "绿色草药": "herb", "急救喷雾": "spray"}

var cfg: Dictionary
var id := ""
var kind := ""
var done := false
var builder
var body: StaticBody3D
var label: Label3D
var visuals: Array = []
var candle: OmniLight3D
var light_x := 0.36
var candle_flame: MeshInstance3D
var lamps: Array = []
var lamps2: Array = []     # 圆厅大板上的灯
var status_light: OmniLight3D
var target = null   # 升降机 / 密集架等


func setup(d: Dictionary, lvl: float, b) -> void:
	cfg = d
	builder = b
	id = d.id
	kind = d.kind
	name = id
	position = Vector3(float(d.x), lvl, float(d.y))
	if kind == "panel":
		scale = Vector3.ONE * 1.35
		position.y += 0.6
	rotation_degrees.y = float(d.get("yaw", 0.0))
	_build()


func _solid_box(size: Vector3, pos: Vector3) -> void:
	# 只有碰撞（碰撞层 1，参与导航烘焙）；外观由模型负责
	var sb := StaticBody3D.new()
	sb.collision_layer = 1
	sb.collision_mask = 0
	var cs := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = size
	cs.shape = s
	sb.position = pos
	sb.add_child(cs)
	add_child(sb)


func _model(n: Node3D, pos := Vector3.ZERO, rot_y := 0.0, pickup := false) -> Node3D:
	n.position = pos
	n.rotation_degrees.y = rot_y
	add_child(n)
	if pickup:
		visuals.append(n)
	return n


func _make_body(size: Vector3, pos: Vector3) -> void:
	body = StaticBody3D.new()
	body.collision_layer = 4
	body.collision_mask = 0
	body.set_meta("interact", self)
	var cs := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = size
	cs.shape = s
	body.position = pos
	body.add_child(cs)
	add_child(body)


func _make_label(text: String, y: float, rng := 2.0) -> void:
	label = Label3D.new()
	label.font = builder.font
	label.text = text
	label.font_size = 22
	label.outline_size = 6
	label.outline_modulate = Color(0, 0, 0, 0.6)
	label.modulate = Color(0.92, 0.9, 0.86, 0.9)
	label.pixel_size = 0.003
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.position = Vector3(0, y, 0)
	label.visibility_range_end = rng
	label.visibility_range_end_margin = 0.5
	label.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	label.visible = false
	add_child(label)
	set_process(true)


func _add_candle(pos: Vector3) -> void:
	pos.x = sign(pos.x) * light_x
	if id in ["key_staff", "key_crowbar", "save_security"]:
		var lamp := Furniture.desk_lamp()
		lamp.position = pos
		lamp.rotation_degrees.y = -150.0
		add_child(lamp)
		return
	var holder := Node3D.new()
	holder.position = pos
	add_child(holder)
	Models.cyl(holder, 0.05, 0.02, Vector3(0, 0.01, 0), Models.mat(Color(0.25, 0.2, 0.12), 0.7, 0.4))
	Models.cyl(holder, 0.022, 0.12, Vector3(0, 0.08, 0), Models.mat(Color(0.93, 0.9, 0.8)))
	candle_flame = Models.sphere(holder, 0.016, Vector3(0, 0.16, 0), Models.emissive(Color(1.0, 0.7, 0.3), 4.0), Vector3(1, 1.8, 1))
	candle = OmniLight3D.new()
	candle.light_color = Color(1.0, 0.62, 0.3)
	candle.light_energy = 1.3
	candle.omni_range = 2.8
	candle.position = pos + Vector3(0, 0.3, 0)
	add_child(candle)


var glint: MeshInstance3D
var glint_t := 0.0


func _add_glint(pos: Vector3) -> void:
	glint = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.16, 0.16)
	glint.mesh = q
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.no_depth_test = false
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	for y in 32:
		for x in 32:
			var dx := absf(x - 15.5) / 15.5
			var dy := absf(y - 15.5) / 15.5
			# 十字星 + 中心圆点
			var v := maxf(maxf(0.0, 1.0 - dx * 6.0) * (1.0 - dy), maxf(0.0, 1.0 - dy * 6.0) * (1.0 - dx))
			v = maxf(v, clampf(1.0 - sqrt(dx * dx + dy * dy) * 3.0, 0.0, 1.0))
			img.set_pixel(x, y, Color(1.0, 0.95, 0.8, clampf(v, 0.0, 1.0)))
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.albedo_color = Color(1.0, 0.95, 0.8)
	glint.material_override = m
	glint.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	glint.position = pos
	glint_t = randf() * 3.0
	add_child(glint)
	visuals.append(glint)
	set_process(true)


func _item_model(give: String) -> Node3D:
	match ITEM_MODEL.get(give, ""):
		"herb":
			return Models.herb()
		"spray":
			var sp := Node3D.new()
			Models.cyl(sp, 0.035, 0.16, Vector3(0, 0.08, 0), Models.mat(Color(0.8, 0.8, 0.78), 0.3, 0.4))
			Models.cyl(sp, 0.036, 0.05, Vector3(0, 0.1, 0), Models.mat(Color(0.2, 0.5, 0.25)))
			Models.cyl(sp, 0.015, 0.03, Vector3(0, 0.175, 0), Models.mat(Color(0.15, 0.15, 0.15)))
			return sp
		"key_brass":
			return Models.key(Color(0.75, 0.6, 0.3))
		"key_small":
			return Models.key(Color(0.75, 0.75, 0.78))
		"key_iron":
			return Models.key(Color(0.3, 0.3, 0.32))
		"crowbar":
			return Models.crowbar()
		"card_green":
			return Models.card(Color(0.18, 0.6, 0.3))
		"card_blue":
			return Models.card(Color(0.18, 0.35, 0.75))
		"card_gold":
			return Models.card(Color(0.8, 0.6, 0.1))
		"shotgun":
			return Models.shotgun()
		"ammo":
			return Models.handgun_ammo()
		"crank":
			return Models.crank()
		"fuel":
			return Models.fuel_can()
		"pouch":
			return Models.pouch()
		"shells":
			return Models.shells()
		"grenade":
			return Models.grenade()
	return Models.handgun_ammo()


func _build() -> void:
	var table: bool = cfg.get("table", false)
	var top := 0.0
	if table:
		# 放道具的家具按 id 轮换几种（不再到处都是同一张小桌），尺寸 = 碰撞盒
		var kinds := ["plain_table", "side_table", "desk", "kitchen_cabinet"]
		var sizes := [Vector3(1.0, 0.78, 0.6), Vector3(0.62, 0.75, 0.44), Vector3(1.4, 0.77, 0.7), Vector3(0.9, 0.9, 0.9)]
		var k: int = int(cfg.get("support", abs(hash(id)) % kinds.size()))
		if kind == "save":
			k = 2
		var sup: Node3D = Kit.make(kinds[k], 0.9)
		if sup == null:
			sup = Models.table(1.0, 0.6, 0.8)
		_model(sup)
		_solid_box(sizes[k], Vector3(0, sizes[k].y / 2.0, 0))
		top = sizes[k].y
		light_x = min(0.36, sizes[k].x / 2.0 - 0.1)
	match kind:
		"pickup":
			var give: String = cfg.get("give", "")
			if not table:
				if id == "key_gold":
					# 夹在密集架过道里的一叠档案上
					_model(Models.paper(), Vector3(0, 0.02, 0))
					top = 0.03
				elif give == "柴油":
					top = 0.0
				else:
					var crate := Node3D.new()
					Models.box(crate, Vector3(0.5, 0.45, 0.4), Vector3(0, 0.225, 0), Models.mat(Color(0.42, 0.3, 0.17)))
					_model(crate)
					_solid_box(Vector3(0.5, 0.45, 0.4), Vector3(0, 0.225, 0))
					top = 0.45
			_model(_item_model(give), Vector3(0, top, 0), 25.0, true)
			_make_body(Vector3(0.62, 0.8, 0.62), Vector3(0, top + 0.25, 0))
			_make_label(give, top + 0.28)
			_add_glint(Vector3(0.04, top + (0.62 if give == "柴油" else 0.1), 0.02))
			if table:
				_add_candle(Vector3(0.36, top, 0.16))
		"clue":
			if table:
				_model(Models.paper(), Vector3(0, top + 0.03, 0))
				_add_candle(Vector3(0.36, top, 0.16))
			else:
				_model(Models.plaque_stand())
				top = 1.0
			_make_body(Vector3(0.62, 0.8, 0.62), Vector3(0, top + 0.25, 0))
			_make_label(cfg.get("name", ""), top + 0.3)
			_add_glint(Vector3(0.12, top + 0.08, 0.05))
		"panel":
			var pn := Node3D.new()
			Models.box(pn, Vector3(1.8, 0.8, 0.4), Vector3(0, 0.4, 0), Models.mat(Color(0.12, 0.12, 0.13), 0.4, 0.5))
			Models.box(pn, Vector3(1.5, 0.3, 0.02), Vector3(0, 0.55, 0.21), Models.mat(Color(0.05, 0.05, 0.05)))
			_model(pn)
			_solid_box(Vector3(1.8, 0.8, 0.4), Vector3(0, 0.4, 0))
			var names := ["西翼二层\n鸟类馆", "东翼二层\n修复室", "地下\n发电机房"]
			var big := Node3D.new()
			add_child(big)
			big.scale = Vector3.ONE / 1.35
			big.position = Vector3(-0.89, 2.67, -0.67)
			Models.box(big, Vector3(4.4, 1.0, 0.08), Vector3.ZERO, Models.mat(Color(0.08, 0.08, 0.09), 0.3, 0.5))
			for sx in [-2.0, 2.0]:
				Models.box(big, Vector3(0.03, 0.9, 0.03), Vector3(sx, 0.9, 0), Models.mat(Color(0.1, 0.1, 0.1), 0.6, 0.4))
			for i in 3:
				lamps2.append(Models.sphere(big, 0.2, Vector3(-1.5 + i * 1.5, 0.14, 0.06), Models.emissive(Color(0.7, 0.36, 0.04), 1.3)))
				var bt := Label3D.new()
				bt.font = builder.font
				bt.text = ["西翼 鸟类馆", "东翼 修复室", "地下 发电机房"][i]
				bt.font_size = 46
				bt.pixel_size = 0.0045
				bt.outline_size = 0
				bt.double_sided = false
				bt.modulate = Color(0.9, 0.82, 0.6)
				bt.position = Vector3(-1.5 + i * 1.5, -0.28, 0.05)
				big.add_child(bt)
			for i in 3:
				var l := Models.sphere(self, 0.06, Vector3(-0.5 + i * 0.5, 0.58, 0.23), Models.emissive(Color(0.7, 0.36, 0.04), 1.3))
				lamps.append(l)
				var t := Label3D.new()
				t.font = builder.font
				t.text = names[i]
				t.font_size = 40
				t.pixel_size = 0.0021
				t.outline_size = 0
				t.modulate = Color(0.85, 0.8, 0.7)
				t.position = Vector3(-0.5 + i * 0.5, 0.48, 0.225)
				t.visible = false
				add_child(t)
			var ttl := Label3D.new()
			ttl.font = builder.font
			ttl.text = "供电状态　绿 = 通电　橙 = 断电"
			ttl.font_size = 40
			ttl.pixel_size = 0.0024
			ttl.outline_size = 0
			ttl.modulate = Color(0.85, 0.8, 0.7)
			ttl.position = Vector3(0, 0.66, 0.225)
			ttl.pixel_size = 0.0015
			add_child(ttl)
			_make_body(Vector3(2.0, 2.4, 0.9), Vector3(0, 1.1, 0))
			Game.power_changed.connect(func(_w): _refresh_panel())
			_refresh_panel()
		"power":
			_model(Models.power_cabinet())
			var strip := Models.box(self, Vector3(0.7, 0.07, 0.03), Vector3(0, 1.72, 0.22), Models.emissive(Color(1.0, 0.6, 0.1), 2.0))
			Game.power_changed.connect(func(w):
				if w == cfg.power:
					strip.material_override = Models.emissive(Color(0.2, 1.0, 0.35), 1.6))
			Models.box(self, Vector3(0.06, 0.5, 0.06), Vector3(0.28, 1.15, 0.27), Models.mat(Color(0.55, 0.42, 0.05), 0.4, 0.4), Vector3(-25, 0, 0))
			Models.box(self, Vector3(0.12, 1.6, 0.1), Vector3(-0.3, 2.6, -0.1), Models.mat(Color(0.08, 0.08, 0.08)))
			for k in 8:
				Models.box(self, Vector3(0.14, 0.012, 0.75), Vector3(-0.56 + k * 0.16, 0.008, 0.62), Models.mat(Color(0.5, 0.4, 0.05) if k % 2 == 0 else Color(0.06, 0.06, 0.06)), Vector3(0, 20, 0))
			_solid_box(Vector3(0.9, 1.9, 0.4), Vector3(0, 0.95, 0))
			status_light = OmniLight3D.new()
			status_light.light_color = Color(1.0, 0.55, 0.12)
			status_light.light_energy = 1.6
			status_light.omni_range = 3.0
			status_light.position = Vector3(0, 2.0, 0.5)
			add_child(status_light)
			_make_body(Vector3(1.1, 2.0, 0.8), Vector3(0, 1.0, 0))
			_make_label("配电箱", 2.2, 9.0)
		"safe":
			_model(Models.safe_box())
			_solid_box(Vector3(0.7, 1.0, 0.65), Vector3(0, 0.5, 0))
			light_x = 0.2
			_add_candle(Vector3(0.25, 1.0, 0.0))   # 船舱里很黑，密码箱上点一支蜡烛
			_make_body(Vector3(0.9, 1.8, 0.9), Vector3(0, 0.9, 0))
		"showcase":
			_model(Models.glass_case())
			_solid_box(Vector3(0.95, 1.55, 0.95), Vector3(0, 0.775, 0))
			_model(_item_model(cfg.get("give", "")), Vector3(0, 0.9, 0), 25.0, true)
			_add_glint(Vector3(0.04, 1.0, 0.02))
			_make_body(Vector3(1.0, 1.7, 1.0), Vector3(0, 0.85, 0))
		"save":
			_model(Models.typewriter(), Vector3(0, top, 0))
			_add_candle(Vector3(0.38, top, 0.18))
			_make_body(Vector3(0.9, 1.1, 0.8), Vector3(0, top + 0.45, 0))
			pass  # 打字机不挂浮字（只有可拾取的东西才有名字）
		"generator":
			var g := Models.console_post(Color(0.2, 0.26, 0.18))
			Models.box(g, Vector3(0.05, 0.35, 0.05), Vector3(0.12, 1.25, 0.05), Models.mat(Color(0.6, 0.1, 0.08)), Vector3(0, 0, -20))
			_model(g)
			_solid_box(Vector3(0.4, 1.1, 0.35), Vector3(0, 0.55, 0))
			_make_body(Vector3(0.9, 1.9, 0.9), Vector3(0, 0.95, 0))
		"exit":
			var e := Models.console_post(Color(0.3, 0.3, 0.3))
			Models.cyl(e, 0.06, 0.04, Vector3(0, 1.0, 0.16), Models.emissive(Color(0.8, 0.1, 0.05), 1.0), Vector3(90, 0, 0))
			_model(e)
			_solid_box(Vector3(0.4, 1.1, 0.35), Vector3(0, 0.55, 0))
			_make_body(Vector3(0.8, 1.9, 0.8), Vector3(0, 0.95, 0))
			_make_label("货梯", 1.5, 6.0)
		"shelves":
			var c := Models.console_post(Color(0.32, 0.33, 0.34))
			# 手轮：一圈轮缘 + 四根辐条 + 摇把，漆成黄色，一眼认得出是能摇的东西
			var wheel_m := Models.mat(Color(0.75, 0.6, 0.12), 0.5, 0.45)
			var hub := Vector3(0, 0.95, 0.24)
			for i in 12:
				var a := TAU * i / 12.0
				Models.box(c, Vector3(0.1, 0.035, 0.035), hub + Vector3(cos(a) * 0.3, sin(a) * 0.3, 0), wheel_m, Vector3(0, 0, rad_to_deg(a) + 90.0))
			for i in 4:
				var a2 := TAU * i / 4.0 + 0.4
				Models.box(c, Vector3(0.3, 0.03, 0.03), hub + Vector3(cos(a2) * 0.15, sin(a2) * 0.15, 0), wheel_m, Vector3(0, 0, rad_to_deg(a2)))
			Models.cyl(c, 0.06, 0.08, hub, Models.mat(Color(0.15, 0.15, 0.15)), Vector3(90, 0, 0))
			Models.cyl(c, 0.025, 0.14, hub + Vector3(0.28, 0.12, 0.07), Models.mat(Color(0.12, 0.1, 0.08)), Vector3(90, 0, 0))
			_model(c)
			_solid_box(Vector3(0.4, 1.1, 0.35), Vector3(0, 0.55, 0))
			_make_body(Vector3(0.9, 1.9, 0.9), Vector3(0, 0.95, 0))
			_make_label(str(cfg.get("name", "")), 1.55, 3.0)
		"ladder":
			_make_body(Vector3(0.3, 2.4, 1.1), Vector3(-0.28, 1.2, 0))
			_make_label("爬梯", 1.5, 3.0)
		"hatch":
			var hm := Node3D.new()
			Models.box(hm, Vector3(0.95, 0.04, 0.95), Vector3(0, 0.02, 0), Models.mat(Color(0.2, 0.2, 0.21), 0.6, 0.5))
			Models.box(hm, Vector3(0.75, 0.02, 0.06), Vector3(0, 0.05, 0.25), Models.mat(Color(0.12, 0.12, 0.12), 0.7, 0.4))
			Models.box(hm, Vector3(0.75, 0.02, 0.06), Vector3(0, 0.05, -0.25), Models.mat(Color(0.12, 0.12, 0.12), 0.7, 0.4))
			Models.box(hm, Vector3(0.18, 0.04, 0.04), Vector3(0.3, 0.07, 0), Models.mat(Color(0.35, 0.3, 0.2), 0.7, 0.4))
			_model(hm)
			_make_body(Vector3(1.0, 0.3, 1.0), Vector3(0, 0.15, 0))
		"lift_console":
			var lc := Node3D.new()
			Models.box(lc, Vector3(0.3, 1.2, 0.15), Vector3(0, 0.6, 0), Models.mat(Color(0.2, 0.2, 0.2), 0.5, 0.5))
			Models.cyl(lc, 0.04, 0.03, Vector3(0, 1.05, 0.09), Models.emissive(Color(0.9, 0.7, 0.2), 1.2), Vector3(90, 0, 0))
			_model(lc)
			_make_body(Vector3(0.6, 1.4, 0.6), Vector3(0, 0.7, 0))


func _refresh_panel() -> void:
	var keys := ["west", "east", "b1"]
	for i in 3:
		lamps[i].material_override = Models.emissive(Color(0.15, 0.85, 0.3), 2.0) if Game.power[keys[i]] \
			else Models.emissive(Color(0.7, 0.36, 0.04), 1.3)
		if i < lamps2.size():
			lamps2[i].material_override = lamps[i].material_override


func _finish() -> void:
	done = true
	if kind == "safe":   # 箱门敞开，里面是空格子
		Models.box(self, Vector3(0.5, 0.5, 0.02), Vector3(0, 0.7, 0.28), Models.mat(Color(0.03, 0.03, 0.03)))
		Models.box(self, Vector3(0.56, 0.03, 0.1), Vector3(0, 0.7, 0.26), Models.mat(Color(0.3, 0.3, 0.32), 0.7, 0.4))
		Models.box(self, Vector3(0.56, 0.56, 0.04), Vector3(-0.42, 0.7, 0.46), Models.mat(Color(0.2, 0.2, 0.22), 0.7, 0.4), Vector3(0, 65, 0))
	for v in visuals:
		v.visible = false
	if body:
		body.collision_layer = 0
	if label:
		label.visible = false


func get_prompt(_p) -> String:
	match kind:
		"pickup":
			return "" if done else "E:拾取 · " + str(cfg.get("give", ""))
		"clue":
			return "E:阅读 · " + str(cfg.get("name", ""))
		"save":
			return "E:存档 · 打字机"
		"ladder":
			return "E:爬上去 · 检修盖"
		"hatch":
			return "E:爬下去 · 检修盖" if Game.flags.get("hatch_open", false) else "E:调查 · 检修盖"
		"panel":
			return "E:查看 · 供电总览"
		"safe":
			return "" if done else "E:调查 · 密码箱"
		"showcase":
			return "" if done else "E:调查 · 展柜"
		"generator":
			return "" if Game.power.b1 else "E:启动 · 备用发电机"
		"exit":
			return "" if (Game.won or Game.lift_here or Game.hold_time_left > 0.0) else "E:按下 · 货梯按钮"
		"power":
			return "E:调查 · 配电箱" if Game.power[cfg.power] else "E:合上电闸 · 配电箱" if cfg.get("need", "") == "" or Game.has_item(cfg.need) else "E:调查 · 配电箱"
		"shelves":
			return "E:摇动 · 密集架手轮" + (target.aisle_text() if target and target.mode == "archive" else "")
		"lift_console":
			return target.prompt_console() if target else ""
	return ""


func interact(p) -> void:
	match kind:
		"pickup":
			if done:
				return
			Game.add_item(cfg.give)
			if cfg.get("note", "") != "":
				Game.msg(cfg.note)
			_finish()
		"clue":
			if not Game.flags.get("read_" + id, false) and id in ["guide_map", "restore_log", "gen_sign", "west_map", "b1_map", "east_map"]:
				Game.msg("记下了。（Tab 笔记 / M 地图）")
			Game.flags["read_" + id] = true
			if Game.hud:
				Game.hud._refresh()
			if glint:
				glint.visible = false
			if Game.hud:
				Game.hud.show_text(cfg.get("name", ""), cfg.get("text", ""))
		"panel":
			Game.flags["seen_panel"] = true
			Game.msg("配电箱：西翼二层鸟类馆%s，东翼二层修复室%s，地下发电机房%s。" % ["已通电" if Game.power.west else "未通电",
				"已通电" if Game.power.east else "未通电", "已通电" if Game.power.b1 else "未通电"])
		"power":
			var w: String = cfg.power
			if Game.power[w]:
				Game.msg("电闸已经合上，指示灯是绿的。")
				return
			if cfg.get("need", "") != "":
				if not Game.has_item(cfg.need):
					if not Game.flags.get("need_" + str(cfg.need), false):
						Game.flags["need_" + str(cfg.need)] = true
						builder._on_power("needfuse")
					Game.msg("插座是空的，标着 60 A，少一根%s。箱门里贴着借条：“演讲厅投影机借用”。" % cfg.need)
					return
				Game.inventory.erase(cfg.need)
				Game.inventory_changed.emit()
			Game.set_power(w)
			status_light.light_color = Color(0.2, 1.0, 0.3)
			status_light.light_energy = 0.4
			status_light.omni_range = 1.5
			if w == "west":
				Game.msg("电闸合上了。圆厅方向，好几道卷帘升起的声音。")
			elif w == "east":
				Game.msg("保险丝按进去，电闸合上了。……圆厅那边传来玻璃砸落的巨响，接着是脚步声。")
		"safe":
			if done:
				return
			if cfg.get("hint", "") != "" and not Game.flags.get("safe_hint_" + id, false):
				Game.flags["safe_hint_" + id] = true
				Game.msg(cfg.hint)
			if Game.hud:
				Game.hud.open_code(self)
		"showcase":
			if done:
				return
			if Game.has_item("展柜钥匙"):
				Game.msg("用钥匙打开了展柜。")
				Game.add_item(cfg.give)
				_finish()
			else:
				Game.msg("展柜锁着。锁孔很小，不是门锁——展柜钥匙一般在讲解员手里。")
		"save":
			Game.flags["saved_at"] = id
			Game.msg("在打字机上记下了到现在为止的经过。（存档）")
		"generator":
			if Game.power.b1:
				Game.msg("发电机在运转。")
				return
			if not Game.has_item("柴油"):
				Game.flags["read_gen_sign"] = true
				Game.msg("油箱是空的。机身铭牌：柴油——藏品库房领取；钥匙——馆长办公室保管。")
				return
			if not Game.has_item("启动钥匙"):
				Game.flags["read_gen_sign"] = true
				Game.msg("油加满了，可钥匙孔空着。机身铭牌：钥匙——馆长办公室保管。")
				return
			Game.set_power("b1")
			for used in ["柴油", "启动钥匙"]:
				Game.inventory.erase(used)
			Game.inventory_changed.emit()
			Game.noise(id)
			Game.msg("加满燃料，转动钥匙，拉下启动杆——发电机轰鸣着启动了。")
		"exit":
			if not Game.power.b1:
				Game.msg("按钮没有反应。")
			elif Game.won or Game.lift_here or Game.hold_time_left > 0.0:
				return
			else:
				Game.start_hold()
				Game.msg("远处的货梯开始下降……")
		"shelves":
			if target:
				target.crank(p)
		"ladder":
			var to: Dictionary = cfg.to
			p.global_position = Vector3(float(to.x), float(builder.levels[to.floor]) + 0.05, float(to.y))
			p.velocity = Vector3.ZERO
			Game.flags["hatch_open"] = true
			Game.msg("拔掉插销，推开了头顶的检修盖。上面是暗房。")
		"hatch":
			if not Game.flags.get("hatch_open", false):
				Game.msg("地上一块检修盖，从下面插着插销。")
			else:
				var tb: Dictionary = cfg.to
				p.global_position = Vector3(float(tb.x), float(builder.levels[tb.floor]) + 0.05, float(tb.y))
				p.velocity = Vector3.ZERO
				Game.msg("顺着爬梯下到了库房。")
		"lift_console":
			if target:
				target.ride()


func _process(_d: float) -> void:
	if glint and not done and glint.visible:
		glint_t += _d
		var k := 0.5 + 0.5 * sin(glint_t * 3.2)
		glint.scale = Vector3.ONE * (0.35 + 0.75 * k * k)
	# 名字只在准星对准时显示（参考视频：靠近并对准才出现道具名）
	if label and not done:
		var pl = Game.player
		label.visible = pl != null and pl.focus == self and not kind in ["pickup", "clue", "shelves", "power", "exit"]
