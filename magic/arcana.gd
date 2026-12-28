class_name Arcana
# 見栄えのする破壊の大技。魔法の追加は magic.gd の spells に1行と、ここに振り付けの関数を1つ。
const FAR := 900.0
const BIG := 2.2            # 舞台ごと拡大する倍率。陣も光も当たりも、すべてこの倍
const GOLD := Color(1, .72, .25)
const FIRE := Color(1, .27, .05)
const THUNDER := Color(.5, .5, 1)
const MOON := Color(.25, .85, 1)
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
	var burn := -1.0         # 壊したものが燃える割合。0 以上なら、技の色によらずこの値 (水・岩・鋼は燃やさない)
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
		m._break(s.p, s.p.things_near(w, r).filter(func(f): return not s.p.scars.has(f.id)), save, w, r, s.burn if s.burn >= 0 else {FIRE: .9, THUNDER: .5}.get(m._tint, .25))   # 火の技はよく燃え、雷も火を呼ぶ
		g.fauna.scatter(w, r * 4); _hit(w, r, 70 * s.k)
	else:
		for e in g.combat.pirates.duplicate():
			if e == s.foe or e.position.distance_to(w) < r + e.r + 4: g.combat.strike(e, 90 * s.k * HIT)

# 大地をえぐる。遺構のそばと空中では何も起きない
func _crater(s: Stage, r: float) -> void:
	if not s.p or s.p != g.near: return
	r = minf(r * BIG, s.dist * .8)   # 術者の足もとまではえぐらない
	var up := s.position.normalized()
	if absf(s.position.length() - s.p.R - s.p.ground(up)) > 4 or (s.p.ruin and s.position.distance_to(s.p.ruin.position) < r * 3): return
	s.p.dig(s.position, r, r * .28)
	if g.on_foot(): g.settle_ship()
	g.progress.save()

# 技を放つ合図。陣も光も出さず、足もとの土が舞うだけ
func _launch(s: Stage) -> void:
	if s.p and g.on_foot(): m._dust(s.p, s.position + s.basis * _floor(s, s.grip()), Color(.42, .38, .33), 26, 7, .9)

# s の中の点を、その真下(真上)の地面へ
func _floor(s: Stage, at: Vector3) -> Vector3:
	if not s.p: return at
	var d := (s.position + s.basis * at).normalized()
	return s.basis.inverse() * (d * (s.p.R + s.p.ground(d)) - s.position)

func _normal(s: Stage) -> Vector3: return (s.basis.inverse() * s.p.normal_at(s.position.normalized())).normalized() if s.p else Vector3.UP
# 手元から的へ走る稲妻。目の前では帯が板に見えるので、少し先から細く出す
func _bolt(s: Stage, to: Vector3, sec: float) -> void: var a := s.grip(); Fx.bolt(s, a.lerp(to, .12), to, clampf(a.distance_to(to) * .008, .2, 1.6), THUNDER, sec, 3)
# 空から的へ落ちる雷。同じ道すじを少しずつ変えて n 回打ち直すので、sec 秒のあいだ瞬きながら立ち続ける
func _strike(s: Stage, at: Vector3, wide: float, sec: float, n := 3) -> void:
	var w := clampf(s.grip().distance_to(at) * .012, .3, 2.5) * wide; var top := at + (_normal(s) * 70 + Vector3(randf_range(-12, 12), 0, randf_range(-12, 12))) * s.k
	for i in n: Fx.script(s, [[sec * i / n, func(): Fx.bolt(s, top, at, w * (1.0 if i == 0 else .6), THUNDER, sec / n * 1.7, 3 if i == 0 else 1)]])
