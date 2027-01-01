extends RefCounted
# 規格外の巨体が、大地を盛り上げて立ち上がるところを順に撮り、歩く・立ち止まる・崩れるところまで追う。 tests/shot/run.sh vast
func run(t: ShotStage) -> void:
	await t.start()
	var d := (t.here() + t.g.walker.facing * 800).normalized()
	var f := t.g.monsters.spawn(t.earth, Monsters.VAST, d * (t.earth.R + t.earth.ground(d)), -t.g.walker.facing)
	for s in [2.0, 3.0, 3.0, 3.5]:
		await t.secs(s); await t.look(f.pos + f.pos.normalized() * 220); await t.shot("%d" % f.born)
	await t.secs(1); await t.shot("立つ")
	var aim := func(): await t.look(f.pos + f.pos.normalized() * f.big() * f.tall * .5)
	await t.secs(14); await aim.call(); await t.shot("歩く")   # 歩いて寄ってくる
	await t.secs(12); await aim.call(); await t.shot("近い")
	t.g.monsters._hit(f, 1e6); await t.secs(.25); await t.shot("崩れる")
