extends "res://tests/play.gd"
# 大きな鳥の背: 飛び方、昇れる高さ、降り方、ぶつかった時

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
	var gap: Vector3 = g.bird.position - earth.position
	g.shift_origin(Vector3(5000, -300, 20))
	check((g.bird.position - earth.position).distance_to(gap) < .1, "原点をずらしても位置関係は同じ")
	await fly_at(earth, Vector3(-1, .2, .3), 1000)
	var from: Vector3 = g.bird.position - earth.position
	var ahead: Vector3 = -g.bird.basis.z
	await hold([KEY_W], 4)
	var went: Vector3 = g.bird.position - earth.position - from
	check(g.bird.speed > 120 and g.bird.speed <= 155 and went.normalized().dot(ahead) > .98, "Wで前へ進む %s" % g.bird.speed)
	await hold([KEY_SHIFT], 3)
	check(g.bird.speed > 330 and g.bird.speed <= Bird.SPRINT.y, "Shiftで力いっぱい羽ばたく %s" % g.bird.speed)
	check(g.bird.position.length() < 1200, "浮動原点が鳥を追う")
	await hold([KEY_S], 6)
	check(g.bird.speed < 5 and g.bird.speed >= 0, "Sで、その場で羽ばたく %s" % g.bird.speed)
	for q in [[KEY_A, 1.0, "A"], [KEY_RIGHT, -1.0, "矢印キー"]]:
		var nose: Vector3 = -g.bird.basis.z; var top: Vector3 = (g.bird.position - earth.position).normalized(); await hold([q[0]], 1.0); check(g.bird.bank * q[1] > .4 and nose.signed_angle_to(-g.bird.basis.z, top) * q[1] > .4, "%sで、傾いて回る %.2f" % [q[2], g.bird.bank])
	await secs(2); check(absf(g.bird.bank) < .02, "放すと、水平に戻る")
	await hold([KEY_UP], 4); check(g.bird.speed > 100, "矢印キーでも前へ進む %s" % g.bird.speed)
	await secs(12); check(g.bird.speed > 38 and g.bird.speed < 75, "何もしなければ、ゆっくり滑空する %s" % g.bird.speed); await dive(earth)
	await fly_at(earth, meadow(earth, Whorl.field(0)), 150)
	await hold([KEY_W, KEY_SHIFT], 3)
	check(g.bird.speed < 300, "地表近くでは最高速が下がる %s" % g.bird.speed)
	await tap(KEY_V); eq(g.mode, g.Mode.FLY, "飛んでいる間は、Vで何も起きない"); check(g.cam.global_position.distance_to(g.bird.global_position) < 4, "いつも背からの眺め")
	var shaky: float = Settings.shake; Settings.shake = 0; g.bird._work = 1; var bob := 0.0
	for i in 60: g.bird._beat = i * .1; bob = maxf(bob, absf((g.bird.seat().origin - g.bird.position).dot(g.bird.basis.y) - Bird.SEAT.y))
	Settings.shake = shaky; check(bob < .001, "「画面の揺れ」を切ると、羽ばたきでも目は揺れない")

# 急降下で速くなり、引き起こすと、その勢いがしばらく残る
func dive(earth: Planet) -> void:
	await fly_at(earth, Vector3(-1, .2, .3), 1000); await hold([KEY_W], 4); var before: float = g.bird.speed; var up := (g.bird.position - earth.position).normalized()
	g.bird.basis = Basis.looking_at((-g.bird.basis.z - up * 1.2).normalized(), up); await hold([KEY_W], 3); var fast: float = g.bird.speed; check(fast > before + 80 and fast <= Bird.FASTEST, "急降下で速くなる %.0f → %.0f" % [before, fast])
	up = (g.bird.position - earth.position).normalized(); g.bird.basis = Basis.looking_at((-g.bird.basis.z).slide(up).normalized(), up); await hold([KEY_W], 2); check(g.bird.speed > before + 40, "引き起こしても、勢いが残る %.0f" % g.bird.speed)

func accidents() -> void:
	var earth := planet("地球")
	title = "墜落"
	var field := meadow(earth, Whorl.field(0))
	await fly_at(earth, field, 60, true)
	g.bird.speed = 200; g.bird.vel = -g.bird.basis.z * 200
	for i in 200:
		await frames(1)
		var up: Vector3 = (g.bird.position - earth.position).normalized()
		if g.bird.position.distance_to(earth.position) < earth.R + earth.ground(up) + 3.9: check(false, "地面にめり込む"); break
	eq(g.mode, g.Mode.FLY, "激突しても飛びつづけられる")

