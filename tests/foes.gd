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
		mo.wait = minf(mo.wait, 0)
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
			await cast(n)
			check(await until(func(): return f.hp < 1e6, 9), "%s が %s に当たる" % [n, k])
			await until(func(): return earth.get_children().filter(func(c): return c is Arcana.Stage).is_empty(), 12)
	await stand(meadow(earth, Planet.latlon(45, 50)) * earth.R); await secs(1)   # 技でえぐれて段差だらけの土地を離れる
	var wolf := await foe("石番兵", 12); wolf.bite = 0; wolf.slam = 0
	var far := wolf.pos.distance_to(here())
	check(not await until(func(): return wolf.bite > 0 or wolf.slam > 0, 20), "小さい敵は、そばに長くいても、噛みつきも大技も出さない")
	check(wolf.pos.distance_to(here()) < far, "こちらへ近づく")
	var big := await foe("懸層岩", 30); big.bite = 0
	check(await until(func(): return big.bite > 1, 12), "巨体は、寄ってきて噛みつく")
	big = await foe("懸層岩", 30); big.slam = 0; big.hp = 900
	check(await until(func(): return big.slam > 1, 4), "巨体は踏みつけの衝撃を放つ")
	big = await foe("懸層岩", 30); big.slam = 0; await secs(.9); g.walker.rise = 9; g.walker.grounded = false; await secs(.6)
	big.queue_free(); g.monsters.list.erase(big); big = await foe("懸層岩", 130); big.slam = 0
	check(await until(func(): return big.slam > 1, 4), "遠い巨体は、足もとから噴き上がる連弾で狙う")
	big.queue_free(); g.monsters.list.erase(big)
	big = await foe("石番兵", 20); await cast("天断大刃"); await secs(.5); check(big.skin and big.lift > 0, "当てると体に傷みが出て、敵が跳ね上がる")
	await stand(meadow(earth, Planet.latlon(20, 30)) * earth.R)   # 技でえぐれていない土地で
	mo.clear()
	var seen := {}; var god_far := 0.0; var alone := true
	for i in 1500:   # どの敵も同じ割合で出る
		mo.clear(); mo.wait = -1; mo.rare = 0; mo.tick(earth, here(), 0.0)
		if mo.list.is_empty(): continue
		var f := mo.list[0]; seen[f.kind] = seen.get(f.kind, 0) + 1
		if f.kind == Monsters.BOSS: god_far = f.pos.distance_to(here())
		if mo.list.size() > 1: alone = false
	var land: Array = Monsters.KINDS.keys().filter(func(k): return k != Monsters.VAST and k not in Monsters.WARDS)
	check(seen.size() == land.size(), "星の獣も含めて、どの敵も陸に出る %s" % [seen.keys()])
	var share: Array = land.map(func(k): return seen.get(k, 0)); var mean: float = share.reduce(func(a, b): return a + b) / float(share.size())
	check(share.all(func(n): return n > mean * .6 and n < mean * 1.4), "どの敵も同じ割合で出る %s" % [share]); check(god_far > 200, "巨神は地平に現れる"); check(alone, "どの敵も一体ずつ現れる")
	mo.clear()
	var back := here(); await stand(Planet.latlon(0, -150) * earth.R)   # 太平洋のまんなかで
	for i in 100: mo.clear(); mo.wait = -1; mo.tick(earth, here(), 0.0); if not mo.list.is_empty(): break
	check(mo.list.is_empty(), "海の上には、ふつうの敵は出ない")
	mo.rare = 1.0
	for i in 100: mo.clear(); mo.wait = -1; mo.tick(earth, here(), 0.0); if not mo.list.is_empty(): break
	var vast: Monsters.Foe = mo.list[0] if not mo.list.is_empty() else null
	check(vast and vast.kind == Monsters.VAST and vast.big() * vast.tall > 300 and vast.pos.distance_to(here()) > 500 and said("海が山のように"), "規格外の巨体は、海を盛り上げて遠くに立ち上がる")
	if vast:
		var low := vast.position.length(); vast.tick(earth, here(), Monsters.RISE * .6); check(vast.position.length() > low + 100 and vast.held > 0, "立ち上がる間は、せり上がるだけで動かない")
	mo.rare = 0; mo.clear()
	mo.clear(); await stand(back)
	mo.wait = 1e9; mo.clear()
	var beams := func() -> Array: return earth.get_children().filter(func(n): return n is MeshInstance3D and n.mesh == Fx._kept.get("tube"))
	mo.clear(); await secs(3); var rock := await foe(Monsters.KINDS.keys().filter(func(n): return Monsters.KINDS[n][1] == "shroud")[0], 260); near_eq(rock.tall, 5.527, .01, "垂れる岩の層の背丈は変わらない"); rock.slam = 0; rock.bite = 1   # bite が大きいままだと、描かれる位置が前へ飛ぶ
	await until(func(): return beams.call().size() > 0, 4); await frames(3)
	check(beams.call().size() == 6 and Monsters.GAPS.all(func(v): return beams.call().filter(func(n): return n.position.distance_to(rock.transform * v) < rock.big() * .3).size() == 2), "垂れる岩の層は、体のすきまの三か所から光を出す")
	mo.clear(); await secs(3)
	var god := await foe(Monsters.BOSS, 300); god.slam = 0
	check(await until(func(): return god.slam > 1, 4), "巨神は遠くから、目の光で地を焼く")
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
		g.monsters.clear(); var stomper := g.monsters.spawn(earth, "懸層岩", trees[0].pos(), -g.walker.facing); stomper.hp = 1e6; stomper.bite = 1e9; stomper.slam = 1e9
		check(await until(func(): return earth.scars.has(trees[0].id), 5), "巨体は、行く手の木を踏み倒して進む")
	for s in g.get_tree().get_nodes_in_group("spell"): s.free()   # 降りつづける技が次の検査に混ざらないように
	big = await foe("懸層岩", 40); big.hp = 300; g.monsters._hit(big, 200)
	check(big.broke and said("外殻を砕いた"), "巨体を削ると外殻が砕ける")
	check(big.worn == 3 and big.find_children("*", "MeshInstance3D", true, false)[0].get_surface_override_material(0).get_shader_parameter("wear") > 3, "砕けた体は、殻が抜けて奥が光る %s" % big.worn)
	check(big.rage and said("怒り狂った"), "巨体は体力が4割を切ると怒り狂う"); big.slam = 0; g.monsters._special(earth, big, here(), 0.0)
	check(big.slam < 11, "怒ると大技の間が詰まる %s" % big.slam); g.monsters.clear(); await secs(2)
	m.imbue = 0; await cast("岩塊崩落"); check(m.imbue > 11, "放った技の力がしばらく残る")
	g.monsters.clear(); await secs(2.5)
	var home := planet("地球"); var ringed := planet("土星"); var to := home.position.direction_to(ringed.position); g.heavens._moonlight(home.position + to * home.R, home.position - to * 60000, to, home, g.planets, 1.0)
	check(g.heavens.pale.w < 1 and to.dot(Vector3(g.heavens.pale.x, g.heavens.pale.y, g.heavens.pale.z)) > .99, "夜空でいちばん明るい星の手前だけ、葉がすき間をふさぐ")
	await frames(2); var fog0: float = g.heavens.env.fog_density; g.heavens.gale = 1.0; await frames(2)
	check(g.heavens.env.fog_density > fog0 * 5, "砂嵐・吹雪のあいだは、すぐ先も霞む"); g.heavens.gale = 0; await frames(2)
	g.monsters.clear(); await secs(3); m._chain_t = 0; await frames(2)
	g.monsters.clear(); await secs(2)
	title = "敵"
	var nb := g.monsters.spawn(earth, "石番兵", (here() + g.walker.facing * 30).normalized() * earth.R, -g.walker.facing); nb.bite = 1e9; await frames(3)
	check(nb.scale.x < .3 and nb.held > 0, "時空の歪みから出きるまでは、小さく、動かない %s" % nb.scale.x)
	var still := g.clock; await secs(.3); check(g.clock - still < .05, "敵が抜け出てくるあいだ、草も塵も止まる %s" % (g.clock - still))
	await secs(Monsters.EMERGE); still = g.clock; await secs(.3); check(g.clock - still > .2, "出きると、また動きだす %s" % (g.clock - still)); check(nb.scale.x > 2.5 and nb.held <= 0, "出きると元の大きさで動き出す %s" % nb.scale.x)
	for k in Monsters.KINDS:   # 透ける体は、後から描かれる裂け目に塗りつぶされる
		if k == Monsters.VAST: continue
		mo.clear(); for n in earth.get_children(): if n is MeshInstance3D and n.material_override and n.material_override.shader.resource_path.ends_with("still.gdshader"): n.free()
		var out := g.monsters.spawn(earth, k, (here() + g.walker.facing * 130).normalized() * earth.R, -g.walker.facing); out.bite = 1e9
		var gate := earth.get_children().filter(func(n): return n is MeshInstance3D and n.material_override is ShaderMaterial and n.material_override.shader.resource_path.ends_with("still.gdshader"))
		var body: MeshInstance3D = out.find_children("*", "MeshInstance3D", true, false)[0]
		check(gate.size() == 1 and range(body.mesh.get_surface_count()).all(func(i): return body.get_surface_override_material(i).render_priority > gate[0].material_override.render_priority), "%sの体は、裂け目より後に描かれて隠れない" % k)
	mo.clear(); await secs(2.2)
	wolf = await foe("石番兵", 12)
	wolf.hp = 1; wolf.bite = 1e9
	await look(wolf.heart()); await cast("天断大刃")
	check(await until(func(): return wolf.dying >= 0, 3) and said("モンスターを討伐"), "倒せる")
	await secs(1.5); check(mo.list.is_empty(), "倒れた敵は消える")
