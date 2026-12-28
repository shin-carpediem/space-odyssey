extends RefCounted
# 規格外の巨体が、大地 (SEA=1 なら海) を盛り上げて立ち上がるところを順に撮り、歩く・攻める・近づく・崩れるところまで追う。 tests/shot/run.sh vast
func run(t: ShotStage) -> void:
	await t.start()
	if t.arg("SEA", "") != "":   # 昼の側の、沖で
		var day := t.here().normalized()
		for i in 400:
			var d := (day + Vector3(sin(i * 2.4), cos(i * 1.7), sin(i * .9)) * i * .002).normalized()
			if t.earth.height(d) < t.earth.sea - 8 and t.earth.height((d + t.g.walker.facing * .2).normalized()) < t.earth.sea - 8: await t.stand(d * t.earth.R); break
	var d := (t.here() + t.g.walker.facing * 800).normalized()
	var f := t.g.monsters.spawn(t.earth, Monsters.VAST, d * (t.earth.R + t.earth.ground(d)), -t.g.walker.facing); f.slam = 1e9
	for s in [2.0, 3.0, 3.0, 3.5]:
		await t.secs(s); await t.look(f.pos + f.pos.normalized() * 220); await t.shot("%d" % f.born)
	await t.secs(1); await t.shot("立つ")
	var aim := func(): await t.look(f.pos + f.pos.normalized() * f.big() * f.tall * .5)
	await t.secs(14); await aim.call(); await t.shot("歩く")   # 歩いて寄ってくる
	f.slam = 0; await t.secs(1.6); await aim.call(); await t.shot("攻め")
	await t.secs(12); await aim.call(); await t.shot("近い")
	t.g.monsters._hit(f, 1e6); await t.secs(.25); await t.shot("崩れる")
