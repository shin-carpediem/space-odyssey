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
	var s := Stage.new(); s.k = m.power; s.add_to_group("spell")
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
		s.position = s.foe.position if s.foe else g.cam.position + look * 220 * BIG * maxf(s.k / Magic.POWER, 1)   # 大きな技ほど遠くで起こす。画面が光で埋まらない
		s.dist = g.cam.position.distance_to(s.position)
		g.world.add_child(s)
	var ahead := look.slide(up)
	if ahead.length() < .05: ahead = up.cross(Vector3(.3, .8, .5))
	s.basis = Basis.looking_at(ahead.normalized(), up).scaled(Vector3.ONE * BIG)
	s.hand = Node3D.new()
	if g.mode == Game.Mode.FLY:   # 船が動いても、光は船首から伸びる
		g.ship.add_child(s.hand); s.hand.position = Vector3(0, -2.5, -16); s.hand.scale = Vector3.ONE * BIG
		s.tree_exited.connect(s.hand.queue_free)
	else:
		s.add_child(s.hand); s.hand.global_position = g.cam.position + g.cam.basis * Vector3(0, -.5, -.9) * BIG   # 技の出どころは画面の中央下。そこから的(画面の中央)へまっすぐ伸びる
	Fx.script(s, [[sec, s.queue_free]])
	return s

# at(s の中の位置)から r 以内を壊す。海賊にも当たる
const HIT := 1.5   # 技の威力の倍率
func _hit(at: Vector3, r: float, dmg: float) -> void: g.monsters.hit_near(at, r, dmg * HIT)

func _smite(s: Stage, at: Vector3, r: float, save := true) -> void:
	var w := s.position + s.basis * at; r *= BIG
	if s.p:
		m._break(s.p, s.p.things_near(w, r).filter(func(f): return not s.p.scars.has(f.id)), save)
		g.fauna.scatter(w, r * 4); _hit(w, r, 70 * s.k)
	else:
		for e in g.combat.pirates.duplicate():
			if e == s.foe or e.position.distance_to(w) < r + 12: g.combat.strike(e, 90 * s.k * HIT)

# 大地をえぐる。遺構のそばと空中では何も起きない
func _crater(s: Stage, r: float) -> void:
	if not s.p or s.p != g.near: return
	r = minf(r * BIG, s.dist * .8)   # 術者の足もとまではえぐらない
	var up := s.position.normalized()
	if absf(s.position.length() - s.p.R - s.p.ground(up)) > 4 or (s.p.ruin and s.position.distance_to(s.p.ruin.position) < r * 3): return
	s.p.dig(s.position, r, r * .28)
	if g.on_foot(): g.settle_ship()
	g.progress.save()

# 手元から的へ走る光。的のまわりで起きる技も、自分から放たれたとわかるように
func _launch(s: Stage, col: Color, to := Vector3.UP * 2) -> void:
	_seal(s, col, to)
	var a := s.grip(); var r := Fx.ribbon(s, PackedVector3Array([a, a.lerp(to, .5) + Vector3.UP * a.distance_to(to) * .05, to]), maxf(a.distance_to(to) * .012, .3), col, .6); var h := Fx.halo(s, a, col, 2.0)
	Fx.flow(r, func(q): Fx.put(r, "k", q * 1.6); h.position = a.lerp(to, minf(q * 1.6, 1)), .4).tween_callback(func(): r.queue_free(); h.queue_free())

