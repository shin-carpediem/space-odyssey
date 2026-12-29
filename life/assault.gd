class_name Assault
# 巨体の攻め。攻めるのは、ここに名のある種類だけで、ほかはだれも襲わない。攻めのありなしは、ここだけで決める
# 当たっても倒れない。揺さぶられるだけで、回避でぎりぎりかわせば「見切り」になる (Game.struck)
# 次に攻めるまでの秒 (短い, 長い)、届く距離、怒ったときに間が縮む割合
const FIERCE := {"懸層岩": [15.0, 24.0, 420.0, .45]}
const GAPS := [Vector3(.1, 3.2, -.85), Vector3(.85, 4.05, -.5), Vector3(.35, .9, -.75)]   # 垂れる岩の層の、正面から見えるすきま (姿の座標)
const DUST := Color(.4, .36, .32)

static func tick(g: Game, p: Planet, f: Monsters.Foe, me: Vector3, dt: float) -> void:
	var q: Array = FIERCE[f.kind]; f.slam -= dt; var far := f.pos.distance_to(me)
	if f.slam > 0 or far > q[2]: return
	f.slam = randf_range(q[0], q[1]) * (q[3] if f.rage else 1.0)
	if far > 240 or randf() < .5: _gaze(g, p, f, me)
	elif far > 45 + f.big() * 2: _volley(g, p, f, me)
	else: _stomp(g, p, f)

# 惑星の上の at から r 以内に、人がいるか
static func _near(g: Game, p: Planet, at: Vector3, r: float) -> bool: return g.on_foot() and (g.walker.pos - p.position).distance_to(at) < r
static func _ground(p: Planet, d: Vector3) -> Vector3: return d * (p.R + p.ground(d) + .6)

# 一度の攻めの演出を載せる所。放った本人が倒れるか消えれば、前ぶれも光も一緒に消え、続きは放たれない。
# 載せた動きの中では、本人 (f) を読まない。消えた本人を読むと、ゲームごと落ちることがある
static func _stage(p: Planet, f: Monsters.Foe) -> Node3D:
	var n := Node3D.new(); p.add_child(n); f.downed.connect(n.queue_free); f.tree_exiting.connect(n.queue_free); return n

# 予兆: 体の光が、すきまへ吸い寄せられて集まり、みるみる明るくなる
static func _gather(f: Monsters.Foe, col: Color, sec: float) -> void:
	for at in GAPS:
		var h := Fx.halo(f, at, col, .9); Fx.motes(f, at, col, int(40 * lerpf(.35, 1, Settings.flash)), -2.4, sec, 0, .03)
		Fx.flow(h, func(q): Fx.put(h, "fade", q * q * lerpf(.5, 1, Settings.flash)), sec).tween_callback(h.queue_free); f.downed.connect(h.queue_free)

# 層のすきまの三か所から光がもれ、一点に集まって地を焼く。光の当たる所から逃げる
static func _gaze(g: Game, p: Planet, f: Monsters.Foe, me: Vector3) -> void:
	const WARN := 2.0; const SEC := WARN + 1.0; const R := 24.0
	var col := Color(f.row[3]); var d := me.normalized(); var at := _ground(p, d); var n := _stage(p, f); f.brace = SEC; _gather(f, col, WARN); Omen.disc(n, p, at, R, col, WARN)
	for i in GAPS.size():
		var from: Vector3 = f.transform * GAPS[i]; var b := Fx.beam(n, col); var k := 1.0 if i == 0 else .4; b.append(Fx.halo(n, from, col, 1))
		Fx.flow(b[0], func(t):
			var q: float = t * SEC / WARN; var s: float = (t * SEC - WARN) / (SEC - WARN)
			Fx.span(b, from, at, k * (.5 if q < 1 else 7 * (1 - pow(s, 3)))); b[2].scale = Vector3.ONE * k * 34 * (q if q < 1 else 1 - s), SEC)
	Fx.script(n, [[WARN, func():
		Fx.burst(p, at + d * 5, col, R * 1.3, 1.0); Fx.light(p, at + d * 8, col, R * 6, 9, .8); Shape.spray(p, at, DUST, 70, R * 1.8, 1.6, d); g.shake = maxf(g.shake, 2.0)
		if _near(g, p, at, R): g.struck()], [SEC - WARN, n.queue_free]])

# 足もとから噴き上がる連弾。土が舞いはじめた所から走って離れる
static func _volley(g: Game, p: Planet, f: Monsters.Foe, me: Vector3) -> void:
	const WARN := 2.0; const R := 13.0
	var col := Color(f.row[3]); var up := me.normalized(); var side := up.cross(f.pos - me).normalized(); var steps := []; var n := _stage(p, f); f.brace = WARN + .5; _gather(f, col, WARN)
	for i in 3:
		var d := (me + (side * randf_range(-22, 22) + side.cross(up) * randf_range(-22, 22)) * (0.0 if i == 0 else 1.0)).normalized(); var at := _ground(p, d)
		Shape.spray(p, at, DUST, 14, R * .5, WARN, d); Omen.disc(n, p, at, R, col, WARN + i * .25)   # 予兆は魔法陣ではなく、足もとから舞いはじめる土と、地の底からにじむ光
		steps.append([WARN if i == 0 else .25, func():
			Fx.burst(p, at + d * 4, col, R * 1.2, .7); Fx.light(p, at + d * 6, col, R * 4, 6, .5); Shape.spray(p, at, DUST, 30, R * 1.6, 1.2, d); g.shake = maxf(g.shake, .9)
			if _near(g, p, at, R): g.struck()])
	Fx.script(n, steps + [[.1, n.queue_free]])

# 踏みつけて、衝撃の輪を広げる。跳べばかわせる
static func _stomp(g: Game, p: Planet, f: Monsters.Foe) -> void:
	const WARN := 1.8
	var r := 30.0 + f.big() * 2; var up := f.pos.normalized(); var at := _ground(p, up); var col := Color(f.row[3]); var n := _stage(p, f); f.brace = WARN + .5; _gather(f, col, WARN); Omen.disc(n, p, at, r, col, WARN)
	Shape.spray(p, at, DUST, 24, r * .5, WARN, up)
	Fx.script(n, [[WARN, func():
		Magic._ring(p, at, col, r * 1.1, .7); Shape.spray(p, at, DUST, 60, r * 1.5, 1.4, up); g.shake = maxf(g.shake, 1.6)
		if g.walker.grounded and _near(g, p, at, r): g.struck()], [.1, n.queue_free]])
