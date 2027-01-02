extends "res://tests/magic.gd"
# 壊す技が、範囲にかかった所だけを壊すこと。自然遺産は欠けるだけで、元の姿が残り、回復の技で戻ること (world/wounds.gd)
const BREAKERS := ["天断大刃", "光矢奔流", "万剣降臨", "次元断裂", "千樹縛鎖", "岩塊崩落", "暗黒太陽崩壊", "巨星隕墜"]
var w: Wounds

func run() -> void:
	await boot(); m = g.magic; earth = planet("地球"); w = earth.grand; g.fauna.wait = 1e9; g.monsters.wait = 1e9
	await heritage(); await marvel()

func host(what: String) -> Breakage.Host: return w.hosts.get(w.name_of(what), w.hosts.get(w.name_of(what + "/2")))   # /2: 形を作り直した遺産
func calm() -> void:   # 欠けた形は裏の糸が作るので、早回しのゲームの中のコマの数でなく、実際の時間で待つ
	var late := Time.get_ticks_msec() + 60000
	while Time.get_ticks_msec() < late and not (get_nodes_in_group("spell").is_empty() and get_nodes_in_group("meteor").is_empty() and w._busy.is_empty()): OS.delay_msec(1); await process_frame
func whole() -> void: await calm(); w.heal(here(), 3000, 0); w.heal(here(), 3000, 1); await calm()

func wonder(who: String) -> MeshInstance3D: return earth.wonders.filter(func(q): return q.get_meta("name") == who)[0]
func batter(who: String, names: Array) -> void:
	var h := host("wonder:" + who); var n := wonder(who); var mesh := n.mesh; var up := n.position.normalized(); var side := up.cross(Vector3(.3, .8, .5)).normalized(); var box := mesh.get_aabb(); var r: float = n.get_meta("r")
	if g.near != earth or not g.on_foot(): await land(earth, (n.position + side * 190).normalized())
	for name: String in names:
		await stand(n.position + side * (900 if name == "巨星隕墜" else 170)); await until(func(): return h.solid != null and h.task < 0, 10); await look(n.position + side * 50 + up * 20)
		var n0 := m.casts; await cast(name); check(m.casts == n0 + 1 or await until(func(): return m.casts > n0, 3), "%s を放てる %s" % [name, g.hud.msgs])
		var bitten := func() -> bool: w.settle(true); return not h.bites.is_empty() and h.task < 0   # 裏の糸の削りは、終わるまで待つ。画面なしではコマが一気に進み、遅い機械では、秒数の内に終わらない
		check(await until(bitten, 12), "%s で欠ける" % name); await calm(); await until(earth.still, 5)   # 穴は、二秒ほどかけて沈む
		var got := n.mesh.get_aabb(); var deep: float = h.bites.map(func(q): return q[1] * q[3].length()).max() if h.bites else 0.0
		check(n.mesh != mesh and got.size.y > box.size.y * .85 and got.size.x > box.size.x * .9 and deep < box.size.y * .4, "%s でも、形の大半は残る (欠け %d、深さ %.1f m)" % [name, h.bites.size(), deep])
		check(range(24).all(func(i): return absf(earth.dip((n.position + side.rotated(up, i * TAU / 24) * r).normalized())) < .5), "%s の穴で、岩が宙に浮かない" % name)
		if name == "巨星隕墜": check(range(24).any(func(i): return earth.dip((n.position + side.rotated(up, i * TAU / 24) * (r + 200)).normalized()) < -15), "それでも、まわりの大地は深くえぐれる")
		else: check(w.hosts.values().all(func(q): return q == h or q.bites.is_empty()), "%s は、範囲の外の物を壊さない" % name)
		await whole(); check(n.mesh == mesh, "戻る"); earth.fill(n.position, 3000, .1); await until(earth.still, 5)

