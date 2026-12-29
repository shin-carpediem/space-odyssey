extends RefCounted
# 水晶の星を、宇宙・上空・地上 (昼・夕・夜)・足もと・海から撮る。 SYS=星系 NAME=惑星の名の一部
func run(t: ShotStage) -> void:
	await t.boot(false, true); var g := t.g; g.hud.help = false; g.monsters.wait = 1e9; g.fauna.wait = 1e9
	if int(t.arg("SYS", "1")) != g.progress.sys_id: g.load_system(int(t.arg("SYS"))); await t.frames(3)
	var p: Planet = g.planets.filter(func(q): return q.landable and q.body.name.contains(t.arg("NAME", "エウロパ")))[0]
	var sun: Vector3 = (g.star.global_position - p.global_position).normalized(); var only := t.arg("ONLY").split(",", false)
	var on := func(n: String) -> bool: return only.is_empty() or n in only
	var find := func(lo: float, hi: float) -> Vector3:   # 日の高さがこの間の、平らな陸
		for i in 9000:
			var y := 1.0 - (i + .5) * 2.0 / 9000; var a := i * 2.399963; var d := Vector3(cos(a) * sqrt(1 - y * y), y, sin(a) * sqrt(1 - y * y))
			if d.dot(sun) > lo and d.dot(sun) < hi and p.height(d) > p.sea + 14 and p.height(d) < p.sea + 45 and p.normal_at(d).dot(d) > .985 and p.height((d + d.cross(Vector3.UP).normalized() * 40 / p.R).normalized()) < p.height(d) + 8 and p.height((d + sun.slide(d).normalized() * 90 / p.R).normalized()) < p.height(d) + 12 and p.push_out(d * (p.R + p.height(d)), 20) == d * (p.R + p.height(d)) and not p.in_city(d, 200) and not p.ruin_near(d * p.R, 300): return d
		return sun
	var clean := func() -> void: g.ship.pit.visible = false
	if on.call("宇宙"): await t.ship_at(p, (sun + Vector3(.35, .25, .1)).normalized(), p.R * 2.2, true); await t.secs(3); clean.call(); await t.shot("1宇宙")
	if on.call("宇宙"): await t.ship_at(p, (sun + sun.cross(Vector3.UP).normalized() * 2.2).normalized(), p.R * 2.0, true); await t.secs(2); clean.call(); await t.shot("1宇宙_半月")
	var day: Vector3 = find.call(.55, .85); var eve: Vector3 = find.call(.05, .13); var night: Vector3 = find.call(-.7, -.4)
	for q in [["昼", day], ["夜", night]]:
		if on.call("上空" + q[0]) or on.call("上空"): await t.ship_at(p, q[1], 420, true); g.ship.rotate_object_local(Vector3.RIGHT, .95); g.ship.cam_rot = g.ship.quaternion; await t.secs(2); clean.call(); await t.shot("2上空" + q[0])
	for q in [["昼", day], ["夕", eve], ["夜", night]]:
		if not on.call("地上" + q[0]) and not on.call("地上"): continue
		await t.land(p, q[1]); var side: Vector3 = q[1].cross(Vector3.UP).normalized(); var spot: Vector3 = t.here() + side * 40
		for i in 400 if q[0] == "夕" else 0:   # 低い日は、柱や大きな結晶の陰に入りやすい。開けた所に立つ
			var e: Vector3 = (q[1] + side.rotated(q[1], i * 2.4) * (30 + i * 2) / p.R).normalized(); var at := e * (p.R + p.wade(e))
			if p.push_out(at, 22) == at and range(8).all(func(k): return p.height((e + side.rotated(q[1], k * .785) * 45 / p.R).normalized()) < p.height(e) + 6) and not (p.gem and p.gem.pillars.any(func(o): return o.foot.distance_to(at) < 70 + o.w)): spot = at; break
		await t.stand(spot); await t.secs(4)
		var up: Vector3 = t.here().normalized(); var to: Vector3 = sun.slide(up).normalized()
		for v in [["a日の反対", 2.7], ["b横", 1.4], ["c日の側", .35]]:
			g.walker.facing = to.rotated(up, v[1]); g.walker.pitch = .06; await t.secs(1); await t.shot("3地上%s_%s" % [q[0], v[0]])
		if q[0] == "昼" or on.call("足もと"): g.walker.pitch = -.75; await t.secs(1); await t.shot("4足もと" + q[0])
		await t.boarded()
	if on.call("海"):
		var sea := day
		for i in 9000:
			var a := i * 2.399963; var d := (day + (day.cross(Vector3.UP).normalized() * cos(a) + day.cross(day.cross(Vector3.UP)).normalized() * sin(a)) * sqrt(i / 9000.0)).normalized()
			if d.dot(sun) > .4 and p.height(d) <= p.sea and p.height((d + day.cross(Vector3.UP) * .02).normalized()) <= p.sea: sea = d; break
		await t.land(p, sea); await t.stand(t.here() + sea.cross(Vector3.UP).normalized() * 40); await t.secs(4); await t.shot("5海"); g.walker.pitch = -.5; await t.secs(.6); await t.shot("5海の足もと"); await t.boarded()
	if on.call("柱") and p.gem:
		var best: Gem.Pillar = null
		for q in p.gem.pillars: if q.foot.normalized().dot(sun) > .5 and (best == null or q.h > best.h): best = q
		var f := best.foot.normalized(); var s := f.cross(Vector3.UP).normalized(); var from := (f + s * best.h * 1.5 / p.R).normalized()
		await t.land(p, from); await t.stand(t.here() + s * 30); await t.look(best.foot + f * best.h * .45); await t.secs(3); await t.shot("6柱"); await t.stand(p.push_out(best.foot + s * best.w * 1.3, 2)); await t.look(best.foot + best.up * best.h * .5); await t.secs(2); await t.shot("6柱の下"); await t.boarded()
	if on.call("遺構"):
		var n: Node3D = p.ruins.filter(func(q): return q.position.normalized().dot(sun) > .1)[0]; var d: Vector3 = (n.transform * Vector3(26, 0, 150)).normalized()
		await t.land(p, d); await t.stand(n.transform * Vector3(4, 0, 125)); await t.look(n.transform * Vector3(0, 14, 0)); await t.secs(3); await t.shot("7遺構")
