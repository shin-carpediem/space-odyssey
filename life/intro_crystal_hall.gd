extends RefCounted
# 無数の輪の登場 (core/intro.gd)。水晶の大空洞。部屋が暗く沈み、静かに浮いていた輪が、目の前の大きな一つから順にこちらを向き、向く輪が波になって奥へ走り、いっせいに止まる
# みながこちらを向いた静けさのあと、四打で、大きい順に両端から並び、まん中の細い筒になり、いちばん強い一打で、光が奥から手前へ走る。カメラは手前の口の正面へ回り、無数の輪が一つの穴になって、こちらへ迫る。音はすべて曲の中にある
# 場所は、どれも氷河の座標で、床のまん中 (Hoops.heart_) から測る。人は必ず -Z の口から入ってくる
const ONE := [0.0, .5, 1.0, 1.5]   # 輪が一つずつ向く時。向く輪は FIRST の順
const FIRST := [27, 8, 23, 6]      # 口に近く、初めは横を向いている、大きな輪 (Hoops.rest の番号)
const WAVE := Vector2(1.75, 3.35)  # 向く輪が、奥へ走る間
const STOP := 3.5
const LINE := [4.25, 4.5, 4.75, 5.0]   # 大きい順に四つに分けて、並ぶ時
const RUSH := 6.45; const NEARER := 5.5   # 筒が迫りはじめる時と、迫る隔たり (m)
const FACE := Vector3(1, 9, -27)   # 輪が向く所。カメラはここから見る
const DARK := .38                  # 場面の間の、部屋の明るさ。輪が、後ろの水晶に埋もれないように
const PEAK := 5.25; const END := 7.0
const FROM := Vector3(5, 12.5, 16); const TO := Vector3(-3, 11.5, -11)   # 筒の両端。どちらの口も大きく、まん中へ細くなる。片方だけ細いと、ツノに見える
const BOW := -13.0                  # 奥の口が、横へずれる隔たり (m)。まっすぐだと、正面から見て的に見える
const SWIFT := 1.25                # 光が筒を抜けるまでの秒
var h: Hoops
var _eye: Transform3D; var _rank := PackedInt32Array(); var _hit := 0; var _order := []; var _room: Array = []; var _g: Game

# 出会う前: 輪は宙に浮いているだけ。眠っている姿が、そのまま物に見えるので、隠さない
func _init(hoops: Hoops) -> void: h = hoops

func begin() -> void:
	var g := h.g; _eye = h.into * Transform3D(g.cam.basis, g.cam.position - g.near.position); _eye.origin -= h.heart_; h.asleep = false; h._me = _eye.origin + h.heart_; h._sort(); _order = FIRST + Array(h._near).filter(func(i: int) -> bool: return i not in FIRST)
	_g = g; var m := Grotto.mesh(); _room = [h.room_.gems.skin if h.room_.gems else null, m.surface_get_material(2), m.surface_get_material(3)].filter(func(q: Variant) -> bool: return q != null)
	var all := range(h.rest.size()); all.sort_custom(func(a: int, b: int) -> bool: return h.size[a] > h.size[b]); _rank.resize(all.size()); for k in all.size(): _rank[all[k]] = k

# 部屋の明るさ。描き方は場所のものなので、終わりで必ず 1 へ戻す
static func _dim(v: float, room: Array) -> void: for m: ShaderMaterial in room: m.set_shader_parameter("gain", v)

func play(t: float, dt: float) -> Array:
	var g := h.g; var cam := _camera(t); _turn(t, dt); _dim(lerpf(1, DARK, smoothstep(0, .5, t)), _room)
	while _hit < 6 and t >= [0.0, STOP, LINE[0], LINE[1], LINE[2], PEAK][_hit]: g.shake = maxf(g.shake, [.5, .7, .25, .25, .3, 1.3][_hit]); _hit += 1
	return [h.back * Transform3D(cam[0].basis, cam[0].origin + h.heart_), cam[1]]

# k 番目に近い輪が、向きはじめる時
func _when(k: int) -> float: return ONE[k] if k < ONE.size() else lerpf(WAVE.x, WAVE.y - .2, pow(float(k - ONE.size()) / (h.rest.size() - ONE.size()), .8))

# 筒の k (0 奥 〜 1 手前) の所と、そこでの向き。一打のあと bow が 0 から 1 へ上がり、奥ほど横へ曲がる
static func _pipe(k: float, bow: float) -> Array: var side := (TO - FROM).cross(Vector3.UP).normalized() * BOW * bow; return [FROM.lerp(TO, k) + side * (1 - k) * (1 - k), (TO - FROM - side * 2 * (1 - k)).normalized()]

# 大きい方から k 番目の輪の、筒での所。0 が奥の口、1 が手前の口。一つおきに両端へ分ける
func _along(k: int) -> float: var off := .5 - .5 * pow(float(k) / (h.rest.size() - 1), .75); return .5 + (off if k % 2 == 0 else -off)

