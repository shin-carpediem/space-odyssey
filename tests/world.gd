extends "res://tests/base.gd"
# 地形・都市・生き物の動きを、画面なしで確かめる

func run() -> void:
	title = "地形"
	# 描画メッシュと当たり判定の高さが一致すること
	var p := Planet.new()
	p.setup(Galaxy.earth(), 1)
	var m := p._build(Vector4i(2, p.max_depth, 3, 5))
	var v: Vector3 = m.v[13 * Planet.W + 13]
	check(absf(v.length() - p.R - p.height(v.normalized())) < .05, "地形の高さ")
	check(m.n[13 * Planet.W + 13].dot(v.normalized()) > 0, "法線が外向き")
	# 地球: 陸と海の位置、都市が平らで海より上、建物に埋まらない
	check(p._raw_height(Planet.latlon(45, 90)) > 0 and p._raw_height(Planet.latlon(0, -150)) < 0, "大陸の位置")
	p.build_cities()
	for c in p.cities:
		var e: Vector3 = c.at(c.wide * .5, c.wide * .3).origin   # 街の広さはまちまち
		check(absf(e.length() - p.R - p.height(e.normalized())) < .1 and c.h > p.sea + 5, "都市の敷地")
	check(p.cities.map(func(c): return c.radius).max() > p.cities.map(func(c): return c.radius).min() * 1.5, "街の広さは大小さまざま")
	var c0: City = p.cities[0]
	var inside: Vector3 = c0.at(3, 4).origin
	check(p.push_out(inside, 1).distance_to(inside) > 5 and p.push_out(c0.at(17, 60).origin, .6) == c0.at(17, 60).origin, "建物の当たり判定")
	for c in p.cities:   # どの街でも、建物は道の上に建たない
		var N: Array = c.map.n; var E: Array = c.map.e   # 車の通る道筋だけでなく、地図のすべての道で確かめる
		var bad := c.buildings.filter(func(b): return range(0, E.size(), 3).any(func(j): var q := Vector2(b.x, b.z); return Geometry2D.get_closest_point_to_segment(q, Vector2(N[E[j] * 2], N[E[j] * 2 + 1]), Vector2(N[E[j + 1] * 2], N[E[j + 1] * 2 + 1])).distance_to(q) <= E[j + 2] + b.radius * .5))
		check(not c.routes.is_empty() and bad.is_empty(), "%s の建物は、実在の道の上に建たない (道 %d本, はみ出し %d/%d)" % [c.title, c.routes.size(), bad.size(), c.buildings.size()])
	for c in p.cities:   # 数は控えめでも、どの街にもすべての種がいて、話しかけられる
		var folk := {}; for w in c.people: folk[w.species.name] = 1
		check(c.people.size() == City.FOLK and folk.size() == Species.of("earth").filter(func(s): return s.move in ["walk", "hop"]).size(), "%s の住人 %d 頭に、%d 種" % [c.title, c.people.size(), folk.size()])
	var tk: City = p.cities[0]; var still := 0; var moving := 0; var last: Array = tk.rides.map(func(r): return r.s)   # 東京の乗り物は、歩道の住人や対向車で止まり続けない
	for f in 900:
		tk.animate(tk.at(0, 60).origin + tk.center * 30, f / 30.0, p.ground, p.dip, [])
		for i in tk.rides.size():
			if tk.rides[i].node.visible: moving += 1; still += int(tk.rides[i].s == last[i])
			last[i] = tk.rides[i].s
	check(moving > 0 and still < moving * .3, "街の乗り物は、ほとんどの時間走っている (止まっていた割合 %d%%)" % (still * 100 / maxi(moving, 1)))
	for c in p.cities:   # どの街でも、住人は、車にも街灯にも並木にも重ならず、跳ばない
		c._held = c.people.size() + c.rides.size(); c._fresh = false; var q: Array = City._on(c.routes[0], c.routes[0][1][-1] * .4); var eye: Vector3 = c.at(q[0].x, q[0].y).origin + c.center * 1.7; var seen := 0; var bad := 0; var hop := 0.0; var was := {}
		var posts: Array = c.things.filter(func(f): return f.kind == Fragile.LAMP or f.kind == Fragile.TREE).map(func(f): return c._flat(f.at.origin.normalized()))
		for f in 900:
			c.animate(eye, 2000 + f / 30.0, p.ground, p.dip, [])
			for w in c.people.filter(func(o): return o.node.visible and o.at.distance_to(q[0]) < 100):
				if f > 60 and was.has(w): hop = maxf(hop, was[w].distance_to(w.at))
				was[w] = w.at
				if f % 10 or f < 60: continue
				seen += 1; bad += int(c.rides.any(func(r): var d: Vector2 = w.at - r.at; return r.node.visible and absf(d.dot(r.ahead)) < r.long and absf(d.cross(r.ahead)) < r.broad + .2) or posts.any(func(o): return o.distance_to(w.at) < .4))
		check(seen > 0 and bad <= seen * .01 and hop < 1, "%s の住人は、車や街灯と重ならず、跳ばない (重なり %d/%d, 1コマの動き %.2fm)" % [c.title, bad, seen, hop])
		check(c.things.filter(func(f): return f.kind == Fragile.TREE).all(func(t): return c.things.all(func(l): return l.kind != Fragile.LAMP or l.at.origin.distance_to(t.at.origin) >= 3)), "%s の街灯は、並木の枝の中に立たない" % c.title)
	check(not tk.vehicles.is_empty() and tk.vehicles.all(func(v): return v.alt > 50), "街を巡る乗り物は、空を行くものだけ。道の外の地面を走る車はない")
	title = "自然遺産"
	var w := p.wonders; var wn := {}
	for n in w: wn[n.get_meta("name")] = true
	var kept := Wonders.SITES.map(func(s): return s[0]).filter(func(s): return not s in Wonders.GONE)
	check(w.map(func(n): return n.get_meta("name")) == kept and wn.size() == w.size(), "地球の自然遺産は、やめたもののほか、すべて置ける (%d / %d)" % [w.size(), kept.size()])
	check(w.size() == 24 and range(Wonders.KINDS.size()).all(func(i): return Wonders.SITES.any(func(s): return s[3] == Wonders.KINDS.keys()[i] and s[0] in kept)), "残すのは24か所で、14の種類がすべてある")
	check(Wonders.GONE.all(func(g): return Wonders.SITES.any(func(s): return s[0] == g)), "やめた遺産も一覧に行を残し、残る物の向きと場所を変えない")
	check(w.all(func(n): return not p.in_city(n.position.normalized(), n.get_meta("r")) and not p.ruin_near(n.position, n.get_meta("r") + 100)), "街や遺構とは重ならない")
	check(w.all(func(n): var k: Array = Wonders.KINDS[Wonders.SITES.filter(func(s): return s[0] == n.get_meta("name"))[0][3]]; var h := p._plain_height(n.position.normalized()); return k[0] == 0 or (k[0] > 0) == (h > p.sea)), "陸のものは陸に、海のものは海にある")
	var hem := func(who: String) -> Array:   # 地面の際 (y 0〜4) の頂点の色。海の火山では、砂州の付く側を除く
		var host: Node3D = w.filter(func(n): return n.get_meta("name") == who)[0]; var arr: Array = host.mesh.surface_get_arrays(0); var got := []
		var dry := func(v: Vector3) -> bool: return range(-2, 3).any(func(k): return p.natural_height((host.transform * (Vector3(v.x, 0, v.z).normalized().rotated(Vector3.UP, k * TAU / 48) * 128)).normalized()) > p.sea + 1)
		for i in arr[Mesh.ARRAY_VERTEX].size(): if arr[Mesh.ARRAY_VERTEX][i].y > 0 and arr[Mesh.ARRAY_VERTEX][i].y < 4 and not (who == "ガラパゴス諸島" and dry.call(arr[Mesh.ARRAY_VERTEX][i])): got.append(arr[Mesh.ARRAY_COLOR][i])
		return got
	check(hem.call("ガラパゴス諸島").size() > 40 and hem.call("ガラパゴス諸島").all(func(c): return c.s < .2 and c.v < .2) and hem.call("キリマンジャロ").any(func(c): return c.s > .2 and c.v > .25), "海に立つ火山の水ぎわは黒い岩、陸の火山の裾は地面の色")
	var red_box: AABB = w.filter(func(n): return n.get_meta("name") == "ウルル")[0].mesh.get_aabb()
	check(absf(red_box.end.y - 51.97) < .1 and red_box.end.x < 110.1 and red_box.position.x > -110.1 and red_box.end.z < 66.1 and red_box.position.z > -66.1, "赤い一枚岩は、溝を彫っても高さが変わらず、外へふくらまない")
	for who in ["ヨセミテ"]:
		var skin: ShaderMaterial = w.filter(func(n): return n.get_meta("name") == who)[0].mesh.surface_get_material(0)
		check(skin.get_shader_parameter("crag") > 0 and skin.shader.code.contains("uniform float crag"), "%s の割れ目を、岩のシェーダーが描く" % who)   # 無い変数への値は、黙って捨てられる
		var dome: Mesh = w.filter(func(n): return n.get_meta("name") == who)[0].mesh; var b := dome.get_aabb()
		check(absf(b.end.y - 51.97) < .1 and b.end.x < 110.1 and b.position.x > -110.1 and b.end.z < 66.1 and b.position.z > -66.1 and dome.surface_get_material(0).get_shader_parameter("strata") == 0.0 and Array(dome.surface_get_arrays(0)[Mesh.ARRAY_COLOR]).all(func(c): return c.s < .1), "%s は灰色の花こう岩で、地層の帯がなく、高さと広さは元のまま" % who)
	var off := 0.0
	for s in Wonders.SITES:
		for n in w: if n.get_meta("name") == s[0]: off = maxf(off, n.position.normalized().angle_to(Planet.latlon(s[1], s[2])) * p.R)
	check(off < 650, "実在の場所から遠くへずれない (最大 %d m)" % off)
	var named := w.filter(func(n): return n.get_meta("top") >= 160); var shapes := {}   # 火山と高峰
	for n in named: shapes[n.mesh] = true
	check(named.size() == 7 and shapes.size() == 7, "名のある火山と高峰は、一つずつ形が違う (%d / %d)" % [shapes.size(), named.size()])
	check(named.all(func(n): return absf(n.mesh.get_aabb().end.y - (140.3 if n.get_meta("top") == 160 else 225.8)) < (1.5 if Lava.FORMS.has(n.get_meta("name")) else .1) and n.mesh.get_aabb().position.y < -25), "頂の高さは種類ごとに決まっていて、すそは地面の下まで届く")
	for n in named:   # 裾のいちばん外が、どの向きでも地面の下にある
		var pts: PackedVector3Array = n.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]; var wide := 146.0 if n.get_meta("top") == 160 else 126.0; var gap := -INF; var rim := 0
		for q in pts: if Vector2(q.x, q.z).length() > wide * .999: rim += 1; var at: Vector3 = n.transform * q; gap = maxf(gap, at.length() - p.R - p.height(at.normalized()))
		check(rim >= 96 and gap < 0, "%s の裾は宙に浮かない (%.1f m)" % [n.get_meta("name"), gap])
	for n in named.filter(func(m): return m.get_meta("top") == 230):   # 高峰: 頂から 45m より離れた所の、いちばん高い点
		var pts: PackedVector3Array = n.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]; var tip := pts[0]; var side := 0.0; var face: ShaderMaterial = n.mesh.surface_get_material(0)
		for u in pts: if u.y > tip.y: tip = u
		for u in pts: if Vector2(u.x - tip.x, u.z - tip.z).length() > 45: side = maxf(side, u.y)
		check(side < 190 and face.get_shader_parameter("crag") > 0 and face.shader.code.contains("uniform float crag"), "%s の頂は一つに見え、脇の峰は肩まで (%.0f m)。岩の面はまわりの山と同じ絵" % [n.get_meta("name"), side])
	check(named.all(func(n): return Array(n.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]).all(func(q): return q.is_finite() and (Vector2(q.x, q.z).length() < n.get_meta("r") + 10 or q.y < 3))), "見える山は、草木を生やさない所の外へ、大きくはみ出さない")
	title = "滝"
	var steep := 0.0; var steepest := ""; var slab := []; var salty := []; var shallow := []; var open := []; var sunk := []
	for q in p.pools:
		var form: Cascade = q.form; var n: Node3D = q.node; var who: String = n.get_meta("name")
		var way := func(x: float, z: float) -> Vector3: return (n.transform * Vector3(x, 0, z)).normalized()
		if p.water(q.dir) - p.height(q.dir) < 4 or absf(p.wade(q.dir) - q.level + .7) > .01: shallow.append(who)
		for i in 72:
			var ray := Vector2.from_angle(i * TAU / 72); var was := NAN
			for e in range(-30, 40, 2):   # 岸から外へ
				var at: Vector2 = form.pool + ray * (form.shore(ray) + e); if (at - form.heart).length() < form.edge(atan2(at.x - form.heart.x, at.y - form.heart.y)) + 6: break   # 崖の下
				var h: float = p.natural_height(way.call(at.x, at.y)) - q.level
				if e >= 2 and e <= 6 and h < .1 and not who in slab: slab.append(who)   # 水面の円盤が、岸の地面より上に出る
				if e >= 0 and e <= 10 and h + q.level < p.sea + 1 and not who in salty: salty.append(who)   # 海が滝つぼの縁まで来て、水ぎわが二重になる
				if e <= -4 and h > -.3 and not who in shallow: shallow.append(who)
				if not is_nan(was) and absf(h - was) / 2 > steep: steep = absf(h - was) / 2; steepest = "%s %d° 岸から %d m" % [who, i * 5, e]
				was = h
		for i in 60:   # 滝つぼの中は、大岩のほかは自由に歩ける
			var spot := Vector2.from_angle(i * 2.4) * (form.girth.x - 6) * sqrt(i / 60.0) + form.pool; if form.rocks.any(func(r): return spot.distance_to(Vector2(r.x, r.z)) < r.y + 1): continue
			var at: Vector3 = way.call(spot.x, spot.y); if p.rocks.under(at) > p.R + p.water(at) - .7 and not who in open: open.append(who)
		for i in p.spared.size(): if Falls.dug(p, p.spared[i].origin.normalized()) != 0: sunk.append(i)
	check(p.pools.size() == 5 and shallow.is_empty(), "五つの滝すべてに、胸より深い滝つぼがある (%d、浅い %s)" % [p.pools.size(), shallow])
	check(salty.is_empty(), "滝つぼのまわりの岸は海より高く、海の水が重ならない %s" % [salty])
	check(slab.is_empty() and steep < 1.6, "滝つぼの水は岸の地面より低く、岸に崖ができない %s (いちばん急な所 %.2f、%s)" % [slab, steep, steepest])
	var by_pool := []   # 地形は裏の糸でも計算する。節 (Node) には表の糸からしか尋ねられないので、裏で違う高さになっていないか比べる
	for q in p.pools: for i in 200: by_pool.append((q.dir + Vector3(sin(i * 1.7), cos(i * .37), sin(i * .91 + 1)).normalized() * .017 * sqrt(i / 200.0)).normalized())
	var in_front := by_pool.map(func(d): return p.natural_height(d)); var behind := []
	root.add_child(p)   # 画面の木に入っている節でなければ、エンジンは裏からの問いを断らない
	WorkerThreadPool.wait_for_task_completion(WorkerThreadPool.add_task(func(): for d in by_pool: behind.append(p.natural_height(d))))
	root.remove_child(p)
	check(in_front == behind, "滝のまわりの地面は、裏の糸で計算しても同じ高さになる")
	var drops := {}; var broad := {}; var strands := {}
	for q in p.pools:
		var form: Cascade = q.form; var who: String = q.node.get_meta("name"); var lip := 0; var lifted := 0.0; var foot := 1e9; var span := 0.0   # 落ち口の水は、縁の岩のすぐ上で折れる。離れていると、岸から見て空に重なる
		var pour := form.sheet(); var wets := range(pour.get_surface_count()).map(func(i): return pour.surface_get_arrays(i))
		for wv in wets: for i in wv[Mesh.ARRAY_VERTEX].size():
			var w3: Vector3 = wv[Mesh.ARRAY_VERTEX][i]
			foot = minf(foot, w3.y); span = maxf(span, absf(w3.x) * 2)
			if wv[Mesh.ARRAY_TEX_UV][i].y < 0 or w3.y < form.lip - 2 or w3.y > form.lip - .3 or w3.z < form.front() - form.shelf(0) - form.skirt.y - 25: continue   # 奥の川は除く
			var rel := Vector2(w3.x, w3.z) - form.heart; var a := atan2(rel.x, rel.y); lip += 1; lifted = maxf(lifted, range(-20, 21).map(func(k): return rel.distance_to(Vector2(sin(a + k * .01), cos(a + k * .01)) * form.face(a + k * .01, w3.y))).min())   # 曲がった縁では、いちばん近い岩まで
		check(lip > 8 and lifted < 4.5 and absf(foot) < .5, "%s: 水は縁の岩に沿って折れ、滝つぼの水面まで届く (%d、いちばん離れて %.1f m、足もと %.1f)" % [who, lip, lifted, foot])
		drops[who] = form.lip; broad[who] = span; strands[who] = form.chutes.size()
	check(drops["エンジェルフォール"] > 2.5 * drops["グトルフォス"] and broad["ナイアガラの滝"] > 5 * drops["ナイアガラの滝"] and strands["イグアスの滝"] >= 8 and Falls.of("イグアスの滝").steps[0].y > 10, "高い一筋、低く広い縁、段で落ちる幾筋もの流れが、別々の形をしている %s %s %s" % [drops, broad, strands])
	var wet := Falls.of("イグアスの滝"); var grove := wet.grove(); check(grove.size() > 60 and not grove.any(func(t): return t.origin.z > wet.pool.y and absf(t.origin.x) < wet.girth.x * wet.girth.y), "イグアスの滝の岸の正面には木がなく、滝の全体が見える (%d 本)" % grove.size())
	var torn := []   # 上の川の岸に、段や裂け目がない。崖の中心より手前には、縁の岩の段がある
	for q in p.pools:
		var form: Cascade = q.form
		for i in range(70, int(form.stream.x) + 20, 5): for x in range(-50, 50, 2):
			var at := Vector2(form._river(form.front() - i).x + x, form.front() - i); var gap := absf(form.summit(at) - form.summit(at + Vector2(1, 0))); if gap > 2.2 and at.y < form.heart.y - 10: torn.append([q.node.get_meta("name"), at, snappedf(gap, .1)])
	check(torn.is_empty(), "滝の上の川の岸に、裂け目がない %s" % [torn.slice(0, 6)])
	var dry := []   # 上の川は、見える水面に膝下まで浸かって岸から渡れ、奥でも地面から浮かない
	for q in p.pools:
		var form: Cascade = q.form
		for i in range(5, int(form.stream.x * .8), 10):
			var r := form._river(form.front() - i); var at: Vector3 = (q.node.transform * Vector3(r.x, 0, form.front() - i)).normalized(); var h := p.water(at) - p.solid(at)
			var rel := Vector2(r.x, form.front() - i) - form.heart; if rel.y > 0 and rel.length() > form.face(atan2(rel.x, rel.y), form.lip) - 2: continue   # まだ落ち口の先
			if absf(p.water(at) - q.level - r.z) > .1 or h < -6 or h > 5: dry.append([q.node.get_meta("name"), i, snappedf(h, .1)])
	var brim := []   # 大岩を真上から見て、はじめに当たる面は、いつも上を向いている。裏だけが見える薄いつばには、立てずにもぐり込む
	for k in 40:
		var stone := Cascade._boulder(k, Color.BLACK).generate_triangle_mesh(); var sides := stone.get_faces()
		for i in 900:
			var top := stone.intersect_ray(Vector3((i % 30) / 15.0 - 1, 5, (i / 30) / 15.0 - 1) * 1.1, Vector3.DOWN); if top.is_empty(): continue
			var f: int = top.face_index * 3; if (sides[f + 2] - sides[f]).cross(sides[f + 1] - sides[f]).y <= 0: brim.append([k, i])
	check(brim.is_empty(), "滝つぼの大岩に、もぐり込める薄いつばがない %s" % [brim.slice(0, 5)])
	var afloat := []   # 上の川の岩は、崖の上に載っている。落ち口の奥まった滝で、縁の外の宙に浮いていた
	for q in p.pools:
		var form: Cascade = q.form; var a := form.rock().surface_get_arrays(0)
		for i in a[Mesh.ARRAY_VERTEX].size():
			if a[Mesh.ARRAY_COLOR][i].g > .01 or absf(a[Mesh.ARRAY_COLOR][i].r - .5) > .01 or a[Mesh.ARRAY_VERTEX][i].y < form.lip - 2.5: continue
			var rel := Vector2(a[Mesh.ARRAY_VERTEX][i].x, a[Mesh.ARRAY_VERTEX][i].z) - form.heart; if rel.length() > form.face(atan2(rel.x, rel.y), form.lip) + 1 and form.valley(rel + form.heart) < .3: afloat.append([q.node.get_meta("name"), a[Mesh.ARRAY_VERTEX][i]]); break
	check(afloat.is_empty(), "上の川の岩は、崖の縁の外の宙に浮かない %s" % [afloat])
	var pits := []   # 岸から岸まで、見える水の中のどこでも足の立つ深さは同じで、岸ぎわで川底へ沈まない
	for q in p.pools:
		var form: Cascade = q.form
		for i in range(5, int(form.stream.x * .8), 5):
			var r := form._river(form.front() - i)
			for k in 41:
				var on := Vector2(r.x + form._reach(form.front() - i) * (k / 20.0 - 1), form.front() - i); var rel := on - form.heart; if rel.y > 0 and rel.length() > form.face(atan2(rel.x, rel.y), form.lip) - 2: continue
				var u: Vector3 = (q.node.transform * Vector3(on.x, 0, on.y)).normalized(); var deep: float = q.level + r.z - p.wade(u); if deep > .8 or k % 40 == 0 and i > 70 and q.level + r.z - p.solid(u) > .3: pits.append([q.node.get_meta("name"), i, k, snappedf(deep, .1), snappedf(q.level + r.z - p.solid(u), .1)])   # 星の丸みで、向きから求めた川筋は少しずれる
	check(pits.is_empty(), "滝の上の川は、岸から岸まで膝下で渡れる %s" % [pits.slice(0, 8)])
	for q in p.pools:   # 水の網も川筋に沿う。落ち口が崖の奥にある滝で、まっすぐな帯になっていた
		var form: Cascade = q.form
		for wv: Vector3 in form.sheet().surface_get_arrays(0)[Mesh.ARRAY_VERTEX]: if wv.y > form.lip - 12 and wv.z < form.front() - form.shelf(0) - form.skirt.y - 70 and absf(wv.x / form.spread(-99) - form._river(wv.z / form.spread(-99)).x) > form._reach(wv.z / form.spread(-99)) + .1: dry.append([q.node.get_meta("name"), "網", wv]); break
	check(dry.is_empty(), "滝の上の川の水面は、川底のすぐ上にある %s" % [dry.slice(0, 8)])
	var curl := Falls.of("ナイアガラの滝"); check(curl.heart.y + curl.edge(.6) * cos(.6) > curl.front() + 25, "ナイアガラの滝の縁は、両脇が手前へ回りこむ")
	check(p.pools.all(func(q): var skin: ShaderMaterial = q.node.mesh.surface_get_material(0); return skin and (skin.get_shader_parameter("at") as Vector3).distance_to(q.node.position) < .1), "崖の上の色は、滝ごとに、その場所の地面から決まる")
	var blocked := []   # 滝の岩が、あけておく所 (Planet.spared) や街の道にかかる所
	for q in p.pools:
		var rock: PackedVector3Array = q.node.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]; var by: Array = p.spared.filter(func(d): return d.origin.distance_to(q.node.position) < 400)
		for i in range(0, rock.size(), 5):
			var o: Vector3 = q.node.transform * rock[i]
			if p.in_city(o.normalized(), 4) or by.any(func(d): return d.origin.distance_squared_to(o) < 64): blocked.append(q.node.get_meta("name")); break
	check(blocked.is_empty() and p.spared.all(func(d): var u: Vector3 = d.origin.normalized(); return Falls.dug(p, u) == 0 and absf(d.origin.length() - p.R - p.natural_height(u)) < .1), "滝の岩は、あけておく所にも街の道にもかからない %s" % [blocked])
	check(open.is_empty(), "滝つぼの水には入れる %s" % [open]); check(sunk.is_empty(), "あけておく所は滝つぼに沈まない %s" % [sunk])
	title = "山の谷と尾根"
	# 街・遺構・あけておく所・自然遺産の足もとは、谷を刻む前と同じ。山の頂は、ほとんど下がらず、ほとんど動かない
	var still_ground := func(at: Vector3, r: float) -> bool: return range(9).all(func(q): var d := (at.normalized() + at.normalized().cross(Vector3(.3, .8, .5)).normalized().rotated(at.normalized(), q * TAU / 8) * (r if q else 0.0) / p.R).normalized(); return p.natural_height(d) == p._plain_height(d))
	check(p.cities.all(func(c): return still_ground.call(c.center, Array(c._brink).min() - 2)) and p.ruins.all(func(n): return still_ground.call(n.position, 100)) and p.wonders.all(func(n): return n.get_meta("name") in ["ハロン湾", "キリマンジャロ"] or p.pools.any(func(q): return q.node == n) or p.pits.any(func(q): return q.dir.is_equal_approx(n.position.normalized())) or still_ground.call(n.position, n.get_meta("r"))) and p.spared.all(func(n): return still_ground.call(n.origin, 6)), "街・遺構・あけておく所・自然遺産の地面は削らない (滝つぼと、遺産の中の空洞は別)")
	var hidden := []
	for n in p.wonders:   # あけておく所の真上に、岩も水もない
		var rock: TriangleMesh = n.mesh.generate_triangle_mesh()
		for i in p.spared.size():
			var o := p.spared[i]; if o.origin.distance_to(n.position) > 300: continue
			for q in [Vector3.ZERO, Vector3(2, 0, 0), Vector3(-2, 0, 0), Vector3(0, 0, 4.5), Vector3(0, 0, -3)]:
				var at: Vector3 = n.basis.inverse() * (o * q - n.position); var hit := rock.intersect_ray(Vector3(at.x, 1000, at.z), Vector3.DOWN)
				if not hit.is_empty() and hit.position.y > at.y or Vector2(at.x, at.z).length() < n.get_meta("wall") + .6: hidden.append([i, n.get_meta("name")]); break
	check(hidden.is_empty(), "あけておく所は、自然遺産の岩や水に埋まらず、押し返す所にも入らない %s" % [hidden])
	check([[0, Vector3(1044.09, 1075.86, -3720.28)], [15, Vector3(-898.43, 3284.29, -2154.40)], [17, Vector3(999.17, -2397.40, 3068.44)], [28, Vector3(-2586.16, -1437.64, -2735.44)], [30, Vector3(1349.44, 3492.62, -1483.77)], [47, Vector3(2388.32, 1623.26, -2798.82)]].all(func(q): return p.spared[q[0]].origin.normalized().distance_to(q[1].normalized()) * p.R < .1), "あけておく所の場所と番号は、野の扉が立っていた時と変わらない")
	var legs := [["富士山", "武陵源"], ["東京", "遺構1"], ["キリマンジャロ", "ナミブ砂海"], ["デナリ", "遺構1"]].map(func(q): return q.map(func(k): return p.cities[0].center if k == "東京" else p.ruins[0].position.normalized() if k == "遺構1" else w.filter(func(n): return n.get_meta("name") == k)[0].position.normalized())); var bay: Vector3 = w.filter(func(n): return n.get_meta("name") == "ハロン湾")[0].position.normalized()
	var shaped := func(d: Vector3) -> bool: return d.distance_to(bay) * p.R < 290 or d.distance_to(p.ruins[0].position.normalized()) * p.R < 760 or legs.any(func(q): return range(41).any(func(k): return d.distance_to(q[0].slerp(q[1], k / 40.0)) * p.R < 440))   # 道の途中の見せ場 (world/ridges.py の SCENES、shore) は、平野にもある
	var carved_n := 0; var high := 0; var wrong := 0; var where := []; var tops := 0; var fell := 0.0
	for i in 60000:
		var d := Vector3(sin(i * 1.7), cos(i * .37), sin(i * .91 + 1)).normalized(); var gone := p._untrod(d); var was := p._plain_height(d) - gone; var deep := p.cut(d) - gone - Falls.dug(p, d, p.worn(d))   # gone: 街の敷地が野山へ戻った分
		if p.pits.any(func(q): return q.deep(d, p.R + was) > 0): continue   # 空洞の下は、氷に隠れる所だけを掘る (tests/grotto.gd)
		if (was < 30 and deep > .5 or deep < 0 or was - deep < 28 and deep > .5) and not shaped.call(d): wrong += 1; where.append([rad_to_deg(asin(d.y)), rad_to_deg(atan2(-d.z, d.x)), was, deep].map(func(v): return snappedf(v, .1)))   # 平野と海辺は元のまま
		if was < 110: continue
		high += 1; carved_n += int(deep > 5)
		if high % 12: continue
		var a := d.cross(Vector3(.3, .8, .5)).normalized(); var b := d.cross(a); var peak := d
		for step in [40.0, 10.0, 3.0, 1.0]:   # 山を登って、頂を見つける
			for n in 60:
				var from := peak
				for q in 8: var e: Vector3 = (from + (a * cos(q * TAU / 8) + b * sin(q * TAU / 8)) * step / p.R).normalized(); if p._plain_height(e) > p._plain_height(peak): peak = e
				if peak == from: break
		var spot := func(r: float, q: int, n: int) -> Vector3: return (peak + (a * cos(q * 2.4) + b * sin(q * 2.4)) * r * sqrt(q / float(n)) / p.R).normalized()
		for q in 300: var e: Vector3 = spot.call(10.0, q, 300); if p._plain_height(e) > p._plain_height(peak): peak = e
		if range(10, 1500).any(func(q): return p._plain_height(spot.call(105.0, q, 1500)) > p._plain_height(peak) - (1.0 if q > 40 else 0.0)): continue   # まわり 100m でいちばん高い所を頂とする
		tops += 1; fell = maxf(fell, p._plain_height(peak) - range(300).reduce(func(m, q): return maxf(m, p.natural_height(spot.call(10.0, q, 300))), 0.0))   # 10m 以内で、いちばん高い所
	check(wrong == 0, "平野と海辺は元のまま (外れ %d。緯度、経度、高さ、深さ %s)" % [wrong, where.slice(0, 12)]); check(carved_n > high * .4, "高い山には谷が刻まれている (%d / %d)" % [carved_n, high])
	check(tops > 20 and fell < 5, "頂は、元の頂から 10m 以内に、5m 以上は下がらずに残る (%d 座, 最大の差 %.3f m)" % [tops, fell])
	var seam := 0.0; var floats := 0; var stood := 0   # 見える網と当たりの高さが、刻まれた山でも一致し、木と岩は地面に根を張る
	for i in 60000:
		var d := Vector3(sin(i * 1.7), cos(i * .37), sin(i * .91 + 1)).normalized()
		if p.cut(d) < 25 or p._plain_height(d) > 125: continue
		var f: int = range(6).reduce(func(m, q): return q if d.dot(Planet.AXES[q]) > d.dot(Planet.AXES[m]) else m); var ax: Vector3 = Planet.AXES[f]; var ay := Vector3(ax.y, ax.z, ax.x); var wide := 1 << (p.max_depth - 2)   # その場所を含む、木の載る地形
		var key := Vector4i(f, p.max_depth - 2, int((atan(d.dot(ay) / d.dot(ax)) * 4 / PI + 1) / 2 * wide), int((atan(d.dot(ax.cross(ay)) / d.dot(ax)) * 4 / PI + 1) / 2 * wide))
		var plot := p._build(key)
		for j in range(1, Planet.W - 1): for x in range(1, Planet.W - 1): var at: Vector3 = plot.v[j * Planet.W + x]; seam = maxf(seam, absf(at.length() - p.R - p.height(at.normalized())))
		for x: Transform3D in plot.tree + plot.rock:
			var gap := x.origin.length() - p.R - p.height(x.origin.normalized()); stood += 1
			if gap > -.1 or gap < -3: floats += 1
		if stood > 60: break
	check(seam < .05, "刻まれた山でも、見える地形と当たりの高さが一致する (最大の差 %.3f m)" % seam); check(stood > 60 and floats == 0, "山の木と岩は浮かず、沈みこまない (%d / %d)" % [floats, stood])
	var boulders := 0; var caps := 0; var step := 2.0 / (1 << (p.max_depth - 2))   # 大岩は、立つ尾根の幅の半分より広くならない
	for i in 60000:
		var d := Vector3(sin(i * 1.7), cos(i * .37), sin(i * .91 + 1)).normalized()
		if p.cut(d) < 8: continue
		var f: int = range(6).reduce(func(m, q): return q if d.dot(Planet.AXES[q]) > d.dot(Planet.AXES[m]) else m); var ax: Vector3 = Planet.AXES[f]; var ay := Vector3(ax.y, ax.z, ax.x)
		var key := Vector4i(f, p.max_depth - 2, int((atan(d.dot(ay) / d.dot(ax)) * 4 / PI + 1) / step), int((atan(d.dot(ax.cross(ay)) / d.dot(ax)) * 4 / PI + 1) / step))
		var o := {}; p._scatter(key, -1 + key.z * step, -1 + key.w * step, step, o)
		for x: Transform3D in o.rock:
			var up := x.origin.normalized(); var wide := x.basis.x.length() * 3.6; var ground := p.natural_height(up)
			if wide < 6: continue
			boulders += 1; var a := up.cross(Vector3(.31, .8, .52)).normalized()
			for q in 4:
				var ends := [1, -1].map(func(way): return range(1, 36).filter(func(r): return ground - p.natural_height((up + a.rotated(up, q * PI / 4) * way * r / p.R).normalized()) >= 3))
				if not ends[0].is_empty() and not ends[1].is_empty() and ends[0][0] + ends[1][0] < wide * 2 - 2: caps += 1; break
		if boulders > 60: break
	check(boulders > 60 and caps == 0, "大岩の幅は、立つ尾根の幅の半分まで (%d / %d)" % [caps, boulders])
	title = "遺産の裏側"
	var giants: MeshInstance3D = w.filter(func(n): return n.get_meta("name") == "レッドウッド")[0]; var fresh := Redwoods.build(func(q: float, far := 128.0) -> Array: return Wonders._ground(p, giants.transform, q, far)); var drift := 0.0   # 作り置き (redwoods.res) が古くなっていない
	var saved: Array = _forms(giants.mesh); var made: Array = _forms(Redwoods.mesh(fresh)); var alike := saved.size() == made.size()
	for i in mini(saved.size(), made.size()):
		var b0: AABB = saved[i].get_aabb(); var b1: AABB = made[i].get_aabb(); drift = maxf(drift, maxf(b0.position.distance_to(b1.position), b0.end.distance_to(b1.end))); alike = alike and saved[i].get_faces().size() == made[i].get_faces().size()
	check(alike and drift < .05, "森の作り置きが、いまの形と地面に合っている。違えば world/redwoods_bake.gd で作り直す (ずれ %.3f m)" % drift)
	for who: String in Lava.FORMS:   # 火山の溶岩も
		var cone: MeshInstance3D = w.filter(func(q): return q.get_meta("name") == who)[0]; var poured := Wonders._carved("火山", who, func(q: float, far := 128.0) -> Array: return Wonders._ground(p, cone.transform, q, far)); var fresh_box: AABB = poured.get_aabb(); var old_box: AABB = cone.mesh.get_aabb()
		var slip := maxf(old_box.position.distance_to(fresh_box.position), old_box.end.distance_to(fresh_box.end)); check(slip < .05 and cone.mesh.get_meta("whole", cone.mesh.surface_get_array_index_len(0)) == poured.surface_get_array_index_len(0), "%s の溶岩の作り置きが、いまの形と地面に合っている。違えば world/lava_bake.gd で作り直す (ずれ %.3f m)" % [who, slip])
	for n in p.wonders.filter(func(q): return Wonders.kind_of(q) in ["火山", "滝", "熱水泉"]):   # 遠くから見える、煙と水煙
		var tall: float = n.get_children().reduce(func(m: float, c: Node) -> float: var s := (c.mesh.surface_get_material(0) if c is MeshInstance3D and c.mesh else null) as ShaderMaterial; return maxf(m, s.get_shader_parameter("tall")) if s and s.shader.resource_path.ends_with("smoke.gdshader") else m, 0.0)
		check(tall > (50.0 if n.get_meta("name") == "プリトヴィツェ" else 110.0), "%s から、遠くまで見える煙か水煙が立つ (%.0f m)" % [n.get_meta("name"), tall])
	var birds := w.filter(func(q): return q.has_node("Flock"))   # 低い名所の上の、鳥の大群
	eq(birds.map(func(q): return q.get_meta("name")).size(), Flock.OVER.size(), "鳥の大群が、決めた名所のすべてに舞う"); check(birds.size() in [3, 4] and birds.all(func(q): return float(q.get_meta("top")) <= 40 and q.get_node("Flock").mesh == birds[0].get_node("Flock").mesh), "低い名所の 3〜4 か所だけで、一つの形を分け合う")
	var eye := Camera3D.new(); root.add_child(eye); eye.make_current(); Flock._step = 0; for q in birds: q.get_node("Flock").hide()   # 描き方の支度がすむまでは出さない
	var early := false; for k in 9:
		early = early or Flock._step < 3 and birds.any(func(q): return q.get_node("Flock").visible); Flock._wait = 0; Fx.Pace.calm = 99; Flock.prepare(eye)
	check(not early and Flock._step == 3 and eye.get_child_count() == 1, "鳥の大群は、描き方の支度がすんでから出る (%d)" % Flock._step); eye.free()
	for from in [[700.0, 2.0], [2500.0, 2.0], [300.0, 900.0], [40.0, 300.0]]:   # 名所からの隔たりと、目の高さ。2時間ぶん見る
		var home: Node3D = birds[0]; var f: Flock = home.get_node("Flock"); var me: Vector3 = (home.position + home.basis.x * from[0]).normalized() * (home.position.length() + from[1])
		var on := 0; var jumps := 0; var pops := 0; var turns := 0; var was := f.visible; var then: Vector3 = (home.transform * f.transform).origin; var stays := 0
		for k in 28800:
			f.fly(me, .25); var mid: Vector3 = (home.transform * f.transform).origin; var up := mid.normalized(); var side := up.cross(me).normalized()
			if f.visible != was:   # 出入りの時、群れの端々は、目から 3800 m より遠いか、地面の丸みに隠れている
				turns += 1
				for q in [up * 650, up * 650 + side * 430, up * 650 - side * 430, up * 650 + side.cross(up) * 430, up * 650 - side.cross(up) * 430]:
					var near := Geometry3D.get_closest_point_to_segment(Vector3.ZERO, me, mid + q); pops += int((mid + q).distance_to(me) < 3800 and near.length() > home.position.length())
			elif f.visible: jumps += int(mid.distance_to(then) > 15.1)
			was = f.visible; then = mid; on += int(f.visible); stays += int(f.visible and f._far == 0)
		check(pops == 0 and jumps == 0 and turns > 10 and stays > 0 and on > 28800 * .4 and on < 28800 * .65, "鳥の大群は、見えない所で現れて消え、半分ほどの時間だけいる (隔たり %d m 高さ %d m: 出ている割合 %.2f、名所の上 %.2f、出入り %d、見える所での出入り %d、飛び移り %d)" % [from[0], from[1], on / 28800.0, stays / 28800.0, turns, pops, jumps])
	for n in p.wonders:   # 立つ面が、星の真裏まで届いていない
		var back: Vector3 = -n.position.normalized(); check(p.rocks.under(back) == Footing.NONE or p.wonders.any(func(q): return q.position.normalized().angle_to(back) * p.R < 200), "%s の真裏には、見えない岩がない" % n.get_meta("name"))
	title = "エコトープ"
	eq(p.ecotope(Planet.latlon(-85, 60)), Planet.Eco.SNOW, "極地は雪"); eq(p.ecotope(Planet.latlon(0, -150)), Planet.Eco.WATER, "海は水")
	var fall: Node3D = p.wonders.filter(func(n: Node3D) -> bool: return n.get_meta("name") == "エンジェルフォール")[0]; var o := fall.position.normalized(); var rock := range(12).map(func(k: int) -> Vector3: return o.rotated(o.cross(Vector3.UP).normalized(), 250 / p.R).rotated(o, k * TAU / 12)).filter(func(d: Vector3) -> bool: return Falls.raised(p, d) > 100 and p.natural_height(d) > p.amp * .715)
	check(rock.size() > 1 and rock.all(func(d: Vector3) -> bool: return p.ecotope(d) != Planet.Eco.SNOW), "滝のために上げた岩山の上は、雪の峰とみなさない %s" % [rock.map(func(d: Vector3) -> Array: return [roundi(p.natural_height(d)), roundi(Falls.raised(p, d)), p.ecotope(d)])])
	var seen := {}
	for i in 4000: seen[p.ecotope(Vector3(sin(i * 1.7), cos(i * .37), sin(i * .91 + 1)).normalized())] = true
	check(seen.size() >= 7, "地球には、ほとんどの区分がそろう %s" % [seen.keys()])
	var camel: Species = Species.of("earth").filter(func(s): return s.plan == "camel")[0]; var gull: Species = Species.of("earth").filter(func(s): return s.plan == "bird")[0]
	check(camel.suits(Planet.Eco.DRY) and not camel.suits(Planet.Eco.FOREST) and gull.suits(Planet.Eco.SNOW), "ラクダは乾いた地にだけ、鳥はどこにでも")
	title = "参道"
	for n in p.ruins:   # 敷石を踏む足が、石にめり込みも浮きもしない
		var stones: TriangleMesh = n.get_child(-1).mesh.generate_triangle_mesh(); var rise := []
		for i in 900:
			var d := (n.transform * Vector3(i % 13 - 6, 0, Planet.HALL + 16 + i * .06)).normalized(); var foot := n.transform.affine_inverse() * (d * (p.R + p.wade(d)))
			var hit := stones.intersect_ray(foot + Vector3(0, 1.5, 0), Vector3.DOWN)
			if not hit.is_empty() and hit.position.y > foot.y: rise.append(hit.position.y - foot.y)   # 石が低い所には、足と同じ高さの地面が見える
		rise.sort(); check(rise.size() > 200 and rise[rise.size() * 9 / 10] < .06, "敷石の上の面は、歩く高さにそろう (%d 点、上から一割で %.3f m)" % [rise.size(), rise[rise.size() * 9 / 10] if rise.size() else -1.0])
	title = "森"
	var wood := Vector3.ZERO
	for i in 20000:
		var d := Vector3(sin(i * 1.7), cos(i * .37), sin(i * .91 + 1)).normalized()
		if p.ecotope(d) == Planet.Eco.FOREST and not p.in_city(d, 400): wood = d; break
	var key := Vector4i.ZERO; var best := INF; var wide := 1 << (p.max_depth - 2)   # その森を含む、木の載る地形
	for f in 6: for x in wide: for y in wide: var q := p.face_dir(f, -1 + (x + .5) * 2.0 / wide, -1 + (y + .5) * 2.0 / wide).distance_to(wood); if q < best: best = q; key = Vector4i(f, p.max_depth - 2, x, y)
	var plot := p._build(key); p._install(key, plot); var trees: Array = p.chunks[key].things.filter(func(t): return t.kind == Fragile.TREE); var ids := {}
	for t in trees: ids[int(t.id.get_slice(":", 6))] = t
	check(trees.size() > 20 and ids.size() == plot.tree.size() and range(plot.tree.size()).all(func(i): return ids[i].xf == plot.tree[i]), "木の形を分けても、番号と場所と大きさは置いた時のまま %d本" % trees.size())
	check(trees.all(func(t): return t.slots.size() == 2 and t.slots.all(func(m): return t.index < m.instance_count)) and plot.tree.map(Flora.form_of).any(func(v): return v == 0) and plot.tree.map(Flora.form_of).any(func(v): return v == 4), "森には若木も老木もある")
	check(p.chunks[key].things.size() == plot.tree.size() + plot.rock.size() and not plot.wild.is_empty(), "倒木は飾りで、壊せるものには数えない")
	var big: Array = plot.tree.filter(func(x): return x.basis.y.length() > 1.4 and p.ecotope(x.origin.normalized()) == Planet.Eco.FOREST and p.normal_at(x.origin.normalized()).dot(x.origin.normalized()) > .85)
	check(big.size() > 0 and big.all(func(x): return plot.wild.litter.any(func(q): return q.origin.distance_to(x.origin) < 1.5)) and plot.wild.fern.any(func(q): return q.origin.distance_to(big[0].origin) < 8), "落ち葉と下草は、大きな木の根もとに集まる")
	var fine := Vector4i(key.x, p.max_depth, key.z * 4, key.w * 4); var bare := func(w: Dictionary) -> bool: return plot.tree.all(func(x): return ["shrub", "sprout"].all(func(n): return w.get(n, []).all(func(q): return q.origin.distance_to(x.origin) > (2.6 if Flora.form_of(x) == 4 else .7) * x.basis.y.length())))
	check(bare.call(plot.wild) and range(16).all(func(i): var q := fine + Vector4i(0, 0, i % 4, i / 4); return bare.call(Flora.clear_of(p, p._build(q).wild, Vector3.ZERO, 0.0, q))), "大きな老木の幹に、低木や若木は重ならない")
	var zig := [Vector3.ZERO, Vector3(0, 1, 0), Vector3(1, 2, 0), Vector3(0, 3, 0)]; var way: Array = Flora.smooth(zig, [4.0, 3.0, 2.0, 1.0])[0]; var turn := func(l: Array) -> float: return range(1, l.size() - 1).map(func(i): return (l[i] - l[i - 1]).angle_to(l[i + 1] - l[i])).max()
	check(zig.all(func(q): return way.any(func(x): return x.distance_to(q) < .4)) and turn.call(way) < turn.call(zig) * .3, "間近の幹は、点のそばを通る曲線になり、折れて見えない")
	check(p.tree_forms.all(func(l): return l.all(func(m): return range(m.get_surface_count()).all(func(i): return m.surface_get_array_len(i) < m.surface_get_array_index_len(i)))), "木は頂点を共有して軽く描く")
	p._drop(key)
	daylight(p)
	title = "極地の天気"   # 吹雪は、地球の極地と氷河のあたりだけ
	check(p.glaciers.size() > 0 and range(p.glaciers.size()).all(func(i): return Heavens.frost(p, p.glaciers[i].normalized()) == 1) and Heavens.frost(p, Vector3.UP) == 1 and Heavens.frost(p, Vector3.DOWN) == 1, "極と、すべての氷河で凍てつく")
	eq(p.cities.filter(func(c): return Heavens.frost(p, c.center) >= .01).map(func(c): return c.title), [], "どの街にも、吹雪は出ない")
	showers(p)
	title = "生き物"
	# 生き物: 全種が組み立てられ、陸の種は水や街に、海の種は陸に入らないこと
	var names := {}
	for k in Species.TABLE:
		check(k in Themes.INFO, "生き物の表 " + k)
		for sp in Species.of(k):
			names[sp.id] = true
			var model: Node3D = sp.sculpt()
			var sk: Array = model.find_children("*", "Skeleton3D", true, false)
			check(sk.size() == 1 and sp.moves().keys().all(func(b): return sk[0].find_bone(b) >= 0), "体型 " + sp.name)
			model.free()
	check(names.size() == Species.total(), "種名の重複")
	for k in Themes.TOWNS: check(Species.TABLE.has(k), "生き物がいない: " + k)
	var fa := Fauna.new()
	var kinds := {}
	for spot in [Planet.latlon(50, 60), Planet.latlon(45, 50), Planet.latlon(0, -150), p.cities[2].center, Planet.latlon(50, 61)]:   # 終わりは、内陸の草の野。ノウサギに会うまで待つ
		for i in (900 if spot != Planet.latlon(50, 61) else 20000):
			if i and i % 900 == 0:   # 入れ替わりは少ないので、顔ぶれを選び直す
				if kinds.has("hop"): break
				fa.clear()
			fa.tick(p, spot * (p.R + p.ground(spot)), .05, i % 200 > 150)
			for c in fa.list:
				kinds[c.species.move] = true
				if c.pos.is_finite() and c.species.lives_at(p, c.pos.normalized()): continue
				check(false, "%s が入れない場所にいる" % c.species.name); break
		check((fa.list.size() > 8 or p.in_city(spot)) and fa.list.size() < Fauna.MAX + 4, "生き物の数 %d" % fa.list.size())
	check(kinds.has("walk") and kinds.has("swim") and kinds.has("fly") and kinds.has("hop"), "動き方 %s" % kinds)
	fa.clear()
	p.free()

