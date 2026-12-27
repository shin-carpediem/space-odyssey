extends RefCounted
# 地球の昼の側で、いちばん高い山のふもとと中腹から撮る
func run(t: ShotStage) -> void:
	await t.boot(false, false); var g := t.g; g.hud.help = false; g.monsters.wait = 1e9; g.fauna.wait = 1e9
	var earth := t.planet("地球"); var sun: Vector3 = (g.star.global_position - earth.global_position).normalized(); var top := sun
	for la in range(-60, 61, 4):
		for lo in range(-180, 180, 4):
			var d := Planet.latlon(la, lo)
			if d.dot(sun) > .4 and earth.height(d) > earth.height(top): top = d
	var side := top.cross(Vector3.UP).normalized()
	for k in [.09, .04, .012]:
		var d: Vector3 = (top + side * k).normalized()
		await t.stand(d * earth.R); await t.look(top * (earth.R + earth.height(top))); await t.secs(3); await t.shot("距離%d" % int(k * 4000))
