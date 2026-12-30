extends "res://tests/play.gd"
# 大技を続けて放っても、見えている地面と足の立つ高さが、どのコマでも食い違わず、一度に跳ばないこと
var earth: Planet

func run() -> void:
	await boot()
	earth = planet("地球"); var spot := meadow(earth, Planet.latlon(50, 60))
	await land(earth, spot); g.fauna.wait = 1e9
	await until(func(): return earth.pending.is_empty() and earth.done.is_empty() and earth.things_near(spot * earth.R, 200).size() > 5, 60)
	for slow in [1.0, 6.0]:   # 1コマ 1/60 秒と、混んだ機械の 1/10 秒
		title = "技の跡 (1コマ %.3f 秒)" % (slow / 60)
		Engine.time_scale = slow
		await stand(spot * earth.R); await look((spot + spot.cross(Vector3.UP).normalized() * .3).normalized() * earth.R)
		await watch(["巨星隕墜", "巨星隕墜", "暗黒太陽崩壊"], 13.0 / slow * 60, slow)
		check(earth.scars.craters["1:2"].size() >= 2, "地面がえぐれている %d" % earth.scars.craters["1:2"].size())
		await watch(["万象再生"], 12.0 / slow * 60, slow)
		check(earth.scars.craters["1:2"].is_empty() and absf(earth.dip(spot)) < .001, "再生で元の高さに戻る")
	Engine.time_scale = 1
	await shoal()
	await soak()
	await coast()
	await brooks()
	await rubble()
	await far()
	await swap()

# 浅い海に大穴をあけても、縁が海面の上に出て陸にならない。陸の穴の縁は、今までどおり盛り上がる
func shoal() -> void:
	title = "海の穴"
	const WIDE := 420.0
	var around := func(d: Vector3) -> Array: var side := d.cross(Vector3.UP).normalized(); return range(24).map(func(i): return (d + side.rotated(d, i * TAU / 24) * WIDE * 1.08 / earth.R).normalized())   # 縁がいちばん高くなる輪
	var spots := range(6000).map(func(i): return Vector3(sin(i * 1.7), cos(i * 2.3) * .7, sin(i * 3.1)).normalized())
	var shallow := func(q: Vector3) -> bool: var h := earth.natural_height(q); return h < earth.sea and h > earth.sea - 25
	var i := spots.find_custom(func(d): return shallow.call(d) and around.call(d).filter(shallow).size() >= 16); check(i >= 0, "浅い海がある")
	var at: Vector3 = spots[i]; var ring: Array = around.call(at).filter(shallow)
	earth.dig(at * earth.R, WIDE, WIDE * .3); check(await until(earth.still, 5) and earth.dip(at) < -100, "海の底がえぐれる")
	var out := ring.filter(func(q): return earth.height(q) >= earth.sea); check(ring.size() >= 16 and out.is_empty(), "浅い海の %d か所のうち、陸になった所 %d" % [ring.size(), out.size()])
	var land := meadow(earth, Planet.latlon(50, 60)); var high: Array = around.call(land).filter(func(q): return earth.natural_height(q) > earth.sea + Planet.SHORE)
	earth.dig(land * earth.R, WIDE, WIDE * .3); await until(earth.still, 5); var most: float = high.map(func(q): return earth.dip(q)).max(); check(not high.is_empty() and most > 25, "陸の穴の縁は盛り上がる %.0f m" % most)
	earth.fill(at * earth.R, 10); earth.fill(land * earth.R, 10); await until(earth.still, 5)

