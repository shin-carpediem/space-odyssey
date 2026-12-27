class_name Arcana
# 見栄えのする破壊の大技。魔法の追加は magic.gd の spells に1行と、ここに振り付けの関数を1つ。
const FAR := 900.0
const BIG := 3.0            # 舞台ごと拡大する倍率。陣も光も当たりも、すべてこの倍
const GOLD := Color(1, .72, .25)
const FIRE := Color(1, .27, .05)
const THUNDER := Color(.5, .5, 1)
const MOON := Color(.25, .85, 1)
const PETAL := Color(1, .3, .6)
const VOID := Color(.65, .2, 1)
const AZURE := Color(.15, .5, 1)
const JADE := Color(.3, 1, .65)
const DUSK := Color(1, .2, .22)
var g: Game
var m: Magic

# 魔法が起きる場所。原点が狙った点、+Y が上、-Z が術者から見た奥。船の戦いでは敵を追いかける
class Stage extends Node3D:
	var p: Planet            # 大地の上なら、その惑星
	var foe: Combat.Pirate
	var k := 1.0             # 威力。範囲と見た目の倍率
	var hand: Node3D         # 術者の手元
	var dist: float
	func grip() -> Vector3: return to_local(hand.global_position)
	func _process(_dt: float) -> void:
		if is_instance_valid(foe): position = foe.position

func _init(game: Game, magic: Magic) -> void: g = game; m = magic

func _stage(sec: float) -> Stage:
	var s := Stage.new(); s.k = m.power
	var look := m._look(); var up := g.ship.basis.y
	s.foe = g.combat.pirate_ahead(look, 2500) if g.mode == Game.Mode.FLY else null
	if g.near and g.near.landable and g.alt < FAR and not s.foe:
		s.p = g.near
		var eye := m._eye(); var at := m._ground_ahead(FAR); up = eye.normalized()
		if at == Vector3.INF: at = eye + look * 90 * BIG   # 空へ向けたら、空中で
		var aim := g.monsters.ahead(eye, look, FAR)   # 敵がいれば、その足元へ
		if aim: at = aim.pos.normalized() * (s.p.R + s.p.ground(aim.pos.normalized()))
		if g.on_foot() and not aim and at.distance_to(eye) < 16 * BIG:   # 足元では自分が光に埋もれるので、少し先へ
			var d := (eye + g.walker.facing.slide(up).normalized() * 16 * BIG).normalized()
			at = d * (s.p.R + s.p.ground(d))
		s.position = at; up = at.normalized(); s.dist = eye.distance_to(at)
		s.p.add_child(s)
	else:
		s.position = s.foe.position if s.foe else g.cam.position + look * 220 * BIG
		s.dist = g.cam.position.distance_to(s.position)
		g.world.add_child(s)
	var ahead := look.slide(up)
	if ahead.length() < .05: ahead = up.cross(Vector3(.3, .8, .5))
	s.basis = Basis.looking_at(ahead.normalized(), up).scaled(Vector3.ONE * BIG)
	s.hand = Node3D.new()
	if g.mode == Game.Mode.FLY:   # 船が動いても、光は船首から伸びる
		g.ship.add_child(s.hand); s.hand.position = Vector3(0, 6, -40); s.hand.scale = Vector3.ONE * BIG
		s.tree_exited.connect(s.hand.queue_free)
	else:
		s.add_child(s.hand); s.hand.global_position = g.cam.position + g.cam.basis * Vector3(1.5, -.55, -4.5) * BIG   # 手元も同じ倍率なので、見え方は変わらず的だけが遠く大きい
	Fx.script(s, [[sec, s.queue_free]])
	return s

# at(s の中の位置)から r 以内を壊す。海賊にも当たる
func _smite(s: Stage, at: Vector3, r: float, save := true) -> void:
	var w := s.position + s.basis * at; r *= BIG
	if s.p:
		m._break(s.p, s.p.things_near(w, r).filter(func(f): return not s.p.scars.has(f.id)), save)
		g.fauna.scatter(w, r * 4); g.monsters.hit_near(w, r, 70 * s.k)
	else:
		for e in g.combat.pirates.duplicate():
			if e == s.foe or e.position.distance_to(w) < r + 12: g.combat.strike(e, 90 * s.k)

# 大地をえぐる。遺構のそばと空中では何も起きない
func _crater(s: Stage, r: float) -> void:
	if not s.p or s.p != g.near: return
	r *= BIG
	var up := s.position.normalized()
	if absf(s.position.length() - s.p.R - s.p.ground(up)) > 4 or (s.p.ruin and s.position.distance_to(s.p.ruin.position) < r * 3): return
	s.p.dig(s.position, r, r * .28)
	if g.on_foot(): g.settle_ship()
	g.progress.save()

# 手元から的へ走る光。的のまわりで起きる技も、自分から放たれたとわかるように
func _launch(s: Stage, col: Color, to := Vector3.UP * 2) -> void:
	var a := s.grip(); var r := Fx.ribbon(s, PackedVector3Array([a, a.lerp(to, .5) + Vector3.UP * a.distance_to(to) * .05, to]), maxf(a.distance_to(to) * .012, .3), col, .6); var h := Fx.halo(s, a, col, 2.0)
	Fx.flow(r, func(q): Fx.put(r, "k", q * 1.6); h.position = a.lerp(to, minf(q * 1.6, 1)), .4).tween_callback(func(): r.queue_free(); h.queue_free())

# s の中の点を、その真下(真上)の地面へ
func _floor(s: Stage, at: Vector3) -> Vector3:
	if not s.p: return at
	var d := (s.position + s.basis * at).normalized()
	return s.basis.inverse() * (d * (s.p.R + s.p.ground(d)) - s.position)

func _normal(s: Stage) -> Vector3: return (s.basis.inverse() * s.p.normal_at(s.position.normalized())).normalized() if s.p else Vector3.UP
func _shake(v: float) -> void: g.shake = maxf(g.shake, v)
static func _disk(r: float) -> Vector3: return Vector3(0, 0, sqrt(randf()) * r).rotated(Vector3.UP, randf() * TAU)

