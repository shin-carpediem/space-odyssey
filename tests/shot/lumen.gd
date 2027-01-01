extends RefCounted
# 光の街: 洞窟の中、街、消える橋、断面との戦い。どれも、実際に歩いている人の目から撮る。 ARGS='ONLY=3,B'
var t: ShotStage; var l: Lumen; var p: Planet; var g: Game
func want(name: String) -> bool: return t.arg("ONLY") == "" or Array(t.arg("ONLY").split(",")).any(func(q): return name.begins_with(q))
func aim(to: Vector3) -> void: var w := g.walker; var d := to - (w.pos - p.position + w.pos.normalized() * 1.7); var up := (w.pos - p.position).normalized(); w.facing = d.slide(up).normalized(); w.pitch = asin(d.normalized().dot(up))
func put(v: Vector3, to: Vector3) -> void:   # どちらも街の座標。v は足もと
	var w := g.walker; w.pos = p.position + l.transform * l.in_town(v).origin; w.vel = Vector3.ZERO; w.rise = 0; w.grounded = true; aim(l.transform * l.in_town(to).origin)
func wave(front: float) -> void: l.t = fposmod(front, Lumen.GAP) / Lumen.SPEED   # 灯りの波の先が、まん中の塔から front m の所に来ている時
func see(name: String, from: Vector3, to: Vector3, front: float) -> void:
	if not want(name): return
	put(from, to); wave(front - 6); await t.secs(.9); put(from, to); await t.frames(2); await t.shot(name)
func run(s: ShotStage) -> void:
	t = s; await t.start(); p = t.earth; g = t.g; l = p.lumen; g.hud.visible = false; var n := l.host; g.star.position = p.position + p.global_basis * (n.position.normalized() * .62 + n.basis * Vector3(-.75, 0, .15)).normalized() * 60000
	g.walker.pos = p.position + n.transform * Vector3(-60, 1, 66); await t.secs(1); l.make()
	for q: Array in [["1入口の外", Vector3(-70, 1, 74), Vector3(-36, 8, 42)], ["1入口の中", Vector3(-38, 1, 44), Vector3(-26, 3, 31)], ["2振り返る", Vector3(-23, 1, 27.5), Vector3(-39, 3, 45)], ["2闇の中", Vector3(-7, 1, 9), Vector3(-3, 2.2, -4)]]:
		if want(q[0]): g.walker.pos = p.position + n.transform * (q[1] as Vector3); g.walker.grounded = true; await t.secs(1.5); aim(n.transform * (q[2] as Vector3)); await t.frames(3); await t.shot(q[0])
	l.show_(g, true)
	if want("2出口"): g.walker.pos = p.position + l.transform * Vector3(6.5, 1, -19); await t.secs(1); aim(l.transform * Vector3(12.5, 4, -31)); wave(160); await t.frames(3); await t.shot("2出口")
	await see("3出た所", Vector3(-3, 0, 192), Vector3(4, 46, 0), 195); await see("3波が渡る", Vector3(-3, 0, 192), Vector3(4, 46, 0), 60)
	await see("4橋の上", Vector3(.5, 8, 103), Vector3(-1, 17, 40), 330); await see("4高い床", Vector3(-36, 11, 93), Vector3(6, 14, 52), 330); await see("4水の上", Vector3(15, 0, 152), Vector3(-4, 24, 80), 330); await see("4塔の足もと", Vector3(-3, 13, 64), Vector3(1, 62, 0), 230); await see("4門を振り返る", Vector3(10, 0, 160), Vector3(0, 6, 206), 190)
	if want("5"):
		var b: Lumen.Span = l.spans[0]; var eye := Vector3(-3, 8, 101); var to := Vector3(-34, 8, 89)
		put(eye, to); wave(175); await t.secs(2.5); await t.shot("5橋がある"); wave(330); await t.secs(3.6); await t.shot("5消えていく"); await t.secs(2); await t.shot("5消えた")
		wave(175); await t.secs(2.5); put(Vector3(-20, 9.9, 94.7), to); wave(330); await t.secs(6); await t.shot("5乗っている間は残る")
	for i in 8: await see("F%d歩く" % i, Vector3(-3, 0, 192 - i * .15), Vector3(4, 30, 0), 190)   # 線のちらつき: 少しずつ進む
	if want("矢印"):
		g.hud.visible = true; for q: Array in [["矢印 街を背に", Lumen.FIELD + Vector3(-9, 0, 37), Lumen.FIELD + Vector3(-60, 12, 160)], ["矢印 街の中", Vector3(-3, 0, 192), Vector3(-60, 40, 0)]]: put(q[1], q[2]); g.monsters.wait = 0; await t.secs(3); put(q[1], q[2]); await t.secs(1); await t.shot(q[0])
		g.hud.visible = false
	if want("B"): await fight()
func fight() -> void:
	var foot := Lumen.FIELD + Vector3(-9, 0, 37); var mid := Lumen.FIELD + Vector3(-3, 12, 0); wave(300); put(foot, mid); g.monsters.wait = 0; await t.until(func(): return g.monsters.list.any(func(f): return f is Section), 10)
	var s: Section = g.monsters.list.filter(func(f): return f is Section)[0]; var on := func(what: String, sec: float) -> void:
		await t.until(func(): put(foot, mid); return s.act == what and s.t >= sec, 40)
	await t.secs(4); put(foot, mid); await t.frames(2); await t.shot("B1静か"); s.strike(20, 1); await on.call("wake", 2.6); await t.shot("B2動きだす")
	await on.call("warn", 2.3); await t.shot("B3予兆1 寝る幕"); await on.call("strike", .22); await t.shot("B4落ちる"); await on.call("open", 2.2); await t.shot("B5芯を通る")
	await on.call("warn", 2.3); await t.shot("B6予兆2 走る幕"); await t.until(func(): put(foot, mid); return s.act == "strike" and s._turn % 2 == 0 and s.t > .3 and s.t < .6, 60); await t.shot("B7走る")
	for i in 3:
		s.strike(900, 10 + i); if i == 2: break
		s._turn = 1   # 次は、立った幕の番。輪の形がよく見える
		await t.until(func(): put(foot, mid); return s.act == "warn" and s._sweep > .55 and s._lie < .1 and s._core < .03, 90); await t.shot("B8傷%d" % (i + 1))
	await t.until(func(): put(foot, mid); return s.dying > 5.2, 20); await t.shot("B9最期")
