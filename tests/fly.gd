extends "res://tests/play.gd"
# 宇宙船: 飛行・着陸・事故・ワープ・戦闘・結末

func run() -> void:
	await boot()
	await flying()
	await accidents()
	await landing()
	await wormholes()
	await combat()
	await warp()
	await ending()

func flying() -> void:
	title = "飛行"
	eq(g.mode, g.Mode.FLY, "宇宙から始まる"); eq(g.near.body.name, "地球", "最初は地球のそば")
	var earth := planet("地球")
	var gap: Vector3 = g.ship.position - earth.position
	g.shift_origin(Vector3(5000, -300, 20))
	check((g.ship.position - earth.position).distance_to(gap) < .1, "原点をずらしても位置関係は同じ")
	await ship_at(earth, Vector3(-1, .2, .3), 4000)
	var from: Vector3 = g.ship.position - earth.position
	var ahead: Vector3 = -g.ship.basis.z
	await hold([KEY_W], 4)
	var went: Vector3 = g.ship.position - earth.position - from
	check(g.ship.speed > 150 and g.ship.speed <= 261 and went.normalized().dot(ahead) > .99, "Wで前へ進む %s" % g.ship.speed)
	await hold([KEY_SHIFT], 3)
	check(g.ship.speed > 1000, "Shiftでブースト %s" % g.ship.speed)
	check(g.ship.position.length() < 1200, "浮動原点が船を追う")
	await hold([KEY_S], 6)
	check(g.ship.speed < 0 and g.ship.speed >= -25, "Sで減速して後退 %s" % g.ship.speed)
	var right: Vector3 = g.ship.basis.x
	await hold([KEY_A], .5)
	check(g.ship.basis.x.dot(right) < .8, "Aでロール")
	right = g.ship.basis.x; await hold([KEY_RIGHT], .5); check(g.ship.basis.x.dot(right) < .8, "矢印キーでもロール")
	await hold([KEY_UP], 4); check(g.ship.speed > 150, "矢印キーでも前へ進む %s" % g.ship.speed)
	await ship_at(earth, meadow(earth, Planet.latlon(50, 60)), 150)
	await hold([KEY_W, KEY_SHIFT], 3)
	check(g.ship.speed < 700, "地表近くでは最高速が下がる %s" % g.ship.speed)
	check(g.ship.pit.visible and not g.ship.ext.visible, "操縦席からの眺め")
	await tap(KEY_V)
	check(not g.ship.pit.visible and g.ship.ext.visible, "Vで外からの眺め")
	await tap(KEY_V)
	await tap(KEY_M)
	check(g.hud.map_open, "Mで星図")
	from = g.ship.position
	await hold([KEY_W], .5)
	eq(g.ship.position, from, "星図を開いている間は止まる")
	await tap(KEY_ESCAPE)
	check(not g.hud.map_open, "Escで星図を閉じる")
	await ship_at(earth, Vector3(-1, .2, .3), 30000)

func accidents() -> void:
	var earth := planet("地球")
	title = "墜落"
	var field := meadow(earth, Planet.latlon(50, 60))
	await ship_at(earth, field, 60, true)
	g.ship.speed = 200; g.ship.vel = -g.ship.basis.z * 200
	for i in 200:
		await frames(1)
		var up: Vector3 = (g.ship.position - earth.position).normalized()
		if g.ship.position.distance_to(earth.position) < earth.R + earth.ground(up) + 2.4: check(false, "地面にめり込む"); break
	eq(g.mode, g.Mode.FLY, "激突しても飛びつづけられる")
	title = "倒れない"
	g.ship.position = g.star.position + Vector3(0, 7000, 0); g.ship.speed = 0; g.ship.vel = Vector3.ZERO
	await secs(1); eq(g.mode, g.Mode.FLY, "恒星のそばでも燃え尽きない")
	var jupiter := planet("木星")
	await ship_at(jupiter, Vector3.UP, 20, true)
	press(KEY_W, true); await secs(3); press(KEY_W, false)
	check(g.mode == g.Mode.FLY and g.ship.position.distance_to(jupiter.position) > jupiter.R - 1, "ガス惑星には沈まない")

