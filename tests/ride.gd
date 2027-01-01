extends "res://tests/play.gd"
# 大きな鳥を呼ぶ: 一度呼べば、舞い降りて、そのまま背に乗せて飛び立つ。取りやめ、歩きながら、来られない所
var earth: Planet; var spot: Vector3

func run() -> void:
	await boot(); earth = planet("地球"); spot = meadow(earth, Planet.latlon(50, 60)); await land(earth, spot); g.fauna.wait = 1e9; off()
	await once(); await walking(); await cancel(); await waiting(); await shut(); await again(); await heritage()

func here_() -> Vector3: return g.walker.pos - earth.position
func bird_() -> Vector3: return g.bird.position - earth.position
func off() -> void: g.bird._go(Bird.Way.AWAY); g.mode = g.Mode.WALK
func quiet(at: Vector3) -> void: off(); await stand(at * earth.R); await until(func(): return earth.pending.is_empty() and earth.done.is_empty(), 20); await frames(3)

# 飛び立つまで見届ける: [背に移りはじめるまでの秒数, 鳥と人の目が、一コマにいちばん動いた距離]。人の目は、背に移る間だけ測る
func carried(sec := 12.0) -> Array:
	var n := 0; var hop := -1.0; var bird_far := 0.0; var eye_far := 0.0; var was := bird_(); var eye: Vector3 = g.cam.position - earth.position
	while g.mode != g.Mode.FLY and n < sec * 60:
		await frames(1); n += 1; bird_far = maxf(bird_far, bird_().distance_to(was)); was = bird_(); var now: Vector3 = g.cam.position - earth.position
		if g.mode == g.Mode.TWEEN:
			if hop < 0: hop = n / 60.0
			else: eye_far = maxf(eye_far, now.distance_to(eye))
		eye = now
	return [hop, bird_far, eye_far]

func once() -> void:
	var steep := Vector3.ZERO; var tall: Node3D = earth.wonders.filter(func(n): return n.get_meta("name") == "サガルマータ")[0]
	for i in 3000:
		var d := (spot + spot.cross(Vector3.UP).normalized().rotated(spot, i * 2.4) * sqrt(i) * .008).normalized(); if earth.height(d) > earth.sea + 5 and earth.normal_at(d).dot(d) < .8 and not earth.in_city(d, 100): steep = d; break
	check(steep != Vector3.ZERO, "急な斜面がある")
	for q in [["野", spot], ["急な斜面", steep], ["街の中", earth.cities[0].at(0, 0).origin.normalized()], ["海の上", ocean(earth)], ["雪の高峰", tall.position.normalized()]]:
		title = "一度呼ぶ " + q[0]; await quiet(q[1]); var me := here_(); var t0 := Time.get_ticks_usec(); await tap(KEY_V); print("%s: 呼ぶコマ %.1f ms" % [q[0], (Time.get_ticks_usec() - t0) / 1000.0])
		eq(g.bird.way, Bird.Way.COME, "空から来る"); check(g.bird.visible and bird_().distance_to(me) > 250, "遠くの空から現れる"); check(g.mode == g.Mode.WALK, "そのあいだも歩ける")
		var goal: Vector3 = g.bird._goal; check(earth.push_out(goal + goal.normalized() * 5, 5) == goal + goal.normalized() * 5, "家にも岩にも触れない所に降りる")
		if not q[0] in ["雪の高峰", "急な斜面"]: eq(g.bird.afloat, q[0] == "海の上", "足場があれば立ち、なければ羽ばたいて待つ")
		var ahead: Vector3 = goal + goal.normalized() * 25 + g.bird._face * 30; if q[0] == "街の中": check(earth.push_out(ahead, 4) == ahead, "飛び立つ先に、建物がない")
		var o := await carried(); await frames(2); check(g.mode == g.Mode.FLY and g.alt > 10, "ほかに何も押さずに、背に乗って飛び立つ %.0f m" % g.alt)
		check(o[0] > 2 and o[0] < 4.5, "待つのは短い %.1f 秒" % o[0]); check(o[1] < 8 and o[2] < .6, "鳥も人も、急に移らない (鳥 %.1f 目 %.2f m)" % [o[1], o[2]]); print("%s: 背に移りはじめるまで %.2f 秒" % [q[0], o[0]])
	title = "一度呼ぶ"; await land(earth, spot); await tap(KEY_V); var back := await carried(); check(g.mode == g.Mode.FLY and back[1] < 8, "降りたすぐ後も、一度で乗れる"); off()

func walking() -> void:
	for q in [["歩く", [KEY_W]], ["横へ走る", [KEY_D, KEY_SHIFT]], ["離れる向きに走る", [KEY_S, KEY_SHIFT]]]:
		title = "待つあいだに" + q[0]; await quiet(spot); var me := here_(); await tap(KEY_V); for k in q[1]: press(k, true)
		await secs(1.5); check(here_().distance_to(me) > 8, "いつもどおり動ける"); var o := await carried(); for k in q[1]: press(k, false)
		check(g.mode == g.Mode.FLY, "鳥が合わせて来て、乗せる"); check(o[0] < 4 and o[1] < 7, "%.1f 秒で乗せる (鳥の一コマ %.1f m)" % [o[0] + 1.5, o[1]])
	title = "待つあいだに技と回避"; await quiet(spot); await tap(KEY_V); await tap(KEY_E); check(g.walker.dodging > 0, "回避できる"); var casts: int = g.magic.casts; await tap(KEY_Q); check(await until(func(): return g.magic.casts > casts, 3), "技を使える"); await carried(); check(g.mode == g.Mode.FLY, "そのあと乗せる"); await until(func(): return not Crash.rush, 20)

