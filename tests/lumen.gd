extends "res://tests/play.gd"
# 光の街: 洞窟から歩いて入り、闇の中で継ぎ目なく移り、街を歩き、落ちてもゆっくり降り、歩いて出る
var earth: Planet; var l: Lumen
func at(v: Vector3) -> Vector3: return earth.position + l.transform * l.in_town(v).origin
func here() -> Vector3: return l.transform.affine_inverse() * (g.walker.pos - earth.position)
func put(v: Vector3) -> void: g.walker.pos = at(v); g.walker.vel = Vector3.ZERO; g.walker.rise = 0; g.walker.grounded = true; await frames(2)
func walk_to(goal: Callable, sec: float, near := 1.5, run_ := true) -> bool:   # goal(): いまの行き先 (星の座標)
	press(KEY_W, true); if run_: press(KEY_SHIFT, true)
	var ok := await until(func():
		var me: Vector3 = g.walker.pos - earth.position; var to: Vector3 = goal.call() - me; var up := me.normalized(); g.walker.facing = to.slide(up).normalized(); return to.slide(up).length() < near, sec)
	press(KEY_W, false); press(KEY_SHIFT, false); await frames(1); return ok
func run() -> void:
	await boot(); earth = planet("地球"); l = earth.lumen; var n := l.host; title = "光の街"
	check(not l.inside() and not l.stage.visible and l.stage.get_child_count() == 0, "離れている間は、何も作らない")
	await land(earth, meadow(earth, Planet.latlon(50, 60))); g.walker.pos = earth.position + n.transform * Vector3(-60, 1, 66); await frames(2); g.fauna.wait = 1e9; g.monsters.wait = 1e9
	check(await until(func(): return l.ready_(), 20), "近づくと、裏で作り終える"); check(not l.stage.visible, "外からは見えない")
	g.walker.pos = earth.position + n.transform * Vector3(-52, 1.0, 58); g.walker.grounded = true; await frames(3)
	for i in Wonders.HALONG.size() - 1:
		var w := Wonders.HALONG[i]; var ok := await walk_to(func(): return (l.transform if l.inside() else n.transform) * Vector3(w.x, 1, w.z), 20)
		check(ok, "洞窟の %d 番目の角まで歩ける %s" % [i, (l.transform if l.inside() else n.transform).affine_inverse() * (g.walker.pos - earth.position)])
	check(l.inside() and l.stage.visible and not g.star.visible and g.cam.far == Lumen.SIGHT, "闇の中で、別世界へ移っている"); check(g.ahead._due.is_empty(), "見えない地上の描き方を、街の中で支度しない"); check(earth.gloom_at(g.walker.pos - earth.position) > .9, "外の光も音も届かない")
	check(await walk_to(func(): return at(Vector3(0, 0, Lumen.FAR - 8)) - earth.position, 20), "黒い水へ出られる %s" % here())
	check(absf((here().y + (here() * Vector3(1, 0, 1)).length_squared() / 2 / l.round_)) < .3 and g.walker.grounded, "浅い水に立つ 高さ %.2f" % here().y)
	for v: Vector3 in [Lumen.FIELD, Vector3(-150, 0, 0), Vector3(0, 0, -150)]: var q := l.in_town(v).origin; check(absf((q + Vector3.UP * l.round_).length() - l.round_) < .05, "街のどこも、水の面の高さにある %s" % v)
	# 床と橋
	check(l.spans.all(func(q): return not q.rock.node.visible) and l._rocks.all(func(q): return not q.node.visible or q.node.mesh.surface_get_material(0) != null), "立つための網は、描かれない")
	check(await walk_to(func(): return at(Vector3(22, 0, 147)) - earth.position, 40), "坂の下まで歩ける"); check(await walk_to(func(): return at(Vector3(0, 6, 134)) - earth.position, 20), "坂を登る"); await put(Vector3(0, 6, 134))
	check(await walk_to(func(): return at(Vector3(0, 8, 98)) - earth.position, 20) and g.walker.grounded, "二つ目の床へ歩ける")
	check(g.magic.hushed(), "街の中では、技が使えない")
	var b: Lumen.Span = l.spans[0]; l.t = 0; while l.since(b.at.origin) > 30: l.t += .5
	await secs(2.5); check(b.k > .9 and b.rock in l._rocks, "灯りの波が来ると、橋が現れる")
	await put(l.in_town(Vector3.ZERO).origin * 0 + Vector3(-18, 9.6, 95)); await secs(.5); check(b.holds(here()), "橋に立てる %s" % here())
	while l.since(b.at.origin) < Lumen.GAP * .6: l.t += .5
	await secs(5); check(b.k > .9 and g.walker.grounded, "波が過ぎても、乗っている間は消えない %.2f" % b.k)
	await put(Vector3(0, 8, 98)); while l.since(b.at.origin) < Lumen.GAP * .6: l.t += .5
	await secs(5.5); check(b.k < .1 and not b.rock in l._rocks, "離れると消える %.2f" % b.k)
	# 落ちる
	await put(Vector3(-18, 30, 95)); g.walker.grounded = false; var fast := 0.0
	check(await until(func(): fast = minf(fast, g.walker.rise); return g.walker.grounded, 15), "落ちても、水に着く"); check(fast > -6.5, "ゆっくり降りる %.1f" % fast)
	# 端
	await put(Vector3(0, 0, -380)); await walk_to(func(): return at(Vector3(0, 0, -900)) - earth.position, 6); check(((here() - l.town.origin) * Vector3(1, 0, 1)).length() < Lumen.EDGE + 1 and l.inside(), "果てより先へは行かない %.1f m %s" % [(here() - l.town.origin).length(), l.inside()])
	# 出る
	await put(Vector3(0, 0, Lumen.FAR - 6))
	for i in [7, 6, 5, 4, 3, 2, 1, 0]: var w := Wonders.HALONG[i]; check(await walk_to(func(): return (l.transform if l.inside() else n.transform) * Vector3(w.x, 1, w.z), 20), "帰りの %d 番目の角" % i)
	eq(g.monsters.ripe, "", "洞窟の中では、外の敵の支度をしない")
	check(not l.inside() and not l.stage.visible and g.star.visible and g.cam.far > 1e5, "歩いて、元の海辺へ戻る")
	await fight()
