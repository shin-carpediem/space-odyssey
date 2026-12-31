extends RefCounted
# 折れた木の切り株を、近く、10 m、30 m から、昼と夜で撮る。  tests/shot/run.sh stump 300
# STAY=1 なら、切り株が多く見える所に留まる (重さの比べ。ab.mjs)。N は近くで見る木の数
var t: ShotStage; var g: Game; var p: Planet

func light(at: Vector3, to: Vector3, night: bool) -> void:   # 見る側から、斜めに日を当てる
	var up := at.normalized(); var side := (at - to).slide(up).normalized().rotated(up, .7)
	g.star.position = p.position + (-up if night else (up + side * .9).normalized()) * g.star.position.distance_to(p.position)
func view(at: Vector3, to: Vector3) -> void: for i in 24: await t.stand(at); await t.look(to)

func run(stage: ShotStage) -> void:
	t = stage; await t.start(); g = t.g; p = t.earth; g.monsters.wait = 1e9; g.fauna.wait = 1e9; g.hud.visible = false
	var spot := t.meadow(p, Planet.latlon(20, 60)) * p.R; await view(spot, spot + spot.cross(Vector3.UP)); await t.until(func(): return p.pending.is_empty() and p.done.is_empty(), 25)
	var all := p.things_near(spot, 400).filter(func(f): return f.kind == Fragile.TREE); var best := spot; var most := -1
	for f in all.slice(0, 80): var n: int = all.filter(func(q): return q.pos().distance_to(f.pos()) < 40).size(); if n > most: most = n; best = f.pos()
	var out := (best - spot).normalized(); var at := best - out * 24; light(at, best, false); await view(at, best)
	await t.until(func(): return p.pending.is_empty() and p.done.is_empty() and p.stumps._wanted.is_empty() and p.stumps._making == null, 30)
	for f: Fragile in all: if f.pos().distance_to(best) < 60: p.set_broken(f, true)
	await t.secs(2); var cut := all.filter(func(f): return p.stumps.standing.has(f.id))
	for m: Mesh in p.stumps._forms: var f := p.stumps.form(m); if f and not f.rock: print("形: 折れ目 %.2f 上端 %.2f 太さ %.2f 三角 下 %d 上 %d 秒" % [f.high, f.low.get_aabb().end.y, f.low.get_aabb().size.x, f.low.get_faces().size() / 3, f.top.get_faces().size() / 3])
	print("切り株 %d 秒" % cut.size())
	if t.arg("STAY") != "":
		light(at, best, t.arg("H", "昼") == "夜"); await view(at, best); await t.secs(3); print("READY")
		while true: await t.stand(at); await t.look(best)
	var wide := func(f: Fragile) -> float: return p.stumps.form(f.mesh()).low.get_aabb().size.x * f.at.basis.get_scale().x
	var tall := func(f: Fragile) -> float: return p.stumps.form(f.mesh()).high * f.at.basis.get_scale().y
	cut = cut.filter(func(f): return tall.call(f) < 1.35); cut.sort_custom(func(a, b): return wide.call(a) > wide.call(b)); var seen := {}; var k := 0
	for f: Fragile in cut:   # 割れ口を見下ろせるものを太い順に、形の違うものだけ
		if seen.has(f.mesh()) or k >= int(t.arg("N", "3")): continue
		seen[f.mesh()] = true; var q := f.pos(); var up := q.normalized(); var side := (at - q).slide(up).normalized(); var h: float = tall.call(f); var near: float = wide.call(f) * .5 + 1.0; print("%d: 幅 %.1f 高さ %.1f 秒" % [k, wide.call(f), h])
		for night in [false, true]:
			for far: float in [near, 10.0, 30.0]:
				light(q + side * far, q, night); await view(q + side * far, q + up * h * .8); await t.secs(.5); await t.shot("%d_%s_%s" % [k, "夜" if night else "昼", "近く" if far == near else "%02d" % far])
		k += 1
