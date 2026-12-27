extends RefCounted
# 太陽系の星々の街を、昼の側のものを選んで地上から撮る。 ARGS='FROM=番号'
func run(t: ShotStage) -> void:
	await t.boot(false, true); var g := t.g; g.hud.help = false; g.monsters.wait = 1e9; g.fauna.wait = 1e9
	var i := 0
	for p: Planet in g.planets.filter(func(q): return q.landable and not q.cities.is_empty() and q.body.name != "地球").slice(int(t.arg("FROM", "0")), int(t.arg("FROM", "0")) + 6):
		var sun: Vector3 = (g.star.global_position - p.global_position).normalized(); var best: City = p.cities[0]
		for c: City in p.cities: if c.center.dot(sun) > best.center.dot(sun): best = c
		var o := best.origin(); var d := (o + best.east * 20 + best.south * 17).normalized()
		await t.land(p, d); await t.stand(o + best.east * 51 + best.south * 17); await t.look(o + o.normalized() * 12); await t.secs(3); await t.shot("%d_%s" % [i, p.body.name])
		await t.boarded(); i += 1