func landing() -> void:
	title = "着陸"
	var earth := planet("地球")
	await fly_at(earth, ocean(earth), 30)
	check(not g.prompt().begins_with("[F]"), "海には降りられない")
	await tap(KEY_F)
	eq(g.mode, g.Mode.FLY, "海では何も起きない")
	var spot := meadow(earth, Whorl.field(0))
	await fly_at(earth, spot, 200)
	eq(g.prompt(), "", "高い空では、案内を出さない")
	await fly_at(earth, spot, 30); check(await built(func(): return earth.pending.is_empty() and earth.done.is_empty()), "地面がそろう")   # そばの岩は、そこの地面ができるまでない。降り立つ所は岩で変わるので、そろえてから降りる
	await land(earth, spot)
	eq(g.bird.way, Bird.Way.LEAVE, "降ろすと、鳥は飛び去る"); var goal := g.bird._goal; var rough := earth.crags(goal).close(goal) or earth.crags(goal).beside(goal, 14); var off := (g.walker.pos - earth.position - goal).slide(goal.normalized()).length(); print("降り立つ所: 鳥から %.1f m、そばの岩 %s" % [off, rough]); check((([13.0, 8.0, 5.0] if rough else [13.0]) as Array).any(func(m: float) -> bool: return absf(off - m) < 1), "全身の見える所に降りる。ふだんは 13 m、そばに岩がある時だけ 8 m か 5 m (main.gd の _alight)。%.1f m" % off); var seen: Vector3 = g.cam.global_transform.affine_inverse() * g.bird.global_position; check(seen.z < 0 and absf(seen.x) < 3, "鳥のほうを向いている")
	check(absf((g.walker.pos - earth.position).length() - earth.R - earth.ground((g.walker.pos - earth.position).normalized())) < .2, "人は地面に立つ"); await secs(4); check(g.bird.visible and g.bird.position.distance_to(g.walker.pos) > 25, "空へ上がっていく"); check(await until(func(): return g.bird.way == Bird.Way.AWAY, 25), "見えなくなる")
	await boarded(); await frames(2); eq(g.mode, g.Mode.FLY, "また乗れる"); check(g.alt > 4, "飛んでいる")

# 高く昇ると、壁に当たらずに水平になり、地球の空から出られない。ほかの星は、景色として空にある
func lofty() -> void:
	title = "昇れる高さ"; var earth := planet("地球"); var top := earth.R + Loft.TOP; var high := func() -> float: return g.bird.position.distance_to(earth.position)
	for q in [["ふつうに", [KEY_W], 1.0], ["全速で", [KEY_W, KEY_SHIFT], 1.0], ["真上へ全速で", [KEY_W, KEY_SHIFT], 0.0]]:
		var dir := meadow(earth, Whorl.field(0)); await fly_at(earth, dir, 300); var side := g.bird.basis.z
		g.bird.basis = Basis.looking_at((dir - side * q[2]).normalized(), side if q[2] == 0 else dir); var worst := 0.0; var was: float = high.call(); var up_was := 0.0; var jolt := 0.0; var over := 0.0
		for k in q[1]: press(k, true)
		for i in 60 * 14:
			await frames(1); var now: float = high.call(); var rise := (now - was) * 60; worst = maxf(worst, now); if i > 30: jolt = maxf(jolt, up_was - rise)
			up_was = rise; was = now
		for k in q[1]: press(k, false)
		var up := (g.bird.position - earth.position).normalized(); over = rad_to_deg(asin(-g.bird.basis.z.dot(up)))
		check(worst < top + 3 and high.call() > top - 40, "%s昇ると、雲の上の決まった高さに落ちつく (いちばん上 %.0f m、終わり %.0f m)" % [q[0], worst - earth.R, high.call() - earth.R])
		check(absf(over) < 4 and g.bird.basis.y.dot(up) > .95, "%s: ひとりでに水平になる (%.1f 度)" % [q[0], over]); check(g.bird.speed > 90, "%s: 止められず、前へ飛びつづける %.0f" % [q[0], g.bird.speed])
		check(jolt < 60, "%s: 壁に当たったようには止まらない (一コマに変わる昇る速さ %.0f m/秒)" % [q[0], jolt])
	g.bird.basis = Basis.looking_at(-(g.bird.position - earth.position).normalized(), g.bird.basis.z); await hold([KEY_W], 2); check(high.call() < top - 100, "下へは、すぐ降りられる")
	check(g.planets.size() == 1 and g.planets[0].body.name == "地球", "旅の舞台は地球だけ。月と惑星は、空の絵")

# 自然遺産の上に降り、歩き、また乗る。脇から突っ込んでも、岩の中には入らない
func crag() -> void:
	var p := planet("地球")
	for who in ["ナミブ砂海", "グランドキャニオン", "武陵源"]:
		title = who; var n: Node3D = p.wonders.filter(func(q): return q.get_meta("name") == who)[0]; var up := n.position.normalized()
		var deep := func(at: Vector3) -> float: var d := at.normalized(); return p.R + p.ground(d, at.length()) - at.length()   # 足の下の面 (岩か、岩のあいだの地面) より、どれだけ沈んでいるか
		var side := n.basis.x; await fly_at(p, (n.position + side * 200).normalized(), 25); g.bird.basis = Basis.looking_at(-side, up); g.bird.speed = 250; var worst := -INF
		for i in 90: await frames(1); worst = maxf(worst, deep.call(g.bird.position - p.position))
		check(worst < .1, "鳥は岩に入らない (%.1f m)" % worst)
		await fly_at(p, up, 25); await tap(KEY_F); var down := await until(func(): return g.mode == g.Mode.WALK, 5); check(down, "岩の上に降りられる")
		if not down: continue
		var me: Vector3 = g.walker.pos - p.position; var foot: Vector3 = g.bird._goal
		check(absf(deep.call(me)) < .1 and absf(deep.call(foot)) < .1 and me.distance_to(foot) < 25, "人も鳥も、岩の面の上に立つ (人 %.2f 鳥 %.2f)" % [deep.call(me), deep.call(foot)])
		await hold([KEY_W], 1.5); me = g.walker.pos - p.position; check(deep.call(me) < .1, "降りてから歩いても沈まない")
		await boarded(); check(g.mode == g.Mode.FLY, "また乗って飛べる"); await secs(1)

