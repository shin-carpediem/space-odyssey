extends RefCounted
# 断崖絶壁 (world/bluff.gd) を、縁から、下から、横から、遠くから、空から撮る。WHO=武陵源。BEFORE=1 なら、崖を足す前の地面で、同じ場所から
func run(t: ShotStage) -> void:
	await t.start(); var g := t.g; var p := t.earth; var who := t.arg("WHO", "武陵源").uri_decode(); var b: Bluff = p.bluffs.filter(func(q): return q.who == who)[0]; var n: Node3D = p.wonders.filter(func(q): return q.get_meta("name") == who)[0]; g.hud.visible = false
	var spot := func(x: float, z: float, up := 0.0) -> Vector3: var d: Vector3 = (b.turn * Vector3(x, p.R, z)).normalized(); return d * (p.R + p.deck(d, p.R + 500) + up)
	var top: Vector3 = spot.call(0, b.rim(0) - 2); var views := [["縁", spot.call(0, b.rim(0) - 2.2), n.position + n.position.normalized() * 25], ["縁2", spot.call(-40, b.rim(-40) - 6), spot.call(40, b.rim(40) + 30, 25)],
		["下", spot.call(16, b.rim(0) + 52), spot.call(-6, b.rim(-6) - 1, -28)], ["横", spot.call(-130, b.rim(0) + 95), spot.call(0, b.rim(0) - 2, -35)], ["遠く", spot.call(-300, 250, 12), spot.call(0, b.rim(0), -30)]]
	if t.arg("BEFORE") != "":
		for q in p.rocks.rocks.filter(func(q): return q.node == b.node): p.rocks.part(q)
		b.node.visible = false; p.bluffs.clear()
		for q: Array in views: var d: Vector3 = q[1].normalized(); q[1] = d * (p.R + p.deck(d, p.R + 500))
	g.travel.go(p, [views[-1][1], (top - views[-1][1]).slide(top.normalized()).normalized()]); await t.until(func(): return g.mode == Game.Mode.WALK and g.hud.veil == 0, 20); await t.secs(2)
	var tag := "前" if t.arg("BEFORE") != "" else "後"; views.reverse()
	for q: Array in views:
		for i in 90: g.walker.pos = p.position + q[1]; g.walker.rise = 0; await t.look(q[2])
		await t.shot("%s_%s_%s" % [who, q[0], tag])
	g.set_process(false); var eye: Vector3 = spot.call(-150, 210, 130); g.cam.global_position = p.position + eye; g.cam.look_at(p.position + (b.turn * Vector3(0, p.R + 60, -60)), eye.normalized()); await t.secs(3); await t.shot("%s_空_%s" % [who, tag])
