extends "res://tests/play.gd"
# 魔法: 30の呪文が効き、壊したものが残り、元に戻せること。敵を打つことは foes.gd が調べる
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
	await living()
	await planets()

func cast(n: String) -> void:
	m.current = m.spells.filter(func(s): return s.name == n)[0]
	g.hud.msgs.clear()
	await tap(KEY_Q)

func broken(f: Fragile) -> bool: return g.progress.scars.has(f.id)
func here() -> Vector3: return g.walker.pos - g.near.position

func choosing() -> void:
	title = "選ぶ"
	await tap(KEY_3); eq(m.current.name, "天断大刃")
	await tap(KEY_2); await tap(KEY_2); await tap(KEY_2); eq(m.current.name, "次元断裂", "生命と時空は一つの段に並ぶ")
	await tap(KEY_1); await tap(KEY_1); eq(m.current.name, "暗黒太陽崩壊", "同じ系統で次の呪文")
	await tap(KEY_1); await tap(KEY_1); eq(m.current.name, "巨星隕墜", "一周する")
	for i in Magic.SCHOOLS.size(): check(m.spells.any(func(s): return s.school == i), "空の系統がない")
	check(g.hud.spell_at(g.hud.spell_rect(1, 2).get_center()).name == "次元断裂" and g.hud.spell_at(g.hud.spell_rect(1, 3).get_center()) == null, "一覧の絵の位置から技が分かる (触る操作で、絵をじかに選ぶ)")
	var n0 := m.casts; await cast("巨星隕墜"); eq(m.casts, n0, "失敗は唱えた数に入らない")
	check(said("大地"), "失敗の理由が出る")

func trees() -> void:
	title = "木と岩"
	await until(func(): return earth.things_near(spot * earth.R, 120).size() > 5, 20)
	var tree: Fragile = earth.things_near(spot * earth.R, 300).filter(func(f): return f.kind == Fragile.TREE)[0]
	await stand(tree.pos() + tree.pos().cross(Vector3.UP).normalized() * 12)
	await look(tree.pos() + tree.pos().normalized() * 2)
	var n1 := m.casts; await cast("天断大刃"); await cast("天断大刃"); await cast("天断大刃"); eq(m.casts, n1 + 3, "何度でも続けて唱えられる")
	check(await until(func(): return broken(tree), 3), "技で木が倒れる")
	await secs(3)
	await cast("万象再生")
	check(not broken(tree), "再生で木が戻る")
	await secs(2)
	await look(tree.pos() + tree.pos().normalized() * 3)
	await cast("天断大刃")
	check(await until(func(): return broken(tree), 3), "当たり判定のない木にも当たる")
	check(not earth.falling.is_empty() and earth.danger(earth.falling[-1][0] * earth.R) != Vector3.ZERO, "技を放った所からは、生き物も住人も離れる")   # 的は木の先になることがあるので、木の位置では確かめない
	check(not earth.scars.wrecks.get("1:2", []).is_empty(), "壊した所に、地面の汚れた跡が残る")
	await secs(2.5)   # 大刃はゆっくり振り抜き、遠くのものは数コマに分けて壊れる。それが済んでから
	await cast("万象再生"); check(not broken(tree))
	check(await until(func(): return earth.scars.wrecks.get("1:2", []).is_empty(), 10), "再生で跡も消える")
	await cast("万象再生"); check(said("壊れたものはない"), "壊れていなければ何もしない")

func meteor() -> void:
	title = "隕石"
	earth.falling.clear()   # 前の技の、離れるべき所が残っている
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
	check(await until(earth.still, 5) and earth.dip(c.dir) < -60 and c.r > 400, "地面が広く深くえぐれる")
	check(earth.falling.is_empty() and earth.danger(c.dir * earth.R) != Vector3.ZERO and earth.danger(here()) == Vector3.ZERO, "落ちた後は、えぐれた跡だけが危ない所")
	check(Species.of(earth.body.habitat()).all(func(s): return not s.lives_at(earth, c.dir)), "えぐれた跡には、どの生き物も寄りつかない")
	check(earth.things_near(c.dir * (earth.R + before), 40).all(broken), "一帯の木が消える")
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
	var deep := earth.dip(c.dir); await cast("万象再生"); await until(func(): return earth.still(), 10)
	check(not earth.craters.is_empty() and earth.dip(c.dir) > deep * .9, "穴はすぐには埋まらず、少し浅くなるだけ")
	check(await until(func(): return earth.craters.is_empty(), 9) and absf(earth.dip(c.dir)) < .01, "再生で大地がゆっくり戻る")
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
	await cast("天断大刃")
	check(await until(func(): return b.broken and broken(f), 3), "技で建物が崩れる")
	check(earth.push_out(f.pos(), .5) == f.pos(), "跡地は歩ける")
	check(c._rubble.size() >= 1, "瓦礫が残る")
	await secs(2)   # 光の輪が止むまで
	await cast("万象再生")
	check(not b.broken and c._rubble.is_empty() and earth.push_out(f.pos(), .5) != f.pos(), "再生で建物が戻る")
	await secs(2)

func living() -> void:
	title = "生命"
	await stand(spot * earth.R + spot.cross(Vector3.UP).normalized() * 60)
	g.fauna.clear(); g.fauna.wait = 1e9
	g.fauna.summon(earth, (here().normalized() + g.walker.facing * 7 / earth.R).normalized(), -g.walker.facing); await frames(2)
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

func planets() -> void:
	title = "惑星"
	earth.fill(here(), 3000)   # 大技の跡を埋めて、あとでまた降りられるように
	await boarded()
	var aim := func(p: Planet, far: float) -> void:
		var dir := Vector3(-1, .3, .2).normalized()
		g.ship.position = p.position + dir * p.R * far
		g.ship.basis = Basis.looking_at(-dir)
		g.ship.stop(); g.ship.turn = Vector2.ZERO
		await frames(3)
	await aim.call(planet("火星"), 9)
	g.ship.position = planet("火星").position + (g.ship.position - planet("火星").position).normalized() * planet("火星").R * 1.7; g.ship.stop()
	var from: Vector3 = g.ship.position - planet("火星").position
	g.ship.basis = Basis.looking_at(from.normalized()); await frames(3)
	g.combat.spawn()
	g.combat.pirates[0].position = g.ship.position - g.ship.basis.z * 600
	await cast("蒼穹貫光"); check(await until(func(): return not g.combat.active(), 4), "技で海賊を倒す")
	Fx.fires = 0
	for i in Fx.FIRES + 5: Fx.fire(g, Vector3.UP * i, 1.0, 1.0)
	eq(Fx.fires, Fx.FIRES, "火事の数には上限がある")
