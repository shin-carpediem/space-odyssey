extends RefCounted
# 武陵源の石柱を、まわりと、柱のあいだと、遠くから撮る。 tests/shot/run.sh pillars
func run(t: ShotStage) -> void:
	await t.start(); var p := t.earth; var host: Node3D = p.wonders.filter(func(w): return w.get_meta("name") == "武陵源")[0]; var up := host.position.normalized(); var side := host.basis.x.normalized()
	t.g.star.position = p.position + p.global_basis * (up * .7 + side * .6 + host.basis.z.normalized() * .4).normalized() * 60000
	print("武陵源 頂点 ", (host as MeshInstance3D).mesh.surface_get_array_len(0))
	await t.stand((host.position + side * 130).normalized() * p.R); await t.secs(6)
	for q: Array in [["a遠く", 1.2, 230, 55], ["b近く", 2.1, 115, 45], ["c反対", 4.2, 115, 45], ["d柱のあいだ", .9, 30, 30], ["e見上げる", 3.4, 34, 75]]:
		var d: Vector3 = (host.position + side.rotated(up, q[1]) * q[2]).normalized(); await t.stand(d * (p.R + p.ground(d))); await t.secs(1.5); await t.look(host.position + up * q[3]); await t.secs(.5); await t.shot(q[0])
