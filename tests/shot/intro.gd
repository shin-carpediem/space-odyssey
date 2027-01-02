extends RefCounted
# 登場の場面 (core/intro.gd) の続き絵。石室の中から、番人のそばまで歩き、AT 秒ごとに止めて撮る。終わりに、戻った視点も撮る
# ARGS='AT=.3,1.1,1.8,2.6,3.6,4.1,4.7,5.6' tests/shot/run.sh intro 200    FILM=1 なら止めずに流し、始まりと終わりを知らせる (録画用)
func run(t: ShotStage) -> void:
	await t.boot(false, false); var g := t.g; var p := t.planet("地球"); g.hud.help = false; g.monsters.wait = 1e9; g.fauna.wait = 1e9; Intro.shows = true
	if t.arg("TOUCH") == "1": Controls.touch = true; for q in g.hud.get_children(): if q is Touch: q.show()
	g._fit_scale(); var n: Node3D = p.ruins[range(p.ruins.size()).filter(func(i: int) -> bool: return Monsters.guard(p, i) == t.arg("KIND", "氷晶兵"))[0]]
	await t.stand(n.position + n.basis.z * 33 + n.basis.x); g.walker.facing = -n.basis.z
	var from := Time.get_ticks_msec(); while Time.get_ticks_msec() - from < 90000 and not (g.prewarm.ready(n.get_meta("asked", [["", null]])) and p.settled()): await t.frames(1)
	print("支度 %.1f 秒" % ((Time.get_ticks_msec() - from) / 1000.0)); await t.shot("0前"); print("支度の残り ", g.prewarm._side.size()); print("FILM:start"); t.press(KEY_W, true); await t.until(func() -> bool: return g.intro.on, 15); t.press(KEY_W, false)
	if t.arg("FILM") == "1":
		var beats := [0.0, .75, 1.375, 4.5, 5.25, 5.875]; var m := g.sound.music; var last := Time.get_ticks_usec(); var start := 0   # 打つ所ごとに、場面と曲の秒を比べる。曲が鳴りだしてからの、時計の秒も
		while g.intro.on:
			var now := Time.get_ticks_usec(); if now - last > 80000: print("止まり %.3f 秒に %.2f 秒" % [g.intro.t, (now - last) / 1e6])
			last = now; if start == 0 and m.opened() >= 0: start = now - int(m.opened() * 1e6)
			if beats and g.intro.t >= beats[0]: print("拍 %.3f: 場面 %.3f 曲 %.3f 時計 %.3f" % [beats.pop_front(), g.intro.t, m.opened(), (now - start) / 1e6])
			await t.process_frame
		from = Time.get_ticks_msec(); while Time.get_ticks_msec() - from < 3000: await t.process_frame
		print("FILM:end"); return
	var k := 1
	for s in t.arg("AT", ".5,1.4,2.2,2.95,3.7,4.4,4.65,5.5").split(","):
		while g.intro.on and g.intro.t < float(s): await t.process_frame
		t.paused = true; await t.shot("%d_%s秒" % [k, s]); t.paused = false; k += 1
	while g.intro.on: await t.process_frame
	await t.shot("9戻った"); g.sound.music._drop()   # 曲が鳴ったまま終わると、片づけ残しの知らせが出る
