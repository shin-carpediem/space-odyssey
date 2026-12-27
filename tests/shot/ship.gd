extends RefCounted
# 街に降りている宇宙船を、横・斜め前・後ろから撮る
func run(t: ShotStage) -> void:
	await t.boot(false, false); var g := t.g; g.hud.help = false; g.monsters.wait = 1e9
	var s: Vector3 = g.ship.global_position - g.near.position; var up := s.normalized()
	var f: Vector3 = -g.ship.global_basis.z; var r: Vector3 = g.ship.global_basis.x
	var i := 0
	for d in [r * 11, r * 7 - f * 9, f * 10 + r * 3, r * 5 + up * 6]:
		await t.stand(s + d + up); await t.look(s); await t.secs(1); await t.shot("%d" % i); i += 1
