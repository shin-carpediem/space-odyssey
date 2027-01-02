extends "res://tests/magic.gd"
# 光の矢の大群: 形、生まれる所、届く所、街と遺産、威力、後始末。見た目の良し悪しは tests/shot/volley.gd で見る
func run() -> void:
	await boot(); m = g.magic; earth = planet("地球"); spot = meadow(earth, Planet.latlon(50, 60)); await land(earth, spot); form(); g.fauna.wait = 1e9; g.monsters.wait = 1e9
	await flock(); await body(); await falls(); await snake(); await ground(); await aloft()

func form() -> void:
	title = "形"; var a := Volley.dart().surface_get_arrays(0); var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var wide := func(y: float) -> float: return Array(v).filter(func(q): return absf(q.y) > y - .001).map(func(q): return Vector2(q.x, q.z).length()).max()
	check(wide.call(.5) < .001, "両端がとがる"); check(wide.call(0) > wide.call(.3) and wide.call(.3) > wide.call(.4) and wide.call(0) * 2 > .3 and wide.call(0) * 2 < .6, "まん中がふくらんだ楕円 %.2f" % (wide.call(0) * 2))
	var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]; var out := 0.0
	for i in range(0, ix.size(), 3): out += (v[ix[i + 2]] - v[ix[i]]).cross(v[ix[i + 1]] - v[ix[i]]).dot(v[ix[i]] + v[ix[i + 1]] + v[ix[i + 2]])
	check(out > 0, "面は外を向く")
	check(Volley.steps().size() == 12 and Volley.steps().all(func(q): return g.prewarm._done.has(q[0]) or g.prewarm._side.any(func(r): return r[0] == q[0])), "初めて放つ前に、描き方を支度する"); var mine := Monsters.sculpt("懸層岩"); eq(Prewarm.form(Volley._scrap(Volley.FLESH)), Prewarm.form(mine.find_children("*", "MeshInstance3D", true, false)[0].mesh), "割れ目の光の支度は、敵の体と同じ並び"); mine.free()
	var bits := func(x: int) -> int: return x & (Mesh.ARRAY_FORMAT_INDEX - 1)   # 番号の有無は、描き方に関わらない
	var ready := [Volley.WOOD, Volley.STONE, Volley.BARK].map(func(q): return bits.call(Volley._scrap(q).surface_get_format(0))); var odd := {}
	for f in earth.things_near(spot * earth.R, 400):
		var q: Mesh = f.mesh()
		for i in q.get_surface_count():
			if (q.surface_get_material(i) as ShaderMaterial).shader.resource_path.ends_with("surface.gdshader") and not bits.call(q.surface_get_format(i)) in ready: odd["%x" % q.surface_get_format(i)] = true
	check(odd.is_empty(), "折れて飛ぶ木や岩と同じ並びも支度する %s" % [odd.keys()])

func flock() -> void:
	title = "群れ"; var f := await foe("懸層岩", 110); f.held = 1e9; await secs(Monsters.EMERGE + .3); await cast("光矢奔流"); var hide: MeshInstance3D = f.find_children("*", "MeshInstance3D", true, false)[0]; check(hide.material_overlay != null, "締めの光は、敵の体に重ねて描く"); var s: Arcana.Stage = get_nodes_in_group("spell").back()
	var n: MultiMeshInstance3D = s.get_children().filter(func(q): return q is MultiMeshInstance3D and q.material_override.shader.resource_path.ends_with("volley.gdshader"))[0]
	check(n.multimesh.instance_count == Volley.MANY and Volley.MANY >= 100 and Volley.MANY <= 400, "百本を超え、一回で描く"); check(s.find_children("*", "Light3D", true, false).is_empty(), "一本ごとの明かりは無い")
	var dark: MeshInstance3D = s.get_children().filter(func(q): return q is MeshInstance3D and q.material_override and q.material_override.shader.resource_path.ends_with("dusk.gdshader"))[0]; await secs(.6); near_eq(dark.material_override.get_shader_parameter("dark"), Volley.DUSK, .01, "放つ間は、まわりが暗く落ちる"); await secs((Volley.SPAN + 1.6) / Fx.PACE); check(not dark.visible, "すぐに戻る"); near_eq(g.heavens.env.ssao_intensity, Heavens.NOOK, .01, "隅の陰も戻る")
	var rows := Volley.plan(m.arcana, s, false, Volley._foe(s, g), 15); var cam := g.cam.global_transform.affine_inverse(); var left := 0; var right := 0; var over := 0; var mid := 0; var back := 0; var deep := 0; var hits := 0
	for q in rows:
		var from: Vector3 = cam * s.to_global(q[2]); var to := s.to_global(q[3])
		if from.z > 0: back += 1
		if absf(from.x) < -from.z * .45 and absf(from.y) < -from.z * .45: mid += 1
		if absf(from.x) < -from.z: over += 1
		elif from.x < 0: left += 1
		else: right += 1
		if (cam * to).z < from.z - 20: deep += 1
		if q[7] and to.distance_to(f.global_position) < f.big() * f.tall * 1.3: hits += 1
	check(left > 90 and right > 90 and over > 25 and over <= Volley.MANY * .3, "両わきが厚く、頭の上は三割まで %d %d %d" % [left, right, over]); eq(back, 0, "背後には並ばない"); eq(mid, 0, "照準のまわりには生まれない"); eq(deep, rows.size(), "どれも手前から奥へ"); check(hits > 100, "敵の体に散って当たる %d" % hits)
	check(rows.filter(func(q): return q[0] < .25).size() <= 6 and rows.filter(func(q): return q[0] > .4 and q[0] < .9).size() > 35, "まず数本、すぐに大群"); check(rows.slice(-Volley.LAST).map(func(q): return q[5]).min() > rows.slice(0, -Volley.LAST).map(func(q): return q[5]).max(), "締めは大きめ")
	await until(func(): return get_nodes_in_group("spell").is_empty(), 12); check(not is_instance_valid(n), "終われば、何も残らない"); check(hide.material_overlay == null, "体の光も外れる")

