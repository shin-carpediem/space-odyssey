extends RefCounted
# 地球の生き物を一種ずつ、近くから撮る。 ARGS='MOVE=fly' で飛ぶ生き物。 ARGS='KIND=bear,shark' で、その体つきの種をどの星のものでも撮る(動かさず、置いて横から)
func run(t: ShotStage) -> void:
	await t.start()
	var i := 0; var g := t.g; var earth := t.earth
	if t.arg("KIND", "") != "":
		for kind in t.arg("KIND", "").split(","):
			var sp: Species
			for k in Species.TABLE: for q: Species in Species.of(k): if q.model() == kind and not sp: sp = q
			var up := t.here().normalized(); var side := g.walker.facing.cross(up); var n := sp.sculpt(); earth.add_child(n)
			var low: float = n.find_children("*", "MeshInstance3D", true, false)[0].get_aabb().position.y
			var d := (t.here() + g.walker.facing * (1.6 + sp.size * 2.3)).normalized(); var at := d * (earth.R + earth.ground(d) + (.05 - low) * sp.size)
			n.transform = Transform3D(Basis(up.cross(side.rotated(up, .7)), up, side.rotated(up, .7)).scaled(Vector3.ONE * sp.size), at)
			if sp.flies() or sp.move == "swim": n.transform = Transform3D(n.basis.rotated(side, -.9), at + up * 1.2)
			await t.secs(.2); await t.look(at + up * sp.size * .5); await t.shot(kind); n.free()
		return
	for sp: Species in Species.of("earth").filter(func(q): return q.move in t.arg("MOVE", "walk,hop").split(",")):
		var d := (t.here() + g.walker.facing * (2 + sp.size * (1.2 if sp.move == "fly" else 2.6))).normalized(); var side := g.walker.facing.cross(t.here().normalized())
		var c := Creature.new(sp, d * (earth.R + earth.ground(d)), side, sp.size); c.cruise = 1.3 if sp.move == "fly" else 0.0; earth.add_child(c); g.fauna.planet = earth; g.fauna.list.append(c)
		await t.secs(.15 if sp.move == "fly" else .3); await t.look(c.pos + c.pos.normalized() * sp.size * (0.0 if sp.move == "fly" else .7)); await t.shot("%02d" % i); g.fauna.clear(); i += 1
