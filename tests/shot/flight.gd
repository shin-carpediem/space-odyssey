extends RefCounted
# 飛んでいる自機を後ろから、噴射中、そして目の前の海賊船を撮る
func run(t: ShotStage) -> void:
	await t.boot(false, true); var g := t.g; g.hud.help = false; g.monsters.wait = 1e9
	var earth := t.planet("地球"); var sun: Vector3 = (g.star.global_position - earth.global_position).normalized()
	await t.ship_at(earth, sun, 400); g.ship.cockpit = false; await t.secs(2); await t.shot("1滑空")
	await t.hold([KEY_W], 1.5); await t.shot("2噴射")
	g.combat.spawn(); var e: Node3D = g.combat.pirates[-1]
	for i in 3:
		e.position = g.ship.position - g.ship.basis.z * (30 - i * 8) + g.ship.basis.x * (i * 5 - 5) + g.ship.basis.y * 2; e.basis = g.ship.basis * Basis(Vector3.UP, 1.0 + i)
		await t.frames(2); await t.shot("3海賊%d" % i)
