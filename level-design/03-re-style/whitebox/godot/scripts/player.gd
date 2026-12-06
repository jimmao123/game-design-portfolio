extends CharacterBody3D
class_name Player
## 第一人称玩家：胶囊半径 0.35、高 1.8，蹲下高 1.0（文档“角色与通行”）。
## 自动测试时由 Bot 写 bot_dir / bot_crouch / bot_run 来驱动，走的是同一套物理。

const WALK := 3.2
const RUN := 5.5
const CROUCH_SPEED := 1.6
const STAND_H := 1.8
const CROUCH_H := 1.0
const EYE_STAND := 1.62
const EYE_CROUCH := 0.85
const REACH := 2.7

var cam: Camera3D
var ray: RayCast3D
var shape: CollisionShape3D
var capsule: CapsuleShape3D
var crouching := false
var crouch_toggle := false
var yaw := 0.0
var pitch := 0.0
var gravity := 14.0
var mouse_sens := 0.0025
var focus = null
var bot_active := false
var bot_dir := Vector3.ZERO
var bot_run := true
var bot_crouch := false
var distance := 0.0
var _last_pos := Vector3.ZERO
var _stand_hint_t := 0.0


func _ready() -> void:
	collision_layer = 8
	collision_mask = 1 | 2
	capsule = CapsuleShape3D.new()
	capsule.radius = 0.35
	capsule.height = STAND_H
	shape = CollisionShape3D.new()
	shape.shape = capsule
	shape.position.y = STAND_H / 2.0
	add_child(shape)
	cam = Camera3D.new()
	cam.position.y = EYE_STAND
	cam.fov = 75.0
	cam.near = 0.05
	cam.far = 200.0
	add_child(cam)
	cam.current = true
	ray = RayCast3D.new()
	ray.target_position = Vector3(0, 0, -REACH)
	ray.collision_mask = 1 | 2 | 4

	ray.add_exception(self)
	cam.add_child(ray)
	floor_max_angle = deg_to_rad(47.0)
	floor_snap_length = 0.6
	safe_margin = 0.02
	_last_pos = global_position


func set_yaw_deg(d: float) -> void:
	yaw = deg_to_rad(d)
	rotation.y = yaw


func _unhandled_input(e: InputEvent) -> void:
	if bot_active or Game.ui_open:
		return
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		yaw -= e.relative.x * mouse_sens
		pitch = clamp(pitch - e.relative.y * mouse_sens, -1.45, 1.45)
	elif e.is_action_pressed("interact"):
		try_interact()
	elif e.is_action_pressed("crouch_toggle"):
		crouch_toggle = not crouch_toggle


func _physics_process(delta: float) -> void:
	rotation.y = yaw
	cam.rotation.x = pitch
	var want_crouch := false
	var dir := Vector3.ZERO
	var run := false
	if bot_active:
		want_crouch = bot_crouch
		dir = bot_dir
		run = bot_run
	elif not Game.ui_open:
		want_crouch = Input.is_action_pressed("crouch") or crouch_toggle
		var iv := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
		dir = (global_transform.basis * Vector3(iv.x, 0, iv.y))
		dir.y = 0
		if dir.length() > 1.0:
			dir = dir.normalized()
		run = Input.is_action_pressed("run")
	if want_crouch and not crouching:
		_set_crouch(true)
	elif not want_crouch and crouching:
		if _can_stand():
			_set_crouch(false)
		elif _stand_hint_t <= 0.0:
			Game.msg("头顶太低，站不起来。")
			_stand_hint_t = 4.0
	_stand_hint_t -= delta
	var spd := CROUCH_SPEED if crouching else (RUN if run else WALK)
	velocity.x = dir.x * spd
	velocity.z = dir.z * spd
	if not is_on_floor():
		velocity.y -= gravity * delta
	move_and_slide()
	var eye := EYE_CROUCH if crouching else EYE_STAND
	cam.position.y = move_toward(cam.position.y, eye, delta * 4.0)
	distance += Vector2(global_position.x - _last_pos.x, global_position.z - _last_pos.z).length()
	_last_pos = global_position
	_check_sound_floor(delta)
	_update_focus()
	_unstick(delta, dir)


var _stuck_t := 0.0


