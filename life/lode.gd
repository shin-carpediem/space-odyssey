class_name Lode extends Monsters.Foe
# 鉱脈蛇。鉱脈がそのまま動き出した、とても長い体。地中を進み、離れた所から弧を描いて飛び出し、また潜る。ふだんは、人・船・街・遺構・海から離れた所で跳ぶ。攻める時は、土の盛り上がりが人へ走り、まわりを輪に囲み (予兆)、輪の中から飛び出す。輪の外へ歩いて出ればかわせる。
# 体は一本の道すじ (下からまっすぐ上がり、半分の楕円を描いて、まっすぐ下りる) に沿って流れる。_s は、頭が出口から進んだ道のり
const N := 26; const PITCH := .80; const AXIS := .62   # 節の数、間隔、体の芯の高さ (creatures/beasts.py と同じ)
const HIGH := 7.0; const WIDE := 12.0; const PACE := 3.8   # 弧の高さ、出る所から潜る所まで、秒速 (体の大きさ 1 あたり)
const NEAR := 150.0; const CLEAR := 85.0   # 弧の真ん中が、人からこれだけ離れる / 出入り口が、人と船からこれだけ離れる
const STAY := 70.0   # 人のまわりで跳んでいる秒
const STEPS := 48
var _a: Vector3; var _b: Vector3; var _s := -1.0; var _len := 0.0; var _table := PackedFloat32Array()   # 出る所と潜る所の向き / 楕円の、角度ごとの道のり
var _go_from: Vector3; var _way := 0.0; var _trip := 1.0   # 地中を行く道の始まりと、進んだ秒、かかる秒
var _mouths: Array[Clods] = []; var _dust: Array[CPUParticles3D] = []; var _ridge: Clods; var _passed := [0, 0]
var _pts: Array[Vector3] = []; var _p: Planet; var _wave := randf() * TAU; var _bones := PackedInt32Array(); var _fall := PackedFloat32Array(); var _rest: Array[Transform3D] = []
enum {UNDER, OUT}
const RUN := 2.4; const LOOP := 4.2; const BITE := 24.0; const LAND := 30.0; const FORCE := .5   # 走り寄る秒 / 輪に囲んで、飛び出すまでの秒 / 飛び出す所と落ちる所の、当たる半径 / 吹き飛ばす強さ
var _prey := 0; var _mark: Node3D   # 攻めの段: 0 なし 1 次に潜ったら 2 走り寄る 3 囲む 4 飛び出した / 前ぶれの載せ所
var state := UNDER
var _jaws := PackedInt32Array(); var _hinge: Array[Vector3] = []; var _dirt: ShaderMaterial; const GAPE := 1.08; const PETALS := 10   # 頭の板 (大きな五枚と、間を埋める五枚)と、開く軸 / 飛ぶ土の材質 / 開く角

func _init(k: String, at: Vector3, face: Vector3) -> void:
	super(k, at, face); gone = 2.6; girth = 1.0
	for i in N: _bones.append(_skel.find_bone("seg%02d" % i))
	for i in PETALS: var b := _skel.find_bone("jaw%d" % i); _jaws.append(b); var out := _skel.get_bone_rest(b).origin * Vector3(1, 1, 0); _hinge.append(out.normalized().cross(Vector3.FORWARD).normalized() * -1)
	_pts.resize(N + 1)
	var x := WIDE / 2 * big(); var y := HIGH * big(); var was := Vector2(-x, 0); _table.append(0)
	for i in range(1, STEPS + 1): var t := PI * i / STEPS; var q := Vector2(-cos(t) * x, sin(t) * y); _len += q.distance_to(was); was = q; _table.append(_len)
	var up := at.normalized(); var side := up.cross(face).normalized() * (1 if randf() < .5 else -1); _set_arc(up, side)   # 初めは、こちらに横腹を見せて跳ぶ

func _set_arc(mid: Vector3, along: Vector3) -> void:
	var half := WIDE / 2 * big() / pos.length(); _a = (mid - along * half).normalized(); _b = (mid + along * half).normalized()
func _enter_tree() -> void:
	_p = get_parent() as Planet
	if not _p: return
	var mi: MeshInstance3D = find_children("*", "MeshInstance3D", true, false)[0]; var m: ShaderMaterial = mi.get_surface_override_material(0).duplicate(); Beasts.dye(m, _p, pos.normalized(), form); _dirt = Clods.dirt(_p, pos.normalized(), form); mi.set_surface_override_material(0, m); skin = m
	_go_from = (_a * 1.0).slerp(_b, -.6); _trip = 2.4; _way = 0
func _exit_tree() -> void: _close()