# 地面が沈んで水が入った所では、火が消える。水より上の火は燃えつづける
func soak() -> void:
	title = "水と火"
	var up := meadow(earth, Planet.latlon(50, 60)); var side := up.cross(Vector3.UP).normalized(); var burn := func() -> Array: return g.get_tree().get_nodes_in_group("fire").filter(func(n): return n.get_parent() == earth)
	for n in burn.call(): n.free()
	for i in 24: var d := (up + side.rotated(up, i * 2.4) * i * 40 / earth.R).normalized(); Fx.fire(earth, d * (earth.R + earth.ground(d) + .5), 3.0, 60.0, .1 * (i % 3))
	await frames(20); var lit: int = burn.call().size(); earth.dig(up * earth.R, 420, 220); await until(earth.still, 5); var left: Array = burn.call()
	check(lit == 24 and earth.height(up) < earth.sea and left.size() > 0 and left.size() < lit, "沈んだ所の火だけが消える %d から %d" % [lit, left.size()])
	check(left.all(func(n): return not earth.sunk(n.position)), "水の下に、燃えている火はない")
	Force.new(earth).fire(up * (earth.R + earth.height(up)), 3.0, 9.0); eq(burn.call().size(), left.size(), "水の底には、火が付かない")
	var kind := earth.body.type; earth.body.type = "lava"; Force.new(earth).fire(up * (earth.R + earth.height(up)), 3.0, 9.0); earth.fill(up * earth.R, 10); await frames(5); eq(burn.call().size(), left.size() + 1, "溶岩に沈んだ火は、燃えつづける"); earth.body.type = kind
	for n in burn.call(): n.free()
	await until(earth.still, 5)

# 海に落ちた物の波の輪は、岸で止まる
func coast() -> void:
	title = "波と岸"
	var spots := range(6000).map(func(i): return Vector3(sin(i * 1.7), cos(i * 2.3) * .7, sin(i * 3.1)).normalized()); var side := func(d: Vector3) -> int: return range(24).filter(func(i): return earth.height((d + d.cross(Vector3.UP).normalized().rotated(d, i * TAU / 24) * 400 / earth.R).normalized()) > earth.sea + 3).size()
	var i := spots.find_custom(func(d): return earth.height(d) < earth.sea - 8 and side.call(d) in range(8, 17)); check(i >= 0, "陸に近い海がある")
	var c := Crash.make(earth, spots[i] * (earth.R + earth.sea), 100, 576); await until(func(): return c._felt >= Crash.RAYS * 30, 8); var stop: Array = range(Crash.RAYS).filter(func(k): return c._shore[k] < 1e5)
	check(stop.size() >= 8 and stop.size() < Crash.RAYS, "陸のある向きだけで止まる %d / %d" % [stop.size(), Crash.RAYS])
	check(stop.all(func(k): return not c._dry(earth, k, c._shore[k]) and c._dry(earth, k, c._shore[k] + Crash.STEP / 8 + .01)), "ちょうど岸で止まる")
	c.free()

# 滝の上の川に落ちた物の波は、崖の縁の先の空へ出ない。そばの地面がえぐれても、川の外と崖の下の火は消えない
func brooks() -> void:
	title = "滝の上の川"
	for q: Falls.Site in earth.pools:
		var who: String = q.node.get_meta("name"); var f := q.form; var on := func(v: Vector2) -> Vector3: return (q.node.transform * Vector3(v.x, 0, v.y)).normalized()
		var z := f.front() - 75; var mid: Vector3 = on.call(Vector2(f._river(z).x, z)); var level := earth.water(mid)
		var c := Crash.make(earth, mid * (earth.R + level), 40, 400); check(c._shore.size() == Crash.RAYS, who + ": 上の川に落ちると、水しぶきと波が立つ")
		for i in Crash.RAYS * 30: c._feel(earth, 700)
		var over := range(c._shore.size()).filter(func(k): return range(0, int(minf(c._shore[k], 700)), 6).any(func(far): var a: float = k * TAU / Crash.RAYS; var d := (c.basis * Vector3(cos(a) * far, c.position.length(), sin(a) * far)).normalized(); return maxf(earth.water(d), earth.height(d)) < level - 8))
		check(over.is_empty(), who + ": 波は崖の縁の先の空へ出ない %s" % [over]); c.free()
		var dry := []; var wet := []; var lit := func(v: Vector2, to: Array) -> void: var d: Vector3 = on.call(v); var n := Node3D.new(); n.position = d * (earth.R + earth.height(d) + .5); to.append([n, v])
		for i in 8: var y := f.front() - 30 - i * 12; for side in [-1, 1]: lit.call(Vector2(f._river(y).x + side * (f._reach(y) + 6 + i * 4), y), dry)
		for i in 13: var a := (i - 6) * .08; lit.call(f.heart + Vector2(sin(a), cos(a)) * (f.edge(a) + 6), dry)
		for i in 6: var y := f.front() - 30 - i * 14; var v := Vector2(f._river(y).x, y); if earth.water(on.call(v)) > earth.height(on.call(v)) + .6: lit.call(v, wet)
		var still := func(n: Node3D) -> bool: return n.position.length() < earth.R + earth._still(n.position.normalized())
		check(dry.all(func(e): return earth.sunk(e[0].position) == still.call(e[0])), who + ": 川の外と崖の下の火は消えない %s" % [dry.filter(func(e): return earth.sunk(e[0].position) != still.call(e[0])).map(func(e): return e[1])])
		check(wet.size() > 2 and wet.all(func(e): return earth.sunk(e[0].position)), who + ": 川の中の火は消える")
		for e in dry + wet: e[0].free()

