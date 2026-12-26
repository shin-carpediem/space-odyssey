class_name Arcana
# 見栄えのする破壊の大技。魔法の追加は magic.gd の spells に1行と、ここに振り付けの関数を1つ。
const FAR := 320.0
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
		if at == Vector3.INF: at = eye + look * 90   # 空へ向けたら、空中で
		var aim := g.monsters.ahead(eye, look, FAR)   # 敵がいれば、その足元へ
		if aim: at = aim.pos.normalized() * (s.p.R + s.p.ground(aim.pos.normalized()))
		if g.on_foot() and not aim and at.distance_to(eye) < 16:   # 足元では自分が光に埋もれるので、少し先へ
			var d := (eye + g.walker.facing.slide(up).normalized() * 16).normalized()
			at = d * (s.p.R + s.p.ground(d))
		s.position = at; up = at.normalized(); s.dist = eye.distance_to(at)
		s.p.add_child(s)
	else:
		s.position = s.foe.position if s.foe else g.cam.position + look * 220
		s.dist = g.cam.position.distance_to(s.position)
		g.world.add_child(s)
	var ahead := look.slide(up)
	if ahead.length() < .05: ahead = up.cross(Vector3(.3, .8, .5))
	s.basis = Basis.looking_at(ahead.normalized(), up)
	s.hand = Node3D.new()
	if g.mode == Game.Mode.FLY:   # 船が動いても、光は船首から伸びる
		g.ship.add_child(s.hand); s.hand.position = Vector3(0, 3.2, -15)
		s.tree_exited.connect(s.hand.queue_free)
	else:
		s.add_child(s.hand); s.hand.global_position = g.cam.position + g.cam.basis * Vector3(1.5, -.55, -4.5)
	Fx.script(s, [[sec, s.queue_free]])
	return s

# at(s の中の位置)から r 以内を壊す。海賊にも当たる
func _smite(s: Stage, at: Vector3, r: float, save := true) -> void:
	var w := s.position + s.basis * at
	if s.p:
		m._break(s.p, s.p.things_near(w, r).filter(func(f): return not s.p.scars.has(f.id)), save)
		g.fauna.scatter(w, r * 4); g.monsters.hit_near(w, r, 70 * s.k)
	else:
		for e in g.combat.pirates.duplicate():
			if e == s.foe or e.position.distance_to(w) < r + 12: g.combat.strike(e, 90 * s.k)

# 大地をえぐる。遺構のそばと空中では何も起きない
func _crater(s: Stage, r: float) -> void:
	if not s.p or s.p != g.near: return
	var up := s.position.normalized()
	if absf(s.position.length() - s.p.R - s.p.ground(up)) > 4 or (s.p.ruin and s.position.distance_to(s.p.ruin.position) < r * 3): return
	s.p.dig(s.position, r, r * .28)
	if g.on_foot(): g.settle_ship()
	g.progress.save()

func _normal(s: Stage) -> Vector3: return s.basis.inverse() * s.p.normal_at(s.position.normalized()) if s.p else Vector3.UP
func _boom(sound: String, shake: float) -> void: g.sfx.play(sound); g.shake = maxf(g.shake, shake)
static func _disk(r: float) -> Vector3: return Vector3(0, 0, sqrt(randf()) * r).rotated(Vector3.UP, randf() * TAU)

# --- 魔法陣 ---
# 流星の陣: 空の大きな陣から、光の槍が降りそそぐ
func rain() -> void:
	var s := _stage(5.0); var k := s.k; var high := 58.0
	g.sfx.play("sigil")
	Fx.circle(s, Vector3(0, high, 0), Vector3(0, 1, .25), 34 * k, GOLD, .7, 2.0, 8)
	Fx.circle(s, Vector3(0, high + 14, 4), Vector3(0, 1, .25), 19 * k, GOLD, .9, 1.7, 5)
	Fx.circle(s, _normal(s) * .8, _normal(s), 17 * k, GOLD, .5, 2.1, 6)
	Fx.light(s, Vector3(0, high * .5, 0), GOLD, 120, 3, 3.0)
	var steps := []
	for i in int(18 * k): steps.append([.75 if i == 0 else 1.5 / (18 * k), _lance.bind(s, high, _disk(21 * k))])
	steps.append([.5, g.progress.save])
	Fx.script(s, steps)