func landing() -> void:
	title = "着陸"
	var earth := planet("地球")
	await ship_at(earth, ocean(earth), 30)
	check(not g.prompt().begins_with("[F]"), "海には着陸できない")
	await tap(KEY_F)
	eq(g.mode, g.Mode.FLY, "海では何も起きない")
	await ship_at(planet("木星"), Vector3.UP, 40)
	eq(g.prompt(), "", "ガス惑星には着陸できない")
	var spot := meadow(earth, Planet.latlon(50, 60))
	await ship_at(earth, spot, 200)
	eq(g.prompt(), "", "高すぎると着陸できない")
	await land(earth, spot)
	check(g.ship.ext.visible and not g.ship.pit.visible and g.ship.gear.visible, "外から船体と着陸脚が見える")
	near_eq(g.ship.position.distance_to(earth.position), earth.R + earth.height((g.ship.position - earth.position).normalized()) + 1.5, .5, "船が地面に立つ")
	check(g.walker.pos.distance_to(g.ship.position) < 12, "船のそばに降りる")
	await tap(KEY_F)
	check(await until(func(): return g.mode == g.Mode.FLY, 5), "乗り込める")
	check(g.alt > 15 and g.ship.pit.visible, "離陸する")
	await land(earth, spot)
	await boarded()

func wormholes() -> void:
	title = "ワームホール"
	check(g.wormholes.size() >= 20, "宇宙に何十も浮かぶ %d" % g.wormholes.size())
	var w: Dictionary = g.wormholes.filter(func(o): return o.from == planet("地球"))[0]
	var at: Vector3 = w.node.global_position; var out: Vector3 = (at - w.from.position).normalized()
	g.ship.position = at + out * 500; g.ship.basis = Basis.looking_at(-out, out.cross(Vector3.UP).normalized()); g.ship.speed = 300; g.ship.vel = -out * 300
	check(await until(func(): return said("ワームホールを抜けた"), 6), "操縦して飛びこむと抜ける")
	check(g.ship.position.distance_to(w.to.position) < w.to.R * 4 + 2000, "隣の天体のそばに出る %s" % w.to.body.name)
	g.ship.vel = Vector3.ZERO; await secs(1); check(g.ship.position.distance_to(w.to.position) < w.to.R * 4 + 2000, "出た口へ吸い戻されない")

	var back: Dictionary = g.wormholes.filter(func(o): return o.from == planet("地球"))[1]
	at = back.node.global_position; out = (at - back.from.position).normalized()
	await secs(4.2)
	g.ship.position = at + out * 400; g.ship.basis = Basis.looking_at(-out, out.cross(Vector3.UP).normalized()); g.ship.speed = 9000; g.ship.vel = -out * 9000
	await frames(4)
	check(g.ship.position.distance_to(back.to.position) < back.to.R * 4 + 3000, "全速でも通りぬけずに抜ける %s" % back.to.body.name)
	g.ship.speed = 0; g.ship.vel = Vector3.ZERO
	for id in [1, 5, 9]:   # ほかの星系でも、口は星にめりこまず、戻りの口と対になる
		g.load_system(id); await frames(3)
		var bad := 0
		for o in g.wormholes:
			if g.planets.any(func(p): return o.node.global_position.distance_to(p.position) < p.R * 1.3 + 250): bad += 1
			if g.planets.size() > 2 and not g.wormholes.any(func(b): return b.from == o.to and b.to == o.from): bad += 1
		check(bad == 0, "星系%d: 口 %d のうち不良 %d" % [id, g.wormholes.size(), bad])
		for p in g.planets:
			if p.landable: check(p.doors.size() % 2 == 0 and p.doors.all(func(d): return absf(d.position.length() - p.R - p.height(d.basis.y)) < .5 and p.height(d.basis.y) >= p.sea + 8), "%s の扉 %d は陸の地面に立つ" % [p.body.name, p.doors.size()])
	g.load_system(1); await frames(3)

