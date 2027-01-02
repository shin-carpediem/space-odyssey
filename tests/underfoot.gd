extends "res://tests/play.gd"
# 自然遺産の立つ面は、近づいてから読み、離れたら手放す (world/footing.gd の tick)。どんな着き方をしても、足場のない瞬間がない
var p: Planet

func run() -> void:
	await boot(); p = planet("地球"); var only := OS.get_environment("ONLY")   # 手元では、一つずつ分けて並べて動かせる
	for q: Callable in [near_only, dive, resumed, trodden, struck, shared]: if only == "" or q.get_method() == only: await q.call()

func wonder(who: String) -> MeshInstance3D: return p.wonders.filter(func(q): return q.get_meta("name") == who)[0]
func rock(n: MeshInstance3D) -> Footing.Rock: return p.rocks.rocks.filter(func(q): return q.node == n)[0]
func empty(n: MeshInstance3D) -> bool: var q := rock(n); return q._mesh == null and q._tri == null and q._faces.is_empty() and q._parts.is_empty()

# 見えている面。立つ面の仕組みとは別に、葉と水を除いたメッシュから直に作る (tests/climb.gd と同じ)
func seen_mesh(n: MeshInstance3D) -> TriangleMesh:
	var am := ArrayMesh.new()
	for i in n.mesh.get_surface_count():
		if not n.mesh.surface_get_material(i).shader.resource_path.get_file() in ["leaf.gdshader", "pool.gdshader"]: am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, n.mesh.surface_get_arrays(i))
	return am.generate_triangle_mesh()
# dir 方向の、いちばん上の見えている面の高さ (星の中心から)。なければ 0
func top(n: MeshInstance3D, tri: TriangleMesh, dir: Vector3) -> float:
	var inv := n.transform.affine_inverse(); var hit := tri.intersect_ray(inv * (dir * (p.R + 900)), inv.basis * -dir)
	return (n.transform * (hit.position as Vector3)).length() if hit else 0.0

# n から遠い空へ移って、面が手放されるまで待つ
func away(n: MeshInstance3D) -> void:
	await fly_at(p, -n.position.normalized(), 900); check(await until(func(): OS.delay_msec(5); return empty(n), 60), "離れたら、面を手放す")   # 裏の糸が読み終えるまでは手放さない。画面なしではコマが速く進むので、実際の時間も待つ

func near_only() -> void:
	title = "近い分だけ"; await boot(false, false); p = planet("地球"); await until(func(): return p.rocks.rocks.all(func(q): return q._job < 0 and (not q.held or q._mesh == q.node.mesh)), 20)
	var eye: Vector3 = g.cam.position - p.position; var have := p.rocks.rocks.filter(func(q): return q._mesh != null)
	check(have.size() > 0 and have.size() < 9, "東京では、近くの遺産の面だけを持つ (%d / %d)" % [have.size(), p.rocks.rocks.size()])
	check(p.rocks.rocks.all(func(q): return q.mid.distance_to(eye) - q.wide >= Footing.SOON or q._mesh == q.node.mesh), "近い遺産は、どれも読んである")
	await boarded()