func cancel() -> void:
	for at: float in [.3, 1.5, 2.8, 3.4]:
		title = "取りやめ %.1f 秒" % at; await quiet(spot); await tap(KEY_V); await until(func(): return g.bird._t >= at, 5); var was := bird_(); await frames(1); var pace := bird_().distance_to(was); was = bird_(); await tap(KEY_V)
		eq(g.bird.way, Bird.Way.LEAVE, "もう一度押すと、帰る"); check(said("鳥を帰した"), "知らせる"); var jump := 0.0; var low := INF; was = bird_()
		for i in 300: await frames(1); jump = maxf(jump, bird_().distance_to(was)); was = bird_(); low = minf(low, was.length() - earth.R - earth.ground(was.normalized()))
		check(jump < maxf(pace * 1.35, 3.0), "いた所から、そのまま飛び去る (一コマ %.1f m、前は %.1f m)" % [jump, pace]); check(low > 2, "地面に入らない %.1f m" % low); check(g.mode == g.Mode.WALK and was.distance_to(here_()) > 60, "乗せずに、離れていく")
	title = "取りやめのあと"; await tap(KEY_V); var o := await carried(); check(g.mode == g.Mode.FLY and o[1] < 7, "また呼べば、いる所から戻って乗せる (一コマ %.1f m)" % o[1]); off()

# 着いて、呼ばれていない鳥 (いつもの形)
func waiting() -> void:
	title = "待っている鳥"; await quiet(spot); var side := g.walker.facing.slide(spot).normalized(); var at := (here_() + side * 11).normalized(); g.bird.settle(earth, at * (earth.R + earth.deck(at, here_().length() + 3)), side); await secs(1)
	check(g.mode == g.Mode.WALK, "呼ばなければ、乗せない"); eq(g.prompt(), "[F] 鳥の背に乗る", "近くで待つ鳥の案内"); var d := Resume.pack(g); check(d.walk and Resume.return_to(g, d) and g.mode == g.Mode.WALK, "鳥が待っている時の控えから続けられる")
	await tap(KEY_V); check(await until(func(): return g.mode == g.Mode.FLY, 5), "一度押せば乗れる"); off()
	g.bird.settle(earth, at * (earth.R + earth.deck(at, here_().length() + 3)), side); await stand((spot * earth.R + spot.cross(Vector3.UP).normalized() * 320).normalized() * earth.R); await frames(3)
	eq(g.bird.way, Bird.Way.LEAVE, "離れると、飛び去る"); check(await until(func(): return not g.bird.visible, 25), "遠くの空へ消える")

# 空の見えない所: 呼べない。呼んだあとに入ったら、外で待ち、出れば迎えに来る
func shut() -> void:
	var hall: Node3D = earth.ruins[0]; var places := [["石室", hall.position + hall.basis.z * 45, hall.position]]
	for c in earth.caves: var deep: Array = range(c.path.size()).filter(func(k): return c.gloom(c.node.transform * c._at(k)) > .9); if deep: places.append(["洞窟", c.mouth + c.out * 25, c.node.transform * c._at(deep[0])])
	check(places.size() > 1, "洞窟がある")
	var eave := _eave(); check(not eave.is_empty(), "張り出しがある"); if eave: places.append(["張り出しの下"] + eave)
	for q in places:
		title = q[0]; off(); var inside: Vector3 = q[2]; var hold_in := func() -> void: g.walker.pos = earth.position + inside; g.walker.vel = Vector3.ZERO; g.walker.rise = 0; await frames(1)
		await quiet(q[1].normalized()); await hold_in.call(); check(not Bird.open(earth, here_()), "空が見えない"); await tap(KEY_V); eq(g.bird.way, Bird.Way.AWAY, "中では呼べない"); check(said("空の開けた所"), "わけを知らせる")
		await quiet(q[1].normalized()); check(Bird.open(earth, here_()), "外は開けている"); await tap(KEY_V); eq(g.bird.way, Bird.Way.COME, "外では来る"); await secs(1.5); var rode := false
		for i in 60 * 5: await hold_in.call(); rode = rode or g.mode != g.Mode.WALK
		check(not rode and g.bird.way == Bird.Way.WAIT, "中へ入った人は乗せず、外で待つ"); check(said("外で待っている"), "知らせる")
		await stand(q[1]); await carried(); check(g.mode == g.Mode.FLY, "出てくると、迎えに来て乗せる")

