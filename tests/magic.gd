extends "res://tests/play.gd"
# 魔法: 30の呪文が効き、壊したものが残り、元に戻せること。攻撃魔法は敵を打つこと
var earth: Planet
var spot: Vector3
var m: Magic

func run() -> void:
	await boot()
	m = g.magic
	await choosing()
	earth = planet("地球")
	spot = meadow(earth, Planet.latlon(50, 60))
	await land(earth, spot)
	g.fauna.wait = 1e9
	await trees()
	await meteor()
	await town()
	await stopping()
	await moving()
	await living()
	await foes()
	await planets()

func cast(n: String, full := true) -> void:
	m.current = m.spells.filter(func(s): return s.name == n)[0]
	if full: m.mp = Magic.MP
	g.hud.msgs.clear()
	await tap(KEY_Q)

func broken(f: Fragile) -> bool: return g.progress.scars.has(f.id)
func here() -> Vector3: return g.walker.pos - g.near.position

func choosing() -> void:
	title = "選ぶ"
	await tap(KEY_4); eq(m.current.name, "瞬間転移")
	await tap(KEY_4); eq(m.current.name, "次元開門", "同じ系統で次の呪文")
	await tap(KEY_4); await tap(KEY_4); await tap(KEY_4); eq(m.current.name, "瞬間転移", "一周する")
	for i in Magic.SCHOOLS.size(): check(m.spells.any(func(s): return s.school == i), "空の系統がない")
	m.mp = 5.0
	var at: Vector3 = g.ship.position
	await cast("瞬間転移", false)
	check(said("魔力が足りない") and g.ship.position.distance_to(at) < 50, "魔力が足りないと唱えられない")
	await secs(2); check(m.mp > 14 and m.mp < 19, "魔力は時間で戻る")
	await cast("巨星隕墜"); near_eq(m.mp, Magic.MP, .3, "失敗では魔力が減らない")
	check(said("大地"), "失敗の理由が出る")

func trees() -> void:
	title = "木と岩"
	await until(func(): return earth.things_near(spot * earth.R, 120).size() > 5, 20)
	var tree: Fragile = earth.things_near(spot * earth.R, 300).filter(func(f): return f.kind == Fragile.TREE)[0]
	await stand(tree.pos() + tree.pos().cross(Vector3.UP).normalized() * 12)
	await look(tree.pos() + tree.pos().normalized() * 2)
	await cast("光輪乱舞"); near_eq(m.mp, 60, .5, "消費 40")
	check(await until(func(): return broken(tree), 3), "光の輪で木が倒れる")
	await secs(3)
	await cast("万象再生")
	check(not broken(tree), "再生で木が戻る")
	await secs(2)
	await look(tree.pos() + tree.pos().normalized() * 3)
	await cast("光輪乱舞")
	check(await until(func(): return broken(tree), 3), "当たり判定のない木にも当たる")
	await cast("万象再生"); check(not broken(tree))
	await cast("万象再生"); check(said("壊れたものはない"), "壊れていなければ何もしない")

