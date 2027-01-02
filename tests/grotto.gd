extends "res://tests/base.gd"
# 氷河の奥の、水晶の別世界 (world/grotto.gd)。入口から大空洞まで歩いて行き帰りでき、どこからも外へ抜けず、外の景色は前のまま
# 壁へぶつかる検査は、208 通り歩くので長い。grotto_wall_a と grotto_wall_b に半分ずつ分けてある
const STEP := 1 / 60.0
var p: Planet; var n: MeshInstance3D; var c: Cave; var tri: TriangleMesh; var way := Curve3D.new()
func run() -> void: _made(); _shape(); _walk(); _still(); _answer(); _gone()
func _made() -> void:
	p = Planet.new(); root.add_child(p); p.setup(Galaxy.earth(), 1); p.position = Vector3.ZERO; n = p.wonders.filter(func(q): return q.get_meta("name") == Grotto.WHERE)[0]; c = p.caves.filter(func(q): return q.node == n)[0]
	tri = n.mesh.generate_triangle_mesh(); for v in c.path.slice(0, -1): way.add_point(Vector3(v.x, v.y, v.z))
func _gone() -> void: p.rocks.drop(); p.free()

func _at(l: Vector3) -> Vector3: return n.transform * l
func _dir(v: Vector3) -> Vector3: return (n.basis * v).normalized()
# l の真下の床。節の座標
func _under(l: Vector3) -> Vector3: var h := tri.intersect_ray(l, Vector3.DOWN); return h.position if not h.is_empty() else Vector3(l.x, -999, l.z)

func _shape() -> void:
	title = "形"; var spots: Dictionary = n.mesh.get_meta("spots"); var gate: float = spots.gate; var long: float = spots.long
	check(long / 7 > 40 and long / 7 < 90, "奥の端まで、歩き続けて %.0f 秒" % (long / 7)); var leaks := 0; var low := INF; var tight := INF; var mud := -INF; var rng := RandomNumberGenerator.new(); rng.seed = 2
	for i in 120:
		var l := way.sample_baked(way.get_baked_length() * (i + .5) / 120); var foot := _under(l); low = minf(low, foot.y); var up := tri.intersect_ray(foot + Vector3.UP * .05, Vector3.UP); tight = minf(tight, (up.position as Vector3).y - foot.y if not up.is_empty() else 99.0)
		mud = maxf(mud, (n.transform.affine_inverse() * (_at(foot).normalized() * (p.R + p.natural_height(_at(foot).normalized())))).y - foot.y)
		if i < 12: continue   # 入口のそばは、外へ開いている
		for k in 160:   # どの向きを見ても、こちらを向いた面がある。黒い抜けがない
			var d := Vector3(rng.randfn(), rng.randfn(), rng.randfn()).normalized(); var h := tri.intersect_ray(l, d)
			if h.is_empty() or (h.normal as Vector3).dot(d) > 0: leaks += 1
	check(leaks == 0, "壁に、抜けも裏返しもない (%d)" % leaks); check(tight > Footing.HEAD + .8, "どこでも頭がつかえない (%.1f m)" % tight); check(mud < -.05, "掘った地面が、床の上に出ない (%.2f m)" % mud)
	check((_at(Vector3(0, low - 4.5, 0)).length() - p.R) > p.sea, "いちばん低い所も、海より上")
	check(gate > 200 and n.mesh.get_surface_count() == 4, "面の並び")
	var gems: Array = n.get_children().filter(func(o): return o is Grotto.Glitter)[0]._all; var seen := 0
	for s in range(0, int(Grotto.Glitter.PEEK) + 1, 4): for side in [-1.0, 0.0, 1.0]: for g: Array in gems: seen += int(tri.intersect_segment(way.sample_baked(s) + Vector3(0, 1.7, side), g[1]).is_empty())
	check(gems.size() > 300 and seen == 0, "群れを描き始める所より手前からは、どの結晶も壁に隠れて見えない (%d)" % seen)

