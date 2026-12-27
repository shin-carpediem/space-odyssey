extends RefCounted
# 宇宙から惑星を砕き、よみがえらせる。続けて地上で壊してから元に戻す
func run(t: ShotStage) -> void:
	await t.boot(false, true); var g := t.g; g.hud.help = false; g.monsters.wait = 1e9; t.m = g.magic
	var aim := func(far: float) -> void:
		var p := t.planet("火星"); var dir := (g.star.global_position - p.global_position).normalized().lerp(Vector3(.3, .8, .2), .3).normalized()
		g.ship.position = p.position + dir * p.R * far; g.ship.basis = Basis.looking_at(-dir); g.ship.stop(); g.ship.turn = Vector2.ZERO
		await t.frames(3)
	await aim.call(4.0); await t.shot("0操縦席")
	await t.cast("星核粉砕")
	for i in 6: await t.secs(.45); await t.shot("1砕く%d" % i)
	await t.secs(3); await aim.call(4.0)
	await t.cast("星辰再誕")
	for i in 3: await t.secs(1.4); await t.shot("2再誕%d" % i)
	# 地上で木を倒し、元に戻す
	await t.start(); var tree: Fragile = t.earth.things_near(t.here(), 400).filter(func(f): return f.kind == Fragile.TREE)[0]
	await t.stand(tree.pos() + tree.pos().cross(Vector3.UP).normalized() * 14); await t.look(tree.pos() + tree.pos().normalized() * 3)
	await t.cast("天断大刃"); await t.secs(4); await t.shot("3壊した")
	await t.cast("万象再生"); for i in 4: await t.secs(.4); await t.shot("4再生%d" % i)
