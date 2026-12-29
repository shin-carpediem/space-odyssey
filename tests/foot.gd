extends "res://tests/play.gd"
# 船の外: 徒歩・採取・会話・生き物・騎乗・屋内・改造

var earth: Planet
var spot: Vector3

func run() -> void:
	await boot()
	earth = planet("地球")
	spot = meadow(earth, Planet.latlon(50, 60))
	await land(earth, spot)
	await walking()
	await creatures()
	await town()
	await map()
	await relic()
	await boarded()
	await calling()
	title = "はじまり"
	await boot(false, false)
	var tokyo: City = planet("地球").cities[0]
	check(g.mode == g.Mode.WALK and tokyo.title == "東京" and g.walker.pos.distance_to(g.near.position + tokyo.origin()) < 60, "東京の街なかに立って始まる")
	check(g.walker.pos.distance_to(g.ship.position) < 15 and (g.prompt().contains("宇宙船に乗る") or g.prompt().contains("話しかける")), "船はそばに停めてある " + g.prompt())   # 住人が通りかかっていれば、案内はそちらが先

func calling() -> void:
	title = "船を呼ぶ"
	await land(earth, spot); g.monsters.wait = 1e9
	var far := meadow(earth, (spot + spot.cross(Vector3.UP).normalized() * .05).normalized())
	await stand(far * earth.R); await frames(3)
	check(g.walker.pos.distance_to(g.ship.position) > 200, "船から遠く離れる")
	var me: Vector3 = g.walker.pos
	await tap(KEY_V)
	check(await until(func(): return g.mode == g.Mode.FLY, 4), "どこからでも船に乗れる")
	check(g.ship.position.distance_to(me) < 60, "船は足もとから飛び立つ %.0f" % g.ship.position.distance_to(me))
	await land(earth, spot)

func height_error() -> float:
	var me: Vector3 = g.walker.pos - g.near.position
	return absf(me.length() - g.near.R - g.near.ground(me.normalized()))

func walking() -> void:
	title = "徒歩"
	var pace := func(keys: Array) -> float:
		await stand(spot * earth.R)
		await hold(keys, 1.0)
		var from: Vector3 = g.walker.pos - earth.position
		await hold(keys, 1.0)
		check(height_error() < .1, "地面に沿う")
		return from.distance_to(g.walker.pos - earth.position)
	near_eq(await pace.call([KEY_W]), 7, .8, "歩く速さ")
	near_eq(await pace.call([KEY_W, KEY_SHIFT]), 15, 1.5, "走る速さ")
	near_eq(await pace.call([KEY_W, KEY_D]), 7, .8, "斜めでも速くならない")
	await stand(spot * earth.R)
	var gap: Vector3 = g.walker.pos - g.ship.position
	g.shift_origin(Vector3(900, 40, -7))
	check((g.walker.pos - g.ship.position).distance_to(gap) < .01, "原点をずらしても船との位置関係は同じ")
	await frames(2)
	await tap(KEY_SPACE)
	check(not g.walker.grounded, "跳ぶ")
	check(await until(func(): return g.walker.grounded, 3), "着地する")
	await tap(KEY_SPACE); await hold([KEY_SPACE], 1.5)
	check(height_error() < 4, "押し続けても飛ばない。跳んで落ちるだけ %s" % height_error())
	await until(func(): return g.walker.grounded, 5)
	g.walker.rise = -60.0; g.walker.grounded = false
	g.walker.pos += g.walker.pos.direction_to(earth.position) * -2
	await secs(.5)
	check(g.mode == g.Mode.WALK and g.walker.grounded, "高いところから落ちても倒れない")

