extends "res://tests/ride.gd"
# 大きな鳥から降りる: ゆっくり、待たせすぎず、途中でまた飛べる。家と海をよける。降りたすぐ後にも呼べる
func run() -> void: await ready_(); await boarded(); await down(); await resumed(); await aside(); await again()

# 降りはじめてから人が立つまで: [足が着くまでの秒, 着く時の速さ, いちばん低かった隔たり]
func sunk_() -> Array:
	var n := 0; var pace := 0.0; var was := bird_().length(); var low := INF
	await tap(KEY_F); eq(g.bird.way, Bird.Way.SINK, "降りはじめる")
	while g.mode == g.Mode.FLY and n < 60 * 20: await frames(1); n += 1; if g.mode == g.Mode.FLY: pace = was - bird_().length(); was = bird_().length(); low = minf(low, was - earth.R - earth.deck(bird_().normalized(), was + 2))
	var sec := n / 60.0; check(await until(func(): return g.mode == g.Mode.WALK, 3), "人を立たせる"); return [sec, pace * 60, low]

func down() -> void:
	for q in [[10.0, .5, 4.0], [30.0, 1.5, 4.5], [75.0, 2.0, 5.5], [300.0, 3.0, 8.0], [1050.0, 5.0, 12.0]]:
		title = "%.0f m から降りる" % q[0]; if g.mode == g.Mode.WALK: await boarded()
		await fly_at(earth, spot, q[0]); g.bird.speed = 60; await hold([KEY_W], .5); var o := await sunk_(); print("%s: %.1f 秒、着く速さ %.1f m/秒、低さ %.2f m" % [title, o[0], o[1], o[2]])
		check(o[0] > q[1] and o[0] < q[2], "ゆっくりで、待たせすぎない %.1f 秒" % o[0]); check(o[1] < 2.5, "そっと着く %.1f m/秒" % o[1]); check(o[2] > Bird.TALL - .5, "地面に沈まない %.2f m" % o[2])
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

func again() -> void:
	title = "降りたすぐ後に呼ぶ"; await quiet(spot); await boarded(); await land(earth, spot); await secs(1); eq(g.bird.way, Bird.Way.LEAVE, "飛び去る途中"); var o := await called(); check(o[0] > 1 and o[1] < 1.6, "すぐ乗れる (一コマ %.2f m)" % o[1])
	title = "跳んでいる間に呼ぶ"; await quiet(spot); press(KEY_SPACE, true); await secs(.4); press(KEY_SPACE, false); check(not g.walker.grounded, "宙にいる"); await called(.5)