# 張り出しの下 (地球のアーチと、宙に浮く異物) でも、高さは下の地面から測る。上の面にも下の面にも飛ばされずに、飛んで、降りられる
func arch() -> void:
	for name in ["地球"]:
		var p := planet(name); var spots := []
		for n in p.wonders:
			var best := []; var side: Vector3 = n.basis.x.normalized(); var up: Vector3 = n.position.normalized()
			for i in 400:   # 上にも下にも、鳥の通れるすき間がある所
				var d: Vector3 = (n.position + side.rotated(up, i * 2.4) * sqrt(i) * 3).normalized(); var low := p.open_ground(d); var top := p.ground(d)
				if top - low < 16 or absf(p.ground(d, p.R + low + 9) - low) > .1 or low < p.sea + 2: continue
				var room_: float = p.rocks.reach(d * (p.R + low + 9), d, 200.0); if room_ < 5 or best and best[1] >= room_: continue
				best = [d, room_, low, top]
			if best: spots.append([n.get_meta("name")] + best)
		title = "%sの張り出しの下" % name; print("%s %s" % [title, spots.map(func(q): return "%s %.0f m" % [q[0], q[2]])]); check(not spots.is_empty(), "張り出しがある")
		for q in spots.slice(0, 4):
			title = "%s %s" % [name, q[0]]; var dir: Vector3 = q[1]; await fly_at(p, dir, 100)
			g.bird.position = p.position + dir * (p.R + q[3] + 9); g.bird.speed = 0; g.bird.vel = Vector3.ZERO; await frames(3); var at: Vector3 = g.bird.position - p.position
			check(absf(g.alt - 9) < 1.5 and absf(at.length() - p.R - q[3] - 9) < 1.5, "高さは下の地面から (計器 %.1f)" % g.alt)
			var worst := 0.0; var fast := 0.0; var was: Vector3 = at; press(KEY_W, true)
			for i in 60: await frames(1); at = g.bird.position - p.position; worst = maxf(worst, absf(at.length() - was.length())); fast = maxf(fast, g.bird.speed); was = at
			press(KEY_W, false); print("%s: 計器 %.1f 一コマの上下 %.2f 一秒後の速さ %.0f" % [title, g.alt, worst, fast]); check(worst < 3, "くぐるあいだに、上下へ飛ばされない (%.2f m)" % worst)
			await fly_at(p, dir, 100); g.bird.position = p.position + dir * (p.R + q[3] + 9); g.bird.speed = 0; g.bird.vel = Vector3.ZERO; await frames(3); await tap(KEY_F)
			check(await until(func(): return g.mode == g.Mode.WALK, 5), "張り出しの下に降りられる"); if g.mode != g.Mode.WALK: continue
			at = g.bird._goal; var me: Vector3 = g.walker.pos - p.position
			check(absf(at.length() - p.R - p.ground(at.normalized(), at.length())) < .2 and at.length() < p.R + q[4] - 5, "鳥は張り出しの下の面に立つ"); check(absf(me.length() - p.R - p.wade(me.normalized(), me.length())) < .2 and me.length() < p.R + q[4] - 5, "人も下に立つ (面から %.2f 鳥から %.1f 上の面まで %.1f 地面 %.1f 海 %.1f)" % [me.length() - p.R - p.wade(me.normalized(), me.length()), me.distance_to(at), p.R + q[4] - me.length(), p.open_ground(me.normalized()) + p.R - me.length(), p.sea])
			await until(func(): return g.bird._t > .1, 2); was = g.bird.position - p.position; var hits := 0; var t0 := Time.get_ticks_usec(); g.bird._aim(p.crags(at, 200), at.normalized(), g.bird._away); print("飛び去る向きを選ぶ %.1f ms、上がるまで %.1f 秒" % [(Time.get_ticks_usec() - t0) / 1000.0, g.bird._slow])
			while g.bird.way == Bird.Way.LEAVE and g.bird._t < 6: await frames(1); at = g.bird.position - p.position; var step := at - was; if step.length() > .01: hits += int(p.crags(at, 60).reach(was, step.normalized(), step.length()) < step.length() - .001); was = at
			check(hits == 0, "張り出しの下から、岩を抜けずに飛び去る (%d 回)" % hits)
			await boarded()
