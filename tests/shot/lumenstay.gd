extends RefCounted
# 光の街で、ひと所に留まる。重さと、街の中で使うメモリを測る。 SET=出た所 / 高い床 / 断面 / 岩 (外の浜から) / END=1 なら、10 秒で終わる
func run(t: ShotStage) -> void:
	await t.start(); var g := t.g; var p: Planet = t.earth; var n: Node3D = p.wonders.filter(func(q): return q.get_meta("name") == "ハロン湾")[0]; var set_: String = t.arg("SET", "出た所"); g.hud.visible = false; Heavens.weather = false
	g.star.position = p.position + p.global_basis * (n.position.normalized() * .62 + n.basis * Vector3(-.75, 0, .15)).normalized() * 60000
	var hold: Callable; await t.stand(n.transform * Vector3(-95, 0, 70)); await t.secs(3)
	if set_ == "岩":
		var at := g.walker.pos; var to := (n.transform * Vector3(-10, 20, 10) - (at - p.position)); hold = func() -> void: g.walker.pos = at; g.walker.vel = Vector3.ZERO; g.walker.facing = to.slide(at.normalized()).normalized(); g.walker.pitch = .1
	else:
		var l: Node3D = p.get("lumen"); l.make(); l.show_(g, true); var spot: Array = {"出た所": [Vector3(-3, 0, 192), Vector3(4, 46, 0)], "高い床": [Vector3(-36, 11, 93), Vector3(6, 14, 52)], "断面": [Vector3(206, 0, 157), Vector3(212, 12, 120)]}[set_]
		hold = func() -> void:
			var w := g.walker; l.t = 160.0 / 7; w.pos = p.position + l.transform * l.in_town(spot[0]).origin; w.vel = Vector3.ZERO; w.rise = 0; w.grounded = true; var up := (w.pos - p.position).normalized(); var d: Vector3 = l.transform * l.in_town(spot[1]).origin - (w.pos - p.position + up * 1.7); w.facing = d.slide(up).normalized(); w.pitch = asin(d.normalized().dot(up))
		if set_ == "断面":
			g.monsters.wait = 0; await t.until(func(): hold.call(); return g.monsters.list.any(func(f): return f.get_script().get_global_name() == "Section"), 15); var s = g.monsters.list.filter(func(f): return f.get_script().get_global_name() == "Section")[0]
			s._keep = .05; var was := hold; hold = func() -> void: was.call(); if s.act == "": s.asleep = false; s._clock = 3.3; s.t = minf(s.t, .5)
	for i in 400: hold.call(); await t.process_frame
	if t.arg("END"): await t.shot(set_); print("OK lumenstay 1 件中 0 件失敗"); return
	print("READY")
	while true: hold.call(); await t.process_frame