# 目当ての種を1体だけ目の前に置く
func creature(plan: String, dist := 8.0, table := "earth", named := ""):
	g.fauna.clear(); g.fauna.planet = g.near
	for tries in 4000:
		g.fauna._spawn(g.near, g.walker.pos - g.near.position)
		for c in g.fauna.list:
			if c.species.plan == plan and named in ["", c.species.name]:
				for o in g.fauna.list: if o != c: o.free()
				g.fauna.list.assign([c])
				g.fauna.wait = 1e9
				var me: Vector3 = g.walker.pos - g.near.position
				var dir := (me + me.normalized().cross(Vector3(.3, .7, .64)).normalized() * dist).normalized()
				c.pos = dir * (g.near.R + g.near.ground(dir) + (2.0 if c.species.flies() else 0.0))
				await frames(1)
				return c
	check(false, "%s が出現しない" % plan)

# 上り坂に向かっても、羽ばたけば地面から離れる。鳥の背から始め、歩きで終わる
func uphill(bird: Creature) -> void:
	var from := Vector3.ZERO; var to := Vector3.ZERO
	for i in 4000:   # 80 m 先まで、ならして 2〜4 割の上りが続く所
		var d := (spot + Vector3(sin(i * 1.7), cos(i * 2.3), sin(i * 3.1)) * .3 * sqrt(i / 4000.0)).normalized(); var t := d.cross(Vector3.UP).normalized().rotated(d, i * 2.4)
		var h := range(5).map(func(q): return earth.ground((d + t * q * 20 / earth.R).normalized()))
		if h[0] > earth.sea + 3 and range(4).all(func(q): return h[q + 1] - h[q] > 4 and h[q + 1] - h[q] < 8) and not earth.in_city(d, 200): from = d; to = t; break
	check(from != Vector3.ZERO, "上り坂がある"); if from == Vector3.ZERO: return
	bird.pos = from * (earth.R + earth.ground(from) + 1); bird.vy = 0.0; bird.spd = 0.0
	g._mount(bird); g.walker.facing = to; g.walker.pitch = 0.0
	await hold([KEY_SPACE, KEY_W], 3)
	check(g.alt > 8 and not bird.landed, "上り坂に向かっても空へ上がる %.1f m" % g.alt)
	g.walker.pitch = -.9; await hold([KEY_S], 1); await until(func(): return bird.landed, 20); g.dismount()

