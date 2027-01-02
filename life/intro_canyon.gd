extends RefCounted
# 息をする壁の登場 (core/intro.gd)。岩の壁のすぐそばを、目が滑る。曲の打ごとに面が脈打ち、砂が落ちる。砂は宙で止まり、壁のほうへ流れはじめる。目が下がって壁の全体が見えた時、いちばん強い一打で、壁が丸ごとふくらむ。
# 場所は、遺産の節の座標
const BEAT := [0.0, .5, 1.0]                             # 面が脈打ち、砂が落ちる時
const STOP := 1.5; const PULL := 2.0; const SWELL := 4.0; const TEAR := 5.0; const BLOW := 5.5   # 砂が止まる / 壁へ流れる / 壁全体がふくらむ / 割れ目が開く / 吐く
const HITS := [[0.0, .3], [.5, .4], [1.0, .5], [SWELL, 1.6], [TEAR, .9], [BLOW, .6]]   # [時, 揺れ]
const FAR := Vector3(-29.0, 3.9, -51.0)                  # 壁の全体が見える所
var b: Breather; var _dust: CPUParticles3D; var _gust: CPUParticles3D; var _puff: CPUParticles3D; var _done := 0; var _wall := Breather.MID.z   # 目が滑る高さの、岩の面のいちばん手前の z

func _init(foe: Breather) -> void: b = foe   # 出会うまでは、いつもの姿のまま
func begin() -> void:
	for i in 12: _wall = maxf(_wall, b._face[int(.36 * Breather.H) * Breather.W + int(lerpf(.15, .5, i / 11.0) * Breather.W)])
	b._calm = 0; b._full = 0; b._crest = -26.0
	_dust = b._stream(600, 3.0, Vector3(6, 2.5, .8), Vector3(-23.5, 10, _wall + 1.0), Vector3.DOWN, Color(.56, .45, .35, .75), .075); _dust.color_ramp = null; _dust.scale_amount_min = .02; _dust.initial_velocity_min = .2; _dust.initial_velocity_max = 1.0; _dust.gravity = Vector3.DOWN * 2.5; _dust.preprocess = .8; _dust.emitting = true
	_puff = b._stream(60, 1.3, Vector3(5, .5, .3), Vector3(-24, 9.2, _wall + .9), Vector3.DOWN, Color(.60, .48, .37, 1), 2.6); _puff.initial_velocity_min = 1.5; _puff.initial_velocity_max = 4.5; _puff.gravity = Vector3.DOWN * 2; _puff.emitting = true   # 打ごとに、岩棚からこぼれる土ぼこり

