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
	await gathering()
	await creatures()
	await town()
	await rooms()
	await shop()
	await relic()
	await perish()

func height_error() -> float:
	var me: Vector3 = g.walker - g.near.position
	return absf(me.length() - g.near.R - g.near.ground(me.normalized()))

func walking() -> void:
	title = "徒歩"
	var pace := func(keys: Array) -> float:
		await stand(spot * earth.R)
		await hold(keys, 1.0)
		var from: Vector3 = g.walker - earth.position
		await hold(keys, 1.0)
		check(height_error() < .1, "地面に沿う")
		return from.distance_to(g.walker - earth.position)
	near_eq(await pace.call([KEY_W]), 7, .8, "歩く速さ")
	near_eq(await pace.call([KEY_W, KEY_SHIFT]), 15, 1.5, "走る速さ")
	near_eq(await pace.call([KEY_W, KEY_D]), 7, .8, "斜めでも速くならない")
	await stand(spot * earth.R)
	var gap: Vector3 = g.walker - g.ship.position
	g.shift_origin(Vector3(900, 40, -7))
	check((g.walker - g.ship.position).distance_to(gap) < .01, "原点をずらしても船との位置関係は同じ")
	await frames(2)
	await tap(KEY_SPACE)
	check(not g.grounded, "跳ぶ")
	check(await until(func(): return g.grounded, 3), "着地する")
	eq(g.hull, g.max_hull(), "普通のジャンプでは傷つかない")
	await hold([KEY_SPACE], 1.5)
	check(g.jet < .5 and height_error() > 5, "ジェットパックで上がる")
	await until(func(): return g.grounded, 15)
	await secs(3)
	near_eq(g.jet, 1, .01, "燃料は地上で戻る")
	g.hull = g.max_hull()
	g.vr = -30.0; g.grounded = false
	g.walker += g.walker.direction_to(earth.position) * -2
	await secs(.5)
	check(g.hull < g.max_hull() and g.mode == g.WALK, "高所からの落下で傷つく")
	g.hull = g.max_hull()

func gathering() -> void:
	title = "採取"
	await stand(spot * earth.R)
	if not await until(func(): return not earth.crystals.is_empty() and earth.crystals.values().any(func(n): return n.is_visible_in_tree()), 30):
		check(false, "クリスタルが生えている"); return
	var id: String = earth.crystals.keys().filter(func(k): return earth.crystals[k].is_visible_in_tree())[0]
	await stand(earth.crystals[id].position)
	g.crystals = 0
	check(g.prompt().contains("採取"), "採取の案内")
	await tap(KEY_F)
	eq(g.crystals, 4, "+4"); check(g.collected.has(id) and not earth.crystals.has(id), "採ったものは消える")
	var k: PackedStringArray = id.split(":")
	var key := Vector4i(int(k[2]), earth.max_depth - 2, int(k[3]), int(k[4]))
	earth.chunks[key].mi.free(); earth.chunks[key].props.free(); earth.shown.clear(); earth.chunks.erase(key)
	earth._install(key, earth._build(key))
	check(not earth.crystals.has(id), "地形を作り直しても復活しない")

# 目当ての種を1体だけ目の前に置く
func creature(plan: String, dist := 8.0, table := "earth"):
	g.fauna.clear(); g.fauna.planet = g.near
	for tries in 4000:
		g.fauna._spawn(g.near, g.walker - g.near.position)
		for c in g.fauna.list:
			if c.sp[1] == plan:
				for o in g.fauna.list: if o != c: o.root.free()
				g.fauna.list = [c]
				g.fauna.wait = 1e9
				var me: Vector3 = g.walker - g.near.position
				var dir := (me + me.normalized().cross(Vector3(.3, .7, .64)).normalized() * dist).normalized()
				c.pos = dir * (g.near.R + g.near.ground(dir) + (2.0 if c.move in ["fly", "float"] else 0.0))
				await frames(1)
				return c
	check(false, "%s が出現しない" % plan)

