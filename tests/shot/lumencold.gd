extends RefCounted
# 光の街へ初めて近づいて入る時の、長いコマ。SET=歩 (浜を 300 m 歩く) / 鳥 (入口のそばへ降りる)
func run(t: ShotStage) -> void:
	await t.start(); var g := t.g; Controls.touch = true; var p: Planet = t.earth; var how: String = t.arg("SET", "歩"); var l := p.lumen; var c := l.well; await t.secs(10)
	var way := Curve3D.new(); for v: Vector4 in c.path: way.add_point(l.host.transform * Vector3(v.x, .9, v.z))
	var out := c.out.slide(c.mouth.normalized()).normalized(); var deep := way.get_baked_length() - 3
	var at := func(s: float) -> Vector3:   # 入口から s m 奥の床。外は負
		if s >= 0: return way.sample_baked(s)
		var q := c.mouth + out * -s; var d := q.normalized(); return d * maxf(p.R + p.ground(d), (l.host.transform * Vector3(0, .5, 0)).length())
	var seen := []; var was := [Time.get_ticks_usec()]; var t0 := Time.get_ticks_usec()
	var tick := func(part: String, where: float) -> float:
		var now := Time.get_ticks_usec(); var ms: float = (now - was[0]) / 1000.0; was[0] = now; seen.append([ms, part, where])
		if ms > 100: print("PERF 長い %d ms %s %.0f m / %.1f 秒後 支度済み %d 残り %d 街 %s あと %d" % [ms, part, where, (now - t0) / 1e6, g.prewarm._done.size(), g.prewarm._side.size(), l._made, l._todo.size()])
		return minf(ms / 1000, .1)
	var stand := func(s: float) -> void: if not l.inside(): var a: Vector3 = at.call(s); var b: Vector3 = at.call(s + 3); g.walker.place(p.position + a, p.global_basis * (b - a)); g.walker.vel = Vector3.ZERO
	g.monsters.wait = 1e9; var s := -300.0
	if how == "鳥":
		g.bird.ride(); g.mode = Game.Mode.FLY; var up := c.mouth.normalized(); var from := c.mouth + out * 2400 + up * 900; var to := c.mouth + out * 26 + up * 7; var k := 0.0
		var fly := func(q: float) -> void: g.bird.position = p.position + from.lerp(to, q); g.bird.vel = Vector3.ZERO; g.bird.speed = 0; g.bird.basis = Basis.looking_at(to - from, up)
		for i in 200: fly.call(0.0); await t.process_frame
		was[0] = Time.get_ticks_usec(); t0 = was[0]
		while k < 1: fly.call(k); await t.process_frame; k += tick.call("鳥", from.lerp(to, k).distance_to(c.mouth)) / 5.5
		g.mode = Game.Mode.WALK; s = -14.0; k = 0
		while k < 2: stand.call(s); await t.process_frame; k += tick.call("降りた", s)
	else: stand.call(s); await t.process_frame; was[0] = Time.get_ticks_usec(); t0 = was[0]
	while s < deep and not l.inside(): stand.call(s); await t.process_frame; s += tick.call("歩く", s) * (16.0 if s < 0 else 8.0)
	print("PERF 中へ %s %.0f m" % [l.inside(), s]); var k := 0.0; var x := 0.0; var rise := l.host.basis.y * Lumen.RISE
	while k < 3.5: x = minf(s + k * 8, deep); var a: Vector3 = at.call(x); g.walker.pos = p.position + a + rise; g.walker.vel = Vector3.ZERO; g.walker.facing = (at.call(x + 3) - a).normalized(); await t.process_frame; k += tick.call("通路", x)
	# 街へ出て、まん中の方へ歩き、怪物のいる水の上へ
	for q: Array in [["街", Vector3(0, 0, 196), Vector3(-3, 0, 160), 5.0], ["水の上", Vector3(120, 0, 130), Lumen.FIELD + Vector3(-9, 0, 37), 5.0]]:
		k = 0
		while k < q[3]:
			var v: Vector3 = (q[1] as Vector3).lerp(q[2], k / q[3]); g.walker.pos = p.position + l.transform * l.in_town(v).origin; g.walker.vel = Vector3.ZERO; var d: Vector3 = l.transform * l.in_town(Vector3(0, 20, 0) if q[0] == "街" else Lumen.FIELD + Vector3.UP * 12).origin - (g.walker.pos - p.position); g.walker.facing = d.slide(g.walker.pos.normalized()).normalized(); await t.process_frame; k += tick.call(q[0], k)

	k = 0
	while k < 5: await t.process_frame; k += tick.call("断面の前", k)
	seen.sort_custom(func(a, b): return a[0] > b[0]); print("PERF 最長 %s: コマ %d 遅い上位 %s" % [how, seen.size(), seen.slice(0, 8).map(func(q): return "%d ms (%s %d)" % [q[0], q[1], q[2]])])
	await t.shot("街"); print("PERF 済み"); print("OK lumencold 1 件中 0 件失敗")
