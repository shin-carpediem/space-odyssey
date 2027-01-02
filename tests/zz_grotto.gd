extends "res://tests/grotto.gd"
func _walls() -> void:
	var long := way.get_baked_length(); var i := roundi((191.719934 - 20) / (long - 23) * 25); var s := lerpf(20, long - 3, i / 25.0); print("i ", i, " s ", s)
	var w := _stand(s); w.facing = w.facing.rotated(w.pos.normalized(), 3 * TAU / 8 + i); var inv := n.transform.affine_inverse(); var was := 0.0
	for f in 200:
		if f % 50 == 20: w.vel = w.facing * 42
		w.step(p, Vector2.ZERO, Vector2(0, 1), true, STEP); var d := c.into(w.pos + w.pos.normalized())
		if f % 20 == 0 or (d < 0) != (was < 0): print("  ", f, " ", (inv * w.pos).snappedf(.01), " 奥 %.1f 速さ %.1f 立つ %s 手 %s 閉じた所 %s" % [d, w.vel.length(), w.grounded, w.grip != Vector3.ZERO, p.sealed(w.pos)])
		was = d
	var up := w.pos.normalized(); var x := n.basis.x.slide(up).normalized(); var eye := w.pos + up; print("頭の上 %.1f" % p.rocks.reach(eye, up, 80), " まわり ", range(16).map(func(a): return snappedf(p.rocks.reach(eye, x.rotated(up, a * TAU / 16), 80), .1)))
	for a in 16:
		var v := Walker.new(); v.place(w.pos, x.rotated(up, a * TAU / 16)); v.grounded = true; for f in 240: v.step(p, Vector2.ZERO, Vector2(0, 1), false, STEP)
		print("  %d° → %s 奥 %.1f" % [a * 22, (inv * v.pos).snappedf(.1), c.into(v.pos + v.pos.normalized())])
	check(false, "記録を残す")
