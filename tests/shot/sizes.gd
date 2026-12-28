extends RefCounted
# 地球のいちばん小さな街と大きな街を、縁の外の空から見下ろして撮る。 tests/shot/run.sh sizes
func run(t: ShotStage) -> void:
	await t.boot(false, false); var g := t.g; g.hud.help = false; g.monsters.wait = 1e9; g.fauna.wait = 1e9
	var cs: Array = t.planet("地球").cities.duplicate(); cs.sort_custom(func(a, b): return a.radius < b.radius)
	for c: City in [cs[0], cs[cs.size() / 2], cs[-1]]:
		var o := c.origin(); var up := o.normalized()
		await t.stand(o + c.east * (c.radius + 60)); await t.look(o + up * 20); await t.secs(4); await t.shot("%s_%d_地上" % [c.title, c.radius])
		g.walker.pos += up * 220 + c.east * 120; g.walker.vel = Vector3.ZERO; await t.look(o); await t.shot("%s_%d_空" % [c.title, c.radius])