func creatures() -> void:
	title = "生き物"
	await stand(spot * earth.R + spot.cross(Vector3.UP).normalized() * 60)   # 船から離れる
	var dog = await creature("quad", 8.0, "earth", "イヌ")   # 同じ体型のキツネは人になつかない
	await look(dog.crown())
	check(await until(func(): return dog.pos.distance_to(g.walker.pos - earth.position) < 3.5, 10), "人なつこい種は寄ってくる")
	check(g.prompt().contains("なでる"), "なでる案内 " + g.prompt())
	await tap(KEY_F)
	check(dog.follow > 50 and g.prompt().contains("乗る"), "なでると乗れる"); check(said(dog.species.note), "なでると、その生き物のひとことが出る")
	await tap(KEY_F)
	eq(g.mode, g.Mode.RIDE, "背に乗る"); if g.mode != g.Mode.RIDE: return
	title = "騎乗"
	g.fauna.clear(); await frames(2); check(is_instance_valid(dog) and g.mount == dog and dog in g.fauna.list, "まわりの生き物を片づけても、乗っている生き物は消えない"); g.fauna.wait = 1e9
	var from: Vector3 = g.walker.pos - earth.position
	await hold([KEY_W, KEY_SHIFT], 3)
	check(from.distance_to(g.walker.pos - earth.position) > 25, "駆ける")
	check((g.walker.pos - earth.position).distance_to(dog.pos) < .1, "乗り手は生き物と一緒に動く")
	var wolf := g.monsters.spawn(earth, "石番兵", dog.pos, g.walker.facing); wolf.hp = 1e6; wolf.bite = 1e9; await hold([KEY_W, KEY_SHIFT], 1.5)
	check(wolf.hp < 1e6, "駆ける生き物は、行く手の敵をはね飛ばす"); g.monsters.clear()
	check(g.cam.position.distance_to(g.walker.pos) < 12, "カメラが追う")
	await until(func(): return dog.landed, 3)
	await tap(KEY_F)
	eq(g.mode, g.Mode.WALK, "降りる"); check(g.mount == null and dog.follow > 50, "降りてもついてくる")
	check(height_error() < .1, "地面に降りる")
	var bird = await creature("bird", 30, "earth", "カモメ")
	bird.pos += bird.pos.normalized() * 12
	await look(bird.pos)
	check(g.prompt().contains("呼び寄せる"), "鳥を呼べる " + g.prompt())
	await tap(KEY_F)
	check(await until(func(): return g.prompt().contains("カモメに乗る"), 20), "呼ぶと手の届く所まで降りてくる")
	await secs(20)
	check(g.prompt().contains("カモメに乗る"), "待っていても飛び去らない")
	await tap(KEY_F)
	eq(g.mode, g.Mode.RIDE, "鳥に乗る"); if g.mode != g.Mode.RIDE: return
	await hold([KEY_SPACE, KEY_W], 3)
	check(g.alt > 8, "空へ上がる")
	check(not g.prompt().begins_with("[F]"), "空中では降りられない")
	await tap(KEY_F)
	eq(g.mode, g.Mode.RIDE, "空中では降りない")
	g.walker.pitch = -.9
	await hold([KEY_W], 4)
	check(await until(func(): return bird.landed, 10), "下を向くと降りる")
	await tap(KEY_F)
	eq(g.mode, g.Mode.WALK, "地上で降りる")
	await uphill(bird)
	var was: Vector3 = g.walker.pos
	await hold([KEY_UP], 1); check(g.walker.pos.distance_to(was) > 1, "矢印キーでも歩ける")
	was = g.walker.pos; await tap(KEY_E); check(g.cam.fov > 76, "回避の勢いで視界が広がる %s" % g.cam.fov); g.struck(); check(said("見切り"), "ぎりぎりでかわすと見切り")
	await secs(1.0); check(g.walker.pos.distance_to(was) > 8, "回避で一気に駆け抜ける %s" % g.walker.pos.distance_to(was))
	await stand(spot * earth.R + spot.cross(Vector3.UP).normalized() * 60)   # 逃げ道が水辺でふさがれない、開けた草原で
	var deer = await creature("deer", 20)
	await until(func(): return false, 1)
	var d0: float = deer.pos.distance_to(g.walker.pos - earth.position)
	press(KEY_SHIFT, true)
	await secs(4)   # 向きを変えてから走り出すので、少し待つ
	press(KEY_SHIFT, false)
	check(deer.pos.distance_to(g.walker.pos - earth.position) > d0 + 5, "臆病な種は走ると逃げる")
	g.fauna.clear(); g.fauna.wait = 1e9

