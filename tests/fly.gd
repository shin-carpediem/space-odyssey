extends "res://tests/play.gd"
# 宇宙船: 飛行・着陸・事故・ワープ

func run() -> void:
	await boot()
	await flying()
	await accidents()
	await landing()
	await wormholes()
	await warp()
	await core()
	await crag()
	await arch()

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
	for id in g.progress.systems.slice(1).map(func(s): return s.id):   # どの星系でも、口は星にめりこまず、戻りの口と対になる
		g.load_system(id); await frames(3)
		var bad := 0
		for o in g.wormholes:
			if g.planets.any(func(p): return o.node.global_position.distance_to(p.position) < p.R * 1.3 + 250): bad += 1
			if g.planets.size() > 2 and not g.wormholes.any(func(b): return b.from == o.to and b.to == o.from): bad += 1
		check(bad == 0, "星系%d: 口 %d のうち不良 %d" % [id, g.wormholes.size(), bad])
		for p in g.planets:
			if p.landable: check(p.doors.size() % 2 == 0 and p.doors.all(func(d): return absf(d.position.length() - p.R - p.height(d.basis.y)) < .5 and p.height(d.basis.y) >= p.sea + 8), "%s の扉 %d は陸の地面に立つ" % [p.body.name, p.doors.size()])
	g.load_system(1); await frames(3)

func warp() -> void:
	title = "ワープ"
	eq(g.jump_error(1), "現在地"); eq(g.jump_error(0), "", "中心核へもはじめから行ける")
	var old: Planet = g.planets[0]
	g.jump(0)
	eq(g.mode, g.Mode.WARP)
	check(await until(func(): return g.mode == g.Mode.FLY, 8), "到着する")
	eq(g.progress.sys_id, 0); check(not is_instance_valid(old), "前の星系は片づく")
	g.jump(1)
	await until(func(): return g.mode == g.Mode.FLY, 8)
	await frames(2)
	eq(g.near.body.name, "地球", "地球に帰る")
	eq(Orrery.AT.keys(), Galaxy.bodies(Galaxy.START).map(func(b): return b.name).filter(func(n): return n in Orrery.AT), "星図の並びは、本物の並び"); eq(Orrery.AT.size(), g.planets.size(), "星図に、太陽系の星がすべて出る")
	old = g.planets[0]; var star: Node3D = g.star; var home := planet("地球"); var gap: Vector3 = old.position - home.position; eq(g.landmark(), "地球"); eq(g.jump_error(1, "地球"), "現在地")
	for n: String in Orrery.AT.keys().filter(func(q): return q != "地球") + ["地球"]:
		eq(g.jump_error(1, n), "", n + "へ行ける"); g.jump(1, n); check(await until(func(): return g.mode == g.Mode.FLY, 8), "着く"); await frames(2); var p := planet(n)
		eq(g.landmark(), n, "選んだ星のそばに出る"); eq(g.jump_error(1, n), "現在地"); check((-g.ship.basis.z).dot((p.position - g.ship.position).normalized()) > .9 and g.planets.all(func(q): return g.ship.position.distance_to(q.position) > q.R * 1.5), "%s を正面に見て、どの星にもめりこまない" % n)
	check(is_instance_valid(old) and g.star == star and (old.position - home.position).distance_to(gap) < 1, "同じ太陽系の中なら、星を作り直さない")
	var at: Vector3 = g.ship.position - home.position; await hold([KEY_W], 1); check((g.ship.position - home.position).distance_to(at) > 10, "着いたら、自分で飛べる")
	g.jump(0); await until(func(): return g.mode == g.Mode.FLY, 8); g.jump(1, "土星"); await until(func(): return g.mode == g.Mode.FLY, 8); await frames(2); eq(g.landmark(), "土星", "銀河の中心からも、星を選んで行ける")

func core() -> void:
	title = "中心核"
	g.jump(0)
	await until(func(): return g.mode == g.Mode.FLY, 8)
	await frames(2)
	var hole: Planet = g.planets[0]
	g.ship.position = hole.position + (g.ship.position - hole.position).normalized() * hole.R * 1.1
	await frames(3)
	check(g.mode == g.Mode.FLY and g.ship.position.distance_to(hole.position) >= hole.R * 1.14, "黒い穴の中へは入れず、押し返される。結末はない")
	g.jump(1); await until(func(): return g.mode == g.Mode.FLY, 8)