static func _hit(s: float, fall: float) -> float: return 0.0 if s < 0 else exp(-s * fall)
func play(t: float, dt: float) -> Array:
	var g := b.g; var beat := 0.0; for i in BEAT.size(): beat += _hit(t - BEAT[i], 7) * (1 - exp(-maxf(t - BEAT[i], 0) * 40)) * (.24 + .08 * i)
	var burst := 1 - exp(-maxf(t - SWELL, 0) * 9) * cos(maxf(t - SWELL, 0) * 11) if t > SWELL else 0.0
	b._full = lerpf(beat - 1.3 * smoothstep(PULL, SWELL - .15, t), 1.7, burst) + .4 * (1 - _hit(t - TEAR, 12)) * float(t > TEAR)
	if t > BLOW: b._full = lerpf(2.1, -.3, smoothstep(0, .8, t - BLOW))
	b._crest = lerpf(-26.0, Breather.MID.x, smoothstep(STOP, PULL + .3, t)); b._gape = minf(beat * 1.1, .4) + .05 * burst + .6 * (1 - _hit(t - TEAR, 10)) * float(t > TEAR); b._heat = .12 + .13 * smoothstep(SWELL, TEAR + .2, t); b.rake = smoothstep(STOP, PULL + .4, t) * (1 - smoothstep(BLOW, 6.4, t))
	b._tide = move_toward(b._tide, 3.5 * smoothstep(PULL, SWELL, t) if t < BLOW else -4.5, dt * 12); b._lay()
	# _heat は .25 まで。それより上は、戦いの間のだいだいになる (breath.gdshader)
	# 砂: 打つたびに落ち、宙で止まり、壁へ吸われる
	_dust.speed_scale = (.35 + 1.6 * BEAT.reduce(func(a: float, h: float) -> float: return maxf(a, _hit(t - h, 5)), 0.0)) * smoothstep(STOP, STOP - .12, t) if t < PULL else smoothstep(PULL, PULL + .5, t) * 1.6
	_puff.emitting = t < STOP; _puff.speed_scale = _dust.speed_scale
	if t > PULL and not _gust: _dust.gravity = Vector3(0, .4, -5); _gust = b._stream(500, 1.4, Vector3(8, 2.6, 7), Vector3(-20, 5.4, -49), Vector3(0, .02, -1), Color(.50, .40, .31, .6), .05); _gust.color_ramp = null; _gust.scale_amount_min = .012; _gust.emitting = true   # 部屋じゅうの砂が、壁へ吸われる
	if _gust: _gust.emitting = t < SWELL - .2; _gust.speed_scale = lerpf(.5, 2.6, smoothstep(PULL, SWELL, t))
	b._sand.emitting = t > PULL and t < SWELL; b._sand.speed_scale = lerpf(.6, 2.2, smoothstep(PULL, SWELL, t)); _dust.emitting = t < SWELL; b._wind.emitting = t > BLOW; b._wind.position.x = b._crest
	if _done < HITS.size() and t >= HITS[_done][0]:
		g.shake = maxf(g.shake, HITS[_done][1]); _done += 1
		if _done == 4: for k in 4: Shape.spray(b.p, b.cave.node.transform * Vector3(Breather.MID.x + (k - 1.5) * 4, 9, Breather.MID.z + 3), Color(.42, .24, .15), 26, 7, 1.6, b.cave.node.basis.z)
	return _look(t)

# カメラ。岩の面から 2 m の所を滑り、壁の全体が入るまで下がり、吐く息と一緒に、歩く人の目へ戻る
func _look(t: float) -> Array:
	var n := b.cave.node; var k := minf(t / STOP, 1); var x := lerpf(-27.5, -23.0, 1 - (1 - k) * (1 - k) * .6 - .4 * (1 - k)); var near := Vector3(x, 6.4, _wall + 2.7); var back := smoothstep(STOP - .1, PULL + .25, t)
	var at := near.lerp(FAR + Vector3(2.0, 0, -2.0) * (smoothstep(PULL, SWELL, t) - 1.5 * (1 - exp(-maxf(t - SWELL, 0) * 7))), back); var to := Vector3(x + 2.6, 7.0, _wall - .2).lerp(Vector3(-20.0, 7.8, -58.5), back)
	var cam := n.transform * Transform3D(Basis.looking_at(to - at), at); var fov := lerpf(62, 74, back) - 5 * (1 - exp(-maxf(t - SWELL, 0) * 3)); var home := smoothstep(BLOW, 6.4, t)
	if home > 0: var eye := b.g.walker.eye(b.p); eye.origin -= b.p.position; cam = Transform3D(Basis(cam.basis.get_rotation_quaternion().slerp(eye.basis.get_rotation_quaternion(), home)), cam.origin.lerp(eye.origin, home)); fov = lerpf(fov, 75, home)
	return [cam, fov]

func finish() -> void:
	for q: CPUParticles3D in [_dust, _gust, _puff]: if is_instance_valid(q): q.emitting = false; Fx.flow(q, func(_k: float) -> void: pass, 3.0).tween_callback(q.queue_free)   # 舞っている砂は、落ちきるまで残す
	if not is_instance_valid(b): return
	b._phase = -.01   # 曲の息の頭は、戻りはじめてから .1 秒後
	b._sand.emitting = false; b._sand.speed_scale = 1; b._crest = Breather.MID.x; b.wake()
func rest(dt: float) -> void: if is_instance_valid(b): b._wind.emitting = false; b.pose(b.g.walker.pos - b.p.position, dt)
static func kit() -> Node3D: return Node3D.new()   # 初めて描く物はない。部屋と相手の描き方だけで見せる
