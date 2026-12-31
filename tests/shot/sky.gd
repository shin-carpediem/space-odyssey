extends RefCounted
# 地球の空: 夜の月、天の川、昼の月、夕方と、雲の上から見渡した空。向きは空の座標で決めてあるので、どの版でも同じ所を見る
func run(t: ShotStage) -> void:
	await t.boot(false, false); var g := t.g; g.hud.visible = false; g.monsters.wait = 1e9; g.fauna.wait = 1e9; g.heavens.shoot = 0
	var p: Planet = t.planet("地球"); var moon := Vector3(-.26, .89, .37).normalized(); var saturn := Vector3(.768, 0, .641)
	var only := t.arg("ONLY"); var day: Vector3 = g.walker.pos - p.position
	for q in [["1昼の東京_月の向き", day.normalized(), moon, 0.0, 0], ["2夜_月の向き", Planet.latlon(41, -77.5), moon, 0.0, 0], ["2夜_月を大きく", Planet.latlon(41, -77.5), moon, 0.0, 8], ["4夜_地平", Planet.latlon(41, -77.5), Vector3(.2, .35, .9), .12, 0], ["5昼_土星の向き", Planet.latlon(47, 5), saturn, 0.0, 0], ["6夕方_西", Planet.latlon(20, -18), Vector3(.75, .2, -.6), .15, 0]]:
		if only and not only in q[0]: continue
		await t.stand(t.meadow(p, q[1])); var up: Vector3 = t.here().normalized(); var to: Vector3 = q[2]; if q[3] > 0: to = (to.slide(up).normalized() + up * q[3]).normalized()
		await t.look(t.here() + to * 1e5); await t.secs(7); if q[4]: g.set_process(false); g.cam.fov = q[4]; await t.secs(.3)
		await t.shot(q[0]); if q[4]: g.cam.fov = 75; g.set_process(true)
	for q in [["3夜_天の川", Vector3(-.77, -.05, .63)], ["8夜_木星と土星", Vector3(.62, 0, .69)]]:   # 夜の海の上から、銀河のまん中と、惑星の並びを見渡す
		if only and not only in q[0]: continue
		var core: Vector3 = q[1].normalized(); var light: Vector3 = g.heavens._sky.get_shader_parameter("sun"); var best := Vector3.UP; var far := 9.0; g.ship.show_outside(); g.mode = g.Mode.FLY; g.ship.visible = false; g.ship.pit.visible = false
		for i in 4000:
			var d := Vector3(sin(i * 1.7), cos(i * .37), sin(i * .91 + 1)).normalized(); var off := absf(d.dot(core) - .45) + maxf(0, d.dot(light) + .45) * 3
			if off < far and p.height(d) < p.sea - 8: far = off; best = d
		await t.ship_at(p, best, 40); var ahead := (core + best * .15).normalized()
		for k in 240: g.ship.position = p.position + best * (p.R + p.sea + 40); g.ship.look_at(g.ship.position + ahead, best); g.ship.stop(); g.ship.cam_rot = g.ship.quaternion; await t.process_frame
		await t.shot(q[0])
	if not only or only in "7雲の上から":
		g.ship.show_outside(); g.mode = g.Mode.FLY; var up := Planet.latlon(30, 142); await t.ship_at(p, up, 950); g.ship.visible = false; g.ship.pit.visible = false
		var side := (saturn.slide(up).normalized() - up * .12).normalized()
		for k in 240: g.ship.position = p.position + up * (p.R + 950); g.ship.look_at(g.ship.position + side, up); g.ship.stop(); g.ship.cam_rot = g.ship.quaternion; await t.process_frame
		await t.shot("7雲の上から")