# --- 魔法陣 ---
# 流星の陣: 空の大きな陣から、光の槍が降りそそぐ
func rain() -> void:
	var s := _stage(5.0); var k := s.k; var high := 58.0
	Fx.circle(s, Vector3(0, high, 0), Vector3(0, 1, .25), 34 * k, GOLD, .7, 2.0, 8)
	Fx.circle(s, Vector3(0, high + 14, 4), Vector3(0, 1, .25), 19 * k, GOLD, .9, 1.7, 5)
	Fx.circle(s, _normal(s) * .8, _normal(s), 17 * k, GOLD, .5, 2.1, 6)
	Fx.light(s, Vector3(0, high * .5, 0), GOLD, 120, 3, 3.0)
	var steps := []
	for i in int(18 * minf(k, 2)): steps.append([.75 if i == 0 else 1.5 / (18 * minf(k, 2)), _lance.bind(s, high, _disk(21 * k) if i else Vector3.ZERO)])
	steps.append([.5, g.progress.save])
	Fx.script(s, steps)

func _lance(s: Stage, high: float, to: Vector3) -> void:
	if s.p:   # 斜面でも地面に刺さるように
		var d := (s.position + s.basis * to).normalized()
		to = s.basis.inverse() * (d * (s.p.R + s.p.ground(d)) - s.position)
	var from := Vector3(to.x * .8, high - to.z * .2, to.z * .8 + 3); var r := Fx.ribbon(s, PackedVector3Array([from, from.lerp(to, .5), to]), 1.9, GOLD, .55)
	Fx.flow(r, func(q): Fx.put(r, "k", q * 1.5), .3).tween_callback(r.queue_free)
	Fx.script(s, [[.2, func():
		Fx.burst(s, to, GOLD, 9, .7); _shake(.35); _smite(s, to, 12, false)]])

# 紅蓮の柱: 足元に陣が開き、炎が天へ噴き上がる
func pillar() -> void:
	var s := _stage(5.0); var k := s.k; var up := _normal(s)
	_launch(s, FIRE)
	Fx.circle(s, up * .8, up, 15 * k, FIRE, .65, 1.7, 6)
	Fx.circle(s, up * 7 * k, up, 9 * k, FIRE, .8, 1.3, 5)
	Fx.circle(s, up * 16 * k, up, 5.5 * k, FIRE, .95, 1.0, 3)
	Fx.motes(s, up, FIRE, 90, 13 * k, 1.1, 14 * k, .5 * k)
	Fx.light(s, up * 6, FIRE, 60 * k, 3, 1.2)
	Fx.script(s, [[1.05, func():
		var b := Fx.beam(s, FIRE)
		Fx.flow(s, func(q):
			var grow := 1 - pow(1 - minf(q * 5, 1), 3)
			Fx.span(b, Vector3.ZERO, up * 95 * k * grow, 8.5 * k * grow * (1 - pow(q, 5) * .8))
			for n in b: Fx.put(n, "fade", 1 - pow(q, 4)), 1.7).tween_callback(func(): for n in b: n.queue_free())
		Fx.burst(s, up, FIRE, 13 * k, 1.5); Fx.light(s, up * 14 * k, FIRE, 150 * k, 11, 1.8)
		Fx.motes(s, up, FIRE, 130, 10 * k, 1.7, 60 * k, .8 * k)
		if s.p: m._dust(s.p, s.position, Color(.16, .13, .12), 60, 26 * k * BIG, 2.6)
		_shake(1.3 * k)
		_smite(s, Vector3.ZERO, 14 * k)
		_crater(s, 10 * k)]])

# 天雷の陣: 空に重なる三つの陣から、続けざまに雷が落ちる
func thunder() -> void:
	var s := _stage(5.0); var k := s.k
	for i in 3: Fx.circle(s, Vector3(0, 34 + i * 17, 0), Vector3(0, 1, .2), (11 + i * 8) * k, THUNDER, .5 + i * .15, 2.2, [6, 8, 5][i])
	Fx.circle(s, _normal(s) * .8, _normal(s), 12 * k, THUNDER, .5, 2.4, 3)
	var steps := []; var n := int(6 * minf(k, 2))
	for i in n:
		var to := _disk(15 * k)
		steps.append([.8 if i == 0 else 1.0 / n, func(): _strike(s, to, 12, 1.6)])
	steps.append([.45, func(): _strike(s, Vector3.ZERO, 13 * k, 2.4 * k); g.progress.save()])
	Fx.script(s, steps)

func _strike(s: Stage, to: Vector3, r: float, wide: float) -> void:
	for i in 2 if wide > 1.5 else 1: Fx.bolt(s, Vector3(to.x * .3, 68, to.z * .3), to, wide, THUNDER, .4 if wide < 1.5 else .8, 5)
	Fx.burst(s, to, THUNDER, r * .7, .8); Fx.light(s, to + Vector3.UP * 12, THUNDER, 140, 8 * minf(wide, 2), .35)
	_shake(.5 * wide); _smite(s, to, r, false)

# --- 斬撃 ---
# 三日月: 飛ぶ斬撃。通り道をすべて断つ
func crescent() -> void:
	var s := _stage(2.5); var k := s.k; var from := s.to_local(g.cam.position)
	var to := Vector3.UP * 2; var way := (to - from).normalized(); var far := maxf(s.dist / BIG, 40) + 25; var r := 14.0 * k
	var tilt := Basis.looking_at(way, Vector3.UP if absf(way.y) < .95 else Vector3.RIGHT) * Basis(Vector3.BACK, [-1, 1].pick_random() * randf_range(.25, .6))
	for i in 4:   # 残像を引く
		var n := Fx.slash(s, from + way * 4, tilt, r * (1 - i * .07), MOON, 1.05, 1.0)
		n.visible = false
		Fx.flow(n, func(q): n.visible = true; n.position = from + way * (5 + far * q - i * 2.2 * q), .6, i * .035)
	Fx.slash(s, from + way * 3.5 + Vector3.DOWN * .3, tilt, 3.4, MOON, .4)
	Fx.light(s, from + way * 12, MOON, 50, 6, .6)
	_shake(.5)
	if s.p:
		var a := s.position + s.basis * from; var b := a + s.basis * way * far
		g.monsters.hit_line(a, b, 7 * k * BIG, 200 * k); m._break(s.p, m._between(a, b, 7 * k * BIG))
	else: _smite(s, Vector3.ZERO, 30 * k)
	Fx.script(s, [[.45, func(): Fx.burst(s, to, MOON, 7 * k, .7)]])