# 道のりが u の所の、星の座標での位置
func _at(u: float) -> Vector3:
	var x := 0.0; var y := 0.0; var half := WIDE / 2 * big()
	if u <= 0: y = u
	elif u >= _len: x = 1; y = _len - u
	else:
		var i := clampi(_table.bsearch(u) - 1, 0, STEPS - 1); var t := PI * (i + inverse_lerp(_table[i], _table[i + 1], u)) / STEPS; x = (1 - cos(t)) / 2; y = sin(t) * HIGH * big()
	var d := _a.slerp(_b, x); var base := lerpf(_ga, _gb, x); var side := _a.cross(_b).normalized()
	return d * (_p.R + base + y) + side * sin(u * .021 + _wave) * half * .07
var _ga := 0.0; var _gb := 0.0

func tick(p: Planet, me: Vector3, dt: float, ship := me) -> void:
	var up := pos.normalized(); stride = 0; hurt = maxf(0, hurt - dt); held -= dt; down -= dt; born += dt; poise = maxf(0, poise - row[5] * .04 * dt)
	if dying >= 0: dying += dt; _crumble(dt); return
	var k := .15 if held > 0 and down <= 0 else .35 if down > 0 else 1.0   # 縛られても打たれても、宙で止まりはしない。遅くなるだけ
	if state == UNDER:
		_way += dt * k
		if _prey == 2 and _way >= _trip: _circle(p, me, ship)
		elif _way >= _trip:   # 着くまでに人が動いていれば、別の所を選び直す
			if _prey == 3 or _a != _b and fits(p, _a, me, ship) and fits(p, _b, me, ship): _burst(p)
			else: _next(p, me, ship)
		pos = _go_from.slerp(_a, clampf(_way / _trip, 0, 1)) if _prey != 3 else _around(_way / _trip * .86); pos *= p.R + p.ground(pos)
		if _ridge: _ridge.open(clampf(_way / _trip, 0, 1) * 1.05)
	else:
		_s += row[6] * dt * k; var mid := _a.slerp(_b, clampf(_s / _len, 0, 1) * .5 + .25); pos = mid * (p.R + p.ground(mid))
		if _s - N * PITCH * big() > _len: _close(); state = UNDER; _next(p, me, ship)
	var to := (_b - _a if _b != _a else _a - pos.normalized()).slide(pos.normalized()); if to.length() > 1e-5: fwd = to.normalized()   # 走り寄る間は、出る所と潜る所が同じ
	if not is_zero_approx(fwd.cross(pos).length()): _lay()

func _burst(p: Planet) -> void:
	if _prey == 3: _prey = 4; _landed = false; if is_instance_valid(_mark): Omen.disc(_mark, p, Assault._ground(p, _b), LAND, Color(row[3]), _len / row[6]); Beasts.dim(_mark)   # 落ちる所も、先に光る
	state = OUT; _s = 0; _passed = [0, 0]; _ga = p.ground(_a); _gb = p.ground(_b); _dust.clear()
	if _ridge: _ridge.settle(); _ridge = null
	for d in [_a, _b]:
		var c := Clods.mouth(p, d, big() * .62); _mouths.append(c)
		var s := Clods.plume(big() * .75, Beasts.soils(p, d)[0].lerp(Color(.5, .46, .4), .35)); s.transform = Transform3D(Fx.toward(d), d * (p.R + p.ground(d))); s.emitting = false; p.add_child(s); _dust.append(s)

func _close() -> void:   # 割れた口は沈み、土煙は薄れて消える
	for c in _mouths: if is_instance_valid(c): c.settle.call_deferred()
	for s in _dust: if is_instance_valid(s): s.emitting = false; s.create_tween().tween_callback(s.queue_free).set_delay(4.0)
	_mouths.clear(); _dust.clear()
	if is_instance_valid(_mark): _mark.queue_free()
	if is_instance_valid(_ridge): _ridge.queue_free()
	_ridge = null

