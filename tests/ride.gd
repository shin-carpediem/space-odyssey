extends "res://tests/play.gd"
# 大きな鳥を呼ぶ: その場ですぐ背の上にいて、どこにもめり込まない。空の見えない所では呼べない。街の中は ride_town.gd、降りる時は ride_down.gd
var earth: Planet; var spot: Vector3

func run() -> void: await ready_(); await once(); await cliffs(); await shut()

func ready_() -> void: await boot(); earth = planet("地球"); spot = meadow(earth, Planet.latlon(50, 60)); await land(earth, spot); g.fauna.wait = 1e9; off(); g._eased = false; check(await until(func(): return g._eased, 15), "始まりの支度は済む"); await early()

# 始まりの支度のあいだに呼ぶと、済むまで待ってから乗る。待っている間も歩ける
func early() -> void:
	title = "始まってすぐ呼ぶ"; g._eased = false; g._calm = -60; await tap(KEY_V); check(g.mode == g.Mode.WALK and g._hold > 0 and g.hud.msgs.any(func(m): return m[0] == g.CALLING), "まだ乗らず、呼んでいると伝える")
	check(await until(func(): return g.mode == g.Mode.FLY, 3) and g.hud.msgs.all(func(m): return m[0] != g.CALLING), "済んだら、押し直さなくても乗る"); off()
	g._eased = false; g._calm = -1000000; await tap(KEY_V); check(await until(func(): return g.mode == g.Mode.FLY, 14), "済まなくても、いつまでも待たせない"); off()

func here_() -> Vector3: return g.walker.pos - earth.position
func bird_() -> Vector3: return g.bird.position - earth.position
func off() -> void: g.bird._go(Bird.Way.AWAY); g.mode = g.Mode.WALK
func quiet(at: Vector3) -> void: off(); await stand(at * earth.R); await built(func(): return earth.pending.is_empty() and earth.done.is_empty()); await frames(3)

# 鳥の体と翼、乗った人の目が、地面、岩、家、木からどれだけ離れているか (m)。負なら、中
func room_() -> float:
	var at := bird_(); var up := at.normalized(); var crags := earth.crags(at, 60); var out := 9.0
	for o: Vector3 in [Vector3.ZERO, g.bird.basis.x * 8, g.bird.basis.x * -8, g.cam.position - g.bird.position]:
		var q := at + o; out = minf(out, q.length() - earth.R - earth.deck(q.normalized(), q.length() + 2)); if o and crags.reach(at, o.normalized(), o.length()) < o.length(): out = -1
		if earth.push_out(q, .3) != q: out = -2
	for f in earth.things_near(at, 40): if f.shown and f.kind == Fragile.TREE and f.pos().normalized().distance_to(up) * earth.R < 9 and f.pos().length() + f.top * f.at.basis.y.length() > at.length() - 1: out = -3
	return out

# 呼んで、何も押さずに sec 秒飛ぶ: [いちばん狭かった隔たり, 一コマにいちばん動いた距離, 呼ぶコマの ms]
func called(sec := 2.5) -> Array:
	var t0 := Time.get_ticks_usec(); press(KEY_V, true); var ms := (Time.get_ticks_usec() - t0) / 1000.0; var now := g.mode == g.Mode.FLY and g.bird.way == Bird.Way.RIDE and g.bird.visible and g.bird._body != null and g.cam.position.distance_to(g.bird.position) < 4
	press(KEY_V, false); check(now, "押したその時に、もう背の上で飛んでいる"); if not now: return [0.0, 0.0, ms]
	var least := room_(); var far := 0.0; var was := bird_()
	for i in int(sec * 60): await frames(1); least = minf(least, room_()); far = maxf(far, bird_().distance_to(was)); was = bird_()
	check(g.mode == g.Mode.FLY and g.bird.speed > 20, "そのまま飛びつづける %.0f" % g.bird.speed); return [least, far, ms]

func once() -> void:
	var steep := Vector3.ZERO; var tall: Node3D = earth.wonders.filter(func(n): return n.get_meta("name") == "サガルマータ")[0]
	for i in 3000:
		var d := (spot + spot.cross(Vector3.UP).normalized().rotated(spot, i * 2.4) * sqrt(i) * .008).normalized(); if earth.height(d) > earth.sea + 5 and earth.normal_at(d).dot(d) < .8 and not earth.in_city(d, 100): steep = d; break
	check(steep != Vector3.ZERO, "急な斜面がある"); var wood := spot
	for i in 3000: var d := (spot + spot.cross(Vector3.UP).normalized().rotated(spot, i * 2.4) * sqrt(i) * .008).normalized(); if earth.ecotope(d) == Planet.Eco.FOREST and not earth.in_city(d, 100): wood = d; break
	await quiet(wood); var trees := earth.things_near(here_(), 300).filter(func(f): return f.kind == Fragile.TREE); check(not trees.is_empty(), "森がある"); wood = trees[0].pos().normalized()
	for q in [["野", spot], ["急な斜面", steep], ["森の中", wood], ["海の上", ocean(earth)], ["雪の高峰", tall.position.normalized()]]:
		for turn in 3:
			title = "呼ぶ %s 向き %d" % [q[0], turn]; await quiet(q[1]); g.walker.facing = g.walker.facing.rotated(q[1], turn * TAU / 3); await frames(1); var o := await called(); print("%s: 隔たり %.1f m、一コマ %.2f m、%.0f ms" % [title, o[0], o[1], o[2]])
			check(o[0] > .5, "どこにもめり込まない (%.1f m)" % o[0]); check(o[1] < 1.6, "急に押し出されない (一コマ %.2f m)" % o[1])

