extends RefCounted
# 地球の生き物を一種ずつ、近くから撮る
func run(t: ShotStage) -> void:
	await t.start()
	var i := 0; var g := t.g; var earth := t.earth
	for sp: Species in Species.of("earth").filter(func(q): return q.move in ["walk", "hop"]):
		var d := (t.here() + g.walker.facing * (2 + sp.size * 2.6)).normalized(); var side := g.walker.facing.cross(t.here().normalized())
		var c := Creature.new(sp, d * (earth.R + earth.ground(d)), side, sp.size); c.cruise = 0; earth.add_child(c); g.fauna.planet = earth; g.fauna.list.append(c)
		await t.secs(.3); await t.look(c.pos + c.pos.normalized() * sp.size * .7); await t.shot("%02d" % i); g.fauna.clear(); i += 1