func creatures() -> void:
	title = "生き物"
	await stand(spot * earth.R + spot.cross(Vector3.UP).normalized() * 60)   # 船から離れる
	g.book.clear(); g.crystals = 0
	var dog = await creature("quad")
	await look(dog.pos + dog.pos.normalized() * dog.sc * .7)
	check(g.prompt().contains("観察"), "観察の案内 " + g.prompt())
	await tap(KEY_F)
	eq(g.crystals, 3, "観察で +3"); eq(g.book.keys(), ["earth:イヌ"], "図鑑に載る")
	check(not g.prompt().contains("観察"), "同じ種は1度だけ")
	check(await until(func(): return dog.pos.distance_to(g.walker - earth.position) < 3.5, 10), "人なつこい種は寄ってくる")
	check(g.prompt().contains("なでる"), "なでる案内 " + g.prompt())
	await tap(KEY_F)
	check(dog.follow > 50 and g.prompt().contains("乗る"), "なでると乗れる")
	await tap(KEY_F)
	eq(g.mode, g.RIDE, "背に乗る"); if g.mode != g.RIDE: return
	title = "騎乗"
	eq(g._bgm(), "tell", "地上を駆ける曲")
	var from: Vector3 = g.walker - earth.position
	await hold([KEY_W, KEY_SHIFT], 3)
	check(from.distance_to(g.walker - earth.position) > 25, "駆ける")
	check((g.walker - earth.position).distance_to(dog.pos) < .1, "乗り手は生き物と一緒に動く")
	check(g.cam.position.distance_to(g.walker) < 12, "カメラが追う")
	await until(func(): return dog.land, 3)
	await tap(KEY_F)
	eq(g.mode, g.WALK, "降りる"); check(g.mount.is_empty() and dog.follow > 50, "降りてもついてくる")
	check(height_error() < .1, "地面に降りる")
	var bird = await creature("bird", 30)
	bird.pos += bird.pos.normalized() * 12
	g.book["earth:カモメ"] = true
	await look(bird.pos)
	check(g.prompt().contains("呼び寄せる"), "登録済みの鳥を呼べる " + g.prompt())
	await tap(KEY_F)
	check(await until(func(): return g.prompt().contains("に乗る"), 20), "呼ぶと手の届く所まで降りてくる")
	await tap(KEY_F)
	eq(g.mode, g.RIDE, "鳥に乗る"); if g.mode != g.RIDE: return
	eq(g._bgm(), "danube", "空の曲")
	await hold([KEY_SPACE, KEY_W], 3)
	check(g.alt > 8, "空へ上がる")
	eq(g._target()[0], "", "空中では降りられない")
	await tap(KEY_F)
	eq(g.mode, g.RIDE, "空中では降りない")
	g.pitch = -.9
	await hold([KEY_W], 4)
	check(await until(func(): return bird.land, 10), "下を向くと降りる")
	await tap(KEY_F)
	eq(g.mode, g.WALK, "地上で降りる")
	var deer = await creature("deer", 20)
	g.hull = g.max_hull()
	await until(func(): return false, 1)
	var d0: float = deer.pos.distance_to(g.walker - earth.position)
	press(KEY_SHIFT, true)
	await secs(2.5)
	press(KEY_SHIFT, false)
	check(deer.pos.distance_to(g.walker - earth.position) > d0 + 5, "臆病な種は走ると逃げる")
	g.fauna.clear(); g.fauna.wait = 1e9

func town() -> void:
	title = "街"
	var c = earth.cities[0]
	await stand(earth._on_city(c, 17, 60).origin)
	check(await until(func(): return not c.people.is_empty(), 3), "街ができる")
	await frames(3)
	eq(g._bgm(), "citylights", "街の曲")
	var p = c.people[0]
	await stand(p.n.position)
	await stand(p.n.position)
	check(g.prompt().contains("話しかける"), "会話の案内 " + g.prompt())
	await tap(KEY_F)
	var first: String = g.hud.msgs[-1][0]
	check(Themes.INFO.earth.lines.any(func(l): return first == "「%s」" % l), "その文明の台詞")
	await tap(KEY_F)
	check(g.hud.msgs[-1][0] != first, "話すたびに台詞が進む")
	# 建物に向かって走り続けても中に入り込まない
	await stand(earth._on_city(c, 40, 0).origin)
	g.facing = (earth._on_city(c, 0, 0).origin - (g.walker - earth.position)).normalized()
	await hold([KEY_W, KEY_SHIFT], 4)
	var me: Vector3 = g.walker - earth.position
	check(earth.push_out(me, .5).distance_to(me) < .01, "壁で止まる")

# 条件に合う建物の前に立つ。戻り値は建物
func at_door(cond: Callable) -> Dictionary:
	for c in earth.cities.slice(0, 1):
		for s in c.solids:
			if s[2] <= 4: continue
			await stand(earth._on_city(c, s[0] + s[2] + 1, s[1]).origin)
			var b: Dictionary = earth.near_building(g.walker - earth.position)
			if not b.is_empty() and cond.call(b) and g._target()[0] == "door": return b
	return {}

func enter() -> void:
	await tap(KEY_F)
	check(await until(func(): return g.mode == g.ROOM, 3), "入る")

