extends "res://tests/magic.gd"
# 一直線の溝: 刻む、街と遺構と自然遺産の手前で止まる、立つ高さと見える高さが合う、草木が消える、記録に残る、復活の魔法で戻る
func run() -> void:
	await boot(); earth = planet("地球"); spot = meadow(earth, Planet.latlon(50, 60)); await land(earth, spot); g.fauna.wait = 1e9; g.monsters.wait = 1e9; await secs(1)
	await carving(); stopping(); await mending(); weathering(); crystal(); await shoal(); await spelled()

func side() -> Vector3: return here().normalized().cross(Vector3.UP).normalized()
func deep(d: Vector3) -> float: return earth.dip(d.normalized())

func carving() -> void:
	title = "溝を刻む"; var up := here().normalized(); var e := side(); var n := up.cross(e); var from := (up * earth.R + n * 60 - e * 300).normalized(); var to := (up * earth.R + n * 60 + e * 300).normalized()
	var line := Trench.fit(earth, from, to, 26); check(line.size() == 2 and line[0].distance_to(from) < .001 and line[1].distance_to(to) < .001, "何もない所では、渡したとおりの線"); var wood := func() -> Array: return earth.things_near(from.slerp(to, .5) * (earth.R + earth.ground(up)), 300).filter(func(f): return f.kind == Fragile.TREE and f.land)
	check(await until(func(): return earth.pending.is_empty() and earth.done.is_empty() and not wood.call().is_empty(), 60), "まわりに木が生えそろう"); var trees: Array = wood.call()
	var hot := func() -> float: return earth.mat.get_shader_parameter("trench_hot")[0]
	var mid := from.slerp(to, .5) * earth.R; var log: Fragile = trees[0]; await until(func(): earth.stumps.prepare(log.mesh(), false); return earth.stumps.form(log.mesh()) != null, 20); var home := log.at   # 倒れて横たわる木を、溝の芯、溝の縁の内、溝の外に一本ずつ
	for w: float in [0, 20, 60]: log.at = Transform3D(home.basis, (mid - n * w).normalized() * home.origin.length()); check(earth.stumps.fell(log, e), "木が倒れる")
	log.at = home; var logs: Array = earth.stumps._lying.duplicate()
	Trench.carve(earth, line, 26, 17); await frames(20); check(deep(from) < -.1 and absf(deep(to)) < .5, "始まりから終わりへ走る %.2f %.2f" % [deep(from), deep(to)])
	check(await until(earth.still, 5), "やがて止まる"); await frames(10); check(hot.call() > .1 and hot.call() < .9, "底は、まだ赤く熱い %.2f" % hot.call())
	check(await until(func(): return logs.slice(0, 2).all(func(q): return not q in earth.stumps._lying), 5) and logs[2] in earth.stumps._lying and not logs[2].sinking, "溝の幅に根もとがある倒木は飛んで消え、外のものは残る")
	for k in [.05, .3, .5, .8, .95]: var d := from.slerp(to, k); check(deep(d) < -15 and deep(d) > -18, "どこでも深い %.1f m" % deep(d))
	var rims := range(20).map(func(i): return range(20, 40).map(func(w): return deep(from.slerp(to, .1 + i * .04) * earth.R + n * w)).max()); check(rims.all(func(q): return q > 3), "縁が盛り上がる %.1f〜%.1f m" % [rims.min(), rims.max()])
	check(absf(deep(up * earth.R - n * 20)) < .01 and absf(deep(to * earth.R + e * 60)) < .01, "線の外は変わらない")
	check(earth.danger(from.slerp(to, .2) * earth.R) != Vector3.ZERO and earth.danger(here()) == Vector3.ZERO, "溝には、生き物も住人も寄りつかない"); check(trees.all(func(f): return not earth.in_crater(f.at.origin) or not earth.stands(f)), "溝の上の木は立っていない")
	check(earth.mat.get_shader_parameter("trench_n") == 1 and is_equal_approx(earth.mat.get_shader_parameter("trench_b")[0].w, 17.0) and earth.plants.all(func(m): return m.get_shader_parameter("trench_n") == 1), "地面にも草木にも、同じ溝を伝える")
	var out := [0, 0, 0.0]   # 動いた地面のうち、見る箱から外れた点 / 数えた点 / 箱が横へ広がった分
	for c in earth.chunks.values():
		if not c.mi.custom_aabb.has_volume(): continue
		var box: AABB = c.mi.custom_aabb; var was: AABB = c.mi.mesh.get_aabb(); if c.size < 200: out[2] = maxf(out[2], (box.size - was.size).length())   # 星の丸みが効く大きな一枚は、向きの違いの分だけ広い
		for v in (c.mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array): var d := v.normalized(); out[1] += 1; out[0] += int(not box.grow(.01).has_point(v + d * earth.dip(d, earth.craters, v.length() - earth.R)))
	check(out[1] > 1000 and out[0] == 0 and out[2] > 0 and out[2] < 17 * 1.24 + 6, "動いた地面の点 %d のうち、見る箱から外れたもの %d。箱は上下の分だけ広がる %.1f m" % [out[1], out[0], out[2]])
	var bare := [0, 0, 0, 0]   # かかる地形の草木: 調べる / 調べない、かからない地形の草木: 調べる / 調べない
	for c in earth.chunks.values(): for q in (c.props.get_children() if c.props else []): if q.multimesh.mesh.get_surface_count() == 1 and not q.has_meta("tufts"): bare[(0 if c.mi.custom_aabb.has_volume() else 2) + int(q.material_override != null)] += 1
	check(bare[0] > 5 and bare[1] == 0 and bare[2] == 0 and bare[3] > 5, "溝にかかる地形の草木だけが、上げ下げを調べる %s" % [bare])
	var turf := func() -> bool: return earth.chunks.values().any(func(c): return c.props and earth._over(c, earth.craters, 1.7) and c.props.get_children().any(func(q): return q.has_meta("tufts")))   # 草は、いちばん細かい地形にだけ生える。遅い機械では、着陸してしばらくは粗いまま
	check(await until(func(): return turf.call() and earth.pending.is_empty() and earth._trail.is_empty() and earth._heap.is_empty(), 20), "草の置き直しが済む"); var lawns := []; var off := 0.0; var lost := 0; var some := 0
	for c in earth.chunks.values(): if c.props: for q in c.props.get_children(): if q.has_meta("tufts"): lawns.append([earth._over(c, earth.craters, 1.7), q.has_meta("loose") and q.material_override != null, q])
	check(lawns.any(func(q): return q[0]) and lawns.all(func(q): return not q[0] or q[1]), "溝にかかる地形の草は、どれも置き直してある"); check(lawns.filter(func(q): return not q[0]).all(func(q): return not q[2].has_meta("loose")), "かからない草は、元のまま")
	for q in lawns: if q[0]: for x: Transform3D in q[2].get_meta("tufts"):
		var one: Array = earth._pressed(x, earth.craters); var d := x.origin.normalized(); some += 1; off = maxf(off, absf(one[0].origin.length() - x.origin.length() - earth.dip(d, earth.craters, x.origin.length() - earth.R))); lost += int(one[1] <= .02)
	check(some > 100 and off < .01 and lost > 0 and lost < some, "草 %d 株は、立つ高さと同じだけ動く (ずれ %.3f m)。焼けて残らないもの %d" % [some, off, lost])
	await stand(from.slerp(to, .5) * earth.R); check(absf(here().length() - earth.R - earth.natural_height(here().normalized()) + 17) < 2, "底に立てる"); await stand(up * earth.R); check(await until(func(): return hot.call() == 0, Trench.COOL + 2), "やがて冷めきる")

