extends RefCounted
# 洞窟と別世界の、登場の場面 (core/intro.gd) の続き絵。相手のそばまで寄って、AT 秒ごとに止めて撮る。終わりに、戻った視点も撮る。撮り方は intro.gd と同じ
# ARGS='SONG=crystal_hall,lumen&AT=.3,1.1,2.6' tests/shot/run.sh intro_den 300    FILM=1 なら止めずに流し、始まりと終わりを知らせる (録画用)
func run(t: ShotStage) -> void:
	await t.boot(false, false); var g := t.g; g.hud.help = false; g.monsters.wait = 1e9; g.fauna.wait = 1e9; Intro.shows = true; g._fit_scale()
	for song in t.arg("SONG", "crystal_hall,lumen").split(","): await one(t, song)
func one(t: ShotStage, song: String) -> void:
	var g := t.g; var p := t.planet("地球"); var steps: Array   # 歩いて寄る所。星の座標
	if song == "lumen":
		var l := p.lumen; var n := l.host; await t.land(p, n.position.normalized()); g.walker.pos = p.position + n.transform * Vector3(-52, 1, 58); g.walker.grounded = true; await t.built(l.ready_, 90.0)
		l.show_(g, true); steps = range(30, 13, -1).map(func(z: int) -> Vector3: return l.transform * l.in_town(Lumen.FIELD + Vector3(-3, .1, z)).origin)
	elif song == "gears":
		var c: Cave = p.caves.filter(func(q: Cave) -> bool: return q.song == song)[0]; await t.land(p, (c.mouth + c.out * 24).normalized()); if t.arg("WALK") != "1": p.works.make(true)
		steps = range(60).map(func(i: int) -> Vector3: return c.node.transform * (Sheet.MID + Vector3(0, .05, 11 - i * .2)))
	else:
		var c: Cave = p.caves.filter(func(q: Cave) -> bool: return q.song == song)[0]; var hall: Vector3 = c.node.mesh.get_meta("spots").heart; await t.land(p, (c.mouth + c.out * 24).normalized())
		steps = range(60).map(func(i: int) -> Vector3: return c.node.transform * (hall + Vector3(-2, .3, -30 + i * .25)))
	var go := func(at: Vector3, to: Vector3) -> void: var w := g.walker; w.pos = p.position + at; w.vel = Vector3.ZERO; w.rise = 0; w.grounded = true; w.facing = (to - at).slide(at.normalized()).normalized(); w.pitch = .2
	var mine := func() -> Array: return g.monsters.list.filter(func(f: Monsters.Foe) -> bool: return f.ward != "" and Music.of(f) == song)
	if t.arg("WALK") == "1":   # 入口の外から、歩く速さで道に沿って入り、相手のそばに着いてから出会うまでの秒を測る (歯車の街)
		var c: Cave = p.caves.filter(func(q: Cave) -> bool: return q.song == song)[0]; var began := Time.get_ticks_msec(); var there := 0.0; var clock := func() -> float: return (Time.get_ticks_msec() - began) / 1000.0
		while not g.intro.on and clock.call() < 200:
			var far: float = clock.call() * 5.0 - 24; var mid: Vector3 = c.mouth - c.out * far if far < 1 else c.along(far); var d := mid.normalized(); var at := d * (p.R + p.deck(d, mid.length() + 1)); var foe: Array = mine.call()
			if there > 0 or (foe and foe[0].gap(at) < 11): if there == 0: there = clock.call(); print("着いた %.1f 秒" % there)
			if there == 0: go.call(at, at + (c.along(far + 3) - at if far > 1 else -c.out))
			elif foe: go.call(g.walker.pos - p.position, foe[0].heart())
			await t.process_frame
		print("支度 %s 段、出会うまで %.1f 秒、着いてからの待ち %.1f 秒" % [p.works._fit, clock.call(), clock.call() - there]); return
	var from := Time.get_ticks_msec(); while not g.intro.on and Time.get_ticks_msec() - from < 240000 and (mine.call().is_empty() or not mine.call()[0].prepared() or not p.settled() or (song == "gears" and p.works._fit < 3) or Time.get_ticks_msec() - from < 4000): go.call(steps[0], steps[-1]); await t.frames(1)
	print("支度 %.1f 秒" % ((Time.get_ticks_msec() - from) / 1000.0)); var f: Monsters.Foe = mine.call()[0]; go.call(steps[0], f.heart()); await t.frames(2); await t.shot(song + "0前"); print("FILM:start")
	for at: Vector3 in steps:
		if g.intro.on: break
		go.call(at, f.heart()); await t.frames(4)
	print("始まり %s 人 %s" % [g.intro.on, g.walker.pos - p.position])
	if t.arg("FILM") == "1":
		var m := g.sound.music; var last := Time.get_ticks_usec(); var beat := 0.0; var worst := 0.0   # 半秒ごとに、場面と曲の秒を比べる。長く止まったコマも書く
		while g.intro.on:
			var now := Time.get_ticks_usec(); if now - last > 80000: print("止まり %s %.3f 秒に %.2f 秒" % [song, g.intro.t, (now - last) / 1e6])
			last = now; var sung := m.opened()
			if sung >= 0 and g.intro._back < 0: worst = maxf(worst, absf(g.intro.t - sung))
			if g.intro.t >= beat and g.intro._back < 0: print("拍 %s %.1f: 場面 %.3f 曲 %.3f 秒" % [song, beat, g.intro.t, sung]); beat += .5
			await t.process_frame
		print("ずれ %s いちばん大きい所 %.3f 秒" % [song, worst]); from = Time.get_ticks_msec(); while Time.get_ticks_msec() - from < 3000: await t.process_frame
		print("FILM:end"); return
	var k := 1
	for s in t.arg("AT", ".5,1.2,2.6,3.55,4.1,4.8,5.6,6.7").split(","):
		while g.intro.on and g.intro.t < float(s): await t.process_frame
		t.paused = true; await t.shot("%s%d_%s秒" % [song, k, s]); t.paused = false; k += 1
	while g.intro.on: await t.process_frame
	await t.shot(song + "9戻った"); g.sound.music._drop()   # 曲が鳴ったまま終わると、片づけ残しの知らせが出る