# 広がる輪。自分を通りこすと、輪の縁が画面を斜めに横切る帯に見えるので、手前で止める
func _ring(s: Stage, at: Vector3, col: Color, r: float, sec: float) -> void: m._ring(s, at, col, minf(r, maxf(at.distance_to(s.grip()) * .7, 3)), sec)
# 爆ぜる光。自分が光の中に入って画面が白く埋まらないよう、大きさは手元からの距離で抑える
func _burst(s: Stage, at: Vector3, col: Color, r: float, sec := 1.0) -> void: Fx.burst(s, at, col, minf(r, maxf(at.distance_to(s.grip()) * .4, 2)), sec)
func _shake(v: float) -> void: g.shake = maxf(g.shake, minf(v * .5, .9))   # 揺れは控えめに。大きく長く揺れると目が疲れる
static func _disk(r: float) -> Vector3: return Vector3(0, 0, sqrt(randf()) * r).rotated(Vector3.UP, randf() * TAU)

# --- 技の振り付け ---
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
	Fx.put(r, "fade", 0.0); _shake(.2); _launch(s)
	Fx.flow(r, func(q):
		Fx.put(r, "fade", minf(q * 8, 1)); Fx.put(r, "wide", .75 * (smoothstep(0, .3, q) - smoothstep(.82, 1, q))), 1.7, .45).tween_callback(r.queue_free)
	Fx.script(s, [[.5, func(): _shake(.5); Fx.light(s, c, VOID, half * 2, 5, 1.6); Fx.motes(s, c, VOID, 90, -half * .5, 1.5, 0, half * .012)],
		[1.6, func():
			var n := int(half / 7)
			for i in range(-n, n + 1):
				var at := axis * i * 7.0
				if i % 3 == 0: _burst(s, at + Vector3.UP * 2, VOID, half * .13, 1.0)
				_smite(s, Vector3(at.x, 0, at.z), 9 * k, false)
			_shake(1.6 * k); g.progress.save()]])