func heritage() -> void:
	title = "自然遺産"
	await batter("サガルマータ", BREAKERS.slice(0, 7)); await batter("ロス・グラシアレス", ["巨星隕墜"])   # 隕石は、遺構から遠い所でだけ落とせる
	title = "巨木の森"; var grove := host("wonder:レッドウッド/2"); var tree := wonder("レッドウッド"); var bark := tree.mesh; var core: PackedVector3Array = bark.get_meta("core"); var sky := tree.position.normalized()
	await stand(tree.position + sky.cross(Vector3(.3, .8, .5)).normalized() * 170); await until(func(): return grove.solid != null and grove.task < 0, 10)   # 形は、近くにいる時だけ作られる
	for i in 24: w.strike(tree.position + sky * (6 + i * 37 % 60) + tree.basis.x.rotated(sky, i * 2.4) * 30, 70); await calm(); await until(func(): return grove.task < 0, 12)
	check(core.size() > 3000 and tree.mesh != bark and grove.chunks.size() > 12, "四方から当てつづけると、いくつも欠ける (芯 %d、欠け %d、抜けた形 %d)" % [core.size(), grove.bites.size(), grove.chunks.size()])
	var gone := 0
	for q in core: if Breakage._within(grove.chunks, grove.at * q): gone += 1
	check(gone == 0, "幹も太い枝も芯が残り、上の枝葉が宙に残らない (抜けた芯 %d / %d)" % [gone, core.size()])
	var also := grove.also; var fell := also._shown.keys(); var laid := fell.filter(func(i): return also._shown[i] is Transform3D); var left := 0
	for t in 10:   # 落ちた枝の葉が、宙に残っていない
		if also._kids[t * 3].mesh.get_surface_count() < 2: continue   # 葉がみな落ちた木
		var a := also._kids[t * 3].mesh.surface_get_arrays(1); for i in also._held(Grove._roots(a, .94), PackedInt32Array(fell.filter(func(i): return also._of(i) == t)), true): left += int(i >= 0)
	check(fell.size() > 200 and laid.size() > 40 and left == 0, "欠けのまわりの枝が、葉ごと落ちて、根もとに横たわる (落ちた枝 %d、横たわる枝 %d、宙に残る葉 %d)" % [fell.size(), laid.size(), left])
	var toppled := fell.filter(func(i): return i < 0); var stem: Array = also._kids[-2].mesh.surface_get_arrays(0); var lead: PackedVector3Array = stem[Mesh.ARRAY_VERTEX]; var used := Array(stem[Mesh.ARRAY_INDEX])
	check(toppled.size() > 0 and toppled.all(func(i): return also._shown[i] is Transform3D and range(0, used.size(), 3).all(func(j): return not also._young(-1 - i, (lead[used[j]] + lead[used[j + 1]] + lead[used[j + 2]]) / 3))), "枝がほとんど落ちた木は、若い梢も倒れて横たわる (%d 本)" % toppled.size())
	var low := laid.filter(func(i): var top: Vector3 = tree.transform * (also._shown[i] * also._way(i)[1]); return absf(top.length() - earth.R - earth.natural_height(top.normalized())) > 3); eq(low.size(), 0, "横たわる枝は、地面の上にある")
	var leaves := func(q: Grove) -> Array: return q._kids.map(func(k): return range(k.mesh.get_surface_count()).map(func(i): return k.mesh.surface_get_array_index_len(i)))
	var note: Array = w.log[grove.id].duplicate(true); var torn: Array = leaves.call(also)
	await whole(); check(tree.mesh == bark and also._shown.is_empty() and range(also._kids.size()).all(func(k): return also._kids[k].mesh == also._whole[k]), "森も、枝も戻る")
	also._bed.free(); w.log[grove.id] = note.duplicate(true); var next := Wounds.new(earth); root.add_child(next); next.settle(true); var again: Grove = next.hosts[grove.id].also   # 欠けた森のあるセーブを開く
	check(leaves.call(again) == torn and w.log[grove.id] == note, "セーブを開き直しても、同じ枝が落ちていて、記録も変わらない (落ちた枝 %d / %d)" % [again._shown.size(), fell.size()])
	again.show([], false); next.queue_free(); earth.healers.pop_back(); w.log.erase(grove.id); tree.mesh = bark
	title = "溶岩"; var fire := host("wonder:キリマンジャロ"); var hill := wonder("キリマンジャロ"); var whole_ := hill.mesh
	await stand(hill.position + hill.basis.x * 230); await until(func(): return fire.solid != null and fire.task < 0, 10)
	for i in 12: w.strike(hill.transform * (Vector3(cos(i * 2.4), 0, sin(i * 2.4)) * (30 + i * 6) + Vector3.UP * (120 - i * 9)), 70); await calm()
	await until(func(): return fire.task < 0, 12); check(hill.mesh != whole_ and fire.chunks.size() > 4 and hill.mesh.get_aabb().size.y > whole_.get_aabb().size.y * .85, "溶岩の山も欠けるだけで、形は残る (欠け %d)" % fire.chunks.size())
	check(range(hill.mesh.get_surface_count()).all(func(i): return hill.mesh.surface_get_material(i) != null), "割れ口に材質がある"); await whole(); check(hill.mesh == whole_, "溶岩も戻る")
	var wall := host("wonder:ロス・グラシアレス"); var ice := wonder("ロス・グラシアレス")
	for i in 6: w.hit(ice.transform * Vector3(54, 2, (i - 2.5) * 12), 60); await calm()   # 壁のふもと
	check(wall.bites.size() > 5, "氷の壁のふもとが欠ける %d" % wall.bites.size()); eq(holes(wall, ice), 0, "敷いてある土砂に、穴はあかない"); await whole()
	var h := host("wonder:サガルマータ"); var n := wonder("サガルマータ"); var up := n.position.normalized(); var side := up.cross(Vector3(.3, .8, .5)).normalized(); var mesh := n.mesh
	title = "狙い"; await stand(n.position + side * 170); var eye := here() + up * 1.7; var seen := earth.raycast(eye, (n.position + up * 20 - eye).normalized(), 400); check(seen != Vector3.INF and seen.distance_to(n.position) > 40, "狙いの線は、見えている岩に当たる")
	title = "守られた所"; var on_face := (n.position + side * 70).normalized(); earth.grand.strike(on_face * earth.rocks.under(on_face), 40, func(_d): return true); await calm(); check(h.bites.is_empty(), "守りの円の中は欠けない")
	title = "欠けた所に立つ人"; var on := func() -> bool: var at := here(); var foot := earth.R + earth.ground(at.normalized(), at.length() + .3); return absf(at.length() - foot) < .4 and not earth.sunken(at)   # 面の上にいて、岩に埋もれていない
	for k in 3:   # 頂の近く、中ほど、壁の外の足もと
		var out: float = [10, 60, 160][k]; while k == 2 and earth.solid((n.position + side.rotated(up, k * 2.0) * (out - 5)).normalized()) < earth.height((n.position + side.rotated(up, k * 2.0) * (out - 5)).normalized()) + 2: out -= 2
		await stand(n.position + side.rotated(up, k * 2.0) * out); await until(func(): return g.walker.grounded, 5); w.strike(here() + up * 2, 40); await calm(); await secs(3)
		check(not h.bites.is_empty(), "%d: 足もとが欠ける" % k); check(on.call(), "%d: 足もとが欠けても、割れ口か地面の上に立つ %.2f" % [k, here().length() - earth.R - earth.ground(here().normalized(), here().length() + .3)])
		var b: Array = h.bites[0]; var wide: float = b[1]; var across := up.cross(b[3]).normalized() if up.cross(b[3]).length() > .1 else side; var spot: Vector3 = b[0] - across * wide * 1.6; var floor_ := func(d: Vector3, foot: float) -> float: return earth.R + earth.solid(d, foot)
		spot = spot.normalized() * float(floor_.call(spot.normalized(), INF)); var from := spot; var grip := Vector3.ZERO; var held := 0; var sunk := 0   # 穴の縁から縁へ、まっすぐ渡る
		for i in 4000:
			var got := Footing.stride(spot, across.slide(spot.normalized()).normalized() * .12, floor_, true, false, grip); held += int(spot.distance_to(got[0]) < .01); spot = got[0]; grip = got[1]; sunk += int(floor_.call(spot.normalized(), spot.length() + .3 - (Footing.HEAD if grip else 0.0)) > spot.length() + .4)   # 手をかけて張り出しの下を伝う間は、頭がつかえてもよい。足は岩に入らない
			if (spot - from).dot(across) > wide * 3.2: break
		check((spot - from).dot(across) > wide * 3.2 and held < 30 and sunk < 60, "%d: 穴の縁を越えて渡れる %.1f / %.1f m、止まった %d、埋まった %d" % [k, (spot - from).dot(across), wide * 3.2, held, sunk])
		w.heal(here(), 3000, 0); w.heal(here(), 3000, 1); await calm(); await secs(3); check(n.mesh == mesh and on.call(), "%d: 戻っても、岩の中に残らない %.2f" % [k, here().length() - earth.R - earth.ground(here().normalized(), here().length() + .3)])
	title = "滝の崖"; var f := earth.pools[0].node; h = host("wonder:" + f.get_meta("name")); mesh = f.mesh; check(range(mesh.get_surface_count()).all(func(i): return f.get_surface_override_material(i) == null and mesh.surface_get_material(i) != null), "材質は、形の側が持つ")
	w.strike(f.transform * (mesh.get_aabb().get_center() + Vector3.UP * mesh.get_aabb().size.y * .2), 60); await until(func(): w.settle(true); return not h.bites.is_empty() and w._busy.is_empty()); await calm(); check(not h.bites.is_empty() and f.mesh != mesh and f.mesh.get_aabb().size.y > mesh.get_aabb().size.y * .85, "崖も、一部だけが欠ける %d" % h.bites.size())
	for who: String in ["イグアスの滝"]:   # 上の川
		h = host("wonder:" + who); f = wonder(who); var high: float = f.mesh.get_aabb().end.y; var far: float = f.get_meta("r")
		for i in 6: w.hit(f.transform * Vector3(sin(i * 2.4) * far * .8, high * (.95 if i % 2 == 0 else .6), far * .4), 60); await calm()
		check(h.bites.size() > 5, "%s に何度も当てる %d" % [who, h.bites.size()]); eq(bare(h), 0, "%s の土手にもぐっていた水が、欠けた所で宙に出ない" % who)