func _turn(t: float, dt: float) -> void:
	var n := h.rest.size(); var d := (TO - FROM).normalized(); var me := h.heart_ + FACE; var push := d * NEARER * pow(clampf((t - RUSH) / (END - RUSH), 0, 1), 2); var bow := smoothstep(PEAK, 6.1, t); h._clock += dt * (1 - smoothstep(WAVE.y, STOP, t))
	for k in n:
		var i: int = _order[k]; var s := t - _when(k); var on := 0.0 if s < 0 else 1 - exp(-s * 6) * cos(s * 10)   # 少し行き過ぎて、止まる
		var at := h.rest[i] + Vector3(0, .28 * sin(h._clock * .45 + i * 1.7), 0); var own := h.own[i].rotated(Vector3.UP, .22 * sin(h._clock * .2 + i)); var to := (me - at).normalized() * (1.0 if h.own[i].dot(me - at) >= 0 else -1.0)
		var way := own.slerp(to, on) if own.dot(to) > -.99 else to; var hot := .12 + .55 * clampf(on, 0, 1) + (.8 * exp(-s * 3) if s >= 0 else 0.0)
		if t >= STOP: hot += .4 * exp(-(t - STOP) * 3.5)
		var r := float(_rank[i]) / (n - 1); var j := mini(int(r * 4), 3); var go := clampf((t - LINE[j] + .02) / .28, 0, 1); go = 1 - pow(1 - go, 3)
		if go > 0:
			var u := _along(_rank[i]); var spot := _pipe(u, bow); var face: Vector3 = spot[1]
			at = at.lerp(h.heart_ + spot[0] + push, go); way = way.slerp(face if way.dot(face) >= 0 else -face, go).normalized(); hot = lerpf(hot, .22, go)
			if t >= PEAK: var late := t - PEAK - u * SWIFT; hot = .06 if late < 0 else lerpf(lerpf(-.95, .12, smoothstep(.45, .85, u)), .85, exp(-late * 6.0))   # 走った後ろは、奥ほど暗く沈んで (負は、輪そのものを暗くする)、底の見えない穴になる
		h.at[i] = at; h.face[i] = way; h.heat[i] = hot; h.tone[i] = 0
	var run := (t - PEAK) / SWIFT; var at_ := h.heart_ + (_pipe(clampf(run, 0, 1), bow)[0] as Vector3)   # 床にも、走る光が映る。光の輪そのものは、近くでは白い板に見えるので出さない
	h.room_.floor_.set_shader_parameter("bolts", PackedVector4Array([Vector4(at_.x, at_.y, at_.z, float(run >= 0 and run < 1.3)), Vector4.ZERO])); h._draw()

# カメラ [Transform3D, 画角]
func _camera(t: float) -> Array:
	var eye: Vector3; var to: Vector3; var fov := 75.0
	var close := Vector3(-1.5, 9.5, -26.5); var front := Vector3(-1.5, 12.6, -15)   # 初めの三つの、正面
	if t < WAVE.x:   # 人の目から、退きながら昇って、目の前の大きな輪へ
		eye = _eye.origin.lerp(close, smoothstep(0, .5, t)); to = front
		return [Transform3D(Basis(_eye.basis.get_rotation_quaternion().slerp(Basis.looking_at(to - eye).get_rotation_quaternion(), smoothstep(0, .3, t))), eye), lerpf(75, 52, smoothstep(0, .5, t))]
	elif t < LINE[0] - .05: var k := smoothstep(WAVE.x, WAVE.x + 1.2, t); eye = close.lerp(FACE, k); to = front.lerp(Vector3(0, 11.5, 4), k); fov = lerpf(52, 78, k)
	else:   # 横から筒が並ぶのを見て、一打のあと、手前の口の正面へ回る
		var k := smoothstep(PEAK + .05, 6.3, t); var d := (TO - FROM).normalized(); var side := Vector3(-15.5, 6, 4); var bend := Vector3(-16, 9.5, -14); var end := TO + d * 10 + Vector3(-5, 1.5, 0)   # 口のまん中から外す。正面だと、的に見える
		eye = side.lerp(bend, k).lerp(bend.lerp(end, k), k); to = ((FROM + TO) / 2).lerp(TO - d * 4, k); fov = lerpf(80, 62, k)
	return [Transform3D(Basis.looking_at(to - eye), eye), fov]

func finish() -> void:
	if _room: _g.create_tween().tween_method(_dim.bind(_room), float(_room[0].get_shader_parameter("gain")), 1.0, Intro.BACK)
	if not is_instance_valid(h): return
	h._do("")   # 床に映る光も消える
func rest(dt: float) -> void: if is_instance_valid(h): h.pose(h.g.walker.pos - h.g.near.position, dt)
# 新しく描く物はない。輪は、相手の支度 (Hoops.kit) に入っている
static func kit() -> Node3D: return Node3D.new()
