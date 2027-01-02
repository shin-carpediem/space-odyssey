extends RefCounted
# 黒い塊の登場 (core/intro.gd)。部屋の床を走る赤い筋の光が、曲の打ごとに一本ずつ、外の端からまん中へ飲まれて消える。残った奥の明かりの前に、光を返さない穴の形が重なり、最後の一打でその明かりも沈む。
# まっ暗で、何の音もしない間に、目は歩く人の所へ戻っている。場所は、部屋のまん中の床 (Lava.HALL) からの位置
const DRINK := [1.0, 1.8, 2.5, 3.1, 3.6, 4.0, 4.3]   # 筋が一本ずつ飲まれはじめる時。だんだん詰まる
const LAST := 5.8; const DARK := 6.1                  # 最後の一打 / まっ暗で、音のない所の始まり
const MUTE := [&"Out", &"Step", &"Spell"]             # 曲のほかの音
const WAY := [[0.0, Vector3(-11.5, 1.7, -6.5), Vector3(-5.5, -2.5, -3.5)], [2.5, Vector3(-9.0, 1.5, -5.5), Vector3(-3.0, -2.5, -2.0)], [5.2, Vector3(-10.4, 1.5, -1.3), Vector3(0, 4.9, 0)], [6.5, Vector3(-9.6, 1.5, -1.2), Vector3(0, 5.0, 0)]]   # カメラ [時, 目, 見る所]。塊は、床を見ている間は画面の上の外にいる
var u: Umbra; var _quiet := false

func _init(foe: Umbra) -> void: u = foe   # 出会うまでは、いつもの姿のまま
func begin() -> void: pass

# 飲まれた度合い (cellar.gdshaderinc の quench)
static func drunk(t: float) -> float:
	var out := 0.0
	for i in DRINK.size(): var long := minf(.6, DRINK[i + 1] - DRINK[i] if i < 6 else .5); out += clampf((t - DRINK[i]) / long, 0, 1)
	return out + clampf((t - LAST) / (DARK - LAST), 0, 1)

func play(t: float, _dt: float) -> Array:
	u.quench = drunk(t); u._cast("quench", u.quench); _mute(t >= DARK)
	if t >= DARK: _bulge(0, u.home); var eye := u.g.walker.eye(u.p); eye.origin -= u.p.position; return [eye, 75.0]
	var lurch := .05 * sin(t * 17) * smoothstep(4.3, 5.6, t) - .22 * smoothstep(5.5, 5.75, t)   # 息をためるように縮み、最後の一打で、こちらへ膨れ上がって明かりを隠す
	if t >= LAST: lurch = lerpf(-.22, 1, 1 - exp(-(t - LAST) * 14) * cos((t - LAST) * 15))
	var i := 0; while i < WAY.size() - 2 and t >= WAY[i + 1][0]: i += 1
	var k := smoothstep(WAY[i][0], WAY[i + 1][0], t); var at: Vector3 = WAY[i][1].lerp(WAY[i + 1][1], k); var to: Vector3 = WAY[i][2].lerp(WAY[i + 1][2], k); var n := u.cave.node
	var cam := n.transform * Transform3D(Basis.looking_at(to - at), Lava.HALL + at); _bulge(lurch, cam.origin)
	return [cam, lerpf(58, 64, smoothstep(2.5, 5.2, t))]

func _bulge(k: float, eye: Vector3) -> void:
	for i in 3: u.halves[i].set_shader_parameter("lurch", k); u.halves[i].set_shader_parameter("eye", (u.get_child(i) as Node3D).transform.affine_inverse() * (u.basis.inverse() * (eye - u.home)))
func _mute(on: bool) -> void:
	if on == _quiet: return
	_quiet = on; for b: StringName in MUTE: AudioServer.set_bus_mute(AudioServer.get_bus_index(b), on)

# 明かりは、戻る間に、部屋へ少しずつ返る (Umbra.pose)
func finish() -> void: _mute(false); if is_instance_valid(u): _bulge(0, u.home); u.wake()
func rest(dt: float) -> void: if is_instance_valid(u): u.pose(u.g.walker.pos - u.p.position, dt)
static func kit() -> Node3D: return Node3D.new()   # 初めて描く物はない。部屋と相手の描き方だけで見せる
