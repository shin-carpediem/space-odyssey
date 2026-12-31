extends RefCounted
# 地球の野原から、空に浮かぶ月とほかの星を見上げて撮る。 ARGS='NIGHT=1' で夜の側
func run(t: ShotStage) -> void:
	await t.boot(false, false); var g := t.g; g.hud.help = false; g.monsters.wait = 1e9
	await t.boarded(); await t.ship_at(t.planet("地球"), Vector3(.3, .5, .8), 900)
	var earth := t.planet("地球")
	var sun: Vector3 = (g.star.global_position - earth.global_position).normalized()
	await t.land(earth, t.meadow(earth, -sun if t.arg("NIGHT", "") != "" else Planet.latlon(50, 60))); g.fauna.wait = 1e9
	await t.stand(t.here() + t.here().cross(Vector3.UP).normalized() * 80); await t.secs(2)
	for n in ["月", "火星", "木星", "土星", "金星"]:
		await t.look(t.planet(n).global_position); await t.secs(1); await t.shot(n)