# 近景と遠景は、同じ中心から同じ距離で切り替わる。穴が動く間も、木が消えた後も
func swap() -> void:
	title = "近景と遠景"
	var up := meadow(earth, Planet.latlon(50, 60)); var side := up.cross(Vector3.UP).normalized()
	await stand(up * earth.R); await frames(5); await until(func(): return earth.pending.is_empty() and earth.done.is_empty(), 60)
	check(swaps() == "", "どの木と岩も、同じ所で切り替わる %s" % swaps())
	for c in earth.chunks.values(): for n in (c.props.get_children() if c.props else []): n.set_meta("box", n.multimesh.custom_aabb)   # 描画のない試験では get_aabb() が空なので、本物と同じ箱を渡しておく
	earth.dig((up * earth.R + side * 260).normalized() * earth.R, 200, 60); var bad := ""; var moved := false
	for i in 150: await process_frame; bad = bad if bad else swaps(); moved = moved or _shifted > 0
	check(moved and bad == "", "地面が動く間も、同じ所で切り替わる %s" % bad)
	await until(func(): return earth.still() and earth._trail.is_empty(), 10); var out := [0, 0]   # 動いたあとの足もとが、見る箱の外に出たもの / 数えたもの
	for c in earth.chunks.values():
		for n in (c.props.get_children() if c.props else []):
			if n.custom_aabb.has_volume(): for f in c.things: if n.multimesh == f.slots[0]: var o: Vector3 = f.at.origin; out[1] += 1; out[0] += int(not n.custom_aabb.grow(2).has_point(o + o.normalized() * earth.dip(o.normalized())))
	check(out[1] > 100 and out[0] == 0, "地面と一緒に動いた木と岩 %d のうち、見る箱から外れたもの %d" % [out[1], out[0]])
	earth.fill(up * earth.R, 2000); await until(earth.still, 5)

# 揃っていない組があれば、その様子。描く側に渡した箱を、近景・遠景・近くの影で比べる
var _shifted := 0
func swaps() -> String:
	var pairs := {"tree": 0, "rock": 0}; _shifted = 0
	for c in earth.chunks.values():
		if not c.props: continue
		var by := {}   # MultiMesh → それを描くもの
		for n in c.props.get_children(): by.get_or_add(n.multimesh, []).append(n)
		var seen := {}
		for f in c.things:
			if seen.has(f.slots[0]): continue
			seen[f.slots[0]] = true; pairs["tree" if f.kind == Fragile.TREE else "rock"] += 1
			var near: MultiMeshInstance3D = by[f.slots[0]][0]; var all: Array = by[f.slots[1]]; var box := func(n) -> AABB: return n.custom_aabb if n.custom_aabb.has_volume() else n.multimesh.custom_aabb
			var mid: Vector3 = box.call(near).get_center(); _shifted += int(near.custom_aabb.has_volume())
			for n in all:
				if not box.call(near).has_volume() or not box.call(n).get_center().is_equal_approx(mid) or near.visibility_range_end != maxf(n.visibility_range_begin, n.visibility_range_end): return "%s %s %s" % [f.id, box.call(near), box.call(n)]
	return "" if pairs.tree > 20 and pairs.rock > 20 else "組が足りない %s" % pairs

