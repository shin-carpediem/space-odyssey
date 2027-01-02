extends RefCounted
# 残した自然遺産を、地図から移って着いた所 (1着) と、30 m ほどまで近づいた所 (2近) から撮る。ONLY=名,名 で選ぶ。PART=地図 なら、街の外で開いた地図だけ
func run(t: ShotStage) -> void:
	await t.start(); var g := t.g; var p := t.earth; var a := g.hud.atlas; Controls.touch = t.arg("TOUCH") != ""; g._fit_scale(); await t.until(func(): return a._step == 0, 60)
	if t.arg("PART", "地図") == "地図":
		var c := p.cities[0]; await t.stand(c.beside(deg_to_rad(Game.FROM.x), Game.FROM.y) * p.R); await t.secs(1)
		a.open(); await t.secs(.5); await t.shot("地図"); a.close()
		if t.arg("PART") == "地図": return
	g.hud.visible = false
	for n in p.wonders:
		var who: String = n.get_meta("name"); if not who in t.arg("ONLY", who).split(","): continue
		var caves := p.caves.filter(func(c: Cave) -> bool: return c.node == n); var to: Array = Travel.cave(p, caves[0]) if caves else Travel.site(p, n, g.star.position - p.position)
		g.travel.go(p, to); await t.until(func(): return g.mode == Game.Mode.WALK and g.hud.veil == 0, 20); await t.secs(2); await t.shot(who + "_1着")
		var from := t.here(); var aim: Vector3 = n.position + n.position.normalized() * 2; var at := from
		for i in 400:   # 遺産へまっすぐ。岩か、遺産の縁まで 30 m の所で止まる
			at = from.lerp(aim, i / 400.0); var up := at.normalized(); at = up * (p.R + maxf(p.ground(up), p.sea) + Walker.EYE); var way := (aim - at).slide(up)
			if way.length() < 30 or p.crags(at, 80).reach(at, way.normalized(), 30) < 30: break
		for i in 60: g.walker.pos = p.position + at - at.normalized() * Walker.EYE; g.walker.rise = 0; g.walker.grounded = false; await t.look(aim + aim.normalized() * 2)
		await t.shot(who + "_2近")
		g.walker.pos = p.position + from; await t.secs(.3)