func stopping() -> void:
	title = "溝は手前で止まる"; var c := earth.cities[0]; var e := c.center.cross(Vector3.UP).normalized()
	for q in [["街", c.center, func(d): return c.distance(d) - c.span()], ["遺構", earth.ruins[0].position.normalized(), func(d): return earth.ruins[0].position.normalized().distance_to(d) * earth.R - Planet.HALL], ["自然遺産", earth.wonders[0].position.normalized(), func(d): return earth.wonders[0].position.normalized().distance_to(d) * earth.R - earth.wonders[0].get_meta("r")]]:
		for turn in 6:
			var way := e.slide(q[1]).normalized().rotated(q[1], turn * TAU / 6); var from: Vector3 = (q[1] * earth.R + way * 1500).normalized(); var line := Trench.fit(earth, from, (q[1] * earth.R - way * 900).normalized(), 26)
			if not line.is_empty(): check(range(40).all(func(i): return q[2].call(line[0].slerp(line[1], i / 39.0)) > 26 * 1.7), "%sの足もとへは届かない" % q[0])
	check(Trench.fit(earth, c.center, (c.center * earth.R + e * 60).normalized(), 26).is_empty(), "街の中では刻まない")

func mending() -> void:
	title = "溝の記録と復活"; var list: Array = g.progress.scars.trenches["1:2"]; eq(list.size(), 1, "記録に残る"); var kept = JSON.parse_string(JSON.stringify(list)); earth.scars.trenches["1:2"] = kept; earth._reshape(); check(earth.still() and earth.craters.size() == 1 and earth.mat.get_shader_parameter("trench_hot")[0] == 0, "読み直しても、同じ溝のまま動かず、熱も戻らない")
	var mid: Vector3 = earth.craters[0].dir; g.magic.current = g.magic.spells.filter(func(s): return s.name == "万象再生")[0]
	await stand(mid * earth.R); g.magic.cast(); check(await until(func(): return earth.craters.is_empty(), 12), "復活の魔法で埋まる")
	check(absf(deep(mid)) < .01 and earth.mat.get_shader_parameter("trench_n") == 0 and (g.progress.scars.trenches["1:2"] as Array).is_empty(), "元の高さに戻り、記録からも消える")
	await until(func(): return earth._trail.is_empty(), 5); check(earth.chunks.values().all(func(c): return c.props == null or c.props.get_children().all(func(n): return n.material_override != null or n.multimesh.mesh.get_surface_count() > 1)), "埋まれば、どの草木も調べない"); check(earth.chunks.values().all(func(c): return c.props == null or c.props.get_children().all(func(n): return not n.has_meta("loose"))), "埋まれば、草は元の置き方に戻る")

