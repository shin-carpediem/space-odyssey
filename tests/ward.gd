extends "res://tests/play.gd"
# 遺構の石室と番人: 中には雨も草木も入らない。どの技も一度では倒せず、殻は三段の順に砕け、倒れる前に必ず大技を見せる
var p: Planet; var n: Node3D; var w: Ward

func run() -> void:
	await boot(); p = planet("地球"); n = p.ruins[0]
	await land(p, n.position + n.basis.z * 150); g.monsters.wait = 1e9
	ready(); await chamber()
	await casts()
	await flying()
	await vanish()
	for k in Monsters.WARDS: await fight(k)

# 近づく前の支度が、本物の番人と蔦に使う描き方を、もれなく含むか
func ready() -> void:
	title = "近づく前の支度"; check(n.has_meta("asked"), "近づくと、いちどだけ頼む")
	var woods := n.find_children("*", "MeshInstance3D", true, false).filter(func(q): return q.visibility_range_end == 700)
	for k in Monsters.WARDS:
		var names: Array = g.monsters._hall(k).map(func(s): return s[0]); eq(names.size(), 4, k + " の影・色・奥行きと、蔦の影"); var real := Ward.new(g, p, n, k, "")
		for s in Prewarm.steps(func(): return Ward.new(g, p, n, k, "")): check(s[0] in names, k + " の体")
		for q in real.find_children("*", "MeshInstance3D", true, false): for i in q.mesh.get_surface_count(): check(q.get_active_material(i).shader == Shape.shader("ward").shader, k + " は番人の描き方だけで描く")
		check(woods.size() == 1 and Prewarm.steps(woods[0].duplicate).any(func(s): return s[0].ends_with(" 影") and s[0] in names), "蔦の影"); real.free()

func at(z: float, x := 0.0) -> Vector3: return n.position + n.basis.z * z + n.basis.x * x
func rouse(k: String) -> void:
	g.monsters._back.clear(); g.monsters.clear(); await stand(at(20)); w = Ward.new(g, p, n, k, "%d:%d:0" % [p.sys_id, p.body.index]); g.monsters.planet = p; p.add_child(w); g.monsters.list.append(w); w.asleep = false; await frames(2)

func chamber() -> void:
	title = "石室"; await stand(at(60)); await secs(1)
	Crypt.tell(n); Crypt.tell(p.ruins[1]); check(Crypt._at == n, "明かりを伝えるのは、いちばん近い石室だけ")
	var town := at(-900) + n.basis.y * 20; var outside := at(150)
	var eye := func(z: float) -> Vector3: return at(z) + n.basis.y * 3.2
	check(p.walled(eye.call(39.5), town) and p.walled(eye.call(39.5), at(-2000)) and p.walled(eye.call(20), outside), "石室の中と、敷居から奥を見たときは、壁の向こうの名札を出さない")
	check(not p.walled(eye.call(41), outside) and not p.walled(eye.call(41), at(41, 800)) and not p.walled(eye.call(41), at(-900) + n.basis.y * 5000), "敷居から外や空を見れば、名札は出る")
	var low := 0.0; var was := -1.0
	for z in range(600, 300, -2):
		var d := at(z * .1).normalized(); var h := p.wade(d); if was > 0: low = maxf(low, absf(h - was))
		was = h
	check(low < .16, "基壇は、つまずかずに上れる (20 cm ごとの段 %.2f)" % low)
	near_eq(p.wade(at(44).normalized()), p.wade(at(30).normalized()), .1, "基壇の上と石室の床は同じ高さ")
	for z in [0.0, 20.0, 34.0, 45.0, 60.0]:
		var air := p.open_air(at(z) + n.basis.y * 3); var l: Vector3 = n.basis.inverse() * (air[0].origin - n.position)
		check(Vector2(l.x, l.z).length() - air[1] > Planet.HALL + 11.5, "屋根の下には、雨も綿毛も降らない (中心から %.0f m に立つとき)" % z)
	var far := at(200) + n.basis.y * 3; check(p.open_air(far)[0].origin == far, "遺構を離れれば、雨は頭の上から降る")
	check(p.chunks.values().all(func(c): return c.things.all(func(t): return not p.ruin_near(t.pos(), Planet.HALL + 20))), "石室と基壇の上に、壊すと現れる木や岩はない")
	await stand(at(28)); await frames(3); check(g.heavens.shelter > .3 and g.lamp.visible, "中は暗く、手もとの灯りがともる")
	await stand(at(60)); await frames(3); check(g.heavens.shelter == 0, "外へ出れば、外の明るさ")

func casts() -> void:
	title = "一度の技"
	for s in g.magic.spells:
		await rouse("石番兵"); w.slam = 1e9; g.walker.facing = -n.basis.z; g.magic.current = s; g.magic.cast(); await secs(5)
		check(is_instance_valid(w) and w.dying < 0 and w.stage <= 1 and w.hp > 0, "%s を一度放っても、番人は立っている" % s.name)

	title = "黒い太陽の明るさ"; var lit := []
	for k in [1.0, 0.0]:
		Settings.flash = k; await rouse("石番兵"); w.slam = 1e9; g.walker.facing = -n.basis.z; g.magic.current = g.magic.spells.filter(func(s): return s.name == "暗黒太陽崩壊")[0]; g.magic.cast(); await secs(1.5)
		var disk: MeshInstance3D = p.find_children("*", "MeshInstance3D", true, false).filter(func(q): return q.material_override is ShaderMaterial and q.material_override.shader.resource_path.ends_with("disk.gdshader"))[0]
		var ball: MeshInstance3D = disk.get_parent().get_children().filter(func(q): return q is MeshInstance3D and q.material_override is ShaderMaterial and q.material_override.shader.resource_path.ends_with("pitch.gdshader"))[0]; var c := n.global_transform.affine_inverse() * ball.global_position; var r := ball.global_basis.get_scale().x * 1.14
		check(range(13).all(func(i): return c.y + r * sin(i * PI / 12) < Crypt.roof(Vector2(c.x, c.z).length() + r * cos(i * PI / 12))) and c.y - r > Crypt.FLOOR and c.z < 0 and r > 7 and c.distance_to(n.basis.inverse() * (w.pos - n.position) + Vector3(0, c.y, 0)) > r + .85 * w.big() - 1.5, "黒い太陽は番人の奥で、天井にも床にも触れない 半径 %.1f 場所 %s" % [r, c])
		check(disk.global_basis.get_scale().x < Planet.HALL * 2, "光の輪は、石室に収まる %.0f m" % disk.global_basis.get_scale().x); lit.append(disk.material_override.get_shader_parameter("fade")); await secs(5)
	Settings.flash = 1.0; check(lit[0] < .6 and lit[1] < lit[0] * .5, "石室では外より暗く、閃光を下げればさらに弱い %s" % [lit])

