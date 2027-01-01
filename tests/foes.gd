extends "res://tests/magic.gd"
# 敵: 攻撃魔法が当たること、現れ方、攻め方、倒れ方。道具は magic.gd のものを使い、検査は別に走る

func run() -> void:
	await boot()
	m = g.magic
	earth = planet("地球")
	spot = meadow(earth, Planet.latlon(50, 60))
	await land(earth, spot)
	g.fauna.wait = 1e9
	await foes()

func foes() -> void:
	title = "敵"
	var mo := g.monsters
	await stand(spot * earth.R + spot.cross(Vector3.UP).normalized() * 90)
	check(await until(func():
		mo.wait = minf(mo.wait, .1)   # 選ぶ間だけ残す。出番を過ぎてから選ぶと、支度が済むまで待つ
		return not mo.list.is_empty(), 8), "街の外を歩くと現れる")
	mo.wait = 1e9
	for n in ["次元断裂", "暗黒太陽崩壊", "蒼穹貫光", "天断大刃", "千樹縛鎖", "万剣降臨", "岩塊崩落"]:
		var f := await foe("石番兵", 24)
		await cast(n)
		check(await until(func(): return f.hp < 1e6, 9), n + " が敵に当たる")
		await until(func(): return earth.get_children().filter(func(c): return c is Arcana.Stage).is_empty(), 12)
	for k in Monsters.KINDS.keys().slice(Monsters.HUGE):   # 巨体にも、出てくる距離から当たる
		for n in ["蒼穹貫光", "万剣降臨"]:
			var f := await foe(k, 110)
			if f is Lode: check(await until(func(): return f._s > f._len * .6, 20), "土の中から飛び出す"); await look(f.heart())
			await cast(n)
			check(await until(func(): return f.hp < 1e6, 9), "%s が %s に当たる" % [n, k])
			await until(func(): return earth.get_children().filter(func(c): return c is Arcana.Stage).is_empty(), 12)
	await stand(meadow(earth, Planet.latlon(45, 50)) * earth.R); await secs(1)   # 技でえぐれて段差だらけの土地を離れる
	var wolf := await foe("石番兵", 30); var far := wolf.pos.distance_to(here())
	await secs(20); check(wolf.pos.distance_to(here()) < far, "小さいものは、こちらへ近づく")   # 攻めないことは calm.gd、攻めるものは assault.gd が調べる
	var big: Monsters.Foe
	big = await foe("石番兵", 20); await cast("天断大刃"); await secs(.5); check(big.skin and big.lift > 0, "当てると体に傷みが出て、敵が跳ね上がる")
	await stand(meadow(earth, Planet.latlon(20, 30)) * earth.R)   # 技でえぐれていない土地で
	mo.clear()
	mo.rare = 0   # 場所ごとに何が出るかは haunts.gd
	mo.clear()
	var back := here(); await stand(Planet.latlon(0, -150) * earth.R)   # 太平洋のまんなかで
	for i in 100: mo.clear(); mo.ripe = "懸層岩"; mo.wait = -1; mo.tick(earth, here(), 0.0); if not mo.list.is_empty(): break
	check(mo.list.is_empty(), "海の上には、ふつうの敵は出ない")
	mo.rare = 1.0; mo.wait = 0; mo._ripen(earth, here().normalized()); check(mo.ripe != Monsters.VAST, "海のまんなかでは、規格外の巨体を選ばない")
	for i in 100: mo.clear(); mo.late = earth; mo.ripe = Monsters.VAST; mo.wait = -99; mo.tick(earth, here(), 0.0); if not mo.list.is_empty(): break   # 支度を待たずに出番にする
	check(mo.list.is_empty(), "海の上には、規格外の巨体も出ない"); mo.late = null
	await stand(meadow(earth, Planet.latlon(50, 90)) * earth.R); mo.wait = 0; mo._ripen(earth, here().normalized()); eq(mo.ripe, Monsters.VAST, "広い陸では、まれに、規格外の巨体を選ぶ")
	for i in 100: mo.clear(); mo.ripe = Monsters.VAST; mo.wait = -1; mo.tick(earth, here(), 0.0); if not mo.list.is_empty(): break
	var vast: Monsters.Foe = mo.list[0] if not mo.list.is_empty() else null
	check(vast and vast.kind == Monsters.VAST and vast.big() * vast.tall > 300 and vast.pos.distance_to(here()) > 500 and said("大地が山のように"), "規格外の巨体は、大地を盛り上げて遠くに立ち上がる")
	if vast:
		for m: ShaderMaterial in [vast.find_children("*", "MeshInstance3D", true, false)[0].get_surface_override_material(0), Shape.shader("rubble")]: check(not m.shader.code.contains("fog_disabled"), "遠くの巨体と、盛り上がる大地は、霞の中にある")
		var low := vast.position.length(); vast.tick(earth, here(), Monsters.RISE * .6); check(vast.position.length() > low + 100 and vast.held > 0, "立ち上がる間は、せり上がるだけで動かない")
		var rim := func(r: float) -> bool: return range(8).all(func(i): return earth.height((vast.pos + vast.fwd.rotated(vast.pos.normalized(), i * TAU / 8) * r).normalized()) > earth.sea)
		var float_ := func() -> float: return range(16).map(func(i): var at := vast.transform * Vector3(sin(i * TAU / 16) * 3.6, -.1, cos(i * TAU / 16) * 3.6); return at.length() - earth.R - earth.height(at.normalized())).max()   # 裾の先の芯が、いちばん高く浮いている所
		vast.tick(earth, here(), Monsters.RISE); check(float_.call() < 0, "裾は、低い側でも地面に埋まる (%.0f m。沈めた深さ %.0f m)" % [float_.call(), vast._deep])
		check(rim.call(Monsters.SKIRT), "立ち上がる所は、裾まで陸"); vast.held = 0; vast.born = 99; var from := vast.pos; var wet := [0, 0]
		for i in 4000: vast.tick(earth, back * -1, .5); for j in 2: if not rim.call([150.0, 400.0][j]): wet[j] += 1   # 海の向こうの人へ向かって歩き続ける
		check(float_.call() < 40, "歩いた先でも、裾は浮かない (%.0f m。沈めた深さ %.0f m)" % [float_.call(), vast._deep])
		check(wet[0] == 0 and wet[1] < 40 and vast.pos.distance_to(from) > 500, "海へは入らない (%.0f m 歩き、4000 回のうち、150 m 先が海だったのは %d 回、裾に近い 400 m 先は %d 回)" % [vast.pos.distance_to(from), wet[0], wet[1]])
	mo.rare = 0; mo.clear()
	# 盛り上がる大地の縁: 陸のいちばん急な斜面に置いても、低い側で浮かない
	var steep := Transform3D(); var most := 0.0; var dice := RandomNumberGenerator.new(); dice.seed = 5
	for i in 1500:
		var d := Vector3(dice.randfn(), dice.randfn(), dice.randfn()).normalized(); if earth.height(d) < earth.sea + 1: continue
		var to := Transform3D(Fx.toward(d).scaled_local(Vector3(536, 298, 536)), d * (earth.R + earth.ground(d) - 2)); var low: float = Array(Monsters._sag(earth, to)).max()
		if low > most: most = low; steep = to
	var hang := func(m: Mesh) -> float:   # いちばん外の並びが、地面からいちばん高く浮いている所
		var v: PackedVector3Array = m.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]; var n := roundi(sqrt(v.size())); var top := -INF
		for i in v.size(): if i < n or i >= n * (n - 1) or i % n in [0, n - 1]: top = maxf(top, v[i].length() - earth.R - earth.height(v[i].normalized()))
		return top
	var bare: float = hang.call(Monsters._sod(steep)); var mended: float = hang.call(Monsters._sod(steep, Monsters._sag(earth, steep)))
	check(bare > 0 and mended < 0, "盛り上がる大地の縁は、急な斜面の低い側でも浮かない (延ばす前 %.0f m、延ばした後 %.0f m)" % [bare, mended])
	check(hang.call(Monsters._sod(steep)) == bare, "延ばしても、元の形は変わらない")
	mo.clear(); await stand(back)
	mo.wait = 1e9; mo.clear()
	mo.clear(); await secs(3); var rock := await foe(Monsters.KINDS.keys().filter(func(n): return Monsters.KINDS[n][1] == "shroud")[0], 260); near_eq(rock.tall, 5.527, .01, "垂れる岩の層の背丈は変わらない")
	mo.clear(); await secs(3)
	var god := await foe(Monsters.BOSS, 300)
	m.imbue = 5; m._tint = Arcana.VOID; var g0: float = god.hp; g.monsters._hit(god, 10); m.imbue = 0
	check(g0 - god.hp >= 15 and said("弱点を突いた"), "弱点の力を宿して打つと 1.5 倍効く %s" % (g0 - god.hp))
	await secs(1.5); check(g.heavens.dread > .5, "巨神がいる間は空が暗む %s" % g.heavens.dread)
	god.hp = 1; g.monsters._hit(god, 10); check(god.dying >= 0 and said("巨神を討ち取った"), "巨神を倒すと、光の柱が天へ抜ける")
	Engine.time_scale = 1; await secs(1); mo.clear()
	big = await foe("懸層岩", 40); big.hp = 1e6; await cast("天断大刃"); await secs(.5)
	check(big.down > 0 and big.held > 0 and said("体勢を崩した"), "巨体は、大きく打たれると体勢を崩して動けなくなる")
	m.imbue = 0; var h2: float = big.hp; g.monsters._hit(big, 10); near_eq(h2 - big.hp, 15, .01, "崩れている間は 1.5 倍効く")
	m.chain = 0; m._chain_t = 0; await cast("天断大刃"); eq(m.chain, 0, "一発目は連携なし")
	await cast("蒼穹貫光"); eq(m.chain, 1, "違う技を続けると連携"); near_eq(m.power, Magic.POWER * 1.15 * 1.125, .01, "連携で威力が増す")
	await cast("蒼穹貫光"); eq(m.chain, 0, "同じ技を続けると連携は切れる")
	m._chain_t = 0; await frames(2)
	var trees := earth.things_near(here(), 300).filter(func(t): return t.kind == Fragile.TREE and not earth.scars.has(t.id) and t.pos().distance_to(here()) > 60)
	if not trees.is_empty():
		g.monsters.clear(); var stomper := g.monsters.spawn(earth, "懸層岩", trees[0].pos(), -g.walker.facing); stomper.hp = 1e6; stomper.slam = 1e9
		check(await until(func(): return earth.scars.has(trees[0].id), 14), "巨体は、行く手の木を踏み倒して進む")
	for s in g.get_tree().get_nodes_in_group("spell"): s.free()   # 降りつづける技が次の検査に混ざらないように
	big = await foe("懸層岩", 40); big.hp = 300; g.monsters._hit(big, 200)
	check(big.broke and said("外殻を砕いた"), "巨体を削ると外殻が砕ける")
	check(big.worn == 3 and big.find_children("*", "MeshInstance3D", true, false)[0].get_surface_override_material(0).get_shader_parameter("wear") > 3, "砕けた体は、殻が抜けて奥が光る %s" % big.worn)
	check(big.rage and said("怒り狂った"), "巨体は体力が4割を切ると怒り狂う")
	g.monsters.clear(); await secs(2)
	m.imbue = 0; await cast("岩塊崩落"); check(m.imbue > 11, "放った技の力がしばらく残る")
	g.monsters.clear(); await secs(2.5)
	await frames(2); var fog0: float = g.heavens.env.fog_density; g.heavens.gale = 1.0; await frames(2)
	check(g.heavens.env.fog_density > fog0 * 5, "砂嵐・吹雪のあいだは、すぐ先も霞む"); g.heavens.gale = 0; await frames(2)
	g.monsters.clear(); await secs(3); m._chain_t = 0; await frames(2)
	g.monsters.clear(); await secs(2)
	title = "敵"
	var nb := g.monsters.spawn(earth, "石番兵", (here() + g.walker.facing * 30).normalized() * earth.R, -g.walker.facing); await frames(3)
	check(nb.scale.x < .3 and nb.held > 0, "時空の歪みから出きるまでは、小さく、動かない %s" % nb.scale.x)
	var still := g.clock; await secs(.3); check(g.clock - still < .05, "敵が抜け出てくるあいだ、草も塵も止まる %s" % (g.clock - still))
	await secs(Monsters.EMERGE); still = g.clock; await secs(.3); check(g.clock - still > .2, "出きると、また動きだす %s" % (g.clock - still)); check(nb.scale.x > 2.5 and nb.held <= 0, "出きると元の大きさで動き出す %s" % nb.scale.x)
	for k in Monsters.KINDS:   # 透ける体は、後から描かれる裂け目に塗りつぶされる
		if k in [Monsters.VAST, "鉱脈蛇"]: continue   # 地面から出るもの
		mo.clear(); for n in earth.get_children(): if n is MeshInstance3D and n.material_override and n.material_override.shader.resource_path.ends_with("still.gdshader"): n.free()
		var out := g.monsters.spawn(earth, k, (here() + g.walker.facing * 130).normalized() * earth.R, -g.walker.facing)
		var gate := earth.get_children().filter(func(n): return n is MeshInstance3D and n.material_override is ShaderMaterial and n.material_override.shader.resource_path.ends_with("still.gdshader"))
		var body: MeshInstance3D = out.find_children("*", "MeshInstance3D", true, false)[0]
		check(gate.size() == 1 and range(body.mesh.get_surface_count()).all(func(i): return body.get_surface_override_material(i).render_priority > gate[0].material_override.render_priority), "%sの体は、裂け目より後に描かれて隠れない" % k)
	mo.clear(); await secs(2.2)
	wolf = await foe("石番兵", 12)
	wolf.hp = 1
	await look(wolf.heart()); await cast("天断大刃")
	check(await until(func(): return wolf.dying >= 0, 3) and said("モンスターを討伐"), "倒せる")
	await secs(1.5); check(mo.list.is_empty(), "倒れた敵は消える")
