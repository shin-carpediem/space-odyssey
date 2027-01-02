extends "res://tests/road.gd"
# 断崖絶壁 (bluff.gd): 縁にも下にも歩いて行けて、切り立ち、道、着く所、あけておく所を動かさない。落ちても歩き出せる
func run() -> void:
	p = Planet.new(); p.setup(Galaxy.earth(), 1); p.position = Vector3.ZERO; var w := Walker.new(); eq(p.bluffs.size(), Bluff.SITES.size(), "決めた数だけある")
	for b in p.bluffs:
		title = "断崖 " + b.who; var n: Node3D = p.wonders.filter(func(q): return q.get_meta("name") == b.who)[0]; var at := func(x: float, back: float) -> Vector3: return (b.turn * Vector3(x, p.R, b.rim(x) - back)).normalized()
		var most := 0.0; var drops := []; var steeps := []; var best := 0.0
		for x in range(-int(b.ends.x), int(b.ends.y) + 1, 6):
			var top := p.deck(at.call(x, 3), p.R + 400); var foot := p.deck(at.call(x, -45), p.R + 400); var gone := [INF, INF]
			for i in 120: var h := p.deck(at.call(x, 3 - i * .5), p.R + 400); for k in 2: if h < top - (top - foot) * [.12, .7][k]: gone[k] = minf(gone[k], i * .5)
			var drop := top - foot; drops.append(roundi(drop)); steeps.append(roundi(rad_to_deg(atan2(drop * .58, maxf(gone[1] - gone[0], .1))))); if drop > most: most = drop; best = x
		print("  縁に沿った 6 m ごとの落差 ", drops, "\n  傾き ", steeps); check(drops.filter(func(h): return h >= 60).size() * 6 >= 80, "高さ 60 m 以上が、80 m より長く続く"); var mid: Array = steeps.duplicate(); mid.sort(); check(mid[mid.size() / 2] >= 74, "ほぼ垂直 (真ん中の値 %d 度)" % mid[mid.size() / 2])
		var to: Array = Travel.cave(p, p.caves.filter(func(c): return c.node == n)[0]) if p.caves.any(func(c): return c.node == n) else Travel.site(p, n, n.basis.z); var start: Vector3 = to[0].normalized(); var q: Array = Whorl.PLACES[b.who]
		check(range(-int(b.ends.x), int(b.ends.y)).all(func(x): return start.angle_to(at.call(x, 0)) * p.R > 40), "着く所は、縁から 40 m より離れている"); eq(p.spared.filter(func(t): return b.lift(t.origin.normalized()) != 0).size(), 0, "あけておく所は動かない")
		eq(range(-60, 61).map(func(k): return b.lift(Whorl.at(q[0] + k * 10 / (TAU * Whorl.mid(q[0])), q[1] - signf(q[1]) * Whorl.PASS))).max(), 0.0, "主な道は上がらない")
		var foot: Vector3 = at.call(best, -45); var back: Vector3 = at.call(best, 70); var road := Whorl.at(q[0], q[1] - signf(q[1]) * Whorl.PASS); _put(w, road); var ok := true
		for d in _path(road, foot): ok = ok and _go_to(w, d, 3, true)
		check(ok and w.pos.normalized().angle_to(foot) * p.R < 5, "道から、崖の下へ歩ける"); walked = 0; var path := _path(foot, back); check(not path.is_empty(), "上への回り道がある")
		for d in path: ok = ok and _go_to(w, d, 3, true)
		check(ok and _go_to(w, at.call(best, 3), 1.5, true), "縁まで歩いて登れる (%.0f m)" % walked); var high := w.pos.length()
		for x in [best - 20, best, best + 20]:   # 縁から落ちる
			_put(w, at.call(x, 3)); w.place(at.call(x, 3) * (p.R + p.deck(at.call(x, 3), p.R + 400)), b.turn.z)
			for i in 30 * 12: _step(w, at.call(x, -60) * p.R, true)
			check(high - w.pos.length() > 50 and w.grounded, "落ちて、下に立つ (%.0f m)" % (high - w.pos.length())); check(_go_to(w, at.call(x, -75), 4, true), "そこから歩き出せる")
	p.rocks.drop(); p.free()
