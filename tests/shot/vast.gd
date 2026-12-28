extends RefCounted
# 規格外の巨体が、大地 (SEA=1 なら海) を盛り上げて立ち上がるところを順に撮る。 tests/shot/run.sh vast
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
	f.held = 1e9; await t.secs(1); await t.shot("立つ")