# 自然遺産の上に降り、歩き、また乗る。脇から突っ込んでも、岩の中には入らない
func crag() -> void:
	var p := planet("地球")
	for who in ["ウルル", "グランドキャニオン", "武陵源"]:
		title = who; var n: Node3D = p.wonders.filter(func(q): return q.get_meta("name") == who)[0]; var up := n.position.normalized()
		var deep := func(at: Vector3) -> float: var d := at.normalized(); return p.R + p.ground(d, at.length()) - at.length()   # 足の下の面 (岩か、岩のあいだの地面) より、どれだけ沈んでいるか
		var side := n.basis.x; await ship_at(p, (n.position + side * 200).normalized(), 25); g.ship.basis = Basis.looking_at(-side, up); g.ship.speed = 250; var worst := -INF
		for i in 90: await frames(1); worst = maxf(worst, deep.call(g.ship.position - p.position))
		check(worst < .1, "船は岩に入らない (%.1f m)" % worst)
		await ship_at(p, up, 25); await tap(KEY_F); var down := await until(func(): return g.mode == g.Mode.WALK, 5); check(down, "岩の上に着陸できる")
		if not down: continue
		var me: Vector3 = g.walker.pos - p.position; var ship: Vector3 = g.ship.position - p.position
		check(absf(deep.call(me)) < .1 and absf(deep.call(ship) + 1.5) < .1 and me.distance_to(ship) < 25, "人も船も、岩の面の上にいる (人 %.2f 船 %.2f)" % [deep.call(me), deep.call(ship)])
		await hold([KEY_W], 1.5); me = g.walker.pos - p.position; check(deep.call(me) < .1, "降りてから歩いても沈まない")
		await boarded(); check(g.mode == g.Mode.FLY, "また乗って飛べる"); await secs(1)

# 張り出しの下 (地球のアーチと、宙に浮く異物) でも、高さは下の地面から測る。上の面にも下の面にも飛ばされずに、飛んで、降りられる
func arch() -> void:
	for name in ["地球", "ガニメデ", "トリトン"]:
		var p := planet(name); var spots := []
		for n in p.wonders:
			var best := []; var side: Vector3 = n.basis.x.normalized(); var up: Vector3 = n.position.normalized()
			for i in 400:   # 上にも下にも、船の通れるすき間がある所
				var d: Vector3 = (n.position + side.rotated(up, i * 2.4) * sqrt(i) * 3).normalized(); var low := p.open_ground(d); var top := p.ground(d)
				if top - low < 16 or absf(p.ground(d, p.R + low + 9) - low) > .1 or low < p.sea + 2: continue
				var room_: float = p.rocks.reach(d * (p.R + low + 9), d, 200.0); if room_ < 5 or best and best[1] >= room_: continue
				best = [d, room_, low, top]
			if best: spots.append([n.get_meta("name")] + best)
		title = "%sの張り出しの下" % name; print("%s %s" % [title, spots.map(func(q): return "%s %.0f m" % [q[0], q[2]])]); check(not spots.is_empty(), "張り出しがある")
		for q in spots.slice(0, 4):
			title = "%s %s" % [name, q[0]]; var dir: Vector3 = q[1]; await ship_at(p, dir, 100)
			g.ship.position = p.position + dir * (p.R + q[3] + 9); g.ship.speed = 0; g.ship.vel = Vector3.ZERO; await frames(3); var at: Vector3 = g.ship.position - p.position
			check(absf(g.alt - 9) < 1.5 and absf(at.length() - p.R - q[3] - 9) < 1.5, "高さは下の地面から (計器 %.1f)" % g.alt)
			var worst := 0.0; var fast := 0.0; var was: Vector3 = at; press(KEY_W, true)
			for i in 60: await frames(1); at = g.ship.position - p.position; worst = maxf(worst, absf(at.length() - was.length())); fast = maxf(fast, g.ship.speed); was = at
			press(KEY_W, false); print("%s: 計器 %.1f 一コマの上下 %.2f 一秒後の速さ %.0f" % [title, g.alt, worst, fast]); check(worst < 3, "くぐるあいだに、上下へ飛ばされない (%.2f m)" % worst)
			await ship_at(p, dir, 100); g.ship.position = p.position + dir * (p.R + q[3] + 9); g.ship.speed = 0; g.ship.vel = Vector3.ZERO; await frames(3); await tap(KEY_F)
			check(await until(func(): return g.mode == g.Mode.WALK, 5), "張り出しの下に降りられる"); if g.mode != g.Mode.WALK: continue
			at = g.ship.position - p.position; var me: Vector3 = g.walker.pos - p.position
			check(absf(at.length() - p.R - p.ground(at.normalized(), at.length()) - 1.5) < .2 and at.length() < p.R + q[4] - 5, "船は張り出しの下の面に立つ"); check(absf(me.length() - p.R - p.wade(me.normalized(), me.length())) < .2 and me.length() < p.R + q[4] - 5, "人も下に立つ (面から %.2f 船から %.1f 上の面まで %.1f 地面 %.1f 海 %.1f)" % [me.length() - p.R - p.wade(me.normalized(), me.length()), me.distance_to(at), p.R + q[4] - me.length(), p.open_ground(me.normalized()) + p.R - me.length(), p.sea])
			await boarded()