# from から道に沿って、to まで歩く。[着いたか, 秒, 外に出たか, いちばん大きく落ちた高さ]
func _follow(w: Walker, from: float, to: float, run := false) -> Array:
	var s := from; var out := 0; var fall := 0.0; var long := way.get_baked_length(); var sec := 0.0; var last := w.pos.length()
	for f in 60 * 120:
		var goal := _at(way.sample_baked(clampf(s, 0, long))); var gap := (goal - w.pos).slide(w.pos.normalized())
		while gap.length() < 2.5 and s != to: s = move_toward(s, to, .5); goal = _at(way.sample_baked(clampf(s, 0, long))); gap = (goal - w.pos).slide(w.pos.normalized())
		if s == to and gap.length() < 1.5: return [true, sec, out, fall]
		w.facing = gap.normalized(); w.step(p, Vector2.ZERO, Vector2(0, 1), run, STEP); sec += STEP; fall = maxf(fall, last - w.pos.length()); last = w.pos.length()
		if s > 14 and s < long - 1 and c.into(w.pos + w.pos.normalized()) < 0: out += 1
	return [false, sec, out, fall]
func _stand(s: float) -> Walker: var w := Walker.new(); w.place(_at(_under(way.sample_baked(s))), n.basis.x); return w
func _walk() -> void:
	title = "道"; var long := way.get_baked_length()
	for run: bool in [false, true]:
		var w := _stand(1.0); var to := _follow(w, 1, long, run); var back := _follow(w, long, 1, run)
		check(to[0] and back[0], "入口から奥まで行き、帰れる (%.0f 秒と %.0f 秒)" % [to[1], back[1]]); check(to[2] + back[2] == 0, "途中で、中にいるかどうかが切れない (%d)" % (to[2] + back[2])); check(maxf(to[3], back[3]) < .6, "足もとが抜けない (%.2f m)" % maxf(to[3], back[3]))
	var o := _stand(1.0); o.facing = -c.out; for f in 60: o.step(p, Vector2.ZERO, Vector2(0, -1), false, STEP)
	check(c.into(o.pos + o.pos.normalized()) < 0 and p.gloom_at(o.pos) == 0, "入口から外の野へ出られる")

# どの向きへ走っても、突き飛ばされても、氷の外や地面の下へ出ない。half: 26 か所のうち、偶数番目 (0) か奇数番目 (1) か
func _walls(half: int) -> void:
	title = "壁"; var long := way.get_baked_length(); var lost := 0; var sunk := 0; var tries := 0
	for i in range(half, 26, 2):
		var s := lerpf(20, long - 3, i / 25.0)
		for k in 8:
			var w := _stand(s); w.facing = w.facing.rotated(w.pos.normalized(), k * TAU / 8 + i); tries += 1
			for f in 200:
				if f % 50 == 20: w.vel = w.facing * 42   # 攻めに突き飛ばされた速さ
				w.step(p, Vector2.ZERO, Vector2(0, 1), true, STEP)
			var l := n.transform.affine_inverse() * w.pos; if c.into(w.pos + w.pos.normalized()) < 0 and c.out.dot(w.pos - c.mouth) < 0 and not p.sealed(w.pos): lost += 1; print("外へ: ", l, " 道 ", s, " 向き ", k)
			if l.y < -17.6: sunk += 1
	check(tries == 104 and lost == 0 and sunk == 0, "%d 通りぶつかっても、外へ抜けない (外 %d、下 %d)" % [tries, lost, sunk])

func _blast() -> void:
	title = "技"; var long := way.get_baked_length(); var before := n.mesh; var high := func(at: Vector3) -> float: return _under(at).y
	var spots := []; for q: float in [40.0, 160.0, long - 30]: spots.append(way.sample_baked(q))
	var was := spots.map(high); for at: Vector3 in spots: for k in 4: p.grand.strike(_at(at), 30)
	for i in 6000: if not p.grand._busy.is_empty(): OS.delay_msec(2); await process_frame
	check(n.mesh != before, "中の技で、壁に浅い跡が残る"); tri = n.mesh.generate_triangle_mesh(); var low := range(3).map(func(i): return was[i] - high.call(spots[i])).max() as float; check(low < 1.0, "床は抜けない (%.2f m 掘れた)" % low)
	var gone := 0; for at: Vector3 in spots: for k in 200: var d := Vector3(sin(k * 2.4), cos(k * 1.7), cos(k * 2.4)).normalized(); var h := tri.intersect_ray(at, d); if h.is_empty() or (h.normal as Vector3).dot(d) > 0: gone += 1
	check(gone == 0, "壁は抜けない (%d)" % gone); var w := _stand(long); check(_follow(w, long, 1)[0], "技のあとも、入口まで帰れる")

