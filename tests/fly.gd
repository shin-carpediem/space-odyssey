extends "res://tests/play.gd"
# 宇宙船: 飛行・着陸・事故・ワープ・戦闘・結末

func run() -> void:
	await boot()
	await flying()
	await accidents()
	await landing()
	await combat()
	await warp()
	await ending()

func flying() -> void:
	title = "飛行"
	eq(g.mode, g.FLY, "宇宙から始まる"); eq(g.near.d.name, "地球", "最初は地球のそば")
	var earth := planet("地球")
	var gap: Vector3 = g.ship.position - earth.position
	g.shift_origin(Vector3(5000, -300, 20))
	check((g.ship.position - earth.position).distance_to(gap) < .1, "原点をずらしても位置関係は同じ")
	await ship_at(earth, Vector3(-1, .2, .3), 4000)
	var from: Vector3 = g.ship.position - earth.position
	var ahead: Vector3 = -g.ship.basis.z
	await hold([KEY_W], 4)
	var went: Vector3 = g.ship.position - earth.position - from
	check(g.speed > 150 and g.speed <= 261 and went.normalized().dot(ahead) > .99, "Wで前へ進む %s" % g.speed)
	await hold([KEY_SHIFT], 3)
	check(g.speed > 1000, "Shiftでブースト %s" % g.speed)
	check(g.ship.position.length() < 1200, "浮動原点が船を追う")
	await hold([KEY_S], 6)
	check(g.speed < 0 and g.speed >= -25, "Sで減速して後退 %s" % g.speed)
	var right: Vector3 = g.ship.basis.x
	await hold([KEY_A], .5)
	check(g.ship.basis.x.dot(right) < .8, "Aでロール")
	await ship_at(earth, meadow(earth, Planet.latlon(50, 60)), 150)
	await hold([KEY_W, KEY_SHIFT], 3)
	check(g.speed < 700, "地表近くでは最高速が下がる %s" % g.speed)
	check(g.pit.visible and not g.ext.visible, "操縦席からの眺め")
	await tap(KEY_V)
	check(not g.pit.visible and g.ext.visible, "Vで外からの眺め")
	await tap(KEY_V)
	await tap(KEY_M)
	check(g.hud.map_open, "Mで星図")
	from = g.ship.position
	await hold([KEY_W], .5)
	eq(g.ship.position, from, "星図を開いている間は止まる")
	await tap(KEY_ESCAPE)
	check(not g.hud.map_open, "Escで星図を閉じる")
	eq(g._bgm(), "morning", "地球の曲")
	await ship_at(earth, Vector3(-1, .2, .3), 30000)
	eq(g._bgm(), "jupiter", "宇宙の曲")

func accidents() -> void:
	var earth := planet("地球")
	title = "墜落"
	var field := meadow(earth, Planet.latlon(50, 60))
	await ship_at(earth, field, 60, true)
	g.speed = 200; g.vel = -g.ship.basis.z * 200
	for i in 200:
		await frames(1)
		var up: Vector3 = (g.ship.position - earth.position).normalized()
		if g.ship.position.distance_to(earth.position) < earth.R + earth.ground(up) + 2.4: check(false, "地面にめり込む"); break
	check(g.hull < g.max_hull(), "激突で損傷")
	g.hull = 50.0; g.since_hit = 0.0
	await secs(3); near_eq(g.hull, 50, .1, "被弾直後は回復しない")
	await secs(5); check(g.hull > 55, "しばらくすると回復する")

	title = "全損"
	for c in [[100, 50], [21, 10], [12, 10], [7, 7], [0, 0]]:
		g.crystals = c[0]
		g.damage(9999, "試験")
		eq(g.crystals, c[1], "%d 個からの減り方" % c[0])
		eq(g.hull, g.max_hull(), "全快で再開"); eq(g.mode, g.FLY, "船に戻る")
	# どの死に方でも、事故現場ではなく復帰地点に戻ること
	var home: Vector3 = g.checkpoint.planet.position + g.checkpoint.t.origin
	var back := func() -> bool: return g.ship.position.distance_to(g.checkpoint.planet.position + g.checkpoint.t.origin) < 60
	check(back.call(), "復帰地点に戻る")
	await ship_at(earth, earth.cities[0].c, 400)
	var tower: Vector3 = earth._on_city(earth.cities[0], 22, 0, 40).origin
	g.ship.position = earth.position + tower
	g.ship.basis = Basis.looking_at((earth._on_city(earth.cities[0], 0, 0, 40).origin - tower).normalized(), tower.normalized())
	g.speed = 250; g.vel = -g.ship.basis.z * 250; g.hull = 1.0
	await frames(3)
	check(said("建物に衝突"), "建物への衝突で全損"); check(back.call(), "建物の前に取り残されない")
	await ship_at(earth, field, 6, true)
	g.speed = 400; g.vel = -g.ship.basis.z * 400; g.hull = 1.0
	await frames(3)
	check(said("地表に激突"), "地表への激突で全損"); check(back.call(), "地表に取り残されない")
	g.hud.msgs.clear()
	g.ship.position = g.star.position + Vector3(0, 7000, 0); g.speed = 0; g.vel = Vector3.ZERO
	await frames(5)
	check(g.overheat and g.hull < g.max_hull(), "恒星に近づくと過熱")
	await until(func(): return said("恒星の熱"), 8)
	await frames(2)
	check(back.call() and not g.overheat, "過熱で全損")
	var jupiter := planet("木星")
	await ship_at(jupiter, Vector3.UP, 20, true)
	press(KEY_W, true)
	check(await until(func(): return said("ガスの超高圧"), 12), "ガス惑星に沈むと全損")
	press(KEY_W, false)
	await frames(2)
	check(back.call(), "ガス惑星から戻る")