# 千華: 無数の斬光が標的を包み、一拍おいて花と散る
func bloom() -> void:
	var s := _stage(4.0); var k := s.k; var mid := Vector3.UP * 5 * k; var steps := []; var n := int(16 * minf(k, 2))
	_launch(s, PETAL, mid)
	Fx.circle(s, _normal(s) * .8, _normal(s), 13 * k, PETAL, .35, 1.0, 5)
	for i in n:
		steps.append([.12 if i == 0 else .85 / n, func():
			var b := Basis.from_euler(Vector3(randf_range(-1.2, 1.2), randf() * TAU, randf_range(-1.4, 1.4)))
			Fx.slash(s, mid + _disk(4 * k), b, randf_range(8, 14) * k, PETAL.lerp(Color(.8, .6, 1), randf() * .6), .42)
			if i % 3 == 0: _shake(.3)])
	steps.append([.42, func():   # 静寂のあと
		for i in 5: Fx.slash(s, mid, Basis.from_euler(Vector3(0, TAU * i / 5, .5)), 19 * k, PETAL, .7)
		Fx.burst(s, mid, PETAL, 13 * k, 1.2); Fx.motes(s, mid, PETAL, 150, 20 * k, 2.4, 0, .55 * k)
		_shake(1.1 * k); _smite(s, Vector3.ZERO, 22 * k)])
	Fx.script(s, steps)

# 空断ち: 遠くまで空間ごと断ち切る。裂け目が閉じるとき、すべてが砕ける
func sever() -> void:
	var s := _stage(5.0); var k := s.k; var half := clampf(s.dist / BIG * .85, 32, 150) * k; var tilt: float = randf_range(.12, .3) * [-1, 1].pick_random()
	var quad: Mesh = Fx._keep("quad", func(): return QuadMesh.new())
	var way := (s.to_local(g.cam.position) - Vector3.UP * half * .12).normalized()
	var high := half * .36; var c := Vector3.UP * half * .14
	var r := Fx.part(s, quad, "rift", VOID, {"aspect": half / high * 2})
	r.basis = Basis.looking_at(-way, Vector3.UP if absf(way.y) < .95 else Vector3.RIGHT) * Basis(Vector3.BACK, tilt) * Basis.from_scale(Vector3(half * 2, high, 1)); r.position = c
	var axis := r.basis.x.normalized()
	var line := Fx.ribbon(s, PackedVector3Array([c - axis * half * 1.6, c, c + axis * half * 1.6]), half * .012, VOID.lerp(Color.WHITE, .4), 1.2)
	Fx.flow(line, func(q): Fx.put(line, "k", q * 1.6); Fx.put(line, "fade", 1 - pow(q, 3)), .5).tween_callback(line.queue_free)
	Fx.put(r, "fade", 0.0); _shake(.2); _launch(s, VOID, c)
	Fx.flow(r, func(q):
		Fx.put(r, "fade", minf(q * 8, 1)); Fx.put(r, "wide", .75 * (smoothstep(0, .3, q) - smoothstep(.82, 1, q))), 1.7, .45).tween_callback(r.queue_free)
	Fx.script(s, [[.5, func(): _shake(.5); Fx.light(s, c, VOID, half * 2, 5, 1.6); Fx.motes(s, c, VOID, 90, -half * .5, 1.5, 0, half * .012)],
		[1.6, func():
			var n := int(half / 7)
			for i in range(-n, n + 1):
				var at := axis * i * 7.0
				if i % 3 == 0: Fx.burst(s, at + Vector3.UP * 2, VOID, half * .13, 1.0)
				_smite(s, Vector3(at.x, 0, at.z), 9 * k, false)
			_shake(1.6 * k); g.progress.save()]])

# --- 放出 ---
# 蒼穹砲: 光を溜め、陣を貫いて一直線に撃ち抜く
func cannon() -> void:
	var s := _stage(5.0); var k := s.k; var aim := func(): return (Vector3.UP * 1.5 - s.grip()).normalized()
	var size := k * (1.5 if g.mode == Game.Mode.FLY else 1.0)
	var hand := s.hand; var turned := func() -> Vector3: return hand.global_basis.inverse() * (s.global_basis * aim.call())
	var way: Vector3 = turned.call()
	for i in 3: Fx.circle(hand, way * (1.2 + i * 1.7) * size, way, [2.0, 3.0, 1.5][i] * size, AZURE, .35 + i * .2, 1.7 - i * .2, [6, 8, 5][i])
	var ball := Fx.orb(hand, Vector3.ZERO, AZURE); var glow := Fx.halo(hand, Vector3.ZERO, AZURE, 3 * size)
	Fx.motes(hand, Vector3.ZERO, AZURE, 90, -6 * size, .9, 0, .16 * size); Fx.light(s, s.grip(), AZURE, 40 * size, 3, 1.4)
	Fx.flow(ball, func(q): ball.scale = Vector3.ONE * size * (.1 + .75 * q * q + .05 * sin(q * 60)); Fx.put(glow, "col", Fx.tone(AZURE) * q), .95)
	Fx.script(s, [[1.0, func():
		var b := Fx.beam(s, AZURE); var end: Vector3 = aim.call() * 60 if not s.p else Vector3.ZERO
		_shake(1.4 * k)
		Fx.flow(s, func(q):
			var a := s.grip(); var reach := minf(q * 12, 1)
			Fx.span(b, a, a.lerp(Vector3.UP * 1.5 + end, reach), 1.9 * size * (1 + .12 * sin(q * 90)) * minf(q * 14, 1) * (1 - pow(q, 7)))
			ball.scale = Vector3.ONE * size * 1.1 * (1 - pow(q, 5)); g.shake = maxf(g.shake, .7 * (1 - q)), 1.5).tween_callback(func():
				for n in b + [ball, glow]: n.queue_free())
		if s.p: m._break(s.p, m._between(s.position + s.basis * s.grip(), s.position, 4 * k * BIG), false)
		Fx.script(s, [[.12, func(): Fx.burst(s, Vector3.UP, AZURE, 17 * k, 1.7); Fx.light(s, Vector3.UP * 10, AZURE, 160 * k, 10, 1.6); _smite(s, Vector3.ZERO, 16 * k)],
			[.45, func():
				Fx.burst(s, Vector3.UP, AZURE, 21 * k, 1.4)
				_crater(s, 12 * k)]])]])