func _lance(s: Stage, high: float, to: Vector3) -> void:
	if s.p:   # 斜面でも地面に刺さるように
		var d := (s.position + s.basis * to).normalized()
		to = s.basis.inverse() * (d * (s.p.R + s.p.ground(d)) - s.position)
	var from := Vector3(to.x * .8, high - to.z * .2, to.z * .8 + 3); var r := Fx.ribbon(s, PackedVector3Array([from, from.lerp(to, .5), to]), 1.9, GOLD, .55)
	Fx.flow(r, func(q): Fx.put(r, "k", q * 1.5), .3).tween_callback(r.queue_free)
	Fx.script(s, [[.2, func():
		Fx.burst(s, to, GOLD, 4.5, .7); _boom("spark", .35); _smite(s, to, 7, false)]])

# 紅蓮の柱: 足元に陣が開き、炎が天へ噴き上がる
func pillar() -> void:
	var s := _stage(5.0); var k := s.k; var up := _normal(s)
	g.sfx.play("sigil")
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
		if s.p: m._dust(s.p, s.position, Color(.16, .13, .12), 60, 26 * k, 2.6)
		_boom("beam", 1.3 * k); g.sfx.play("boom")
		_smite(s, Vector3.ZERO, 14 * k)
		if k > 1: _crater(s, 20)]])

# 天雷の陣: 空に重なる三つの陣から、続けざまに雷が落ちる
func thunder() -> void:
	var s := _stage(5.0); var k := s.k
	g.sfx.play("sigil")
	for i in 3: Fx.circle(s, Vector3(0, 34 + i * 17, 0), Vector3(0, 1, .2), (11 + i * 8) * k, THUNDER, .5 + i * .15, 2.2, [6, 8, 5][i])
	Fx.circle(s, _normal(s) * .8, _normal(s), 12 * k, THUNDER, .5, 2.4, 3)
	var steps := []; var n := int(6 * k)
	for i in n:
		var to := _disk(15 * k)
		steps.append([.8 if i == 0 else 1.0 / n, func(): _strike(s, to, 7, 1.0)])
	steps.append([.45, func(): _strike(s, Vector3.ZERO, 13 * k, 2.4 * k); g.progress.save()])
	Fx.script(s, steps)

func _strike(s: Stage, to: Vector3, r: float, wide: float) -> void:
	for i in 2 if wide > 1.5 else 1: Fx.bolt(s, Vector3(to.x * .3, 68, to.z * .3), to, wide, THUNDER, .4 if wide < 1.5 else .8, 5)
	Fx.burst(s, to, THUNDER, r * .7, .8); Fx.light(s, to + Vector3.UP * 12, THUNDER, 140, 8 * minf(wide, 2), .35)
	_boom("thunder", .5 * wide); _smite(s, to, r, false)

# --- 斬撃 ---
# 三日月: 飛ぶ斬撃。通り道をすべて断つ
func crescent() -> void:
	var s := _stage(2.5); var k := s.k; var from := s.to_local(g.cam.position)
	var to := Vector3.UP * 2; var way := (to - from).normalized(); var far := maxf(s.dist, 40) + 25; var r := 6.5 * k
	var tilt := Basis.looking_at(way, Vector3.UP if absf(way.y) < .95 else Vector3.RIGHT) * Basis(Vector3.BACK, [-1, 1].pick_random() * randf_range(.25, .6))
	for i in 4:   # 残像を引く
		var n := Fx.slash(s, from + way * 4, tilt, r * (1 - i * .07), MOON, 1.05, 1.0)
		n.visible = false
		Fx.flow(n, func(q): n.visible = true; n.position = from + way * (5 + far * q - i * 2.2 * q), .6, i * .035)
	Fx.slash(s, from + way * 3.5 + Vector3.DOWN * .3, tilt, 3.4, MOON, .4)
	Fx.light(s, from + way * 12, MOON, 50, 6, .6)
	_boom("slash", .5)
	if s.p:
		var a := s.position + s.basis * from; var b := a + s.basis * way * far
		g.monsters.hit_line(a, b, 3.2 * k, 110 * k); m._break(s.p, m._between(a, b, 3.2 * k))
	else: _smite(s, Vector3.ZERO, 30 * k)
	Fx.script(s, [[.45, func(): Fx.burst(s, to, MOON, 7 * k, .7)]])

