extends "res://tests/calm.gd"
# 大地から生まれた二種の動き: 鉱脈蛇が弧を描いて出入りすること、泥甲獣が転がり、突き進み、泥の板を落とすこと。攻めない間は、どちらも人と船から離れた所だけを通る。攻めは beasts_hunt.gd
func run() -> void:
	var base := await field(); await arcs(base); await leaves(base); await crust(base)

func put(k: String, base: Vector3, far: float) -> Monsters.Foe:
	g.monsters.clear(); await stand(base); var d := (base + g.walker.facing * far).normalized(); var f := g.monsters.spawn(earth, k, d * (earth.R + earth.ground(d)), -g.walker.facing); f.slam = 1e9; return f   # 攻めは、頼んだ時だけ

func arcs(base: Vector3) -> void:
	title = "鉱脈蛇"; var f: Lode = await put("鉱脈蛇", base, 200); var outs := 0; var top := 0.0; var gap := 1e9; var was := f.state; var both := false; var split := 0.0; var under_hit := false; var over_hit := false; var bad := 0
	check(not f.visible and f.state == f.UNDER, "はじめは土の中"); _at = here(); _worst = 0
	for i in 60 * 45:
		await frames(1); _worst = maxf(_worst, here().distance_to(_at))
		if f.state != was: was = f.state; if was == f.OUT: outs += 1; if not Lode.fits(earth, f._a, here(), g.ship.position - earth.position) and outs > 1: bad += 1
		if f.state == f.UNDER: under_hit = under_hit or f.within(f.pos, 30); continue
		top = maxf(top, f.heart().length() - earth.R - earth.ground(f.heart().normalized())); over_hit = over_hit or f.within(f._at(f._len / 2), 5)
		both = both or f._s > f._len and f._s < f.N * f.PITCH * f.big()
		for j in f.N: gap = minf(gap, f._at(f._s - j * f.PITCH * f.big()).distance_to(here()))
		for j in f.N - 1: var o := f._skel.get_bone_pose_position(f._bones[j]).distance_to(f._skel.get_bone_pose_position(f._bones[j + 1])); split = maxf(split, absf(o - f.PITCH))
	check(outs >= 2, "何度も飛び出す %d 回" % outs); check(top > 90, "弧は見上げる高さ %.0f m" % top); check(both, "体が長いので、出る所と潜る所が同時に見える"); check(gap > 70, "人の近くは通らない %.0f m" % gap); eq(bad, 0, "出入り口は、街・海・遺構・人・船から離れている")
	check(split < .12, "節は離れない %.3f" % split); check(over_hit and not under_hit, "外にある間だけ、技が当たる"); check(_worst < .05, "人は動かされない")
	await until(func(): return f.state == f.OUT and f._s > f._len * .8, 40); g.monsters.hit_near(f._at(f._len * .5), 5, 60.0); check(f.hp < f.row[5] and f._s > 0, "弧のどこに当てても効く"); f.hp = 1; g.monsters._hit(f, 10); Engine.time_scale = 1; await secs(f.gone + .6); Engine.time_scale = 1; check(g.monsters.list.is_empty(), "倒れると、崩れて消える")
	await secs(7); eq(earth.get_children().filter(func(q): return q is Clods).size(), 0, "割れた地面は、後に残らない")

# 人に追いつく速さなので、時が来たら自分から去る。去らないと、次の敵が現れない
func leaves(base: Vector3) -> void:
	title = "鉱脈蛇は去る"; var f: Lode = await put("鉱脈蛇", base, 200); await secs(40); check(not f.leaving, "しばらくは、まわりで跳んでいる"); await until(func(): return f.leaving, 60); var sec := f.born; check(sec > 60 and sec < 95, "%.0f 秒で去り始める" % sec)
	await until(func(): return not is_instance_valid(f), 60); check(g.monsters.list.is_empty(), "遠くへ行って、消える")

func crust(base: Vector3) -> void:
	title = "泥甲獣"; var f: Loam = await put("泥甲獣", base, 130); f.held = 0; f.born = 9; f._tired = 0; f.shed = 0; var seen := {}; var near := 1e9; var most := 0.0; var low := 1.0; _at = here(); _worst = 0; var step := 0.0; var was := f.pos
	for i in 60 * 70:
		await frames(1); seen[f.act] = seen.get(f.act, 0) + 1; near = minf(near, minf((f.pos - here()).length(), (f.pos - g.ship.position + earth.position).length())); step = maxf(step, f.pos.distance_to(was)); was = f.pos; _worst = maxf(_worst, here().distance_to(_at))
		if seen.has("rush"): most = maxf(most, f.shed); if f.act == "roll" and most > .2: low = minf(low, f.shed)
	check(seen.has("roll") and seen.has("rush"), "転がり、突き進む %s" % seen); check(near > f.room() - 1.5, "人にも船にも踏み込まない %.0f m (足もと %.0f m)" % [near, f.room()]); check(step < 1.2, "跳ぶようには動かない %.2f m" % step); check(most > .25, "突き進んだ後に、泥の板が落ちる %.2f" % most); check(_worst < .05, "人は動かされない")
	f.act = ""; f.shed = 0; f._goal = 0; f._tired = 1e9; f.poise = -1e9; g.monsters._hit(f, 100); Engine.time_scale = 1; await secs(1); Engine.time_scale = 1; check(f.shed > .1 and f.shed < .6, "技を受けると、板がいくらか落ちる %.2f" % f.shed)
	f.hp = 1; g.monsters._hit(f, 10); Engine.time_scale = 1; await secs(1.5); Engine.time_scale = 1; check(g.monsters.list.is_empty(), "倒れたものは消える"); g.monsters.clear()