func town() -> void:
	title = "街"
	var c = earth.cities[0]
	check(earth.doors.size() >= 20 and earth.doors.size() % 2 == 0, "街の外にも扉が何十も %d" % earth.doors.size())
	for i in 2:
		var d := earth.doors[i]
		await stand(d.position + d.basis.z * 2); await frames(2)
		check(g.prompt().contains("扉をくぐる"), "野の扉の案内 " + g.prompt())
		await tap(KEY_F); await frames(3)
		check((g.walker.pos - g.near.position).distance_to(earth.doors[i ^ 1].position) < 12 and earth.gate_near(g.walker.pos - g.near.position).is_empty(), "野の扉は相方の前へ出る")
		check(g.alt < 6, "地面の上に出る %.1f" % g.alt)
	var shut := []; var astray := []
	for i in earth.doors.size():   # どの扉にも、少し離れた所から歩いて入れ、相方の前へ出る
		var d := earth.doors[i]; await stand(d.position + d.basis.z * 20)
		for k in 8:
			if g.prompt().contains("扉をくぐる"): break
			await look(d.position); await hold([KEY_W, KEY_SHIFT], .3)
		if not g.prompt().contains("扉をくぐる"): shut.append(i); continue
		await tap(KEY_F); await frames(2)
		if (g.walker.pos - g.near.position).distance_to(earth.doors[i ^ 1].position) > 6: astray.append(i)
	check(shut.is_empty() and astray.is_empty(), "すべての扉に歩いて入れ、相方のすぐ前へ出る (入れない %s / それる %s)" % [shut, astray])
	var hid := earth.doors[5]   # 高い山の真裏にある扉。前は見えない壁で近づけなかった
	await stand(hid.position + hid.basis.z * 40)
	for i in 14:
		if g.prompt().contains("扉をくぐる"): break
		await look(hid.position); await hold([KEY_W], .7)
	check(g.prompt().contains("扉をくぐる"), "山の真裏の扉へ歩いて着ける %.1f m" % (g.walker.pos - g.near.position).distance_to(hid.position))
	var sangay: Vector3 = -earth.wonders.filter(func(n): return n.get_meta("name") == "サンガイ")[0].position.normalized(); var by: City = earth.cities.filter(func(q): return q.distance(sangay) < q.radius)[0]
	var rim := (sangay - by.center * sangay.dot(by.center)).normalized(); await stand((by.center + rim * (by.distance(sangay) + 150) / earth.R).normalized() * earth.R)
	for i in 30:
		await look(sangay * (earth.R + earth.ground(sangay))); await hold([KEY_W], .7)
	var left: float = (g.walker.pos - g.near.position).normalized().distance_to(sangay) * earth.R
	check(left < 60, "山の真裏にあたる街の端へ、外から歩いて入れる (%s, 残り %.0f m)" % [by.title, left])
	await stand(c.at(17, 60).origin); await secs(1)
	var zone := [c.center, 700.0]; earth.falling.append(zone); await secs(1.5)
	var seen: Array = c.people.filter(func(p): return p.node.visible)
	check(not seen.is_empty() and seen.all(func(p): return p.run > 10), "隕石が来ると、住人は走って逃げる %d" % seen.size())
	check(c.rides.filter(func(r): return r.node.visible).all(func(r): return r.run > 15), "乗り物も全速で離れる")
	check(c.vehicles.filter(func(v): return v.radius < 600).all(func(v): return v.run > 30), "街を巡る乗り物も外へ離れる")
	earth.falling.erase(zone); await frames(3)
	check(c.people.any(func(p): return p.run > 0) and await until(func(): return c.people.all(func(p): return p.run == 0), 6), "去れば、歩いて元の通りへ戻る")
	earth.dig(c.center * earth.R, 300, 2); await until(func(): return earth.still(), 10); await frames(3)
	check(c.people.all(func(p): return not p.node.visible) and c.rides.all(func(r): return not r.node.visible), "えぐれた跡には、住人も乗り物も入らない")
	check(c.vehicles.filter(func(v): return v.radius < 250).all(func(v): return not v.node.visible), "街を巡る乗り物も、跡の上には来ない")
	earth.fill(c.center * earth.R, 400); await until(func(): return earth.still(), 10); await frames(3)
	check(c.people.any(func(p): return p.node.visible), "大地が戻れば、住人も戻る")
	var d0 := earth.doors[0]; var top := d0.position.length()
	earth.dig(d0.position, 60, 20); await until(func(): return earth.still(), 10); await frames(2)
	check(d0.position.length() < top - 5, "足元をえぐられた扉は、地面まで下がる"); earth.fill(d0.position, 80)
	await stand(c.at(17, 60).origin)
	check(await until(func(): return c.gates.size() == 4, 3), "街ごとに扉が四つ")
	var ends := {}
	for i in 4:
		await stand(c.at(c.gates[i].x, c.gates[i].y).origin); await frames(2)
		var to: City = earth.gate_near((g.walker.pos - g.near.position))[0]; ends[to] = true
		check(g.prompt().contains("扉をくぐる") and to != c, "扉の案内 " + g.prompt())
		await tap(KEY_F); await frames(3)
		check(to.distance((g.walker.pos - g.near.position).normalized()) < to.radius and said("扉を抜けた"), "扉をくぐると別の街に出る %s" % to.title)
		check(earth.gate_near((g.walker.pos - g.near.position)).is_empty(), "出た先で、すぐまた扉に入らない")
	eq(ends.size(), 4, "扉ごとに行き先が違う")
	await stand(c.at(17, 60).origin)
	check(await until(func(): return not c.people.is_empty(), 3), "街ができる")
	await frames(3)
	var p = c.people[0]
	await stand(p.node.position)
	await stand(p.node.position)
	check(g.prompt().contains("話しかける"), "会話の案内 " + g.prompt())
	await tap(KEY_F)
	var first: String = g.hud.msgs[-1][0]
	check(Themes.INFO.earth.lines.any(func(l): return first == "「%s」" % l), "その文明の台詞")
	await tap(KEY_F)
	check(g.hud.msgs[-1][0] != first, "話すたびに台詞が進む")
	# 建物に向かって走り続けても中に入り込まない
	await stand(c.at(40, 0).origin)
	g.walker.facing = (c.at(0, 0).origin - (g.walker.pos - earth.position)).normalized()
	await hold([KEY_W, KEY_SHIFT], 4)
	var me: Vector3 = g.walker.pos - earth.position
	check(earth.push_out(me, .5).distance_to(me) < .01, "壁で止まる")

