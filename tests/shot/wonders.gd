extends RefCounted
# 地球の自然遺産を、種類ごとに一つずつ、少し離れた所から撮る。 tests/shot/run.sh wonders   (ARGS='ONLY=滝,火山&NEAR=1.2' で種類と近さを選ぶ)
func run(t: ShotStage) -> void:
	await t.start()
	if t.arg("SHOW", "") != "":   # SHOW=滝,火山 : 実地ではなく、昼の平原の目の前に形だけを置いて撮る
		for kind in t.arg("SHOW").split(","):
			var far: float = Wonders.KINDS[kind][1] * 1.6 + 40; var d := (t.here() + t.g.walker.facing * far).normalized(); var n := MeshInstance3D.new(); n.mesh = Wonders.mesh(kind)
			var x := d.cross(t.g.walker.facing).normalized(); n.transform = Transform3D(Basis(x, d, x.cross(d)).rotated(d, float(t.arg("TURN", "0"))), d * (t.earth.R + t.earth.ground(d))); t.earth.add_child(n)
			var hi := float(t.arg("UP", "0")); var at: Vector3 = t.g.walker.pos   # UP=60 : 木に隠れる低いものを、宙から見下ろす
			for i in 40:
				t.g.walker.pos = at + (at - t.g.near.position).normalized() * hi; t.g.walker.rise = 0.0; t.g.walker.grounded = false; await t.look(n.position + d * float(Wonders.KINDS[kind][3]) * .4)
			await t.shot(kind); n.queue_free(); t.g.walker.pos = at
		return
	var sun: Vector3 = t.earth.global_basis.inverse() * (t.g.star.position - t.earth.position).normalized(); var best := {}   # 種類ごとに、いちばん日の当たっている一つ
	for n in t.earth.wonders:
		var kind: String = Wonders.SITES.filter(func(s): return s[0] == n.get_meta("name"))[0][3]
		if kind in t.arg("ONLY", kind).split(",") and (not best.has(kind) or n.position.normalized().dot(sun) > best[kind].position.normalized().dot(sun)): best[kind] = n
	for kind in best:
		var n: Node3D = best[kind]
		var up := n.position.normalized(); var side := up.cross(Vector3(.2, .9, .4)).normalized()
		await t.stand((n.position + side * (float(n.get_meta("r")) * float(t.arg("NEAR", "2.2")) + 60)).normalized() * t.earth.R); await t.secs(1.5)
		await t.look(n.position + up * float(n.get_meta("top")) * .45); await t.secs(.5); await t.shot(kind)
