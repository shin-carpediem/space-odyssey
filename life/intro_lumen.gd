extends RefCounted
# 断面の登場 (core/intro.gd)。光の街の外の、黒い水の上。何もいない所へ、寝た幕が高みから落ちて、見えない体の切り口が上から下へ走る。次に、立った幕が横へ走る
# いちばん強い一打で、すべての幕が一度に光り、全身が見える。四つの低い脈で幕が消え、黒い水だけになる。終わりに、水へ橙の枠が出て、縁から線が寄り、まん中に着いた時に戦いが始まる
# 枠は攻めではないので、人の立つ所には出さず、終わりで必ず消す。音はすべて曲の中にある
# 場所は、どれも体の座標 (原点が体のまん中、水の面は HIGH 下) を、人のいる側が +Z になるように回したもの
const RUN := 1.75; const PEAK := 3.5; const PULSE := [4.25, 4.5, 4.75, 5.0]; const FRAME := 5.25; const END := 7.0
const FAR := 8.0              # 体のまん中から、枠のまん中まで (m)
const LOW := -Section.HIGH    # 水の面
var s: Section
var _eye: Transform3D; var _turn := Basis(); var _hit := 0; var _look := [0.0, 0.0, 0.0, 1.0, 0.0]   # いまの幕 [所, 寝かた, いつも見える分, 尾, 明るさ]

# 出会う前: 黒い水だけ
func _init(section: Section) -> void: s = section; s.veil.hide()

func begin() -> void:
	var g := s.g; var at := s.into * (g.cam.position - g.near.position); _turn = Basis(Vector3.UP, atan2(at.x, at.z));
	_eye = Transform3D(_turn.inverse() * s.into.basis * g.cam.basis, _turn.inverse() * at); s.asleep = false; s.veil.show()

func play(t: float, _dt: float) -> Array:
	var g := s.g; var cam := _camera(t); var me: Vector3 = _turn * cam[0].origin; _look = _veil(t)
	if _hit < 3 and t >= [0.0, RUN, PEAK][_hit]: g.shake = maxf(g.shake, [.5, .5, 1.1][_hit]); _hit += 1
	s.veil.pose(me.rotated(Vector3.UP, .35) if t >= RUN and t < PEAK else me, _look[0], _look[1], _look[2], _look[3], 0, 0, _look[4])   # 横へ走る幕は、正面からもう少し振る
	var d := _turn.z; s._half = Vector2(7, 6); s._face = atan2(d.x, d.z); s._mid = d * FAR + Vector3.UP * LOW; s._mark(0.0 if t < FRAME else clampf((t - FRAME) / (END - FRAME), .02, 1))
	return [s.back * Transform3D(_turn * cam[0].basis, me), cam[1]]

func _veil(t: float) -> Array:
	if t < RUN: var k := t / (RUN - .15); return [lerpf(.95, -1.15, k * k), 1.0, 0.0, 5.0, 1.15 * (1 - smoothstep(.85, 1.0, k))]
	if t < PEAK: var k := (t - RUN) / (PEAK - RUN - .1); return [lerpf(-1.05, 1.1, k), 0.0, 0.0, 6.0, 1.15 * (1 - smoothstep(.88, 1.0, k))]
	if t < FRAME:   # 全身。脈のたびに、光る幕が減っていく
		var n: int = PULSE.filter(func(q: float) -> bool: return t >= q).size(); var since: float = t - PULSE[n - 1] if n else t - PEAK
		return [.9, 0.0, 0.0, [1e3, 16.0, 7.0, 3.0, 3.0][n], (.55 + 1.2 * exp(-since * 4)) if n == 0 else [.5, .34, .2, 0.0][n - 1] + .12 * exp(-since * 12)]
	var k := (t - FRAME) / (END - FRAME); var go := pow(k, 1.5) * 3   # 幕が三度、だんだん速く横切る
	return [lerpf(-1, 1, fposmod(go, 1)) if go < 3 else 1.0, 0.0, 0.0, 7.0, lerpf(.25, .9, k)]

# カメラ [Transform3D, 画角]。人の目から、見上げながら退き、横へ回り、正面へ引いて全身を見せ、枠の手前へ戻る
func _camera(t: float) -> Array:
	var eye: Vector3; var to: Vector3; var fov := 75.0
	if t < RUN:
		eye = _eye.origin.lerp(Vector3(0, LOW + 2.4, 33), smoothstep(0, RUN, t)); to = Vector3(0, lerpf(5, -3, smoothstep(0, RUN, t)), 0)
		return [Transform3D(Basis(_eye.basis.get_rotation_quaternion().slerp(Basis.looking_at(to - eye).get_rotation_quaternion(), smoothstep(0, .6, t))), eye), fov]
	elif t < PEAK: var k := inverse_lerp(RUN, PEAK, t); eye = Vector3.BACK.rotated(Vector3.UP, lerpf(-.75, -.35, k)) * 32 + Vector3.UP * (LOW + 2.2); to = Vector3(0, -1, 0); fov = 66
	elif t < FRAME - .1: var k := 1 - exp(-(t - PEAK) * 1.6); eye = Vector3(3, LOW + 5, lerpf(37, 41, k)); to = Vector3(0, -3, 0); fov = 62
	else: var k := smoothstep(FRAME - .1, END, t); eye = Vector3(lerpf(6, 3, k), LOW + lerpf(8.5, 7, k), lerpf(35, 32, k)); to = Vector3(0, lerpf(-9, -7, k), 0); fov = 66
	return [Transform3D(Basis.looking_at(to - eye), eye), fov]

func finish() -> void:
	if not is_instance_valid(s): return
	s.veil.show(); s._do(""); s._sweep = _look[0]; s._lie = _look[1]; s._keep = _look[2]; s._tail = minf(_look[3], 20); s._glow = _look[4]; s._core = 0   # _do("") が、水の枠も消す
func rest(dt: float) -> void: if is_instance_valid(s): s.pose(s.g.walker.pos - s.g.near.position, dt)
# 新しく描く物はない。幕は、場所の支度 (Lumen.kit) に入っている
static func kit() -> Node3D: return Node3D.new()
