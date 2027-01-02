extends RefCounted
# 氷晶兵の登場 (core/intro.gd)。人の足もとから、三打に合わせて氷の割れ目が奥へ走り、霜が広がる。畳みかけに合わせて氷の柱が一本ずつ、輪を描いて突き上がり、その陰で、番人の頭だけが床から昇ってくる。
# 登りつめる間に目へ火がともり、いちばん強い一打で氷をすべて砕いて身を起こす。続く二打で、腕を開き、こちらを向く。音はすべて曲の中にある。ここで技の音を鳴らすと、曲が下がってしまう
# 場所は、どれも石室の座標 (中心が原点、+Z が入口)
const HITS := [0.0, .75, 1.375]   # 重い三打。割れ目が伸びる時
const RISE := [1.5, 2.25, 3.0]    # 氷の輪が突き上がりはじめる時。.7 秒で一回りする
const PEAK := 4.5                 # いちばん強い一打
const ARMS := 5.25; const GAZE := 5.875   # そのあとの二打: 腕を開く / こちらを向く
const RINGS := [[14, 9.5, 5.0], [11, 7.0, 9.0], [9, 4.6, 14.0]]   # 輪ごとの [数, 半径, 高さ]
const PATH := 40                  # 人の足もとからまん中まで、床に生える霜の針の数
const STUB := .2                  # 出会う前の氷の高さ。伸びきった時の何倍か
const FACE := .5                  # 番人が、はじめに向いている向き。人のいる側から (ラジアン)
const SPLIT := 6                  # 一本の柱が割れる破片の数
const DEEP := 20.0; const LOW := 9.2   # 床の下に隠れている深さ / 氷の中にいる間の深さ (番人が自分で沈む 2 m は別)。口の帯は床の下で、目だけが床の上に出る
var w: Ward; var n: Node3D
var _eye: Transform3D; var _ice: MultiMeshInstance3D; var _pins: MultiMeshInstance3D; var _bits: MultiMeshInstance3D; var _crack: MeshInstance3D; var _mist: MeshInstance3D; var _puff: MeshInstance3D
var _done := 0; var _rng := RandomNumberGenerator.new(); var _set := []; var _row := []; var _fly := []; var _turn: Basis   # _turn: 人のいる側が +Z になる向き。人がどこから来ても、同じ場面になる
var _pose := [0.0, 0.0, 0.0]; var _over := 0.0   # 番人に足す構え [沈み, 前への傾き, 腕の開き] / 終わってからの秒

# 出会う前: 番人の姿はなく、まん中の床に低い氷の輪があり、冷気がはっているだけ
func _init(ward: Ward) -> void:
	w = ward; n = w.ruin; _rng.seed = 7; w.hide()
	for r: Array in RINGS: for i in r[0]: _set.append([RINGS.find(r), _stand(Vector3.BACK.rotated(Vector3.UP, (i + _rng.randf() * .5) * TAU / r[0]) * r[1] * _rng.randf_range(.85, 1.15), r[2] * _rng.randf_range(.65, 1.2), .35), i / float(r[0]), 1.0])
	_ice = _many(crystal(), _set.size()); _freeze(0); _mist = _own(_sheets(), {"amount": .35})

