extends RefCounted
# 雪の斜面を、立って見下ろす。まだら模様が出ないかを見る
func run(t: ShotStage) -> void:
	await t.boot(false, false); var g := t.g; g.hud.help = false; g.monsters.wait = 1e9
	var earth := t.planet("地球"); var d0 := (g.star.position - earth.position).normalized(); d0.y = 0; d0 = d0.normalized()
	for az in [0.0, 1.2, -1.2]:
		var d: Vector3 = (d0.rotated(Vector3.UP, az) * .44 + Vector3.UP * .9).normalized()
		for i in 500:   # 雪の急な斜面をさがす
			if earth.height(d) > earth.sea + 20 and earth.normal_at(d).dot(d) < .93 and d.y > .88: break
			d = (d + Vector3(sin(i * 1.7), cos(i * 2.3) * .3, sin(i * 3.1)) * .02).normalized()
		var down := earth.normal_at(d).slide(d).normalized()
		await t.stand(d * earth.R); await t.look((d + down * .0001).normalized() * earth.R); g.walker.pitch = -.3; await t.secs(3)
		await t.shot("方位%d_傾き%d_日%d" % [int(az * 10), int(earth.normal_at(d).dot(d) * 100), int(d.dot((g.star.position - earth.position).normalized()) * 100)])
		g.walker.facing = g.walker.facing.rotated(d, 1.6); await t.secs(.5); await t.shot("方位%d横" % int(az * 10))
