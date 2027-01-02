extends RefCounted
# 洞窟の相手の、登場の場面 (core/intro.gd) の続き絵。部屋へ歩いて入り、AT 秒ごとに止めて撮る。 ARGS='WHO=キリマンジャロ' か 'WHO=グランドキャニオン' tests/shot/run.sh debut 200
const FROM := {"キリマンジャロ": [Vector3(-79, 15, 3.5), Vector3(-54, 15, -2)], "グランドキャニオン": [Vector3(-21, 5, -33), Vector3(-21, 5, -64)]}   # 遺産の節の座標の [立つ所, 向かう所]
func run(t: ShotStage) -> void:
	await t.boot(false, false); var g := t.g; var p := t.planet("地球"); g.hud.help = false; g.monsters.wait = 1e9; g.fauna.wait = 1e9; Intro.shows = true
	var who := t.arg("WHO", "キリマンジャロ"); var n: Node3D = p.wonders.filter(func(q): return q.get_meta("name") == who)[0]; var at: Vector3 = n.transform * FROM[who][0]; var to: Vector3 = n.transform * FROM[who][1]
	var put := func() -> void: var d := at.normalized(); g.walker.pos = p.position + d * p.rocks.under(d, at.length()); g.walker.halt(); g.walker.grounded = true; g.walker.facing = (to - at).slide(d).normalized()
	await t.stand(n.transform * Vector3(0, 0, 60)); put.call(); var from := Time.get_ticks_msec(); var foe: Denizen = null
	while Time.get_ticks_msec() - from < 90000:
		put.call(); await t.process_frame; for f in g.monsters.list: if f is Denizen and f.cave.node == n: foe = f
		if foe and foe.prepared() and p.settled() and foe.born > 2: break
	print("支度 %.1f 秒 %s %s" % [(Time.get_ticks_msec() - from) / 1000.0, foe, foe and foe.debut]); await t.shot("0前"); t.press(KEY_W, true); await t.until(func() -> bool: return g.intro.on, 15); t.press(KEY_W, false); print("始まった ", g.intro.on)
	var k := 1
	for s in t.arg("AT", "").split(",", false):
		while g.intro.on and g.intro.t < float(s): await t.process_frame
		t.paused = true; await t.shot("%02d_%s" % [k, s]); t.paused = false; k += 1
	while g.intro.on: await t.process_frame
	await t.shot("99戻った"); await t.secs(1.5); await t.shot("99後")