# 光弾の雨: 背後に開いた小さな陣から、弧を描いて降りそそぐ
func barrage() -> void:
	var s := _stage(5.0); var k := s.k; var n := int(22 * minf(k, 2)); var steps := []; var a := s.grip()
	var size := 1.5 if g.mode == Game.Mode.FLY else 1.0
	var inv := s.hand.global_basis.orthonormalized().inverse()
	for i in 6: Fx.circle(s.hand, inv * (g.cam.global_basis * (Vector3((i - 2.5) * 2.5 - 1.5, 2.6 + .9 * cos((i - 2.5) * .9), -5) * size)), inv * g.cam.global_basis.z, 1.0 * size, JADE, .3 + i * .05, 1.8, 5)
	for i in n:
		steps.append([.5 if i == 0 else 1.25 / n, func():
			var from := s.to_local(s.hand.global_position + g.cam.global_basis * (Vector3((i % 6 - 2.5) * 2.5 - 1.5, 2.6, -5) * size * BIG))
			var to := _disk(14 * k); var pts := PackedVector3Array(); var bend := Vector3(randf_range(-1, 1) * .45, randf_range(.12, .5), 0) * from.length()
			for j in 25: pts.append(from.bezier_interpolate(from + bend, to + bend * .7 + Vector3.UP * 6, to, j / 24.0))
			var r := Fx.ribbon(s, pts, .42 * size, JADE, .4); var h := Fx.halo(s, from, JADE * 1.4, 1.3 * size)
			Fx.flow(r, func(q):
				Fx.put(r, "k", q * 1.4); h.position = pts[mini(int(q * 1.4 * 24), 24)]; h.visible = q < .7, .8).tween_callback(func(): r.queue_free(); h.queue_free())
			Fx.script(s, [[.56, func(): Fx.burst(s, to, JADE, 3 * k, .6); _shake(.3); _smite(s, to, 4 * k, false)]])])
	steps.append([.7, g.progress.save])
	Fx.script(s, steps)

# 黒陽: 光を呑む黒い太陽が、あたりを吸い上げてから爆ぜる
func black_sun() -> void:
	var s := _stage(6.0); var k := s.k; var c := Vector3.UP * 17 * k; var r := 5.0 * k
	_launch(s, DUSK, c)
	Fx.circle(s, _normal(s) * .8, _normal(s), 20 * k, DUSK, .6, 2.0, 8)
	var hole := MeshInstance3D.new(); hole.mesh = Fx._keep("ball", func(): return Shape.ball(1, 2, 64))
	var black := StandardMaterial3D.new(); black.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; black.albedo_color = Color.BLACK; black.disable_fog = true
	hole.material_override = black; hole.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; hole.position = c; s.add_child(hole)
	var rim := Fx.orb(s, c, DUSK, 1.0); var glow := Fx.halo(s, c, DUSK, r * 3.2)
	var disk := MeshInstance3D.new(); disk.mesh = Fx._keep("plate", func(): var q := PlaneMesh.new(); q.size = Vector2.ONE; return q)
	disk.material_override = Shape.shader("disk"); disk.cast_shadow = hole.cast_shadow; disk.position = c; s.add_child(disk)
	for i in 3: Fx.script(s, [[i * .55 + .01, func(): Fx.motes(s, c, DUSK, 90, -r * 5, 1.1, 0, .35 * k)]])
	Fx.flow(s, func(q):
		var size := r * (1 - pow(1 - minf(q * 2.2, 1), 3)) * (1.0 if q < .9 else maxf((1 - q) * 10, .02))
		hole.scale = Vector3.ONE * size; rim.scale = Vector3.ONE * size * 1.14; disk.basis = Basis(Vector3(1, 0, .3).normalized(), .38) * Basis(Vector3.UP, q * 5) * Basis.from_scale(Vector3.ONE * size * 6)
		glow.scale = Vector3.ONE * maxf(size, .01) * 6; g.shake = maxf(g.shake, q * .5), 2.2)
	if s.p:
		var things := s.p.things_near(s.position, 26 * k * BIG).filter(func(f): return not s.p.scars.has(f.id))
		Fx.script(s, [[.7, func(): _lift(s, things, c)]])
	Fx.script(s, [[2.25, func():
		for n in [hole, rim, disk, glow]: n.queue_free()
		Fx.burst(s, c * .5, DUSK, 26 * k, 2.0); Fx.burst(s, c * .5, Color(1, .75, .5), 14 * k, 1.1); m._ring(s, Vector3.UP, DUSK, 70 * k, 1.4)
		_shake(2.2 * k)
		_smite(s, Vector3.ZERO, 28 * k); _crater(s, 26 * k)]])

# 壊れたものが渦を巻いて吸い上げられる
func _lift(s: Stage, things: Array, c: Vector3) -> void:
	for i in things.size():
		var f: Fragile = things[i]
		if s.p.scars.has(f.id): continue
		s.p.set_broken(f, true)
		if i >= 28: continue
		var n := MeshInstance3D.new(); n.mesh = f.mesh(); s.add_child(n)
		var at := s.transform.affine_inverse() * f.xf; var spin := Vector3(randf(), randf(), randf()).normalized(); var turn := randf_range(3, 7)
		Fx.flow(n, func(q):
			var out: Vector3 = (at.origin - Vector3(0, at.origin.y, 0)).rotated(Vector3.UP, q * q * 4) * (1 - q * q)
			n.transform = Transform3D(Basis(spin, q * q * turn) * at.basis * maxf(1 - q * q * .97, .03), out + Vector3.UP * lerpf(at.origin.y, c.y, q * q)), randf_range(.9, 1.4)).tween_callback(n.queue_free)

