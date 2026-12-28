extends RefCounted
# 文明ごとの通りの乗り物を、空に並べて斜め上から撮る。 ARGS='TH=earth,steam' で文明を絞る
func run(t: ShotStage) -> void:
	await t.start(); var g := t.g; g.monsters.wait = 1e9; g.fauna.wait = 1e9
	var me: Vector3 = g.walker.pos - t.earth.position; var up := me.normalized(); var fw: Vector3 = g.walker.facing.slide(up).normalized(); var side := fw.cross(up)
	var home: Vector3 = g.walker.pos
	for th in t.arg("TH", "earth,steam,future,medieval").split(","):
		var ks: Array = City.traffic(th); var made := []
		for i in ks.size():
			var mi := MeshInstance3D.new(); mi.mesh = ks[i]
			mi.transform = Transform3D(Basis(up, 1.0) * Basis(side, up, -fw), me + up * 60 + fw * (10 + (i / 6) * 7.5) + side * ((i % 6) - 2.5) * 6.5); t.earth.add_child(mi); made.append(mi)
		g.walker.pos = home + up * 72 - fw * 4; g.walker.vel = Vector3.ZERO; await t.look(me + up * 60 + fw * 17); await t.shot(th)
		for m in made: m.queue_free()