func meteor() -> void:
	title = "隕石"
	await stand(spot * earth.R)
	var at := (here() + here().normalized().cross(Vector3.UP).normalized() * 1100).normalized() * earth.R
	at = at.normalized() * (earth.R + earth.ground(at.normalized()))
	await stand(at + at.normalized().cross(Vector3.UP).normalized() * -900)
	var before := earth.height(at.normalized())
	g.walker.pos += at.normalized() * 60; g.walker.grounded = false; g.walker.soft = true
	await look(at)
	await cast("巨星隕墜")
	var hits: Array = g.progress.scars.craters.get("1:2", [])
	eq(hits.size(), 0, "落ちてくるまで間がある")
	check(g.fauna.summon(earth, here().normalized(), Vector3.UP) == null, "危ない所には、呼んでも来ない")
	var kind: Species = Species.of(earth.body.habitat()).filter(func(q): return q.move == "walk")[0]
	var pet := Creature.new(kind, spot * earth.R, Vector3.UP.slide(spot).normalized(), 1.0); pet.cruise = 5
	earth.add_child(pet); g.fauna.planet = earth; g.fauna.list.append(pet)
	g.walker.pos = earth.position + spot * (earth.R + earth.ground(spot) + 60)
	at = earth.falling[0][0] * earth.R; var far0 := pet.pos.distance_to(at)
	check(earth.danger(here()) != Vector3.ZERO, "落ちる前から、あたり一帯が危ない所になる")
	await secs(4)
	check(pet.scared > 0 and pet.pos.distance_to(at) > far0 + 15, "動物は隕石から急いで離れる %.0f" % (pet.pos.distance_to(at) - far0))
	check(earth.craters.is_empty(), "ゆっくり落ちてくる")
	check(await until(func(): return earth.craters.size() == 1, 14), "落ちる")
	if earth.craters.is_empty(): return
	var c: Planet.Crater = earth.craters[0]
	check(earth.dip(c.dir) < -60 and c.r > 400, "地面が広く深くえぐれる")
	check(earth.falling.is_empty() and earth.danger(c.dir * earth.R) != Vector3.ZERO and earth.danger(here()) == Vector3.ZERO, "落ちた後は、えぐれた跡だけが危ない所")
	check(Species.of(earth.body.habitat()).all(func(s): return not s.lives_at(earth, c.dir)), "えぐれた跡には、どの生き物も寄りつかない")
	check(earth.things_near(c.dir * (earth.R + before), 40).all(broken), "一帯の木が消える")
	check(await until(func(): return earth.pending.is_empty() and earth.done.is_empty(), 60), "地形を作り直す")
	await frames(5)
	# 見えている地形と当たり判定が一致すること
	var k: Vector4i = earth.chunks.keys().filter(func(q): return q.y == earth.max_depth).reduce(func(a, b): return a if earth.chunks[a].center.distance_to(c.dir * earth.R) < earth.chunks[b].center.distance_to(c.dir * earth.R) else b)
	var v: Vector3 = earth.chunks[k].mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX][13 * Planet.W + 13]
	near_eq(v.length(), earth.R + earth.height(v.normalized()), .05, "作り直した地形の高さ")
	await stand(c.dir * earth.R)
	await secs(1)
	check(earth.height(here().normalized()) < earth.sea, "海面より深くえぐれる")
	near_eq(here().length() - earth.R, earth.wade(here().normalized()), .1, "水のたまった底に立てる")
	g.load_system(1)
	await frames(2)
	earth = planet("地球")
	eq(earth.craters.size(), 1, "星系を出入りしても残る")
	await land(earth, spot)
	g.fauna.wait = 1e9
	await stand(earth.craters[0].dir * earth.R)
	await cast("万象再生")
	check(earth.craters.is_empty() and absf(earth.dip(c.dir)) < .01, "再生で大地が戻る")
	await secs(1)

func town() -> void:
	title = "建物"
	var c := earth.cities[0]
	await stand(c.at(100, 17).origin)
	await until(func(): return not c.people.is_empty(), 3)
	var b: City.Building = c.buildings.filter(func(q): return q.radius > 4 and Vector2(q.x - 100, q.z - 17).length() < 40)[0]
	var f: Fragile = c.things.filter(func(q): return q.building == b)[0]
	var wall := c.at(b.x + b.radius + 14, b.z).origin
	await stand(wall)
	await look(c.at(b.x, b.z, 4).origin)
	check(earth.push_out(f.pos(), .5) != f.pos(), "建物には当たり判定がある")
	await cast("光輪乱舞")
	check(await until(func(): return b.broken and broken(f), 3), "技で建物が崩れる")
	check(earth.push_out(f.pos(), .5) == f.pos() and earth.building_near(f.pos()) != b, "跡地は歩けて、中には入れない")
	check(c._rubble.size() >= 1, "瓦礫が残る")
	await secs(2)   # 光の輪が止むまで
	await cast("万象再生")
	check(not b.broken and c._rubble.is_empty() and earth.push_out(f.pos(), .5) != f.pos(), "再生で建物が戻る")
	await secs(2)