# 鳥で、遺産の上へまっすぐ速く降りる。遠くから飛んできても、すぐ上に突然出ても、岩に入らない
func dive() -> void:
	for who in ["サガルマータ", "ロス・グラシアレス", "グランドキャニオン", "富士山"]:
		var n := wonder(who); var tri := seen_mesh(n); var up := n.position.normalized(); var roof := maxf(top(n, tri, up), p.R + p.ground(up)); var goal := up * roof
		for far in [Footing.SOON + 1500, 0.0]:
			title = "%sへ %.0f m 先から急降下" % [who, far]; await away(n)
			g.bird.position = p.position + up.rotated(n.basis.x.normalized(), far / p.R) * (roof + (500.0 if far else 60.0)); g.bird.vel = Vector3.ZERO
			var least := INF; var fast := 0.0; var ready := INF; press(KEY_W, true); press(KEY_SHIFT, true)
			for i in 1500:
				var here: Vector3 = g.bird.position - p.position; var over := here.normalized(); var left := here.slide(up).length()   # 近くまでは低く飛び、そこから頂へまっすぐ落ちる
				var way := (goal - here).normalized() if left < 500 else (goal - here).slide(over).normalized()
				g.bird.basis = Basis.looking_at(way, n.basis.x.normalized() if absf(way.dot(over)) > .9 else over); g.bird.speed = Bird.FASTEST; g.bird.vel = way * Bird.FASTEST
				var was := Time.get_ticks_msec(); await frames(1)
				if ready == INF: OS.delay_msec(maxi(0, 17 - Time.get_ticks_msec() + was))   # 画面なしでは一コマが数 ms で過ぎ、鳥だけが速く進む。裏の糸が読む時間を、実際の一コマと同じだけ与える
				var at: Vector3 = g.bird.position - p.position; var high := at.length() - top(n, tri, at.normalized()); least = minf(least, high); fast = maxf(fast, g.bird.speed)
				if ready == INF and rock(n)._mesh == n.mesh: ready = at.distance_to(goal)
				if at.distance_to(goal) < 15: break
			for i in 60: await frames(1); var at: Vector3 = g.bird.position - p.position; least = minf(least, at.length() - top(n, tri, at.normalized()))
			press(KEY_W, false); press(KEY_SHIFT, false); print("%s: 速さ %.0f、面を持ったのは %.0f m 手前、いちばん近くて %.1f m" % [title, fast, ready, least])
			check(fast > 300 and least < 15 and least > 2, "面の上で止まる (%.1f m、速さ %.0f)" % [least, fast])
			if far: check(ready > 1000 and ready < INF, "着く前に、読み終えている (%.0f m 手前)" % ready)

# 遺産の上で終えた控えを開く。その最初のコマから、面の上に立つ
func resumed() -> void:
	for who in ["ナミブ砂海", "ロス・グラシアレス", "グランドキャニオン"]:
		title = "%sの上で開く" % who; var n := wonder(who); var up := n.position.normalized(); await fly_at(p, up, 25); await tap(KEY_F)
		if not await until(func(): return g.mode == g.Mode.WALK, 6): check(false, "降りられる"); continue
		await secs(1); var d: Dictionary = JSON.parse_string(JSON.stringify(Resume.pack(g))); var was: Vector3 = g.walker.pos - p.position
		await boot(false, false); p = planet("地球"); n = wonder(who); var tri := seen_mesh(n); p.rocks.rocks.map(func(q): q.drop(); q.let_go()); check(empty(n), "まだ読んでいない")
		check(Resume.return_to(g, d), "控えから置ける"); var worst := 0.0; var jump := 0.0
		for i in 90: var at: Vector3 = g.walker.pos - p.position; worst = maxf(worst, top(n, tri, at.normalized()) - at.length()); jump = maxf(jump, at.distance_to(was)); await frames(1)
		check(worst < .1 and jump < .6, "はじめのコマから、面の上に立ちつづける (沈み %.2f m、ずれ %.2f m)" % [worst, jump]); await boarded()

# 遠くの遺産を技で壊す。読んでいなくても欠け、あとで着いたら、欠けた形の上に立つ
func struck() -> void:
	title = "遠くの遺産を壊す"; var n := wonder("グランドキャニオン"); var whole := n.mesh; var up := (n.position + n.basis.x * 45).normalized(); await away(n)
	var before := top(n, seen_mesh(n), up); p.grand.strike(up * before, 50)
	check(await until(func(): OS.delay_msec(5); p.grand.settle(true); return n.mesh != whole, 60), "遠くても欠ける"); await frames(5); check(empty(n), "欠けただけでは、読まない")
	var tri := seen_mesh(n); check(before - top(n, tri, up) > 5, "当たった所がへこんでいる (%.1f m)" % (before - top(n, tri, up)))
	check(absf(p.rocks.under(up) - top(n, tri, up)) < .05, "読む前に尋ねても、欠けた形で答える"); await away(n)
	await fly_at(p, up, 200); var w := Walker.new(); w.place(p.position + up * (top(n, tri, up) + 30), n.basis.x.normalized()); w.grounded = false; var deep := 0.0
	for i in 400: w.step(p, Vector2.ZERO, Vector2.ZERO, false, 1 / 60.0); var at: Vector3 = w.pos - p.position; deep = maxf(deep, top(n, tri, at.normalized()) - at.length())
	check(w.grounded and deep < .1 and (w.pos - p.position).distance_to(up * before) > 3, "落ちた人は、へこみの底に立つ (沈み %.2f m)" % deep)

