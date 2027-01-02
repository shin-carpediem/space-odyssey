extends "res://tests/onfoot_saved.gd"
func go(how: String, side: float, deeper: bool) -> void:
	if how != "歩" or deeper: await super(how, side, deeper); return
	var c := p.cave_at(me()); var on := [true]; var n := c.node.transform.affine_inverse()
	var spy := func() -> void:
		var last := Vector3.ZERO
		while on[0]: await secs(1); var q := n * me(); print("  ", q.snappedf(.1), " 床 %.2f 手 %s 立つ %s 進み %.1f" % [(me().length() - level(me() + me().normalized())), g.walker.grip != Vector3.ZERO, g.walker.grounded, q.distance_to(last)]); last = q
	spy.call(); await super(how, side, deeper); on[0] = false
	var at := me(); var up := at.normalized(); var x := c.node.basis.x.slide(up).normalized(); var z := x.cross(up)
	for j in range(-7, 8): print(" ".join(range(-7, 8).map(func(i): var d: Vector3 = (at + x * i * .5 + z * j * .5).normalized(); return "%6.2f" % (p.R + p.deck(d, at.length() + 1.3) - at.length()))))
	for i in 16:
		var w := Walker.new(); w.place(p.position + at, x.rotated(up, i * TAU / 16)); w.grounded = true; for f in 180: w.step(p, Vector2.ZERO, Vector2(0, 1), false, 1 / 60.0)
		print("  %d° → %s 離れた %.1f" % [i * 22, (n * (w.pos - p.position)).snappedf(.1), (w.pos - p.position).distance_to(at)])