func landing() -> void:
	title = "着陸"
	var earth := planet("地球")
	await ship_at(earth, ocean(earth), 30)
	check(not g.prompt().begins_with("[F]"), "海には着陸できない")
	await tap(KEY_F)
	eq(g.mode, g.FLY, "海では何も起きない")
	await ship_at(planet("木星"), Vector3.UP, 40)
	eq(g.prompt(), "", "ガス惑星には着陸できない")
	g.crystals = 0; g.worlds.clear()
	var spot := meadow(earth, Planet.latlon(50, 60))
	await ship_at(earth, spot, 200)
	eq(g.prompt(), "", "高すぎると着陸できない")
	await land(earth, spot)
	eq(g.crystals, 10, "初めての文明で +10"); check(g.worlds.has("earth"), "世界図鑑に載る")
	eq(g.checkpoint.planet, earth, "着陸地点が復帰地点になる")
	check(g.ext.visible and not g.pit.visible and g.gear.visible, "外から船体と着陸脚が見える")
	near_eq(g.ship.position.distance_to(earth.position), earth.R + earth.height((g.ship.position - earth.position).normalized()) + 1.5, .5, "船が地面に立つ")
	check(g.walker.distance_to(g.ship.position) < 12, "船のそばに降りる")
	await tap(KEY_F)
	check(await until(func(): return g.mode == g.FLY, 5), "乗り込める")
	check(g.alt > 15 and g.pit.visible, "離陸する")
	await land(earth, spot)
	eq(g.crystals, 10, "2度目の着陸では増えない")
	await boarded()

func combat() -> void:
	title = "戦闘"
	await ship_at(planet("地球"), Vector3(-1, .2, .3), 20000)
	var foe := func(off: Vector3) -> void:
		g._spawn_pirate()
		g.enemies[-1].n.position = g.ship.position + off
	foe.call(-g.ship.basis.z * 300)
	eq(g._bgm(), "mountain", "海賊が来ると曲が変わる")
	g.crystals = 0
	var hits := 0
	while not g.enemies.is_empty() and hits < 40:
		g._bolt(g.enemies[0].n.position + Vector3(0, 0, 30), Vector3(0, 0, -1400), true)
		hits += 1
		await frames(3)
	check(hits >= 4 and hits <= 10, "何発かで倒せる %d" % hits); eq(g.crystals, 6, "撃破で +6")
	g.upg.laser = 5
	foe.call(-g.ship.basis.z * 300)
	var strong := 0
	while not g.enemies.is_empty() and strong < 40:
		g._bolt(g.enemies[0].n.position + Vector3(0, 0, 30), Vector3(0, 0, -1400), true)
		strong += 1
		await frames(3)
	check(strong < hits, "威力の改造で早く倒せる %d" % strong)
	g.upg.laser = 0
	g.hull = 100.0
	g._bolt(g.ship.position + Vector3(0, 0, 20), Vector3(0, 0, -600), false)
	await frames(5)
	near_eq(g.hull, 92, .1, "敵弾で 8 の損傷")
	g._bolt(g.ship.position + Vector3(0, 50, 20), Vector3(0, 0, -600), false)
	await secs(2)
	check(g.bolts.is_empty(), "外れた弾は消える")
	g.hull = 100.0
	foe.call(g.ship.basis.z * 500)
	check(await until(func(): return g.hull < 100 or not g.bolts.is_empty(), 20), "海賊は撃ってくる")
	foe.call(g.ship.basis.x * 9000)
	await frames(2)
	eq(g.enemies.size(), 1, "遠くの海賊は諦める")
	g.hull = 1.0
	g._bolt(g.ship.position + Vector3(0, 0, 20), Vector3(0, 0, -600), false)
	await frames(4)
	check(said("海賊に撃墜") and g.enemies.is_empty() and g.bolts.is_empty(), "撃墜されると戦闘は終わる")