# 次に跳ぶ所。人が見渡せる隔たりで、横腹を見せる向き。だめなら、潜ったまま少し待って探し直す
func _next(p: Planet, me: Vector3, ship: Vector3) -> void:
	if _ridge: _ridge.settle(); _ridge = null
	var from := pos.normalized(); if _prey == 4: _prey = 0
	if _prey == 1 and _chase(p, me, ship): return
	_prey = 0; if born > (STAY if hp >= row[5] else STAY * 3): leaving = true   # 人に追いつく速さなので、時が来たら自分から去る。去らないと、次の敵が現れない
	_go_from = from; _way = 0; _trip = 1.5; var m := me.normalized()
	for i in 14:
		var out := (from * p.R - me).slide(m); out = (out.normalized() if out.length() > 1 else Fx.toward(m).x).rotated(m, randf_range(-1.1, 1.1)); var mid := (m * p.R + out * (randf_range(700, 900) if leaving else randf_range(NEAR, NEAR + 90))).normalized()
		_set_arc(mid, mid.cross(out).normalized().rotated(mid, randf_range(-.5, .5)) * (1 if randf() < .5 else -1))
		if [_a, _b].all(func(d): return fits(p, d, me, ship)):
			_trip = clampf(from.angle_to(_a) * p.R / (row[6] * .8), 3.0, 9.0); _ridge = Clods.ridge(p, from, _a, big() * .9); return
	_a = from; _b = from

# --- 攻め ---
func striking() -> bool: return _prey > 0   # 前ぶれから、放ち終わるまで
func hunt(g: Game, p: Planet, me: Vector3) -> bool:
	if _prey > 0 or leaving or not fits(p, me.normalized(), Vector3.ZERO, g.ship.position - p.position): return false
	_prey = 1; if state == UNDER and _way > .3: _next(p, me, g.ship.position - p.position)
	return true

# 人の少し手前まで、土を盛り上げながら走る
func _chase(p: Planet, me: Vector3, ship: Vector3) -> bool:
	var m := me.normalized(); var to := (pos - me).slide(m)
	if not fits(p, m, Vector3.ZERO, ship) or to.length() < 1: return false
	_go_from = pos.normalized(); _a = (me + to.normalized() * BITE * 1.25).normalized(); _b = _a; _way = 0; _trip = maxf(RUN, pos.distance_to(me) / 75); _ridge = Clods.ridge(p, _go_from, _a, big() * .9); _prey = 2; return true

# 人のいる所を芯に決め、輪に囲む。芯はもう動かない。輪の中の地面が割れて光がもれ、強まりきると飛び出す
func _circle(p: Planet, me: Vector3, ship: Vector3) -> void:
	var m := me.normalized(); if _ridge: _ridge.settle(); _ridge = null
	if not fits(p, m, Vector3.ZERO, ship): _prey = 0; _next(p, me, ship); return
	var x := pos.slide(m).normalized(); if x.length() < .5: x = Fx.toward(m).x
	for i in 16:   # 落ちる所。街や海なら、向きを変える
		var to := -x.rotated(m, (i + 1) / 2 * .39 * (1 if i % 2 else -1)); _a = m; _b = (m * pos.length() + to * WIDE * big()).normalized()
		if fits(p, _b, me, ship): break
		if i == 15: _prey = 0; _b = _a; _next(p, me, ship); return
	_go_from = (m * p.R + x * BITE * 1.12).normalized(); _prey = 3; _way = 0; _trip = LOOP; _ridge = Clods.ring(p, m, _go_from, big() * .62)
	_mark = Assault._stage(p, self); Omen.disc(_mark, p, Assault._ground(p, m), BITE, Color(row[3]), LOOP); Beasts.dim(_mark); _toll = "heave"
func _around(k: float) -> Vector3: return _go_from.rotated(_a, TAU * k)
var _toll := ""; var _landed := true   # 鳴らす音 (音を知っている live が鳴らす) / 頭が落ちたか

func _hit_near(g: Game, d: Vector3, r: float) -> void:
	var at := d * (_p.R + _p.ground(d)); if not Assault._near(g, _p, at, r): return
	var out := (g.walker.pos - _p.position - at).slide(d); Assault.toss(g, out if out.length() > .5 else (_a - _b), FORCE)

static func fits(p: Planet, d: Vector3, me: Vector3, ship: Vector3) -> bool:
	var at := d * (p.R + p.ground(d)); return p.height(d) > p.sea + 2 and not p.in_city(d, 60) and not p.ruin_near(at, 130) and p.danger(d) == Vector3.ZERO and at.distance_to(me) > CLEAR and at.distance_to(ship) > CLEAR

