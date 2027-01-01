extends RefCounted
# PART=背 なら、背からの眺めだけ。PART=流れ なら、一度呼んで飛び立つまでを、人の目のまま。PART=帰す なら、途中の取りやめ。PART=秒 なら、乗るまでの本当の秒数。AT=街 なら、街の中で。大きな鳥を、ゲームの流れのまま撮る: 呼ぶ、舞い降りる、乗る、羽ばたく、滑空、旋回、急降下、引き起こし、降りる、飛び去る。 tests/shot/run.sh eagle
func run(t: ShotStage) -> void:
	await t.start(); var g := t.g; var p := t.earth; g.hud.visible = t.arg("HUD", "") != ""; await t.secs(3)
	if t.arg("PART", "") == "背":
		await t.fly_at(p, p.cities[0].beside(2.6, 900.0), 150); g.set_process(false); var b := g.bird; b.speed = 90
		for q in [["滑空", 0.0, 0.0, Bird.GLIDE], ["上げ", 6.2832, 1.0, Bird.GLIDE], ["中ほど", 7.6, 1.0, Bird.GLIDE], ["下げ", 9.4248, 1.0, Bird.GLIDE], ["急降下", 0.0, 0.0, Bird.DIVE], ["しゃがむ", 0.0, 0.0, Bird.CROUCH]]: b._work = q[2]; b._beat = q[1]; b._bend(q[3], 99, 1); g.cam.transform = b.seat(); g.cam.fov = 75; await t.secs(.3); await t.shot("背_" + q[0])
		b._work = 0; for q in [["左を見る", .75, 0.0], ["右を見る", -.75, 0.0], ["右へ旋回", 0.0, 1.0]]: b.turn.x = q[2]; b.bank = -.6 * q[2]; b._bend(Bird.GLIDE.merged({"look": q[1]}), 99, 1); g.cam.transform = b.seat(); await t.secs(.3); await t.shot("背_" + q[0])
		b.stop()
		b._work = 0; b._bend(Bird.GLIDE, 99, 1); g.cam.global_position = b.position + b.basis * Vector3(9, 7, -9); g.cam.look_at(b.position, b.basis.y); g.cam.fov = 60; await t.secs(.3); await t.shot("背_外"); return
	var me := t.here(); var up := me.normalized(); g.walker.pitch = .22; var see := func(high: float) -> void: await t.look(g.bird.position - p.position + up * high)
	if t.arg("AT", "") == "街": await t.stand(p.cities[0].at(0, 0).origin); await t.secs(3); me = t.here()
	if t.arg("PART", "") == "秒":   # 初めて呼んだ時と、二度目の、本当の秒数
		for i in 2:
			var t0 := Time.get_ticks_msec(); t.press(KEY_V, true); await t.frames(1); t.press(KEY_V, false); while g.bird._body == null or g.bird._t == 0: await t.frames(1)
			var t1 := Time.get_ticks_msec(); await t.until(func(): return g.mode == Game.Mode.TWEEN, 20); var t2 := Time.get_ticks_msec(); await t.until(func(): return g.bird.way == Bird.Way.RIDE, 20); var t3 := Time.get_ticks_msec(); await t.until(func(): return g.mode == Game.Mode.FLY, 20)
			print("%d 回目: 読み込み %.2f / 着くまで %.2f / 背まで %.2f / 飛び立つまで %.2f 秒" % [i + 1, (t1 - t0) / 1000.0, (t2 - t0) / 1000.0, (t3 - t0) / 1000.0, (Time.get_ticks_msec() - t0) / 1000.0]); await t.fly_at(p, up, 30); t.press(KEY_F, true); await t.frames(2); t.press(KEY_F, false); await t.until(func(): return g.mode == Game.Mode.WALK, 8); await t.secs(22)
		await t.shot("秒"); return
	if t.arg("PART", "") == "帰す":   # 来る途中でもう一度押す。人の目のまま
		t.press(KEY_V, true); await t.frames(2); t.press(KEY_V, false); await t.until(func(): return g.bird._t > 2.2, 20); await see.call(0.0); await t.shot("帰す0"); t.press(KEY_V, true); await t.frames(2); t.press(KEY_V, false); Engine.time_scale = .12
		for i in 8: var at := .45 + .4 * (i + 1); await t.until(func(): return g.bird._t >= at, 120); await see.call(0.0); await t.shot("帰す%d" % (i + 1))
		Engine.time_scale = 1; return
	if t.arg("PART", "") == "流れ":   # 一度呼んで、背に乗って飛び立つまで。人の目のまま
		t.press(KEY_V, true); await t.frames(2); t.press(KEY_V, false); await t.until(func(): return g.bird._t > 0, 20); Engine.time_scale = .12; var t0 := g.clock
		for i in 14: var at := .5 * i + .6; await t.until(func(): return g.clock - t0 >= at, 120); await see.call(0.0); await t.shot("流れ%02d" % i); print("%d: %.2f %s %s 秒" % [i, g.clock - t0, Game.Mode.keys()[g.mode], Bird.Way.keys()[g.bird.way]])
		Engine.time_scale = 1; return
	t.press(KEY_V, true); await t.frames(2); t.press(KEY_V, false); await t.secs(.1)
	print("呼んだ: %s 隔たり %.0f m 秒" % [Bird.Way.keys()[g.bird.way], g.bird._goal.distance_to(me)])
	Engine.time_scale = .12
	for i in 9: var at: float = [1.0, 1.5, 1.9, 2.3, 2.6, 2.9, 3.1, 3.3, 3.5][i]; await t.until(func(): return g.bird._t >= at or g.bird.way != Bird.Way.COME, 90); await see.call(0.0); await t.shot("01呼ぶ%d" % i)
	Engine.time_scale = 1
	await t.until(func(): return g.mode == Game.Mode.TWEEN, 12)
	for i in 6: await t.secs(.18); await t.shot("03乗る%d" % i)
	await t.until(func(): return g.mode == Game.Mode.FLY, 8); t.press(KEY_W, true)
	for i in 4: await t.secs(.15); await t.shot("04羽ばたく%d" % i)
	await t.secs(4); t.press(KEY_W, false); await t.secs(2.5); await t.shot("05滑空0"); await t.secs(1.5); await t.shot("05滑空1")
	t.press(KEY_W, true); t.press(KEY_A, true); for i in 3: await t.secs(.5); await t.shot("06旋回%d" % i)
	t.press(KEY_A, false); await t.secs(1); g.bird.position += (g.bird.position - p.position).normalized() * 700; var up2 := (g.bird.position - p.position).normalized(); g.bird.basis = Basis.looking_at((-g.bird.basis.z).slide(up2).normalized() - up2 * .9, up2)
	for i in 3: await t.secs(.7); await t.shot("07急降下%d" % i)
	print("急降下の速さ %.0f 秒" % g.bird.speed); g.bird.basis = Basis.looking_at((-g.bird.basis.z).slide(up2).normalized() + up2 * .25, up2); await t.secs(.8); await t.shot("08引き起こし"); print("その後 %.0f 秒" % g.bird.speed); t.press(KEY_W, false)
	await t.fly_at(p, up, 34); await t.secs(.3); t.press(KEY_F, true); await t.frames(2); t.press(KEY_F, false)
	for i in 6: await t.secs(.25); await t.shot("09降りる%d" % i)
	await t.until(func(): return g.mode == Game.Mode.WALK, 8); await t.shot("10振り返る")
	Engine.time_scale = .12
	for i in 9: var at: float = [.3, .7, 1.1, 1.6, 2.2, 3.0, 4.0, 5.5, 8.0][i]; await t.until(func(): return g.bird._t >= at or g.bird.way != Bird.Way.LEAVE, 120); await see.call(0.0); await t.shot("11飛び去る%d" % i)
	Engine.time_scale = 1