func stopping() -> void:
	title = "時間"
	var p := earth.cities[0].people[0]
	await stand(p.node.position + p.node.position.normalized().cross(Vector3.UP).normalized() * 20)
	await cast("時空凍結")
	check(m.frozen > 9, "止まる")
	await frames(2)
	var at := p.node.position; var t := g.clock; var mp := m.mp
	var me := here()
	await hold([KEY_W], 1)
	check(p.node.position == at and g.clock == t, "住人も世界の時計も止まる")
	check(here().distance_to(me) > 3, "自分は動ける"); eq(m.mp, mp, "止めている間は魔力が戻らない")
	await cast("時空凍結"); check(said("すでに"), "重ねがけはできない")
	await secs(10)
	check(m.frozen == 0 and g.clock > t and p.node.position != at, "動き出す"); check(g.heavens.env.adjustment_saturation > .5, "色が戻る")
	await stand(spot * earth.R)
	await secs(9)
	me = here()
	await hold([KEY_W, KEY_SHIFT], 3)
	g.hull = 40.0; g.since_hit = 0
	check(here().distance_to(me) > 25)
	await secs(3)
	await cast("因果逆行")
	check(here().distance_to(me) < 3 and g.hull > 90, "8秒前の場所と体力に戻る %s" % here().distance_to(me))

func moving() -> void:
	title = "空間"
	await stand(spot * earth.R + spot.cross(Vector3.UP).normalized() * 40)
	var me := here()
	g.walker.pitch = .6
	await frames(2)
	await cast("瞬間転移")
	check(here().distance_to(me) > 55 and here().length() > me.length() + 20, "視線の先の空へ跳ぶ")
	g.hull = g.progress.max_hull()
	await until(func(): return g.walker.grounded, 15)
	eq(g.hull, g.progress.max_hull(), "落ちても傷つかない")
	await cast("次元開門")
	check(g.walker.pos.distance_to(g.ship.position) < 13, "船のそばへ戻る")
	await cast("天翔浮遊")
	g.walker.pitch = .5
	await hold([KEY_W, KEY_SHIFT], 5)
	check(here().length() - earth.R - earth.ground(here().normalized()) > 40, "視線の向きに飛べる")
	g.walker.floating = .1
	await until(func(): return g.walker.grounded, 20)
	eq(g.hull, g.progress.max_hull(), "切れて落ちても傷つかない")

func living() -> void:
	title = "生命"
	g.hull = 30.0
	await cast("完全治癒"); eq(g.hull, g.progress.max_hull(), "全快")
	await cast("完全治癒"); check(said("傷はない"))
	await stand(spot * earth.R + spot.cross(Vector3.UP).normalized() * 60)
	g.fauna.clear(); g.fauna.wait = 1e9
	await cast("幻獣召喚")
	eq(g.fauna.list.size(), 1, "生き物が来る")
	if g.fauna.list.is_empty(): return
	var c := g.fauna.list[0]
	check(c.follow > 50 and c.pos.distance_to(here()) < 14, "友としてそばに現れる")
	check(await until(func(): return g.prompt().contains(c.species.name + "に乗る"), 15), "そのまま乗れる " + g.prompt())
	g.fauna.scatter(here(), 50)
	var d := c.pos.distance_to(here())
	await secs(3); check(c.pos.distance_to(here()) > d, "爆発には驚いて逃げる")

# 目の前 far m に敵を置いて、そちらを向く
func foe(k: String, far: float) -> Monsters.Foe:
	g.monsters.clear()
	var d := (here() + g.walker.facing * far).normalized()
	var f := g.monsters.spawn(earth, k, d * (earth.R + earth.height(d)), -g.walker.facing)
	f.hp = 1e6; f.bite = 1e9; f.slam = 1e9   # 倒れず、噛まず、大技も出さない
	await look(f.heart())
	return f