func begin() -> void:
	var g := w.g; var at := n.basis.inverse() * (g.cam.position - g.near.position - n.position); var r := Vector2(at.x, at.z).length(); _turn = Basis(Vector3.UP, atan2(at.x, at.z))
	_eye = Transform3D(_turn.inverse() * n.basis.inverse() * g.cam.basis, _turn.inverse() * at); w.asleep = false; w._up = 0
	for i in PATH:
		var k := (i + _rng.randf()) / PATH; var side := _rng.randf_range(-1, 1) * lerpf(1.0, 4.5, k) + signf(_rng.randf() - .5) * 1.3; var far := lerpf(r - 2, 9, k); if far > 13: side = -absf(side)   # カメラの通る側 (+X) には生やさない
		_row.append([k, _stand(_turn * Vector3(side, 0, far), _rng.randf_range(.4, 1.4), .5)])
	for q: Array in _set: if q[0] > 0 and absf((_turn.inverse() * (q[1] as Transform3D).origin).signed_angle_to(Vector3.BACK, Vector3.UP) + FACE) < .42: q[3] = .3   # 目の前の氷は低くして、目を隠さない
	_pins = _many(crystal(), PATH); _bits = _many(shard(), _set.size() * SPLIT); _bits.hide()
	for q: Array in _set: for i in SPLIT:   # 破片: [始まりの所, 大きさと向き, 速さ, 回る軸, 回る速さ]
		var s: Transform3D = q[1]; var at_ := s.origin + s.basis.y * (i + _rng.randf()) / SPLIT; var a := (_turn.inverse() * at_).signed_angle_to(Vector3.BACK, Vector3.UP) * -1 + _rng.randf_range(-.3, .3)
		if absf(a) < .75: a = (.75 + _rng.randf() * .3) * (1.0 if a > 0 else -1.0)   # カメラの前は、番人の全身が見えるように空ける
		var big := s.basis.y.length() * _rng.randf_range(.05, .22); var wide := _rng.randf_range(.35, .8)
		_fly.append([at_, Basis(Quaternion.from_euler(Vector3(_rng.randf(), _rng.randf(), _rng.randf()) * TAU)).scaled_local(Vector3(big * wide, big, big * wide * .7)), _turn * Vector3.BACK.rotated(Vector3.UP, a) * _rng.randf_range(7, 20) + Vector3.UP * _rng.randf_range(1, 9), Vector3(_rng.randf() - .5, _rng.randf() - .5, _rng.randf() - .5).normalized(), _rng.randf_range(2, 9)])
	var mid := Vector3(0, Crypt.FLOOR + .05, 0)
	_crack = Fx.part(n, _strip([[mid + _turn.z * r, mid, 0.0]] + range(6).map(func(i: int) -> Array: return [mid, mid + _turn * Vector3.BACK.rotated(Vector3.UP, (i + .5) * TAU / 6) * 17, .55])), "frost", Color(w.row[3])); w._own.append(_crack)
	_puff = _own(_card(), {"breath": true}); _puff.sorting_offset = 50

# --- 形 ---
# 床の割れ目の帯。lines は [始まり, 終わり, 伸びはじめる時 0〜1]
static func _strip(lines: Array) -> Mesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for q: Array in lines:
		var e: Vector3 = q[1] - q[0]; var side := e.normalized().cross(Vector3.UP) * 2.4
		for v: Array in [[0, -1], [1, -1], [1, 1], [0, -1], [1, 1], [0, 1]]: st.set_uv(Vector2(v[0], v[1])); st.set_uv2(Vector2(q[2], e.length())); st.add_vertex(q[0] + e * v[0] + side * v[1])
	return st.commit()

# 平らな面を一枚ずつ置く。edge は、その角の向かいの辺が、面と面の角か
static func _face(st: SurfaceTool, v: Array, edge: Vector3) -> void:
	var up: Vector3 = (v[2] - v[0]).cross(v[1] - v[0]).normalized()
	for i in 3: var c := Vector3.ONE - edge; c[i] = 1; st.set_normal(up); st.set_color(Color(c.x, c.y, c.z)); st.add_vertex(v[i])

# 氷の柱。高さ 1、根もとが 0。六角がゆがみ、肩の高さが面ごとに違い、先が片寄る。根もとに、小さい二本が寄り添う
static func crystal() -> Mesh: return Fx._keep("intro_crystal", func() -> Mesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var rng := RandomNumberGenerator.new(); rng.seed = 3
	for q: Array in [[1.0, Vector3.ZERO, Vector3.ZERO], [.46, Vector3(1.1, 0, .3), Vector3(0, 0, -2.2)], [.3, Vector3(-.7, 0, .9), Vector3(1.6, 0, 1.4)]]:   # 横は、高さの .12 倍ほどに縮めて使うので、傾きは大きめ
		var low := []; var high := []; var tip: Vector3 = Vector3(rng.randf_range(-.45, .45), 1, rng.randf_range(-.45, .45))
		for k in 6: var a := (k + rng.randf_range(-.25, .25)) * TAU / 6; var d := Vector3(cos(a), 0, sin(a)); low.append(d * rng.randf_range(.8, 1.05)); high.append(d * rng.randf_range(.55, .9) + Vector3.UP * rng.randf_range(.52, .86))
		var put := func(v: Vector3) -> Vector3: var s: float = q[0]; return Vector3(v.x * s * 1.3, v.y * s, v.z * s * 1.3) + q[1] + Vector3(-q[2].z, 0, q[2].x) * v.y * s
		low = low.map(put); high = high.map(put); tip = put.call(tip)
		for k in 6: var j := (k + 1) % 6; _face(st, [low[k], high[j], low[j]], Vector3(1, 0, 0)); _face(st, [low[k], high[k], high[j]], Vector3(1, 0, 1)); _face(st, [high[k], tip, high[j]], Vector3.ONE)
	return st.commit())

