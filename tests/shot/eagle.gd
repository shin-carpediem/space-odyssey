extends RefCounted
# PART=背 なら、背からの眺めだけ。PART=冷 なら、始まってから WAIT 秒後に初めて呼んだ時の、長いコマ。WHERE=街,崖,森 で、そこで呼んだ時と降りる時。何も付けなければ、野で: 乗る、羽ばたく、旋回、急降下、引き起こし、降りる、飛び去る。 tests/shot/run.sh eagle
func run(t: ShotStage) -> void:
	if t.arg("PART", "") == "冷": await cold(t); return
	await t.start(); var g := t.g; var p := t.earth; g.hud.visible = t.arg("HUD", "") != ""; await t.secs(3)
	if t.arg("PART", "") == "背":
		await t.boarded(); await t.fly_at(p, p.cities[0].beside(2.6, 900.0), 150); g.set_process(false); var b := g.bird; b.speed = 90
		for q in [["滑空", 0.0, 0.0, Bird.GLIDE], ["上げ", 6.2832, 1.0, Bird.GLIDE], ["中ほど", 7.6, 1.0, Bird.GLIDE], ["下げ", 9.4248, 1.0, Bird.GLIDE], ["急降下", 0.0, 0.0, Bird.DIVE], ["しゃがむ", 0.0, 0.0, Bird.CROUCH]]: b._work = q[2]; b._beat = q[1]; b._bend(q[3], 99, 1); g.cam.transform = b.seat(); g.cam.fov = 75; await t.secs(.3); await t.shot("背_" + q[0])
		b._work = 0; for q in [["左を見る", .75, 0.0], ["右を見る", -.75, 0.0], ["右へ旋回", 0.0, 1.0]]: b.turn.x = q[2]; b.bank = -.6 * q[2]; b._bend(Bird.GLIDE.merged({"look": q[1]}), 99, 1); g.cam.transform = b.seat(); await t.secs(.3); await t.shot("背_" + q[0])
		b.stop(); b._work = 0; b._bend(Bird.GLIDE, 99, 1); g.cam.global_position = b.position + b.basis * Vector3(9, 7, -9); g.cam.look_at(b.position, b.basis.y); g.cam.fov = 60; await t.secs(.3); await t.shot("背_外"); return
	for who in t.arg("WHERE", "野").split(","):
		var at: Vector3 = {"野": t.here(), "街": p.cities[0].at(0, 0).origin, "崖": _foot(p, "グランドキャニオン"), "柱": _foot(p, "武陵源"), "森": p.things_near(t.here(), 900).filter(func(f): return f.kind == Fragile.TREE)[0].pos()}[who]
		g.bird._go(Bird.Way.AWAY); g.mode = Game.Mode.WALK; await t.stand(at); if who in ["崖", "柱"]: await t.look(p.wonders.reduce(func(a, b): return a if a.position.distance_to(at) < b.position.distance_to(at) else b).position)
		await t.secs(5); await t.shot(who + "_0立つ"); t.press(KEY_V, true); await t.frames(1); t.press(KEY_V, false); await t.shot(who + "_1乗った")
		for i in 3: await t.secs(.6); await t.shot(who + "_2飛ぶ%d" % i)
		if who == "野": await flight(t)
		t.press(KEY_F, true); await t.frames(2); t.press(KEY_F, false)
		for i in 12:
			await t.secs(.5); if g.mode == Game.Mode.WALK: break
			await t.shot(who + "_3降りる%02d" % i)
		await t.until(func(): return g.mode == Game.Mode.WALK, 20); await t.shot(who + "_4立った"); await t.secs(1.2); await t.look(g.bird.position - p.position); await t.shot(who + "_5飛び去る")

func flight(t: ShotStage) -> void:
	var g := t.g; var p := t.earth; t.press(KEY_W, true); await t.secs(3); await t.shot("野_2羽ばたく"); t.press(KEY_A, true); await t.secs(1); await t.shot("野_2旋回"); t.press(KEY_A, false); await t.secs(1)
	g.bird.position += (g.bird.position - p.position).normalized() * 700; var up := (g.bird.position - p.position).normalized(); g.bird.basis = Basis.looking_at((-g.bird.basis.z).slide(up).normalized() - up * .9, up); await t.secs(2); await t.shot("野_2急降下"); t.press(KEY_W, false)
	await t.fly_at(p, up, 60); g.bird.speed = 40; await t.secs(.3)

func _foot(p: Planet, who: String) -> Vector3:   # 岩のすぐ外の地面
	var n: Node3D = p.wonders.filter(func(q): return q.get_meta("name") == who)[0]; var k := 20.0
	while p.ground((n.position + n.basis.x * k).normalized()) > p.open_ground((n.position + n.basis.x * k).normalized()) + .5: k += 4
	return n.position + n.basis.x * (k + 8)

# 初めて来た人の状態で、東京のそとから始まり、WAIT 秒後に初めて鳥を呼ぶ。100 ms を超えたコマと、長い順の6つ
func cold(t: ShotStage) -> void:
	await t.boot(false, false); var g := t.g; g._eased = false; Controls.touch = t.arg("TOUCH", "") != ""; g.monsters.wait = 1e9; var wait := float(t.arg("WAIT", "8")); var seen := []; var was := [Time.get_ticks_usec()]; var t0: int = was[0]
	var run_ := func(part: String, sec: float) -> void:
		var end := Time.get_ticks_usec() + int(sec * 1e6)
		while Time.get_ticks_usec() < end:
			await t.process_frame; var now := Time.get_ticks_usec(); var ms: float = (now - was[0]) / 1000.0; was[0] = now; seen.append([ms, part]); if ms > 100: print("PERF 長い %d ms %s / %.1f 秒後" % [ms, part, (now - t0) / 1e6])
	await run_.call("立つ", wait); print("PERF 体を着けているか %s" % [g.bird._body != null]); g.call_bird(); var from := Time.get_ticks_msec()
	while g.mode != Game.Mode.FLY: await run_.call("待つ", .02)
	print("PERF 呼んでから乗るまで %.1f 秒" % ((Time.get_ticks_msec() - from) / 1000.0)); await run_.call("乗った", 3); await run_.call("飛ぶ", 5); g._land(); await run_.call("降りる", 9); g.call_bird(); await run_.call("また乗った", 3)
	for part in ["立つ", "待つ", "乗った", "飛ぶ", "降りる", "また乗った"]: var own := seen.filter(func(q): return q[1] == part).map(func(q): return int(q[0])); own.sort(); own.reverse(); print("PERF 最長 %s: %s" % [part, own.slice(0, 4)])
	await t.shot("冷えた"); print("OK eagle 1 件中 0 件失敗")