# 天井のくぼみの先では、岩から出る面と入る面が、ほとんど重なる。その真下の岩を、床のない空と間違えない
func _notch() -> void:
	title = "くぼみの先"; var holes := 0; var seen := 0; var spots: Array[Vector3] = [Vector3(26.01, -.982, .468)]; var rng := RandomNumberGenerator.new(); rng.seed = 5
	for i in 6000: spots.append(way.sample_baked(rng.randf_range(16, way.get_baked_length())) + Vector3(rng.randf_range(-7, 7), rng.randf_range(-2, 2), rng.randf_range(-7, 7)))
	for l in spots: var at := _at(l); seen += 1; holes += int(p.crags(at).under(at.normalized(), at.length()) < 0)
	check(holes == 0, "%d か所の真下に、必ず岩がある (ない所 %d)" % [seen, holes])

# 外の地面は、氷に隠れる所しか掘っていない
func _still() -> void:
	title = "外の地面"; var bare := 0; var dug := 0; var pit: Cave.Pit = p.pits.filter(func(q): return q.dir.is_equal_approx(n.position.normalized()))[0]
	for i in 1600:
		var q := Vector2.from_angle(i * 2.4) * sqrt(i / 1600.0) * 90; var d := _at(Vector3(q.x, 0, q.y)).normalized(); var h := p.natural_height(d); var was := p._plain_height(d) - p._gully(d)
		if was - h < .01: continue
		dug += 1; var ice := tri.intersect_ray(Vector3(q.x, 90, q.y), Vector3.DOWN); if ice.is_empty() or (n.transform * (ice.position as Vector3)).length() < p.R + was + .3: bare += 1
	check(dug > 300 and bare == 0 and pit.deep(n.position.normalized().rotated(n.basis.x, .03), p.R + 40) == 0, "掘った所は、どこも氷の下 (%d のうち、出ている %d)" % [dug, bare])

# 水晶に触れるか技を当てると鳴り、光が大空洞まで走ってから、一度だけ和音が返る
func _answer() -> void:
	title = "応え"; var heard := []; p.rang.connect(func(what: String, at: Vector3, _force: float, pitch: float) -> void: heard.append([what, at, pitch])); var q: Grotto.Glitter = n.get_children().filter(func(o): return o is Grotto.Glitter)[0]
	var i := q._all.find_custom(func(g: Array) -> bool: return g[4] > 150 and g[4] < 180 and g[0].distance_to(way.sample_baked(way.get_closest_offset(g[0]))) < 4); var foot: Vector3 = q._all[i][0]; var tip: Vector3 = q._all[i][1]
	for k in 6: q._feel(tip + Vector3.UP * .8)
	check(heard.any(func(h): return h[0] == "chime" and h[1].distance_to(_at(foot)) < 4), "触れると鳴る"); var once := heard.size()
	for k in 12: q._feel(tip + Vector3.UP * .8)
	eq(heard.size(), once, "触れたままでは、鳴り続けない"); var sec := 0.0
	while q.answered == 0 and sec < 10: q._flow(STEP); sec += STEP
	near_eq(sec, (q.spots.gate - q._all[i][4]) / 48 + .3, .4, "光が届いてから応える (%.1f 秒)" % sec); eq(heard.filter(func(h): return h[0] == "chorus").size(), 1, "和音は一度")
	for k in 60 * 10: q._flow(STEP)
	check(q.waves.is_empty() and q.answered == 1, "光は消える"); heard.clear(); p.grand.strike(_at(q.spots.heart + Vector3(-15, 2, -8)), 20); check(not q.waves.is_empty() or q._hush > 0, "技でも応える")
	title = "遠くの描き方"; n.mesh = Grotto.mesh(); q._new = true; q._process(0); check(q.bare and n.get_surface_override_material(2) == n.mesh.surface_get_material(0) and n.get_surface_override_material(3) == n.mesh.surface_get_material(0), "支度が済むまで、中の面は外の氷と同じ描き方")
	q._grow(); check(not q.bare and n.get_surface_override_material(2) == null and n.get_surface_override_material(3) == null, "近づけば、ほんものになる")
	q._new = true; q._process(0); n.mesh = n.mesh.duplicate(); q._process(0); check(not q.bare and n.get_surface_override_material(2) == null, "欠けたら、すぐほんものになる")
	check(q._all.all(func(g: Array) -> bool: var semi: int = Grotto.Glitter.NOTES.filter(func(o): return g[2] >= o[0])[0][1]; return semi % 12 in [0, 2, 5, 7, 10]), "どの結晶も、曲に合う五音で鳴る")