# --- 体術 --- 魔力に頼らない技
# 鉄拳: 拳の衝撃だけで正面を砕く
func fist() -> void:
	var s := _stage(2.5); var k := s.k; var from := s.grip(); var way := (Vector3.UP * 2 - from).normalized(); var tilt := Basis.looking_at(way, Vector3.UP if absf(way.y) < .95 else Vector3.RIGHT) * Basis(Vector3.RIGHT, PI / 2)
	_shake(1.2 * k)
	for i in 5:   # 拳圧の輪が広がりながら飛ぶ
		var o := TorusMesh.new(); o.inner_radius = .82; o.outer_radius = 1; var n := Magic._glow(o, Color(1, .95, .85), 1); s.add_child(n)
		Fx.flow(n, func(q): n.transform = Transform3D(tilt.scaled(Vector3.ONE * (1.5 + (5 + i * 2.5) * k * q)), from + way * (3 + (s.dist / BIG + 12) * q * (1 - i * .13))); Magic._fade(n, pow(1 - q, 1.5)), .45, i * .04).tween_callback(n.queue_free)
	Fx.script(s, [[.22, func():
		Fx.burst(s, Vector3.UP * 2, Color(1, .9, .75), 12 * k, .9); m._ring(s, _normal(s) * .5, Color(1, .9, .75), 26 * k, .8)
		if s.p: m._dust(s.p, s.position, Color(.4, .36, .32), 70, 20 * k * BIG, 2.0)
		_shake(1.4 * k); _smite(s, Vector3.ZERO, 20 * k)
		if s.p: g.monsters.hit_near(s.position, 20 * k * BIG, 90 * k)]])

# 地裂: 踏み込んだ足元から岩の牙が列をなして突き上げる
func fangs() -> void:
	var s := _stage(4.5); var k := s.k; var from := s.to_local(g.cam.position); from.y = 0; var n := 14
	var way := (-from).normalized() if from.length() > 1 else Vector3.FORWARD; var step := (from.length() + 30) / n
	_shake(1.0)
	var rock: Mesh = Fx._keep("fang", func(): return Flora.rock(Color(.3, .27, .25), 4))
	var steps := []
	for i in n:
		steps.append([.07, func():
			var at := from + way * step * (i + 1.5) + way.cross(Vector3.UP) * randf_range(-2, 2)
			at = _floor(s, at)
			var f := MeshInstance3D.new(); f.mesh = rock; s.add_child(f); var high := randf_range(9, 15) * k * (.6 + .4 * float(i) / n)
			var b := Basis.from_euler(Vector3(randf_range(-.25, .25), randf() * TAU, randf_range(-.25, .25)))
			Fx.flow(f, func(q): var up := 1 - pow(1 - minf(q * 6, 1), 3); f.transform = Transform3D(b.scaled(Vector3(.9 * high * .3, high * up * (1 - smoothstep(.75, 1, q)), .9 * high * .3)), at - Vector3.UP * .5), 3.0).tween_callback(f.queue_free)
			if s.p: m._dust(s.p, s.position + s.basis * at, Color(.4, .36, .32), 20, 12 * BIG, 1.2)
			_shake(.5); _smite(s, at, 9 * k, false)])
	steps.append([.3, g.progress.save])
	Fx.script(s, steps)

# --- 秘術 ---
# 竜の息吹: 膨らみながら転がる火球の群れ
func breath() -> void:
	var s := _stage(4.0); var k := s.k; var from := s.grip(); var steps := []
	for i in 7:
		steps.append([.35 if i == 0 else .09, func():
			var to := _disk(7 * k) + Vector3.UP * 3; var o := Fx.orb(s, from, FIRE); var h := Fx.halo(s, from, FIRE, 3)
			_shake(.3)
			Fx.flow(o, func(q): o.position = from.lerp(to, q) + Vector3.UP * sin(q * PI) * 4; h.position = o.position; o.scale = Vector3.ONE * (.6 + 4.5 * k * q); h.scale = o.scale * 4, .55).tween_callback(func():
				o.queue_free(); h.queue_free(); Fx.burst(s, to, FIRE, 9 * k, 1.1); _shake(.7 * k); _smite(s, to, 9 * k, false))])
	steps.append([1.2, g.progress.save])
	Fx.script(s, steps)

# 水蛇: 渦を巻く水の大蛇が標的に巻きつき、弾ける
func serpent() -> void:
	var s := _stage(4.5); var k := s.k; var from := s.grip(); var pts := PackedVector3Array(); var n := 70
	for i in n + 1:
		var q := float(i) / n; var c := from.lerp(Vector3.UP * 4, minf(q * 1.5, 1)); var coil := smoothstep(.5, .75, q) * 9 * k; var a := q * 26
		pts.append(c + Vector3(cos(a), 0, sin(a)) * (2.5 * sin(q * PI) + coil) + Vector3.UP * (sin(a * .7) * 2 + coil * (q - .66) * 4))
	for w in [[2.6, AZURE, .5], [1.1, Color(.7, .95, 1), .35]]:
		var r := Fx.ribbon(s, pts, w[0] * k, w[1], w[2])
		Fx.flow(r, func(q): Fx.put(r, "k", q * 1.5), 2.0).tween_callback(r.queue_free)
	Fx.light(s, Vector3.UP * 8, AZURE, 90, 5, 2.4)
	Fx.script(s, [[1.9, func():
		Fx.burst(s, Vector3.UP * 4, AZURE, 18 * k, 1.5); Fx.motes(s, Vector3.UP * 4, Color(.6, .9, 1), 140, 22 * k, 2.0, 0, .5 * k)
		if s.p: m._dust(s.p, s.position, Color(.5, .75, .9), 90, 22 * k * BIG, 2.2)
		_shake(1.5 * k); _smite(s, Vector3.ZERO, 17 * k); g.monsters.hit_near(s.position, 17 * k * BIG, 60 * k)]])

# 封域: 闇の帳が一帯を閉ざし、中の敵は動けないまま斬られ続ける
func ward() -> void:
	var s := _stage(6.5); var k := s.k; var r := 22.0 * k
	_launch(s, VOID)
	Fx.circle(s, _normal(s) * .8, _normal(s), r, VOID, .8, 4.6, 8); Fx.circle(s, _normal(s) * 1.2, _normal(s), r * .55, DUSK, .6, 4.8, 5)
	var veil := Fx.orb(s, Vector3.ZERO, VOID.darkened(.5), 1.0)
	Fx.flow(veil, func(q): veil.scale = Vector3.ONE * r * (1 - pow(1 - minf(q * 4, 1), 3)); Fx.put(veil, "fade", 1 - smoothstep(.88, 1, q)), 6.0)
	Fx.light(s, Vector3.UP * 6, VOID, r * 3, 4, 6.0)
	var w := s.position; var inside := func() -> Array: return g.monsters.list.filter(func(f): return f.dying < 0 and f.pos.distance_to(w) < r * BIG + f.big()) if s.p else []
	var steps := []
	for i in 9:
		steps.append([.9 if i == 0 else .5, func():
			for f in inside.call(): f.held = .7
			for j in 4: Fx.slash(s, _disk(r * .6) + Vector3.UP * randf_range(2, 9), Basis.from_euler(Vector3(randf_range(-1.2, 1.2), randf() * TAU, randf_range(-1.4, 1.4))), randf_range(9, 16) * k, VOID.lerp(Color.WHITE, randf() * .5), .4)
			_shake(.4); _smite(s, Vector3.ZERO, r, false)])
	steps.append([.5, func():
		Fx.burst(s, Vector3.UP * 3, VOID, r * 1.1, 1.6); _shake(1.8 * k); _smite(s, Vector3.ZERO, r)])
	Fx.script(s, steps)

