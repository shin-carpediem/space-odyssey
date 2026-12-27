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
	await calling()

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
	var b := await at_door(func(q): return not q.tall())
	if b:
		await enter()
		await tap(KEY_V)
		check(await until(func(): return g.mode == g.Mode.FLY, 4) and g.room == null, "建物の中からでも乗れる")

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
	eq(g.hull, g.progress.max_hull(), "普通のジャンプでは傷つかない")
	await hold([KEY_SPACE], 1.5)
	check(g.walker.jet < .5 and height_error() > 5, "ジェットパックで上がる")
	await until(func(): return g.walker.grounded, 15)
	await secs(3)
	near_eq(g.walker.jet, 1, .01, "燃料は地上で戻る")
	g.hull = g.progress.max_hull()
	g.walker.rise = -30.0; g.walker.grounded = false
	g.walker.pos += g.walker.pos.direction_to(earth.position) * -2
	await secs(.5)
	check(g.hull < g.progress.max_hull() and g.mode == g.Mode.WALK, "高所からの落下で傷つく")
	g.hull = g.progress.max_hull()

func gathering() -> void:
	title = "採取"
	await stand(spot * earth.R)
	if not await until(func(): return not earth.crystals.is_empty() and earth.crystals.values().any(func(n): return n.is_visible_in_tree()), 30):
		check(false, "クリスタルが生えている"); return
	var id: String = earth.crystals.keys().filter(func(k): return earth.crystals[k].is_visible_in_tree())[0]
	await stand(earth.crystals[id].position)
	g.progress.crystals = 0
	check(g.prompt().contains("採取"), "採取の案内")
	await tap(KEY_F)
	eq(g.progress.crystals, 4, "+4"); check(g.progress.collected.has(id) and not earth.crystals.has(id), "採ったものは消える")
	var k: PackedStringArray = id.split(":")
	var key := Vector4i(int(k[2]), earth.max_depth - 2, int(k[3]), int(k[4]))
	earth.chunks[key].mi.free(); earth.chunks[key].props.free(); earth.shown.clear(); earth.chunks.erase(key)
	earth._install(key, earth._build(key))
	check(not earth.crystals.has(id), "地形を作り直しても復活しない")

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