# 氷の壁の前に敷いた土砂のうち、欠けに入った所の数
func holes(h: Breakage.Host, n: MeshInstance3D) -> int:
	var out := 0
	for x in range(40, 80, 3): for z in range(-45, 46, 3): var d := (n.transform * Vector3(x, 0, z)).normalized(); out += int(h.chunks.any(func(c): return Cut.within(c, d * (earth.R + earth.natural_height(d) + .6))))
	return out

# 岩の中にあったのに、欠けて外へ出た、水の面の点の数
func bare(h: Breakage.Host) -> int:
	var c := h.solid.cover; var bad := 0
	for i in range(0, c.size(), 3):
		if absf((c[i + 1] - c[i]).cross(c[i + 2] - c[i]).normalized().y) <= .7 or not h.bites.any(func(b): return b[0].distance_to(h.at * c[i]) < b[1] * 2 + 8): continue
		for u: Vector3 in [Vector3(1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, 1), Vector3(.5, .5, 0), Vector3(0, .5, .5), Vector3(.5, 0, .5), Vector3(.34, .33, .33)]:
			var q := c[i] * u.x + c[i + 1] * u.y + c[i + 2] * u.z
			if h.chunks.any(func(k): return Cut.within(k, h.at * q)) and h.solid.inside(q) >= 0: bad += 1
	return bad

