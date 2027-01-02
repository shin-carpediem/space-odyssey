class_name Section extends Denizen
# 断面: 光の街の外の、黒い水の上 (world/lumen.gd) にだけいる。体は見えず、並んだ光の幕が通る所だけ、切り口が見える
# 攻めは二つ。寝て落ちる幕と、立って走る幕。どちらも、先に水へ橙の枠が出て、縁から寄る線がまん中に着いた時に来る。枠の外へ出ればよい
# いつ当てても少しは効き、幕が芯の穴を通る間 (穴の縁だけが明るい) は深く効く。傷が進むと欠け、最期は幕が一度だけ、ゆっくり全身を通って消える
# 形は shaders/section.gdshader の body。体の座標は、体のまん中が原点で、水の面は HIGH 下
const HIGH := 17.5
const SHEETS := 19
const YAW := .62               # 幕は、見る人の正面から少しよこへ振る。重なりがずれて見えて、止まった画面でも厚みが読める
const DEPTH := 11.0; const TALL := 16.5     # 幕の並ぶ奥行きの半分。立てた時と、寝かせた時
const BITES := [Vector4(7.0, 1.5, 3.0, 4.2), Vector4(1.0, -8.5, 1.0, 5.4), Vector4(.5, 12.0, -1.0, 5.6)]   # 傷が一段進むごとに欠ける所
const CORE := Vector3(-4.4, 3, -2)   # 芯の穴
const PARTS := [[Vector3(-5, 1.5, -2.5), Vector3(.333, .943, 0), 10.5, 3.9], [Vector3(3.6, -7.6, .5), Vector3(.987, .159, 0), 10.5, 2.9], [Vector3(5.4, 3.4, 3), Vector3(-.717, .697, 0), 9.0, 2.6]]   # 当たる所 [まん中, 向き, 半分の長さ, 太さ]
const FALL := .38; const RUN := 27.0; const LANE := 46.0   # 幕が落ちきるまでの秒 / 走る速さ (m/秒) と道の長さ
const FIX := 1.3; const PUSH := 12.0   # 枠が止まってから来るまでの秒 / 人を押す速さ

# --- 姿 ---
class Veil extends Node3D:
	var skins: Array[ShaderMaterial] = []; var _sheets: Array[MeshInstance3D] = []
	func _init() -> void:
		for side in 2: skins.append(Shape.shader("section", {"mirror": float(side)}))
		for i in SHEETS * 2:
			var n := MeshInstance3D.new(); var q := QuadMesh.new(); q.size = Vector2(38, 40); n.mesh = q; n.material_override = skins[i / SHEETS]; n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(n); _sheets.append(n)
	# eye: 見る人 (この節の座標) / sweep: 光っている幕の所 -1〜1 / lie: 幕の寝かた 0〜1 / show: いつも見える分と尾の長さ / stage: 傷の段
	func pose(eye: Vector3, sweep: float, lie := 0.0, keep := .05, tail := 7.0, core := 0.0, stage := 0, glow := 1.0) -> void:
		var flat := Vector3(eye.x, 0, eye.z).normalized().rotated(Vector3.UP, YAW * (1 - lie)); var way := flat.slerp(Vector3.UP, lie).normalized(); var reach := lerpf(DEPTH, TALL, lie); var turn := Basis.looking_at(-way, Vector3.UP if lie < .5 else -flat)
		for i in SHEETS * 2:
			var at := Transform3D(turn, way * ((i % SHEETS) / (SHEETS - 1.0) * 2 - 1) * reach); _sheets[i].transform = Transform3D(Basis.from_scale(Vector3(1, -1, 1)), Vector3.DOWN * HIGH * 2) * at if i >= SHEETS else at
		var flip := Transform3D(Basis.from_scale(Vector3(1, -1, 1)), Vector3.DOWN * HIGH * 2); var bites := PackedVector4Array(); for i in 3: bites.append(BITES[i] if i < stage else Vector4.ZERO)
		for side in 2:
			for q: Array in [["into", Projection((flip if side else Transform3D()) * global_transform.affine_inverse())], ["way", way], ["sweep", sweep * (reach + 1.5)], ["tail", tail], ["keep", keep], ["core", core], ["bites", bites], ["glow", glow]]: skins[side].set_shader_parameter(q[0], q[1])

var veil := Veil.new(); var ghost := MeshInstance3D.new(); var _skin := Shape.shader("section", {"tail": 1e4, "keep": 1.0})
var back: Transform3D; var into: Transform3D; var _clock := 0.0; var _turn := 0; var _gave := Vector3.ZERO; var _hit_ := false
var _sweep := -.3; var _lie := 0.0; var _tail := 2.0; var _core := 0.0; var _glow := 0.0; var _keep := 0.0
var _mid := Vector3.ZERO; var _face := 0.0; var _half := Vector2.ZERO   # 水の枠 [体の座標のまん中, 向き, 半分の大きさ]