## 被两件家具夹死（四面都动不了）超过 0.8 秒：挪到最近的空位
func _unstick(delta: float, want: Vector3) -> void:
	if want.length() < 0.1 or Vector2(get_real_velocity().x, get_real_velocity().z).length() > 0.05:
		_stuck_t = 0.0
		return
	_stuck_t += delta
	if _stuck_t < 0.8:
		return
	_stuck_t = 0.0
	for i in 8:
		var d := Vector3(cos(TAU * i / 8.0), 0, sin(TAU * i / 8.0)) * 0.12
		if not test_move(global_transform, d):
			return
	for rr in [0.15, 0.3, 0.45, 0.6, 0.8]:
		for i in 16:
			var t := global_transform
			t.origin += Vector3(cos(TAU * i / 16.0), 0, sin(TAU * i / 16.0)) * rr + Vector3(0, 0.03, 0)
			var free := 0
			for j in 8:
				if not test_move(t, Vector3(cos(TAU * j / 8.0), 0, sin(TAU * j / 8.0)) * 0.12):
					free += 1
			if free >= 5 and not _wall_between(global_position, t.origin):
				print("[UNSTICK] ", global_position, " -> ", t.origin)
				global_position = t.origin
				return


func _wall_between(a: Vector3, b: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(a + Vector3(0, 1.6, 0), b + Vector3(0, 1.6, 0), 1)
	q.exclude = [get_rid()]
	return not get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func _set_crouch(c: bool) -> void:
	crouching = c
	capsule.height = CROUCH_H if c else STAND_H
	shape.position.y = capsule.height / 2.0


func _can_stand() -> bool:
	return not test_move(global_transform, Vector3(0, STAND_H - CROUCH_H + 0.05, 0))


func _update_focus() -> void:
	focus = null
	for off in [Vector2(0, 0), Vector2(-0.06, 0), Vector2(0.06, 0), Vector2(0, -0.12), Vector2(0, -0.3), Vector2(0, -0.5)]:
		var rr: float = REACH if off.y > -0.2 else (1.9 if off.y > -0.4 else 1.5)   # 斜向下的射线只管近处的桌面
		ray.target_position = Vector3(sin(off.x) * cos(off.y), sin(off.y), -cos(off.x) * cos(off.y)) * rr
		ray.force_raycast_update()
		if ray.is_colliding():
			var c = ray.get_collider()
			if c and c.has_meta("interact"):
				var n = c.get_meta("interact")
				if is_instance_valid(n):
					if n.get_script() and str(n.get_script().resource_path).ends_with("enemy_dummy.gd"):
						if focus == null:
							focus = n
						continue
					focus = n
					break
	ray.target_position = Vector3(0, 0, -REACH)
	if focus == null:   # 镜头已经在某个道具 / 爬梯的判定盒里：射线打不到盒子内侧，补一次点查询
		var q := PhysicsPointQueryParameters3D.new()
		q.position = cam.global_position - cam.global_transform.basis.z * 0.15
		q.collision_mask = 4
		for h in get_world_3d().direct_space_state.intersect_point(q, 4):
			if h.collider.has_meta("interact"):
				var n2 = h.collider.get_meta("interact")
				if is_instance_valid(n2) and n2 is Interactable:
					focus = n2
					break


func try_interact():
	_update_focus()
	if focus and focus.has_method("interact"):
		var f = focus
		f.interact(self)
		return f
	return null


func look_at_point(p: Vector3) -> void:
	var d := p - cam.global_position
	yaw = atan2(-d.x, -d.z)
	pitch = atan2(d.y, Vector2(d.x, d.z).length())
	rotation.y = yaw
	cam.rotation.x = pitch


func floor_name() -> String:
	var y := global_position.y
	if y < -1.5:
		return "B1"
	if y < 4.0:
		return "1F"
	return "2F"


var _splash_t := 0.0
var _in_water := false


## 积水：走进去会出声（蹲着慢走不出声）。第一次踩进去提示一句规则。
func _check_sound_floor(delta: float) -> void:
	_splash_t -= delta
	if Game.level == null:
		return
	var fk := floor_name()
	var here := Vector2(global_position.x, global_position.z)
	var wet := false
	for z in Game.level.sound_zones:
		if z[0] == fk and z[1].has_point(here):
			wet = true
			break
	if wet and not crouching and Vector2(velocity.x, velocity.z).length() > 0.5 and _splash_t <= 0.0:
		_splash_t = 1.2
		Game.noise("water")
		if not Game.flags.get("water_hint", false):
			Game.flags["water_hint"] = true
			Game.msg("脚下的积水哗啦作响。蹲下慢慢走，声音会小得多。")
	_in_water = wet
