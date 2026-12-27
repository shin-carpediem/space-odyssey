extends RefCounted
# 岩を、大きいものから順に近くで撮る
func run(t: ShotStage) -> void:
	await t.boot(false, false); var g := t.g; g.hud.help = false; g.monsters.wait = 1e9; g.fauna.wait = 1e9
	var earth := t.planet("地球")
	await t.hold([KEY_W], 6)   # 街を出て、岩のある野へ
	var rocks: Array = earth.things_near(t.here(), 600).filter(func(f): return f.kind == Fragile.ROCK)
	rocks.sort_custom(func(a, b): return a.xf.basis.get_scale().x > b.xf.basis.get_scale().x)
	for i in [0, 1, rocks.size() / 2]:
		if i >= rocks.size(): break
		var r = rocks[i]; var big: float = r.xf.basis.get_scale().x; var up: Vector3 = r.pos().normalized(); var side := up.cross(Vector3(.3, .8, .5)).normalized()
		for j in 2:
			await t.stand(r.pos() + side.rotated(up, j * 2.2) * (big * 3 + 3)); await t.look(r.pos() + up * big * .5); await t.secs(1.5)
			await t.shot("岩%d_%d_径%d" % [i, j, int(big * 10)])
