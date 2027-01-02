class_name Intro
# 閉じた場所の相手と出会った時の、登場の場面。ゲームの中でその場で動かす、短い映画。開始用の曲と一緒に始まる。
# 出会ったかどうかは Monsters.met が決める。見せるのは、相手ごとに、初めて出会った時と、倒して、また現れた後に出会った時の一度ずつ。それまで相手の姿はなく、台本の置いた物だけが見える (Foe.debut)
# 場面を足すには: SCENES に、曲の名 (Music.of) と台本を1行書く。台本は相手ごとに別のファイルで、次の六つを持つ。手本は life/intro_ice.gd
#   _init(相手)          出会う前の見え方を置く。部屋に入る前に呼ばれ、そのまま出会わないこともある。置いた物は、相手と一緒に消す
#   begin()              出会った。カメラはまだ人の目の所 (g.cam)。相手は眠っている。起こすのは台本
#   play(秒, 一コマの秒) -> [カメラ (星の座標の Transform3D), 画角]   毎コマ。秒は、鳴っている開始用の曲に合う。この間、相手の tick は呼ばれないので、動かすのは台本
#   finish()             終わり。最後まで見ても、途中で飛ばしても、ほかへ移っても、ここを一度だけ通る。借りた物 (明かり、壁、砂) はここで元へ戻し、相手を、起きて間合いをとっている姿にする
#   rest(一コマの秒)     視点が人の目へ戻る BACK 秒の間、毎コマ
#   static kit() -> Node3D   初めて描く物の見本。描く支度が済んでから出会う
# カメラは、閉じた場所の中に置く。技の音は鳴らさない (曲が下がる)
const SCENES := {
	"ice": preload("res://life/intro_ice.gd"),
	"void": preload("res://life/intro_void.gd"),
	"sky": preload("res://life/intro_sky.gd"),
	"crystal_hall": preload("res://life/intro_crystal_hall.gd"),
	"lumen": preload("res://life/intro_lumen.gd"),
}
const LEN := 6.0              # 開始用の曲がない時の、場面の長さ (秒)
const TAIL := .1              # 曲の終わりのこれだけ前に、元の視点へ戻りはじめる。続けて打つ音までは、相手を映しておく
const LATE := 1.0             # 曲が鳴りだすのを待つ、いちばん長い秒。読めない時も、場面は進む
const NEAR := .06             # 曲からこれより遅れない (秒)
const SKIP := .5              # これだけたてば、飛ばせる
const MASH := 1.5             # これより前は、前に押してから SKIP 秒あけて、新しく押した時だけ。出会う前からの連打で、場面が飛ばないように
const BACK := .9
const CALM := 1.5             # 終わってから、襲われない秒
const HINT := ["どれかのボタンで飛ばす", "触れると飛ばせます"]   # キーボードとパッド / 触る操作
static var shows := true      # 場面を見せるか。テストでは、intro.gd のほかは見せない
var g: Game
var on := false              # 場面の間。元の視点へ戻りきるまで
var t := 0.0                 # 始まってからの秒
var _len := LEN              # この場面の長さ
var tied := true             # 曲に合わせるか。テストは早回しなので、合わせない
var _wait := 0.0             # 曲が鳴りだすのを待った秒
var _scene: RefCounted
var _pushed := -1.0          # 前に何かを押した時 (t)
var _pull := {}              # 引き金を引いているか (軸 -> bool)。引いたままの細かい揺れを、押したと数えない
var _back := -1.0            # 戻りはじめてからの秒。負なら、まだ場面の中
var _from: Transform3D; var _fov := 75.0   # 戻りはじめた時のカメラ (星の座標)
var _calm := 0.0

func _init(game: Game) -> void: g = game; g.monsters.met.connect(_meet)

func safe() -> bool: return on or _calm > 0   # 人が攻めを受けない間か
func skippable() -> bool: return on and _back < 0 and t >= SKIP