# 幹と、枝葉のすべての形
func _forms(m: Mesh) -> Array: return m.get_meta("crowns").reduce(func(all, q): return all + q, [m])

func daylight(p: Planet) -> void:
	title = "どこでも日中"
	var high := func(up: Vector3, to: Vector3) -> float: return rad_to_deg(asin(up.dot(to)))
	var to0 := -p.body.pos.normalized(); var spread := range(4000).map(func(i: int) -> Vector3: var y := 1 - (i + .5) / 2000; return Vector3(cos(i * 2.39996) * sqrt(1 - y * y), y, sin(i * 2.39996) * sqrt(1 - y * y)))
	var heights := (spread + [to0, -to0]).map(func(up: Vector3) -> float: return high.call(up, Heavens.daylit(up, to0, true))); check(heights.min() > 34.9 and heights.max() < 62.1, "球のどこへ移っても、日は 35°から 62° %.1f %.1f" % [heights.min(), heights.max()])
	for way in [Vector3(0, 1, 0), Vector3(1, .2, .3), to0.cross(Vector3.UP)]:   # 球をひと回りする。日は跳ばず、街の中ほどの隔たりでは動かない
		var up: Vector3 = way.cross(Vector3(.4, .1, .7)).normalized(); var ax: Vector3 = way.normalized(); var sun := Heavens.daylit(up, to0, true); var most := 0.0; var still := 0; var step := 24.0 / p.R
		for i in int(TAU / step):
			up = up.rotated(ax, step).normalized(); var next := Heavens.daylit(up, sun); most = maxf(most, sun.angle_to(next)); still += int(next == sun); sun = next
			if high.call(up, sun) < 34.9 or high.call(up, sun) > 62.1: most = INF
		check(most < step * 2.5, "いちばん速い鳥で一周しても、日は跳ばない %.4f (1コマの移動 %.4f)" % [most, step]); print("  止まっていた割合 %.2f" % (still * step / TAU))
	for c in p.cities:   # 着いた街を歩き回る間、影は動かない
		var sun := Heavens.daylit(c.center, to0, true); check(range(12).all(func(i: int) -> bool: return Heavens.daylit(c.beside(i * TAU / 12, 120), sun) == sun), c.title + " を歩き回っても、日は止まっている")

