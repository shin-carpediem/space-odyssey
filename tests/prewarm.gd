extends "res://tests/play.gd"
# 敵の描き方の支度: 始まりの画面で1つずつ済ませ、触れたらやめること。出ると決まった種類の分は、出る前に間をあけて済ませ、終わった物は描かれないこと
func run() -> void:
	await boot(); var w := Prewarm.new(Monsters.first()); var log := []; var dt := 1.0 / 60
	g.set_process(false)   # 本編の支度と混ぜない
	var roots := func(): return g.cam.get_children().filter(func(n): return n.get_class() == "Node3D" and n.scale.x < 1e-4)
	var had: int = roots.call().size(); var run := func(sec: float, waiting: bool, calm: bool):
		for i in int(sec * 60):
			var n: int = roots.call().size(); w.tick(g.cam, waiting, calm, dt)
			if roots.call().size() > n: log.append(i * dt)
			check(roots.call().filter(func(r): return r.visible).size() <= 1, "描くのは、一度に1つまで"); check(roots.call().all(func(r): return r.find_children("*", "GeometryInstance3D", true, false).all(func(q): return not q.layers & g.lamp.light_cull_mask)), "手もとの灯りは当たらない"); await process_frame
	title = "始まりの画面"
	await run.call(5.9, true, true); eq(log.size(), 0, "出てから6秒は始めない")
	await run.call(.6, true, true); check(log.size() >= 3, "続けて1つずつ %s" % [log]); var some := log.size()
	title = "触れた後"
	await run.call(3.0, false, true); eq(log.size(), some, "触れたら、やめる")
	var left := Monsters.steps(Monsters.VAST).filter(func(q): return not w._done.has(q[0])).size()
	check(left >= 3, "割って出る土の山は、まだ済んでいない"); log.clear(); w.want(Monsters.steps(Monsters.VAST)); await run.call(4.0, false, false); eq(log.size(), 0, "技や攻めの間は、始めない")
	await run.call(12.0, false, true); eq(log.size(), left, "次に出る種類の、まだ済んでいない分だけ")
	check(range(1, log.size()).all(func(i): return log[i] - log[i - 1] >= 1), "1秒以上あける %s" % [log]); check(w.ready(Monsters.steps(Monsters.VAST)), "済んだ")
	log.clear(); w.want(Monsters.steps(Monsters.VAST)); await run.call(4.0, false, true); eq(log.size(), 0, "同じ物は二度支度しない")
	check(roots.call().all(func(r): return not r.visible), "終わった物は描かれない")
	await run.call(1.0, true, true); check(log.size() > 0, "始まりの画面に戻れば、続きから")
	title = "立ち止まった時に"
	w._done.clear(); log.clear(); var home: Transform3D = g.cam.transform; var turn := [true]; var some_steps := Monsters.steps("懸層岩"); var need := some_steps.size() * Prewarm.EACH
	var walk := func(sec: float):
		for i in int(sec * 60):
			if turn[0]: g.cam.rotate_y(.01)
			await run.call(1.01 / 60, false, true)
	w.want(some_steps, need + 6); await walk.call(3.0); eq(log.size(), 0, "見回している間は、待つ")
	turn[0] = false; await walk.call(1.0); eq(log.size(), 1, "立ち止まれば、始める"); turn[0] = true; await walk.call(need + 2); check(w.ready(some_steps), "立ち止まらなくても、出る前に済む")
	title = "近づいている場所の物"
	w._done.clear(); log.clear(); var place := Prewarm.steps(Grotto.kit) + Prewarm.steps(Hoops.kit); eq(place.size(), 10, "中の面と、柱と、群れと、輪と、光の輪を、色と奥行きの2回ずつ")
	var with_mote := func() -> Node3D: var t := Node3D.new(); var b := MeshInstance3D.new(); b.mesh = BoxMesh.new(); b.material_override = Shape.shader("surface"); var c := CPUParticles3D.new(); c.mesh = BoxMesh.new(); c.material_override = b.material_override; t.add_child(b); t.add_child(c); return t
	var put := Node3D.new(); Prewarm._put(put, with_mote, [0], ""); var bits := put.get_child(0).get_children(); check(bits[0].mesh != null and bits[0].visible and bits[1].mesh != null and not bits[1].visible, "番でない粒は、形を外さずに隠す"); put.free()
	turn[0] = true; w.also(place); w.want(some_steps, need + 6); await walk.call(need + 6); check(w.ready(some_steps), "次に出る物が先"); await walk.call(place.size() * Prewarm.EACH + 2); check(w.ready(place), "後から頼んだ物に消されず、歩いていても済む")
	g.cam.transform = home
	title = "描き方を拾う"
	var names := func(steps: Array): return steps.map(func(q): return q[0])
	for k: String in Monsters.KINDS: check(Prewarm.steps(Monsters.sculpt.bind(k)).size() >= 3, k + " の肌を、表から拾う")
	eq(names.call(Monsters.steps("巨神")), names.call(Monsters.steps("苔巨神")), "同じ描き方は、同じ名"); check(names.call(Monsters.steps("巨神")) != names.call(Monsters.steps("泥甲獣")), "違う描き方は、違う名")
	var rubble := "%x" % Shape.shader("rubble").shader.code.hash()
	var with := func(k: String, part: String): return names.call(Monsters.steps(k)).filter(func(n): return n.begins_with(part))
	check(not with.call(Monsters.VAST, rubble).is_empty(), "山嶽が割って出る土の山の岩も入る")
	var top := Whorl.field(0); var dirt := Assault._dirt(g, planet("地球"), top * planet("地球").R, 1, 1.0, 1.0, top); check(dirt.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "一撃の土くれは影を落とさない")
	check(g.cam.get_node("warm_assault").get_children().any(func(n): return n is CPUParticles3D and n.mesh.material is ShaderMaterial and n.mesh.material.shader == dirt.mesh.surface_get_material(0).shader), "一撃の土くれの岩は、攻めの支度が粒で描いておく"); dirt.free()
	var clad := func(): var n := Monsters.sculpt("懸層岩"); var bit := Shape.speck(QuadMesh.new()); bit.material_override = Shape.shader("ice"); n.add_child(bit); return n
	eq(Prewarm.steps(clad).size(), Prewarm.steps(Monsters.sculpt.bind("懸層岩")).size() + 3, "体に付いた飾りの分も拾う")
	for make: Callable in [Peel.timber.bind(planet("地球")), Volley.debris]:
		for s in Prewarm.steps(make): var at := Node3D.new(); s[1].call(at); check(Prewarm._drawn(at).filter(func(n): return n.layers).all(func(n): return n.custom_aabb.has_surface()), "束の見本にも大きさがあり、本当に描かれる"); at.free()
	var face := Node3D.new(); Prewarm.steps(Peel.sample).filter(func(s): return s[0].ends_with(" 色"))[0][1].call(face); var on := Prewarm._drawn(face).filter(func(n): return n.layers)
	check(on.size() > 1 and on.all(func(n): return n.material_override.shader == on[0].material_override.shader), "同じ文の写しは、一つを使い回す"); face.free()
	title = "影の描き方が変わる時"
	var sun := g.heavens.sun; var mode := sun.directional_shadow_mode; var far := sun.directional_shadow_max_distance; g.prewarm._done["前の影"] = true; sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS; Controls.touch = true; g._fit_scale(); Controls.touch = false
	check(not g.prewarm._done.has("前の影"), "スマホの影に切りかわったら、支度をやり直す"); sun.directional_shadow_mode = mode; sun.directional_shadow_max_distance = far
	title = "体の外の物"
	var clod := "%x" % Shape.shader("clod").shader.code.hash(); var muck := "%x" % Shape.shader("muck").shader.code.hash()
	for k in ["鉱脈蛇", "赤鉄蛇", "泥甲獣", "草根獣"]: var got: Array = with.call(k, clod); check(got.size() == 2 and got[0].ends_with("色") and got[0].count("-") == 2 and with.call(k, muck).size() == (2 if Haunts.kind_of(k) == "泥甲獣" else 0), "%s の飛ばす物が、塊も粒も、色と奥行きの2回でそろう %s" % [k, got])
	var two := func():
		var n := Node3D.new()
		for m: Mesh in [Fx._keep("crumb", Clods._crumb), Fx._keep("clod", Clods._clod)]: var q := MeshInstance3D.new(); q.mesh = m; q.material_override = Shape.shader("clod"); n.add_child(q)
		return n
	var mixed := Node3D.new(); Prewarm.steps(two).back()[1].call(mixed); check(Prewarm._drawn(mixed).filter(func(n): return n.layers).size() == 2 and Prewarm.steps(two).size() == 3, "頂点の並びが違えば、同じ描き方でも両方を描く"); mixed.free()
	var apart := Prewarm.new(); apart._wait = 0; apart.also([["並びの違う二つ", func(to: Node3D): to.add_child(two.call())]]); while not apart._root: apart.tick(g.cam, false, true, dt); await process_frame
	check(apart._more.size() == 1 and not apart._done.has("並びの違う二つ"), "並びの違う物は、コマを分けて一つずつ描く"); for i in Prewarm.APART + 1: apart.tick(g.cam, false, true, dt)
	check(apart._more.is_empty() and apart._done.has("並びの違う二つ"), "みな描いてから、済んだことにする"); apart._root.free()
	apart = Prewarm.new(); var both := Prewarm.steps(two); apart._skip(both); eq(both.filter(func(s): return not apart._done.has(s[0])).map(func(s): return s[0].get_slice(" ", s[0].get_slice_count(" ") - 1)).filter(func(k): return k == "色"), [], "裏で組み立てるなら、色の分は省く"); check(not apart.ready(both), "奥行きと一緒に描く分は残る")
	apart._done.clear(); apart._skip(Volley.steps().filter(func(s): return s[0].ends_with(" 色"))); check(apart._done.is_empty(), "色の分しかない物は、省かない")
	check(not with.call("霜鉱蛇", "%x" % Shape.shader("bits").shader.code.hash()).is_empty(), "土地の姿は、体に付くものも支度する")
	title = "次に出る種類"
	var mo := g.monsters
	for k: String in Monsters.roaming() + [Monsters.VAST] + Haunts.FORMS.keys(): check((Monsters.steps(k).size() + 2) * Prewarm.EACH < Monsters.AHEAD, k + " の支度は、出る前に終わる")
	g.set_process(true); await land(planet("地球"), meadow(planet("地球"), Whorl.field(0))); var foot := (g.walker.pos - planet("地球").position).normalized(); var last := [""]
	check(await until(func(): var l := Monsters._loose(planet("地球"), foot); var same: bool = not l.is_empty() and l[0][0].count(" ") >= 2 and planet("地球").pending.is_empty() and planet("地球").done.is_empty() and planet("地球").stumps._wanted.is_empty() and planet("地球").stumps._making == null; last[0] = l[0][0] if same else ""; return same, 30), "近くに木と岩が並ぶ")
	# 抽選の三通りを、どれも必ず通す。[特別に大きいものを試す割合, そのうち捲土を試す割合]
	var rare := mo.rare; var turf := mo.turf
	for q: Array in [["ふつう", 0.0, 0.0], ["山の巨体", 1.0, 0.0], ["捲土", 1.0, 1.0]]: await chosen(mo, q, last[0])
	mo.rare = rare; mo.turf = turf; mo.clear(); mo.ripe = ""; mo._plan = null; mo.late = null
	await moved(mo)