func warp() -> void:
	title = "ワープ"
	var here: Vector3 = g.systems[1].pos
	var by: Array = range(2, Galaxy.COUNT)
	by.sort_custom(func(a, b): return g.systems[a].pos.distance_to(here) < g.systems[b].pos.distance_to(here))
	var close: int = by[0]
	var edge: int = by.filter(func(i): return g.systems[i].pos.distance_to(here) > 115)[0]
	g.crystals = 500; g.relics.clear()
	eq(g.jump_error(1), "現在地"); eq(g.jump_error(edge), "航続距離外")
	g.upg.range = 1
	eq(g.jump_error(edge), "", "改造で航続が延びる")
	g.upg.range = 0
	check(g.jump_error(0).contains("座標が不明"), "中心核は隠されている")
	var cost: int = g.jump_cost(close)
	eq(cost, maxi(2, ceili(g.systems[close].pos.distance_to(here) / 12)), "費用")
	g.crystals = cost - 1
	eq(g.jump_error(close), "クリスタル不足")
	g.jump(close)
	eq([g.mode, g.sys_id, g.crystals], [g.FLY, 1, cost - 1], "条件を満たさなければ何も起きない")
	g.crystals = cost + 3
	var old: Planet = g.planets[0]
	g.jump(close)
	eq(g.mode, g.WARP); eq(g.crystals, 3, "費用を払う")
	check(await until(func(): return g.mode == g.FLY, 8), "到着する")
	eq(g.sys_id, close); check(not is_instance_valid(old), "前の星系は片づく")
	check(g.planets.any(func(p): return p.landable), "着陸できる星がある")
	eq(g.checkpoint.planet, g.planets[0], "復帰地点も新しい星系になる")
	g.crystals = 0
	eq(g.jump_error(1), "", "訪れた星系へは無料で戻れる"); eq(g.jump_cost(1), 0)
	g.pirate_t = .1
	await ship_at(g.planets[0], Vector3.UP, 5000)
	check(await until(func(): return not g.enemies.is_empty(), 3), "太陽系の外では海賊が出る")
	g.jump(1)
	await until(func(): return g.mode == g.FLY, 8)
	await frames(2)
	check(g.enemies.is_empty(), "ワープで振り切れる")
	eq(g.near.d.name, "地球", "地球に帰る")
	g.pirate_t = .1
	await ship_at(planet("地球"), Vector3.UP, 5000)
	await secs(1)
	check(g.enemies.is_empty(), "太陽系には海賊が出ない")

func ending() -> void:
	title = "結末"
	g.relics = ["1:3", "1:7", "a", "b", "c"]; g.crystals = 0
	g.upg.range = 40
	g.crystals = g.jump_cost(0)
	eq(g.jump_error(0), "", "遺構5つで中心核へ行ける")
	g.jump(0)
	await until(func(): return g.mode == g.FLY, 8)
	await frames(2)
	eq(g._bgm(), "zarathustra", "中心核の曲")
	var hole: Planet = g.planets[0]
	g.ship.position = hole.position + (g.ship.position - hole.position).normalized() * hole.R * 1.1
	await frames(3)
	eq(g.mode, g.ENDED, "光の輪に飛び込む")
	check(await until(func(): return g.hud.ending, 6), "結末の画面")
	eq(g._bgm(), "joy", "結末の曲")
	await tap(KEY_ENTER)
	await frames(3)
	eq([g.mode, g.sys_id, g.hud.ending], [g.FLY, 1, false], "旅を続けられる")
	eq(g.relics.size(), 5, "成果は残る")
