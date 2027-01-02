extends "res://tests/magic.gd"
# 捲土 (大地をめくって進むもの): 出てよい所だけに立ち上がり、木を借りて返し、何も壊さず、倒れると草原に戻ること。避けられることは peel_walk.gd、技が当たることは peel_hit.gd
var mo: Monsters; var home: PeelSheet.Land
func run() -> void:
	await boot(); m = g.magic; earth = planet("地球"); spot = meadow(earth, Whorl.field(0)); await land(earth, spot); g.fauna.wait = 1e9; mo = g.monsters; mo.wait = 1e9
	places(); share(); await carry(); await near(); push()

# 探し方のとおりに、d に立つ人のまわりから
static func survey(p: Planet, d: Vector3) -> Peel.Survey:
	var s := Peel.Survey.new(p, d.normalized())
	while not s.step(): pass
	return s
# from から近い順に探した、出られる所
static func roomy(p: Planet, from: Vector3) -> PeelSheet.Land:
	var u := from.normalized().cross(Vector3(.3, .8, .5)).normalized(); var v := from.normalized().cross(u)
	for i in 200:
		var d := (from.normalized() + (u * cos(i * 2.39996) + v * sin(i * 2.39996)) * .9 * sqrt(i / 200.0)).normalized(); if p.height(d) < p.sea + 4 or p.in_city(d): continue
		var s := survey(p, d); if s.land: return s.land
	return null
func places() -> void:
	title = "居場所"; eq(survey(earth, ocean(earth)).land, null, "海のまんなかには出ない"); eq(survey(earth, Whorl.heart()).land, null, "渦の中心のくぼ地には出ない"); var got := 0; var bad := 0; var tried := 0; var slow := 0.0
	for i in 60:
		var a := i * 2.39996; var z := 1 - (i + .5) / 30.0; var d := Vector3(sqrt(1 - z * z) * cos(a), z, sqrt(1 - z * z) * sin(a)); if earth.height(d) < earth.sea + 2: continue
		tried += 1; var s := Peel.Survey.new(earth, d); var t0 := Time.get_ticks_usec()
		while not s.step():
			var t1 := Time.get_ticks_usec(); slow = maxf(slow, (t1 - t0) / 1000.0); t0 = t1
		if not s.land: continue
		got += 1; var l := s.land   # 進めるのは reach まで。前の縁は、その 46 m ほど先に届く
		for z2: float in [-330.0, -200.0, -80.0, 0.0, 120.0, 240.0, 360.0].filter(func(z3): return z3 < l.reach + 46) + [minf(360, l.reach + 46)]: for x: float in [-215.0, -110.0, 0.0, 110.0, 215.0]:
			var q := l.dir(x, z2); var h := earth.height(q)
			if h < earth.sea + 1 or earth.in_city(q, 120) or earth.ruin_near(q * earth.R, 150) or earth.caves.any(func(c): return c.mouth.distance_to(q * earth.R) < 170) or earth.solid(q) > h + 3 or absf(l.ground(x, z2) + l.base - earth.R - h) > 4: bad += 1
	check(got > 3 and bad == 0, "陸 %d か所のうち %d か所に出られ、街・入口・海・岩にかからない (%d)" % [tried, got, bad]); print("捲土の居場所 %d/%d、探す 1 コマの最長 %.2f ms" % [got, tried, slow])

