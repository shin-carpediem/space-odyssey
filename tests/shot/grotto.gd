extends RefCounted
# 氷河の奥の、水晶の別世界を、入口から大空洞まで順に撮る。 ARGS='ONLY=03,10' で場面を、H=-20 で日の高さを選ぶ
func run(t: ShotStage) -> void:
	await t.start(); var g := t.g; var p: Planet = t.earth; var c: Cave = p.caves.filter(func(q): return q.node.get_meta("name") == Grotto.WHERE)[0]; var n := c.node; var way := Curve3D.new(); for v in c.path.slice(0, -1): way.add_point(Vector3(v.x, v.y, v.z))
	var tri: TriangleMesh = n.mesh.generate_triangle_mesh(); var spots: Dictionary = n.mesh.get_meta("spots"); var hall: Vector3 = spots.heart; var peep: Array = spots.peep; var high := deg_to_rad(float(t.arg("H", "38"))); var up := n.position.normalized()
	g.star.position = p.position + p.global_basis * (up * sin(high) + (n.basis.x * .9 - n.basis.z * .44) * cos(high)) * 60000
	var floor_ := func(l: Vector3) -> Vector3: var h := tri.intersect_ray(l + Vector3.UP * 1.0, Vector3.DOWN); return h.position if not h.is_empty() else l
	var on := func(s: float) -> Vector3: return floor_.call(way.sample_baked(s))
	var see := func(name: String, foot: Vector3, to: Vector3) -> void:
		if t.arg("ONLY") != "" and not Array(t.arg("ONLY").split(",")).any(func(q): return name.begins_with(q)): return
		await t.stand(n.transform * foot); g.walker.place(p.position + n.transform * foot, p.global_basis * n.basis.x); for i in 3: await t.look(n.transform * to); await t.secs(.6)
		await t.shot(name)
	var out := (n.basis.inverse() * c.out).normalized(); var mouth: Vector3 = on.call(1.0); var gate: float = way.get_closest_offset(hall + Vector3(0, 14, -31)); var win := way.get_closest_offset(peep[1])
	await t.stand(n.transform * (mouth + out * 40)); await t.secs(5)
	for q in [["01外", 34, 9], ["02割れ目の前", 13, 5]]: var l: Vector3 = mouth + out * float(q[1]) + Vector3(0, 0, 9); var d := (n.transform * l).normalized(); await see.call(q[0], n.transform.affine_inverse() * (d * (p.R + p.ground(d))), mouth + Vector3.UP * float(q[2]))
	for q in [["03氷の通路", 8.0], ["04光の落ちる所", 53.0], ["05氷の近く", 26.0], ["06最初の水晶", gate * .42], ["07変わる", gate * .58], ["08水晶の通路", gate * .84], ["09大空洞の口", gate - 9]]:
		var a: Vector3 = on.call(q[1]); var b: Vector3 = way.sample_baked(q[1] + 14) if q[1] < gate - 10 else hall + Vector3.UP * 7; var side := (b - a).cross(Vector3.UP).normalized()
		await see.call(q[0], a + side * (1.6 if q[0].begins_with("05") else 0.0), a + side * 3 + Vector3.UP * 1.7 + (b - a) * .1 if q[0].begins_with("05") else b)
	var by := (peep[1] as Vector3).direction_to(peep[2]); await see.call("10窓", floor_.call(peep[1] - by * 1.2), peep[2] + Vector3(14, 2, 2))
	await see.call("11大空洞に出る", floor_.call(hall + Vector3(0, 1, -27)), hall + Vector3(0, 11, 4)); await see.call("12柱を見上げる", floor_.call(hall + Vector3(9, 1, -5)), hall + Vector3(-20, 15, 2)); await see.call("13床", floor_.call(hall + Vector3(-4, 1, 8)), hall + Vector3(3, 0, 20)); await see.call("14奥から口を振り返る", floor_.call(hall + Vector3(3, 1, 24)), hall + Vector3(-1, 8, -30))
	if t.arg("ONLY") == "3": await _hoops(t, n, hall, floor_); return
	if t.arg("ONLY") != "" and not t.arg("ONLY").split(",").has("2"): return
	# 応える水晶: 通路で鳴らし、光が走るところと、大空洞が応えるところ
	var q: Grotto.Glitter = n.get_children().filter(func(o): return o is Grotto.Glitter)[0]; var from := gate * .5; var a := on.call(from) as Vector3
	await see.call("20鳴らす前", a, way.sample_baked(from + 16)); q.waves = [[from + 3, .0, 1.0, way.sample_baked(from + 3), true]]
	for w in [["21鳴った所", .10], ["22光が走る", .45]]: q.waves[0][1] = w[1]; Engine.time_scale = .001; await t.frames(3); await t.shot(w[0]); Engine.time_scale = 1
	for w in q.waves: w[1] = 8.9
	await t.secs(1); await see.call("23大空洞の前", floor_.call(hall + Vector3(0, 1, -27)), hall + Vector3(0, 11, 4)); q.waves = [[gate - 40, .84 + 1.7, 1.0, way.sample_baked(gate - 40), true]]; Engine.time_scale = .001; await t.frames(3); await t.shot("24大空洞が応える"); Engine.time_scale = 1
	for l: Vector3 in [Vector3(24, 6, -8), Vector3(20, 0, 6), Vector3(23, 9, 8)]: p.grand.strike(n.transform * (hall + l), 24)
	await t.secs(8); await see.call("25技の跡", floor_.call(hall + Vector3(8, 1, 0)), hall + Vector3(24, 5, 0))

# 無数の輪: 眠る、向く、三つの攻めの予兆と当たる所、最期。 ARGS='ONLY=3'
func _hoops(t: ShotStage, n: Node3D, hall: Vector3, floor_: Callable) -> void:
	var g := t.g; var p: Planet = t.earth; var foot: Vector3 = floor_.call(hall + Vector3(-2, 1, -20)); var to := hall + Vector3(0, 9, 3); await t.stand(n.transform * foot); g.walker.place(p.position + n.transform * foot, p.global_basis * n.basis.x)
	for i in 60: await t.look(n.transform * to); if not g.monsters.list.any(func(q): return q is Hoops): await t.secs(.1)
	var h: Hoops = g.monsters.list.filter(func(q): return q is Hoops)[0]; await t.secs(1); await t.shot("30眠る"); h.wake()
	var snap := func(name: String, act: String, sec: float) -> void:
		for i in 900: if h.act != act or h.t < sec: await t.frames(1)
		g.walker.place(p.position + n.transform * foot, p.global_basis * n.basis.x); await t.look(n.transform * to); await t.shot(name)
	await snap.call("31向く", "wake", 1.5); await snap.call("32みな向いた", "wake", 2.9); await snap.call("33筒の予兆", "warn", 2.4); await snap.call("35光の輪", "strike", .15); to = hall + Vector3(-2, 2, -10)
	h.stage = 1; h.hp = h.row[5] * .62; h.turn = 1; h._do("warn"); await snap.call("40入れ子の球", "warn", 1.7); await snap.call("41床の印", "warn", 3.2); await snap.call("42降る", "strike", .5)
	h.stage = 2; h.hp = h.row[5] * .3; h.turn = 1; h._do("warn"); await snap.call("50二本", "warn", 2.8); to = hall + Vector3(0, 9, 3); g.monsters.hit_near(h.heart(), 40, 1e6, 99); await t.secs(3.0); await t.shot("60降りる"); await t.secs(1.6); await t.shot("61鳴る")