# ほかの星の異物。同じ名の三つが別々に欠け、回りつづける歯車では、欠けも一緒に回る
func marvel() -> void:
	title = "異物"; var p := planet("金星"); var b := p.grand; var ids := b.hosts.keys().filter(func(id): return id.contains("wonder:"))
	check(ids.size() == p.wonders.size() * 3 and b._spun.size() == p.wonders.size() * 2, "三つの異物と、その歯車が、別々に載っている %s" % [ids])
	var h: Breakage.Host = b._spun[0][0]; var n: MeshInstance3D = b._spun[0][1]; var mesh := n.mesh; b._turn(); var edge: Vector3 = range(12).map(func(i): return h.at * Vector3(88, 0, 0).rotated(Vector3.UP, i * TAU / 12)).reduce(func(a, c): return a if a.length() > c.length() else c); b.strike(edge, 20)   # 回るので、縁の決まった点は土の中に来ることがある。いちばん高い所へ
	check(await until(func(): return h.task < 0 and not h.bites.is_empty(), 20) and n.mesh != mesh, "回る歯車が欠ける")
	if h.bites.is_empty(): return
	var into := h.at.affine_inverse(); var was: Vector3 = into * h.bites[0][0]; p.wonders[0].visible = true; Marvels.turn(p, 2, []); b._turn(); var now: Vector3 = h.at.affine_inverse() * h.bites[0][0]
	check(was.distance_to(now) < .1 and not h.at.is_equal_approx(into.affine_inverse()), "欠けは、歯車と一緒に回る"); check(range(3, b._spun.size()).all(func(i): return b._spun[i][0].bites.is_empty()), "ほかの場所の異物は、欠けない")
	b.heal(edge, 200, 0); b.heal(edge, 200, 1); check(h.bites.is_empty() and n.mesh == mesh, "戻る")
	title = "細い棒"; var rod := BoxMesh.new(); rod.size = Vector3(4, 60, 4); rod.material = Themes.mat(Color.GRAY, 0, 0, .9, 4); var hold := Breakage.new(); root.add_child(hold)   # 細い脚の端の面に当たっても、長さを厚みと取り違えて、大きく断ち切らない
	h = hold.add("棒", rod, Transform3D(Basis(), Vector3(0, 1000, 0)), func(_m): pass, 17); h.slim = true
	for i in 6: hold.hit(Vector3(cos(i) * 3, 1034, sin(i) * 3), 70); await until(func(): return h.task < 0 and h.hits.is_empty(), 20)
	check(not h.bites.is_empty() and h.bites.all(func(q): return q[1] < 4.5), "端の欠けは、棒の太さに見合う %s" % [h.bites.map(func(q): return snappedf(q[1], .1))]); hold.queue_free()
