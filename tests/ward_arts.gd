extends "res://tests/calm.gd"
# 新しい形の番人に共通の決まり (life/ward_arts.gd): 攻撃の選び方、床に出す形と当たる所、大技の後の止まり、模様の拍。体は試しの物で、4つの攻撃は形を一つずつ使う
class Trial extends WardArts:
	var went: Array = []
	func chip() -> Color: return Color.GRAY
	func arts() -> Array[Dictionary]:
		var go := func(_m: Array) -> void: went.append([art, since])
		return [{"warn": 1.5, "tell": ["scrape", 3.0], "rest": 1.0, "go": go, "aim": func(a: Vector3, _b: Vector3, d: Vector3, _far: float) -> Array: return [WardArts.bar(a, d, 30, 2, .6)]},
			{"warn": 1.5, "tell": ["rime", 1.1], "rest": 1.0, "go": go, "aim": func(a: Vector3, _b: Vector3, d: Vector3, _far: float) -> Array: return [WardArts.fan(a, d, 24, .6)]},
			{"warn": 1.5, "tell": ["creak", 4.0], "rest": 1.0, "go": go, "aim": func(a: Vector3, _b: Vector3, _d: Vector3, far: float) -> Array: return [WardArts.ring(a, far + 2, far - 2)]},
			{"warn": 4.0, "tell": ["scrape", 3.0], "rest": WardArts.REST, "go": go, "aim": func(_a: Vector3, b: Vector3, _d: Vector3, _far: float) -> Array: return [WardArts.disc(b, 3, .5, .6), WardArts.safe([Vector3(b.x + 6, b.z, 3)] as Array[Vector3], 1.0)]}]

func run() -> void:
	choice(); forms(); rhythm(); await field(); await fight()

func choice() -> void:
	title = "攻撃の選び方"; var rng := RandomNumberGenerator.new(); rng.seed = 3; var past: Array[int] = []; var great := -99.0; var gap := 1e9; var seen := {}
	for i in 4000:
		var t := i * 5.0; var a := WardArts.choose(4, past, t > WardArts.FIRST and t - great > WardArts.AGAIN, false, rng.randf()); past.append(a); seen[a] = true
		if a == 3: gap = minf(gap, t - great); great = t
	check(seen.size() == 4, "4つとも出る"); check(gap > WardArts.AGAIN, "大技の間は %.0f 秒あく" % gap); check(past.find(3) * 5.0 > WardArts.FIRST, "初めの20秒は、大技を出さない")
	check(range(2, past.size()).all(func(i: int) -> bool: return past[i] != past[i - 1] or past[i] != past[i - 2]), "同じ攻撃を続けて3回は出さない")
	eq(WardArts.choose(4, [0, 0] as Array[int], false, true, 0), 3, "殻が砕けた直後は、いつでも大技"); eq(WardArts.choose(4, [] as Array[int], false, false, 1.0), 2, "抽選の端でも、表からはみ出さない")

func forms() -> void:
	title = "床の形"; var o := Vector3(1, 0, 2); var x := Vector3.RIGHT
	for q: Array in [["扇", WardArts.fan(o, x, 10, .5, 1.0, .2), [[5, 0, .7], [9.9, 0, 1.19], [5, 2, .2 + sqrt(29) / 10], [5, -2, .2 + sqrt(29) / 10], [5, 3.5, INF], [-5, 0, INF], [10.1, 0, INF]]],
		["筋", WardArts.bar(o, x, 10, 1, 2.0), [[5, .9, 1.0], [5, -.9, 1.0], [5, 1.1, INF], [-.1, 0, INF], [10.1, 0, INF]]], ["丸", WardArts.disc(o, 3, .5), [[0, 0, .5], [2, 2, .5], [3, 1, INF]]],
		["輪", WardArts.ring(o, 6, 4), [[5, 0, 0.0], [0, -5, 0.0], [3, 0, INF], [7, 0, INF]]], ["安全な丸", WardArts.safe([Vector3(5, 5, 2), Vector3(-5, 0, 1)] as Array[Vector3]), [[0, 0, 0.0], [5 - 1, 5 - 2, INF], [-5 - 1, .5 - 2, INF], [5 - 1, 8 - 2, 0.0]]]]:
		for c: Array in q[2]:
			var t := WardArts.touch(q[1], o + Vector3(c[0], 0, c[1])); check(t == c[2] or absf(t - c[2]) < .01, "%s の (%.1f, %.1f) に当たるのは %s 秒後 (%s)" % [q[0], c[0], c[1], c[2], t])
		check(WardArts.sheet([q[1]]).get_surface_count() == 1, q[0] + " を床に描ける")

