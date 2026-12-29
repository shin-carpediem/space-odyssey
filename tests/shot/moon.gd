extends RefCounted
# ミララン V の砕けた月を、着いたところ・宇宙・地上 (昼・夕・夜) から撮る
func run(t: ShotStage) -> void:
	await t.boot(false, true); var g := t.g; g.hud.help = false; g.monsters.wait = 1e9; g.fauna.wait = 1e9; g.load_system(3); await t.secs(3); await t.shot("1着いたところ")
	var p: Planet = g.planets[0]; var sun: Vector3 = (g.star.position - p.position).normalized(); var side := sun.cross(Vector3.UP).normalized(); var l := Shattered.lane(sun); var moon: Vector3 = l[0]
	for q in [["2昼", sun * .55 + moon], ["3夕", moon + sun * .12 + Vector3.UP * .5], ["4夜", moon - sun * .7], ["5真夜中", -sun + moon * .25]]:
		var d: Vector3 = q[1].normalized(); var away := moon.slide(d).normalized()
		d = (d - away * .55).normalized(); var from := d   # 月が低く見える所まで下がる。行く手の開けた高みに立つ
		for i in 4000:
			var e: Vector3 = (from + side.rotated(from, i * 2.4) * sqrt(i) * 11 / p.R).normalized(); var to := moon.slide(e).normalized(); var h := p.height(e)
			if p.normal_at(e).dot(e) > .97 and [60.0, 150.0, 350.0, 700.0].all(func(m): return p.height((e + to * m / p.R).normalized()) < h + m * .03): d = e; break
		await t.land(p, d); g.ship.visible = false; await t.stand(d * (p.R + p.height(d))); await t.look(moon * p.R * 4.6); g.walker.pitch = minf(g.walker.pitch, .45); await t.secs(2); await t.shot(q[0]); var best := moon; for i in 60: var b: Vector3 = moon * cos(i * .05 + .3) + l[1] * sin(i * .05 + .3); if absf(b.dot(d) - .6) < absf(best.dot(d) - .6): best = b
		await t.look(best * p.R * Shattered.DIST); await t.secs(1); await t.shot(q[0] + "_帯"); g.ship.visible = true; await t.boarded()