# 遠くの穴は草木に伝えず、近づけば伝わる
func far() -> void:
	title = "遠くの穴"
	var up := (g.walker.pos - earth.position).normalized(); var side := up.cross(Vector3.UP).normalized()
	for i in 16: earth.dig(up.rotated(side, .5 + i * .15) * earth.R, 200, 40)
	await until(earth.still, 5); await frames(2)
	check(earth._close.is_empty() and earth.plants.all(func(m): return m.get_shader_parameter("dent_n") == 0) and earth.mat.get_shader_parameter("dent_n") == 16, "離れた穴は、地面にだけ伝わる %d" % earth._close.size())
	var worst := 0.0
	for i in 60: await stand(up.rotated(side, i * .02) * earth.R); worst = maxf(worst, mismatch())   # 穴の間を 80 m ずつ飛び移る
	check(not earth._close.is_empty() and worst < .05, "近づけば草木にも伝わる %d (ずれ 最大 %.3f m)" % [earth._close.size(), worst])
	earth.fill(up * earth.R, 20000); await until(earth.still, 5); await frames(2)
	check(earth.craters.is_empty() and earth._close.is_empty() and earth.plants.all(func(m): return m.get_shader_parameter("dent_n") == 0), "埋めれば、伝える穴もなくなる")

# 瓦礫は、動く間も済んだ後も、その場の高さをじかに計算した所にある。動いている間に崩れた建物の瓦礫も
func rubble() -> void:
	title = "瓦礫"
	var c := earth.cities[0]; await stand(c.at(100, 17).origin); await until(func(): return not c.people.is_empty(), 5)
	var all: Array = c.things.filter(func(f): return f.kind == Fragile.BUILDING); var at := c.at(c.radius + 200, 0).origin.normalized() * earth.R
	for f in all.slice(0, 60): earth.set_broken(f, true)
	var low := func() -> float: return c._rubble.values().map(func(n): var d: Vector3 = n.position.normalized(); return absf(n.position.length() - earth.R - earth.natural_height(d) - earth.dip(d)) if n.visible == (earth.height(d) > earth.sea - 1) else 1e9).max()
	var was: Array = c._rubble.values().map(func(n): return n.position.length()); var worst := 0.0
	earth.dig(at, 200, 60); earth.dig(c.center * earth.R, 90, 20)
	for i in 180:
		if i == 40: for f in all.slice(60, 90): earth.set_broken(f, true)
		if i == 70: earth.dig(at, 200, 30)   # 動いている途中で、もう一つ
		await process_frame; worst = maxf(worst, low.call())
	await until(earth.still, 5); await frames(2)
	check(c._rubble.size() >= 80 and worst < .005 and low.call() < .005, "地面と一緒に動く %d 個 (ずれ 最大 %.4f m)" % [c._rubble.size(), worst])
	check(range(was.size()).any(func(i): return absf(c._rubble.values()[i].position.length() - was[i]) > 5), "えぐれた分だけ動いている")
	earth.fill(at, 2000); await until(earth.still, 5); await frames(2)
	check(range(was.size()).all(func(i): return absf(c._rubble.values()[i].position.length() - was[i]) < .005), "埋まれば元の高さに戻る")
	for f in all.slice(0, 90): earth.set_broken(f, false)

