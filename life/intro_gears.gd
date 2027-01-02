extends RefCounted
# 折り板の登場 (core/intro.gd)。歯車の街の奥の広間。機械が回り、刻みが倍に詰まり、いっせいに止まる。静けさの中で、壁ぎわに立っていた板に、折り目が一本ずつ入る
# 二つ折りの脚になって二歩で来て、いちばん強い一打でまっすぐ立ち上がり、機械がまた回りだす。音はすべて曲の中にある
# 場所は、どれも広間のまん中 (Sheet.MID) から測る。人は必ず +Z の口から入ってくる
const FAST := 1.5; const HALT := 3.0
const CREASE := [3.5, 4.0]; const LAND := [4.5, 5.25]   # 折り目が入る時 / 足が着く時
const PEAK := 6.0; const END := 7.5
const PLAIN := Vector4(-12, 5, 0, 23.5); const SHOWN := Vector4(0, 7.5, 1, 28.2)   # 板に映る歯車 (sheet.gdshader の hall)。ふだんと、最後の一打。大きく、カメラから見た板のまん中に映る所へ
const WHEEL := Vector3(7.7, 9, -13.4)   # 奥の壁の、いちばん大きな歯車
var f: Sheet; var _works: Works; var _eye: Transform3D; var _run := 0.0; var _hit := 0; var _spin := 0.0

# 出会う前: 板は壁ぎわに立っているだけ。眠っている姿が、そのまま物に見えるので、隠さない
func _init(sheet: Sheet) -> void: f = sheet

func begin() -> void:
	var g := f.g; _eye = f.cave.node.transform.affine_inverse() * Transform3D(g.cam.basis, g.cam.position - g.near.position); _eye.origin -= Sheet.MID; _works = f.p.works; _run = _works.t
	f.asleep = false; f._stand(); f._minor = [Vector3(.17, .1, .5), Vector3(.33, -.16, -.7), Vector3(.5, 0, 0), Vector3(.69, .18, .8), Vector3(.84, -.08, -.5)] as Array[Vector3]

func play(t: float, dt: float) -> Array:
	var g := f.g; _run += dt * (2.0 if t < FAST else 5.0 if t < HALT else 0.0 if t < PEAK else 3.0); _works.t = _run   # 広間の機械の時計。終われば、そのまま、ふだんの速さで進む
	while _hit < 6 and t >= [0.0, FAST, HALT, LAND[0], LAND[1], PEAK][_hit]:
		g.shake = maxf(g.shake, [.4, .4, .9, .7, .8, 1.2][_hit]); f._jolt = [0.0, 0.0, 0.0, .12, .12, .2][_hit]
		if _hit in [3, 4]: _land(_hit - 2)   # 強く震わせると、面が白く飛ぶ
		_hit += 1
	_fold(t, dt); _spin += dt * 1.1 * smoothstep(PEAK, PEAK + .3, t); _look(smoothstep(LAND[0], LAND[1], t), f._m); var cam := _camera(t); return [f.cave.node.transform * Transform3D(cam[0].basis, cam[0].origin + Sheet.MID), cam[1]]

# 足が着いた所で、床の細かな鉄くずが跳ねる
func _land(n: int) -> void: for x: float in [-1.5, 0.0, 1.5]: Shape.spray(f.cave.node, Sheet.HOME + Vector3(x, .1, _far() * n), Color(.52, .42, .30), 12, 4.5, .9, Vector3.UP)
func _look(k: float, m: ShaderMaterial) -> void: m.set_shader_parameter("hall", PLAIN.lerp(SHOWN, k)); m.set_shader_parameter("spin", _spin)

static func _snap(s: float) -> float: return 0.0 if s <= 0 else 1 - exp(-s * 12) * cos(s * 18)   # 折り目が入る。少し行き過ぎて、戻る
func _far() -> float: return f.long * sin(Sheet.LEAN)   # 一歩の長さ

