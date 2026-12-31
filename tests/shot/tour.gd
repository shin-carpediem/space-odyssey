extends RefCounted
# ひと通りの景色を巡って撮る。全体の出来を見渡すときに
func run(t: ShotStage) -> void:
	await t.boot(false, false); var g := t.g; g.hud.help = false; g.monsters.wait = 1e9
	await t.secs(3); await t.shot("01街の始まり")
	g.walker.facing = g.walker.facing.rotated((g.walker.pos - g.near.position).normalized(), 1.6); await t.secs(1); await t.shot("02街の横")
	g.walker.pitch = .5; await t.secs(.5); await t.shot("03街の見上げ"); g.walker.pitch = 0
	await t.hold([KEY_W], 4); await t.shot("04街を歩く")
	await t.boarded(); await t.ship_at(t.planet("地球"), Vector3(.3, .5, .8), 900)
	var earth := t.planet("地球"); t.earth = earth; t.m = g.magic
	await t.ship_at(earth, Planet.latlon(35, 139), 12000, true); await t.secs(2); await t.shot("05上空12km")
	await t.ship_at(earth, Planet.latlon(20, 100), 900000, true); await t.secs(2); await t.shot("06宇宙から地球")
	await t.ship_at(earth, Planet.latlon(50, 60), 400); await t.secs(3); await t.shot("07低空の操縦席")
	var spot := t.meadow(earth, Planet.latlon(50, 60)); t.spot = spot
	await t.land(earth, spot); g.fauna.wait = 1e9
	await t.stand(t.here() + t.here().cross(Vector3.UP).normalized() * 80); await t.secs(2); await t.shot("08草原")
	var trees: Array = earth.things_near(t.here(), 200).filter(func(f): return f.kind == Fragile.TREE)
	if not trees.is_empty():
		var tr = trees[0]; await t.stand(tr.pos() + (t.here() - tr.pos()).normalized() * 9); await t.look(tr.pos() + tr.pos().normalized() * 4); await t.secs(1); await t.shot("09木の近く")
	g.walker.pitch = -.6; await t.secs(.5); await t.shot("10足もと"); g.walker.pitch = 0
	var sea := (g.star.position - earth.position).normalized().rotated(Vector3.UP, .5)   # 昼の側の海をさがす
	for i in 400:
		if earth.height(sea) < earth.sea - 3: break
		sea = (sea + Vector3(sin(i * 1.7), cos(i * 2.3), sin(i * 3.1)) * .03).normalized()
	await t.stand(sea * earth.R); await t.secs(2); await t.shot("11海の上")
	await t.cast("巨星隕墜"); await t.secs(5); await t.shot("12隕石"); await t.secs(6); await t.shot("13隕石のあと")
	await t.boarded(); var mars := t.planet("火星")
	await t.ship_at(mars, Vector3(.3, .5, .8).normalized(), 3000, true); await t.secs(2); await t.shot("14火星の上空")
	var ms := t.meadow(mars, Vector3(.3, .5, .8).normalized()); await t.land(mars, ms); await t.stand(t.here() + t.here().cross(Vector3.UP).normalized() * 40); await t.secs(2); await t.shot("15火星の地表")