func rooms() -> void:
	title = "屋内"
	var loot := func(b): return hash(b.id) % 100 < 40
	var b := await at_door(func(b): return loot.call(b) and not b.tall)
	check(not b.is_empty(), "宝箱のある建物"); if b.is_empty(): return
	var outside: Vector3 = g.walker - earth.position
	g.crystals = 0
	await enter()
	eq(g._bgm(), "cafe", "屋内の曲")
	eq(g._room_target()[0], "door", "入口に立っている")
	await hold([KEY_W, KEY_A], 6)
	var feet := Vector3(g.rpos.x, 0, g.rpos.z)
	check(Interiors.clamp_pos(g.room, feet, .34).distance_to(feet) < .05, "壁と家具を抜けない")
	g.rpos = g.room.chest + (Vector3.ZERO - g.room.chest).normalized()
	await tap(KEY_F)
	eq(g.crystals, 5, "宝箱で +5"); check(g.collected.has(b.id), "開けたことを覚える")
	check(g._room_target()[0] != "chest", "2度は開かない")
	var who: Dictionary = g.room.people[0]
	g.rpos = who.n.position + Vector3(.5, 0, 0)
	if g._room_target()[0] == "talk":
		await tap(KEY_F)
		check(g.hud.msgs[-1][0].begins_with("「"), "住人と話す")
	g.rpos = g.room.door - Vector3(0, 0, 1)
	for w in g.room.people: w.n.position = Vector3(0, 0, -100)
	await tap(KEY_F)
	check(await until(func(): return g.mode == g.WALK, 3), "外に出る")
	check(g.room.is_empty() and (g.walker - earth.position).distance_to(outside) < 1, "入った場所に戻る")
	await enter()
	check(g.room.chest == null, "開けた宝箱は戻らない")
	for w in g.room.people: w.n.position = Vector3(0, 0, -100)
	await tap(KEY_F)
	await until(func(): return g.mode == g.WALK, 3)
	b = await at_door(func(b): return b.tall)
	check(not b.is_empty(), "高い建物"); if b.is_empty(): return
	await enter()
	check(not g.room.view, "1階")
	for goal in [true, false]:
		for w in g.room.people: w.n.position = Vector3(0, 0, -100)
		g.rpos = g.room.lift + Vector3(0, 0, 1)
		eq(g._room_target()[0], "lift", "エレベーターの案内")
		var old = g.room
		await tap(KEY_F)
		await until(func(): return g.mode == g.ROOM and not is_same(g.room, old), 3)
		eq(g.room.view, goal, "展望室と1階の行き来")
		if goal: near_eq((g.cam.position - earth.position).length() - earth.R - b.city.h, b.top + 1.5 + 1.65, .5, "展望室は屋上の高さ")
	for w in g.room.people: w.n.position = Vector3(0, 0, -100)
	g.rpos = g.room.door - Vector3(0, 0, 1)
	await tap(KEY_F)
	await until(func(): return g.mode == g.WALK, 3)

func shop() -> void:
	title = "改造"
	for k in g.UPG:
		g.upg[k] = 0
		g.crystals = 14
		g.buy(k)
		eq([g.upg[k], g.crystals], [0, 14], "足りなければ買えない")
		g.crystals = 60
		g.buy(k)
		eq([g.upg[k], g.crystals], [1, 45], "1段目は 15")
		g.buy(k)
		eq([g.upg[k], g.crystals], [2, 10], "2段目は 35")
	eq([g.max_hull(), g.hull, g.jump_range()], [180.0, 180.0, 170.0], "効果")
	await tap(KEY_M)
	check(g.hud.map_open and g.hud.buttons.hull.disabled, "足りない改造は押せない")
	g.crystals = 100
	g.hud._refresh()
	g.hud.buttons.hull.pressed.emit()
	eq(g.upg.hull, 3, "星図の画面から買える")
	g.hud.sel = 5; g.hud._refresh()
	check(g.hud.jump_btn.disabled and g.hud.jump_btn.text.contains("宇宙船に乗っている"), "徒歩ではワープできない")
	await frames(2)
	await tap(KEY_M)

func relic() -> void:
	title = "遺構"
	await boarded()
	var moon := planet("月")
	await land(moon, moon.ruin.position + Vector3(0, 0, 60))
	var r: Array = ["x:1", "x:2", "x:3", "x:4"]
	g.relics = r
	await stand(moon.ruin.position)
	g.crystals = 0
	check(g.prompt().contains("古代遺構"), "遺構の案内 " + g.prompt())
	await tap(KEY_F)
	eq(g.crystals, 15, "+15"); eq(g.relics[-1], "1:3", "刻印を得る")
	check(said("銀河中心核"), "5つ目で航路が開く")
	check(not g.prompt().contains("古代遺構"), "同じ遺構は1度だけ")
	check(g.jump_error(0) != "座標が不明(遺構 5/5)", "中心核が見える")

func perish() -> void:
	title = "徒歩での全損"
	g.hull = 1.0; g.crystals = 40
	g.vr = -40.0; g.grounded = false
	g.walker += (g.walker - g.near.position).normalized() * 3
	await secs(.5)
	check(said("墜落した") and g.mode == g.FLY, "落下で全損すると船に戻る"); eq(g.crystals, 20, "半減")
	await until(func(): return g.mode == g.FLY, 2)
	await land(earth, spot)
	g.fauna.wait = 0.0
	var dog = await creature("quad", 3)
	dog.follow = 60.0; g.book["earth:イヌ"] = true
	await until(func(): return g._target()[0] == "ride", 5)
	await stand(dog.pos)
	g.walker = earth.position + spot * earth.R * 1.0
	await stand(dog.pos + dog.pos.cross(Vector3.UP).normalized() * 2)
	if g._target()[0] != "ride": g.ship.position += spot * 100; await frames(1)
	await tap(KEY_F)
	eq(g.mode, g.RIDE, "乗っている")
	g.damage(9999, "試験")
	await frames(3)
	eq(g.mode, g.FLY, "騎乗中でも船に戻る"); check(g.mount.is_empty() and not dog.has("ridden"), "生き物は自由になる")
