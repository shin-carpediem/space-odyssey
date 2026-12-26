extends "res://tests/play.gd"
# 魔法: 13の呪文が効き、壊したものが残り、元に戻せること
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
	await tap(KEY_4); eq(m.current.name, "瞬間移動")
	await tap(KEY_4); eq(m.current.name, "転移門", "同じ系統で次の呪文")
	await tap(KEY_4); await tap(KEY_4); eq(m.current.name, "瞬間移動", "一周する")
	for i in Magic.SCHOOLS.size(): check(m.spells.any(func(s): return s.school == i), "空の系統がない")
	m.mp = 5.0
	var at: Vector3 = g.ship.position
	await cast("瞬間移動", false)
	check(said("魔力が足りない") and g.ship.position.distance_to(at) < 50, "魔力が足りないと唱えられない")
	await secs(2); check(m.mp > 14 and m.mp < 19, "魔力は時間で戻る")
	await cast("風の刃"); near_eq(m.mp, Magic.MP, .3, "失敗では魔力が減らない")
	check(said("地上"), "失敗の理由が出る")

func trees() -> void:
	title = "木と岩"
	await until(func(): return earth.things_near(spot * earth.R, 120).size() > 5, 20)
	var tree: Fragile = earth.things_near(spot * earth.R, 300).filter(func(f): return f.kind == Fragile.TREE)[0]
	await stand(tree.pos() + tree.pos().cross(Vector3.UP).normalized() * 12)
	await look(tree.pos() + tree.pos().normalized() * 2)
	await cast("風の刃")
	check(broken(tree), "風の刃で木が倒れる"); near_eq(m.mp, 95, .5, "消費 5")
	check(earth.things_near(tree.pos(), 40).any(func(f): return not broken(f)), "遠くの木は残る")
	await secs(3)
	await cast("再生")
	check(not broken(tree), "再生で木が戻る")
	await secs(2)
	await look(tree.pos() + tree.pos().normalized() * 3)
	await cast("爆裂")
	check(broken(tree), "爆裂は当たり判定のない木にも当たる")
	await cast("再生"); check(not broken(tree))
	await cast("再生"); check(said("壊れたものはない"), "壊れていなければ何もしない")

func meteor() -> void:
	title = "隕石"
	await stand(spot * earth.R)
	var at := (here() + here().normalized().cross(Vector3.UP).normalized() * 200).normalized() * earth.R
	at = at.normalized() * (earth.R + earth.ground(at.normalized()))
	await stand(at + at.normalized().cross(Vector3.UP).normalized() * -130)
	var before := earth.height(at.normalized())
	g.walker.pos += at.normalized() * 60; g.walker.grounded = false; g.walker.soft = true
	await look(at)
	await cast("隕石落とし")
	var hits: Array = g.progress.scars.craters.get("1:2", [])
	eq(hits.size(), 0, "落ちてくるまで間がある")
	check(await until(func(): return earth.craters.size() == 1, 5), "落ちる")
	if earth.craters.is_empty(): return
	var c: Planet.Crater = earth.craters[0]
	check(earth.dip(c.dir) < -12, "地面がえぐれる")
	check(earth.things_near(c.dir * (earth.R + before), 40).all(broken), "一帯の木が消える")
	check(await until(func(): return earth.pending.is_empty() and earth.done.is_empty(), 20), "地形を作り直す")
	await frames(5)
	# 見えている地形と当たり判定が一致すること
	var k: Vector4i = earth.chunks.keys().filter(func(q): return q.y == earth.max_depth).reduce(func(a, b): return a if earth.chunks[a].center.distance_to(c.dir * earth.R) < earth.chunks[b].center.distance_to(c.dir * earth.R) else b)
	var v: Vector3 = earth.chunks[k].mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX][13 * Planet.W + 13]
	near_eq(v.length(), earth.R + earth.height(v.normalized()), .05, "作り直した地形の高さ")
	await stand(c.dir * earth.R)
	await secs(1)
	near_eq(here().length() - earth.R, earth.height(here().normalized()), .1, "クレーターの底に立てる")
	g.load_system(1)
	await frames(2)
	earth = planet("地球")
	eq(earth.craters.size(), 1, "星系を出入りしても残る")
	await land(earth, spot)
	g.fauna.wait = 1e9
	await stand(earth.craters[0].dir * earth.R)
	await cast("再生")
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
	await cast("爆裂")
	check(b.broken and broken(f), "爆裂で建物が崩れる")
	check(earth.push_out(f.pos(), .5) == f.pos() and earth.building_near(f.pos()) != b, "跡地は歩けて、中には入れない")
	eq(c._rubble.size(), 1, "瓦礫が残る")
	await cast("再生")
	check(not b.broken and c._rubble.is_empty() and earth.push_out(f.pos(), .5) != f.pos(), "再生で建物が戻る")
	await secs(2)