func weathering() -> void:
	title = "溝の数"; var up := here().normalized(); var e := side()
	for i in Scars.MAX_TRENCHES + 2: var n := up.rotated(e, .3 + i * .1); Trench.carve(earth, [n, (n * earth.R + e * 200).normalized()] as Array[Vector3], 26, 17)
	eq((earth.scars.trenches["1:2"] as Array).size(), Scars.MAX_TRENCHES, "古いものから風化する")
	# 描く側は、帯から外れた頂点の計算を飛ばす (trench.gdshaderinc の trench_near)。溝が何本あっても、溝のかかる所を飛ばさないこと
	var shown := earth.craters.filter(func(c): return c is Trench).slice(0, Trench.SHOWN); var c: PackedVector4Array = earth.mat.get_shader_parameter("trench_c"); eq(c.size(), shown.size(), "溝の数だけ伝える")
	var near := func(d: Vector3) -> bool: return Array(c).any(func(q): return pow(d.dot(Vector3(q.x, q.y, q.z)) * earth.R, 2) < q.w)
	var lost := 0; var hit := 0
	for q in shown: for i in 40: for w in range(-60, 61, 4):
		var d: Vector3 = (q.a.slerp(q.b, i / 39.0) * earth.R + q.a.cross(q.b).normalized() * w).normalized(); if q._q(d, earth.R, 1.0) < 1.85: hit += 1; lost += int(not near.call(d))
	check(shown.size() > 1 and hit > 1000 and lost == 0, "溝 %d 本のかかる所 %d のうち、飛ばしたもの %d" % [shown.size(), hit, lost]); var far := range(2000).filter(func(i): return near.call(Vector3(sin(i * 1.7), cos(i * 2.3), sin(i * 3.1)).normalized())).size(); check(far < 400, "ほとんどの所は飛ばす %d / 2000" % far)
	earth.fill(up * earth.R, 1e5)

