extends RefCounted
# 地球のほかの星の野に立つ異物を、空・遠く・足もとから撮る。 NAME=惑星,惑星… NIGHT=1 で夜
func run(t: ShotStage) -> void:
	await t.boot(false, true); var g := t.g; g.hud.help = false; g.monsters.wait = 1e9; g.fauna.wait = 1e9
	for name in t.arg("NAME", "火星,トリトン,ガニメデ,金星,水星,月").split(","):
		var p: Planet = g.planets.filter(func(q): return q.body.name == name)[0]; var sun := (g.star.position - p.position).normalized(); var side := -1.0 if t.arg("NIGHT") != "" else 1.0
		var list := p.wonders.duplicate(); list.sort_custom(func(a, b): return a.position.normalized().dot(sun) * side > b.position.normalized().dot(sun) * side)
		var n: Node3D = list[0]; var up := n.basis.y; var mid: Vector3 = n.position + up * float(n.get_meta("top")) * .45; var ways := range(24).map(func(i): return (sun.slide(up).normalized() * .8 + n.basis.x * .6).normalized().rotated(up, i * TAU / 24))
		var seen := func(w: Vector3) -> float: var a := p.height((up + w * 330 / p.R).normalized()); var b := p.height((up + w * 120 / p.R).normalized()); return -INF if minf(a, b) < p.sea + 4 else a - maxf(p.height((up + w * 220 / p.R).normalized()), b) + w.dot(sun) * 12
		var way: Vector3 = ways.reduce(func(a, b): return b if seen.call(b) > seen.call(a) else a)   # 海でなく、手前の丘に隠れない、日の当たる側から
		var from := (up + way * 620 / p.R).normalized(); g.ship.visible = true; await t.ship_at(p, from, 220); g.ship.pit.visible = false; g.ship.look_at(p.position + mid, from); g.ship.cam_rot = g.ship.quaternion; await t.secs(2); await t.shot(name + "_1空")
		for q in [["2遠く", 330.0], ["3足もと", 120.0]]:
			var d := (up + way * float(q[1]) / p.R).normalized(); await t.land(p, d); await t.stand(d * p.R); g.ship.visible = false; await t.look(mid if q[0] == "2遠く" else mid + up * 12); await t.secs(2); await t.shot(name + "_" + q[0]); g.ship.visible = true; await t.boarded()