# 特別に大きいものに出会う割合は、捲土が加わっても変わらない
func share() -> void:
	title = "割合"; var l := roomy(earth, spot); var up := Vector3.ZERO; mo.clear()
	for i in 24:
		up = l.dir(sin(i) * 200, 300 + i * 20)
		while not mo._scout(earth, up): pass
		if mo._site != Vector3.ZERO and survey(earth, up).land: break
	mo.rare = 1; var n := {}
	var pick := func() -> String:
		mo.ripe = ""; mo._plan = null; for i in 4000: if mo.ripe == "": mo._ripen(earth, up)
		return mo.ripe
	for i in 24: var k: String = pick.call(); n[k] = n.get(k, 0) + 1
	check(n.get(Peel.KIND, 0) > 3 and n.get(Monsters.VAST, 0) > 3 and n.size() == 2, "山の巨体と、出番を分け合う %s" % n); mo.turf = 1; pick.call()
	var line: Array = g.prewarm._side; g.prewarm._side = [["洞窟", func(_to: Node3D): pass]]; pick.call(); var side: Array = g.prewarm._side.map(func(s): return s[0]); var want: Array = mo._need.map(func(s): return s[0]).filter(func(k): return not g.prewarm._done.has(k))
	check(not want.is_empty() and side.slice(0, want.size()) == want and side.back() == "洞窟", "捲土の支度は、先に並んだ場所の分より前に出る"); g.prewarm._side = line
	for k: String in Monsters.GREAT: mo.list.assign([Monsters.Foe.new(k, Vector3.UP, Vector3.RIGHT) if k != Peel.KIND else Peel.new(up, Vector3.RIGHT)]); check(pick.call() not in Monsters.GREAT, k + " がいる間は、もう一体の特別に大きいものは選ばない"); mo.list[0].free(); mo.list.clear()
	var nowhere := func() -> void: mo._plan = Peel.Survey.new(earth, ocean(earth)); while not mo._plan.step(): pass
	mo.rare = 0; nowhere.call(); mo.ripe = ""; mo._ripen(earth, up); mo.ripe = ""; mo._ripen(earth, up); check(mo.ripe not in ["", Monsters.VAST], "捲土の居場所がなくて山に替えたあと、次の出番は、また抽選で決まる (%s)" % mo.ripe)
	nowhere.call(); mo.ripe = Peel.KIND; mo.late = null; mo.wait = -1; mo._come(earth, ocean(earth)); check(mo.ripe != Peel.KIND, "支度の間に人が動いて居場所がなくなれば、ほかの相手を選び直す")
	mo.ripe = ""; mo._plan = null; mo.rare = 1; mo.turf = 1; while mo.ripe == "": mo._ripen(earth, up)
	mo.late = null; mo._need = [["まだの支度", Callable()]]; mo.wait = -1; var due := func() -> bool: return range(4000).any(func(_i: int) -> bool: return mo._come(earth, up))
	check(mo.ripe == Peel.KIND and not due.call(), "描き方の支度が済むまで、現れない"); mo.wait = -Peel.LATE - 1; check(due.call(), "支度がいつまでも済まなくても、いつかは出る"); mo.wait = -1; g.prewarm._done["まだの支度"] = true; check(due.call(), "支度が済めば、現れる"); mo.wait = 1e9; mo.late = null
	mo.rare = 0; mo.turf = .5; mo.ripe = ""; mo._plan = null

func raise(far := 300.0) -> Peel:
	mo.clear(); if not home: home = roomy(earth, spot); await fly_at(earth, home.up, 40)
	await stand(home.at(10, 34 + far, 0)); await settled(earth); var l := PeelSheet.Land.new(earth, home.up, home.fwd, home.from, Vector2(232, Peel.RUN + 110), 8); l.fill(1 << 30); l.reach = home.reach; var f: Peel = mo.spawn(earth, Peel.KIND, l.up * l.base, l.fwd); f.settle(l); f.slam = 1e9; return f
func carry() -> void:
	title = "木と岩"; var pits := earth.craters.size(); var marks := g.progress.scars.broken.size(); var f := await raise(); var own := f.land
	check(said("大地がこちらへ動きだす"), "知らせが出る"); check(f.sheet.low > .5, "はじめは、ただの草原"); await until(func(): return f.act == "go", 9); check(f.sheet.low == 0, "立ち上がる"); await secs(6)
	var wood := func() -> Array:
		var all := []; for c in earth.chunks.values(): all.append_array(c.things.filter(func(t): return t.kind in [Fragile.TREE, Fragile.ROCK]))
		return all
	var hid: Array = wood.call().filter(func(t): return not t.shown and earth.stands(t)); var inside := func(t: Fragile, s: float) -> bool: var q := own.local(t.at.origin); return absf(q.x) < 190 * s and q.z < f.sheet.lead(q.x) + 8 and q.z > f.sheet.lead(q.x) - f.sheet.tail(q.x, f.sheet.rad(q.x)) * .8
	print("面に乗った木と岩 %d" % hid.size()); check(hid.all(func(t): return absf(own.local(t.at.origin).x) < 206), "隠すのは、体の下の木だけ"); var left: Array = wood.call().filter(func(t): return t.shown and inside.call(t, .8)); check(left.size() <= 3, "体の下に、本物の木は残らない (%d)" % left.size())
	check(f.sheet.gap(own.at(0, f.sheet.foot(0) + 60, 2)) > 30, "前の地面は、体ではない")
	for s: float in [-150.0, -60.0, 0.0, 70.0, 150.0]:
		var r := f.sheet.rad(s); var z := f.sheet.lead(s); for a: float in [-1.0, 0.0, 1.0, 2.0]: var q := f.sheet.prof(s, r, z, a); check(f.within(own.at(s, q.x, q.y), 8), "面のどこにも当たる (横 %d、角 %.1f)" % [s, a])
		for w: float in [.1, .4, .7]: var q := f.sheet.back(s, r, z, w); check(f.within(own.at(s, q.x, q.y), 8), "背中にも当たる (横 %d、%.1f)" % [s, w])
	var ms := f.hp; f.slam = 1e9; mo._hit(f, 2000); check(f.hp < ms and f.dying < 0 and f.sheet.tears[0].z > 21, "傷つくと、裂け目が広がる")
	mo._hit(f, 1e5, 901); check(f.dying >= 0 and g.get_tree().root.find_children("*", "CPUParticles3D", true, false).size() < 60 and Engine.time_scale == 1, "砕け散らずに倒れる"); var lows := []
	for i in 9: lows.append([snappedf(f.sheet.sag(-190), .01), snappedf(f.sheet.sag(190), .01)]); await secs(.8)
	check(lows.any(func(q): return q[0] > .9 and q[1] < .1), "端から順に伏せる %s" % [lows]); check(await until(func(): return not is_instance_valid(f), 6), "草原に戻る"); await secs(1)
	eq(wood.call().filter(func(t): return t.shown != earth.stands(t)).size(), 0, "木は、みな元の所に立っている"); eq(earth.craters.size(), pits, "地形は変わらない"); eq(g.progress.scars.broken.size(), marks, "何も壊れていない")

