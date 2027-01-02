extends "res://tests/ride.gd"
# 大きな鳥から降りる: ゆっくり、待たせすぎず、途中でまた飛べる。家と海をよける。降りたすぐ後にも呼べる
func run() -> void: await ready_(); await boarded(); await down(); await resumed(); await aside(); await woods(); await again()

# 降りはじめてから人が立つまで: [足が着くまでの秒, 着く時の速さ, いちばん低かった隔たり]
func sunk_() -> Array:
	var n := 0; var pace := 0.0; var was := bird_().length(); var low := INF
	await tap(KEY_F); eq(g.bird.way, Bird.Way.SINK, "降りはじめる")
	while g.mode == g.Mode.FLY and n < 60 * 20: await frames(1); n += 1; if g.mode == g.Mode.FLY: pace = was - bird_().length(); was = bird_().length(); low = minf(low, was - earth.R - earth.deck(bird_().normalized(), was + 2))
	var sec := n / 60.0; check(await until(func(): return g.mode == g.Mode.WALK, 3), "人を立たせる"); return [sec, pace * 60, low]

func down() -> void:
	for q in [[10.0, 1.2, 4.2], [30.0, 2.8, 4.4], [75.0, 3.2, 5.0], [300.0, 4.5, 6.0], [1050.0, 7.0, 9.5]]:
		title = "%.0f m から降りる" % q[0]; if g.mode == g.Mode.WALK: await boarded()
		await fly_at(earth, spot, q[0]); g.bird.speed = 60; await hold([KEY_W], .5); var o := await sunk_(); print("%s: %.1f 秒、着く速さ %.1f m/秒、低さ %.2f m" % [title, o[0], o[1], o[2]])
		check(o[0] > q[1] and o[0] < q[2], "ゆっくりで、待たせすぎない %.1f 秒" % o[0]); check(o[1] < 2.5, "そっと着く %.1f m/秒" % o[1]); check(o[2] > Bird.TALL - .5, "地面に沈まない %.2f m" % o[2])   # 木の多い所では、低い所からでも、25 m ほど脇の空いた所へ寄る分だけ長くかかる
		check(absf(here_().length() - earth.R - earth.ground(here_().normalized())) < .2, "人は地面に立つ"); eq(g.bird.way, Bird.Way.LEAVE, "降ろすと、飛び去る")

func resumed() -> void:
	for q in [[75.0, 1.0], [30.0, 1.0], [700.0, 2.5]]:
		title = "降りる途中で押し直す"; if g.mode == g.Mode.WALK: await boarded()
		await fly_at(earth, spot, q[0]); await tap(KEY_F); await secs(q[1]); eq(g.prompt(), "[F] また飛ぶ", "案内"); var was := bird_(); await tap(KEY_F); eq(g.bird.way, Bird.Way.RIDE, "また飛ぶ")
		await hold([KEY_W], 2); check(g.mode == g.Mode.FLY and g.bird.speed > 30 and bird_().distance_to(was) > 40, "そのまま飛びつづける %.0f" % g.bird.speed); check(bird_().length() > earth.R + earth.deck(bird_().normalized(), bird_().length()) + 3.9, "地面に触れない")

# 家の上、海の上
func aside() -> void:
	for c: City in earth.cities.slice(0, 3):
		var b: City.Building = c.buildings.reduce(func(a, q): return q if q.top > a.top else a); var up := c.at(b.x, b.z).origin.normalized()
		title = "%sのいちばん高い家の上" % c.title; if g.mode == g.Mode.WALK: await boarded()
		await fly_at(earth, up, b.top + 25); var o := await sunk_(); var foot: Vector3 = g.bird._goal; print("%s: %.1f 秒、低さ %.2f m" % [title, o[0], o[2]]); check(earth.push_out(foot + foot.normalized() * 2, 3) == foot + foot.normalized() * 2, "家の上でなく、脇の道に降りる"); check(o[0] < 12, "引っかからない %.1f 秒" % o[0]); off()
	for high in [40.0, 500.0]: title = "海の上 %.0f m" % high; await boarded(); await fly_at(earth, ocean(earth), high); g.hud.msgs.clear(); await tap(KEY_F); eq(g.bird.way, Bird.Way.RIDE, "降りない"); check(g.prompt().contains("水の上") or said("水の上"), "わけを知らせる")
	off()