# 魔法陣は足もとから奥へ、次々に開いて伸びていく。地面のすぐ上に寝かせて浮かべるので、画面の下から水平線へ並んで見える。
# 船の上では地面がないので、的へ向けて立てて並べる
func _seal(s: Stage, col: Color, to := Vector3.UP * 2, hold := .9) -> void:
	var a := s.grip(); var way := (to - a).normalized(); var far := a.distance_to(to)
	var flat := s.p != null and g.mode != Game.Mode.FLY; var ahead := (way * Vector3(1, 0, 1)).normalized() if flat and Vector2(way.x, way.z).length() > .05 else way
	for i in 5:
		var r: float = [.33, .6, 1.0, 1.7, 2.7][i] if flat else maxf(far * (i + 1) / 6.0 * (.04 + .012 * i), .5 + i * .2)
		var at: Vector3 = a + ahead * minf([.3, 1.2, 2.8, 5.5, 10.0][i], far * (i + 1) / 6.0) if flat else a.lerp(to, (i + 1) / 6.0)
		if flat:   # 陣の下の地面でいちばん高い所より上に。消えぎわに広がるぶんも見こむ
			var top := -INF
			for j in 13: top = maxf(top, _floor(s, at + Vector3(r * 1.3 * (0.0 if j == 12 else (1.0 if j < 8 else .5)), 0, 0).rotated(Vector3.UP, j * TAU / 8)).y)   # 縁を8点、内側を4点、中心
			at.y = top + .4
		Fx.script(s, [[i * .09 + .01, func(): Fx.circle(s, at, Vector3.UP if flat else way, r, col.lerp(Color.WHITE, i * .1), .25, hold, 6 + i)]])

# s の中の点を、その真下(真上)の地面へ
func _floor(s: Stage, at: Vector3) -> Vector3:
	if not s.p: return at
	var d := (s.position + s.basis * at).normalized()
	return s.basis.inverse() * (d * (s.p.R + s.p.ground(d)) - s.position)

func _normal(s: Stage) -> Vector3: return (s.basis.inverse() * s.p.normal_at(s.position.normalized())).normalized() if s.p else Vector3.UP
func _shake(v: float) -> void: g.shake = maxf(g.shake, v)
static func _disk(r: float) -> Vector3: return Vector3(0, 0, sqrt(randf()) * r).rotated(Vector3.UP, randf() * TAU)

# 的へ向けて、陣と光だけを撃ち出す(惑星を砕く技の合図)
func flare(col: Color) -> void:
	var s := _stage(2.4); _launch(s, col); _shot(s, Vector3.UP * 2, 6 * s.k, 1.8, col)