# 板の形。pose は、知らない動きの間は、形を変えずに映すだけ
func _fold(t: float, dt: float) -> void:
	var lean := Sheet.LEAN; var full := Sheet.FOLD; var n := 0; var up := 0.0; var bend := 0.0; var small := 0.0   # 何歩めか、立った姿からの傾き、まん中の折り目、細かな折り目
	if t < LAND[0]: var k := smoothstep(LAND[0] - .35, LAND[0], t); bend = lerpf(-.6 * _snap(t - CREASE[0]), -full, k); small = _snap(t - CREASE[1]) * (1 - .6 * k); up = lerpf(.25 * _snap(t - CREASE[0]), -lean, k)
	elif t < LAND[1]: var k := smoothstep(.05, 1, (t - LAND[0]) / (LAND[1] - LAND[0])); n = 1; up = lean * cos(PI * k); bend = full * cos(PI * k); small = .4 + .6 * sin(PI * k)
	else: var k := smoothstep(.1, 1, (t - LAND[1]) / (PEAK - LAND[1])); n = 2; up = lean * (1 - k); bend = full * (1 - k); small = .4 * (1 - k) + .5 * sin(PI * k)
	f.edge = Sheet.HOME + Vector3.BACK * _far() * n; f.fwd2 = Vector3.BACK; f.pitch = PI / 2 + up; f.creases = f._main(bend, small); _show(dt)
func _show(dt: float) -> void: f.act = "登場"; f.pose(f.g.walker.pos - f.g.near.position, dt); f.act = ""

# カメラ [Transform3D, 画角]
func _camera(t: float) -> Array:
	var eye: Vector3; var to: Vector3; var fov: float
	if t < FAST:   # 人の目から、板と、回る歯車へ
		var k := smoothstep(0, FAST, t); eye = _eye.origin + Vector3(0, .6, -1.5) * k; to = Vector3(3, 5.5, -12)
		return [Transform3D(Basis(_eye.basis.get_rotation_quaternion().slerp(Basis.looking_at(to - eye).get_rotation_quaternion(), smoothstep(0, .6, t))), eye), lerpf(75, 66, k)]
	elif t < HALT: var k := smoothstep(FAST, HALT, t); eye = Vector3(2.5, 4.5, -2).lerp(Vector3(4.2, 6, -6), k); to = WHEEL.lerp(Vector3(4.6, 6.5, -12.5), k); fov = 62
	elif t < LAND[0] - .1: var k := smoothstep(HALT, LAND[0], t); eye = Vector3(3.2, 2.6, lerpf(-1.5, -2.5, k)); to = Vector3(.2, 4.7, -11.6); fov = 60
	else: var k := smoothstep(LAND[1] + .1, PEAK, t); eye = Vector3(3, .9, 6.5).lerp(Vector3(1.5, .3, 3.1), k); to = Vector3(.3, 2.6, -3).lerp(Vector3(.2, 2.95, -1.3), k); fov = 62   # 床すれすれへ寄って、画面の上へはみ出す板を見上げる
	return [Transform3D(Basis.looking_at(to - eye), eye), fov]

# 途中で飛ばしても、終わりまで見ても、同じ姿になる: 板は二歩来た所に、まっすぐ立つ
func finish() -> void:
	if not is_instance_valid(f): return
	f.edge = Sheet.HOME + Vector3.BACK * _far() * 2; f.fwd2 = Vector3.BACK; f.pitch = PI / 2; f.creases = f._main(0); f._do(""); _show(0)
	var k: float = (f._m.get_shader_parameter("hall") as Vector4).z if f._m.get_shader_parameter("hall") != null else 0.0; f.g.create_tween().tween_method(_look.bind(f._m), k, 0.0, Intro.BACK)
func rest(dt: float) -> void: if is_instance_valid(f): _show(dt)
# 新しく描く物はない。板は、広間の支度 (Works) に入っている
static func kit() -> Node3D: return Node3D.new()
