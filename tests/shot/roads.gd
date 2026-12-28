extends RefCounted
# 街の道を、交差点の上から見下ろして撮る。地球の街をいくつかと、ほかの星の街。 ARGS='FROM=番号&N=数&SYS=恒星系の番号'
func over(t: ShotStage, c: City, name: String) -> void:
	var g := t.g; var o := c.origin(); var up := o.normalized()
	await t.stand(o + c.east * 51 + c.south * 51); await t.look(o + c.east * 51 - c.south * 60); await t.secs(2)
	g.walker.pos += up * 38; g.walker.vel = Vector3.ZERO; await t.look(o + c.east * 40 + c.south * 5); await t.shot(name)

func run(t: ShotStage) -> void:
	await t.boot(false, true); var g := t.g; g.hud.help = false; g.monsters.wait = 1e9; g.fauna.wait = 1e9
	if t.arg("SYS", "") != "": await t.boarded(); g.load_system(int(t.arg("SYS", "0"))); await t.frames(3)   # ほかの恒星系の街
	var from := int(t.arg("FROM", "0")); var i := 0
	for p: Planet in g.planets.filter(func(q): return q.landable and not q.cities.is_empty()).slice(from, from + int(t.arg("N", "5"))):
		var sun: Vector3 = (g.star.global_position - p.global_position).normalized(); var cs: Array = p.cities.duplicate(); cs.sort_custom(func(a, b): return a.center.dot(sun) > b.center.dot(sun))
		await t.land(p, (cs[0].origin() + cs[0].east * 20).normalized())
		for c: City in cs.slice(0, 3): await over(t, c, "%d_%s_%s" % [i, p.body.name, c.title])
		await t.boarded(); i += 1