# 選ぶのは、1 コマに少しずつ。大きいものは居場所も探すので、何コマかかるかは抽選で変わる。秒では区切らず、探し終えるまで待つ
func chosen(mo: Monsters, way: Array, wood: String) -> void:
	title = "次に出る種類 " + way[0]; mo.clear(); mo.ripe = ""; mo._plan = null; mo.late = null; mo.rare = way[1]; mo.turf = way[2]; mo.wait = Monsters.AHEAD - 1; var n := 0
	while mo.ripe == "" and (n < 2 or mo._look > 0 or mo._plan): await process_frame; n += 1
	var k := mo.ripe; print("%s: %s を %d コマで選んだ" % [title, k, n]); check(k != "", "少し前に選んでおく"); if k == "": return
	check((k in Monsters.GREAT) == (way[1] == 1.0 and mo._site != Vector3.ZERO), "抽選どおりのもの (%s)。大きいものは、居場所があった時だけ" % k)
	var cut := mo._need.filter(func(s: Array) -> bool: return s[0] == wood + " 折れた形"); check(cut.size() == 1 and mo._need.any(func(s: Array) -> bool: return s[0] == wood), "倒される木と岩も、丸ごとと折れた形を支度する"); if cut: var to := Node3D.new(); cut[0][1].call(to); check(to.get_child_count() > 0, "折れた形ができている"); to.free()
	mo.wait = 0; await until(func(): return not mo.list.is_empty() or mo.ripe != k, 3)
	check(mo.list.is_empty() or (mo.list[0].form if mo.list[0].form != "" else mo.list[0].kind) == k, "選んだものが出る")

