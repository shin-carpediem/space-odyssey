extends RefCounted
# 文明ごとの建物を、原っぱに一列に並べて撮る。 ARGS='LAST=4' で後ろから4種だけ (省くと全種)、HIGH=45 で上から
func run(t: ShotStage) -> void:
	await t.start(); var g := t.g; g.monsters.wait = 1e9; g.fauna.wait = 1e9
	var me: Vector3 = g.walker.pos - t.earth.position; var up := me.normalized(); var fw: Vector3 = g.walker.facing.slide(up).normalized(); var side := fw.cross(up)
	for th in Themes.INFO.keys():
		var ks: Array = Themes.build(th).kinds; var n := int(t.arg("LAST", "99")); ks = ks.slice(maxi(ks.size() - n, 0)); var made := []
		for i in ks.size():
			var mi := MeshInstance3D.new(); mi.mesh = Shape.merge(ks[i][0]); var d := (me + fw * 62 + side * (i - (ks.size() - 1) / 2.0) * 27).normalized()
			mi.transform = Transform3D(Basis(side, up, -fw), d * (t.earth.R + t.earth.ground(d) + 28)); t.earth.add_child(mi); made.append(mi)   # 木の上に浮かせて、形だけを見る
		var hi := float(t.arg("HIGH", "0")); g.walker.pos = t.earth.position + me + up * hi; g.walker.vel = Vector3.ZERO   # HIGH=45 で、やや上から見下ろす
		await t.look(me + fw * 70 + up * (34 if hi > 0 else 40)); await t.secs(.3); await t.shot(th)
		for m in made: m.queue_free()