# 人のそばでは地面に戻り、人がいなくなれば場所を変え、無傷では一度で倒れない
func near() -> void:
	title = "そば"; var f := await raise(); await until(func(): return f.act == "go", 9); var l := f.land
	await stand(l.at(0, f.sheet.foot(0) + 60, 0)); await secs(3); var run := f.sheet.run; await secs(3); check(f.sheet.run - run < 1, "近くの人の前では、進まずに待つ")
	await stand(l.at(0, f.sheet.lead(0) - 60, 0)); var at := here(); await secs(2); check(here().distance_to(at) < 1 and absf(here().length() - earth.R - earth.ground(here().normalized())) < .1, "体の所へ入っても、放り出されず、地面に立っている")
	check(await until(func(): return f.act == "lie", 12), "前に人がいなければ、伏せる"); check(await until(func(): return not is_instance_valid(f) or f.act == "rise" and f.land != l, 45), "別の所から立ち上がるか、いなくなる (%s)" % ["いない" if not is_instance_valid(f) else "%s %.1f 道 %d 升 %d" % [f.act, f._t, f._survey._way if f._survey else -1, f._survey._i if f._survey else -1]])
	mo.clear(); f = await raise(); f.tick(earth, here(), 8); mo._hit(f, 1e6, 77); near_eq(f.hp, 900, 1, "山の巨体と同じく、無傷からの一度では一割残る"); mo._hit(f, 1e6, 77); check(f.dying < 0, "同じ一度の、遅れた当たりでも倒れない"); mo._hit(f, 1e6, 78); check(f.dying >= 0, "次の一度で倒れる"); mo.clear()
	f = await raise(); f.tick(earth, here(), 8); mo._hit(f, 1e6, 79, false, true); check(f.dying >= 0, "黒い太陽だけは、無傷からでも一度で倒す"); mo.clear()

# 流す先は、水、深い穴、岩、急な崖を避ける
func push() -> void:
	title = "流す向き"; var n := 0; var got := 0
	for i in 4000:
		var a := i * 2.39996; var z := 1 - (i + .5) / 2000.0; var d := Vector3(sqrt(1 - z * z) * cos(a), z, sqrt(1 - z * z) * sin(a)); var h := earth.height(d); if h < earth.sea + .6 or h > earth.sea + 9: continue
		n += 1; var side := d.cross(Vector3(.3, .8, .5)).normalized(); var to := Peel.clear_way(earth, d * (earth.R + h), side); if to == Vector3.ZERO: continue
		got += 1
		for k in range(2, 30, 4): if earth.height((d * earth.R + to * k).normalized()) < earth.sea: check(false, "水へ流さない"); break
		if n > 60: break
	check(n > 20 and got > n / 3, "岸のそばでも、陸のほうへ流す (%d か所のうち %d か所。ほかは、その場で揺さぶるだけ)" % [n, got])
	var rock := earth.wonders.filter(func(w): return earth.rocks.near(w.position, 5)); var close := 0
	for w in rock.slice(0, 6): for i in 8:
		var d: Vector3 = (w.position + w.basis.x.normalized().rotated(w.position.normalized(), i * TAU / 8) * (w.get_meta("r") + 12)).normalized(); var at := d * (earth.R + earth.height(d)); var to := Peel.clear_way(earth, at, w.position - at); if to == Vector3.ZERO: continue
		for k in range(4, 30, 5): var q := (at + to * k).normalized(); if earth.solid(q) > earth.height(q) + 1: close += 1
	eq(close, 0, "岩や自然遺産の中へ押し込まない")
