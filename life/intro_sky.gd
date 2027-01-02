extends RefCounted
# 一枚の板の登場 (core/intro.gd)。何もない空がいきなりひるがえり、朱の面が視界いっぱいに現れる。打ごとに折り目が一本ずつ開いて、六つの面に折れて立つ。
# 朱が裏へ回ると、鏡は空に溶けて、だれもいなくなる。静けさのあと、空に細い折り目だけが光り、輪郭が戻って、朱の面がこちらを向く
# 場所は足場の座標で、人のいる側が +z になるように回した向き
const FOLDS := [0.25, 0.5, 1.0, 2.0]          # 折り目が開く時。間は倍ずつ
const AWAY := 2.2; const LOST := 3.1           # 朱が裏へ回りはじめる / 鏡が空に溶けきる
const LINES := 4.0; const SHAPE := 5.0         # 折り目だけが光る / 輪郭が戻りはじめる
const FACE := 5.5; const DONE := 5.88          # 朱の面がひるがえる
const WAY := [[0.0, Vector3(-3, 1.8, 19), Vector3(0, 15, 0), 66.0], [2.2, Vector3(-7, 1.6, 23), Vector3(0, 17, 0), 72.0], [4.0, Vector3(5, 1.9, 27), Vector3(0, 18, 0), 70.0], [6.0, Vector3(2, 1.8, 25), Vector3(0, 18, 0), 62.0]]   # カメラ [時, 目, 見る所, 画角]
var q: Lacquer; var _at := 0.0; var _done := 0

func _init(foe: Lacquer) -> void: q = foe   # 出会うまでは、いつもの姿のまま
func begin() -> void:
	var l := q.into * (q.g.walker.pos - q.p.position); _at = atan2(l.x, l.z); q.aim = _at; q._spun = 0; q.tilt = 0; q.creases = Vector3.ZERO; q.body.visible = true

static func _snap(s: float) -> float: return 0.0 if s <= 0 else 1 - exp(-s * 13) * cos(s * 17)   # 行き過ぎて、戻る
func play(t: float, _dt: float) -> Array:
	var folded := 0.0; for s: float in FOLDS: folded += _snap(t - s) * .21
	q.fold = lerpf(folded, .16, smoothstep(AWAY + .3, LOST, t)); q.fold = lerpf(q.fold, .75, smoothstep(SHAPE, DONE, t))
	q._flip = PI * (exp(-t * 16) + smoothstep(AWAY, LOST - .2, t) + smoothstep(FACE, DONE, t)); q._high = 1.0
	q._melt = maxf(exp(-t * 30), smoothstep(AWAY + .55, LOST, t) * (1 - smoothstep(SHAPE, DONE - .1, t)))
	q.heat = .30 * smoothstep(LINES, LINES + .25, t) * (.8 + .2 * sin(t * 23)) + .7 * smoothstep(SHAPE, FACE, t) * (1 - smoothstep(FACE, DONE, t)) if t > LINES else 0.0
	q.flash = .9 * exp(-t * 7); for s: float in FOLDS: if t >= s: q.flash = maxf(q.flash, .6 * exp(-(t - s) * 8))
	q._m.set_shader_parameter("melt", q._melt); q._lay()
	var hits := [0.0] + FOLDS + [SHAPE, FACE]
	if _done < hits.size() and t >= hits[_done]: q.g.shake = maxf(q.g.shake, [1.4, .8, .7, .6, .45, .4, .6][_done]); _done += 1
	var i := 0; while i < WAY.size() - 2 and t >= WAY[i + 1][0]: i += 1
	var k := smoothstep(WAY[i][0], WAY[i + 1][0], t); var at: Vector3 = WAY[i][1].lerp(WAY[i + 1][1], k); var to: Vector3 = WAY[i][2].lerp(WAY[i + 1][2], k); var b := Basis(Vector3.UP, _at)
	return [q.back * Transform3D(b * Basis.looking_at(to - at), b * at), lerpf(WAY[i][3], WAY[i + 1][3], k)]

# 途中で飛ばしても、終わりまで見ても、朱の面を見せて立っている
func finish() -> void:
	if not is_instance_valid(q): return
	q._flip = 0; q._melt = 0; q.fold = .75; q.aim = _at; q._m.set_shader_parameter("melt", 0.0); q.asleep = false; q._do("")
func rest(dt: float) -> void: if is_instance_valid(q): q.pose(q.g.walker.pos - q.p.position, dt)
static func kit() -> Node3D: return Node3D.new()   # 初めて描く物はない