# 森: 降りる途中で、幹にも太い枝にも触れない
func woods() -> void:
	await boarded(); await fly_at(earth, spot, 60); var some := func() -> Array: return earth.things_near(bird_(), 900).filter(func(f): return f.shown and f.kind == Fragile.TREE and f.top * f.at.basis.y.length() > 7)
	await until(func(): g.bird.speed = 0; return some.call().size() > 20, 40); var all: Array = some.call(); check(all.size() > 20, "木のある所 %d" % all.size()); if all.is_empty(): off(); return
	for i in 8:   # あとの三つは、木がまだ生えそろわない所へ、着いてすぐ降りる
		title = "森 %d" % i; if g.mode == g.Mode.WALK: await boarded()
		var at: Vector3 = all[i * all.size() / 5].pos().normalized() if i < 5 else spot.rotated(spot.cross(Vector3.UP).normalized().rotated(spot, i * 2.1), 1700 / earth.R)
		await fly_at(earth, at, [25.0, 60.0, 40.0, 150.0, 30.0, 60.0, 60.0, 90.0][i]); if i < 5: await secs(2)
		if i >= 5 and (earth.natural_height(at) < earth.sea + 5 or earth.rocks.close(at * earth.R)): continue
		await tap(KEY_F); eq(g.bird.way, Bird.Way.SINK, "降りはじめる"); var near := INF; var n := 0
		while g.mode == g.Mode.FLY and n < 60 * 20:
			await frames(1); n += 1; var b := bird_()
			for f in Bird._trees(earth, b, 25): if b.length() < f.pos().length() + Bird._tall(f): near = minf(near, (f.pos() - b).slide(b.normalized()).length() - Bird._broad(f))
		print("%s: %.1f 秒、いちばん近い木まで %.1f m" % [title, n / 60.0, near]); check(n < 60 * 12, "待たせすぎない %.1f 秒" % (n / 60.0)); check(near > 1, "木に触れない %.1f m" % near); await until(func(): return g.mode == g.Mode.WALK, 3)
	title = "降りるあいだに木が生えた"; if g.mode == g.Mode.WALK: await boarded()
	var fit := all.filter(func(f: Fragile) -> bool: var d := f.pos().normalized(); return earth.normal_at(d).dot(d) > .95 and not earth.rocks.close(f.pos())); var oak: Fragile = fit[fit.size() / 2]; await fly_at(earth, oak.pos().normalized(), 60); check(await until(func(): g.bird.speed = 0; var near_ := Bird._trees(earth, oak.pos(), 110); return near_.size() > 5 and near_.any(func(f: Fragile) -> bool: return f.pos().distance_to(oak.pos()) < .1), 20), "その木も、まわりの木も生えそろう"); await tap(KEY_F); g.bird._goal = oak.pos(); g.bird._wood = 0; g.bird._look = 0; await frames(2)
	var off_ := (g.bird._goal - oak.pos()).slide(oak.pos().normalized()).length(); check(off_ > Bird._broad(oak) + 3, "幹から離れた所を選び直す (%.1f m、枝の張り %.1f m、まわりの木 %d、形 %d)" % [off_, Bird._broad(oak), g.bird._wood, g.bird.way]); await until(func(): return g.mode == g.Mode.WALK, 12)
	off()

func again() -> void:
	title = "降りたすぐ後に呼ぶ"; await quiet(spot); var seen := [-1, 0]; check(await until(func(): var now := Bird._trees(earth, spot * earth.R, 130).size(); seen[1] = seen[1] + 1 if now == seen[0] and now > 0 and earth.pending.is_empty() and earth.done.is_empty() else 0; seen[0] = now; return seen[1] > 60, 40), "木が生えそろう %s" % [seen]); await boarded(); await land(earth, spot); await secs(1); eq(g.bird.way, Bird.Way.LEAVE, "飛び去る途中"); var o := await called(); check(o[0] > 1 and o[1] < 1.6, "すぐ乗れる (いちばん狭い隔たり %.2f m、一コマ %.2f m、木 %d → %d)" % [o[0], o[1], seen[0], Bird._trees(earth, spot * earth.R, 130).size()])
	title = "突き上げられて、宙にいる間に呼ぶ"; await quiet(spot); g.walker.rise = 8; g.walker.grounded = false; await secs(.4); check(not g.walker.grounded, "宙にいる"); await called(.5)