func showers(p: Planet) -> void:
	title = "雨の割合"   # 晴れがふつうで、雨は 1 割ほど。湿った土地でも 2 割まで。着いてすぐには降らない
	var at: Array = p.cities.slice(0, 6).map(func(c): return [c.title, c.center]); var far := RandomNumberGenerator.new(); far.seed = 5
	while at.size() < 16:
		var d := Vector3(far.randfn(), far.randfn(), far.randfn()).normalized(); if p.natural_height(d) > p.sea + 2 and Heavens.frost(p, d) < .01: at.append(["野%d" % (at.size() - 5), d])
	seed(7); var sky := Heavens.new(); var share := []; var spell := []; var soon := 0
	for q in at:
		var n := 0; var run_ := 0; var hours := 24 * 3600
		for i in hours:
			if sky.shower(p, q[1] * p.R, 1.0) > .05: n += 1; run_ += 1
			elif run_: spell.append(run_); run_ = 0
		share.append(float(n) / hours); print("  %s 雨 %.1f%%" % [q[0], share[-1] * 100])
	var mean: float = share.reduce(func(a, b): return a + b) / share.size(); print("  平均 %.1f%%、一度に %.0f 秒" % [mean * 100, spell.reduce(func(a, b): return a + b) / float(spell.size())])
	check(mean > .05 and mean < .13 and share.max() < .2 and share.min() > .01, "雨は 1 割ほどで、どこでも 2 割まで。なくなりもしない %.3f %s" % [mean, share]); check(spell.min() > 80 and spell.max() < 115, "一度の雨の長さは変わらない %s %s" % [spell.min(), spell.max()])
	for i in 400:   # 街から街へ移り、着いて 1 分見回す
		sky.rain = 1; for k in 59: if sky.shower(p, at[i % 16][1] * p.R, 1.0) > 0 or sky.rain > 0: soon += 1
	eq(soon, 0, "移った先で、着いてすぐ雨にはならない"); sky.free(); var fresh := Heavens.new(); var wet := 0
	for k in 150: wet += int(fresh.shower(p, at[0][1] * p.R, 1.0) > 0)
	eq(wet, 0, "遊び始めは晴れている"); fresh.free()