func foes() -> void:
	title = "敵"
	var mo := g.monsters
	await stand(spot * earth.R + spot.cross(Vector3.UP).normalized() * 90)
	eq(Monsters.kinds(earth).size(), 4, "星ごとに4種"); check(Monsters.kinds(earth).any(func(k): return Monsters.KINDS[k][4] > 4), "巨体も出る")
	check(await until(func():
		mo.wait = minf(mo.wait, 0)
		return not mo.list.is_empty(), 8), "街の外を歩くと現れる")
	mo.wait = 1e9
	for n in ["次元断裂", "暗黒太陽崩壊", "幽冥封域斬獄", "万雷天墜", "灼天落日", "氷獄絶界", "暴嵐竜巻", "天断大刃", "巨神鉄槌", "千樹縛鎖", "時空断層", "万剣降臨", "紅蓮流星群", "光輪乱舞", "九天雷獄", "天河瀑流", "終焉新星", "天地開闢"]:
		var f := await foe("岩巨像", 24)
		await cast(n)
		check(await until(func(): return f.hp < 1e6, 9), n + " が敵に当たる")
		await until(func(): return earth.get_children().filter(func(c): return c is Arcana.Stage).is_empty(), 12)
	for k in Monsters.KINDS.keys().slice(Monsters.HUGE):   # 巨体にも、出てくる距離から当たる
		for n in ["光輪乱舞", "万雷天墜", "巨神鉄槌"]:
			var f := await foe(k, 110)
			await cast(n)
			check(await until(func(): return f.hp < 1e6, 9), "%s が %s に当たる" % [n, k])
			await until(func(): return earth.get_children().filter(func(c): return c is Arcana.Stage).is_empty(), 12)
	await stand(meadow(earth, Planet.latlon(45, 50)) * earth.R); await secs(1)   # 技でえぐれて段差だらけの土地を離れる
	var wolf := await foe("影狼", 12); wolf.bite = 0; g.hull = g.progress.max_hull()
	var far := wolf.pos.distance_to(here())
	check(await until(func(): return g.hull < g.progress.max_hull(), 6), "寄ってきて噛みつく")
	check(wolf.pos.distance_to(here()) < far, "こちらへ近づく")
	var big := await foe("巨人", 30); big.slam = 0; big.hp = 900; g.hull = g.progress.max_hull()
	check(await until(func(): return g.hull < g.progress.max_hull(), 4), "巨体は踏みつけの衝撃で傷を負わせる")
	big = await foe("巨人", 30); big.slam = 0; g.hull = g.progress.max_hull(); await secs(.9); g.walker.rise = 9; g.walker.grounded = false; await secs(.6)
	eq(g.hull, g.progress.max_hull(), "跳べばかわせる")
	big.queue_free(); g.monsters.list.erase(big); big = await foe("巨人", 130); big.slam = 0; g.hull = g.progress.max_hull()
	check(await until(func(): return g.hull < g.progress.max_hull(), 4), "遠い巨体は、足もとから噴き上がる連弾で狙う")
	big.queue_free(); g.monsters.list.erase(big)
	var eye := await foe("凝視眼", 40); eye.slam = 0; g.hull = g.progress.max_hull()
	check(await until(func(): return g.hull < g.progress.max_hull(), 4), "浮く敵は光弾を撃つ")
	eye = await foe("凝視眼", 40); eye.slam = 0; g.hull = g.progress.max_hull(); await frames(3); eye.bite = 1e9
	for i in 120: m._swing = .2; await frames(1)   # 刃を振り続ける
	check(g.hull == g.progress.max_hull() and eye.hp < 1e6 and said("弾き返した"), "光弾は、光の刃で斬ると撃った相手へ弾き返せる")
	big = await foe("岩巨像", 20); await cast("天断大刃"); await secs(.5); check(g.monsters.pops.size() > 0 and big.lift > 0, "当てると数字が出て、敵が跳ね上がる")
	eq([Monsters.zone_kind("巨人", .9), Monsters.zone_kind("巨人", .4), Monsters.zone_kind("巨人", .1)], ["氷山塊", "岩山獣", "巨人"], "地球の巨体は土地に合う: 極地は氷山、乾いた帯は岩山")
	check(not Monsters.BOSS in Monsters.kinds(earth), "巨神はふつうの敵に混ざらない")
	check(g.planets.all(func(q): return Monsters.kinds(q).all(func(k): return Monsters.KINDS[k][5] < 1000)), "剣の将は、どの星でもふだんの顔ぶれに入らない")
	await stand(meadow(earth, Planet.latlon(20, 30)) * earth.R)   # 技でえぐれていない土地で
	mo.clear()
	check(await until(func():   # 出る向きは乱数。海や街に当たれば次の機会を待つ
		mo.boss_wait = minf(mo.boss_wait, 0)
		return mo.list.size() == 1 and mo.list[0].kind == Monsters.BOSS and mo.list[0].pos.distance_to(here()) > 200, 5), "まれに、地平に巨神が現れる")
	mo.boss_wait = 1e9
	mo.clear(); mo.pack = 1.0; var packed := false
	for i in 40:   # 巨体を引くこともあるので、群れが出るまで何度か
		mo.clear(); mo.wait = 0; await frames(2)
		if mo.list.size() >= 4: packed = true; break
	check(packed and said("群れ"), "小さな敵は、ときどき群れで現れる"); mo.wait = 1e9; mo.pack = 0; mo.clear()
	var god := await foe(Monsters.BOSS, 300); god.slam = 0; g.hull = g.progress.max_hull()
	check(await until(func(): return g.hull < g.progress.max_hull(), 4), "巨神は遠くから、目の光で地を焼く")
	m.imbue = 5; m._tint = Arcana.VOID; var g0: float = god.hp; g.monsters._hit(god, 10); m.imbue = 0
	check(g0 - god.hp >= 15 and said("弱点を突いた"), "弱点の力を宿して打つと 1.5 倍効く %s" % (g0 - god.hp))
	await secs(1.5); check(g.heavens.dread > .5, "巨神がいる間は空が暗む %s" % g.heavens.dread)
	god.hp = 1; g.monsters._hit(god, 10); check(god.dying >= 0 and said("巨神を討ち取った"), "巨神を倒すと、光の柱が天へ抜ける")
	Engine.time_scale = 1; await secs(1); g.hull = g.progress.max_hull(); mo.clear()
	big = await foe("岩巨像", 15); m.mp = 50; Input.action_press("fire"); await secs(1.2); Input.action_release("fire")
	check(1e6 - big.hp >= 130 and m.mp >= 50, "左クリックの光の刃は、魔力を使わず三振りで斬る %s" % (1e6 - big.hp))
	big = await foe("岩巨像", 10); g.hull = g.progress.max_hull(); g.walker.pos += here().normalized() * 40; g.walker.grounded = false; g.walker.rise = 0; await frames(2)
	Input.action_press("fire"); await frames(3); Input.action_release("fire")
	check(await until(func(): return g.walker.grounded, 3) and 1e6 - big.hp >= 100, "空中で振ると落下斬り。着地の衝撃で敵を打つ %s" % (1e6 - big.hp))
	eq(g.hull, g.progress.max_hull(), "落下斬りでは墜落の傷を受けない")
	big = await foe("岩巨像", 10); m._swing = -5; await secs(1.5); check(m._away > .9, "振っていない間は、敵がいても刃を画面に出さない %s" % m._away)
	m._swing = 0; m.strike(); await frames(20); check(m._away < .1, "振ると刃が出る %s" % m._away)
	big.poise = -1e9; m._swing = 0; var r0: float = here().length()
	Input.action_press("fire"); await frames(1); Input.action_press("jump"); await frames(3); Input.action_release("jump"); await secs(.7)
	check(here().length() - r0 > 10 and 1e6 - big.hp >= 60, "振りながら跳ぶと斬り上げ。高く舞い上がる %s" % (here().length() - r0))
	var hp1: float = big.hp; check(await until(func(): return g.walker.grounded, 4) and hp1 - big.hp >= 100, "そのまま振り続けると落下斬りにつながる"); Input.action_release("fire")
	eq(g.hull, g.progress.max_hull(), "斬り上げからの着地で傷を受けない")
	big = await foe("岩巨像", 20); big.poise = -1e9; g.walker.dodge_wait = 0; m._swing = 0; var w0: Vector3 = g.walker.pos
	g.walker.dash(Vector2.ZERO, here().normalized()); m._rush(); await secs(.5)
	check(1e6 - big.hp >= 130 and g.walker.pos.distance_to(w0) > 20, "回避の勢いで振ると駆け抜け斬り。遠くまで抜けて斬る %s" % (1e6 - big.hp))
	title = "残影"
	big = await foe("岩巨像", 20); m.chain = 0; m._chain_t = 0; await cast("巨神鉄槌"); await secs(2.5); var one := 1e6 - big.hp; big.hp = 1e6
	await cast("残影三重"); check(m.echo > 14, "残影が立つ"); m._chain_t = 0
	await cast("巨神鉄槌"); await secs(3.5)
	near_eq(1e6 - big.hp, one * 3, 1, "放った技が三重になる"); check(mo.combo >= 3, "続けて当てると連撃が数えられる")
	m.echo = 0; await secs(4.2); eq(mo.combo, 0, "間があくと連撃は途切れる")
	big = await foe("巨人", 40); big.hp = 1e6; await cast("天断大刃"); await secs(.5)
	check(big.down > 0 and big.held > 0 and said("体勢を崩した"), "巨体は、大きく打たれると体勢を崩して動けなくなる")
	var h2: float = big.hp; g.monsters._hit(big, 10); near_eq(h2 - big.hp, 15, .01, "崩れている間は 1.5 倍効く")
	m.chain = 0; m._chain_t = 0; await cast("天断大刃"); eq(m.chain, 0, "一発目は連携なし")
	await cast("光輪乱舞"); eq([m.chain, m.power], [1, Magic.POWER * 1.15], "違う技を続けると連携: 威力が増す")
	await cast("光輪乱舞"); eq(m.chain, 0, "同じ技を続けると連携は切れる")
	m._chain_t = 0; await frames(2)
	var trees := earth.things_near(here(), 300).filter(func(t): return t.kind == Fragile.TREE and not earth.scars.has(t.id) and t.pos().distance_to(here()) > 60)
	if not trees.is_empty():
		g.monsters.clear(); var stomper := g.monsters.spawn(earth, "巨人", trees[0].pos(), -g.walker.facing); stomper.hp = 1e6; stomper.bite = 1e9; stomper.slam = 1e9
		check(await until(func(): return earth.scars.has(trees[0].id), 5), "巨体は、行く手の木を踏み倒して進む")
	big = await foe("巨人", 40); big.hp = 300; var c0: int = g.progress.crystals; g.monsters._hit(big, 200)
	check(big.broke and g.progress.crystals >= c0 + 5, "巨体を削ると外殻が砕けてクリスタルが出る")
	eq(big.find_children("*", "MeshInstance3D", true, false)[0].get_surface_override_material(0).get_shader_parameter("veins"), 2.6, "砕けた体は、ひびが強く光る")
	check(big.rage and said("怒り狂った"), "巨体は体力が4割を切ると怒り狂う"); big.slam = 0; g.monsters._special(earth, big, here(), 0.0)
	check(big.slam < 4, "怒ると大技の間が詰まる %s" % big.slam); g.hull = g.progress.max_hull(); g.monsters.clear(); await secs(2); g.hull = g.progress.max_hull()
	m.imbue = 0; await cast("紅蓮流星群"); check(m.imbue > 11 and m._tint == Arcana.FIRE, "放った技の力が刃に宿る")
	for s in g.get_tree().get_nodes_in_group("spell"): s.free()   # 降りつづける技が、刃の威力の計りに混ざらないように
	big = await foe("岩巨像", 15); big.poise = -1e9; m._hits = 0; m._swing = 0; m.strike(); var d1: float = 1e6 - big.hp
	m.imbue = 0; big.hp = 1e6; m._hits = 0; m._swing = 0; m.strike(); near_eq(d1 / (1e6 - big.hp), 1.5, .01, "宿っている間、光の刃は 1.5 倍強い")
	big.hp = 1e6; big.poise = -1e9; m._hits = 2; m._swing = 0; m.strike(); var d3: float = 1e6 - big.hp
	big.hp = 1e6; big.poise = -1e9; m.counter = 1; m._hits = 1; m._swing = 0; m.strike(); near_eq((1e6 - big.hp) / d3, 3.0, .01, "見切りの直後の一振りは、三倍の反撃になる"); eq(m.counter, 0.0, "反撃は一度きり")
	g.monsters.clear(); await secs(2.5)
	await frames(2); var fog0: float = g.heavens.env.fog_density; g.heavens.gale = 1.0; await frames(2)
	check(g.heavens.env.fog_density > fog0 * 5, "砂嵐・吹雪のあいだは、すぐ先も霞む"); g.heavens.gale = 0; await frames(2)
	m.chain = 0; m._chain_t = 0; g.heavens.rain = 1.0; await cast("万雷天墜"); near_eq(m.power, Magic.POWER * 45 / 40 * 1.3, .01, "雨の中では、雷の技が強くなる"); g.heavens.rain = 0
	g.monsters.clear(); await secs(3); m._chain_t = 0; await frames(2)
	var spi := await foe("紫蜘蛛", 30); spi.slam = 0; g.hull = g.progress.max_hull()
	check(await until(func(): return g.monsters.snare > 0, 4) and said("糸"), "大蜘蛛の糸に当たると足が鈍る"); await frames(2); near_eq(g.walker.boost, .45, .01)
	g.monsters.snare = 0; g.monsters.clear(); g.hull = g.progress.max_hull(); await frames(2)
	var gol := await foe("岩巨像", 40); gol.slam = 0; g.hull = g.progress.max_hull()
	check(await until(func(): return g.hull < g.progress.max_hull(), 4), "岩の巨像は、離れた相手の足もとを砕く")
	g.monsters.clear(); g.hull = g.progress.max_hull(); await secs(2); g.hull = g.progress.max_hull()
	title = "解放"
	big = await foe("巨人", 150); m.awake = 20; var h1: float = big.hp; await tap(KEY_R); await secs(1.6)
	check(m.awake == 0 and h1 - big.hp >= 1500 and said("奥義"), "解放中にもう一度押すと奥義。見渡すかぎりの敵を斬る %s" % (h1 - big.hp))
	await secs(.5)
	m.surge = 0; await tap(KEY_R); check(m.awake == 0 and said("たまっていない"), "たまるまで解放できない")
	big = await foe("岩巨像", 20); await cast("天断大刃"); await secs(.5); check(m.surge > .2, "当てるとゲージがたまる %s" % m.surge)
	m.surge = 1; var hp0 := big.hp; await tap(KEY_R)
	check(m.awake > 19 and big.hp < hp0 and m.surge == 0, "解放でまわりの敵を吹き飛ばす")
	big.hp = 1e6; await cast("天断大刃"); await frames(2)
	check(m.power == Magic.POWER * Magic.AWAKE and 1e6 - big.hp > 700, "解放中は威力が増す %s" % (1e6 - big.hp))
	var was := here(); await hold([KEY_W], 1); check(here().distance_to(was) > 9, "足が速くなる")
	m.awake = .1; await secs(.3); eq([m.awake, g.walker.boost], [0.0, 1.0], "時間が来ると元に戻る")
	title = "敵"
	wolf = await foe("影狼", 12)
	wolf.hp = 1; wolf.bite = 1e9
	var had: int = g.progress.crystals
	await look(wolf.heart()); await cast("光輪乱舞")
	check(await until(func(): return wolf.dying >= 0, 3) and said("モンスターを討伐"), "倒せる"); eq(g.progress.crystals, had + Progress.REWARD.monster, "倒すとクリスタル")
	await secs(1.5); check(mo.list.is_empty(), "倒れた敵は消える")
	g.hull = g.progress.max_hull()

