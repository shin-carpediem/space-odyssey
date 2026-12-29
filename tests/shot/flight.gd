extends RefCounted
# 飛んでいる自機を後ろから、噴射中を撮る
func run(t: ShotStage) -> void:
	await t.boot(false, true); var g := t.g; g.hud.help = false; g.monsters.wait = 1e9
	var earth := t.planet("地球"); var sun: Vector3 = (g.star.global_position - earth.global_position).normalized()
	await t.ship_at(earth, sun, 400); await t.secs(2); await t.shot("1滑空")
	await t.hold([KEY_W], 1.5); await t.shot("2噴射")
