extends Node3D
class_name Mannequin
## 敌人占位用的标准人偶（GDQuest Mannequiny，CC-BY 4.0）。
## stand / lurch：循环播放待机动画；sit / crouch / down：取待机动画的一帧，再把几根骨头掰成姿势。
## 人偶模型面朝 +Z，这里转 180° 和原来的占位人一样面朝 -Z。

const SRC := "res://assets/mannequiny/mannequiny.glb"
static var _scene: PackedScene

var pose := "stand"
var color := Color(0.62, 0.1, 0.08)
var sk: Skeleton3D
var ap: AnimationPlayer


static func create(col: Color, p: String, s := 1.0) -> Mannequin:
	var m := Mannequin.new()
	m.color = col
	m.pose = p
	m.scale = Vector3.ONE * s
	return m


func _ready() -> void:
	if _scene == null:
		_scene = load(SRC)
	var inst: Node3D = _scene.instantiate()
	inst.rotation_degrees.y = 180.0
	add_child(inst)
	var body := Models.mat(color, 0.1, 0.5)
	var joint := Models.mat(color.darkened(0.55), 0.2, 0.5)
	for mi in inst.find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count():
			var m: Material = mi.get_active_material(i)
			var dark := m is BaseMaterial3D and (m as BaseMaterial3D).albedo_color.get_luminance() < 0.2
			mi.set_surface_override_material(i, joint if dark else body)
	var sks := inst.find_children("*", "Skeleton3D", true, false)
	var aps := inst.find_children("*", "AnimationPlayer", true, false)
	if sks.is_empty() or aps.is_empty():
		return
	sk = sks[0]
	ap = aps[0]
	if pose == "stand" or pose == "lurch":
		var anim := "fight_idle" if pose == "lurch" else "idle"
		ap.play(anim)
		ap.speed_scale = 0.45 if pose == "lurch" else 0.6
		ap.seek(randf() * ap.current_animation_length, true)
		if pose == "lurch":
			rotation_degrees.x = 5.0
		return
	ap.play("idle")
	ap.seek(0.4, true)
	ap.active = false
	_pose.call_deferred()


func _rot(bone: String, axis: Vector3, deg: float) -> void:
	var i := sk.find_bone(bone)
	if i < 0:
		return
	sk.force_update_all_bone_transforms()
	var g := sk.get_bone_global_pose(i)
	g.basis = Basis(axis, deg_to_rad(deg)) * g.basis
	sk.set_bone_global_pose(i, g)


func _pose() -> void:
	# 骨骼空间：Y 向上，面朝 +Z。绕 X 轴转负角 = 向前抬。
	var X := Vector3.RIGHT
	match pose:
		"sit":
			# 靠墙坐在地上：腿伸直向前，上身后仰靠墙，头歪向一边
			for s in ["l", "r"]:
				_rot("thigh." + s, X, -82.0)
				_rot("calf." + s, X, 8.0)
				_rot("upperarm." + s, X, -10.0)
			_rot("spine_01", X, -12.0)
			_rot("head", Vector3.BACK, 28.0)
			_rot("head", X, 18.0)
			position.y -= 0.8 * scale.y
		"crouch":
			# 跪在地上埋头啃食：大腿竖直、小腿向后平放，上身前倾，双臂向前垂下
			for s in ["l", "r"]:
				_rot("thigh." + s, X, -12.0)
				_rot("calf." + s, X, 95.0)
				_rot("upperarm." + s, X, -55.0)
				_rot("lowerarm." + s, X, -25.0)
			_rot("spine_01", X, 30.0)
			_rot("spine_02", X, 15.0)
			_rot("neck_01", X, 25.0)
			position.y -= 0.42 * scale.y
		"down":
			# 仰面倒地
			for s in ["l", "r"]:
				_rot("upperarm." + s, Vector3.BACK, 25.0 if s == "l" else -25.0)
			_rot("head", Vector3.UP, 35.0)
			rotation_degrees.x = -90.0
			position.y += 0.3
