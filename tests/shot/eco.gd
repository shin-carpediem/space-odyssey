extends RefCounted
# エコトープごとに、地球のその区分の場所に立って、草木の生え方を見る
func run(t: ShotStage) -> void:
	await t.boot(false, false); var g := t.g; g.hud.help = false; g.monsters.wait = 1e9
	await t.boarded(); await t.ship_at(t.planet("地球"), Vector3(.3, .5, .8), 900)
	var earth := t.planet("地球"); var sun: Vector3 = (g.star.global_position - earth.global_position).normalized(); var found := {}
	for i in 60000:   # 昼の側で、区分ごとに一か所ずつ探す
		var d := Vector3(sin(i * 1.7), cos(i * .37), sin(i * .91 + 1)).normalized()
		if d.dot(sun) < .5 or earth.in_city(d, 400): continue
		var e := earth.ecotope(d)
		if e != Planet.Eco.WATER and not found.has(e): found[e] = d
	var first := true
	for e in found:
		var d: Vector3 = found[e]
		if first: await t.land(earth, d); g.fauna.wait = 1e9; first = false
		await t.stand(d * (earth.R + earth.height(d))); await t.secs(4)
		g.walker.pos += d * 9; g.walker.vel = Vector3.ZERO; await t.look(g.walker.pos - earth.position - d * 14 + d.cross(Vector3.UP).normalized() * 40); await t.shot(Planet.Eco.keys()[e])
