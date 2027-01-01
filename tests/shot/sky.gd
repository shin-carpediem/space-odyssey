extends RefCounted
# 地球の空: 昼の月と、雲の上から見渡した空。向きは空の座標で決めてあるので、どの版でも同じ所を見る
func run(t: ShotStage) -> void:
	await t.boot(false, false); var g := t.g; g.hud.visible = false; g.monsters.wait = 1e9; g.fauna.wait = 1e9
	var p: Planet = t.planet("地球"); var moon := Vector3(-.26, .89, .37).normalized()
	var only := t.arg("ONLY"); var day: Vector3 = g.walker.pos - p.position
	for q in [["1月の向き", day.normalized(), moon, 0.0, 0], ["2月を大きく", day.normalized(), moon, 0.0, 8]]:
		if only and not only in q[0]: continue
		await t.stand(t.meadow(p, q[1])); var up: Vector3 = t.here().normalized(); var to: Vector3 = q[2]; if q[3] > 0: to = (to.slide(up).normalized() + up * q[3]).normalized()
		await t.look(t.here() + to * 1e5); await t.secs(7); if q[4]: g.set_process(false); g.cam.fov = q[4]; await t.secs(.3)
		await t.shot(q[0]); if q[4]: g.cam.fov = 75; g.set_process(true)
	if not only or only in "7雲の上から":
		g.mode = g.Mode.FLY; var up := Planet.latlon(30, 142); await t.fly_at(p, up, 950)
		var side := (Vector3(.768, 0, .641).slide(up).normalized() - up * .12).normalized()
		for k in 240: g.bird.position = p.position + up * (p.R + 950); g.bird.look_at(g.bird.position + side, up); g.bird.stop(); await t.process_frame
		await t.shot("7雲の上から")