# --- 魔法陣 ---
# --- 斬撃 ---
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
	Fx.put(r, "fade", 0.0); _shake(.2); _launch(s, VOID)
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
# 黒陽: 光を呑む黒い太陽が、あたりを吸い上げてから爆ぜる
func black_sun() -> void:
	var s := _stage(6.0); var k := s.k; var r := 5.0 * k; var c := Vector3.UP * r * 1.3   # 地面すれすれに浮かぶ。水平線の上に見える
	_launch(s, DUSK)   # 陣と光は、空の中心ではなく地上の的へ向ける
	var hole := MeshInstance3D.new(); hole.mesh = Fx._keep("ball", func(): return Shape.ball(1, 2, 64))
	var black := StandardMaterial3D.new(); black.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; black.albedo_color = Color.BLACK; black.disable_fog = true
	hole.material_override = black; hole.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; hole.position = c; s.add_child(hole)
	var rim := Fx.orb(s, c, DUSK, 1.0); var glow := Fx.halo(s, c, DUSK, r * 3.2)
	var disk := MeshInstance3D.new(); disk.mesh = Fx._keep("plate", func(): var q := PlaneMesh.new(); q.size = Vector2.ONE; return q)
	disk.material_override = Shape.shader("disk"); disk.cast_shadow = hole.cast_shadow; disk.position = c; s.add_child(disk)
	for i in 3: Fx.script(s, [[i * .55 + .01, func(): Fx.motes(s, c, DUSK, 90, -r * 5, 1.1, 0, .35 * k)]])
	Fx.flow(s, func(q):
		var f := smoothstep(0, .3, q); var at := s.grip().lerp(c, f)   # 黒い太陽は手元から的へ飛んでいく
		for n in [hole, rim, disk, glow]: n.position = at
		var size := r * (1 - pow(1 - minf(q * 2.2, 1), 3)) * (1.0 if q < .9 else maxf((1 - q) * 10, .02)) * lerpf(.08, 1, f)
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
# --- 秘術 ---
# 封域: 闇の帳が一帯を閉ざし、中の敵は動けないまま斬られ続ける
func ward() -> void:
	var s := _stage(6.5); var k := s.k; var r := 22.0 * k
	_launch(s, VOID)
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
	_seal(s, FIRE, Vector3.UP * 2, 1.6)
	Fx.motes(s, from, FIRE, 120, -r * 3, 1.2, 0, .4 * k)
	Fx.flow(s, func(q):
		var grow := minf(q / .5, 1); var fly := smoothstep(.55, 1, q); var at := from.lerp(Vector3.UP * r * .6, fly * fly)
		ball.position = at; rim.position = at; glow.position = at
		ball.scale = Vector3.ONE * r * maxf(grow, .01); rim.scale = ball.scale * 1.12; glow.scale = ball.scale * 6; g.shake = maxf(g.shake, q * .6), 2.4).tween_callback(func():
			for n in [ball, rim, glow]: n.queue_free()
			Fx.burst(s, Vector3.UP * 3, FIRE, 34 * k, 2.2); Fx.burst(s, Vector3.UP * 3, GOLD, 20 * k, 1.3); m._ring(s, Vector3.UP * 1.5, FIRE, 90 * k, 1.6)
			if s.p: m._dust(s.p, s.position, Color(.3, .25, .22), 120, 40 * k * BIG, 3.0)
			_shake(2.6); _smite(s, Vector3.ZERO, 34 * k); _crater(s, 30 * k))

# 万雷天墜: 手元から巨大な雷を撃ち放ち、遠くの的を貫く。まわりに稲妻が踊る
func judgment() -> void:
	var s := _stage(5.0); var k := s.k
	_launch(s, THUNDER)
	Fx.script(s, [[.9, func():
		_shot(s, Vector3.UP * 2, 13 * k, 1.6, THUNDER)
		for i in 8: Fx.bolt(s, s.grip(), _disk(30 * k), 1.6, THUNDER, .9, 3)
		Fx.burst(s, Vector3.UP, THUNDER, 30 * k, 1.8); Fx.light(s, Vector3.UP * 20, THUNDER, 300 * k, 12, 1.6)
		_shake(2.4); _smite(s, Vector3.ZERO, 28 * k); _crater(s, 16 * k)]])

# 氷獄絶界: 氷の牙が一面に突き上げ、中の敵を凍りつかせる
func glacier() -> void:
	var s := _stage(6.0); var k := s.k; var r := 26.0 * k
	_launch(s, MOON); 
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

# 暴嵐竜巻: 天まで届く竜巻が的を呑み、巻き上げる
func tornado() -> void:
	var s := _stage(6.0); var k := s.k; var high := 110.0 * k
	_launch(s, JADE)
	var twist := Node3D.new(); s.add_child(twist); var near := s.grip() * Vector3(.8, 0, .8)   # 手元から的へ走っていく
	Fx.flow(twist, func(q): twist.position = _floor(s, near.lerp(Vector3.ZERO, q)), .9)
	for j in 5:
		var pts := PackedVector3Array()
		for i in 81: var q := i / 80.0; var a := q * 30 + j * TAU / 5; pts.append(Vector3(cos(a), 0, sin(a)) * (3 + 16 * q * q) * k + Vector3.UP * high * q)
		var r := Fx.ribbon(twist, pts, 1.6 * k, JADE.lerp(Color.WHITE, j * .12), .5)
		Fx.flow(r, func(q): Fx.put(r, "k", fmod(q * 4, 1.5)); r.rotation.y = q * 20, 4.5, j * .1).tween_callback(r.queue_free)
	Fx.motes(s, Vector3.UP, JADE, 150, 14 * k, 4.0, high, .6 * k)
	if s.p: _lift(s, s.p.things_near(s.position, 22 * k * BIG).filter(func(f): return not s.p.scars.has(f.id)), Vector3.UP * high * .6)
	var steps := []
	for i in 8: steps.append([.5, func(): _shake(.8); _smite(s, Vector3.ZERO, 20 * k, false)])
	steps.append([.3, g.progress.save])
	Fx.script(s, steps)

# 巨神鉄槌: 手元から撃ち出した光の鉄槌が、飛びながら巨大になって的を叩き潰す
func hammer() -> void:
	var s := _stage(5.0); var k := s.k; var w := 13.0 * k; var a := s.grip(); var c := Vector3.UP * w * .5; var way := Fx.toward(c - a); var far := a.distance_to(c)
	_launch(s, GOLD)
	var box := BoxMesh.new(); box.size = Vector3(1, 1, 1)
	var head := Magic._glow(box, GOLD, .85); var shaft := Magic._glow(box, GOLD.lerp(Color.WHITE, .4), .6); s.add_child(head); s.add_child(shaft)
	Fx.flow(s, func(q):
		var t := pow(minf(q / .55, 1), 2); var f := lerpf(.04, 1, t); var at := a.lerp(c, t); var tail := far * t * .6   # 手元では小さく、飛ぶほど大きい。柄は後ろへ尾を引く
		head.transform = Transform3D(way.scaled_local(Vector3(w * 2, w, w * 1.4) * f), at); shaft.transform = Transform3D(way.scaled_local(Vector3(w * .35 * f, maxf(tail, .01), w * .35 * f)), at - way.y * tail * .5)
		Magic._fade(head, .85 * (1 - smoothstep(.75, 1, q))); Magic._fade(shaft, .6 * (1 - smoothstep(.75, 1, q))), 1.6).tween_callback(func(): head.queue_free(); shaft.queue_free())
	Fx.script(s, [[.9, func():
		Fx.burst(s, Vector3.UP * 2, GOLD, 30 * k, 1.8); for i in 3: m._ring(s, _normal(s) * (1.1 + i), GOLD, (40 + i * 25) * k, 1.0 + i * .2)
		if s.p: m._dust(s.p, s.position, Color(.4, .36, .32), 140, 45 * k * BIG, 3.0)
		_shake(2.8); _smite(s, Vector3.ZERO, 30 * k); if s.p: _hit(s.position, 30 * k * BIG, 140 * k)
		_crater(s, 24 * k)]])

# 万剣降臨: 手元に並んだ光の剣を次々に撃ち出し、的のまわりに突き立ててから、まとめて爆ぜさせる
func blades() -> void:
	var s := _stage(4.0); var k := s.k; var r := 22.0 * k; var long := 26.0 * k
	_launch(s, THUNDER)
	var box := BoxMesh.new(); var swords := []
	for i in 14:
		var a := i * 2.4; var at := Vector3(cos(a), 0, sin(a)) * r * sqrt((i + .5) / 14.0)   # 渦に並べると、円の中にむらなく散る
		var b := Magic._glow(box, THUNDER.lerp(Color.WHITE, .5), .9); s.add_child(b); swords.append(b)
		var from := s.grip() + Vector3(cos(a), absf(sin(a)) + .5, 0) * 5; var way := Fx.toward(at - from); b.visible = false
		Fx.flow(b, func(q): var f := lerpf(.04, 1, q); b.visible = true; b.transform = Transform3D(way.scaled_local(Vector3(.9 * k, long, .25 * k) * f), from.lerp(at - way.y * long * .4, q * q)), .4, .3 + i * .07).tween_callback(func():
			Fx.burst(s, at + Vector3.UP * 2, THUNDER, 7 * k, .5); m._ring(s, at + _normal(s), THUNDER, 9 * k, .5); _shake(.6)
			if s.p: _hit(s.position, r * BIG, 12 * k))
	Fx.script(s, [[2.1, func():
		for b in swords: b.queue_free()
		Fx.burst(s, Vector3.UP * 3, THUNDER, 26 * k, 1.5); for i in 3: m._ring(s, _normal(s) * (1.1 + i), THUNDER if i != 1 else Color.WHITE, (34 + i * 22) * k, .9 + i * .2)
		if s.p: m._dust(s.p, s.position, Color(.4, .36, .32), 110, 36 * k * BIG, 2.6)
		_shake(2.4); _smite(s, Vector3.ZERO, r); if s.p: _hit(s.position, r * BIG, 100 * k)
		_crater(s, 16 * k)]])

# 天断大刃: 身の丈をはるかに超える光の大刃で、見渡すかぎりを横一文字に薙ぐ
func sweep() -> void:
	var s := _stage(3.0); var k := s.k; var from := s.to_local(g.cam.position); from.y = 3
	var way := (-from).normalized() if Vector2(from.x, from.z).length() > 1 else Vector3.FORWARD; way.y = 0; way = way.normalized()
	var r := maxf(Vector2(from.x, from.z).length() * 1.25, 45.0) * minf(k, 2.5) / 2
	for i in 3:
		var n := Fx.slash(s, from, Basis.looking_at(way, Vector3.UP), r * (1 - i * .06), [MOON, Color.WHITE, AZURE][i], .7, 1.0)
		Fx.flow(n, func(q): n.basis = (Basis(Vector3.UP, lerpf(1.3, -1.3, q)) * Basis.looking_at(way, Vector3.UP)).scaled(Vector3.ONE * r * (1 - i * .06)), .45, i * .04)
	Fx.light(s, from + way * r * .5, MOON, r * 3, 8, .6); _seal(s, MOON, from + way * r, .4)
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
	_launch(s, JADE); 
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
	for i in 6: steps.append([.6, func(): _shake(.5); if s.p: _hit(s.position, r * BIG, 45 * k)])   # 締め上げる
	steps.append([.3, func(): Fx.burst(s, Vector3.UP * 6, JADE, r * 1.2, 1.4); _shake(1.8); if s.p: _hit(s.position, r * BIG, 120 * k)])
	steps.append([.2, g.progress.save])
	Fx.script(s, steps)

# 時空断層: 時の流れそのものを裂く。裂け目の内側だけ時が千倍の速さで過ぎ、何もかもが風化する
func rift() -> void:
	var s := _stage(4.5); var k := s.k; var r := 20.0 * k; var high := 70.0 * k
	_launch(s, MOON)
	var a := s.grip(); var dir := (Vector3.UP * 2 - a).normalized(); var w := clampf(a.distance_to(Vector3.UP * 2) * .05, 1.0, r * .55)
	var from := a + dir * w * 3; var end := Vector3.UP * 2 + dir * high * .4
	var b := Fx.beam(s, MOON, 1.0)   # 裂け目: 手元から的を貫いて、その先まで伸びる光
	Fx.flow(s, func(q):
		Fx.span(b, from, from.lerp(end, minf(q * 8, 1)), w * (1 + .08 * sin(q * 60)) * (1 - pow(q, 6)))
		for n in b: Fx.put(n, "fade", .7 * (1 - pow(q, 5))), 3.6).tween_callback(func(): for n in b: n.queue_free())
	Fx.light(s, Vector3.UP * 10, MOON, 160 * k, 7, 3.4)
	var steps := []
	for i in 10: steps.append([.3, func():
		_shake(.6); Fx.motes(s, Vector3.UP * 3, Color(.8, .8, .75), 40, r, .8, 0, .3 * k); _smite(s, Vector3.ZERO, r * (.4 + i * .06), false)
		Fx.slash(s, Vector3(randf() - .5, 0, randf() - .5) * r + Vector3.UP * high * randf_range(.15, .5), Basis(Vector3.UP, randf() * TAU) * Basis(Vector3.RIGHT, PI / 2 + randf_range(-.4, .4)), high * randf_range(.25, .45), [MOON, Color.WHITE].pick_random(), .4, .5)])
	steps.append([.3, func(): Fx.burst(s, Vector3.UP * 3, Color.WHITE, r * 1.5, 1.2); _shake(2.2); _smite(s, Vector3.ZERO, r); if s.p: _hit(s.position, r * BIG, 160 * k)])
	Fx.script(s, steps)

# --- 消費に見合う大技 ---
# 紅蓮流星群: 手元から燃える星を次々に撃ち出し、最後の大きな一つが大地をえぐる
func shower() -> void:
	var s := _stage(6.0); var k := s.k; var steps := []
	_launch(s, FIRE)
	for i in 14:
		var last := i == 13; var to := Vector3.ZERO if last else _floor(s, _disk(28 * k)); var big := 2.4 if last else 1.0
		steps.append([.5 if i == 0 else .14, func():
			var from := s.grip() + Vector3(randf_range(-2, 2), randf_range(0, 2), 0); var b := Fx.beam(s, FIRE); var head := Fx.orb(s, from, GOLD); head.scale = Vector3.ONE * 3 * k * big
			Fx.flow(head, func(q): head.position = from.lerp(to, q); Fx.span(b, head.position, head.position.lerp(from, .35), 2.2 * k * big), .45).tween_callback(func():
				head.queue_free()
				for n in b: n.queue_free()
				Fx.burst(s, to, FIRE, 12 * k * big, 1.0); _shake(.8 * big); _smite(s, to, 12 * k * big, false)
				if last: m._ring(s, _normal(s) * 1.5, FIRE, 70 * k, 1.4); _crater(s, 20 * k))])
	Fx.script(s, steps)

# 光輪乱舞: 的を囲んで、傾いた光の輪が次々に閃いて斬り刻む
func halos() -> void:
	var s := _stage(4.5); var k := s.k; var c := Vector3.UP * 6 * k
	_launch(s, MOON)
	for i in 7: Fx.script(s, [[.35 + i * .16, func():
		var n := Fx.slash(s, c, Fx.toward(Vector3(randf_range(-1, 1), randf_range(.2, 1), randf_range(-1, 1))), 34 * k, MOON.lerp(Color.WHITE, .3 if i % 2 else 0.0), .5)
		var a := s.grip(); var b := n.basis; Fx.flow(n, func(q): var f := minf(q * 2.2, 1); n.position = a.lerp(c, f); n.basis = b * lerpf(.05, 1, f), .5)   # 輪は手元から飛んでいき、的で大きく開く
		Fx.burst(s, c, MOON, 10 * k, .5); _shake(.9); _smite(s, Vector3.ZERO, 30 * k, false)]])
	Fx.script(s, [[1.7, func(): Fx.burst(s, c, Color.WHITE, 30 * k, 1.4); m._ring(s, _normal(s) * 1.5, MOON, 60 * k, 1.2); _shake(1.8); _smite(s, Vector3.ZERO, 30 * k)]])

# 手元から的へ撃ち出す光。術者が光に埋もれないよう、太さは距離で抑え、少し先から伸ばす
func _shot(s: Stage, to: Vector3, w: float, sec: float, col: Color) -> void:
	var a := s.grip(); var r := clampf(a.distance_to(to) * .02, .3, w); var from := a + (to - a).normalized() * maxf(r * 6, 2)
	var b := Fx.beam(s, col, 1.0)
	Fx.flow(s, func(q):
		Fx.span(b, from, from.lerp(to, minf(q * 6, 1)), r * (1 + .1 * sin(q * 80)) * (1 - pow(q, 4)))
		for n in b: Fx.put(n, "fade", 1 - pow(q, 4)), sec).tween_callback(func(): for n in b: n.queue_free())

# 九天雷獄: 九本の雷の柱が檻のように的を囲み、最後に中心へ特大の一本が落ちる
func cage() -> void:
	var s := _stage(6.0); var k := s.k; var r := 26.0 * k; var steps := []
	_launch(s, THUNDER)
	for i in 9:
		var at := _floor(s, Vector3(r, 0, 0).rotated(Vector3.UP, i * TAU / 9))
		steps.append([.8 if i == 0 else .16, func():
			_shot(s, at, 3.5 * k, 2.6 - i * .16, THUNDER); Fx.bolt(s, s.grip(), at, 1.6, THUNDER, .5, 3)
			Fx.burst(s, at, THUNDER, 9 * k, 1.0); _shake(1.0); _smite(s, at, 9 * k, false)])
	steps.append([.5, func():
		_shot(s, Vector3.UP * 2, 14 * k, 1.6, THUNDER); Fx.burst(s, Vector3.UP, THUNDER, 34 * k, 1.8); Fx.light(s, Vector3.UP * 20, THUNDER, 300 * k, 12, 1.6)
		if s.p:
			for f in g.monsters.list:
				if f.pos.distance_to(s.position) < r * BIG + f.big(): f.held = maxf(f.held, 3.0)
		_shake(2.8); _smite(s, Vector3.ZERO, 34 * k); _crater(s, 18 * k)])
	Fx.script(s, steps)

# 天河瀑流: 光の滝が三筋、手前から奥へ押し寄せて、行く手をまとめて洗い流す
func cascade() -> void:
	var s := _stage(5.5); var k := s.k; var steps := []; var near := s.grip().z * .6
	_launch(s, AZURE)
	for i in 10:
		var z := lerpf(near, -50.0 * k, i / 9.0)
		steps.append([.5 if i == 0 else .13, func():
			for x in [-1, 0, 1]:
				var at := _floor(s, Vector3(x * 11 * k, 0, z))
				_shot(s, at, 5 * k, .9, AZURE); Fx.burst(s, at, AZURE, 9 * k, .8)
			_shake(1.2); _smite(s, Vector3(0, 0, z), 20 * k, false)])
	steps.append([.6, g.progress.save])
	Fx.script(s, steps)

# 終焉新星: 光を吸って縮んだ星が、白く張りつめてから弾け、見渡すかぎりを呑む
func nova() -> void:
	var s := _stage(8.0); var k := s.k; var r := 30.0 * k; var c := Vector3.UP * r * .1
	_launch(s, GOLD)
	var core := Fx.orb(s, c, Color.WHITE); var shell := Fx.orb(s, c, GOLD, 1.0)
	Fx.motes(s, c, GOLD, 160, -r * 2, 2.2, 0, .5 * k)
	Fx.flow(s, func(q):
		var f := smoothstep(0, .35, q); var at := s.grip().lerp(c, f); core.position = at; shell.position = at   # 星は手元から的へ飛んでいく
		core.scale = Vector3.ONE * r * lerpf(.5, .08, q) * lerpf(.05, 1, f); shell.scale = Vector3.ONE * r * lerpf(1.6, .12, q * q) * lerpf(.05, 1, f); g.shake = maxf(g.shake, q), 2.4).tween_callback(func():
			core.queue_free(); shell.queue_free(); g.hud.flash = 1.0
			for i in 3: Fx.burst(s, c, [Color.WHITE, GOLD, FIRE][i], r * (1.2 + i * .5), 1.6 + i * .7)
			for i in 5: Fx.script(s, [[i * .22 + .01, func(): m._ring(s, _normal(s) * (1.5 + i), GOLD.lerp(FIRE, i / 4.0), r * (2 + i), 1.6); _shake(2.0)]])
			if s.p: m._dust(s.p, s.position, Color(.3, .25, .22), 160, 50 * k * BIG, 3.5)
			_shake(3.0); _smite(s, Vector3.ZERO, r * 1.6)
			if s.p: _hit(s.position, r * 1.6 * BIG, 300 * k)
			_crater(s, r))

# 天地開闢: 手元から遠くの一点へ極太の光を撃ち続け、脈打つたびに一帯を打ち、最後に白く爆ぜる
func genesis() -> void:
	var s := _stage(8.0); var k := s.k; var w := 16.0 * k
	_launch(s, MOON)
	Fx.script(s, [[1.0, func():
		_shot(s, Vector3.UP * 2, w, 3.6, MOON); Fx.light(s, Vector3.UP * 30, MOON, 400 * k, 14, 3.6)
		for i in 6: Fx.script(s, [[i * .55 + .01, func():
			m._ring(s, _normal(s) * (1.2 + i), MOON.lerp(Color.WHITE, .4), w * (2.5 + i), 1.3); Fx.burst(s, Vector3.UP * 2, MOON, w * 1.5, 1.0); _shake(1.6); _smite(s, Vector3.ZERO, w * 2, false)
			if s.p: _hit(s.position, w * 2 * BIG, 60 * k)]])
		Fx.script(s, [[3.5, func(): Fx.burst(s, Vector3.UP * 3, Color.WHITE, w * 3, 2.2); _shake(3.0); _smite(s, Vector3.ZERO, w * 3); _crater(s, w * 1.6)]])]])
