extends RefCounted
# エウロパの、峰の土地 (Gem.CROWN) を、遠くから・境目・まん中・夜の側・宇宙から撮る
func run(t: ShotStage) -> void:
	await t.boot(false, true); var g := t.g; g.hud.help = false; g.hud.visible = false; g.monsters.wait = 1e9; g.fauna.wait = 1e9
	var p := t.planet("エウロパ"); var up := Gem.CROWN; var sun := (g.star.position - p.position).normalized(); var day := sun.slide(up).normalized(); var only := t.arg("ONLY").split(",", false)
	var moon: Vector3 = Shattered.lane(sun)[0] * p.R * Shattered.DIST
	# [名, まん中からの隔たり (rad), 日の側へどれだけ寄るか (rad), 見る向き (まん中 / 月), 見上げる]
	for q in [["1遠くから", .74, .7, "峰", .10, 45], ["2境目", .56, .9, "峰", .12, 30], ["3中", .12, .4, "月", .34, 12], ["3中b", .22, 1.9, "峰", .32, 14], ["4夜", .44, 2.9, "峰", .20, 40], ["4夜b", .50, 3.6, "峰", .16, 40]]:
		if only and q[0] not in only: continue
		var out := day.rotated(up, q[2]); var at := (up * cos(q[1]) + out * sin(q[1])).normalized(); var spot := at; var best := -INF
		for i in 500:   # 近くの、開けて小高い所
			var e := (at + out.rotated(at, i * 2.4) * sqrt(i) * 5 / p.R).normalized(); var pos := e * (p.R + p.wade(e)); if p.push_out(pos, q[5]) != pos or p.normal_at(e).dot(e) < .93: continue
			var way := (up * p.R if q[3] == "峰" else moon).slide(e).normalized(); var clear := INF; for k in 12: var f := (e + way * (k + 1) * 9 / p.R).normalized(); clear = minf(clear, p.height(e) - p.height(f)); if p.push_out(f * (p.R + p.height(e) + 2), 3) != f * (p.R + p.height(e) + 2): clear -= 6
			if clear * 2 + p.height(e) * .15 > best: best = clear * 2 + p.height(e) * .15; spot = e
		await t.land(p, spot); await t.stand(spot * p.R); g.ship.visible = false; await t.secs(5); var me := t.here().normalized(); g.walker.facing = (up * p.R * 1.02 if q[3] == "峰" else moon).slide(me).normalized(); g.walker.pitch = q[4]; await t.secs(1); await t.shot(q[0]); g.ship.visible = true
		print(q[0], " 高さ ", snappedf(p.height(me), .1), " 重み ", snappedf(Gem.bloom(p.body, me), .01), " 日の高さ ", snappedf(sun.dot(me), .01)); await t.boarded()
	if not only or "月" in only: g.cam.fov = 24; await t.boarded(); g.ship.position = p.position + up * (p.R + 500); g.ship.look_at(p.position + moon, up); g.ship.cam_rot = g.ship.quaternion; g.ship.speed = 0; g.ship.vel = Vector3.ZERO; await t.secs(3); g.ship.pit.visible = false; g.cam.fov = 24; await t.shot("6月"); g.cam.fov = 70
	for k in 4:   # 低い空から: 手前に低い大地、奥に峰
		if only and "境目の空" not in only: break
		var from := (up * cos(.80) + day.rotated(up, k * .8 - 1.2) * sin(.80)).normalized(); g.ship.position = p.position + from * (p.R + p.ground(from) + 130); var aim := (up * .55 + from * .45).normalized() * (p.R + 30)
		g.ship.look_at(p.position + aim, from); g.ship.cam_rot = g.ship.quaternion; g.ship.speed = 0; g.ship.vel = Vector3.ZERO; await t.secs(4); g.ship.pit.visible = false; await t.shot("2境目の空%d" % k)
	if only and "5宇宙" not in only: return
	await t.ship_at(p, (up + day * .5).normalized(), p.R * 1.9, true); await t.secs(3); g.ship.pit.visible = false; await t.shot("5宇宙")
