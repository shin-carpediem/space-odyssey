extends "res://tests/play.gd"
# 地図から、どこへでもすぐ移る (core/travel.gd)。どの印でも、乾いた足場に立ち、入口や遺産が正面に見える
var p: Planet
func run() -> void: await boot(false, false); p = planet("地球"); g.fauna.wait = 1e9; await marked(); await anywhere(); await anytime()

func here() -> Vector3: return g.walker.pos - p.position
# 移って、地面がそろうまで: [隠した秒, 呼んだコマの ms]
func moved(to: Array) -> Array:
	var t0 := Time.get_ticks_usec(); g.travel.go(p, to); var ms := (Time.get_ticks_usec() - t0) / 1000.0; var n := 0
	while g.mode != g.Mode.WALK and n < 1200: OS.delay_msec(2); await frames(1); n += 1
	check(g.mode == g.Mode.WALK, "着く"); check(p.settled() or g.travel._left <= 0, "地面がそろってから見せる"); return [n / 60.0, ms]
# 立っている所のよしあし
func sound_(what: String) -> void:
	var me := here(); var d := me.normalized(); await frames(30)
	check(here().distance_to(me) < .6, "%s: 立ったまま、ずり落ちも押し出しもされない %.2f m" % [what, here().distance_to(me)]); me = here(); d = me.normalized()
	check(me.length() - p.R > p.sea + .4 and p.water(d) < me.length() - p.R + .1, "%s: 水の中でない %.1f" % [what, me.length() - p.R - p.sea]); check(p.push_out(me + d, .5) == me + d, what + ": 家や壁の中でない")
	check(p.dip(d) > -4, what + ": 深い穴でない"); check(p.gloom_at(me) == 0, what + ": 中へは入らない"); check(p.crags(me).reach(me + d * 1.2, d, 8) >= 8, what + ": 頭の上がふさがらない")
	check(p.things_near(me, 6).all(func(f): return not f.shown or f.pos().distance_to(me) > 1), what + ": 木や岩と重ならない"); check(g.monsters.list.all(func(f): return f.pos.distance_to(me) > 25), what + ": モンスターの足もとでない")

func marked() -> void:
	title = "印へ"; g.hud.atlas.open(); var marks: Array = g.hud.atlas.marks.duplicate(); g.hud.atlas.close(); check(marks.size() >= p.cities.size() + p.ruins.size() + p.wonders.size() and marks.all(func(m): return m[1] != ""), "街、遺構、洞窟、遺産がみな、名と一緒に載る %d" % marks.size())
	for i in marks.size():
		var m: Array = marks[i]; g.hud.atlas.open(); g.hud.atlas.pick = i; var t0 := Time.get_ticks_usec(); g.hud.atlas.go(); var ms := (Time.get_ticks_usec() - t0) / 1000.0; var n := 0
		while g.mode != g.Mode.WALK and n < 1200: OS.delay_msec(2); await frames(1); n += 1
		var me := here(); var look: Vector3 = g.walker.facing; var to: Vector3 = (m[3].origin() if m[0] == Atlas.Kind.CITY else m[3].mouth if m[0] == Atlas.Kind.CAVE else m[3].position) - me; var flat := to.slide(me.normalized())
		print("%s %s: 隔たり %.0f m、向きのずれ %.0f 度、隠した %.2f 秒、決めたコマ %.0f ms" % [["街", "遺構", "洞窟", "遺産"][m[0]], m[1], to.length(), rad_to_deg(look.angle_to(flat.normalized())), n / 60.0, ms])
		await sound_(m[1]); var far: float = [m[3].span() if m[0] == Atlas.Kind.CITY else 0.0, 110.0, 45.0, maxf(m[3].get_meta("r") + 16, m[3].get_meta("top") * 1.5) * 1.7 + 30 if m[0] == Atlas.Kind.SITE else 0.0][m[0]]
		check(to.length() < far, "%s: そばに着く %.0f m" % [m[1], to.length()])
		if m[0] in [Atlas.Kind.RUIN, Atlas.Kind.CAVE]: check(look.angle_to(flat.normalized()) < .5, m[1] + ": 入口が正面")

func anywhere() -> void:
	title = "印のない所"; var seed_ := RandomNumberGenerator.new(); seed_.seed = 5; var slow := 0.0
	for i in 40:
		var d := Vector3(seed_.randfn(), seed_.randfn(), seed_.randfn()).normalized(); if i == 0: d = ocean(p)
		var t0 := Time.get_ticks_usec(); var to := Travel.spot(p, d); var ms := (Time.get_ticks_usec() - t0) / 1000.0; slow = maxf(slow, ms); var far: float = to[0].normalized().angle_to(d) * p.R
		if p.natural_height(d) > p.sea + 3: check(far < 260, "陸では、指した所のそば %.0f m (%s)" % [far, d])
		else: print("海 %s から岸まで %.0f m、%.0f ms" % [d, far, ms])
		await moved(to); await sound_("%d 番" % i)
	print("所を選ぶのに、長くて %.0f ms" % slow)
	title = "深い穴を指す"; var hole := meadow(p, Planet.latlon(50, 60)); p.dig(hole * p.R, 60, 20); await until(p.still, 10); await moved(Travel.spot(p, hole)); await sound_("穴")

func anytime() -> void:
	title = "いつでも"; var far := Travel.spot(p, Planet.latlon(50, 60)); var back := Travel.city(p, p.cities[0])
	await boarded(); check(g.mode == g.Mode.FLY, "乗っている"); await moved(far); check(not g.bird.visible and g.bird.way == Bird.Way.AWAY, "背からでも移り、鳥はいなくなる"); await sound_("背から")
	await boarded(); await secs(1); await tap(KEY_F); check(await until(func(): return g.mode == g.Mode.TWEEN, 10), "背から降りる途中"); await moved(back); await secs(2); check(here().distance_to(back[0]) < 30 and g.mode == g.Mode.WALK, "降りる途中の動きに、引き戻されない")
	var c: Cave = p.caves[0]; g.walker.pos = p.position + c.along(30); await frames(2); check(p.gloom_at(here()) > .5, "洞窟の中"); await moved(far); await sound_("洞窟から")
	g.walker.pos = p.position + p.ruins[0].position; await frames(2); await moved(back); await sound_("石室から")
	title = "すぐ近く"; var near := Travel.spot(p, (here() + here().normalized().cross(Vector3.UP).normalized() * 15).normalized()); await settled(p); var o := await moved(near); check(o[0] < .05 and g.hud.veil == 0, "地面がそろっていれば、隠さない %.2f" % o[0])
	title = "地図"; press(KEY_M, true); press(KEY_M, false); check(g.hud.atlas.visible and paused, "M で開き、世界が止まる"); press(KEY_M, true); press(KEY_M, false); check(not g.hud.atlas.visible and not paused, "もう一度で閉じる")
