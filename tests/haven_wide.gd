extends "res://tests/haven.gd"
# 守りの円: 地形に沿う広い街。円のすそが縁の地面に沿い、街がすべて収まり、縁のいちばん低い所といちばん高い所の外で使った技も、下から抜けない
func parts() -> void:
	for q in [["金星", 0], ["トリトン", 1]]: await hills(planet(q[0]), q[1])

func hills(p: Planet, i: int) -> void:
	var q: City = p.cities[i]; title = "起伏する街 %s %s" % [p.body.name, q.title]; await clean(p)
	g.mode = g.Mode.FLY; await fly_at(p, off(q, q.span() + 60), 30); check(await until(func(): return raised(q), 60), "街が立ち終わる")
	var foot := func(d: Vector3) -> float: return p.height(d) - q.h
	var gap := 0.0; var bury := 0.0; var low := 0.0; var high := 0.0
	for k in 720:   # 目盛りの間も調べる
		var a := k * TAU / 720 + .003; var y: float = foot.call(off(q, q.span(), a)); var d: float = q.sill(off(q, q.span(), a)) - y; gap = maxf(gap, d); bury = maxf(bury, -d)
		if y < foot.call(off(q, q.span(), low)): low = a
		if y > foot.call(off(q, q.span(), high)): high = a
	check(gap < 12 and bury < 1.5, "すそが縁の地面に沿う (浮く %.1f m、埋まる %.1f m)" % [gap, bury])   # 膜は、すその 16 m 下まで延びている
	check(q.buildings.all(func(b): return q.film(q.at(b.x, b.z).origin.normalized()) > b.y + b.top), "建物がすべて円におさまる")
	check(range(2000).all(func(k): var d := off(q, q.span() * sqrt(k / 2000.0) * .998, k * 2.4); return foot.call(d) < q.film(d)), "街の地面がすべて円の中")
	var f := Force.new(p, [q] as Array[City])
	for a in [low, high]:
		for d in [off(q, q.span() - 1, a), off(q, q.span() * .8, a)]:
			var eye: Vector3 = d * (q.R + p.height(d) + 1.7); check(q.holds(eye) and f.outside(eye).length() > eye.length(), "縁の内の地面は街の中で、飛び散った物も入れない %.0f" % foot.call(d))
		var out := off(q, q.span() + 1, a); var eye := out * (q.R + p.height(out) + 1.7); check(not q.holds(eye) and f.outside(eye) == eye, "すぐ外は街の外")
	for a in [low, high]:
		var d := off(q, q.span() + 45, a); g.near = p; g.bird._go(Bird.Way.AWAY); g.mode = g.Mode.WALK; await stand(d * p.R); await look(q.at(0, 0, 30).origin); await secs(.5)
		if p.height(d) < p.sea + 1: continue
		for n in ["巨星隕墜", "暗黒太陽崩壊"]:
			var was := look_of(p, q); pick(n); var n0 := m.casts; m.cast(); check(await until(func(): return m.casts == n0 + 1, 4), n + " が放たれる"); check(m.haven._ring(q) != null, "囲む")
			await until(func(): return stages() == 0 and p.still(), 25); await secs(1.5); same(p, q, was, "%s、縁の高さ %.0f m から" % [n, foot.call(off(q, q.span(), a))]); await clean(p)