func _init(game: Game, planet: Planet, c: Cave, key: String) -> void:
	super(game, planet, c, key); near = 13; wake_sec = 3.6; warn_sec = 3.0; strike_sec = 1.9; open_sec = 5.0; rest_sec = 2.6; gone = 9.5
	var l := p.lumen; l.stage.add_child(veil); veil.transform = l.in_town(Lumen.FIELD + Vector3.UP * HIGH); back = l.transform * veil.transform; into = back.affine_inverse()
	var q := QuadMesh.new(); q.size = Vector2(60, 40); ghost.mesh = q; ghost.material_override = _skin; ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; ghost.hide(); veil.add_child(ghost)
func _exit_tree() -> void: _mark(0); if is_instance_valid(veil): veil.queue_free()
func _bitten(v: Vector3) -> bool: return range(stage).any(func(i: int) -> bool: return v.distance_to(Vector3(BITES[i].x, BITES[i].y, BITES[i].z)) < BITES[i].w)
func bodies() -> Array[Vector4]:
	var out: Array[Vector4] = []
	for q: Array in PARTS: for k in 5: var v: Vector3 = q[0] + q[1] * q[2] * (k / 2.0 - 1); if not _bitten(v): var w := back * v; out.append(Vector4(w.x, w.y, w.z, q[3]))
	return out
func heart() -> Vector3: return back * CORE
func sheer() -> bool: return true
func soft() -> float: return lerpf(.55, 1.8, _core)

func enter(what: String) -> void:
	_gave = Vector3.ZERO
	match what:
		"wake": p.rang.emit("heave", back * Vector3.ZERO, .5, .6)
		"warn": _turn += 1; warn_sec = 3.0 - .25 * stage; _hit_ = false; if g: g.sound.spells.warn("chime", back * CORE, p, 1.0, .5 if _turn % 2 else .75)
		"strike": strike_sec = FALL + .9 if _turn % 2 else LANE / RUN + .3
		"open", "": _mark(0); ghost.hide()
# 枠の線の進み。幕が落ちきる時、走る幕なら道のまん中を通る時に、線もまん中に着く
func _near_hit() -> float: return clampf((t + (warn_sec if act == "strike" else 0.0)) / (warn_sec + (FALL if _turn % 2 else LANE / 2 / RUN)), .02, 1)
func _mark(k: float) -> void:
	var w := p.lumen.water; if w == null: return
	var v := veil.transform * _mid; w.set_shader_parameter("warn_at", Vector4(v.x, v.y, v.z, 0)); var d := veil.transform.basis * Vector3(cos(_face), 0, -sin(_face)); w.set_shader_parameter("warn", Vector4(_half.x, _half.y, atan2(-d.z, d.x), k))

# 枠の中での、人の所。x は幅、y は奥行き (まん中が 0)
func _in_mark(l: Vector3) -> Vector2: var q := (l - _mid).rotated(Vector3.UP, -_face); return Vector2(q.x, q.z)
func _aim(l: Vector3) -> void:
	if t > warn_sec - FIX: return
	var flat := Vector3(l.x, 0, l.z); var d := flat.normalized(); _face = atan2(d.x, d.z)
	if _turn % 2: _half = Vector2(7.0, 8.0); _mid = flat.limit_length(Lumen.WIDE - 6) - d * 3.5   # 怪物の側へ寄せる。足もとだけだと、怪物を見ている人の目に入らない
	else: _half = Vector2(4.2, LANE / 2); _mid = d * (LANE / 2 + 2)
	_mid.y = -HIGH