# 人が遠くにいて面を手放していても、モンスターは遺産の上を沈まずに歩き、野の敵は岩へ踏み込まない
func trodden() -> void:
	for who in ["グランドキャニオン", "ロス・グラシアレス"]:
		title = "%sを歩くモンスター" % who; var n := wonder(who); var tri := seen_mesh(n); var up := n.position.normalized(); await away(n); g.set_process(false)
		var f := Monsters.Foe.new("懸層岩", n.position, n.basis.z.normalized()); f.ward = "試し"; p.add_child(f); var deep := 0.0; var went := 0.0; var was := f.pos; var on := 0
		for i in 600:
			f.tick(p, up * p.R + n.basis.x.normalized() * 300, .05); var h := top(n, tri, f.pos.normalized()); deep = maxf(deep, h - f.pos.length()); on += int(h > p.R + p.height(f.pos.normalized()) + 1); went += was.distance_to(f.pos) if i else 0.0; was = f.pos
		check(went > 20 and on > 100 and deep < .1, "面の上を歩く (%.0f m、岩の上に %d コマ、沈み %.2f m)" % [went, on, deep]); f.free(); g.set_process(true)
	title = "岩へ向かう野の敵"; var n := wonder("サガルマータ"); var tri := seen_mesh(n); await away(n); g.set_process(false); var into := 0
	var f := Monsters.Foe.new("懸層岩", n.position + n.basis.x.normalized() * (n.mesh.get_aabb().size.x * .5 + 60), -n.basis.x.normalized()); p.add_child(f); f.pos = f.pos.normalized() * (p.R + p.height(f.pos.normalized())); check(empty(n), "まだ読んでいない")
	for i in 900: f.tick(p, n.position, .05); var d: Vector3 = f.pos.normalized(); into += int(top(n, tri, d) > p.R + p.height(d) + 1.5)
	eq(into, 0, "岩の中へ入らない"); f.free(); g.set_process(true)

# 同じ形を分け合う岩は、一つでも近ければ、みな持つ。みな離れれば、みな手放し、戻れば同じ答え
func shared() -> void:
	title = "分け合う形"; var m := BoxMesh.new(); m.size = Vector3(40, 60, 40); m.material = Themes.mat(Color.GRAY, 0, 0, .9, 4); var ups: Array[Vector3] = [Vector3.UP, Vector3.DOWN]
	var ns := ups.map(func(u: Vector3): var n := MeshInstance3D.new(); n.mesh = m; n.position = u * p.R; n.basis = Fx.toward(u); n.set_meta("name", ""); root.add_child(n); return n)
	var f := Footing.new(ns, p.R); var busy := func(q: Footing.Rock) -> bool: return q._job >= 0 or q.held and q._mesh != m
	var wait := func(eye: Vector3) -> void:   # 裏の読み込みは、遅い機械では長くかかるので、終わるまで待つ
		var t := Time.get_ticks_msec(); var i := 0
		while i < 200 or f.rocks.any(busy) and Time.get_ticks_msec() - t < 20000: f.tick(eye); OS.delay_msec(1); i += 1
		check(not f.rocks.any(busy), "20 秒までに、読み込みが終わる")
	check(f.rocks.all(func(q): return q._mesh == null and q._job < 0), "作った時には、読まない"); wait.call(ups[1] * (p.R + 100))
	check(f.rocks.all(func(q): return q._mesh == m and not q._faces.is_empty()), "一つに近づけば、みな持つ"); var want := f.under(ups[1]); check(absf(want - p.R - 30) < .1, "面の高さ")
	wait.call(ups[1] * (p.R + Footing.SOON + 400)); check(f.rocks.all(func(q): return q.held), "境目で、読んだり手放したりをくり返さない")
	wait.call(Vector3.RIGHT * p.R * 3); check(f.rocks.all(func(q): return q._mesh == null and q._faces.is_empty()), "みな離れれば、みな手放す")
	f.tick(ups[1] * (p.R + 100)); f.tick(Vector3.RIGHT * p.R * 3); wait.call(Vector3.RIGHT * p.R * 3 + Vector3.UP * 150); check(f.rocks.all(func(q): return q._mesh == null and q._job < 0), "読んでいる途中で離れても、残さない")
	eq(f.under(ups[1]), want, "手放したあとに尋ねても、同じ答え"); f.drop(); for n in ns: n.free()
