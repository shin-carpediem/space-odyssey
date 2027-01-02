extends "res://tests/play.gd"
# 水晶の大空洞の、無数の輪 (life/hoops.gd)。静かにいて、攻めは前もって分かり、よけられ、傷は輪の数に出る。共通の流れは tests/denizen.gd
const STEP := 1 / 30.0
var p: Planet; var c: Cave; var h: Hoops
func run() -> void:
	await boot(); p = planet("地球"); c = p.caves.filter(func(q): return q.node.get_meta("name") == Grotto.WHERE)[0]; var n := c.node
	title = "支度"; var den: Array = p.dwellers.filter(func(o): return o[0] == c)[0]; eq(den.size(), 3, "東京では、まだ頼まない")
	check(await until(func(): return g.prewarm._side.is_empty(), 60), "東京のそばの分 (光矢と、遺構の番人) の支度が済む")
	await fly_at(p, (c.mouth + c.out * 1200).normalized(), 150); await frames(3); eq(den.size(), 2, "1500 m より近づけば、中の描き方の支度を頼む"); check(_hoops().is_empty(), "棲む相手が現れるより先に")
	check(await until(func(): return g.prewarm.ready(Prewarm.steps(Grotto.kit) + Prewarm.steps(Hoops.kit)), 80) and g.mode == Game.Mode.FLY, "飛んでいる間に済む")   # 始めに飛んだ所の、歯車の世界と浮いた街の分が先に並ぶ
	await land(p, c.mouth + c.out * 60); await stand(c.mouth + c.out * 60); var mo := g.monsters; g.set_process(false); mo.clear(); mo.wait = 1e9
	var hall: Vector3 = n.mesh.get_meta("spots").heart; var posts: Array = n.mesh.get_meta("spots").pillars; var at := func(x: float, z: float) -> Vector3: return n.transform * (hall + Vector3(x, .3, z))
	var go := func(me: Vector3, sec: float) -> void: for i in int(sec / STEP): mo.tick(p, me, STEP)
	title = "いる所"; go.call(n.transform * _on(20), 1); check(_hoops().is_empty() or _hoops()[0].asleep, "通路では静か")
	go.call(c.mouth + c.out * 30, .2); check(_hoops().all(func(q): return q._sets.all(func(m): return not m.visible)), "外からは見えないので、描かない")
	go.call(at.call(-2, -29), 1); h = _hoops()[0]; check(h.asleep, "口に立っただけでは、動かない")
	check(h.home.distance_to(n.transform * (hall + Vector3(0, 14, 0))) < 1 and h.wide > 30, "部屋の真ん中を受け持つ"); check(h.rest.size() == Hoops.MANY, "輪がそろっている (%d)" % h.rest.size())
	var hit := 0; for i in h.rest.size(): for q: Array in posts: if Geometry3D.get_closest_point_to_segment(h.rest[i], q[0], q[1]).distance_to(h.rest[i]) < h.size[i] + float(q[3]) * .8: hit += 1
	eq(hit, 0, "柱に重ならない"); var tri: TriangleMesh = n.mesh.generate_triangle_mesh(); var bare := 0
	for s in range(0, int(Hoops.SIGHT) + 1, 10): for i in h.rest.size(): for v: Vector3 in [Vector3.UP, Vector3.DOWN, Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]: bare += int(tri.intersect_segment(_on(s) + Vector3.UP * 1.7, h.rest[i] + v * h.size[i]).is_empty())
	eq(bare, 0, "描き始める所より手前からは、どの輪も壁に隠れて見えない")
	title = "気づく"; h.wake(); var me: Vector3 = at.call(0, -12); g.walker.vel = Vector3.ZERO; var acts := {}; var first := -1.0; var sec := 0.0
	while first < 0 and sec < 20: mo.tick(p, me, STEP); sec += STEP; acts[h.act] = true; if h.act == "strike": first = sec
	check(first > h.wake_sec + 3.3 and g.walker.vel == Vector3.ZERO, "攻めるまで、%.1f 秒ある (押し %s)" % [first, g.walker.vel])
	title = "曲"; var song: Music = g.sound.music; eq(Music.of(h), "crystal_hall", "大空洞の曲がある"); eq(song.dip, 1.0, "前ぶれでも攻めでも下げない")
	title = "印"
	var look := func(eye: Vector3) -> Vector3: return (h.heart() - eye).normalized()
	var high := func(q: Vector3) -> Vector3: return q + q.normalized() * 1.6
	var outs: Array = [n.transform * (_on(5)), n.transform * _on(40), n.transform * _on(90), n.transform * _on(130), c.mouth + c.out * 5, c.mouth + c.out * 60, c.mouth + c.out * 200, n.transform * (hall + Vector3(60, 5, 0)), n.transform * (hall + Vector3(0, 60, 0))]
	for q: Vector3 in outs: check(mo.ahead(high.call(q), look.call(high.call(q)), 1000) == null and mo.threats(high.call(q)).is_empty(), "外と壁の向こうからは、狙わず、向きの印も出ない %s" % [n.transform.affine_inverse() * q])
	var seen := []
	for k in 40: var eye: Vector3 = high.call(at.call(sin(k * 2.4) * sqrt(k / 40.0) * 15, cos(k * 2.4) * sqrt(k / 40.0) * 20)); seen.append(mo.ahead(eye, look.call(eye), 1000) == h and mo.threats(eye) == [h])
	check(seen.all(func(ok: bool) -> bool: return ok), "部屋の中のどこに立っても、起きている輪を狙える (40 か所のうち %d)" % seen.count(true))
	# 立ち止まれば当たり、予兆を見て横へ走ればよけられる。どの攻めも
	title = "攻め"
	for q: Array in [["barrel", 0, 1], ["drop", 1, 1], ["twin", 2, 1]]:
		h.stage = q[1]; var still := 0; var dodged := 0; var tries := 12
		for k in tries: still += int(_round(q, at.call(sin(k * 2.4) * 11, cos(k * 2.4) * 11), false)); dodged += int(not _round(q, at.call(sin(k * 2.4) * 11, cos(k * 2.4) * 11), true))
		eq(h.move, q[0], "攻めの順"); check(still == tries and dodged == tries, "%s: 立ち止まると %d 回当たり、走れば %d 回よけられる (%d 回ずつ)" % [q[0], still, dodged, tries])
	h.stage = 0; g.walker.vel = Vector3.ZERO; h.turn = 1; h._do("warn"); go.call(me, h.warn_sec + 1.6); check(g.walker.vel != Vector3.ZERO and h.act == "strike" and not h._bolts[0].visible, "人に当たっても、輪は宙に残らない")
	title = "前ぶれの音"; var said := []; var ear := func(what: String, at_: Vector3) -> void: said.append([what, at_.distance_to(p.to_global(h.home))])
	g.sound.spells.rang.connect(ear); h._do("warn"); g.sound.spells.rang.disconnect(ear); check(said.size() == 1 and said[0][0] == "strain" and said[0][1] < 30, "輪の方から、張りつめる音が一度鳴る %s" % [said]); check(song._hush[0] <= 0, "曲は引かない")
	title = "傷"; var floor_ := h.room_.floor_; h._do(""); h.stage = 0; h.hp = h.row[5]; g.walker.vel = Vector3.ZERO; var was := h.bodies().size(); eq(was, Hoops.MANY); var left := [was]
	for k in 3: mo.hit_near(h.heart(), 40, 1e6, 50 + k); go.call(me, .5); left.append(h.bodies().size())
	check(left[1] < left[0] - 30 and left[2] < left[1] - 30 and left[3] <= left[2], "傷むほど、輪が減る %s" % [left]); eq(h.stage, 3); check(h.dying >= 0 and h._bolts.all(func(b): return not b.visible) and int(floor_.get_shader_parameter("marked")) == 0, "三段で終わり、攻めの印も消える"); check(song._hush[0] > h.gone * .38 + 1, "最期は曲が引いて、大空洞の響きを聞かせる")
	var gems: Grotto.Glitter = h.room_.gems; go.call(me, 5); check(not gems.waves.is_empty() or gems.answered > 0 or gems._hush > 0, "最期に、大空洞が鳴る"); go.call(me, 5); check(not mo.list.has(h), "消える")
	await secs(.2); check(int(floor_.get_shader_parameter("marked")) == 0, "床の印を残さない"); check(_open(), "入口への道は開いている"); g.set_process(true)

