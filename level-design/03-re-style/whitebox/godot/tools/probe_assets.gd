extends SceneTree
## 一次性：打印素材的包围盒尺寸、人偶骨骼和动画名

func _aabb(n: Node, xf: Transform3D, acc: Array) -> void:
	var t := xf
	if n is Node3D:
		t = xf * (n as Node3D).transform
	if n is MeshInstance3D and n.mesh:
		var a: AABB = t * n.mesh.get_aabb()
		acc[0] = a if acc[0] == null else acc[0].merge(a)
	for c in n.get_children():
		_aabb(c, t, acc)

func _init() -> void:
	for dir in ["res://assets/kenney_furniture/", "res://assets/kenney_survival/"]:
		var d := DirAccess.open(dir)
		for f in d.get_files():
			if f.ends_with(".glb"):
				var s: Node = load(dir + f).instantiate()
				var acc := [null]
				_aabb(s, Transform3D.IDENTITY, acc)
				print(f, " ", acc[0])
				s.free()
	var m: Node = load("res://assets/mannequiny/mannequiny.glb").instantiate()
	var sk := m.find_children("*", "Skeleton3D", true, false)
	if sk.size() > 0:
		var s: Skeleton3D = sk[0]
		var names := []
		for i in s.get_bone_count():
			names.append(s.get_bone_name(i))
		print("BONES ", names)
	var ap := m.find_children("*", "AnimationPlayer", true, false)
	if ap.size() > 0:
		print("ANIMS ", ap[0].get_animation_list())
	var acc2 := [null]
	_aabb(m, Transform3D.IDENTITY, acc2)
	print("MANNEQUIN ", acc2[0])
	quit()