func _ghost(k: float, l: Vector3) -> void:   # k: 予兆の進み 0〜1、攻めの間は 1 より上
	ghost.visible = k > .25; if not ghost.visible: return
	var turn := Basis(Vector3.UP, _face); var size: Vector2; var at: Transform3D; var d := turn * Vector3.BACK
	if _turn % 2:   # 体から離れて、枠の上で寝て、落ちる
		size = _half; var come := smoothstep(.25, .75, k); var drop := clampf((k - 1) * strike_sec / FALL, 0, 1); var lie := Basis(Vector3.RIGHT, -PI / 2 * smoothstep(.4, .8, k))
		at = Transform3D(turn * lie, Vector3(0, 2, 0).lerp(_mid + Vector3.UP * 11, come)); at.origin.y = lerpf(at.origin.y, -HIGH + .15, drop * drop)
		if drop >= 1 and not _hit_:
			_hit_ = true; var q := _in_mark(l); p.rang.emit("shatter", back * _mid, .6, 1.2); if g: g.shake = maxf(g.shake, .9)
			if absf(q.x) < _half.x and absf(q.y) < _half.y and l.y + HIGH < 3: _gave = (turn * (Vector3(signf(q.x), 0, 0) if _half.x - absf(q.x) < _half.y - absf(q.y) else Vector3(0, 0, signf(q.y) if q.y else 1.0))).normalized()
		elif drop >= 1 and t > FALL + .15: _gave = Vector3.ZERO
	else:   # 枠の手前の端に立ち、道にそって走る
		size = Vector2(_half.x, 4.5); var go := maxf(t, 0) * RUN if act == "strike" else 0.0; at = Transform3D(turn, Vector3(0, 2, 0).lerp(_mid - d * LANE / 2 + Vector3.UP * 4.6, smoothstep(.25, .75, k)) + d * minf(go, LANE))
		if act == "strike": var q := _in_mark(l); _gave = (d + turn * Vector3.RIGHT * signf(q.x) * .6).normalized() if go < LANE and absf(q.x) < _half.x and absf(q.y + LANE / 2 - go) < 1.3 and l.y + HIGH < 8 else Vector3.ZERO
	ghost.transform = at; var fade := 1.0 if act != "strike" else 1 - smoothstep(strike_sec - .5, strike_sec - .05, t)
	var cut := Transform3D(Basis.looking_at(-Vector3(.5, 0, .87)).scaled(Vector3.ONE * (13.0 / size.x)), PARTS[0][0])   # 幕にうつる切り口は、いちばん長い一本だけ。いくつも写ると、顔に見える
	_skin.set_shader_parameter("into", Projection(cut * (veil.global_transform * at).affine_inverse())); _skin.set_shader_parameter("pane", size); _skin.set_shader_parameter("glow", smoothstep(.25, .5, k) * fade)
func reach(_m: Vector3) -> Vector3: return back.basis * _gave * PUSH

func pose(me: Vector3, dt: float) -> void:
	_clock += dt; if not p.lumen.sky.on: return
	var l := into * me; var want := [sin(_clock * .5) * .95, 0.0, 9.0, 0.0, 1.0, .05]   # 幕の所、寝かた、尾、芯、明るさ、いつも見える分
	var way := Vector3(l.x, 0, l.z).normalized().rotated(Vector3.UP, YAW); var mid := CORE.dot(way) / (DEPTH + 1.5)
	if asleep and dying < 0: want = [sin(_clock * .13) * .3 - .4, 0.0, 2.0, 0.0, .28, 0.0]
	else: match act:
		"wake": want[0] = lerpf(-1, .8, smoothstep(0, wake_sec, t)); want[4] = smoothstep(0, wake_sec * .6, t)
		"warn": _aim(l); want[1] = .55 if _turn % 2 else 0.0; want[0] = lerpf(.9, -.5, t / warn_sec); _mark(_near_hit()); _ghost(t / warn_sec, l)
		"strike": want[0] = -.5; want[1] = .55 if _turn % 2 else 0.0; want[4] = .7; _mark(_near_hit() if t < (FALL if _turn % 2 else LANE / RUN) else 0.0); _ghost(1 + t / strike_sec, l)
		"open": want[0] = mid; want[3] = smoothstep(.5, 1.1, t) * smoothstep(open_sec, open_sec - .7, t)
	if dying >= 0: var k := dying / gone; want = [lerpf(-1.05, 1.05, smoothstep(.08, .72, k)), 0.0, 60.0, 0.0, 1 - smoothstep(.78, .98, k), .35 * smoothstep(.55, .72, k)]
	var by := 1 - exp(-(3.0 if dying < 0 else 8.0) * dt); _sweep = lerpf(_sweep, want[0], by); _lie = lerpf(_lie, want[1], by); _tail = lerpf(_tail, want[2], by); _core = lerpf(_core, want[3], by * 1.5); _glow = lerpf(_glow, want[4], by); _keep = lerpf(_keep, want[5], by)
	veil.pose(l, _sweep, _lie, _keep, _tail, _core, stage if dying < 0 else 0, _glow)
func wounded() -> void:
	if g: g.shake = maxf(g.shake, 1.4)
	p.rang.emit("shatter", back * Vector3(BITES[stage - 1].x, BITES[stage - 1].y, BITES[stage - 1].z), .9, .8)
	if stage == 3: _mark(0); ghost.hide(); _sweep = -1.05; if g: g.sound.music.hush(6, 0, 1.5, 3)