func map() -> void:
	title = "星図"
	await tap(KEY_M)
	g.hud.sel = 3; g.hud._refresh()
	check(g.hud.map_open and g.hud.jump_btn.disabled and g.hud.jump_btn.text.contains("宇宙船に乗っている"), "徒歩ではワープできない")
	await frames(2)
	await tap(KEY_M)

func relic() -> void:
	title = "遺構"
	await boarded()
	var moon := planet("月")
	check(moon.ruins.size() >= 3 and planet("地球").ruins.size() >= 3, "どの星にも遺構がいくつかある %d" % moon.ruins.size())
	var at: Vector3 = moon.ruins[0].position; var side: Vector3 = moon.ruins[0].basis.z
	await land(moon, at + side * 120)
	await stand(at + side * 100); await frames(3)
	var w: Array = g.monsters.list.filter(func(f): return f.ward != "" and f.home.distance_to(at) < 1)
	check(w.size() == 1 and w[0].asleep and w[0].big() > 4 and w[0].pos.distance_to(at) < 3, "遺構の中心に、大きな番人が眠っている %d %s" % [w.size(), g.monsters.list.map(func(f): return f.ward)])
	if w.is_empty(): return
	var was: Vector3 = w[0].pos; await secs(1); check(w[0].asleep and w[0].pos.distance_to(was) < .01, "離れているあいだは動かない")
	await stand(at + side * 30); await frames(3)
	check(w[0].asleep and moon.gloom_at(at + side * 30) > .3 and moon.gloom_at(at + side * 60) == 0, "石室に入っただけでは起きない。中は暗い")
	var wall: Vector3 = at + moon.ruins[0].basis.x * (Planet.HALL + 2)
	check(moon.push_out(wall, .6) != wall and moon.push_out(at + side * (Planet.HALL + 2), .6) == at + side * (Planet.HALL + 2), "壁は通れず、入口だけ通れる")
	await stand(at + side * 18); await frames(3)
	check(not w[0].asleep and said("目を覚ました"), "奥へ進むと目を覚ます")
	await secs(4); check(w[0].pos.distance_to(at) < 25, "番人は石室を出ない %s" % w[0].pos.distance_to(at))
	for i in 3: w[0].act = ""; g.monsters._hit(w[0], 1e6)   # 三段の殻を砕く。戦いの流れは tests/ward.gd
	await secs(1.5)
	check(g.progress.scars.wards.size() == 1, "倒した番人は記録に残る")
	check(said("番人を倒した") and g.monsters.list.all(func(f): return f.home.distance_to(at) > 1 or f.dying >= 0), "倒すと、その遺構にはもう現れない")
	g.magic.current = g.magic.spells.filter(func(q): return q.name == "万象再生")[0]; g.magic.cast(); await secs(.5)
	check(g.progress.scars.wards.is_empty() and g.monsters.list.any(func(f): return f.home.distance_to(at) < 1 and f.dying < 0), "再生の技で、番人も石室に戻る")
