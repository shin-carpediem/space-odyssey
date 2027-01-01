extends "res://tests/ride.gd"
func run() -> void:
	await ready_(); var c: City = earth.cities[1]; var at := c.at(0, 0).origin; var side := at.cross(Vector3.UP).normalized().rotated(at.normalized(), 0.0); var d := (at + side * 12).normalized(); d = earth.push_out(d * (earth.R + c.h + 1), 1.5).normalized()
	await quiet(d); g.walker.facing = side; press(KEY_V, true); press(KEY_V, false); var t := g.bird.position - earth.position; print("立つ ", c._flat(here_().normalized()), " 乗る ", c._flat(t.normalized()), " 高さ ", t.length() - earth.R - c.h, " 向き ", c._flat((t - g.bird.basis.z * 50).normalized()))
	for i in 110:
		var was := bird_(); await frames(1); var n := bird_(); var w := c._flat(n.normalized())
		if n.distance_to(was) > 1 or i % 15 == 0: print(i, " ", w, " 高さ %.1f 速さ %.1f 一コマ %.2f room %.1f" % [n.length() - earth.R - c.h, g.bird.speed, n.distance_to(was), room_()]); for b in c.buildings: if not b.broken and Vector2(b.x, b.z).distance_to(w) < b.radius + 9: print("   家 ", [b.x, b.z, b.radius, b.top])
	check(true)
