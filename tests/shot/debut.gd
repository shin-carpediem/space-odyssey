extends RefCounted
# 洞窟の相手の、登場の場面 (core/intro.gd) の続き絵。部屋へ歩いて入り、AT 秒ごとに止めて撮る。 ARGS='WHO=キリマンジャロ' か 'WHO=グランドキャニオン' か 'WHO=浮いた街' tests/shot/run.sh debut 200
const FROM := {"キリマンジャロ": [Vector3(-79, 15, 3.5), Vector3(-54, 15, -2)], "グランドキャニオン": [Vector3(-21, 5, -33), Vector3(-21, 5, -64)]}   # 遺産の節の座標の [立つ所, 向かう所]
func run(t: ShotStage) -> void:
	await t.boot(false, false); var g := t.g; var p := t.planet("地球"); g.hud.help = false; g.monsters.wait = 1e9; g.fauna.wait = 1e9; Intro.shows = true
	if t.arg("WHO") == "浮いた街": await up(t); await roll(t); return
	var who := t.arg("WHO", "キリマンジャロ"); var n: Node3D = p.wonders.filter(func(q): return q.get_meta("name") == who)[0]; var at: Vector3 = n.transform * FROM[who][0]; var to: Vector3 = n.transform * FROM[who][1]
	var put := func() -> void: var d := at.normalized(); g.walker.pos = p.position + d * p.rocks.under(d, at.length()); g.walker.halt(); g.walker.grounded = true; g.walker.facing = (to - at).slide(d).normalized()
	await t.stand(n.transform * Vector3(0, 0, 60)); put.call(); var from := Time.get_ticks_msec(); var foe: Denizen = null
	while Time.get_ticks_msec() - from < 90000:
		put.call(); await t.process_frame; for f in g.monsters.list: if f is Denizen and f.cave.node == n: foe = f
		if foe and foe.prepared() and p.settled() and foe.born > 2: break
	print("支度 %.1f 秒 %s %s" % [(Time.get_ticks_msec() - from) / 1000.0, foe, foe and foe.debut]); await roll(t)

# 部屋へ歩いて入り、場面を撮る。FILM=1 なら止めずに流し、始まりと終わりを知らせる (録画用)
func roll(t: ShotStage) -> void:
	var g := t.g; await t.shot("0前"); print("FILM:start"); t.press(KEY_W, true); await t.until(func() -> bool: return g.intro.on, 15); t.press(KEY_W, false); print("始まった ", g.intro.on)
	if t.arg("FILM") == "1":
		while g.intro.on: await t.process_frame
		await t.secs(5); print("FILM:end"); return
	var k := 1
	for s in t.arg("AT", "").split(",", false):
		while g.intro.on and g.intro.t < float(s): await t.process_frame
		t.paused = true; await t.shot("%02d_%s" % [k, s]); t.paused = false; k += 1
	while g.intro.on: await t.process_frame
	await t.shot("99戻った"); await t.secs(1.5); await t.shot("99後")

# 昇る石に乗って浮いた街へ上がり、怪物の足場の縁に立つ
func up(t: ShotStage) -> void:
	var g := t.g; var p := t.planet("地球"); var a := p.aloft; var c := a.well; var high := a.host.position.normalized(); await t.stand(c.mouth + c.out * 24); await t.secs(3)
	for i in 900: if not a.ready_(): await t.frames(1)
	var low := a.host.position + high * Pillars.FLOOR; await t.stand(low - c.out * 2.5); g.walker.place(p.position + low - c.out * 2.5, c.out); a._armed = true
	for i in 3000: if not a.inside() or a._t >= 0: await t.frames(1)
	var l := Aloft.FIELD + Vector3(-16, .1, 27); var at := a.transform * Aloft.on(l).origin; var to := a.transform * Aloft.on(Aloft.FIELD).origin
	g.walker.place(p.position + at, (to - at).normalized()); a._fell = -1; a._spot = l; a._seen = l; a._armed = false; g.walker.pitch = .2; await t.secs(3)
	for i in 900: if not g.monsters.list.any(func(f: Monsters.Foe) -> bool: return f is Lacquer and f.prepared() and f.debut): await t.frames(1)