# 節を道すじに並べる。背は、弧の外側を向く
func _lay() -> void:
	var sz := big(); var up := pos.normalized(); transform = Transform3D(Basis.looking_at(fwd, up).scaled_local(Vector3.ONE * sz), pos); visible = state == OUT and _a != _b
	if not visible: return
	var back := transform.affine_inverse()
	for i in N + 1: _pts[i] = back * _at(_s - (i - .5) * PITCH * sz)
	var gape := GAPE * smoothstep(sz * .5, sz * 1.5, _s) * (1 - smoothstep(_len * .5, _len * .8, _s))   # 閉じて突き破り、割れて開き、潜る前に閉じる
	skin.set_shader_parameter("gape", gape / GAPE)
	for i in PETALS: _skel.set_bone_pose_rotation(_jaws[i], Quaternion(_hinge[i], gape))
	for i in N:
		var t := (_pts[i] - _pts[i + 1]).normalized(); var y := Vector3.UP * -t.z + Vector3.FORWARD * -t.y; var b := Basis.looking_at(t, y.slide(t).normalized() if y.length() > .05 else Vector3.UP)
		b = b.rotated(t, sin(_s * .02 - i * .35 + _wave) * .22); _skel.set_bone_pose(_bones[i], Transform3D(b, (_pts[i] + _pts[i + 1]) / 2))

# 節が一つ出入りするたびに、地面が割れて跳ね、土が噴く
func live(g: Game, me: Vector3, _dt: float) -> void:
	if dying >= 0: return
	if _toll != "": g.sound.spells.hit(_toll, pos, _p, 1.2, .8, true); _toll = ""
	if _prey == 4 and not _landed and _s > _len: _landed = true; _hit_near(g, _b, LAND); g.sound.spells.hit("impact", _b * pos.length(), _p, 1.4, .85, true); Magic._ring(_p, Assault._ground(_p, _b), Color(row[3]), LAND * 1.1, .7)
	var near := clampf(1 - pos.distance_to(me) / 620, 0, 1)
	if state == UNDER: g.shake = maxf(g.shake, .5 * near * smoothstep(_trip - 1.6, _trip, _way)); return
	for q in 2:
		var gone_ := _s - (_len if q else 0.0); var n := clampi(int(gone_ / (PITCH * big())) + 1, 0, N) if gone_ > -big() * .4 else 0; _mouths[q].open(maxf(0, (gone_ + big() * 1.2) / (big() * 3)))
		var fresh: bool = gone_ < row[6] * 1.3; _dust[q].emitting = n > 0 and fresh   # 煙と土くれは、頭が通った時だけ。体が通りつづける間は、割れた縁が跳ねるだけ
		if n <= _passed[q]: continue
		var d: Vector3 = [_a, _b][q]; var at := d * (_p.R + _p.ground(d) + 1); var first: bool = _passed[q] == 0; _passed[q] = n
		_mouths[q].jolt(); g.shake = maxf(g.shake, (2.2 if first else .55) * near); if fresh: Clods.burst(_p, _dirt, at, 44 if first else 12, big() * (2.6 if first else 1.5), big() * (.30 if first else .17), 2.8 if first else 1.8)
		if first and q == 0: g.sound.spells.hit("crush", at, _p, 1.3 if _prey == 4 else .8, .8, true); if _prey == 4: _hit_near(g, _a, BITE)
		if first: g.magic._break(_p, Force.new(_p, _p.cities).targets(at, big() * 1.8).filter(func(t): return t.kind in [Fragile.TREE, Fragile.ROCK] and not _p.in_city(t.at.origin.normalized())), false)

func heart() -> Vector3:   # 弧のいちばん高い所に近い節。潜っている間は、足もとの土の中
	if state == UNDER: return pos - pos.normalized() * big() * 3
	return _at(clampf(_len / 2, _s - N * PITCH * big(), _s))
func crown() -> Vector3: return heart() + pos.normalized() * big()
# 空から落ちる技の当たる所は、地面の一点で来る。その真上にかかる節にも当たる
func _over(to: Vector3) -> float: var up := pos.normalized(); return to.slide(up).length() if to.dot(up) > 0 else to.length()
func within(at: Vector3, r: float) -> bool:
	if state == UNDER: return false
	for i in N: var u := _s - i * PITCH * big(); if u > 0 and u < _len and _over(_at(u) - at) < r + big() * .6: return true
	return false

# 倒れると、節がばらばらに落ちて、土に埋もれる
func _crumble(dt: float) -> void:
	if not visible: return
	if _fall.is_empty(): _fall.resize(N); _close(); for i in N: _rest.append(_skel.get_bone_pose(_bones[i]))
	for i in N:
		var t := dying - i * .025; if t < 0: continue
		var q := _rest[i]; var h := (transform * q.origin).length() - _p.R - _p.ground((transform * q.origin).normalized())
		if h > -big() * .3: _fall[i] += 34 * dt; q.origin.y -= _fall[i] * dt / big(); q.basis = q.basis.rotated(Vector3(sin(i * 2.1), cos(i * 3.3), sin(i)).normalized(), dt * 1.5)
		else: q.origin.y -= dt * .25
		_rest[i] = q; _skel.set_bone_pose(_bones[i], q)
