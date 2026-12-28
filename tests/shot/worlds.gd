extends RefCounted
# 太陽系の降りられる星を順に巡り、昼の側の地表と、宇宙からの姿を撮る
func run(t: ShotStage) -> void:
	await t.boot(false, true); var g := t.g; g.hud.help = false; g.monsters.wait = 1e9; g.fauna.wait = 1e9
	var i := 0
	for p: Planet in g.planets.filter(func(q): return q.landable).slice(int(t.arg("FROM", "0")), int(t.arg("FROM", "0")) + int(t.arg("N", "5"))):
		var sun: Vector3 = (g.star.global_position - p.global_position).normalized()
		await t.ship_at(p, (sun + Vector3(.3, .2, .1)).normalized(), p.R * 2.5, true); await t.secs(2); g.ship.pit.visible = false; await t.shot("%d宇宙から_%s" % [i, p.body.name])
		var d := t.meadow(p, (sun + Vector3(.2, .3, .1)).normalized())
		await t.land(p, d); await t.stand(t.here() + t.here().cross(Vector3.UP).normalized() * 30); await t.secs(2); await t.shot("%d地表_%s" % [i, p.body.name])
		await t.boarded(); i += 1