# 千華: 無数の斬光が標的を包み、一拍おいて花と散る
func bloom() -> void:
	var s := _stage(4.0); var k := s.k; var mid := Vector3.UP * 5 * k; var steps := []; var n := int(16 * k)
	Fx.circle(s, _normal(s) * .8, _normal(s), 13 * k, PETAL, .35, 1.0, 5)
	for i in n:
		steps.append([.12 if i == 0 else .85 / n, func():
			var b := Basis.from_euler(Vector3(randf_range(-1.2, 1.2), randf() * TAU, randf_range(-1.4, 1.4)))
			Fx.slash(s, mid + _disk(4 * k), b, randf_range(8, 14) * k, PETAL.lerp(Color(.8, .6, 1), randf() * .6), .42)
			if i % 3 == 0: _boom("slash", .3)])
	steps.append([.42, func():   # 静寂のあと
		for i in 5: Fx.slash(s, mid, Basis.from_euler(Vector3(0, TAU * i / 5, .5)), 19 * k, PETAL, .7)
		Fx.burst(s, mid, PETAL, 13 * k, 1.2); Fx.motes(s, mid, PETAL, 150, 20 * k, 2.4, 0, .55 * k)
		_boom("boom", 1.1 * k); _smite(s, Vector3.ZERO, 15 * k)])
	Fx.script(s, steps)

# 空断ち: 遠くまで空間ごと断ち切る。裂け目が閉じるとき、すべてが砕ける
func sever() -> void:
	var s := _stage(5.0); var k := s.k; var half := clampf(s.dist * .85, 32, 150) * k; var tilt: float = randf_range(.12, .3) * [-1, 1].pick_random()
	var quad: Mesh = Fx._keep("quad", func(): return QuadMesh.new())
	var way := (s.to_local(g.cam.position) - Vector3.UP * half * .12).normalized()
	var high := half * .36; var c := Vector3.UP * half * .14
	var r := Fx.part(s, quad, "rift", VOID, {"aspect": half / high * 2})
	r.basis = Basis.looking_at(-way, Vector3.UP if absf(way.y) < .95 else Vector3.RIGHT) * Basis(Vector3.BACK, tilt) * Basis.from_scale(Vector3(half * 2, high, 1)); r.position = c
	var axis := r.basis.x.normalized()
	var line := Fx.ribbon(s, PackedVector3Array([c - axis * half * 1.6, c, c + axis * half * 1.6]), half * .012, VOID.lerp(Color.WHITE, .4), 1.2)
	Fx.flow(line, func(q): Fx.put(line, "k", q * 1.6); Fx.put(line, "fade", 1 - pow(q, 3)), .5).tween_callback(line.queue_free)
	Fx.put(r, "fade", 0.0); _boom("slash", .2)
	Fx.flow(r, func(q):
		Fx.put(r, "fade", minf(q * 8, 1)); Fx.put(r, "wide", .75 * (smoothstep(0, .3, q) - smoothstep(.82, 1, q))), 1.7, .45).tween_callback(r.queue_free)
	Fx.script(s, [[.5, func(): _boom("beam", .5); Fx.light(s, c, VOID, half * 2, 5, 1.6); Fx.motes(s, c, VOID, 90, -half * .5, 1.5, 0, half * .012)],
		[1.6, func():
			var n := int(half / 7)
			for i in range(-n, n + 1):
				var at := axis * i * 7.0
				if i % 3 == 0: Fx.burst(s, at + Vector3.UP * 2, VOID, half * .13, 1.0)
				_smite(s, Vector3(at.x, 0, at.z), 9 * k, false)
			_boom("quake", 1.6 * k); g.progress.save()]])

