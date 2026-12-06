extends RefCounted
## 沉船外观（只有外观，碰撞是导出脚本里的船壳盒子）：肋骨、舷缘、舷窗、桅杆。原点 = 船体中心地面，船头朝 -X，长 14、宽 4.2。

static func make() -> Node3D:
	var r := Node3D.new()
	var rib := Models.mat(Color(0.13, 0.14, 0.14), 0.5, 0.6)
	var red := Models.mat(Color(0.2, 0.09, 0.06), 0.3, 0.8)
	var brass := Models.mat(Color(0.4, 0.3, 0.12), 0.8, 0.4)
	for s in [-1.0, 1.0]:
		for seg0 in ([[-5.4, 7.0]] if s < 0.0 else [[-5.4, 4.8], [6.0, 7.0]]):     # 南舷在舱门处断开
			Models.box(r, Vector3(seg0[1] - seg0[0], 0.95, 0.05), Vector3((seg0[0] + seg0[1]) / 2.0, 0.48, s * 2.13), red)          # 水线下的防锈漆
		Models.box(r, Vector3(12.4, 0.18, 0.24), Vector3(0.8, 2.6, s * 2.18), rib)            # 舷缘
		Models.box(r, Vector3(12.4, 0.07, 0.07), Vector3(0.8, 3.45, s * 2.2), rib)            # 舷栏
		for x in [-5.2, -2.8, -0.4, 2.0, 3.6, 6.6]:
			Models.box(r, Vector3(0.09, 2.6, 0.1), Vector3(x, 1.3, s * 2.16), rib)
			Models.box(r, Vector3(0.06, 0.85, 0.06), Vector3(x, 3.05, s * 2.2), rib)
		for x in [-4.0, -1.6, 0.8]:      # 舷窗铜框（洞是船壳上真的洞）
			for e in [[0.9, 0.08, 0.0, 0.36], [0.9, 0.08, 0.0, -0.36], [0.08, 0.8, 0.42, 0.0], [0.08, 0.8, -0.42, 0.0]]:
				Models.box(r, Vector3(e[0], e[1], 0.28), Vector3(x + e[2], 1.55 + e[3], s * 2.0), brass)
	# 外倾的船壳板（盖住直墙）、收尖的船首、船尾舵和螺旋桨
	var plate := Models.mat(Color(0.23, 0.14, 0.1), 0.3, 0.85)
	var plate2 := Models.mat(Color(0.17, 0.2, 0.21), 0.3, 0.8)
	for s in [-1.0, 1.0]:
		for seg in [[-5.5, -4.45], [-3.55, -2.05], [-1.15, 0.35], [1.25, 4.8], [6.0, 7.0]]:
			var mid: float = (seg[0] + seg[1]) / 2.0
			var ln: float = seg[1] - seg[0]
			Models.box(r, Vector3(ln, 1.0, 0.05), Vector3(mid, 1.45, s * 2.24), plate2, Vector3(s * 10, 0, 0))
		for seg1 in ([[-5.5, 7.0]] if s < 0.0 else [[-5.5, 4.8], [6.0, 7.0]]):
			Models.box(r, Vector3(seg1[1] - seg1[0], 1.0, 0.06), Vector3((seg1[0] + seg1[1]) / 2.0, 0.55, s * 2.17), plate, Vector3(s * 6, 0, 0))
		Models.box(r, Vector3(12.5, 0.8, 0.06), Vector3(0.75, 2.25, s * 2.4), plate2, Vector3(s * 14, 0, 0))
	Models.box(r, Vector3(0.22, 2.6, 0.22), Vector3(-7.2, 3.4, 0), rib, Vector3(0, 0, 18))
	Models.box(r, Vector3(0.5, 1.7, 0.1), Vector3(7.35, 0.95, 0), plate)
	Models.cyl(r, 0.14, 0.5, Vector3(7.3, 0.9, 0.0), brass, Vector3(0, 0, 90))
	for k in 4:
		Models.box(r, Vector3(0.06, 0.62, 0.22), Vector3(7.5, 0.9 + 0.32 * cos(k * PI / 2.0), 0.32 * sin(k * PI / 2.0)), brass, Vector3(k * 90.0, 25, 0))
	Models.box(r, Vector3(13.0, 0.1, 4.2), Vector3(0.6, 2.62, 0), Models.mat(Color(0.2, 0.14, 0.09)))   # 甲板
	Models.cyl(r, 0.15, 6.2, Vector3(-0.6, 5.7, 0), rib)                                                 # 主桅（挑空里一直到顶）
	var sail := Models.mat(Color(0.5, 0.47, 0.4), 0.0, 0.95)
	var rope := Models.mat(Color(0.2, 0.17, 0.13), 0.0, 0.9)
	for yd in [[5.4, 4.2], [7.4, 3.0]]:
		Models.box(r, Vector3(0.12, 0.12, yd[1]), Vector3(-0.6, yd[0], 0), rib)
		Models.cyl(r, 0.16, yd[1] * 0.85, Vector3(-0.6, yd[0] - 0.2, 0), sail, Vector3(90, 0, 0))
	Models.box(r, Vector3(1.0, 0.5, 1.0), Vector3(-0.6, 6.5, 0), rib)                                    # 瞭望台
	for ln in [[Vector3(-0.6, 8.5, 0), Vector3(-7.4, 3.9, 0)], [Vector3(-0.6, 8.5, 0), Vector3(2.2, 3.5, 0)], [Vector3(-0.6, 8.2, 0), Vector3(-1.6, 2.7, 2.1)], [Vector3(-0.6, 8.2, 0), Vector3(-1.6, 2.7, -2.1)],
			[Vector3(-0.6, 8.2, 0), Vector3(0.6, 2.7, 2.1)], [Vector3(-0.6, 8.2, 0), Vector3(0.6, 2.7, -2.1)]]:
		var a0: Vector3 = ln[0]
		var b0: Vector3 = ln[1]
		var rp := Models.box(r, Vector3(0.03, 0.03, a0.distance_to(b0)), (a0 + b0) / 2.0, rope)
		rp.basis = Basis.looking_at((b0 - a0).normalized(), Vector3.UP if absf((b0 - a0).normalized().y) < 0.95 else Vector3.RIGHT)
	for lay in [[2.62, 0.75, 4.3, 2.6, plate], [3.36, 0.7, 4.5, 2.95, plate2], [4.05, 0.14, 4.7, 3.15, rib]]:      # 艏楼：一层层外飘的尖角
		var pm := PrismMesh.new()
		pm.size = Vector3(lay[2], lay[3], lay[1])
		var pn := MeshInstance3D.new()
		pn.mesh = pm
		pn.material_override = lay[4]
		pn.basis = Basis(Vector3(0, 0, 1), Vector3(-1, 0, 0), Vector3(0, -1, 0))
		pn.position = Vector3(-5.3 - lay[3] / 2.0, lay[0] + lay[1] / 2.0, 0)
		r.add_child(pn)
	Models.box(r, Vector3(2.4, 0.9, 2.6), Vector3(5.0, 3.1, 0), Models.mat(Color(0.2, 0.22, 0.22)))      # 驾驶台
	for x in [4.86, 5.94]:      # 舱门两侧收口的门柱
		Models.box(r, Vector3(0.1, 2.0, 0.4), Vector3(x, 1.0, 2.1), rib)
	Models.box(r, Vector3(1.18, 0.1, 0.4), Vector3(5.4, 1.98, 2.1), rib)
	for x in [-3.4, -1.0, 1.4, 3.2]:      # 舱内肋骨
		for s in [-1.0, 1.0]:
			Models.box(r, Vector3(0.08, 2.5, 0.12), Vector3(x, 1.25, s * 1.84), rib)
		Models.box(r, Vector3(0.1, 0.14, 3.8), Vector3(x, 2.5, 0), rib)
	# 船首柱
	Models.box(r, Vector3(2.6, 0.18, 0.18), Vector3(-6.6, 3.2, 0), rib, Vector3(0, 0, -16))   # 船首斜桅
	return r