# 大地を引きはがし、宙で巨大な岩塊に固めてから、砕いて降らせる。光は出さない
func black_sun() -> void:
	var s := _stage(7.0); s.burn = 0; var k := s.k; var r := clampf(s.dist / BIG * .16, 3, 4.0 * k); var c := Vector3.UP * r * 2.0   # 岩塊が空ごと画面に収まる大きさと高さ
	_launch(s)
	var chunk: Mesh = Fx._keep("chunk", func(): return Flora.rock(Color(.33, .3, .27), 3))
	var core := MeshInstance3D.new(); core.mesh = Fx._keep("asteroid", Magic._asteroid); core.material_override = Themes.mat(Color(.3, .27, .24), 0, 0, .95, 7); core.position = c; core.scale = Vector3.ONE * .01; s.add_child(core)
	var fly := func(from: Vector3, to: Vector3, size: float, sec: float, wait: float, arc: float) -> void:   # 岩くれが回りながら飛ぶ
		var n := MeshInstance3D.new(); n.mesh = chunk; n.visible = false; s.add_child(n); var spin := Vector3(randf() - .5, randf() - .5, randf() - .5).normalized(); var turn := randf_range(2, 6)
		Fx.flow(n, func(q): n.visible = true; n.transform = Transform3D(Basis(spin, q * turn).scaled(Vector3.ONE * size), from.lerp(to, q) + Vector3.UP * arc * sin(q * PI)), sec, wait).tween_callback(n.queue_free)
	for i in 46:   # 地面のあちこちから、岩と土がはがれて集まる
		var from := _floor(s, _disk(r * 4.5)); var wait := randf() * 1.5
		fly.call(from, c + _disk(r * .5), randf_range(.1, .3) * r, randf_range(.7, 1.1), wait, r * randf_range(.2, .8))
		if s.p and i % 6 == 0: Fx.script(s, [[wait + .01, func(): m._dust(s.p, s.position + s.basis * from, Color(.36, .32, .27), 22, 9, 1.2)]])
	Fx.flow(s, func(q): core.scale = Vector3.ONE * r * maxf(smoothstep(.1, 1, q), .01); core.rotation = Vector3(q * .9, q * 1.6, 0); g.shake = maxf(g.shake, q * .3), 2.4)
	if s.p:
		var things := s.p.things_near(s.position, 26 * k * BIG).filter(func(f): return not s.p.scars.has(f.id))
		Fx.script(s, [[.7, func(): _lift(s, things, c)]])
	Fx.script(s, [[2.9, func():   # 岩塊が砕け、かけらが降りそそぐ
		core.queue_free()
		for i in 30:
			var out := _disk(r * 3); fly.call(c + out * .15, _floor(s, out), randf_range(.12, .42) * r, randf_range(.7, 1.3), 0, r * randf_range(.3, 1.2))
		Shape.spray(s, c, Color(.34, .31, .28), 90, r * 2.2, 1.6)
		if s.p: m._dust(s.p, s.position, Color(.36, .32, .27), 130, 34 * k * BIG, 3.0)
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

# 灼天落日: 頭上に育てた火の太陽を投げ落とす
func sunfall() -> void:
	var s := _stage(6.0); var k := s.k; var r := minf(9.0 * k, maxf(s.dist / BIG * .22, 6)); var from := s.grip().lerp(Vector3.ZERO, .45) + Vector3.UP * r * 1.6   # 太陽は的との間の空に育てる。自分が中に入ると画面が一色に埋まる
	var ball := Fx.orb(s, from, FIRE); var rim := Fx.orb(s, from, GOLD, 1.0); var glow := Fx.halo(s, from, FIRE, r)
	_launch(s)
	Fx.motes(s, from, FIRE, 120, -r * 3, 1.2, 0, .4 * k)
	Fx.flow(s, func(q):
		var grow := minf(q / .5, 1); var fly := smoothstep(.55, 1, q); var at := from.lerp(Vector3.UP * r * .6, fly * fly)
		ball.position = at; rim.position = at; glow.position = at
		ball.scale = Vector3.ONE * r * maxf(grow, .01); rim.scale = ball.scale * 1.12; glow.scale = ball.scale * 3.5; g.shake = maxf(g.shake, q * .3), 2.4).tween_callback(func():
			for n in [ball, rim, glow]: n.queue_free()
			_burst(s, Vector3.UP * 3, FIRE, 34 * k, 2.2); _burst(s, Vector3.UP * 3, GOLD, 20 * k, 1.3); _ring(s, Vector3.UP * 1.5, FIRE, 90 * k, 1.6)
			if s.p: m._dust(s.p, s.position, Color(.3, .25, .22), 120, 40 * k * BIG, 3.0)
			_shake(2.6); _smite(s, Vector3.ZERO, 34 * k); _crater(s, 30 * k))

# 万雷天墜: 手元から巨大な雷を撃ち放ち、遠くの的を貫く。まわりに稲妻が踊る
func judgment() -> void:
	var s := _stage(5.0); var k := s.k
	_launch(s)
	Fx.script(s, [[.9, func():
		_shot(s, Vector3.UP * 2, 13 * k, 1.6, THUNDER)
		for i in 8: _bolt(s, _disk(30 * k), .9)
		_strike(s, Vector3.UP, 2.0, 1.5, 4); for i in 4: _strike(s, _disk(30 * k), .7, 1.0, 2)
		_burst(s, Vector3.UP, THUNDER, 30 * k, 1.8); Fx.light(s, Vector3.UP * 20, THUNDER, 300 * k, 12, 1.6)
		_shake(2.4); _smite(s, Vector3.ZERO, 28 * k); _crater(s, 16 * k)]])

# 万剣降臨: 身の丈をはるかに超える鋼の剣が次々に降って突き立ち、最後にまとめて砕け散る
func blades() -> void:
	var s := _stage(5.0); s.burn = 0; var k := s.k; var z := minf(k, maxf(s.dist / BIG / 55, 1)); var r := minf(22.0 * z, s.dist / BIG * .45); var long := minf(15.0 * z, s.dist / BIG * .4)   # 剣の大きさと散る広さは、的までの距離に収める。自分のそばには降らせない
	_launch(s)
	var swords := []; var back := s.grip() * Vector3(1, 0, 1); back = back.normalized() if back.length() > .1 else Vector3.BACK
	for i in 14:
		var a := i * 2.4; var at := _floor(s, Vector3(cos(a), 0, sin(a)) * r * sqrt((i + .5) / 14.0))   # 渦に並べると、円の中にむらなく散る
		var b := MeshInstance3D.new(); b.mesh = Fx.sword(); b.visible = false; s.add_child(b); swords.append(b)
		var from := at + (back * randf_range(.6, 1.6) + Vector3(randf() - .5, 0, randf() - .5) * .5 + Vector3.UP * 3).normalized() * long * 4   # 術者の側の空から、斜めに降る
		var way := Fx.toward(at - from).rotated(( at - from).normalized(), randf() * TAU).scaled_local(Vector3.ONE * long)
		Fx.flow(b, func(q): b.visible = true; b.transform = Transform3D(way, from.lerp(at - way.y * .72, q * q)), .45, .3 + i * .09).tween_callback(func():   # 刃の三割ほどが地に埋まる
			if s.p: m._dust(s.p, s.position + s.basis * at, Color(.4, .36, .32), 18, 8 * k, .9)
			_shake(.6); if s.p: _hit(s.position, r * BIG, 12 * k))
	Fx.script(s, [[2.9, func():
		for b in swords: Shape.spray(s, b.position + b.basis.y * .6, Color(.62, .64, .68), 12, long * 1.4, 1.1); b.queue_free()   # 砕けた鋼のかけら
		if s.p: m._dust(s.p, s.position, Color(.4, .36, .32), 110, 36 * k * BIG, 2.6)
		_shake(2.4); _smite(s, Vector3.ZERO, r); if s.p: _hit(s.position, r * BIG, 100 * k)
		_crater(s, 16 * k)]])

# 天断大刃: 身の丈をはるかに超える光の大刃で、見渡すかぎりを横一文字に薙ぐ
func sweep() -> void:
	var s := _stage(3.0); var k := s.k; var from := s.to_local(g.cam.position); from.y = 3
	var way := (-from).normalized() if Vector2(from.x, from.z).length() > 1 else Vector3.FORWARD; way.y = 0; way = way.normalized()
	var r := maxf(Vector2(from.x, from.z).length() * 1.25, 45.0) * minf(k, 2.5) / 2
	for i in 3:
		var n := Fx.slash(s, from, Basis.looking_at(way, Vector3.UP), r * (1 - i * .06), [MOON, Color.WHITE, AZURE][i], 1.1, 1.0)
		Fx.flow(n, func(q): n.basis = (Basis(Vector3.UP, lerpf(1.3, -1.3, q)) * Basis.looking_at(way, Vector3.UP)).scaled(Vector3.ONE * r * (1 - i * .06)), .65, i * .04)
	Fx.light(s, from + way * r * .5, MOON, r * 3, 8, .6); _launch(s)
	_shake(1.4)
	var steps := []
	for i in 9:
		steps.append([.05, func():
			var at := from + way.rotated(Vector3.UP, lerpf(1.2, -1.2, i / 8.0)) * r * .85; at.y = 0
			_burst(s, _floor(s, at) + Vector3.UP * 2, MOON, 9 * k, .7); _smite(s, at, 13 * k, false); _smite(s, from.lerp(at, .5) * Vector3(1, 0, 1), 11 * k, false)])
	steps.append([.3, g.progress.save])
	Fx.script(s, steps)

# 千樹縛鎖: 大地から巨木の根が噴き上がり、一帯の敵を絡め取って締め上げる
func roots() -> void:
	var s := _stage(5.5); var k := s.k; var z := minf(k, maxf(s.dist / BIG / 50, 1)); var r := minf(24.0 * z, maxf(s.dist / BIG * .6, 6)); var high := r * 1.4; var thick := r / 24   # 根の広がりは的までの距離に収める。自分の頭上まで覆わない
	_launch(s)
	for j in 10:
		var a0 := j * TAU / 10 + randf() * .4; var r0 := randf_range(.3, .85) * r; var turn := randf_range(3.0, 5.5) * (1 if j % 2 == 0 else -1); var top := randf_range(.6, 1) * high; var pts := PackedVector3Array()
		for i in 41: var q := i / 40.0; var a := a0 + q * turn; pts.append(Vector3(cos(a), 0, sin(a)) * r0 * (1 - q * .8) * (1 + .12 * sin(q * 17 + j)) + Vector3.UP * top * (q - .04))   # うねりながら的へ巻きつく。根元は地中から
		var rb := Fx.root(s, pts, randf_range(.9, 1.4) * thick, .12 * thick)
		Fx.flow(rb, func(q): Fx.put(rb, "k", minf(q * 3.5, 1.2)); Fx.put(rb, "fade", 1 - smoothstep(.8, 1, q)), 4.5, j * .07).tween_callback(rb.queue_free)
	if s.p: m._dust(s.p, s.position, Color(.3, .26, .2), 80, r * BIG, 2.0)
	var steps := [[.3, func():
		_shake(1.6); _smite(s, Vector3.ZERO, r)
		for f in g.monsters.list: if s.p and f.pos.distance_to(s.position) < r * BIG + f.big(): f.held = 5.0]]
	for i in 6: steps.append([.6, func(): _shake(.5); if s.p: _hit(s.position, r * BIG, 45 * k)])   # 締め上げる
	steps.append([.3, func(): _shake(1.8); if s.p: m._dust(s.p, s.position, Color(.3, .26, .2), 120, r * BIG * 1.5, 2.0); _hit(s.position, r * BIG, 120 * k)])   # 締め切る。光は出さず、土だけが舞う
	steps.append([.2, g.progress.save])
	Fx.script(s, steps)

# 時空断層: 時の流れそのものを裂く。裂け目の内側だけ時が千倍の速さで過ぎ、何もかもが風化する
func rift() -> void:
	var s := _stage(4.5); var k := s.k; var r := 20.0 * k; var high := 70.0 * k
	_launch(s)
	var a := s.grip(); var dir := (Vector3.UP * 2 - a).normalized(); var w := clampf(a.distance_to(Vector3.UP * 2) * .05, 1.0, r * .55)
	var from := a + dir * w * 3; var end := Vector3.UP * 2 + dir * high * .4
	var b := Fx.beam(s, MOON, 1.0)   # 裂け目: 手元から的を貫いて、その先まで伸びる光
	Fx.flow(s, func(q):
		Fx.span(b, from, from.lerp(end, minf(q * 8, 1)), w * (1 + .08 * sin(q * 60)) * (1 - pow(q, 6)))
		for n in b: Fx.put(n, "fade", .7 * (1 - pow(q, 5))), 3.6).tween_callback(func(): for n in b: n.queue_free())
	Fx.light(s, Vector3.UP * 10, MOON, 160 * k, 7, 3.4)
	# 的の上に縦の裂け目が開き、向こう側の宇宙がのぞく。手元からの光は奥へ向かうので、これがないと何が起きたか見えない
	var see := s.grip(); see.y = 0; see = see.normalized() if see.length() > .1 else Vector3.BACK
	var tall := minf(high * .9, s.dist / BIG * 1.4)   # 大きさは的までの距離に収める。近くで開くと縁が画面の外へ出てしまう
	var tear := Fx.part(s, Fx._keep("quad", func(): return QuadMesh.new()), "rift", MOON, {"aspect": 6.0})
	tear.basis = Basis.looking_at(-see, Vector3.UP) * Basis(Vector3.BACK, PI / 2 + .12) * Basis.from_scale(Vector3(tall, tall / 3, 1)); tear.position = Vector3.UP * tall * .45
	Fx.flow(tear, func(q): Fx.put(tear, "wide", .6 * sqrt(sin(PI * minf(q * 1.05, 1)))), 3.6).tween_callback(tear.queue_free)
	var steps := []
	for i in 10: steps.append([.3, func():
		_shake(.6); Fx.motes(s, Vector3.UP * 3, Color(.8, .8, .75), 40, r, .8, 0, .3 * k); _smite(s, Vector3.ZERO, r * (.4 + i * .06), false)
		Fx.slash(s, Vector3(randf() - .5, 0, randf() - .5) * r + Vector3.UP * high * randf_range(.15, .5), Basis(Vector3.UP, randf() * TAU) * Basis(Vector3.RIGHT, PI / 2 + randf_range(-.4, .4)), high * randf_range(.25, .45), [MOON, Color.WHITE].pick_random(), .4, .5)])
	steps.append([.3, func(): _burst(s, Vector3.UP * 3, Color.WHITE, r * 1.5, 1.2); _shake(2.2); _smite(s, Vector3.ZERO, r); if s.p: _hit(s.position, r * BIG, 160 * k)])
	Fx.script(s, steps)

# 手元から的へ撃ち出す光。術者が光に埋もれないよう、太さは距離で抑え、少し先から伸ばす
func _shot(s: Stage, to: Vector3, w: float, sec: float, col: Color) -> void:
	var a := s.grip(); var r := clampf(a.distance_to(to) * .012, .3, w); var from := a + (to - a).normalized() * maxf(r * 12, 4)
	var b := Fx.beam(s, col, 1.0)
	Fx.flow(s, func(q):
		Fx.span(b, from, from.lerp(to, minf(q * 6, 1)), r * (1 + .1 * sin(q * 80)) * (1 - pow(q, 4)))
		for n in b: Fx.put(n, "fade", 1 - pow(q, 4)), sec).tween_callback(func(): for n in b: n.queue_free())

# 天河瀑流: 水の大波が手前から奥へ押し寄せて、行く手をまとめて洗い流す
func cascade() -> void:
	var s := _stage(7.0); s.burn = 0; var k := s.k; var steps := []; var near := s.grip().z * .6; var far := -50.0 * k; var wide := 16.0 * k
	_launch(s)
	var w := MeshInstance3D.new(); w.mesh = Fx.wave(); w.material_override = Shape.shader("wave"); w.visible = false; s.add_child(w)
	var spot := func(q: float) -> Array:   # 波のいる所と、その高さ。術者のそばでは低く、進むほど高くなり、最後に崩れる
		var z := lerpf(near, far, q); return [z, clampf((near - z) * .3 + 1.5, 1.5, 5.0 * k) * (1 - smoothstep(.85, 1, q))]
	Fx.flow(w, func(q): var at: Array = spot.call(q); w.visible = true; w.transform = Transform3D(Basis.from_scale(Vector3(wide, at[1], at[1] * 1.5)), _floor(s, Vector3(0, 0, at[0])) - Vector3.UP * at[1] * .12), 3.8, .5)
	for i in 10:
		steps.append([.5 if i == 0 else .4, func():
			var at: Array = spot.call(i / 9.0)
			for x in [-.7, 0, .7]: Shape.spray(s, _floor(s, Vector3(x * wide, 0, at[0] - at[1])) + Vector3.UP * at[1] * .5, Color(.68, .73, .74), 30, at[1] * 3.5, 1.1, Vector3.UP, 1.6)   # 波頭のしぶき
			_shake(1.2); _smite(s, Vector3(0, 0, at[0]), 20 * k, false)])
	steps.append([.6, g.progress.save])
	Fx.script(s, steps)
