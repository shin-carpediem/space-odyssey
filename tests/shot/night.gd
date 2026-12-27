extends RefCounted
# 地球の街を、夜の側と夕暮れの側で撮る
func run(t: ShotStage) -> void:
	await t.boot(false, false); var g := t.g; g.hud.help = false; g.monsters.wait = 1e9
	var earth := t.planet("地球"); var sun: Vector3 = (g.star.global_position - earth.global_position).normalized()
	for want in [-.6, .08]:
		var best: City = null
		for c: City in earth.cities:
			if best == null or absf(c.center.dot(sun) - want) < absf(best.center.dot(sun) - want): best = c
		var o := best.origin()
		await t.stand(o + best.east * 20 + best.south * 17); await t.look(o + o.normalized() * 30); await t.secs(3); await t.shot("街%d" % int(want * 100))
		g.walker.pos += o.normalized() * 90 + best.east * 120; g.walker.grounded = false; await t.look(o); await t.secs(.4); await t.shot("上から%d" % int(want * 100))