# --- 大技 ---
# 灼天落日: 頭上に育てた火の太陽を投げ落とす
func sunfall() -> void:
	var s := _stage(6.0); var k := s.k; var from := s.grip() + Vector3.UP * 14; var r := 9.0 * k
	var ball := Fx.orb(s, from, FIRE); var rim := Fx.orb(s, from, GOLD, 1.0); var glow := Fx.halo(s, from, FIRE, r)
	Fx.motes(s, from, FIRE, 120, -r * 3, 1.2, 0, .4 * k)
	Fx.flow(s, func(q):
		var grow := minf(q / .5, 1); var fly := smoothstep(.55, 1, q); var at := from.lerp(Vector3.UP * r * .6, fly * fly)
		ball.position = at; rim.position = at; glow.position = at
		ball.scale = Vector3.ONE * r * maxf(grow, .01); rim.scale = ball.scale * 1.12; glow.scale = ball.scale * 6; g.shake = maxf(g.shake, q * .6), 2.4).tween_callback(func():
			for n in [ball, rim, glow]: n.queue_free()
			Fx.burst(s, Vector3.UP * 3, FIRE, 34 * k, 2.2); Fx.burst(s, Vector3.UP * 3, GOLD, 20 * k, 1.3); m._ring(s, Vector3.UP * 1.5, FIRE, 90 * k, 1.6)
			if s.p: m._dust(s.p, s.position, Color(.3, .25, .22), 120, 40 * k * BIG, 3.0)
			_shake(2.6); _smite(s, Vector3.ZERO, 34 * k); _crater(s, 30 * k))

# 万雷天墜: 天から一本の巨大な雷の柱。まわりに稲妻が踊る
func judgment() -> void:
	var s := _stage(5.0); var k := s.k; var high := 150.0
	Fx.circle(s, Vector3(0, high, 0), Vector3.UP, 30 * k, THUNDER, .7, 2.0, 8); Fx.circle(s, _normal(s) * .8, _normal(s), 24 * k, THUNDER, .6, 2.2, 6)
	Fx.script(s, [[.9, func():
		var b := Fx.beam(s, THUNDER)
		Fx.flow(s, func(q):
			Fx.span(b, Vector3.UP * high, Vector3.UP * high * (1 - minf(q * 8, 1)), 13 * k * (1 + .1 * sin(q * 80)) * (1 - pow(q, 4)))
			for n in b: Fx.put(n, "fade", 1 - pow(q, 4)), 1.6).tween_callback(func(): for n in b: n.queue_free())
		for i in 8: Fx.bolt(s, Vector3(0, high, 0), _disk(30 * k), 1.6, THUNDER, .9, 3)
		Fx.burst(s, Vector3.UP, THUNDER, 30 * k, 1.8); Fx.light(s, Vector3.UP * 20, THUNDER, 300 * k, 12, 1.6)
		_shake(2.4); _smite(s, Vector3.ZERO, 28 * k); _crater(s, 16 * k)]])

# 氷獄絶界: 氷の牙が一面に突き上げ、中の敵を凍りつかせる
func glacier() -> void:
	var s := _stage(6.0); var k := s.k; var r := 26.0 * k
	_launch(s, MOON); Fx.circle(s, _normal(s) * .8, _normal(s), r, MOON, .6, 3.5, 6)
	var ice: Mesh = Fx._keep("ice", func(): return Flora.rock(Color(.6, .85, 1), 7))
	Fx.script(s, [[.7, func():
		for i in 22:
			var at := _floor(s, _disk(r)); var f := MeshInstance3D.new(); f.mesh = ice; s.add_child(f); var high := randf_range(14, 30) * k * (1 - Vector2(at.x, at.z).length() / r * .6)
			var b := Basis.from_euler(Vector3(randf_range(-.3, .3), randf() * TAU, randf_range(-.3, .3)))
			Fx.flow(f, func(q): var up := 1 - pow(1 - minf(q * 8, 1), 3); f.transform = Transform3D(b.scaled(Vector3(high * .22, high * up * (1 - smoothstep(.8, 1, q)), high * .22)), at - Vector3.UP), 4.5).tween_callback(f.queue_free)
		Fx.burst(s, Vector3.UP * 4, MOON, r, 1.6); Fx.motes(s, Vector3.UP * 4, Color(.8, .95, 1), 150, r, 2.5, 0, .5 * k)
		if s.p:
			for f in g.monsters.list: if f.pos.distance_to(s.position) < r * BIG + f.big(): f.held = 4.5
		_shake(2.0); _smite(s, Vector3.ZERO, r)]])

# 天崩地裂: 衝撃の輪が幾重にも広がり、一帯が陥没する
func cataclysm() -> void:
	var s := _stage(4.0); var k := s.k
	_launch(s, GOLD)
	Fx.script(s, [[.35, func():
		for i in 4: Fx.script(s, [[i * .18 + .01, func(): m._ring(s, _normal(s) * (1.1 + i), GOLD.lerp(Color.WHITE, .3), (30 + i * 16) * k, 1.2); _shake(1.5)]])
		Fx.burst(s, Vector3.UP * 2, GOLD, 26 * k, 1.6)
		if s.p: m._dust(s.p, s.position, Color(.4, .36, .32), 150, 45 * k * BIG, 3.0)
		_smite(s, Vector3.ZERO, 40 * k); _crater(s, 34 * k)]])