func crystal() -> void:
	title = "水晶の柱の手前で止まる"; var p := planet("エウロパ"); var cut := 0
	for i in range(0, p.gem.pillars.size(), 9):
		var q = p.gem.pillars[i]; var d: Vector3 = q.foot.normalized(); var e := d.cross(Vector3(.3, .7, .6)).normalized(); var line := Trench.fit(p, (d * p.R - e * 400).normalized(), (d * p.R + e * 300).normalized(), 26)
		if line.is_empty(): continue
		cut += 1; check(range(30).all(func(k): return line[0].slerp(line[1], k / 29.0).distance_to(d) * p.R > 26 + q.w), "柱の根もとをえぐらない")
	check(cut > 3, "柱のあいだには刻める %d" % cut)

# 浅い海に刻んでも、縁が海面の上に出て陸にならない。見える側と立つ側は、同じ海面を使う
func shoal() -> void:
	title = "海の溝"; var p := earth; var line: Array[Vector3] = []; var rims: Array = []
	for i in 6000:
		var d := Vector3(sin(i * 1.7), cos(i * 2.3) * .7, sin(i * 3.1)).normalized(); var h := p.natural_height(d); if h > p.sea or h < p.sea - 4: continue   # 縁の高さは 4 m ほど。それより浅い海
		var e := d.cross(Vector3.UP).normalized(); var n := d.cross(e); line = Trench.fit(p, (d * p.R - e * 200).normalized(), (d * p.R + e * 200).normalized(), 26); if line.is_empty(): continue
		rims = range(100).map(func(j): return (line[0].slerp(line[1], (j / 4) / 24.0) * p.R + n * [-34, -28, 28, 34][j % 4]).normalized()).filter(func(q): var b := p.natural_height(q); return b < p.sea and b > p.sea - 3)
		if rims.size() >= 12: break
	check(rims.size() >= 12, "浅い海の縁がある %d" % rims.size()); Trench.carve(p, line, 26, 18); await until(p.still, 5)
	check(p.dip(line[0].slerp(line[1], .5)) < -15, "海の底がえぐれる"); check(rims.all(func(q): return p.height(q) < p.sea), "縁の %d か所は海のまま。もとの式なら陸になるのは %d か所" % [rims.size(), rims.filter(func(q): return p.natural_height(q) + p.craters[-1].lift(q, p.R) >= p.sea).size()])
	check(rims.any(func(q): return p.natural_height(q) + p.craters[-1].lift(q, p.R) >= p.sea), "抑えなければ陸になる縁を見ている"); eq(p.mat.get_shader_parameter("dent_sea"), p.sea, "描く側も同じ海面を使う"); p.fill(line[0] * p.R, 1000); await until(p.still, 5)

# 薙ぐ技、貫く技、断ち切る技が、通り道に溝を残す。足もとと、守られた街には刻まない
func spelled() -> void:
	title = "技の溝"; m = g.magic; await land(earth, spot); g.fauna.wait = 1e9; g.monsters.wait = 1e9; earth.scars.trenches["1:2"] = []; earth._reshape(); await until(earth.still, 5)
	var up := here().normalized(); await look((up * earth.R + side() * 120).normalized() * (earth.R + earth.ground((up * earth.R + side() * 120).normalized())))
	for n in ["天断大刃", "蒼穹貫光", "次元断裂"]:
		earth.scars.trenches["1:2"] = []; earth._reshape(); await until(earth.still, 5); await cast(n)
		check(await until(func(): return not (earth.scars.trenches["1:2"] as Array).is_empty(), 8), n + "が溝を残す"); if (earth.scars.trenches["1:2"] as Array).is_empty(): continue
		await until(earth.still, 5); var t: Trench = earth.craters.filter(func(c): return c is Trench)[0]
		check(deep(t.dir) < -1 and absf(deep(here())) < .5, "%s: 溝は深く %.1f m、足もとは変わらない %.1f m" % [n, deep(t.dir), deep(here())]); await secs(4)
	var c: City = earth.cities[0]; var before: int = (earth.scars.trenches["1:2"] as Array).size(); var e := c.center.cross(Vector3.UP).normalized()
	Force.new(earth, [c] as Array[City]).rend(c.center * earth.R - e * 40, c.center * earth.R + e * 40, 8, 5); eq((earth.scars.trenches["1:2"] as Array).size(), before, "街には刻まない")
