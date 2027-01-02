extends "res://tests/base.gd"
# 洞窟 (world/cave.gd): 中と外、奥行き、暗さ、遠くの印、雨の置き場所、技の届き方
func run() -> void:
	var p := Planet.new(); root.add_child(p); p.setup(Galaxy.bodies().filter(func(b): return b.theme == "earth")[0], 1); p.position = Vector3.ZERO
	var n: Node3D = p.wonders.filter(func(q): return q.get_meta("name") == "サガルマータ")[0]; var at := func(x: float, y: float, z: float) -> Vector3: return n.transform * Vector3(x, y, z)
	# 入口から奥へ下り、元の地面より低い所で折り返して、上の道の下を通る
	var c := Cave.new(n, [Vector4(0, 3, 40, 4), Vector4(0, 3, 0, 4), Vector4(20, -8, 0, 4), Vector4(0, -20, 30, 12)]); p.caves.append(c)
	title = "奥行き"
	near_eq(c.into(at.call(0, 2, 30)), 10, .1, "入口から 10m"); eq(c.into(at.call(0, 2, 43)), -1.0, "入口の手前は外"); eq(c.into(at.call(9, 3, 20)), -1.0, "壁の向こうは外"); eq(c.into(at.call(0, 60, 0)), -1.0, "山の上は外")
	check(c.into(at.call(0, -19, 28)) > 80 and c.into(at.call(0, 3, 28)) < 13, "上下に重なる道を取り違えない。地面より低くても中")
	title = "中の決まり"; var deep: Vector3 = at.call(0, -19, 28); var way: Vector3 = at.call(0, 3, 38.5); var far: Vector3 = at.call(0, 3, 400)
	check(p.gloom_at(deep) == 1 and p.gloom_at(way) == 0 and p.gloom_at(far) == 0, "奥だけ暗い")
	check(p.walled(deep, far) and not p.walled(deep, at.call(0, 3, 10)) and not p.walled(way, far) and not p.walled(far, deep), "奥からは、外の遠くの印が見えない")
	for from: Vector3 in [deep, way, at.call(0, 3, 55), at.call(12, 3, 48)]:
		var box: Array = p.open_air(from); var to: Transform3D = box[0]; var near := INF
		for x in [-22, 0, 22]: for z in [-1, 1]: near = minf(near, (to * Vector3(x, 0, z * box[1]) - c.mouth).dot(to.basis.z))
		check(near > .5, "雨は、入口の外にだけ降る (%.1f m)" % near)
	check(p.open_air(far)[1] == 22 and p.open_air(far)[0].origin == far, "離れれば、雨はその場に降る")
	title = "技"; var w := p.grand; w.strike(at.call(0, 3, 12), 40); check(w._busy.is_empty(), "中で放った技は、岩の外の面を欠けさせない"); w.strike(at.call(0, 30, 55), 40); check(not w._busy.is_empty(), "外からは欠ける")
	for i in 2000: if not w._busy.is_empty(): OS.delay_msec(2); await process_frame
	p.rocks.drop(); p.free()
	await _marks()

# 本当に穴のあいた岩の中で、大きな技を何度も放つ
func _marks() -> void:
	const R := 1000.0; var c := CSGCombiner3D.new(); root.add_child(c)
	for q in [[Vector3(80, 50, 90), Vector3(0, 20, 0), 0], [Vector3(26, 11, 26), Vector3(0, 7.5, -10), 2], [Vector3(5, 5, 50), Vector3(0, 4.5, 25), 2]]: var b := CSGBox3D.new(); b.size = q[0]; b.position = q[1]; b.operation = q[2]; c.add_child(b)
	for i in 3: await process_frame
	var st := SurfaceTool.new(); st.create_from(c.get_meshes()[1], 0); st.index(); var mesh := st.commit(); mesh.surface_set_material(0, Themes.mat(Color.RED)); mesh.set_meta("closed", true); c.free()
	var n := MeshInstance3D.new(); n.mesh = mesh; n.position.y = R; root.add_child(n); var rocks := Footing.new([n], R); var b := Breakage.new(); root.add_child(b)
	var h := b.add("岩", mesh, n.transform, func(m: Mesh) -> void: n.mesh = m if m else mesh); var cave := Cave.new(n, [Vector4(0, 4.5, 45, 4.5), Vector4(0, 4.5, 3, 4.5), Vector4(0, 7.5, -10, 20)]); var eye := Vector3(0, R + 7, -10); var most := 0
	for at: Vector3 in [eye, Vector3(13, R + 7, -10), Vector3(0, R + 2, -14), Vector3(0, R + 13, -10), Vector3(2.5, R + 5, 20)]:
		var got := cave.marks(rocks, at, 40); most = maxi(most, got.size())
		for q in got: b.hit(q, Wounds.SCAR)
		for i in 2000: if h.task >= 0 or not h.hits.is_empty(): OS.delay_msec(2); await process_frame
	check(not h.bites.is_empty() and most <= Cave.MARKS and h.bites.all(func(q: Array) -> bool: return q[1] < 1.3 and cave.into(q[0]) >= 0), "中の壁と床に、浅い跡が残る (%d か所)" % h.bites.size())
	var seen := Footing.new([n], R); var far := 0.0
	for i in 24: far = maxf(far, seen.reach(eye, Vector3.BACK.rotated(Vector3.UP, .3 + i * (TAU - .6) / 23), 200))
	check(far < 24, "何度放っても、外へ抜けない (いちばん遠い壁 %.1f m)" % far)
	check(seen.reach(eye + Vector3.DOWN * 3, Vector3.BACK, 200) == 200, "出口はふさがらない"); check(seen.reach(eye, Vector3.DOWN, 20) < 7, "床は抜けない (%.1f m)" % seen.reach(eye, Vector3.DOWN, 20))
	rocks.drop(); seen.drop(); b.free(); n.free()