# 暴嵐竜巻: 天まで届く竜巻が的を呑み、巻き上げる
func tornado() -> void:
	var s := _stage(6.0); var k := s.k; var high := 110.0 * k
	_launch(s, JADE)
	for j in 5:
		var pts := PackedVector3Array()
		for i in 81: var q := i / 80.0; var a := q * 30 + j * TAU / 5; pts.append(Vector3(cos(a), 0, sin(a)) * (3 + 16 * q * q) * k + Vector3.UP * high * q)
		var r := Fx.ribbon(s, pts, 1.6 * k, JADE.lerp(Color.WHITE, j * .12), .5)
		Fx.flow(r, func(q): Fx.put(r, "k", fmod(q * 4, 1.5)); r.rotation.y = q * 20, 4.5, j * .1).tween_callback(r.queue_free)
	Fx.motes(s, Vector3.UP, JADE, 150, 14 * k, 4.0, high, .6 * k)
	if s.p: _lift(s, s.p.things_near(s.position, 22 * k * BIG).filter(func(f): return not s.p.scars.has(f.id)), Vector3.UP * high * .6)
	var steps := []
	for i in 8: steps.append([.5, func(): _shake(.8); _smite(s, Vector3.ZERO, 20 * k, false)])
	steps.append([.3, g.progress.save])
	Fx.script(s, steps)

# 瞬影連撃: 狙った敵の懐へ瞬時に踏み込み、目にも止まらぬ連撃を叩き込む
func flurry() -> Variant:
	var f := g.monsters.ahead(m._eye(), m._look(), FAR) if g.mode == Game.Mode.WALK and g.near else null
	if not f: return "踏み込む相手がいない (徒歩で敵を視線に入れる)"
	return func():
		if not is_instance_valid(f) or f.dying >= 0: return
		var p := g.near; var k := m.power; var up := f.pos.normalized(); var me := g.walker.pos - p.position
		var side := (me - f.pos).slide(up).normalized(); var d := (f.pos + side * (f.big() * 1.6 + 4)).normalized()
		m._dust(p, me, Color(.8, .9, 1.2), 24, 6, .6)
		g.walker.pos = p.position + d * (p.R + p.wade(d)); g.walker.vel = Vector3.ZERO; g.walker.facing = -side; g.walker.pitch = clampf(atan2(f.big() * .9, f.big() * 1.6 + 4), 0, 1.2); g.hud.flash = .3
		var steps := []
		for i in 8:
			steps.append([.09, func():
				if not is_instance_valid(f) or f.dying >= 0: return
				var at := f.heart() + Vector3(randf() - .5, randf() - .5, randf() - .5) * f.big()
				Fx.slash(p, at, Basis.from_euler(Vector3(randf_range(-1.2, 1.2), randf() * TAU, randf_range(-1.4, 1.4))), (3 + f.big()) * k, [MOON, GOLD, Color.WHITE].pick_random(), .25)
				_shake(.5); g.monsters.hit_near(f.heart(), 1, 40 * k)])
		steps.append([.15, func():
			if is_instance_valid(f): Fx.burst(p, f.heart(), GOLD, (4 + f.big() * 2) * k, .9); _shake(1.6); g.monsters.hit_near(f.heart(), f.big() * 2, 120 * k)])
		Fx.script(f, steps)

# 巨神鉄槌: 天から光の鉄槌が落ち、一帯を叩き潰す
func hammer() -> void:
	var s := _stage(5.0); var k := s.k; var w := 13.0 * k; var high := 160.0
	Fx.circle(s, _normal(s) * .8, _normal(s), w * 1.6, GOLD, .5, 1.2, 4); _launch(s, GOLD)
	var box := BoxMesh.new(); box.size = Vector3(1, 1, 1)
	var head := Magic._glow(box, GOLD, .85); var shaft := Magic._glow(box, GOLD.lerp(Color.WHITE, .4), .6); s.add_child(head); s.add_child(shaft)
	Fx.flow(s, func(q):
		var y := lerpf(high, w * .5, pow(minf(q / .55, 1), 3))
		head.transform = Transform3D(Basis.from_scale(Vector3(w * 2, w, w * 1.4)), Vector3.UP * y); shaft.transform = Transform3D(Basis.from_scale(Vector3(w * .35, high, w * .35)), Vector3.UP * (y + high * .5))
		Magic._fade(head, .85 * (1 - smoothstep(.75, 1, q))); Magic._fade(shaft, .6 * (1 - smoothstep(.75, 1, q))), 1.6).tween_callback(func(): head.queue_free(); shaft.queue_free())
	Fx.script(s, [[.9, func():
		Fx.burst(s, Vector3.UP * 2, GOLD, 30 * k, 1.8); for i in 3: m._ring(s, _normal(s) * (1.1 + i), GOLD, (40 + i * 25) * k, 1.0 + i * .2)
		if s.p: m._dust(s.p, s.position, Color(.4, .36, .32), 140, 45 * k * BIG, 3.0)
		_shake(2.8); _smite(s, Vector3.ZERO, 30 * k); if s.p: g.monsters.hit_near(s.position, 30 * k * BIG, 140 * k)
		_crater(s, 24 * k)]])

# 万剣降臨: 天に並んだ光の剣が次々に降って突き立ち、最後にまとめて爆ぜる
func blades() -> void:
	var s := _stage(4.0); var k := s.k; var r := 22.0 * k; var long := 26.0 * k
	Fx.circle(s, _normal(s) * .8, _normal(s), r * 1.2, THUNDER, .5, 1.8, 8); _launch(s, THUNDER)
	var box := BoxMesh.new(); var swords := []
	for i in 14:
		var a := i * 2.4; var at := Vector3(cos(a), 0, sin(a)) * r * sqrt((i + .5) / 14.0)   # 渦に並べると、円の中にむらなく散る
		var b := Magic._glow(box, THUNDER.lerp(Color.WHITE, .5), .9); s.add_child(b); swords.append(b)
		b.scale = Vector3(.9 * k, long, .25 * k); b.position = at + Vector3.UP * 150; b.rotation.y = a
		Fx.flow(b, func(q): b.position = at + Vector3.UP * lerpf(150, long * .4, q * q * q), .4, .3 + i * .07).tween_callback(func():
			Fx.burst(s, at + Vector3.UP * 2, THUNDER, 7 * k, .5); m._ring(s, at + _normal(s), THUNDER, 9 * k, .5); _shake(.6)
			if s.p: g.monsters.hit_near(s.position, r * BIG, 12 * k))
	Fx.script(s, [[2.1, func():
		for b in swords: b.queue_free()
		Fx.burst(s, Vector3.UP * 3, THUNDER, 26 * k, 1.5); for i in 3: m._ring(s, _normal(s) * (1.1 + i), THUNDER if i != 1 else Color.WHITE, (34 + i * 22) * k, .9 + i * .2)
		if s.p: m._dust(s.p, s.position, Color(.4, .36, .32), 110, 36 * k * BIG, 2.6)
		_shake(2.4); _smite(s, Vector3.ZERO, r); if s.p: g.monsters.hit_near(s.position, r * BIG, 100 * k)
		_crater(s, 16 * k)]])