# --- 放出 ---
# 蒼穹砲: 光を溜め、陣を貫いて一直線に撃ち抜く
func cannon() -> void:
	var s := _stage(5.0); var k := s.k; var aim := func(): return (Vector3.UP * 1.5 - s.grip()).normalized()
	var size := k * (2.2 if g.mode == Game.Mode.FLY else 1.0)
	g.sfx.play("charge")
	var hand := s.hand; var turned := func() -> Vector3: return hand.global_basis.inverse() * (s.global_basis * aim.call())
	var way: Vector3 = turned.call()
	for i in 3: Fx.circle(hand, way * (1.2 + i * 1.7) * size, way, [2.0, 3.0, 1.5][i] * size, AZURE, .35 + i * .2, 1.7 - i * .2, [6, 8, 5][i])
	var ball := Fx.orb(hand, Vector3.ZERO, AZURE); var glow := Fx.halo(hand, Vector3.ZERO, AZURE, 3 * size)
	Fx.motes(hand, Vector3.ZERO, AZURE, 90, -6 * size, .9, 0, .16 * size); Fx.light(s, s.grip(), AZURE, 40 * size, 3, 1.4)
	Fx.flow(ball, func(q): ball.scale = Vector3.ONE * size * (.1 + .75 * q * q + .05 * sin(q * 60)); Fx.put(glow, "col", Fx.tone(AZURE) * q), .95)
	Fx.script(s, [[1.0, func():
		var b := Fx.beam(s, AZURE); var end: Vector3 = aim.call() * 60 if not s.p else Vector3.ZERO
		_boom("beam", 1.4 * k); g.sfx.play("boom")
		Fx.flow(s, func(q):
			var a := s.grip(); var reach := minf(q * 12, 1)
			Fx.span(b, a, a.lerp(Vector3.UP * 1.5 + end, reach), 1.9 * size * (1 + .12 * sin(q * 90)) * minf(q * 14, 1) * (1 - pow(q, 7)))
			ball.scale = Vector3.ONE * size * 1.1 * (1 - pow(q, 5)); g.shake = maxf(g.shake, .7 * (1 - q)), 1.5).tween_callback(func():
				for n in b + [ball, glow]: n.queue_free())
		if s.p: m._break(s.p, m._between(s.position + s.basis * s.grip(), s.position, 4 * k), false)
		Fx.script(s, [[.12, func(): Fx.burst(s, Vector3.UP, AZURE, 17 * k, 1.7); Fx.light(s, Vector3.UP * 10, AZURE, 160 * k, 10, 1.6); _smite(s, Vector3.ZERO, 16 * k)],
			[.45, func():
				Fx.burst(s, Vector3.UP, AZURE, 21 * k, 1.4); g.sfx.play("boom")
				if k > 1: _crater(s, 24)]])]])

# 光弾の雨: 背後に開いた小さな陣から、弧を描いて降りそそぐ
func barrage() -> void:
	var s := _stage(5.0); var k := s.k; var n := int(22 * k); var steps := []; var a := s.grip()
	var size := 2.4 if g.mode == Game.Mode.FLY else 1.0
	g.sfx.play("sigil")
	for i in 6: Fx.circle(s.hand, s.hand.global_basis.inverse() * (g.cam.global_basis * (Vector3((i - 2.5) * 2.5 - 1.5, 2.6 + .9 * cos((i - 2.5) * .9), -5) * size)), s.hand.global_basis.inverse() * g.cam.global_basis.z, 1.0 * size, JADE, .3 + i * .05, 1.8, 5)
	for i in n:
		steps.append([.5 if i == 0 else 1.25 / n, func():
			var from := s.to_local(s.hand.global_position + g.cam.global_basis * (Vector3((i % 6 - 2.5) * 2.5 - 1.5, 2.6, -5) * size))
			var to := _disk(14 * k); var pts := PackedVector3Array(); var bend := Vector3(randf_range(-1, 1) * .45, randf_range(.12, .5), 0) * from.length()
			for j in 25: pts.append(from.bezier_interpolate(from + bend, to + bend * .7 + Vector3.UP * 6, to, j / 24.0))
			var r := Fx.ribbon(s, pts, .42 * size, JADE, .4); var h := Fx.halo(s, from, JADE * 1.4, 1.3 * size)
			g.sfx.play("shot")
			Fx.flow(r, func(q):
				Fx.put(r, "k", q * 1.4); h.position = pts[mini(int(q * 1.4 * 24), 24)]; h.visible = q < .7, .8).tween_callback(func(): r.queue_free(); h.queue_free())
			Fx.script(s, [[.56, func(): Fx.burst(s, to, JADE, 4.2, .6); _boom("spark", .3); _smite(s, to, 6.5, false)]])])
	steps.append([.7, g.progress.save])
	Fx.script(s, steps)

# 黒陽: 光を呑む黒い太陽が、あたりを吸い上げてから爆ぜる
func black_sun() -> void:
	var s := _stage(6.0); var k := s.k; var c := Vector3.UP * 17 * k; var r := 5.0 * k
	g.sfx.play("doom")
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
		var things := s.p.things_near(s.position, 26 * k).filter(func(f): return not s.p.scars.has(f.id))
		Fx.script(s, [[.7, func(): _lift(s, things, c)]])
	Fx.script(s, [[2.25, func():
		for n in [hole, rim, disk, glow]: n.queue_free()
		Fx.burst(s, c * .5, DUSK, 26 * k, 2.0); Fx.burst(s, c * .5, Color(1, .75, .5), 14 * k, 1.1); m._ring(s, Vector3.UP, DUSK, 70 * k, 1.4)
		_boom("quake", 2.2 * k)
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