# 崖ぎわ: 岩の足もとと上のふちで、岩のほうを向いて呼ぶ。遺産の面を読む前でも同じ
func cliffs() -> void:
	for who in ["サガルマータ", "グランドキャニオン", "武陵源", "富士山"]:
		var n: MeshInstance3D = earth.wonders.filter(func(q): return q.get_meta("name") == who)[0]; var up := n.position.normalized(); var side := n.basis.x.normalized(); var tri := _seen(n)
		var beside := up; var k := 1; while _top(n, tri, beside) > earth.R + earth.open_ground(beside) - 1: beside = (n.position + side * k * 4).normalized(); k += 1
		for q in [["上", up, 1.0], ["すぐそばで岩へ", (beside * earth.R + side * 6).normalized(), -1.0], ["すぐそばで外へ", (beside * earth.R + side * 6).normalized(), 1.0]]:
			title = "%sの%s" % [who, q[0]]; await quiet(q[1]); g.walker.facing = side.slide(q[1]).normalized() * q[2]; earth.rocks.rocks.map(func(r): r.drop(); r.let_go())
			if not Bird.open(earth, here_()): print(title, ": 空が見えない"); continue
			var o := await called(); var gap := bird_().length() - maxf(_top(n, tri, bird_().normalized()), earth.R + earth.open_ground(bird_().normalized())); print("%s: 隔たり %.1f m、一コマ %.2f m、%.0f ms" % [title, o[0], o[1], o[2]])
			check(o[0] > .3 and gap > 2, "岩にめり込まない (%.1f m、見えている面から %.1f m)" % [o[0], gap]); check(o[1] < 1.6, "急に押し出されない (一コマ %.2f m)" % o[1])

# 空の見えない所では、呼べない
func shut() -> void:
	var hall: Node3D = earth.ruins[0]; var places := [["石室", hall.position + hall.basis.z * 45, hall.position]]
	for c in earth.caves: var deep: Array = range(c.path.size()).filter(func(k): return c.gloom(c.node.transform * c._at(k)) > .9); if deep: places.append(["洞窟", c.mouth + c.out * 25, c.node.transform * c._at(deep[0])])
	check(places.size() > 1, "洞窟がある")
	var eave := _eave(); check(not eave.is_empty(), "張り出しがある"); if eave: places.append(["張り出しの下"] + eave)
	for q in places:
		title = q[0]; await quiet(q[1].normalized()); g.walker.pos = earth.position + q[2]; g.walker.vel = Vector3.ZERO; g.walker.rise = 0; await frames(1); check(not Bird.open(earth, here_()), "空が見えない"); await tap(KEY_V); eq(g.mode, g.Mode.WALK, "中では呼べない"); check(said("空の開けた所"), "わけを知らせる")
		await quiet(q[1].normalized()); g.walker.facing = ((q[1] - q[2]) as Vector3).slide(q[1].normalized()).normalized(); await frames(1); var o := await called(); check(o[0] > .3, "外では乗れて、めり込まない (%.1f m)" % o[0])

# 張り出しの [外, 下] の、人の立つ所
func _eave() -> Array:
	for n in earth.wonders:
		var side: Vector3 = n.basis.x.normalized(); var up: Vector3 = n.position.normalized()
		for i in 300:
			var d: Vector3 = (n.position + side.rotated(up, i * 2.4) * sqrt(i) * 3).normalized(); var low := earth.open_ground(d); if earth.ground(d) - low < 12 or low < earth.sea + 2 or absf(earth.ground(d, earth.R + low + 3) - low) > .1: continue
			for k in 24: var o := (d * earth.R + side.rotated(up, k * TAU / 12) * (40 if k < 12 else 110)).normalized(); if (o * earth.R).distance_to(n.position.normalized() * earth.R) > n.get_meta("r") and absf(earth.ground(o) - earth.open_ground(o)) < .1 and Bird.open(earth, o * (earth.R + earth.ground(o))): return [o * earth.R, d * (earth.R + low)]
	return []

# 見えている面。立つ面の仕組みとは別に、葉と水を除いたメッシュから直に作る (tests/underfoot.gd と同じ)
func _seen(n: MeshInstance3D) -> TriangleMesh:
	var am := ArrayMesh.new()
	for i in n.mesh.get_surface_count(): if not Footing.hollow(n.mesh.surface_get_material(i)): am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, n.mesh.surface_get_arrays(i))
	return am.generate_triangle_mesh()
func _top(n: MeshInstance3D, tri: TriangleMesh, dir: Vector3) -> float:
	var inv := n.transform.affine_inverse(); var hit := tri.intersect_ray(inv * (dir * (earth.R + 900)), inv.basis * -dir); return (n.transform * (hit.position as Vector3)).length() if hit else 0.0