# まだ会っていない相手の所に、出会う前の姿を置く。毎コマ、歩いた後に呼ぶ
func watch(dt: float) -> void:
	_calm = maxf(0, _calm - dt)
	for f in g.monsters.list:
		if not shows or f.ward == "" or not f.asleep or f.debut or g.monsters._known.has(f.ward) or not SCENES.has(Music.of(f)): continue
		var make: Script = SCENES[Music.of(f)]; f.debut = make.new(f)
		if f is Denizen: var more := Prewarm.steps(make.kit); f._stock = f._stock + more; g.prewarm.also(more)   # 支度が済むまで、出会わない (Denizen.meets)。番人の分は Monsters._hall

# 出会った (Monsters.met)
func _meet(f: Monsters.Foe, _first: bool) -> void:
	if not f.debut: return
	var sec := Music.opening(Music.of(f)); _scene = f.debut; f.debut = null; _scene.begin()
	_len = sec if sec > 0 else LEN; _wait = 0.0 if tied and sec > 0 else LATE; t = 0; _back = -1; _pushed = -1; on = true; g.shake = 0
	g.walker.vel = Vector3.ZERO
	for a in [JOY_AXIS_TRIGGER_LEFT, JOY_AXIS_TRIGGER_RIGHT]: _pull[a] = Input.get_joy_axis(0, a) > .5

# 歩く代わりに、毎コマ呼ぶ
func play(dt: float) -> void:
	var p := g.near; var now := g.sound.music.opened() if tied else -1.0
	if now > _len + .5: now = t   # ブラウザでは、混ぜてからの秒 (AudioServer) が、まれに桁のあふれた大きな数になる
	if now < 0 and _wait < LATE: _wait += dt   # 鳴りだすまで、始まりの絵で待つ
	else: _wait = LATE; t += dt * (clampf(1 + (now - t) * 4, .5, 1.5) if now >= 0 else 1.0); t = maxf(t, now - NEAR)   # 曲に、なめらかに合わせる。画面が止まって遅れた分は、飛ばして追いつく
	if _back < 0 and t >= _len - TAIL: _turn_back()
	if _back < 0: var q: Array = _scene.play(t, dt); cam(q[0], q[1]); return
	_back += dt; var k := smoothstep(0, BACK, _back); var eye := g.walker.eye(p); eye.origin -= p.position; _scene.rest(dt)
	cam(Transform3D(Basis(_from.basis.get_rotation_quaternion().slerp(eye.basis.get_rotation_quaternion(), k)), _from.origin.lerp(eye.origin, k)), lerpf(_fov, 75, k))
	if _back >= BACK: drop()

func cam(at: Transform3D, fov: float) -> void: g.cam.transform = Transform3D(at.basis, at.origin + g.near.position); g.cam.fov = fov

# 何かのボタンか、画面に触れた
func press(ev: InputEvent) -> void:
	var hit: bool = (ev is InputEventKey or ev is InputEventMouseButton or ev is InputEventJoypadButton or ev is InputEventScreenTouch) and ev.is_pressed() and not ev.is_echo()
	if ev is InputEventJoypadMotion and ev.axis >= JOY_AXIS_TRIGGER_LEFT: var now: bool = ev.axis_value > .5; hit = now and not _pull.get(ev.axis, false); _pull[ev.axis] = now
	if not hit: return
	if skippable() and (t >= MASH or _pushed < 0 or t - _pushed >= SKIP): leave()
	else: _pushed = t

# 途中でやめて、元の視点へ戻る。曲も、次の拍からふつうの曲になる
func leave() -> void:
	if _back >= 0: return
	g.sound.music.join(); _turn_back()

func _turn_back() -> void: _back = 0; _from = Transform3D(g.cam.transform.basis, g.cam.position - g.near.position); _fov = g.cam.fov; _scene.finish()

# 場面をすっかり終える。ほかの所へ移る時は、戻る動きを待たずに、ここを呼ぶ
func drop() -> void:
	if not on: return
	leave(); on = false; _scene = null; _calm = CALM; g.walker.vel = Vector3.ZERO; g.walker.rise = 0; g.monsters.busy = maxf(g.monsters.busy, CALM)