func rhythm() -> void:
	title = "模様の拍"; var n := 12; var full := 0; var was := 0.0; var swap := 0; var up := false
	for i in 600:
		var b := WardArts.beat(i / 60.0, "rest", 0, n); var on := b[1] - b[0]
		if on > .98 and was <= .98: full += 1
		if (on > was) != up: up = not up; swap += 1
		was = on
	eq(full, 5, "10秒で5回、決まった拍でめぐる"); check(swap <= 11, "点いて消えるのは、1秒に3回まで")
	eq(WardArts.beat(.7, "warn", .3, n).slice(0, 2), [0.0, 1.0] as Array[float], "前ぶれの間は、全部が点いたまま"); var last := 0.0; var steps := {}
	for i in 101: var b := WardArts.beat(i * .31, "gather", i / 100.0, n); check(b[1] >= last, "溜めの間は増えるだけ"); last = b[1]; steps[b[1]] = true
	eq(steps.size(), n, "溜めでは一つずつ増える"); eq(last, 1.0, "そろうと来る"); var end := WardArts.beat(3, "fall", .5, n); check(end[0] > 1 - 1.5 / n and end[2] > 1, "倒れる時は、最後の一つだけが残る"); eq(WardArts.beat(3, "fall", 1, n)[2], 0.0, "そして消える")

func fight() -> void:
	title = "戦い"; var n: Node3D = earth.ruins[0]; var at := func(z: float, x := 0.0) -> Vector3: return n.position + n.basis.z * z + n.basis.x * x
	g.monsters._back.clear(); await stand(at.call(20.0)); g.monsters.clear(); var w := Trial.new(g, earth, n, "石番兵", "%d:%d:0" % [earth.sys_id, earth.body.index]); g.monsters.planet = earth; earth.add_child(w); g.monsters.list.append(w); w.asleep = false; w.slam = 1e9
	await until(func() -> bool: return w._up == 1, 5)
	for i in 3:   # 形の中に立てば突き飛ばされ、わきへ出れば当たらない
		for out in [false, true]:
			await stand(at.call(20.0)); w._past.assign([(i + 1) % 3, (i + 1) % 3]); seed(1)
			for tries in 99: w._warn(here()); if w.art == i: break
			check(w.art == i and w._sign != null and w.wind >= 1.5, "%d 番目の前ぶれが床に出る" % i); if out: await stand(at.call(24.0, 17.0))
			check(not w.sealed(), "前ぶれの間も、技は通る"); await until(func() -> bool: return w.act == "open", 3); await until(func() -> bool: return w.act == "", 4)
			eq(w._wound, not out, "%d 番目は、%s" % [i, "形の外なら当たらない" if out else "形の中なら当たる"]); await frames(1); check(w._sign == null, "終われば、床の形は消える"); w.slam = 1e9
	await stand(at.call(20.0)); w._warn(here()); w.slam = 1e9; g.monsters._hit(w, 1e6, 1); eq(w.stage, 1, "前ぶれの間に殻を砕ける"); check(w._sign == null and w.sealed(), "砕けると、前ぶれは消える"); Engine.time_scale = 1
	check(await until(func() -> bool: return w.act == "warn", 4) and w.art == 3 and w.wind >= 4, "砕けた直後は、溜めの長い大技")
	await until(func() -> bool: return w.act == "open", 6); var t := 0.0
	while w.act == "open" and t < 9: await frames(1); t += 1 / 60.0
	check(t - WardArts.span(w.marks) >= 3 and t - WardArts.span(w.marks) <= 4.1, "大技の後は %.1f 秒止まる" % (t - WardArts.span(w.marks))); check(w._mats.all(func(m: ShaderMaterial) -> bool: return m.get_shader_parameter("lit") is Vector2), "拍が体の材質へ届く")
	w.slam = 1e9; w._die(); await secs(1); eq(w.mode(), "fall", "倒れる"); await secs(Ward.FALL + .5); Engine.time_scale = 1; check(not is_instance_valid(w), "消える")
