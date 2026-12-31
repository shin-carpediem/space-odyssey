extends RefCounted
# PART=背 なら、背からの眺めだけ。PART=呼び直す なら、離れて待つ鳥が飛んで来る所だけ。大きな鳥を、ゲームの流れのまま撮る: 呼ぶ、舞い降りる、乗る、羽ばたく、滑空、旋回、急降下、引き起こし、降りる、飛び去る。 tests/shot/run.sh eagle
func run(t: ShotStage) -> void:
	await t.start(); var g := t.g; var p := t.earth; g.hud.visible = t.arg("HUD", "") != ""; await t.secs(3)
	if t.arg("PART", "") == "背":
		await t.fly_at(p, p.cities[0].beside(2.6, 900.0), 150); g.set_process(false); var b := g.bird; b.speed = 90
		for q in [["滑空", 0.0, 0.0, Bird.GLIDE], ["上げ", 6.2832, 1.0, Bird.GLIDE], ["中ほど", 7.6, 1.0, Bird.GLIDE], ["下げ", 9.4248, 1.0, Bird.GLIDE], ["急降下", 0.0, 0.0, Bird.DIVE], ["しゃがむ", 0.0, 0.0, Bird.CROUCH]]: b._work = q[2]; b._beat = q[1]; b._bend(q[3], 99, 1); g.cam.transform = b.seat(); g.cam.fov = 75; await t.secs(.3); await t.shot("背_" + q[0])
		b._work = 0; for q in [["左を見る", .75, 0.0], ["右を見る", -.75, 0.0], ["右へ旋回", 0.0, 1.0]]: b.turn.x = q[2]; b.bank = -.6 * q[2]; b._bend(Bird.GLIDE.merged({"look": q[1]}), 99, 1); g.cam.transform = b.seat(); await t.secs(.3); await t.shot("背_" + q[0])
		b.stop()
		b._work = 0; b._bend(Bird.GLIDE, 99, 1); g.cam.global_position = b.position + b.basis * Vector3(9, 7, -9); g.cam.look_at(b.position, b.basis.y); g.cam.fov = 60; await t.secs(.3); await t.shot("背_外"); return
	var me := t.here(); var up := me.normalized(); g.walker.pitch = .22; var see := func(high: float) -> void: await t.look(g.bird.position - p.position + up * high)
	if t.arg("PART", "") == "呼び直す":   # 離れて待つ鳥を、もう一度呼ぶ
		t.press(KEY_V, true); await t.frames(2); t.press(KEY_V, false); await t.until(func(): return g.bird.way == Bird.Way.WAIT, 12)
		await t.stand((me + g.walker.facing.cross(up).normalized() * 110).normalized() * p.R); await see.call(0.0); await t.shot("12待つ"); t.press(KEY_V, true); await t.frames(2); t.press(KEY_V, false); Engine.time_scale = .12
		for i in 11: var at := g.bird._need * i / 11.0; await t.until(func(): return g.bird._t >= at or g.bird.way != Bird.Way.COME, 90); await see.call(0.0); await t.shot("13来る%02d" % i)
		Engine.time_scale = 1; await t.until(func(): return g.bird.way == Bird.Way.WAIT, 12); await t.secs(.5); await see.call(0.0); await t.shot("14着く"); return
	t.press(KEY_V, true); await t.frames(2); t.press(KEY_V, false); await t.secs(.1)
	print("呼んだ: %s 隔たり %.0f m 秒" % [Bird.Way.keys()[g.bird.way], g.bird._goal.distance_to(me)])
	Engine.time_scale = .12
	for i in 9: var at: float = [1.6, 2.4, 3.0, 3.5, 3.9, 4.2, 4.5, 4.8, 5.1][i]; await t.until(func(): return g.bird._t >= at or g.bird.way != Bird.Way.COME, 90); await see.call(0.0); await t.shot("01呼ぶ%d" % i)
	Engine.time_scale = 1
	await t.until(func(): return g.bird.way == Bird.Way.WAIT, 12); await t.secs(1.2); await see.call(0.0); await t.shot("02立つ")
	if not g.bird.can_mount(p, t.here()): await t.stand(g.bird._goal + (me - g.bird._goal).normalized() * 11); await see.call(0.0)
	print("案内: %s 秒" % g.prompt()); t.press(KEY_F, true); await t.frames(2); t.press(KEY_F, false)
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