# 遅い技を続けて唱え、何発も宙にあるとき: 当たりは、どの技のものかで見分ける
func flying() -> void:
	title = "続けて唱える"
	await rouse("石番兵"); w.slam = 1e9; g.monsters._hit(w, 1e6, 7); eq(w.stage, 1, "7 回目の技で一段砕ける")
	w.act = ""; w.slam = 1e9; g.monsters._hit(w, 1e6, 7); eq(w.stage, 1, "同じ技の続きの当たりは通らない")
	g.monsters._hit(w, 1e6, 8); eq(w.stage, 2, "砕けたときに宙にあった次の技は、通る")
	for name in ["岩塊崩落", "暗黒太陽崩壊"]:   # 起きた番人に、2.5 秒ごとに唱え続ける。前の技が残っていれば、済むまで待つ
		await secs(10); await rouse("石番兵"); g.magic.current = g.magic.spells.filter(func(s): return s.name == name)[0]; var t := 0.0; var last := -9.0; var breaks := []; var landed := 0
		while w.dying < 0 and t < 40:
			g.walker.vel = Vector3.ZERO; g.walker.pos = p.position + at(20); g.walker.facing = (w.pos - at(20)).slide(n.basis.y).normalized(); g.walker.pitch = .12
			if t - last > 2.5: last = t; g.magic.cast()
			await frames(1); t += 1 / 60.0
			if w.stage > breaks.size(): breaks.append(snappedf(t, .1)); landed = w._felt.size()
		print("%s を続けて唱えて倒すまで %.1f 秒 %s" % [name, t, breaks]); eq(landed, 3, "%s は、一度の当たりで一段砕く %s" % [name, breaks]); check(t < (30 if name == "岩塊崩落" else 25), "%s を続けて唱えて倒すまで %.1f 秒 %s" % [name, t, breaks])
	await secs(10)   # 宙に残った技が済むまで

# 大技を放った直後に番人がいなくなっても (遠くへ離れる、次の番人が起きる)、床の光は残って薄れ、ゲームは落ちない
func vanish() -> void:
	title = "大技の直後に消える"
	for i in 6:
		await rouse("石番兵"); w._warn(g.walker.pos - p.position); var glow := w._sign; w._burst(); await frames(2)
		check(glow != null and is_instance_valid(glow), "床の光が薄れはじめる"); g.monsters.clear()
		await secs(.3); check(is_instance_valid(glow), "番人が消えても、床の光は薄れつづける")
		await secs(.7); check(not is_instance_valid(glow), "床の光は消え終わる")

func fight(k: String) -> void:
	title = "番人 " + k; await rouse(k); g.walker.pos = p.position + at(30); var n0 := 0; var seen := []; var warned := 0.0; var last := -9.0; var t := 0.0; var most := 0
	while is_instance_valid(w) and w.dying < 0 and t < 60:
		await frames(1); t += 1 / 60.0
		if not is_instance_valid(w): break
		if seen.is_empty() or seen[-1] != [w.stage, w.act]: seen.append([w.stage, w.act])
		if w.act == "warn": warned += 1 / 60.0; most = maxi(most, w._spots.size()); if warned < .1: check(w._sign != null and w._spots.size() >= 6, "大技の前に、床の裂け目が当たる所を知らせる")
		if not w.sealed() and t - last > .5: last = t; n0 += 1; g.monsters._hit(w, 1e6, n0); g.monsters._hit(w, 1e6, n0)   # 一度の技が何度当たっても、一段だけ
	seen.append([w.stage, ""])
	eq(seen.map(func(q): return q[0]).reduce(func(a, q): return a if a[-1] == q else a + [q], [0]), [0, 1, 2, 3], "殻は三段の順に砕ける")
	eq(w.moves, 2, "倒れるまでに、砕けるたび大技を見せる"); check(warned / 2 > 1.5, "前ぶれは避けられる長さ %.1f 秒" % (warned / 2))
	check(t > 6 and t < 20, "長引かない %.1f 秒" % t)
	await frames(1); check(g.monsters._back.size() == 1, "倒した番人を覚えている"); await secs(Ward.FALL + .5)
	check(not is_instance_valid(w) and n.get_child_count() > 0 and not n.get_children().any(func(c): return c is MultiMeshInstance3D and c.material_override and c.material_override.shader.resource_path.ends_with("ward.gdshader")), "崩れ落ちたあとに、殻のかけらを残さない")
	await rouse(k); for i in 2: g.monsters._hit(w, 1.0, i)
	eq(w.stage, 1, "弱い技でも、二度当てれば一段砕ける")