func planets() -> void:
	title = "惑星"
	earth.fill(here(), 3000)   # 大技の跡を埋めて、あとでまた降りられるように
	await cast("星核粉砕"); check(said("宇宙船で"), "地上では唱えられない")
	await boarded()
	await cast("星核粉砕"); check(not g.progress.scars.has("planet:1:2"), "近すぎると唱えられない")
	var aim := func(p: Planet, far: float) -> void:
		var dir := Vector3(-1, .3, .2).normalized()
		g.ship.position = p.position + dir * p.R * far
		g.ship.basis = Basis.looking_at(-dir)
		g.ship.stop(); g.ship.turn = Vector2.ZERO
		await frames(3)
	await aim.call(earth, 4)
	await cast("星核粉砕")
	check(m.mp < 2, "魔力をすべて使う")
	check(await until(func(): return planet("地球").shattered, 5), "砕ける")
	var q := planet("地球")
	check(not q.landable and q.debris and g.planets[2] == q and g.planets.size() == Galaxy.bodies(1, "").size(), "同じ場所にかけらが残る")
	await secs(3)
	g.ship.position = q.position + Vector3(q.R * .5, 0, 0)
	await secs(1)
	eq([g.mode, g.prompt()], [g.Mode.FLY, ""], "かけらの間を飛べるが着陸はできない")
	g.damage(9999, "試験"); await frames(3)
	eq(g.mode, g.Mode.FLY, "復帰地点の星がなくても復帰できる")
	g.load_system(1); await frames(3)
	check(planet("地球").shattered, "出入りしても砕けたまま")
	await aim.call(planet("地球"), 4)
	await cast("星辰再誕")
	check(await until(func(): return not planet("地球").shattered, 8), "よみがえる")
	earth = planet("地球")
	check(earth.landable and earth.cities.size() == 24 and not g.progress.scars.has("planet:1:2"), "街も元どおり")
	await land(earth, spot)
	await boarded()
	await aim.call(planet("木星"), 4)
	await cast("星核粉砕")
	check(await until(func(): return planet("木星").shattered, 5), "ガス惑星も砕ける")
	await aim.call(planet("火星"), 9)
	await cast("次元開門")
	near_eq(g.ship.position.distance_to(planet("火星").position), planet("火星").R * 1.7, 60, "狙った惑星の前へ")
	var from: Vector3 = g.ship.position - planet("火星").position
	g.ship.basis = Basis.looking_at(from.normalized()); await frames(3)
	await cast("瞬間転移")
	check((g.ship.position - planet("火星").position).distance_to(from) > 500, "船ごと跳ぶ")
	g.combat.spawn()
	g.combat.pirates[0].position = g.ship.position - g.ship.basis.z * 600
	await cast("光輪乱舞"); check(await until(func(): return not g.combat.active(), 4), "技で海賊を倒す")
	g.load_system(0); await frames(3)
	await aim.call(g.planets[0], 3)
	await cast("星核粉砕"); check(said("魔法さえ飲み込む") and not g.planets[0].shattered, "中心核は壊せない")