func body() -> void:
	title = "当たり"; var f := await foe("懸層岩", 110); f.held = 1e9; var low := []; var hp: float = f.hp; await cast("光矢奔流")
	for i in 240:
		await process_frame
		if f.hp < hp: low.append(i); hp = f.hp
	eq(low.size(), Volley.WAVES + Volley.CLOSE.size(), "数回の波にまとめて当たる"); check(low[-1] - low[0] > 90, "当たり続ける %s" % [low]); await until(func(): return get_nodes_in_group("spell").is_empty(), 12)
	f = await foe("懸層岩", 110); f.hp = 1; await cast("光矢奔流"); check(await until(func(): return g.monsters.list.is_empty(), 4), "倒せる"); check(await until(func(): return get_nodes_in_group("spell").is_empty(), 12), "途中で敵が消えても、終わりまで進む"); Engine.time_scale = 1

# 本当の体力で満タンなら、大群では倒れず、締めで倒れる。締めの光が体を走るのを見せるため
func falls() -> void:
	for k: String in ["懸層岩", "泥甲獣", "巨神"]:
		title = "満タンの" + k; var f := await foe(k, 200 if k == "巨神" else 110); f.held = 1e9; f.slam = 1e9; f.rise = 0; await secs(.5); f.hp = f.row[5]; await look(f.heart()); await cast("光矢奔流"); var s: Arcana.Stage = get_nodes_in_group("spell").back()
		var close := (Volley.SPAN + Volley.TAIL + Volley.GAP * (Volley.LAST - 1) + Volley.fly_time(s) * Volley.DASH) / Fx.PACE; var t := 0.0; var left := 1.0
		while is_instance_valid(f) and f.dying < 0 and t < 8: left = f.hp / f.row[5]; await process_frame; t += 1 / 60.0
		check(left > .3 and left < .9, "大群のあとも、まだ立っている (残り %.2f)" % left); check(t >= close and t < close + 1, "締めで倒れる (%.2f 秒、締めは %.2f 秒)" % [t, close]); Engine.time_scale = 1; await until(func(): return get_nodes_in_group("spell").is_empty(), 12)

# 鉱脈蛇は弧を描いて流れつづける。矢は、届いた時にも体のある所へ当たる (弧の下の、何もない所ではなく)
func snake() -> void:
	for at: float in [.15, .6]:
		title = "鉱脈蛇 %.2f" % at; var f: Lode = await foe("鉱脈蛇", 170); f.slam = 1e9; check(await until(func(): return f.state == Lode.OUT and f._s > f._len * at, 40), "弧を描いている"); f.hp = 1e6; await look(f.heart()); await cast("光矢奔流"); var s: Arcana.Stage = get_nodes_in_group("spell").back(); check(Volley._foe(s, g) == f, "蛇を狙う"); check(f.find_children("*", "MeshInstance3D", true, false).all(func(n): return n.material_overlay == null), "割れ目の光は重ねない")
		var rows := Volley.plan(m.arcana, s, false, f, 15).filter(func(q): return q[7]).map(func(q): return [q[0] + q[1], s.transform * (q[3] as Vector3)]); check(rows.size() > 100, "体に散って当たる %d" % rows.size()); var age := 0.0; var off := 0; var all := rows.size()
		while not rows.is_empty() and age < 6:
			await process_frame; age += Fx.PACE / 60
			for q in rows.filter(func(r): return r[0] <= age): if not range(Lode.N).any(func(i): return f._at(f._s - i * Lode.PITCH * f.big()).distance_to(q[1]) < f.big() * 1.1): off += 1
			rows = rows.filter(func(r): return r[0] > age)
		check(off <= all * .05, "届いた時、体のある所に当たる (外れ %d / %d)" % [off, all]); await until(func(): return get_nodes_in_group("spell").is_empty(), 12)

func ground() -> void:
	title = "地面"; g.monsters.clear(); earth.scars.wrecks.erase(earth._crater_key()); var me := here(); var to := (me + g.walker.facing * 110).normalized(); await look(to * (earth.R + earth.ground(to))); await cast("光矢奔流"); await secs(4)
	var a: Array = earth.scars.wrecks.get(earth._crater_key(), []); check(not a.is_empty() and a[-1].size() > 5 and int(a[-1][5]) % 16 == Scars.Mark.PECKS, "くぼみの群れが残る"); check(earth.scars.trenches.get(earth._crater_key(), []).is_empty() and earth.craters.is_empty(), "溝も穴も残らない")
	var back: Variant = JSON.parse_string(JSON.stringify(a)); earth.scars.wrecks[earth._crater_key()] = back; earth._tell_wrecks(); check(earth.mat.get_shader_parameter("wreck_m")[-1] == int(a[-1][5]), "書いて読んでも同じ"); await until(func(): return get_nodes_in_group("spell").is_empty(), 12)

func aloft() -> void:
	title = "鳥の背"; await boarded(); await fly_at(earth, spot, 160); var f := g.monsters.spawn(earth, "懸層岩", (spot * earth.R + g.bird.basis.z * -200).normalized() * earth.R, g.bird.basis.z); f.hp = 1e6; f.held = 1e9; g.bird.basis = Basis.looking_at((f.heart() + earth.position - g.bird.position).normalized(), spot); await frames(20)
	await cast("光矢奔流"); check(await until(func(): return f.hp < 1e6, 5), "鳥の背からも当たる"); await secs(6)