func stopping() -> void:
	title = "時間"
	var p := earth.cities[0].people[0]
	await stand(p.node.position + p.node.position.normalized().cross(Vector3.UP).normalized() * 20)
	await cast("時間停止")
	check(m.frozen > 9, "止まる")
	await frames(2)
	var at := p.node.position; var t := g.clock; var mp := m.mp
	var me := here()
	await hold([KEY_W], 1)
	check(p.node.position == at and g.clock == t, "住人も世界の時計も止まる")
	check(here().distance_to(me) > 3, "自分は動ける"); eq(m.mp, mp, "止めている間は魔力が戻らない")
	await cast("時間停止"); check(said("すでに"), "重ねがけはできない")
	await secs(10)
	check(m.frozen == 0 and g.clock > t and p.node.position != at, "動き出す"); check(not g.heavens.env.adjustment_enabled, "色が戻る")
	await stand(spot * earth.R)
	await secs(9)
	me = here()
	await hold([KEY_W, KEY_SHIFT], 3)
	g.hull = 40.0; g.since_hit = 0
	check(here().distance_to(me) > 25)
	await secs(3)
	await cast("逆行")
	check(here().distance_to(me) < 3 and g.hull > 90, "8秒前の場所と体力に戻る %s" % here().distance_to(me))

func moving() -> void:
	title = "空間"
	await stand(spot * earth.R + spot.cross(Vector3.UP).normalized() * 40)
	var me := here()
	g.walker.pitch = .6
	await frames(2)
	await cast("瞬間移動")
	check(here().distance_to(me) > 55 and here().length() > me.length() + 20, "視線の先の空へ跳ぶ")
	g.hull = g.progress.max_hull()
	await until(func(): return g.walker.grounded, 15)
	eq(g.hull, g.progress.max_hull(), "落ちても傷つかない")
	await cast("転移門")
	check(g.walker.pos.distance_to(g.ship.position) < 13, "船のそばへ戻る")
	await cast("浮遊")
	g.walker.pitch = .5
	await hold([KEY_W, KEY_SHIFT], 5)
	check(here().length() - earth.R - earth.ground(here().normalized()) > 40, "視線の向きに飛べる")
	g.walker.floating = .1
	await until(func(): return g.walker.grounded, 20)
	eq(g.hull, g.progress.max_hull(), "切れて落ちても傷つかない")

func living() -> void:
	title = "生命"
	g.hull = 30.0
	await cast("治癒"); eq(g.hull, g.progress.max_hull(), "全快")
	await cast("治癒"); check(said("傷はない"))
	await stand(spot * earth.R + spot.cross(Vector3.UP).normalized() * 60)
	g.fauna.clear(); g.fauna.wait = 1e9
	await cast("召喚")
	eq(g.fauna.list.size(), 1, "生き物が来る")
	if g.fauna.list.is_empty(): return
	var c := g.fauna.list[0]
	check(c.follow > 50 and c.pos.distance_to(here()) < 14, "友としてそばに現れる")
	check(await until(func(): return g.prompt().contains(c.species.name + "に乗る"), 15), "そのまま乗れる " + g.prompt())
	g.fauna.scatter(here(), 50)
	var d := c.pos.distance_to(here())
	await secs(3); check(c.pos.distance_to(here()) > d, "爆発には驚いて逃げる")

func planets() -> void:
	title = "惑星"
	await cast("惑星崩壊"); check(said("宇宙船で"), "地上では唱えられない")
	await boarded()
	await cast("惑星崩壊"); check(not g.progress.scars.has("planet:1:2"), "近すぎると唱えられない")
	var aim := func(p: Planet, far: float) -> void:
		var dir := Vector3(-1, .3, .2).normalized()
		g.ship.position = p.position + dir * p.R * far
		g.ship.basis = Basis.looking_at(-dir)
		g.ship.stop(); g.ship.turn = Vector2.ZERO
		await frames(3)
	await aim.call(earth, 4)
	await cast("惑星崩壊")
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
	await cast("惑星再誕")
	check(await until(func(): return not planet("地球").shattered, 8), "よみがえる")
	earth = planet("地球")
	check(earth.landable and earth.cities.size() == 6 and not g.progress.scars.has("planet:1:2"), "街も元どおり")
	await land(earth, spot)
	await boarded()
	await aim.call(planet("木星"), 4)
	await cast("惑星崩壊")
	check(await until(func(): return planet("木星").shattered, 5), "ガス惑星も砕ける")
	await aim.call(planet("火星"), 9)
	await cast("転移門")
	near_eq(g.ship.position.distance_to(planet("火星").position), planet("火星").R * 1.7, 60, "狙った惑星の前へ")
	var from: Vector3 = g.ship.position - planet("火星").position
	g.ship.basis = Basis.looking_at(from.normalized()); await frames(3)
	await cast("瞬間移動")
	check((g.ship.position - planet("火星").position).distance_to(from) > 500, "船ごと跳ぶ")
	g.combat.spawn()
	g.combat.pirates[0].position = g.ship.position - g.ship.basis.z * 600
	await cast("爆裂"); check(not g.combat.active(), "爆裂で海賊を倒す")
	g.load_system(0); await frames(3)
	await aim.call(g.planets[0], 3)
	await cast("惑星崩壊"); check(said("魔法さえ飲み込む") and not g.planets[0].shattered, "中心核は壊せない")