# とがった、不ぞろいな破片
static func shard() -> Mesh: return Fx._keep("intro_shard", func() -> Mesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var belt := [Vector3(1, .1, .1), Vector3(.1, -.25, .9), Vector3(-.8, .2, .3), Vector3(-.2, -.1, -.9)]
	for k in 4: var j := (k + 1) % 4; _face(st, [belt[k], Vector3(.15, 1.3, -.1), belt[j]], Vector3.ONE); _face(st, [belt[j], Vector3(-.2, -.9, .15), belt[k]], Vector3.ONE)
	return st.commit())

# 床をはう冷気: 高さの違う三枚の寝た板と、氷の根もとと体のまわりに立つ靄
const CARD := [[-1, -1], [1, -1], [1, 1], [-1, -1], [1, 1], [-1, 1]]   # 一枚の板の、角の順
static func _sheets() -> Mesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for y: float in [.25, .6, 1.0]: for v: Array in CARD: st.set_uv(Vector2(v[0], v[1])); st.set_uv2(Vector2.ZERO); st.add_vertex(Vector3(v[0] * 33, Crypt.FLOOR + y, v[1] * 33))
	for i in 30:
		var r := 4.0 + 9.0 * fposmod(i * .618, 1); var at := Vector3.BACK.rotated(Vector3.UP, i * 2.4) * r + Vector3.UP * Crypt.FLOOR; var size := Vector2(3.2 + 2.0 * fposmod(i * .37, 1), lerpf(3.4, 1.5, (r - 4) / 9))   # 内ほど高い
		for v: Array in CARD: st.set_uv(Vector2(v[0], v[1])); st.set_uv2(size); st.add_vertex(at)
	return st.commit()
static func _card() -> Mesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for v: Array in CARD: st.set_uv(Vector2(v[0], v[1])); st.set_uv2(Vector2.ZERO); st.add_vertex(Vector3(v[0], v[1], 0))
	return st.commit()

# 番人と一緒に消える物
func _own(mesh: Mesh, q: Dictionary) -> MeshInstance3D: var out := Fx.part(n, mesh, "chill", Color.WHITE, q); w._own.append(out); return out
func _many(mesh: Mesh, count: int) -> MultiMeshInstance3D: var out := _herd(mesh, count, Color(w.row[3])); n.add_child(out); w._own.append(out); return out
static func _herd(mesh: Mesh, count: int, col: Color) -> MultiMeshInstance3D:
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = mesh; mm.instance_count = count
	var out := MultiMeshInstance3D.new(); out.multimesh = mm; out.custom_aabb = AABB(Vector3(-40, -10, -40), Vector3(80, 60, 80)); out.material_override = Shape.shader("rime", {"vein": col, "heat": .3}); out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; return out
func _stand(at: Vector3, high: float, lean: float) -> Transform3D:
	var out := Vector3(at.x, 0, at.z).normalized(); var b := Fx.toward(Vector3.UP + out * lean * _rng.randf() + Vector3(_rng.randf() - .5, 0, _rng.randf() - .5) * lean) * Basis(Vector3.UP, _rng.randf() * TAU)
	var thick := high * _rng.randf_range(.07, .12); return Transform3D(b.scaled_local(Vector3(thick, high, thick)), Vector3(at.x, Crypt.FLOOR - .2, at.z))

# 初めて描く時に止まらないための見本 (Monsters._hall)
static func kit() -> Node3D:
	var out := Node3D.new(); out.add_child(_herd(crystal(), 1, Color.WHITE)); Fx.part(out, _strip([[Vector3.ZERO, Vector3.BACK, 0.0]]), "frost", Color.WHITE); Fx.part(out, _card(), "chill", Color.WHITE); return out

# --- 動き ---
# 氷が伸びる度合い。はじめに行き過ぎて、少し戻る
static func _grow(s: float) -> float: return 0.0 if s <= 0 else 1 - exp(-s * 16) * cos(s * 22)