# 支度の間に別の土地へ移ったら、選び直した物の支度が済むまで、1回だけ出番を延ばす
func moved(mo: Monsters) -> void:
	title = "土地が変わった時"; var p := planet("地球"); var at := g.walker.pos - p.position; var up := at.normalized(); mo.rare = 0; g.set_process(false)
	var away: String = Haunts.FORMS.keys().filter(func(k): return not Haunts.here(p, up, k))[0]; var home: String = Haunts.PLACES[Haunts.place(p, up)][0]
	var turn := func(dt: float): mo.tick(p, at, dt); return mo.list.is_empty()
	var move := func(): mo.clear(); mo.late = null; mo.ripe = away; mo.wait = -1; g.prewarm._done.clear(); return turn.call(0.0)
	check(move.call() and mo.ripe != away and Haunts.here(p, up, mo.ripe), "選び直す"); check(turn.call(1.0) and turn.call(5.0), "支度が済むまで、出ない")
	for s in mo._need: g.prewarm._done[s[0]] = true
	for i in 40:   # 向きによっては、街や遺構に近くて出られない
		if not turn.call(0.0): break
		mo.wait = -1; mo.ripe = home
	check(not mo.list.is_empty(), "支度が済めば、出る"); check(mo.late == null, "次の出番では、また1回延ばせる")
	move.call(); mo.ripe = away; for s in mo._need: g.prewarm._done[s[0]] = true
	turn.call(.1); check(mo.ripe == "", "もう一度移っても、二度は延ばさない")
	move.call(); turn.call(Monsters.AHEAD + 1); check(mo.ripe == "", "支度がいつまでも済まなくても、いつかは出る")
	mo.clear(); mo.late = null; mo.ripe = ""; mo.wait = -1; check(turn.call(0.0) and mo.late == p and mo.ripe != "", "鳥を降りてすぐ出番でも、支度の分だけ待つ")
	mo.clear(); mo.wait = 1e9; g.set_process(true)
