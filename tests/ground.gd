extends "res://tests/play.gd"
# 大技を続けて放っても、見えている地面と足の立つ高さが、どのコマでも食い違わず、一度に跳ばないこと
var earth: Planet

func run() -> void:
	await boot()
	earth = planet("地球"); var spot := meadow(earth, Planet.latlon(50, 60))
	await land(earth, spot); g.fauna.wait = 1e9
	await until(func(): return earth.pending.is_empty() and earth.done.is_empty() and earth.things_near(spot * earth.R, 200).size() > 5, 60)
	for how in [[1.0, false], [6.0, false], [6.0, true]]:   # 1コマ 1/60 秒と、混んだ機械の 1/10 秒。歩いてと、生き物に乗って
		var slow: float = how[0]; title = "技の跡 (1コマ %.3f 秒%s)" % [slow / 60, "、騎乗" if how[1] else ""]
		Engine.time_scale = slow
		await stand(spot * earth.R); await look((spot + spot.cross(Vector3.UP).normalized() * .3).normalized() * earth.R)
		if how[1]:
			var up := (g.walker.pos - earth.position).normalized(); var kind: Species = Species.of(earth.body.habitat()).filter(func(q): return q.move == "walk")[0]
			var pet := Creature.new(kind, up * (earth.R + earth.height(up)), up.cross(Vector3.UP).normalized(), 1.0); earth.add_child(pet); g._mount(pet); await frames(5)
		await watch(["巨星隕墜", "巨星隕墜", "暗黒太陽崩壊"], 13.0 / slow * 60, slow)
		check(earth.scars.craters["1:2"].size() >= 2, "地面がえぐれている %d" % earth.scars.craters["1:2"].size())
		await watch(["万象再生"], 12.0 / slow * 60, slow)
		check(earth.scars.craters["1:2"].is_empty() and absf(earth.dip(spot)) < .001, "再生で元の高さに戻る")
	Engine.time_scale = 1

# 技を続けて放ち、1コマずつ、見える地面・足もと・まわりのものを比べる
func watch(names: Array, n: float, slow: float) -> void:
	var up: Vector3 = (g.walker.pos - earth.position).normalized(); var side := up.cross(Vector3.UP).normalized()
	var foe := g.monsters.spawn(earth, Monsters.KINDS.keys()[0], (up * earth.R - side * 30).normalized() * (earth.R + earth.height((up * earth.R - side * 30).normalized())), side)
	var door: MeshInstance3D = earth.doors[0]; var home := door.transform
	var dd := (up * earth.R + side * 20).normalized(); door.transform = Transform3D(Basis(dd.cross(side).cross(dd).normalized(), dd, dd.cross(side).cross(dd).normalized().cross(dd)), dd * (earth.R + earth.height(dd)))
	var trees := earth.things_near(up * earth.R, 260).filter(func(f): return not g.progress.scars.has(f.id)).slice(0, 12)
	var last := {}; var worst := {}; var gap := 0.0; var off := {}; var longest := 0
	for i in int(n):
		if i % int(40.0 / slow + 1) == 0 and not names.is_empty():
			g.magic.current = g.magic.spells.filter(func(s): return s.name == names[0])[0]; names.pop_front(); await tap(KEY_Q)
		g.walker.vel = Vector3.ZERO
		foe.hp = 1e9
		var t0 := Time.get_ticks_usec(); await process_frame; longest = maxi(longest, Time.get_ticks_usec() - t0)
		gap = maxf(gap, mismatch())
		var now := {"足もと": g.walker.pos - earth.position, "敵": foe.pos, "船": g.ship.position - earth.position, "扉": door.position}
		for j in trees.size(): now["木%d" % j] = trees[j].pos()
		for k in now:
			if last.has(k): worst[k] = maxf(worst.get(k, 0.0), absf(now[k].length() - last[k].length()))
			off[k] = maxf(off.get(k, 0.0), absf(now[k].length() - earth.R - earth.ground(now[k].normalized())))
		last = now
	print("    食い違い %.3f m  浮き沈み %s  1コマの動き %s  最長 %.1f ms" % [gap, off.keys().map(func(k): return "%s %.2f" % [k, off[k]]), worst.keys().map(func(k): return "%s %.2f" % [k, worst[k]]), longest / 1000.0])
	check(gap < .05, "見える地面と、立つ高さが同じ (最大 %.2f m)" % gap)
	check(worst.values().max() < 2.5, "足もともまわりのものも、一コマで跳ばない %s" % [worst])
	check(off.values().max() < 2.5, "木も扉も船も、地面に付いている %s" % [off])
	door.transform = home; g.monsters.clear()

# 見えている地形の頂点の高さと height() の差のうち、足もとから 1500 m 以内で最大のもの。頂点は描くときに dent.gdshaderinc が動かすので、渡した値から同じ式で求める
var _seen := {}
func mismatch() -> float:
	var me := g.walker.pos - earth.position; var most := 0.0
	var n = earth.mat.get_shader_parameter("dent_n"); var at = earth.mat.get_shader_parameter("dent"); var deep = earth.mat.get_shader_parameter("dent_d")
	for c in earth.chunks.values():
		if not c.mi.visible or c.center.distance_to(me) > 1500: continue
		var id: int = c.mi.get_instance_id()
		if not _seen.has(id):
			var v: PackedVector3Array = c.mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]; _seen[id] = [v[5 * Planet.W + 5], v[13 * Planet.W + 13], v[21 * Planet.W + 8]]
		for v in _seen[id]:
			var d: Vector3 = v.normalized(); var h: float = v.length() - earth.R
			for i in (n if n else 0):
				var q: float = d.distance_to(Vector3(at[i].x, at[i].y, at[i].z)) * earth.R / at[i].w
				if q < 1.7: h += deep[i] * (.24 * exp(-pow((q - 1.08) / .22, 2)) - maxf(0, 1 - q * q))
			most = maxf(most, absf(h - earth.height(d)))
	return most