# 張り出しの [外, 下] の、人の立つ所
func _eave() -> Array:
	for n in earth.wonders:
		var side: Vector3 = n.basis.x.normalized(); var up: Vector3 = n.position.normalized()
		for i in 300:
			var d: Vector3 = (n.position + side.rotated(up, i * 2.4) * sqrt(i) * 3).normalized(); var low := earth.open_ground(d); if earth.ground(d) - low < 12 or low < earth.sea + 2 or absf(earth.ground(d, earth.R + low + 3) - low) > .1: continue
			for k in 12: var o := (d * earth.R + side.rotated(up, k * TAU / 12) * 40).normalized(); if absf(earth.ground(o) - earth.open_ground(o)) < .1 and Bird.open(earth, o * (earth.R + earth.ground(o))): return [o * earth.R, d * (earth.R + low)]
	return []

func again() -> void:
	title = "もう一度呼ぶ"; await quiet(spot); await tap(KEY_V); await secs(3); g.bird.leave(here_()); await secs(4); await tap(KEY_V); eq(g.bird.way, Bird.Way.COME, "飛び去る鳥が来る"); var o := await carried(); check(g.mode == g.Mode.FLY and o[1] < 7, "消えずに、いる所から飛んで来る (一コマ %.1f m)" % o[1])
	title = "飛び去る鳥を、遠い土地で呼ぶ"; await land(earth, spot); await secs(1); eq(g.bird.way, Bird.Way.LEAVE, "飛び去る途中"); await stand(earth.cities[0].at(0, 0).origin); await secs(1); await tap(KEY_V); var low := INF; var far := bird_().distance_to(here_())
	while g.bird.way == Bird.Way.COME: low = minf(low, (bird_() - here_()).dot(here_().normalized())); await frames(1)
	check(far < 700 and low > 1, "地面の下を通らず、近くの空から来る (始め %.0f m、いちばん低くて人より %.0f m 上)" % [far, low]); var late := await carried(); check(late[0] >= 0 and g.mode == g.Mode.FLY, "乗せる")

# 遺産の面は、近づいてから読む (world/footing.gd)。読む前に呼んでも、読み終えた時と同じ所へ、見えている面の上に降りる
func heritage() -> void:
	for who in ["ウルル", "グランドキャニオン", "ロス・グラシアレス", "富士山"]:
		var n: MeshInstance3D = earth.wonders.filter(func(q): return q.get_meta("name") == who)[0]; var up := n.position.normalized(); var side := n.basis.x.normalized(); var tri := _seen(n)
		var beside := up; var k := 1; while _top(n, tri, beside) > earth.R + earth.open_ground(beside) - 1: beside = (n.position + side * k * 4).normalized(); k += 1
		for q in [["上", up], ["すぐそば", (beside * earth.R + side * 4).normalized()]]:
			title = "%sの%sで呼ぶ" % [who, q[0]]; await quiet(q[1]); check((_top(n, tri, here_().normalized()) > earth.R + earth.open_ground(here_().normalized()) - 1) == (q[0] == "上"), "遺産の%sに立つ" % q[0])
			var want := Bird.perch(earth, here_(), g.walker.facing); earth.rocks.rocks.map(func(r): r.drop(); r.let_go()); check(earth.rocks.rocks.all(func(r): return r._mesh == null and r._tri == null), "まだ読んでいない")
			g.call_bird(); eq(g.bird.way, Bird.Way.COME, "呼べる"); var goal: Vector3 = g.bird._goal; check(goal == want[0] and g.bird.afloat == want[1], "読み終えた時と同じ所を選ぶ")
			var foot := goal.length() - maxf(_top(n, tri, goal.normalized()), earth.R + earth.open_ground(goal.normalized())); check(foot > -.1 and (g.bird.afloat or foot < .1), "見えている面の上に降りる (%.2f m、%s)" % [foot, "宙" if g.bird.afloat else "足場"])
			var low := INF
			while g.bird.way == Bird.Way.COME: await frames(1); low = minf(low, bird_().length() - maxf(_top(n, tri, bird_().normalized()), earth.R + earth.open_ground(bird_().normalized())))
			check(low > 2, "来る途中も、面に入らない (%.1f m)" % low); var o := await carried(); check(g.mode == g.Mode.FLY and o[1] < 8, "そのまま乗せて飛び立つ (一コマ %.1f m)" % o[1])
			print("%s: 足もと %.2f m %s、途中の低さ %.1f m" % [title, foot, "宙" if want[1] else "足場", low]); off()

# 見えている面。立つ面の仕組みとは別に、葉と水を除いたメッシュから直に作る (tests/underfoot.gd と同じ)
func _seen(n: MeshInstance3D) -> TriangleMesh:
	var am := ArrayMesh.new()
	for i in n.mesh.get_surface_count(): if not Footing.hollow(n.mesh.surface_get_material(i)): am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, n.mesh.surface_get_arrays(i))
	return am.generate_triangle_mesh()
func _top(n: MeshInstance3D, tri: TriangleMesh, dir: Vector3) -> float:
	var inv := n.transform.affine_inverse(); var hit := tri.intersect_ray(inv * (dir * (earth.R + 900)), inv.basis * -dir); return (n.transform * (hit.position as Vector3)).length() if hit else 0.0