# 技を続けて放ち、1コマずつ、見える地面・足もと・まわりのものを比べる
func watch(names: Array, n: float, slow: float) -> void:
	var up: Vector3 = (g.walker.pos - earth.position).normalized(); var side := up.cross(Vector3.UP).normalized()
	var foe := g.monsters.spawn(earth, Monsters.KINDS.keys()[0], (up * earth.R - side * 30).normalized() * (earth.R + earth.height((up * earth.R - side * 30).normalized())), side)
	var door: MeshInstance3D = earth.doors[0]; var home := door.transform
	var dd := (up * earth.R + side * 20).normalized(); door.transform = Transform3D(Basis(dd.cross(side).cross(dd).normalized(), dd, dd.cross(side).cross(dd).normalized().cross(dd)), dd * (earth.R + earth.height(dd)))
	var trees := earth.things_near(up * earth.R, 260).filter(func(f): return not g.progress.scars.has(f.id)).slice(0, 12)
	var last := {}; var worst := {}; var gap := 0.0; var off := {}; var longest := 0
	for i in int(n):
		if i % int(40.0 / slow + 1) == 0 and not names.is_empty():
			g.magic.current = g.magic.spells.filter(func(s): return s.name == names[0])[0]; names.pop_front(); await tap(KEY_Q)
		g.walker.vel = Vector3.ZERO
		foe.hp = 1e9
		var t0 := Time.get_ticks_usec(); await process_frame; longest = maxi(longest, Time.get_ticks_usec() - t0)
		gap = maxf(gap, mismatch())
		var now := {"足もと": g.walker.pos - earth.position, "敵": foe.pos, "船": g.ship.position - earth.position, "扉": door.position}
		for j in trees.size(): now["木%d" % j] = trees[j].pos()
		for k in now:
			if last.has(k): worst[k] = maxf(worst.get(k, 0.0), absf(now[k].length() - last[k].length()))
			off[k] = maxf(off.get(k, 0.0), absf(now[k].length() - earth.R - earth.ground(now[k].normalized())))
		last = now
	print("    食い違い %.3f m  浮き沈み %s  1コマの動き %s  最長 %.1f ms" % [gap, off.keys().map(func(k): return "%s %.2f" % [k, off[k]]), worst.keys().map(func(k): return "%s %.2f" % [k, worst[k]]), longest / 1000.0])
	check(gap < .05, "見える地面と、立つ高さが同じ (最大 %.2f m)" % gap)
	check(worst.values().max() < 2.5, "足もともまわりのものも、一コマで跳ばない %s" % [worst])
	check(off.values().max() < 2.5, "木も扉も船も、地面に付いている %s" % [off])
	door.transform = home; g.monsters.clear()

# 見えている地形の頂点の高さと height() の差のうち、足もとから 1500 m 以内で最大のもの。頂点は描くときに dent.gdshaderinc が動かすので、渡した値から同じ式で求める
var _seen := {}
func mismatch() -> float:
	var me := g.walker.pos - earth.position; var most := 0.0
	var n = earth.mat.get_shader_parameter("dent_n"); var at = earth.mat.get_shader_parameter("dent"); var deep = earth.mat.get_shader_parameter("dent_d"); var shore: float = earth.mat.get_shader_parameter("dent_sea")
	var held = earth.mat.get_shader_parameter("held"); var kept = earth.mat.get_shader_parameter("dent_k")   # 穴が及ばなかった街 (守りの円)
	for c in earth.chunks.values():   # 描いている草木には、そこへ届く穴がすべて伝わっている
		if c.props and c.props.visible: for w in [Vector3.ZERO, Vector3.ONE, -Vector3.ONE]: var u: Vector3 = (c.base + w * c.size * .5).normalized(); most = maxf(most, absf(earth.dip(u) - earth.dip(u, earth._close)))
	for c in earth.chunks.values():
		if not c.mi.visible or c.center.distance_to(me) > 1500: continue
		var id: int = c.mi.get_instance_id()
		if not _seen.has(id):
			var v: PackedVector3Array = c.mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]; _seen[id] = [v[5 * Planet.W + 5], v[13 * Planet.W + 13], v[21 * Planet.W + 8]]
		for v in _seen[id]:
			var d: Vector3 = v.normalized(); var h: float = v.length() - earth.R
			for i in (n if n else 0):
				var q: float = d.distance_to(Vector3(at[i].x, at[i].y, at[i].z)) * earth.R / at[i].w
				if q >= 1.7: continue
				var left := 1.0
				for j in (held.size() if held and kept[i] else 0): if kept[i] & (1 << j): left *= smoothstep(0.0, 1.0, (d.distance_to(Vector3(held[j].x, held[j].y, held[j].z)) * earth.R - held[j].w - 4) / maxf(12, at[i].w * .2))
				var by: float = deep[i] * (.24 * exp(-pow((q - 1.08) / .22, 2)) - maxf(0, 1 - q * q))
				if by > 0: by *= smoothstep(shore, shore + 20, v.length() - earth.R)   # 海の中では、縁は盛り上がらない
				h += by * left
			most = maxf(most, absf(h - earth.height(d)))
	return most