func _hoops() -> Array: return g.monsters.list.filter(func(q): return q is Hoops)
func _on(s: float) -> Vector3:
	var way := Curve3D.new(); for v in c.path.slice(0, -1): way.add_point(Vector3(v.x, v.y, v.z))
	return way.sample_baked(s)
func _open() -> bool: var tri: TriangleMesh = c.node.mesh.generate_triangle_mesh(); return range(8, 230, 4).all(func(s: int) -> bool: var d := _on(s).direction_to(_on(s + 2)); return tri.intersect_segment(_on(s) + Vector3.UP * .3, _on(s) + d * 2 + Vector3.UP * .3).is_empty())
# 予兆から攻めの終わりまで。run なら、印を見て、いちばん近い安全な所へ走る (人の走る速さ)。押されたら真
func _round(q: Array, me: Vector3, run: bool) -> bool:
	h._do(""); h.asleep = false; h.turn = int(q[2]) - 1 if q[0] != "barrel" else 1; h._me = h.into * me; h._do("warn"); if h.move != q[0]: h.move = q[0]
	g.walker.vel = Vector3.ZERO; var l := h.into * me; var home := h.heart_; var hit := false
	for i in int((h.warn_sec + h.strike_sec) / STEP):
		if run:
			var away := Vector3.ZERO; for m in _circles(): var o := (l - Vector3(m.x, l.y, m.y)); if o.length() < m.z + 1.2: away += (o + Vector3(.05, 0, .02)).normalized()
			if away != Vector3.ZERO: l += away.normalized() * 7 * STEP; l = home + ((l - home) * Vector3(1, 0, 1)).limit_length(20) + Vector3.UP * .3
		h.t += STEP; if h.act == "warn" and h.t > h.warn_sec: h._do("strike")
		h.pose(c.node.transform * l, STEP); if h.act == "strike" and h.reach(Vector3.ZERO) != Vector3.ZERO: hit = true
	return hit
func _circles() -> Array: return h.guns.map(func(q: Array) -> Vector4: return Vector4(q[1].x, q[1].z, Hoops.WIDE, 0)) + h.drops.map(func(q: Array) -> Vector4: return Vector4(q[0].x, q[0].z, h.size[q[1]] + .3, 0))
