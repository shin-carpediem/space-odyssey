extends RefCounted
# 昼の海と、極地の雪原を撮る
func run(t: ShotStage) -> void:
	await t.boot(false, true); var g := t.g; g.hud.help = false; g.monsters.wait = 1e9
	var earth := t.planet("地球"); var sun: Vector3 = (g.star.global_position - earth.global_position).normalized(); var sea := Vector3.ZERO
	for la in range(-40, 41, 10):
		for lo in range(-180, 180, 10):
			var d := Planet.latlon(la, lo)
			if earth.height(d) < earth.sea - 20 and d.dot(sun) > sea.dot(sun): sea = d
	await t.ship_at(earth, sea, 25); await t.secs(3); await t.shot("1海の低空")
	await t.ship_at(earth, sea, 600, true); await t.secs(2); await t.shot("2海の真上")
	var shore := sea
	for i in 400:
		if earth.height(shore) > earth.sea + 4: break
		shore = (shore + sun * .004).normalized()
	await t.land(earth, shore); await t.stand(t.here() + (sea - shore).normalized() * 15); await t.look(sea * earth.R); await t.secs(2); await t.shot("3岸から")
	g.walker.pos += shore * 40; g.walker.grounded = false; await t.look(sea * earth.R); await t.secs(.4); await t.shot("4岸の上から")
