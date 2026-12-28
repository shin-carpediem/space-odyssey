extends RefCounted
# 地球の生き物を一種ずつ、近くから撮る。 ARGS='MOVE=fly' で飛ぶ生き物
func run(t: ShotStage) -> void:
	await t.start()
	var i := 0; var g := t.g; var earth := t.earth
	for sp: Species in Species.of("earth").filter(func(q): return q.move in t.arg("MOVE", "walk,hop").split(",")):
		var d := (t.here() + g.walker.facing * (2 + sp.size * (1.2 if sp.move == "fly" else 2.6))).normalized(); var side := g.walker.facing.cross(t.here().normalized())
		var c := Creature.new(sp, d * (earth.R + earth.ground(d)), side, sp.size); c.cruise = 1.3 if sp.move == "fly" else 0.0; earth.add_child(c); g.fauna.planet = earth; g.fauna.list.append(c)
		await t.secs(.15 if sp.move == "fly" else .3); await t.look(c.pos + c.pos.normalized() * sp.size * (0.0 if sp.move == "fly" else .7)); await t.shot("%02d" % i); g.fauna.clear(); i += 1