func creatures() -> void:
	title = "生き物"
	await stand(spot * earth.R + spot.cross(Vector3.UP).normalized() * 60)   # 船から離れる
	g.progress.book.clear(); g.progress.crystals = 0
	var dog = await creature("quad", 8.0, "earth", "イヌ")   # 同じ体型のキツネは人になつかない
	await look(dog.crown())
	check(g.prompt().contains("観察"), "観察の案内 " + g.prompt())
	await tap(KEY_F)
	eq(g.progress.crystals, 3, "観察で +3"); eq(g.progress.book.keys(), ["earth:イヌ"], "図鑑に載る")
	check(not g.prompt().contains("観察"), "同じ種は1度だけ")
	check(await until(func(): return dog.pos.distance_to(g.walker.pos - earth.position) < 3.5, 10), "人なつこい種は寄ってくる")
	check(g.prompt().contains("なでる"), "なでる案内 " + g.prompt())
	await tap(KEY_F)
	check(dog.follow > 50 and g.prompt().contains("乗る"), "なでると乗れる")
	await tap(KEY_F)
	eq(g.mode, g.Mode.RIDE, "背に乗る"); if g.mode != g.Mode.RIDE: return
	title = "騎乗"
	var from: Vector3 = g.walker.pos - earth.position
	await hold([KEY_W, KEY_SHIFT], 3)
	check(from.distance_to(g.walker.pos - earth.position) > 25, "駆ける")
	check((g.walker.pos - earth.position).distance_to(dog.pos) < .1, "乗り手は生き物と一緒に動く")
	var wolf := g.monsters.spawn(earth, "影狼", dog.pos, g.walker.facing); wolf.hp = 1e6; wolf.bite = 1e9; await hold([KEY_W, KEY_SHIFT], 1.5)
	check(wolf.hp < 1e6, "駆ける生き物は、行く手の敵をはね飛ばす"); g.monsters.clear()
	check(g.cam.position.distance_to(g.walker.pos) < 12, "カメラが追う")
	g.magic._swing = 0; Input.action_press("fire"); await frames(3); Input.action_release("fire"); check(g.magic._swing > 0, "乗ったまま光の刃を振れる")
	await until(func(): return dog.landed, 3)
	await tap(KEY_F)
	eq(g.mode, g.Mode.WALK, "降りる"); check(g.mount == null and dog.follow > 50, "降りてもついてくる")
	check(height_error() < .1, "地面に降りる")
	var bird = await creature("bird", 30)
	bird.pos += bird.pos.normalized() * 12
	g.progress.book["earth:カモメ"] = true
	await look(bird.pos)
	check(g.prompt().contains("呼び寄せる"), "登録済みの鳥を呼べる " + g.prompt())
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
	var was: Vector3 = g.walker.pos
	await hold([KEY_UP], 1); check(g.walker.pos.distance_to(was) > 1, "矢印キーでも歩ける")
	was = g.walker.pos; await tap(KEY_E); check(g.cam.fov > 76, "回避の勢いで視界が広がる %s" % g.cam.fov); var h0: float = g.hull; g.damage(10, "試験"); eq(g.hull, h0, "回避の最中は傷を受けない"); check(g.magic.surge >= .2 and said("見切り"), "ぎりぎりでかわすと見切り。解放がたまる")
	await secs(1.0); check(g.walker.pos.distance_to(was) > 8, "回避で一気に駆け抜ける %s" % g.walker.pos.distance_to(was))
	var deer = await creature("deer", 20)
	g.hull = g.progress.max_hull()
	await until(func(): return false, 1)
	var d0: float = deer.pos.distance_to(g.walker.pos - earth.position)
	press(KEY_SHIFT, true)
	await secs(2.5)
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
	await stand(c.at(17, 60).origin); await secs(1)
	var zone := [c.center, 700.0]; earth.falling.append(zone); await secs(1.5)
	var seen: Array = c.people.filter(func(p): return p.node.visible)
	check(not seen.is_empty() and seen.all(func(p): return p.run > 10), "隕石が来ると、住人は走って逃げる %d" % seen.size())
	check(c.rides.filter(func(r): return r.node.visible).all(func(r): return r.run > 15), "乗り物も全速で離れる")
	check(c.vehicles.filter(func(v): return v.radius < 600).all(func(v): return v.run > 30), "街を巡る乗り物も外へ離れる")
	earth.falling.erase(zone); await frames(3)
	check(c.people.all(func(p): return p.run == 0), "去れば元の通りへ戻る")
	earth.dig(c.center * earth.R, 300, 2); await frames(3)
	check(c.people.all(func(p): return not p.node.visible) and c.rides.all(func(r): return not r.node.visible), "えぐれた跡には、住人も乗り物も入らない")
	check(c.vehicles.filter(func(v): return v.radius < 250).all(func(v): return not v.node.visible), "街を巡る乗り物も、跡の上には来ない")
	earth.fill(c.center * earth.R, 400); await frames(3)
	check(c.people.any(func(p): return p.node.visible), "大地が戻れば、住人も戻る")
	var d0 := earth.doors[0]; var top := d0.position.length()
	earth.dig(d0.position, 60, 20); await frames(2)
	check(d0.position.length() < top - 5, "足元をえぐられた扉は、地面まで下がる"); earth.fill(d0.position, 80)
	await stand(c.at(17, 60).origin)
	check(await until(func(): return c.gates.size() == 4, 3), "街ごとに扉が四つ")
	var ends := {}
	for i in 4:
		await stand(c.at(c.gates[i].x, c.gates[i].y).origin); await frames(2)
		var to: City = earth.gate_near((g.walker.pos - g.near.position))[0]; ends[to] = true
		check(g.prompt().contains("扉をくぐる") and to != c, "扉の案内 " + g.prompt())
		await tap(KEY_F); await frames(3)
		check(to.distance((g.walker.pos - g.near.position).normalized()) < City.RADIUS and said("扉を抜けた"), "扉をくぐると別の街に出る %s" % to.title)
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

# 条件に合う建物の前に立つ。戻り値は建物
func at_door(cond: Callable) -> City.Building:
	for c in earth.cities.slice(0, 1):
		for b in c.buildings:
			if not b.enterable(): continue
			await stand(c.at(b.x + b.radius + 1, b.z).origin)
			if cond.call(b) and g.prompt().contains("建物に入る"): return b
	return null

func enter() -> void:
	await tap(KEY_F)
	check(await until(func(): return g.mode == g.Mode.ROOM, 3), "入る")

