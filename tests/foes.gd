extends "res://tests/magic.gd"
# 敵: 攻撃魔法が当たること、現れ方、攻め方、倒れ方。道具は magic.gd のものを使い、検査は別に走る

func run() -> void:
	await boot()
	m = g.magic
	earth = planet("地球")
	spot = meadow(earth, Whorl.field(0))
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
	for n in ["次元断裂", "暗黒太陽崩壊", "光矢奔流", "天断大刃", "千樹縛鎖", "万剣降臨", "岩塊崩落"]:
		var f := await foe("石番兵", 24)
		await cast(n)
		check(await until(func(): return f.hp < 1e6, 9), n + " が敵に当たる")
		await until(func(): return earth.get_children().filter(func(c): return c is Arcana.Stage).is_empty(), 12)
	for k in Monsters.KINDS.keys().slice(Monsters.HUGE):   # 巨体にも、出てくる距離から当たる
		for n in ["光矢奔流", "万剣降臨"]:
			var f := await foe(k, 110)
			if f is Lode: check(await until(func(): return f._s > f._len * .6, 20), "土の中から飛び出す"); await look(f.heart())
			await cast(n)
			check(await until(func(): return f.hp < 1e6, 9), "%s が %s に当たる" % [n, k])
			await until(func(): return earth.get_children().filter(func(c): return c is Arcana.Stage).is_empty(), 12)
	await stand(meadow(earth, Whorl.field(2)) * earth.R); await secs(1)   # 技でえぐれて段差だらけの土地を離れる
	var wolf := await foe("石番兵", 30); var far := wolf.pos.distance_to(here())
	await secs(20); check(wolf.pos.distance_to(here()) < far, "小さいものは、こちらへ近づく")   # 攻めないことは calm.gd、攻めるものは assault.gd が調べる
	var big: Monsters.Foe
	big = await foe("石番兵", 20); await cast("天断大刃"); await secs(.5); check(big.skin and big.lift > 0, "当てると体に傷みが出て、敵が跳ね上がる")
	await stand(meadow(earth, Whorl.field(1)) * earth.R)   # 技でえぐれていない土地で
	mo.clear()
	mo.rare = 0   # 場所ごとに何が出るかは haunts.gd
	mo.clear()
	var back := here(); await stand(-Whorl.heart() * earth.R)   # 太平洋のまんなかで
	for i in 100: mo.clear(); mo.ripe = "懸層岩"; mo.wait = -1; mo.tick(earth, here(), 0.0); if not mo.list.is_empty(): break
	check(mo.list.is_empty(), "海の上には、ふつうの敵は出ない")
	var seek := func(): mo.ripe = ""; for i in 400: if mo.ripe == "": mo._ripen(earth, here().normalized())   # 居場所は、何コマかに分けて探す
	mo.rare = 1.0; mo.turf = 0; mo.wait = 0; seek.call(); check(mo.ripe not in ["", Monsters.VAST], "海のまんなかでは、規格外の巨体を選ばない")
	for i in 100: mo.clear(); mo.late = earth; mo.ripe = Monsters.VAST; mo.wait = -99; mo.tick(earth, here(), 0.0); if not mo.list.is_empty(): break   # 支度を待たずに出番にする
	check(mo.list.is_empty(), "海の上には、規格外の巨体も出ない"); mo.late = null
	var broad := func(d: Vector3) -> bool:
		while not mo._scout(earth, d): pass
		var mid := (d + mo._site * mo._afar / earth.R).normalized(); return mo._site != Vector3.ZERO and Monsters._soaked(earth, mid, mid.cross(d).normalized() * Monsters.SKIRT / earth.R, 0) == 0   # 岸の海に浸かる所は除く
	var inland := range(40).map(func(i): return meadow(earth, Whorl.at(2.0 - i * .04))).filter(broad); check(not inland.is_empty(), "渦の腕の上に、巨体の裾まで収まる広い陸がある")   # 渦の中心のくぼ地には出ないので、腕を外からたどって探す
	if inland.is_empty(): return
	var lone := func(d: Vector3) -> float: return (earth.cities.map(func(c): return c.center) + earth.ruins.map(func(n): return n.position.normalized())).map(func(q): return q.distance_to(d)).min()   # 街と遺構のそばにも立ち上がらないので、いちばん離れた所で
	await stand(inland.reduce(func(a, b): return a if lone.call(a) > lone.call(b) else b) * earth.R); mo.wait = 0; seek.call(); eq(mo.ripe, Monsters.VAST, "広い陸では、まれに、規格外の巨体を選ぶ")
	for i in 100: mo.clear(); mo.ripe = Monsters.VAST; mo.wait = -1; mo.tick(earth, here(), 0.0); if not mo.list.is_empty(): break
	var second := mo.list.duplicate(); mo.list.clear(); mo.wait = 0; seek.call(); check(mo.ripe not in ["", Monsters.VAST], "山の巨体は、続けて 2 回は選ばない (%s)" % mo.ripe)
	mo._last = "懸層岩"; seek.call(); eq(mo.ripe, Monsters.VAST, "ほかの敵が出たあとなら、また選ぶ"); mo.ripe = ""; mo.list.assign(second)
	var vast: Monsters.Foe = mo.list[0] if not mo.list.is_empty() else null
	check(vast and vast.kind == Monsters.VAST and vast.big() * vast.tall > 300 and vast.pos.distance_to(here()) > 500 and said("大地が山のように"), "規格外の巨体は、大地を盛り上げて遠くに立ち上がる")
	if vast:
		for m: ShaderMaterial in [vast.find_children("*", "MeshInstance3D", true, false)[0].get_surface_override_material(0), Shape.shader("rubble")]: check(not m.shader.code.contains("fog_disabled"), "遠くの巨体と、盛り上がる大地は、霞の中にある")
		var low := vast.position.length(); vast.tick(earth, here(), Monsters.RISE * .6); check(vast.position.length() > low + 100 and vast.held > 0, "立ち上がる間は、せり上がるだけで動かない")
		var rim := func(r: float, n := 8) -> bool: return range(n).all(func(i): return earth.height((vast.pos + vast.fwd.rotated(vast.pos.normalized(), i * TAU / n) * r).normalized()) > earth.sea)
		var float_ := func() -> float: return range(16).map(func(i): var at := vast.transform * Vector3(sin(i * TAU / 16) * 3.6, -.1, cos(i * TAU / 16) * 3.6); return at.length() - earth.R - maxf(earth.height(at.normalized()), earth.sea)).max()   # 裾の先の芯が、いちばん高く浮いている所
		vast.tick(earth, here(), Monsters.RISE); check(float_.call() < 0, "裾は、低い側でも地面に埋まる (%.0f m。沈めた深さ %.0f m)" % [float_.call(), vast._deep])
		check([1.0, .7, .4].all(func(k): return rim.call(Monsters.SKIRT * k * .99, 24)), "裾まで陸の所があれば、そこに立ち上がる。細い入り江もない"); vast.held = 0; vast.born = 99; var from := vast.pos; var wet := [0, 0]; var far_ := 0.0
		for i in 4000: vast.tick(earth, back * -1, .5); far_ = maxf(far_, vast.pos.distance_to(from)); for j in 2: if not rim.call([150.0, 400.0][j]): wet[j] += 1   # 海の向こうの人へ向かって歩き続ける。腕の幅から裾を引くと、歩ける幅は広くない
		check(float_.call() < 40, "歩いた先でも、裾は浮かない (%.0f m。沈めた深さ %.0f m)" % [float_.call(), vast._deep])
		check(wet[0] == 0 and wet[1] < 40 and far_ > 60, "海へは入らない (%.0f m 離れ、4000 回のうち、150 m 先が海だったのは %d 回、裾に近い 400 m 先は %d 回)" % [far_, wet[0], wet[1]])
	var on := []; var sites := 0   # 名所のすぐそばに立つ人からも、裾が街、遺構、自然遺産にかからない所だけを選ぶ
	for who: String in Whorl.PLACES:
		var up := Whorl.spot(who); mo._look = 0
		while not mo._scout(earth, up): pass
		if mo._site == Vector3.ZERO: continue
		sites += 1; var mid := (up + mo._site * mo._afar / earth.R).normalized()
		if earth.in_city(mid, Monsters.SKIRT) or earth.ruin_near(mid * earth.R, 910) or earth.wonders.any(func(n): return n.position.normalized().angle_to(mid) * earth.R < n.get_meta("r") + Monsters.SKIRT): on.append(who)
	var few := []   # 遊び始めの東京のまわりから、ニューヨークの内側まで、どの巻きの道でも会える
	for band in 8:
		var got := 0; var asked := 0
		for i in 12:
			var t := 2.15 - band * .2 - i * .015; var up := Whorl.at(t, 120 if i % 2 else -120)
			if earth.height(up) <= earth.sea + 1 or earth.in_city(up): continue
			asked += 1; mo._look = 0
			while not mo._scout(earth, up): pass
			if mo._site == Vector3.ZERO: continue
			got += 1; var mid := (up + mo._site * mo._afar / earth.R).normalized(); var side := mid.cross(up).normalized()
			if not Trench._free(earth, mid, Monsters.SKIRT) or Monsters.hollow(earth, mid, Monsters.SKIRT) or range(24).any(func(j): return earth.height((mid + side.rotated(mid, j * TAU / 24) * Monsters.SKIRT * .45 / earth.R).normalized()) < earth.sea): on.append(t)
		if got < asked * .5: few.append([2.15 - band * .2, got, asked])
	check(few.is_empty(), "どの巻きの道でも、半分より多くの所で、山の巨体が立てる %s" % [few])
	check(on.is_empty() and sites > 12, "山の巨体の裾は、街にも遺構にも自然遺産にもかからない (%d か所) %s" % [sites, on])
	mo.clear(); mo.late = null; var close := []; var came := 0; var heart := Whorl.heart()   # 渦の中心のくぼ地。縁のすぐ内と外、まんなかに立つ人へ、どの敵も出してみる
	for r: float in [0.0, 600.0, Monsters.BASIN - 100, Monsters.BASIN + 100, Monsters.BASIN + 900]: for a in 12:
		var up := (heart + heart.cross(Vector3.UP).normalized().rotated(heart, a * TAU / 12) * tan(r / earth.R)).normalized()
		for k: String in ["懸層岩", Monsters.BOSS, Monsters.VAST]:
			mo.late = earth; mo.ripe = k; mo.wait = -99; for i in 400: if mo.ripe != "": mo.tick(earth, up * (earth.R + earth.ground(up)), 0.0)
			for f in mo.list.filter(func(q): return q.ward == ""): came += 1; if Monsters.hollow(earth, f.pos.normalized(), Monsters.SKIRT if k == Monsters.VAST else 0.0): close.append([k, r])
			mo.clear(); mo.late = null
	check(close.is_empty() and came > 10, "渦の中心のくぼ地には、どの敵も出ない。まわりには出る (%d 体) %s" % [came, close])
	mo.rare = 0; mo.turf = .5; mo.clear()
	mo.clear(); await stand(back)
	mo.wait = 1e9; mo.clear()
	mo.clear(); await secs(3); var rock := await foe(Monsters.KINDS.keys().filter(func(n): return Monsters.KINDS[n][1] == "shroud")[0], 260); near_eq(rock.tall, 5.527, .01, "垂れる岩の層の背丈は変わらない")
	mo.clear(); await secs(3)
	var god := await foe(Monsters.BOSS, 300)
	m.imbue = 5; m._tint = Arcana.VOID; var g0: float = god.hp; g.monsters._hit(god, 10); m.imbue = 0
	check(g0 - god.hp >= 15 and said("弱点を突いた"), "弱点の力を宿して打つと 1.5 倍効く %s" % (g0 - god.hp))
	await secs(1.5); check(g.heavens.dread > .5, "巨神がいる間は空が暗む %s" % g.heavens.dread)
	god.hp = 1; g.monsters._hit(god, 10); check(god.dying >= 0 and said("巨神を討ち取った"), "巨神を倒す")
	Engine.time_scale = 1; await secs(1); mo.clear()
	big = await foe("懸層岩", 40); big.hp = 1e6; await cast("天断大刃"); await secs(.5)
	check(big.down > 0 and big.held > 0 and said("体勢を崩した"), "巨体は、大きく打たれると体勢を崩して動けなくなる")
	m.imbue = 0; var h2: float = big.hp; g.monsters._hit(big, 10); near_eq(h2 - big.hp, 15, .01, "崩れている間は 1.5 倍効く")
	m.chain = 0; m._chain_t = 0; await cast("天断大刃"); eq(m.chain, 0, "一発目は連携なし")
	await cast("光矢奔流"); eq(m.chain, 1, "違う技を続けると連携"); near_eq(m.power, Magic.POWER * 1.15 * 1.125, .01, "連携で威力が増す")
	await cast("光矢奔流"); eq(m.chain, 0, "同じ技を続けると連携は切れる")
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
		var skins: Array = out._skins if out is Cairn else []
		if not out is Cairn: var body: MeshInstance3D = out.find_children("*", "MeshInstance3D", true, false)[0]; skins = range(body.mesh.get_surface_count()).map(body.get_surface_override_material)
		check(gate.size() == 1 and skins.all(func(s): return s.render_priority > gate[0].material_override.render_priority), "%sの体は、裂け目より後に描かれて隠れない" % k)
	mo.clear(); await secs(2.2)
	wolf = await foe("石番兵", 12)
	wolf.hp = 1
	await look(wolf.heart()); await cast("天断大刃")
	check(await until(func(): return wolf.dying >= 0, 3) and said("モンスターを討伐"), "倒せる")
	await secs(1.5); check(mo.list.is_empty(), "倒れた敵は消える")
