extends "res://tests/magic.gd"
# 技の威力: 当たり切った時の合計を、歩きから実際に放って比べる。黒い太陽がいちばん強く、隕石は連携も乗り、山の巨体を無傷から一度で倒せるのは黒い太陽だけのこと
const FAR := {"懸層岩": 110.0, "巨神": 200.0, "山嶽": 600.0}
var total := {}
func run() -> void:
	await boot(); m = g.magic; earth = planet("地球"); spot = meadow(earth, Planet.latlon(50, 60)); await land(earth, spot); g.fauna.wait = 1e9
	for k: String in FAR: await most(k)
	await meteor(); await sun(); await whole()

func quiet() -> void:
	await until(func(): return get_nodes_in_group("spell").is_empty() and get_nodes_in_group("meteor").is_empty() and m.haven._queue.is_empty(), 15); Engine.time_scale = 1
# 平らに戻した草原の、far m 先に一体
func put(k: String, far: float) -> Monsters.Foe:
	g.monsters.clear(); earth.fill(spot * earth.R, 5000); await until(earth.still, 5); await stand(spot * earth.R); g.walker.facing = spot.cross(Vector3.UP).normalized()
	var d := (here() + g.walker.facing * far).normalized(); var f := g.monsters.spawn(earth, k, d * (earth.R + earth.ground(d)), -g.walker.facing); f.rise = 0; f.slam = 1e9; f.held = 1e9; m.chain = 0; m._chain_t = 0; m._last = null
	await secs(.5); await look(f.heart()); return f

func most(k: String) -> void:
	title = k; total.clear()
	for s in m.spells:
		if s.name == "万象再生": continue
		var f := await put(k, 400.0 if s.name == "巨星隕墜" else FAR[k]); f.hp = 1e6; await cast(s.name); await quiet(); await secs(.5); total[s.name] = 1e6 - f.hp
	var sun: float = total["暗黒太陽崩壊"]; var rest := total.keys().filter(func(n): return n != "暗黒太陽崩壊").map(func(n): return total[n])
	print("合計 %s %s" % [k, total]); check(rest.min() > 500, "どの技も当たる"); check(sun > rest.max() * 1.2, "黒い太陽は、二番目の技より2割以上強い %.0f / %.0f" % [sun, rest.max()])

func meteor() -> void:
	title = "隕石"; near_eq(total["巨星隕墜"], 1500, 1, "一度の威力"); var f := await put("懸層岩", 400); f.hp = 1e6; f.poise = -1e9
	m._last = m.spells[1]; m._chain_t = 9; m.chain = 1; await cast("巨星隕墜"); eq(m.chain, 2, "連携"); await quiet(); near_eq(1e6 - f.hp, 1500 * 1.3, 1, "連携の上乗せが掛かる")
	var w := Ward.new(g, earth, earth.ruins[0], "石番兵", "試し"); g.monsters.clear(); g.monsters.planet = earth; earth.add_child(w); g.monsters.list.append(w); w.pos = here() + g.walker.facing * 400
	m._impact(Force.new(earth), w.pos, 300, 1, 7001); eq(w.stage, 1, "番人の殻も、一度で一段砕く"); m._impact(Force.new(earth), w.pos, 300, 1, 7001); eq(w.stage, 1, "同じ一度では、二段めは砕けない"); g.monsters.clear(); Engine.time_scale = 1

func sun() -> void:
	title = "黒い太陽"; await put("懸層岩", 110); await cast("暗黒太陽崩壊"); var s: Arcana.Stage = get_nodes_in_group("spell").back(); var far := s.dist; var big := 0.0
	var ball: MeshInstance3D = s.get_children().filter(func(n): return n is MeshInstance3D and n.material_override is ShaderMaterial and n.material_override.shader.resource_path.ends_with("pitch.gdshader"))[0]
	while is_instance_valid(ball): big = maxf(big, ball.global_basis.x.length()); await process_frame
	near_eq(big / (far * .3), .75, .03, "玉は、前の 7〜8 割の大きさ"); await quiet()

func whole() -> void:
	title = "山の巨体"; var mo := g.monsters
	var gone := func(f: Monsters.Foe) -> bool: return not is_instance_valid(f) or f.dying >= 0
	var n := "次元断裂"; var f := await put(Monsters.VAST, 600); var full: float = f.row[5]; f.hp = full; await cast(n); await quiet(); await secs(.5); check(not gone.call(f), n + ": 無傷からの一度では倒れない"); near_eq(f.hp, full * Monsters.LEFT, 1, "一割残る"); check(f.worn == 3, "倒れる寸前の姿になる")
	await cast(n); check(await until(func(): return gone.call(f), 8), "次の一度で倒れる"); await quiet()
	f = await put(Monsters.VAST, 600); f.hp = full; await cast("暗黒太陽崩壊"); check(await until(func(): return gone.call(f), 8), "黒い太陽だけは、無傷からでも一度で倒す"); await quiet()
	var q := await put(Monsters.VAST, 600); var life: float = q.row[5]
	for i in 3: mo._hit(q, life, 501)
	check(q.dying < 0, "同じ一度の、遅れて届く当たりでも倒れない"); mo._hit(q, 10, 502); var left := q.hp; mo._hit(q, life, 501); check(q.hp == left and q.dying < 0, "ほかの技で一割を切ったあとも、増えも減りもしない"); mo._hit(q, life, 502); check(q.dying >= 0, "続けて放った別の技は、別に数える")
	q = await put(Monsters.VAST, 600); mo._hit(q, 1, 503); mo._hit(q, life, 504); check(q.dying >= 0, "少しでも減っていれば、一度で倒れる"); await secs(1); Engine.time_scale = 1
	q = await put("巨神", 200); mo._hit(q, q.row[5], 505); check(q.dying >= 0, "ほかの巨体は、いままでどおり一度で倒れる"); Engine.time_scale = 1