func combat() -> void:
	title = "戦闘"
	await ship_at(planet("地球"), Vector3(-1, .2, .3), 20000)
	var foe := func(off: Vector3) -> void:
		g.combat.spawn()
		g.combat.pirates[-1].position = g.ship.position + off
	foe.call(-g.ship.basis.z * 300)
	var hits := 0
	while g.combat.active() and hits < 40:
		g.combat.fire(g.combat.pirates[0].position + Vector3(0, 0, 30), Vector3(0, 0, -1400), true)
		hits += 1
		await frames(3)
	check(hits >= 2 and hits <= 10, "何発かで倒せる %d" % hits); check(said("海賊を撃破"))
	g.combat.spawn("nova"); var beast: Combat.Pirate = g.combat.pirates[0]; beast.position = g.ship.position - g.ship.basis.z * 400
	check(beast.r > 30 and beast.hp > 1000, "宇宙には星の獣も出る。海賊より大きく、硬い")
	g.combat.fire(beast.position + Vector3(0, beast.r * .8, 30), Vector3(0, 0, -1400), true); await frames(3); check(beast.hp < 2400, "体の端に当てても効く")
	g.combat.strike(beast, 1e5); check(said("星の獣を討ち取った") and not g.combat.active(), "倒せる")
	g.combat.fire(g.ship.position + Vector3(0, 0, 20), Vector3(0, 0, -600), false)
	await frames(5)
	check(g.combat.bolts.is_empty() and g.mode == g.Mode.FLY, "敵弾が当たっても落ちない")
	g.combat.fire(g.ship.position + Vector3(0, 50, 20), Vector3(0, 0, -600), false)
	await secs(2)
	check(g.combat.bolts.is_empty(), "外れた弾は消える")
	foe.call(g.ship.basis.z * 500)
	check(await until(func(): return not g.combat.bolts.is_empty(), 45), "海賊は撃ってくる")   # 向きを変える間合いは乱数しだい
	foe.call(g.ship.basis.x * 9000)
	await frames(2)
	eq(g.combat.pirates.size(), 1, "遠くの海賊は諦める")

func warp() -> void:
	title = "ワープ"
	var here: Vector3 = g.progress.systems[1].pos
	var by: Array = range(2, Galaxy.COUNT)
	by.sort_custom(func(a, b): return g.progress.systems[a].pos.distance_to(here) < g.progress.systems[b].pos.distance_to(here))
	var close: int = by[0]
	var edge: int = by[-1]
	g.progress.relics.clear()
	eq(g.jump_error(1), "現在地"); eq(g.jump_error(edge), "", "どんなに遠い星系へも跳べる")
	check(g.jump_error(0).contains("座標が不明"), "中心核は隠されている")
	var old: Planet = g.planets[0]
	g.jump(close)
	eq(g.mode, g.Mode.WARP)
	check(await until(func(): return g.mode == g.Mode.FLY, 8), "到着する")
	eq(g.progress.sys_id, close); check(not is_instance_valid(old), "前の星系は片づく")
	check(g.planets.any(func(p): return p.landable), "着陸できる星がある")
	g.combat.next_raid = .1
	await ship_at(g.planets[0], Vector3.UP, 5000)
	check(await until(func(): return g.combat.active(), 3), "太陽系の外では海賊が出る")
	g.jump(1)
	await until(func(): return g.mode == g.Mode.FLY, 8)
	await frames(2)
	check(not g.combat.active(), "ワープで振り切れる")
	eq(g.near.body.name, "地球", "地球に帰る")
	g.combat.next_raid = .1
	await ship_at(planet("地球"), Vector3.UP, 5000)
	await secs(1)
	check(not g.combat.active(), "太陽系には海賊が出ない")

func ending() -> void:
	title = "結末"
	g.progress.relics = ["1:3", "1:7", "a", "b", "c"]
	eq(g.jump_error(0), "", "遺構5つで中心核へ行ける")
	g.jump(0)
	await until(func(): return g.mode == g.Mode.FLY, 8)
	await frames(2)
	var hole: Planet = g.planets[0]
	g.ship.position = hole.position + (g.ship.position - hole.position).normalized() * hole.R * 1.1
	await frames(3)
	eq(g.mode, g.Mode.ENDED, "光の輪に飛び込む")
	check(await until(func(): return g.hud.ending, 6), "結末の画面")
	await tap(KEY_ENTER)
	await frames(3)
	eq([g.mode, g.progress.sys_id, g.hud.ending], [g.Mode.WALK, 1, false], "東京に戻って、旅を続けられる")
	eq(g.progress.relics.size(), 5, "成果は残る")
