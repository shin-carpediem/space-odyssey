extends "res://tests/works.gd"
func run() -> void:
	await boot(); p = planet("地球"); n = p.wonders.filter(func(q): return q.get_meta("name") == "パムッカレ")[0]; k = p.works; inv = n.transform.affine_inverse()
	await land(p, n.transform * Vector3(82, 0, -9)); await stand(n.transform * Vector3(82, 0, -9)); g.set_process(false); g.monsters.clear(); g.monsters.wait = 1e9
	var cam: Vector3 = n.transform * Vector3(20, -5, 10); print("始まりの t ", k.t); k.tick(cam, 0, null)
	var w := Walker.new()
	for s in [0.0, .5, 1.0, 1.5, 2.0, 3.0, 4.0, 5.0, 7.0, 9.0, 12.0, 16.0]:
		k.t = s; k.tick(cam, 0, null); var q: Vector3 = n.transform * Vector3(78, 3, -9); w.pos = p.position + q.normalized() * (p.R + p.wade(q.normalized(), q.length())); w.vel = Vector3.ZERO; var bad := []
		for c: Vector4 in Pamukkale.WAY:
			var ok := false
			for i in 360:
				var d: Vector3 = Vector3(c.x, c.y, c.z) - inv * (w.pos - p.position); d.y = 0
				if d.length() < 1.2: ok = true; break
				w.facing = (n.basis * d).slide((w.pos - p.position).normalized()).normalized(); w.step(p, Vector2.ZERO, Vector2(0, 1), false, false, 1 / 30.0)
			if not ok: bad.append([c, inv * (w.pos - p.position)])
		print("t=", s, " ", bad)
	check(true)
