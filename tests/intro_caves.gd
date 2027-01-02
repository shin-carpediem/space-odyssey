extends "res://tests/play.gd"
# 洞窟と別世界の相手の、登場の場面 (core/intro.gd)。いつ流れるかは tests/intro.gd。ここでは場所ごとに、カメラが岩にも体にも入らず、見終えても飛ばしても、視点と相手と場所の明かりが元どおりになるか
# PLACE=lumen などで一か所だけ
var p: Planet; var i: Intro; var song := ""; var from := Vector3.ZERO; var to := Vector3.ZERO   # 歩いて寄る始まりと終わり (星の座標)
func places() -> Array: return ["crystal_hall", "lumen", "gears"]

func run() -> void:
	await boot(); p = planet("地球"); i = g.intro; i.tied = false; Intro.shows = true; g.monsters.wait = 1e9
	for s: String in places():
		if OS.get_environment("PLACE") in ["", s]: song = s; await arrive(); await whole(); await skip()

func mine() -> Denizen: var all := g.monsters.list.filter(func(f: Monsters.Foe) -> bool: return f is Denizen and Music.of(f) == song and f.dying < 0); return all[0] if all else null
func arrive() -> void:
	if song == "lumen":
		var l := p.lumen; await land(p, l.host.position.normalized()); g.walker.pos = p.position + l.host.transform * Vector3(-52, 1, 58); g.walker.grounded = true; check(await built(l.ready_, 90), "街ができる")
		from = l.transform * l.in_town(Lumen.FIELD + Vector3(-3, .1, 32)).origin; to = l.transform * l.in_town(Lumen.FIELD + Vector3(-3, .1, 14)).origin; l.show_(g, true)
	elif song == "gears":
		var c: Cave = p.caves.filter(func(q: Cave) -> bool: return q.song == song)[0]; await land(p, (c.mouth + c.out * 24).normalized()); p.works.make(true); from = c.node.transform * (Sheet.MID + Vector3(0, .05, 11)); to = c.node.transform * (Sheet.MID + Vector3(0, .05, -1))
	else:
		var c: Cave = p.caves.filter(func(q: Cave) -> bool: return q.song == song)[0]; var hall: Vector3 = c.node.mesh.get_meta("spots").heart; await land(p, (c.mouth + c.out * 24).normalized())
		from = c.node.transform * (hall + Vector3(-1, .3, -34)); to = c.node.transform * (hall + Vector3(-1, .3, -14))
func put(at: Vector3) -> void: var w := g.walker; w.pos = p.position + at; w.vel = Vector3.ZERO; w.rise = 0; w.grounded = true; w.facing = (to - from).slide(at.normalized()).normalized(); w.pitch = 0
# まだ会っていない相手へ、場面が始まるまで寄る
func enter() -> void:
	g.monsters._known.clear(); g.monsters.facing = null; put(from); g.monsters.clear()
	check(await built(func() -> bool: put(from); return mine() != null and mine().prepared() and mine().debut != null), "そばで支度が済む"); check(not i.on, "部屋の口では、始まらない")
	for k in 200: if not i.on: put(from.lerp(to, k / 200.0)); await frames(1)
	check(i.on, "寄ると、場面が始まる")
func lit(f: Denizen) -> bool:
	if f is Sheet: return f._m.get_shader_parameter("hall").z == 0   # 板に映る広間も
	return f is Section or is_equal_approx(Grotto.mesh().surface_get_material(2).get_shader_parameter("gain"), 1)   # 暗くした部屋が、元の明るさに戻ったか
func eye() -> Transform3D: return g.cam.transform.translated(-p.position)
func same(was: Transform3D, name: String) -> void: var now := eye(); check(now.origin.distance_to(was.origin) < .06 and now.basis.z.distance_to(was.basis.z) < .01, "%s、視点が元どおり (%.3f m)" % [name, now.origin.distance_to(was.origin)])

