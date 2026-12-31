extends RefCounted
# 星図に出す小さな絵の元。太陽系の星を一つずつ、黒い空に置いて、昼の側から斜めに撮る
func run(t: ShotStage) -> void:
	await t.boot(false, true); var g := t.g; g.hud.help = false; g.hud.visible = false; g.monsters.wait = 1e9; g.fauna.wait = 1e9; await t.boarded()
	for p: Planet in g.planets:
		var sun := (g.star.position - p.position).normalized(); var up := Gem.CROWN if p.body.gem else Vector3.UP; var side := sun.cross(up).normalized()
		var from := (sun + side * .75 + up * (.9 if p.body.gem else .35)).normalized(); await t.ship_at(p, from, p.R * (3.4 if p.body.ring else 1.9), true); await t.secs(3)
		g.ship.visible = false; g.ship.pit.visible = false; g.heavens.env.background_mode = Environment.BG_COLOR; g.heavens.env.background_color = Color.BLACK; g.heavens._stars.visible = false; g.star.visible = false
		g.cam.look_at(p.position, up); for q: Planet in g.planets: q.visible = q == p
		for w in g.wormholes: w.node.visible = false
		await t.shot(p.body.name)
		for q: Planet in g.planets: q.visible = true