func play(t: float, dt: float) -> Array:
	var g := w.g; var flame := smoothstep(3.4, PEAK, t); var late := maxf(t - PEAK, 0); var open := _grow(late * .42) if t >= PEAK else 0.0
	# 床と氷。針は、いちばん強い一打で消える
	for i in PATH: var q: Array = _row[i]; var s: Transform3D = q[1]; _pins.multimesh.set_instance_transform(i, s.scaled_local(Vector3.ONE * maxf(_grow(t - .1 - q[0] * 1.4) * (1 - smoothstep(0, .15, late)), .001)))
	Fx.put(_crack, "grow", HITS.reduce(func(a: float, h: float) -> float: return a + .334 * (1 - exp(-maxf(t - h, 0) * 9)), 0.0))
	Fx.put(_mist, "amount", .35 + .35 * smoothstep(0, .8, t) + .2 * exp(-late * 2.0) * float(t >= PEAK)); _freeze(t); for q: GeometryInstance3D in [_ice, _pins, _bits]: Fx.put(q, "heat", .3 + 1.6 * flame)
	while _done < RISE.size() and t >= RISE[_done]: _strike(_done); _done += 1
	if _done == RISE.size() and t >= PEAK: _done += 1; _break()
	if _done == RISE.size() + 1 and t >= ARMS: _done += 1; g.shake = maxf(g.shake, .9)
	# 番人
	w.visible = t > RISE[1]; w.slam = 9; w._up = clampf(open, 0, 1); w.fwd = n.basis * _turn.z.rotated(Vector3.UP, FACE * (1 - smoothstep(GAZE - .35, GAZE, t)))
	_pose = [lerpf(lerpf(DEEP, LOW, smoothstep(2.3, 3.7, t)), 0, open), .10 * (_grow((t - ARMS) * .6) if t > ARMS else 0.0), .5 * (_grow((t - ARMS) * .5) if t > ARMS else 0.0)]; _bend(1, dt)
	w._shine(.08 + 1.4 * flame * (.85 + .15 * sin(t * 26)) + 1.6 * exp(-late * 3.5) * float(t >= PEAK) + .9 * exp(-absf(t - ARMS) * 8) + 1.3 * exp(-absf(t - GAZE) * 7), lerpf(.3, Ward.LINES, smoothstep(PEAK - .05, PEAK + .3, t)) if t > .5 else lerpf(Ward.LINES, .3, t * 2), 0)
	var look := _look(t); _breathe(t, look[0]); return [_world(look[0]), look[1]]

# 番人の、ふだんの動きに、構えを k だけ足す
func _bend(k: float, dt: float) -> void:
	w.tick(w.g.near, w.g.walker.pos - w.g.near.position, dt); w.position -= w.pos.normalized() * _pose[0] * k; w.basis = w.basis * Basis(Vector3.RIGHT, _pose[1] * k)
	for i in 2: w._skel.set_bone_pose_rotation(w._arms[i], w._skel.get_bone_pose_rotation(w._arms[i]) * Quaternion(Vector3.BACK, _pose[2] * k * (1 if i else -1)))

# 氷の輪。低い所から一本ずつ突き上がり、いちばん強い一打で、破片に替わる
func _freeze(t: float) -> void:
	_ice.visible = t < PEAK; if _bits: _bits.visible = t >= PEAK
	if t < PEAK:
		for i in _set.size(): var q: Array = _set[i]; var s: Transform3D = q[1]; _ice.multimesh.set_instance_transform(i, s.scaled_local(Vector3.ONE * lerpf(STUB, q[3], _grow(t - RISE[q[0]] - q[2] * .7))))
		return
	var late := t - PEAK; var go := (1 - exp(-late * 1.8)) / 1.8; var left := 1 - smoothstep(.7, 1.3, late)
	for i in _fly.size():
		var q: Array = _fly[i]; var at: Vector3 = q[0] + q[2] * go - Vector3.UP * 9 * late * late; var spin: float = q[4] * go; at.y = maxf(at.y, Crypt.FLOOR + .15)
		_bits.multimesh.set_instance_transform(i, Transform3D((Basis(q[3], spin) * q[1]).scaled_local(Vector3.ONE * maxf(left, .001)), at))

func _strike(i: int) -> void:
	var g := w.g; var r: Array = RINGS[i]; g.shake = maxf(g.shake, .5 + .3 * i)
	for k in 5: Shape.spray(n, Vector3.BACK.rotated(Vector3.UP, k * TAU / 5) * r[1] + Vector3.UP * (Crypt.FLOOR + .3), Ward.CHIP.prism, 12, 9 + 3 * i, 1.0, Vector3.UP)

