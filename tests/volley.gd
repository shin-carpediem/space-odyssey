extends "res://tests/magic.gd"
# 光の矢の大群: 形、生まれる所、届く所、街と遺産、威力、後始末。見た目の良し悪しは tests/shot/volley.gd で見る
func run() -> void:
	await boot(); m = g.magic; earth = planet("地球"); spot = meadow(earth, Planet.latlon(50, 60)); form(); await land(earth, spot); g.fauna.wait = 1e9; g.monsters.wait = 1e9
	await flock(); await body(); await ground(); await aloft()

func form() -> void:
	title = "形"; var a := Volley.dart().surface_get_arrays(0); var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var wide := func(y: float) -> float: return Array(v).filter(func(q): return absf(q.y - y) < .02).map(func(q): return Vector2(q.x, q.z).length()).max()
	check(wide.call(-.5) < .001 and wide.call(.5) < .001, "両端がとがる"); check(wide.call(0) > wide.call(.3) and wide.call(.3) > wide.call(.4) and wide.call(0) * 2 > .3 and wide.call(0) * 2 < .6, "まん中がふくらんだ楕円 %.2f" % (wide.call(0) * 2))

func darts() -> MultiMeshInstance3D: return get_nodes_in_group("spell").back().get_children().filter(func(n): return n is MultiMeshInstance3D and n.material_override.shader.resource_path.ends_with("volley.gdshader"))[0]

func flock() -> void:
	title = "群れ"; var f := await foe("懸層岩", 110); f.held = 1e9; await cast("月矢連天"); var s: Arcana.Stage = get_nodes_in_group("spell").back(); var n := darts(); var mm := n.multimesh
	check(mm.instance_count >= 100 and mm.instance_count <= 200, "百本を超える %d" % mm.instance_count); check(s.find_children("*", "Light3D", true, false).is_empty(), "一本ごとの明かりは無い")
	var cam := g.cam.global_transform.affine_inverse(); var left := 0; var right := 0; var over := 0; var mid := 0; var back := 0; var near := 0; var hits := 0; var times := []
	for i in mm.instance_count:
		var xf := mm.get_instance_transform(i); var c := mm.get_instance_custom_data(i); var from := cam * (n.global_transform * xf.origin); var to := n.global_transform * (xf.origin + xf.basis.x); times.append(c.r)
		if from.z > 0: back += 1
		if absf(from.x) < -from.z * .45 and absf(from.y) < -from.z * .45: mid += 1
		if from.y > absf(from.x): over += 1
		elif from.x < 0: left += 1
		else: right += 1
		if (cam * to).z < from.z - 20: near += 1
		if c.a > 0 and to.distance_to(f.global_position) < f.big() * f.tall * 1.3: hits += 1
	check(left > 25 and right > 25 and over > 25, "左・右・頭の上のどこからも生まれる %d %d %d" % [left, right, over]); eq(back, 0, "背後には並ばない"); eq(mid, 0, "照準のまわりには生まれない"); eq(near, mm.instance_count, "どれも手前から奥へ"); check(hits > 100, "敵の体に散って当たる %d" % hits)
	var early := times.filter(func(q): return q < .25).size(); check(early <= 6 and times.filter(func(q): return q > .4 and q < .9).size() > 35, "まず数本、すぐに大群"); check(range(mm.instance_count - Volley.LAST, mm.instance_count).map(func(i): return mm.get_instance_transform(i).basis.z.length()).min() > mm.get_instance_transform(20).basis.z.length() * 1.2, "締めは大きめ")
	await until(func(): return get_nodes_in_group("spell").is_empty(), 12); check(not is_instance_valid(n), "終われば、何も残らない")

func body() -> void:
	title = "当たり"; var f := await foe("懸層岩", 110); f.held = 1e9; var low := []; var hp: float = f.hp; await cast("月矢連天")
	for i in 240:
		await process_frame
		if f.hp < hp: low.append(i); hp = f.hp
	eq(low.size(), Volley.WAVES, "数回の波にまとめて当たる"); check(low[-1] - low[0] > 90, "当たり続ける %s" % [low]); await until(func(): return get_nodes_in_group("spell").is_empty(), 12)
	f = await foe("懸層岩", 110); f.hp = 1; await cast("月矢連天"); await until(func(): return not is_instance_valid(f) or f.dying >= 0, 4); await secs(5); check(get_nodes_in_group("spell").is_empty(), "途中で倒れても、止まらない"); Engine.time_scale = 1

func ground() -> void:
	title = "地面"; g.monsters.clear(); earth.scars.wrecks.erase(earth._crater_key()); var me := here(); var to := (me + g.walker.facing * 110).normalized(); await look(to * (earth.R + earth.ground(to))); await cast("月矢連天"); await secs(4)
	var a: Array = earth.scars.wrecks.get(earth._crater_key(), []); check(not a.is_empty() and a[-1].size() > 5 and int(a[-1][5]) % 16 == Scars.Mark.PECKS, "くぼみの群れが残る"); check(earth.scars.trenches.get(earth._crater_key(), []).is_empty() and earth.craters.is_empty(), "溝も穴も残らない")
	var back: Variant = JSON.parse_string(JSON.stringify(a)); earth.scars.wrecks[earth._crater_key()] = back; earth._tell_wrecks(); check(earth.mat.get_shader_parameter("wreck_m")[-1] == int(a[-1][5]), "書いて読んでも同じ"); await until(func(): return get_nodes_in_group("spell").is_empty(), 12)

func aloft() -> void:
	title = "鳥の背"; await boarded(); await fly_at(earth, spot, 160); var f := g.monsters.spawn(earth, "懸層岩", (spot * earth.R + g.bird.basis.z * -200).normalized() * earth.R, g.bird.basis.z); f.hp = 1e6; f.held = 1e9; g.bird.basis = Basis.looking_at((f.heart() + earth.position - g.bird.position).normalized(), spot); await frames(20)
	await cast("月矢連天"); check(await until(func(): return not is_instance_valid(f) or f.hp < 1e6, 5), "鳥の背からも当たる"); await secs(6)
