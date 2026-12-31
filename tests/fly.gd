extends "res://tests/play.gd"
# 宇宙船: 飛行・昇れる高さ・着陸・事故

func run() -> void:
	await boot()
	await flying()
	await accidents()
	await landing()
	await lofty()
	await crag()
	await arch()

func flying() -> void:
	title = "飛行"
	eq(g.near.body.name, "地球", "地球の空")
	var earth := planet("地球")
	var gap: Vector3 = g.ship.position - earth.position
	g.shift_origin(Vector3(5000, -300, 20))
	check((g.ship.position - earth.position).distance_to(gap) < .1, "原点をずらしても位置関係は同じ")
	await ship_at(earth, Vector3(-1, .2, .3), 1000)
	var from: Vector3 = g.ship.position - earth.position
	var ahead: Vector3 = -g.ship.basis.z
	await hold([KEY_W], 4)
	var went: Vector3 = g.ship.position - earth.position - from
	check(g.ship.speed > 150 and g.ship.speed <= 261 and went.normalized().dot(ahead) > .98, "Wで前へ進む %s" % g.ship.speed)
	await hold([KEY_SHIFT], 3)
	check(g.ship.speed > 500, "Shiftでブースト %s" % g.ship.speed)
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

func landing() -> void:
	title = "着陸"
	var earth := planet("地球")
	await ship_at(earth, ocean(earth), 30)
	check(not g.prompt().begins_with("[F]"), "海には着陸できない")
	await tap(KEY_F)
	eq(g.mode, g.Mode.FLY, "海では何も起きない")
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

# 高く昇ると、壁に当たらずに水平になり、地球の空から出られない。ほかの星は、景色として空にある
func lofty() -> void:
	title = "昇れる高さ"; var earth := planet("地球"); var top := earth.R + Loft.TOP; var high := func() -> float: return g.ship.position.distance_to(earth.position)
	for q in [["ふつうに", [KEY_W], 1.0], ["全速で", [KEY_W, KEY_SHIFT], 1.0], ["真上へ全速で", [KEY_W, KEY_SHIFT], 0.0]]:
		var dir := meadow(earth, Planet.latlon(50, 60)); await ship_at(earth, dir, 300); var side := g.ship.basis.z
		g.ship.basis = Basis.looking_at((dir - side * q[2]).normalized(), side if q[2] == 0 else dir); var worst := 0.0; var was: float = high.call(); var up_was := 0.0; var jolt := 0.0; var over := 0.0
		for k in q[1]: press(k, true)
		for i in 60 * 14:
			await frames(1); var now: float = high.call(); var rise := (now - was) * 60; worst = maxf(worst, now); if i > 30: jolt = maxf(jolt, up_was - rise)
			up_was = rise; was = now
		for k in q[1]: press(k, false)
		var up := (g.ship.position - earth.position).normalized(); over = rad_to_deg(asin(-g.ship.basis.z.dot(up)))
		check(worst < top + 3 and high.call() > top - 40, "%s昇ると、雲の上の決まった高さに落ちつく (いちばん上 %.0f m、終わり %.0f m)" % [q[0], worst - earth.R, high.call() - earth.R])
		check(absf(over) < 4 and g.ship.basis.y.dot(up) > .95, "%s: ひとりでに水平になる (%.1f 度)" % [q[0], over]); check(g.ship.speed > 200, "%s: 止められず、前へ飛びつづける %.0f" % [q[0], g.ship.speed])
		check(jolt < 60, "%s: 壁に当たったようには止まらない (一コマに変わる昇る速さ %.0f m/秒)" % [q[0], jolt])
	g.ship.basis = Basis.looking_at(-(g.ship.position - earth.position).normalized(), g.ship.basis.z); await hold([KEY_W], 2); check(high.call() < top - 100, "下へは、すぐ降りられる")
	check(g.planets.size() == 12 and g.planets.all(func(p): return p.landable == (p.body.name == "地球")), "降りられるのは地球だけ"); check(g.planets.all(func(p): return p.landable or p.cities.is_empty() and p.doors.is_empty() and p.ruins.is_empty() and p.wonders.is_empty() and p.visible), "ほかの星は、街も扉も遺構もない景色")
	var shown := g.planets.filter(func(p): return p.body.landable() and not p.landable); check(shown.all(func(p): return p.chunks.size() == 6 and p.chunks.values().all(func(c): return c.mi.visible and c.things.is_empty())), "ほかの星の地面は、粗い球だけで、空に見える")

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
	for name in ["地球"]:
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
