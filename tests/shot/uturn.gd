extends RefCounted
# 地球の街で、道筋の端まで来た車が折り返すところを、上から続けて撮る
func run(t: ShotStage) -> void:
	await t.boot(false, false); var g := t.g; g.hud.help = false; g.monsters.wait = 1e9; g.fauna.wait = 1e9
	var c: City = t.planet("地球").cities[0]; var r: City.Ride = c.rides[0]; var end: Vector2 = r.route[0][-1]
	var o := c.at(end.x, end.y).origin; var up := o.normalized()
	await t.stand(o + c.east * 4); await t.secs(1)
	r.s = r.route[1][-1] - 9
	for i in 7:
		g.walker.pos = t.planet("地球").position + o + up * 16 + c.east * 5; g.walker.vel = Vector3.ZERO; await t.look(o); await t.shot("%d" % i); await t.secs(.3)