func rooms() -> void:
	title = "屋内"
	var loot := func(b): return hash(b.id) % 100 < 40
	var b := await at_door(func(b): return loot.call(b) and not b.tall())
	check(b != null, "宝箱のある建物"); if not b: return
	var outside: Vector3 = g.walker.pos - earth.position
	g.progress.crystals = 0
	await enter()
	check(g.prompt().contains("外に出る"), "入口に立っている")
	await hold([KEY_W, KEY_A], 6)
	var feet := Vector3(g.room.pos.x, 0, g.room.pos.z)
	check(g.room.clamp_to(feet, .34).distance_to(feet) < .05, "壁と家具を抜けない")
	g.room.pos = g.room.chest.position + (Vector3.ZERO - g.room.chest.position).normalized()
	await tap(KEY_F)
	eq(g.progress.crystals, 5, "宝箱で +5"); check(g.progress.collected.has(b.id), "開けたことを覚える")
	check(not g.prompt().contains("宝箱"), "2度は開かない")
	var who: Person = g.room.people[0]
	g.room.pos = who.node.position + Vector3(.5, 0, 0)
	if g.prompt().contains("話しかける"):
		await tap(KEY_F)
		check(g.hud.msgs[-1][0].begins_with("「"), "住人と話す")
	g.room.pos = g.room.door - Vector3(0, 0, 1)
	for w in g.room.people: w.node.position = Vector3(0, 0, -100)
	await tap(KEY_F)
	check(await until(func(): return g.mode == g.Mode.WALK, 3), "外に出る")
	check(g.room == null and (g.walker.pos - earth.position).distance_to(outside) < 1, "入った場所に戻る")
	await enter()
	check(not g.room.chest, "開けた宝箱は戻らない")
	for w in g.room.people: w.node.position = Vector3(0, 0, -100)
	await tap(KEY_F)
	await until(func(): return g.mode == g.Mode.WALK, 3)
	b = await at_door(func(b): return b.tall())
	check(b != null, "高い建物"); if not b: return
	await enter()
	check(not g.room.view, "1階")
	for goal in [true, false]:
		for w in g.room.people: w.node.position = Vector3(0, 0, -100)
		g.room.pos = g.room.lift + Vector3(0, 0, 1)
		check(g.prompt().contains("展望室へ" if goal else "1階へ"), "エレベーターの案内")
		var old: int = g.room.get_instance_id()
		await tap(KEY_F)
		await until(func(): return g.mode == g.Mode.ROOM and g.room.get_instance_id() != old, 3)
		eq(g.room.view, goal, "展望室と1階の行き来")
		if goal: near_eq((g.cam.position - earth.position).length() - earth.R - b.city.h, b.top + 1.5 + 1.65, .5, "展望室は屋上の高さ")
	for w in g.room.people: w.node.position = Vector3(0, 0, -100)
	g.room.pos = g.room.door - Vector3(0, 0, 1)
	await tap(KEY_F)
	await until(func(): return g.mode == g.Mode.WALK, 3)

func shop() -> void:
	title = "改造"
	for k in Progress.UPG:
		g.progress.upg[k] = 0
		g.progress.crystals = 14
		g.buy(k)
		eq([g.progress.upg[k], g.progress.crystals], [0, 14], "足りなければ買えない")
		g.progress.crystals = 60
		g.buy(k)
		eq([g.progress.upg[k], g.progress.crystals], [1, 45], "1段目は 15")
		g.buy(k)
		eq([g.progress.upg[k], g.progress.crystals], [2, 10], "2段目は 35")
	eq([g.progress.max_hull(), g.hull, g.progress.jump_range()], [180.0, 180.0, 170.0], "効果")
	await tap(KEY_M)
	check(g.hud.map_open and g.hud.buttons.hull.disabled, "足りない改造は押せない")
	g.progress.crystals = 100
	g.hud._refresh()
	g.hud.buttons.hull.pressed.emit()
	eq(g.progress.upg.hull, 3, "星図の画面から買える")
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
	g.progress.relics = r
	await stand(moon.ruin.position)
	g.progress.crystals = 0
	check(g.prompt().contains("古代遺構"), "遺構の案内 " + g.prompt())
	await tap(KEY_F)
	eq(g.progress.crystals, 15, "+15"); eq(g.progress.relics[-1], "1:3", "刻印を得る")
	check(said("銀河中心核"), "5つ目で航路が開く")
	check(not g.prompt().contains("古代遺構"), "同じ遺構は1度だけ")
	check(g.jump_error(0) != "座標が不明(遺構 5/5)", "中心核が見える")

func perish() -> void:
	title = "徒歩での全損"
	g.hull = 1.0; g.progress.crystals = 40
	g.walker.rise = -40.0; g.walker.grounded = false
	g.walker.pos += (g.walker.pos - g.near.position).normalized() * 3
	await secs(.5)
	check(said("墜落した") and g.mode == g.Mode.FLY, "落下で全損すると船に戻る"); eq(g.progress.crystals, 20, "半減")
	await until(func(): return g.mode == g.Mode.FLY, 2)
	await land(earth, spot)
	g.fauna.wait = 0.0
	var dog = await creature("quad", 3)
	dog.follow = 60.0; g.progress.book["earth:イヌ"] = true
	await until(func(): return g.prompt().contains("イヌに乗る"), 5)
	await stand(dog.pos)
	g.walker.pos = earth.position + spot * earth.R * 1.0
	await stand(dog.pos + dog.pos.cross(Vector3.UP).normalized() * 2)
	if not g.prompt().contains("イヌに乗る"): g.ship.position += spot * 100; await frames(1)
	await tap(KEY_F)
	eq(g.mode, g.Mode.RIDE, "乗っている")
	g.damage(9999, "試験")
	await frames(3)
	eq(g.mode, g.Mode.FLY, "騎乗中でも船に戻る"); check(g.mount == null and not dog.rider, "生き物は自由になる")
