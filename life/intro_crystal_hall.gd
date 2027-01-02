extends RefCounted
# 無数の輪の登場 (core/intro.gd)。水晶の大空洞。静かに浮いていた輪が、いちばん近い一つから順にこちらを向き、向く輪が波になって奥へ走り、いっせいに止まる
# みながこちらを向いた静けさのあと、四打で、大きい順に両端から並び、まん中の細い筒になり、いちばん強い一打で、光が筒を走り抜ける。音はすべて曲の中にある
# 場所は、どれも氷河の座標で、床のまん中 (Hoops.heart_) から測る。人は必ず -Z の口から入ってくる
const ONE := [0.0, .5, 1.0, 1.5]   # 輪が一つずつ向く時
const WAVE := Vector2(1.75, 3.35)  # 向く輪が、奥へ走る間
const STOP := 3.5
const LINE := [4.25, 4.5, 4.75, 5.0]   # 大きい順に四つに分けて、並ぶ時
const PEAK := 5.25; const END := 7.0
const FROM := Vector3(5, 12.5, 16); const TO := Vector3(-3, 11.5, -11)   # 筒の両端。どちらの口も大きく、まん中へ細くなる。片方だけ細いと、ツノに見える
const SWIFT := .8                  # 光が筒を抜けるまでの秒
var h: Hoops
var _eye: Transform3D; var _rank := PackedInt32Array(); var _hit := 0; var _lit := 0.0

# 出会う前: 輪は宙に浮いているだけ。眠っている姿が、そのまま物に見えるので、隠さない
func _init(hoops: Hoops) -> void: h = hoops

func begin() -> void:
	var g := h.g; _eye = h.into * Transform3D(g.cam.basis, g.cam.position - g.near.position); _eye.origin -= h.heart_; h.asleep = false; h._me = _eye.origin + h.heart_; h._sort()
	var all := range(h.rest.size()); all.sort_custom(func(a: int, b: int) -> bool: return h.size[a] > h.size[b]); _rank.resize(all.size()); for k in all.size(): _rank[all[k]] = k

func play(t: float, dt: float) -> Array:
	var g := h.g; var cam := _camera(t); _turn(t, dt)
	while _hit < 6 and t >= [0.0, STOP, LINE[0], LINE[1], LINE[2], PEAK][_hit]: g.shake = maxf(g.shake, [.5, .7, .25, .25, .3, 1.3][_hit]); _hit += 1
	return [h.back * Transform3D(cam[0].basis, cam[0].origin + h.heart_), cam[1]]

# k 番目に近い輪が、向きはじめる時
func _when(k: int) -> float: return ONE[k] if k < ONE.size() else lerpf(WAVE.x, WAVE.y - .2, pow(float(k - ONE.size()) / (h.rest.size() - ONE.size()), .8))

# 大きい方から k 番目の輪の、筒での所。0 が奥の口、1 が手前の口。一つおきに両端へ分ける
func _along(k: int) -> float: var off := .5 - .5 * pow(float(k) / (h.rest.size() - 1), .75); return .5 + (off if k % 2 == 0 else -off)

func _turn(t: float, dt: float) -> void:
	var n := h.rest.size(); var d := (TO - FROM).normalized(); var me := _eye.origin + h.heart_ + Vector3.UP * 1.2; h._clock += dt * (1 - smoothstep(WAVE.y, STOP, t))
	for k in n:
		var i := h._near[k]; var s := t - _when(k); var on := 0.0 if s < 0 else 1 - exp(-s * 9) * cos(s * 14)   # 少し行き過ぎて、止まる
		var at := h.rest[i] + Vector3(0, .28 * sin(h._clock * .45 + i * 1.7), 0); var own := h.own[i].rotated(Vector3.UP, .22 * sin(h._clock * .2 + i)); var to := (me - at).normalized() * (1.0 if h.own[i].dot(me - at) >= 0 else -1.0)
		var way := own.slerp(to, on) if own.dot(to) > -.99 else to; var hot := .10 + .36 * clampf(on, 0, 1) + (1.2 * exp(-s * 3) if s >= 0 else 0.0)
		if t >= STOP: hot += .8 * exp(-(t - STOP) * 3.5)
		var r := float(_rank[i]) / (n - 1); var j := mini(int(r * 4), 3); var go := clampf((t - LINE[j] + .02) / .28, 0, 1); go = 1 - pow(1 - go, 3)
		if go > 0:
			at = at.lerp(h.heart_ + FROM.lerp(TO, _along(_rank[i])), go); way = way.slerp(d if way.dot(d) >= 0 else -d, go).normalized(); hot = lerpf(hot, .22, go) + .5 * exp(-(t - LINE[j]) * 9)
			if t >= PEAK: var late := t - PEAK - _along(_rank[i]) * SWIFT; hot = .06 + (1.35 * exp(-late * 2.0) + .35 if late >= 0 else 0.0)
		h.at[i] = at; h.face[i] = way; h.heat[i] = hot; h.tone[i] = 0
	var run := (t - PEAK) / SWIFT; var at_ := h.heart_ + FROM.lerp(TO, run)   # 床にも、走る光が映る。光の輪そのものは、近くでは白い板に見えるので出さない
	h.room_.floor_.set_shader_parameter("bolts", PackedVector4Array([Vector4(at_.x, at_.y, at_.z, float(run >= 0 and run < 1.3)), Vector4.ZERO])); h._draw()

# カメラ [Transform3D, 画角]
func _camera(t: float) -> Array:
	var eye: Vector3; var to: Vector3; var fov := 75.0
	if t < WAVE.x:   # 人の目から、いちばん近い輪へ
		var first := h.rest[h._near[0]] - h.heart_; eye = _eye.origin; to = first.lerp(Vector3(0, 9, 0), smoothstep(.5, WAVE.x, t))
		return [Transform3D(Basis(_eye.basis.get_rotation_quaternion().slerp(Basis.looking_at(to - eye).get_rotation_quaternion(), smoothstep(0, .45, t))), eye), lerpf(75, 56, smoothstep(0, .5, t)) + 16 * smoothstep(1.0, WAVE.x, t)]
	elif t < LINE[0] - .05: var k := smoothstep(WAVE.x, STOP, t); eye = Vector3(lerpf(2, 1, k), lerpf(7, 9, k), -27); to = Vector3(0, lerpf(10, 11.5, k), 4); fov = 78
	else: var k := 1 - exp(-(t - LINE[0]) * 1.1); eye = Vector3(lerpf(-16, -15, k), lerpf(5, 6.5, k), 4); to = Vector3(2, 11.5, 2); fov = 84
	return [Transform3D(Basis.looking_at(to - eye), eye), fov]

func finish() -> void:
	if not is_instance_valid(h): return
	h._do("")   # 床に映る光も消える
func rest(dt: float) -> void: if is_instance_valid(h): h.pose(h.g.walker.pos - h.g.near.position, dt)
# 新しく描く物はない。輪は、相手の支度 (Hoops.kit) に入っている
static func kit() -> Node3D: return Node3D.new()
