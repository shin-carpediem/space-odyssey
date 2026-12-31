extends RefCounted
# 草原から、近くの木と遠くの木立を見渡す。遠景の樹冠の見え方を見る
func run(t: ShotStage) -> void:
	await t.boot(false, false); var g := t.g; g.hud.help = false; g.monsters.wait = 1e9
	await t.boarded(); await t.ship_at(t.planet("地球"), Vector3(.3, .5, .8), 900)
	var earth := t.planet("地球")
	await t.land(earth, t.meadow(earth, Planet.latlon(50, 60))); g.fauna.wait = 1e9
	await t.stand(t.here() + t.here().cross(Vector3.UP).normalized() * 80); await t.secs(2)
	for i in 4:
		await t.shot("向き%d" % i); g.walker.facing = g.walker.facing.rotated(t.here().normalized(), 1.57); await t.secs(.5)