func fight() -> void:
	title = "断面"; l.show_(g, true); await put(Lumen.FIELD + Vector3(0, 0, 40)); await frames(5); g.monsters.wait = 0.0
	check(await until(func(): return g.monsters.list.any(func(f): return f is Section), 10), "黒い水の上にいる"); var s: Section = g.monsters.list.filter(func(f): return f is Section)[0]
	check(s.asleep and not g.magic.hushed(), "静かにそこにいて、ここでは技が使える"); await secs(3); check(s.asleep and g.sound.music.still() > 90, "近づくまで、襲わず、曲も鳴らない"); await arrow(s)
	await put(Lumen.FIELD + Vector3(0, 0, 17)); check(await until(func(): return g.sound.music.level == 1, 5) and g.sound.music.song == "lumen" and s.asleep and g.monsters.facing == s, "気づかれる手前で出会い、曲が始まる"); await put(Lumen.FIELD + Vector3(0, 0, 40))
	s.strike(40, 1); check(not s.asleep and s.hp < Denizen.LIFE, "技が当たると動きだす"); var seen := {}; var hits := 0; var line := [0.0, 0.0, 0.0]; var was := g.walker.pos
	for i in 30 * 60:
		await frames(1); seen[s.act] = true
		if g.walker.vel.length() > 10.5: hits += 1
		if s.act == "warn": line[0] = s._near_hit()
		elif s.act == "strike" and s._turn % 2 and not s._hit_: line[1] = s._near_hit()
		elif s.act == "strike" and s._turn % 2 == 0 and absf(s.t * Section.RUN - Section.LANE / 2) < .5: line[2] = s._near_hit()
	check(g.sound.music.song == "lumen" and g.sound.music.level == 1, "戦いの曲が鳴る %.2f" % g.sound.music.level)
	check(seen.has("warn") and seen.has("strike") and seen.has("open"), "前ぶれ、攻め、隙が順に来る %s" % [seen.keys()]); check(hits > 0, "止まっていれば押される"); check(line[0] < .95 and line[1] > .97 and line[2] > .97, "枠の線は、幕が当たる時に、まん中へ着く %s" % [line])
	await put(Lumen.FIELD + Vector3(0, 0, 30)); check(await until(func(): return s.act == "open" and s.soft() > 1.6, 30), "幕が芯を通る間は、深く効く")
	for i in 3: s.strike(900, 10 + i); await secs(1); check(s.stage == i + 1, "傷の段が進む %d" % s.stage)
	check(s.dying >= 0 and g.monsters.quarry(here_()) == null, "最期。矢印も、もう指さない"); check(await until(func(): return not g.monsters.list.any(func(f): return f is Section), 15), "全身を見せてから消える")
func here_() -> Vector3: return g.walker.pos - earth.position
func arrow(s: Section) -> void:   # 方角の矢印 (ui/pointer.gd)
	var o := g.hud.pointer; check(g.monsters.quarry(here_()) == s, "街のどこにいても、指す相手は断面"); check(s.lead(l.host.transform * Vector3(-60, 1, 66)) == Vector3.ZERO, "外の浜へは教えない")
	await look(s.heart()); check(await until(func(): return o.lit == 0, 5), "正面に見えていれば、矢印は出ない"); g.walker.facing = -g.walker.facing; g.walker.pitch = 0
	check(await until(func(): return o.lit == 1 and o.goal == Pointer.Goal.BEAST, 5), "背を向けると、矢印が出る"); check(absf(Vector2.from_angle(o.turn).x) > .8, "横へ回れと指す %.2f" % o.turn)
