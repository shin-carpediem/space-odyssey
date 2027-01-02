extends "res://tests/haven.gd"
# 守りの円と自然遺産: 街にいちばん近い遺産の頂から技を使っても、円は街を守り、足もとの岩には立ったままでいられる
func parts() -> void:
	var near := INF; var n: MeshInstance3D
	for w in earth.wonders: for q in earth.cities:
		if Wonders.kind_of(w) == "滝": continue
		var gap: float = q.distance(w.position.normalized()) - q.span(); if gap < near: near = gap; n = w; c = q
	title = "%s と %s" % [n.get_meta("name"), c.title]; var tip := Vector3.UP; var high := -INF; print("%s: 縁から %.0f m" % [title, near])
	for x in range(-120, 121, 3): for z in range(-120, 121, 3): var d := (n.transform * Vector3(x, 0, z)).normalized(); var h := earth.rocks.under(d); if h > high: high = h; tip = d
	var off_rock := func() -> float: var me := here(); return absf(earth.R + earth.ground(me.normalized(), me.length()) - me.length())
	var ringed := 0
	for s in ["天断大刃", "巨星隕墜"]:
		await stand(tip * earth.R); await look(c.at(0, 0, 60).origin); await frames(20)
		if s == "巨星隕墜":   # 石室のそばには落とせない。街のほうから順に向きを変えて、落とせる所を狙う
			for k in 12:
				if not earth.ruin_near(m._meteor_at(), Magic.RADIUS * 2.5): break
				print("石室のそばなので、向きを変える"); var up := here().normalized(); await look(here() + c.origin().slide(up).normalized().rotated(up, (k + 1) * TAU / 12) * 200)
		check(off_rock.call() < .1 and here().length() > earth.R + earth.height(tip) + 2, "遺産の上に立つ")
		var was := look_of(earth, c); pick(s); var need: bool = m._guarded(m.current).has(c); var n0 := m.casts; beats.clear(); await tap(KEY_Q); check(await until(func(): return m.casts > n0, 3), "%s が放たれる %s" % [s, g.hud.msgs])
		ringed += int(need); check(beats.has(["close", c]) == need, "%s の前に、届く街なら円が閉じ、届かない街なら閉じない (届く %s)" % [s, need]); var worst := 0.0
		for i in 1500:
			await frames(1); worst = maxf(worst, off_rock.call())
			if i > 60 and stages() == 0 and earth.falling.is_empty() and earth.still(): break
		await secs(1); same(earth, c, was, s); check(worst < .6, "%s のあいだも、岩に立ったまま (%.2f m)" % [s, worst])
		var from := here(); await hold([KEY_W], 2); check(here().distance_to(from) > 4 and here().length() > earth.R + earth.ground(here().normalized(), here().length()) - .1, "そのまま歩ける"); await clean(earth); await until(func(): return m.haven._rings.is_empty(), 25)
	check(ringed > 0, "大きな技は、遺産の頂から街に届く")