# 天断大刃: 身の丈をはるかに超える光の大刃で、見渡すかぎりを横一文字に薙ぐ
func sweep() -> void:
	var s := _stage(3.0); var k := s.k; var from := s.to_local(g.cam.position); from.y = 3
	var way := (-from).normalized() if Vector2(from.x, from.z).length() > 1 else Vector3.FORWARD; way.y = 0; way = way.normalized()
	var r := maxf(Vector2(from.x, from.z).length() * 1.25, 45.0) * minf(k, 2.5) / 2
	for i in 3:
		var n := Fx.slash(s, from, Basis.looking_at(way, Vector3.UP), r * (1 - i * .06), [MOON, Color.WHITE, AZURE][i], .7, 1.0)
		Fx.flow(n, func(q): n.basis = (Basis(Vector3.UP, lerpf(1.3, -1.3, q)) * Basis.looking_at(way, Vector3.UP)).scaled(Vector3.ONE * r * (1 - i * .06)), .45, i * .04)
	Fx.light(s, from + way * r * .5, MOON, r * 3, 8, .6)
	_shake(1.4)
	var steps := []
	for i in 9:
		steps.append([.05, func():
			var at := from + way.rotated(Vector3.UP, lerpf(1.2, -1.2, i / 8.0)) * r * .85; at.y = 0
			Fx.burst(s, _floor(s, at) + Vector3.UP * 2, MOON, 9 * k, .7); _smite(s, at, 13 * k, false); _smite(s, from.lerp(at, .5) * Vector3(1, 0, 1), 11 * k, false)])
	steps.append([.3, g.progress.save])
	Fx.script(s, steps)

# 千樹縛鎖: 大地から光る巨木の根が噴き上がり、一帯の敵を絡め取って締め上げる
func roots() -> void:
	var s := _stage(5.5); var k := s.k; var high := 55.0 * k; var r := 24.0 * k
	_launch(s, JADE); Fx.circle(s, _normal(s) * .8, _normal(s), r, JADE, .5, 4.0, 7)
	for j in 10:
		var a0 := j * TAU / 10 + randf() * .4; var r0 := randf_range(.3, 1) * r; var turn := randf_range(1.5, 3.2) * (1 if j % 2 == 0 else -1); var top := randf_range(.6, 1) * high; var pts := PackedVector3Array()
		for i in 41: var q := i / 40.0; var a := a0 + q * turn; pts.append(Vector3(cos(a), 0, sin(a)) * r0 * (1 - q * .8) + Vector3.UP * top * q)
		var rb := Fx.ribbon(s, pts, 3.4 * k, JADE.lerp(Color(.9, .75, .35), j % 3 * .3), 2.0)
		Fx.flow(rb, func(q): Fx.put(rb, "k", minf(q * 3.5, 1.2)); Fx.put(rb, "fade", 1 - smoothstep(.8, 1, q)), 4.5, j * .07).tween_callback(rb.queue_free)
	Fx.motes(s, Vector3.UP, JADE, 160, r, 4.0, high * .5, .5 * k); Fx.light(s, Vector3.UP * 12, JADE, 140 * k, 6, 4.0)
	if s.p: m._dust(s.p, s.position, Color(.3, .26, .2), 80, r * BIG, 2.0)
	var steps := [[.3, func():
		_shake(1.6); _smite(s, Vector3.ZERO, r)
		for f in g.monsters.list: if s.p and f.pos.distance_to(s.position) < r * BIG + f.big(): f.held = 5.0]]
	for i in 6: steps.append([.6, func(): _shake(.5); if s.p: g.monsters.hit_near(s.position, r * BIG, 45 * k)])   # 締め上げる
	steps.append([.3, func(): Fx.burst(s, Vector3.UP * 6, JADE, r * 1.2, 1.4); _shake(1.8); if s.p: g.monsters.hit_near(s.position, r * BIG, 120 * k)])
	steps.append([.2, g.progress.save])
	Fx.script(s, steps)

# 時空断層: 時の流れそのものを裂く。裂け目の内側だけ時が千倍の速さで過ぎ、何もかもが風化する
func rift() -> void:
	var s := _stage(4.5); var k := s.k; var r := 20.0 * k; var high := 70.0 * k
	_launch(s, MOON)
	var b := Fx.beam(s, MOON)   # 裂け目: 天まで届く光の柱。中に入っていても見える
	Fx.flow(s, func(q):
		Fx.span(b, Vector3.ZERO, Vector3.UP * high * minf(q * 8, 1), r * .55 * (1 + .08 * sin(q * 60)) * (1 - pow(q, 6)))
		for n in b: Fx.put(n, "fade", .7 * (1 - pow(q, 5))), 3.6).tween_callback(func(): for n in b: n.queue_free())
	Fx.light(s, Vector3.UP * 10, MOON, 160 * k, 7, 3.4)
	var steps := []
	for i in 10: steps.append([.3, func():
		_shake(.6); Fx.motes(s, Vector3.UP * 3, Color(.8, .8, .75), 40, r, .8, 0, .3 * k); _smite(s, Vector3.ZERO, r * (.4 + i * .06), false)
		Fx.slash(s, Vector3(randf() - .5, 0, randf() - .5) * r + Vector3.UP * high * randf_range(.15, .5), Basis(Vector3.UP, randf() * TAU) * Basis(Vector3.RIGHT, PI / 2 + randf_range(-.4, .4)), high * randf_range(.25, .45), [MOON, Color.WHITE].pick_random(), .4, .5)])
	steps.append([.3, func(): Fx.burst(s, Vector3.UP * 3, Color.WHITE, r * 1.5, 1.2); _shake(2.2); _smite(s, Vector3.ZERO, r); if s.p: g.monsters.hit_near(s.position, r * BIG, 160 * k)])
	Fx.script(s, steps)