# カメラのまわりの空き (m)。岩、床、体のうち、いちばん近い物まで。岩の中なら負
func room(f: Denizen, at: Vector3, me: Vector3) -> float:
	if f is Section:
		var l: Vector3 = f.into * at; return [l.y + Section.HIGH, Lumen.WIDE - Vector2(l.x, l.z).length(), f.gap(at)].min()
	var sight := func(from_: Array) -> bool: return from_.any(func(o: Vector3) -> bool: return p.rocks.reach(o, o.direction_to(at), o.distance_to(at)) >= o.distance_to(at) - .01)
	if f is Sheet:
		var q: Vector3 = f.transform.affine_inverse() * at; var root: Transform3D = f._root(); var gap_ := q.y - Sheet.FLOOR
		for x: float in [-2.0, -1.0, 0.0, 1.0, 2.0]: for k in 19: gap_ = minf(gap_, f.spot(root, x, f.long * k / 18).distance_to(q))
		return gap_ if sight.call([me, f.transform * (Sheet.MID + Vector3.UP * 5)]) else -1.0
	var h: Hoops = f; var c := h.into * at; var spots: Dictionary = h.cave.node.mesh.get_meta("spots"); var gap: float = c.y - h.heart_.y
	for q: Array in spots.pillars: gap = minf(gap, Geometry3D.get_closest_point_to_segment(c, q[0], q[1]).distance_to(c) - float(q[3]))
	for k in h.rest.size(): var d := c - h.at[k]; var z := d.dot(h.face[k]); gap = minf(gap, Vector2((d - h.face[k] * z).length() - h.size[k] * .95, z).length())
	return gap if sight.call([me, h.back * (h.heart_ + Vector3.UP * 9), h.back * (h.heart_ + Vector3(0, 9, -24))]) else -1.0
func clean(f: Denizen) -> bool:   # 攻めに見える印も、光の輪も残っていない
	if f is Section: return p.lumen.water.get_shader_parameter("warn").w == 0 and f.veil.visible and not f.ghost.visible
	if f is Sheet: return not f._mark.visible and absf(f.pitch - PI / 2) < .1
	return int(f.room_.floor_.get_shader_parameter("marked")) == 0 and f.room_.floor_.get_shader_parameter("bolts")[0].w == 0 and f._bolts.all(func(b: MeshInstance3D) -> bool: return not b.visible)

func whole() -> void:
	title = song + " 終わりまで見る"; await enter(); if not i.on: return
	var f := mine(); var was := g.walker.eye(p).translated(-p.position); var me := was.origin; var least := INF; var when := 0.0; var calm := true; var t := 0.0; var jump := 0.0; var last := eye().origin
	while i.on and t < 12:
		await frames(1); t += 1 / 60.0; var space := room(f, eye().origin, me); if space < least: least = space; when = t
		calm = calm and f.act == "" and not f.asleep and g.walker.vel.length() < .01
		if i._back > 0: jump = maxf(jump, last.distance_to(eye().origin))
		last = eye().origin
	check(t >= 5 and t <= Music.opening(song) + Intro.BACK + .2, "長さは、曲と戻る分 (%.1f)" % t); check(least > .4, "カメラは、岩にも、床にも、体にも入らない (いちばん近い所で %.2f m、%.1f 秒)" % [least, when]); check(calm, "その間、攻めず、人は動かない")
	check(jump < 1.6, "戻りはなめらか (1 コマに %.2f m)" % jump); await frames(2); same(was, "見終えると"); check(clean(f) and lit(f), "印も光も残らず、部屋の明るさも戻る")
	var quiet := 0.0
	while f.act == "" and quiet < 12: put(me - me.normalized() * Walker.EYE); await frames(1); quiet += 1 / 60.0
	check(quiet > 1 and f.act == "warn", "1 秒は襲われず、そのあと、いつもどおり攻めてくる (%.1f 秒)" % quiet)

func skip() -> void:
	title = song + " 飛ばす"; var f: Denizen
	for s: float in [.6, 3.6, Music.opening(song) - .6]:   # 始まり、いちばん明るい所、終わりの手前
		await enter(); if not i.on: return
		f = mine(); var was := g.walker.eye(p).translated(-p.position); await until(func() -> bool: return i.t > s, 9); await tap(KEY_Q); if i._back < 0: await secs(.6); await tap(KEY_Q)
		check(i._back >= 0 and clean(f), "%.1f 秒で飛ばせて、すぐ印が消える" % s); await secs(Intro.BACK + .1); check(not i.on and not f.asleep and f.act == "", "相手は起きている"); same(was, "飛ばすと"); near_eq(g.cam.fov, 75, .5, "画角も戻る"); check(lit(f), "部屋の明るさも戻る"); await secs(1); check(f.act == "", "1 秒は襲われない")
	title = song + " 二度め"; put(from); g.monsters.facing = null; f.asleep = true; f._do(""); await secs(.3); for k in 200: if not i.on: put(from.lerp(to, k / 200.0)); await frames(1)
	check(not i.on and f.debut == null, "倒さずにまた会っても、場面はない")