func _break() -> void:
	w.g.shake = maxf(w.g.shake, 1.4); Fx.motes(n, Vector3.UP * 9, Color(w.row[3]), 60, 16, 1.0, 0, .05)

# 目の前の、白い息。はじめの一打のあとに一度
func _breathe(t: float, cam: Transform3D) -> void:
	var k := clampf((t - .1) / 1.2, 0, 1); _puff.visible = k > 0 and k < 1; if not _puff.visible: return
	Fx.put(_puff, "age", t); Fx.put(_puff, "amount", .9 * smoothstep(0, .2, k) * smoothstep(1, .4, k))
	var at := cam * Transform3D(Basis.from_scale(Vector3.ONE * lerpf(.25, 1.1, sqrt(k))), Vector3(.12 * k, lerpf(-.5, -.15, k), -1.6)); _puff.transform = Transform3D(_turn * at.basis, _turn * at.origin)

# カメラ (_turn の向きの石室の座標)。人の目から、走る割れ目を追って低く入り、氷のそばを回り、床の近くから目を見上げて寄る。砕ける時は、足もとから全身を見上げる。口の帯は、上から見ると笑って見えるので、砕けるまでは床の下に置き、いつも下から見る
func _look(t: float) -> Array:
	var eye: Vector3; var to: Vector3; var fov := 75.0
	if t < RISE[0] - .1:
		var k := smoothstep(0, RISE[0] - .1, t); eye = _eye.origin.lerp(Vector3(0, 2.7, 20), k); to = Vector3(0, lerpf(4, 3.2, k), 0)
		return [Transform3D(Basis(_eye.basis.get_rotation_quaternion().slerp(Basis.looking_at(to - eye).get_rotation_quaternion(), smoothstep(0, .7, t))), eye), 75.0]
	elif t < 3.0: var k := inverse_lerp(RISE[0] - .1, 3.0, t); eye = Vector3.BACK.rotated(Vector3.UP, lerpf(.95, .45, k)) * lerpf(17, 19.5, k) + Vector3.UP * 2.3; to = Vector3(0, lerpf(3.5, 7, smoothstep(0, 1, k)), 0); fov = 64
	elif t < PEAK: var k := smoothstep(3.0, PEAK, t); eye = Vector3.BACK.rotated(Vector3.UP, lerpf(.55, .35, k)) * lerpf(20, 16.5, k) + Vector3.UP * 2.0; to = Vector3(0, lerpf(5.5, 4.8, k), 0); fov = lerpf(64, 56, k)
	else: var k := 1 - exp(-(t - PEAK) * 2.2); eye = Vector3(3.5, 2.2, lerpf(18.5, 21.5, k)); to = Vector3(0, lerpf(10.5, 9.5, k), 0); fov = lerpf(78, 72, k)
	return [Transform3D(Basis.looking_at(to - eye), eye), fov]
func _world(at: Transform3D) -> Transform3D: var b := n.basis * _turn; return Transform3D(b * at.basis, n.position + b * at.origin)

# 途中で飛ばしても、終わりまで見ても、同じ姿になる: 番人は起きて立ち、氷はもうない
func finish() -> void:
	for q: Node3D in [_ice, _pins, _bits]: if is_instance_valid(q): Fx.flow(q, func(k: float) -> void: q.position.y = -18 * k * k, Intro.BACK).tween_callback(q.queue_free)   # 残った氷は、床へ沈む
	for q: Array in [[_crack, "fade", 1.0], [_mist, "amount", .4], [_puff, "amount", 0.0]]: if is_instance_valid(q[0]): var it: MeshInstance3D = q[0]; Fx.flow(it, func(k: float) -> void: Fx.put(it, q[1], q[2] * (1 - k)), Intro.BACK).tween_callback(it.queue_free)
	if not is_instance_valid(w): return
	w.show(); w._up = 1; w._raise = 0; w.slam = 7; w._glow = .7; _over = 0; rest(0)
# 視点が戻る間。構えが解けていく
func rest(dt: float) -> void: if is_instance_valid(w): _over += dt; w.slam = 7; _bend(1 - smoothstep(0, Intro.BACK * .9, _over), dt)
