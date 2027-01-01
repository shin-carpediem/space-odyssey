class_name Bird extends Node3D
# 人を背に乗せて飛ぶ、大きな海鷲。呼べば、もう背の上にいる。降ろすと飛び去る。飛び方、姿勢、背からの眺めを受け持つ。鼻先は -Z、位置は体のまん中
enum Way { AWAY, RIDE, SINK, STAND, LEAVE }   # いない / 乗せて飛ぶ / 乗せたまま降りる / 降ろして立つ / 飛び去る
const BIG := 8.0             # 本物の何倍か。翼を広げて約 19 m
const TALL := 3.25           # 立っている時の、足もとから体のまん中まで
const SEAT := Vector3(0, 2.85, 1.55)   # 背に乗った人の目
const LOOK := {"skin": "feather", "relief": .002, "rough": .85, "sheen": .04, "iris": "d9b04a", "pupil": Vector2(.36, .36)}
# 姿勢。flap 上腕の上下 / hand 手の上下 / sweep 手を後ろへ引く / fold 翼を畳む / legs, shin, curl 脚と指 / tail 尾 / head 首の起こし / look 首の左右 / lift 体の起こし。書かないものは 0
const GLIDE := {"flap": .17, "hand": .10, "legs": 1.40, "curl": 1.15, "head": -.34}
const DIVE := {"flap": -.06, "hand": -.22, "sweep": .60, "legs": 1.40, "curl": 1.15, "head": -.40}
const FLARE := {"flap": .35, "hand": .25, "sweep": -.10, "legs": .10, "shin": .15, "tail": .45, "head": .45, "lift": .60}
const STOOD := {"fold": 1.0, "legs": .62, "tail": .10, "head": .50, "lift": .62}
const CROUCH := {"fold": .85, "legs": .20, "tail": .05, "head": .10, "lift": .22}
static func _full(p: Dictionary) -> Dictionary:   # 書いていないものを 0 で埋める
	var o := {}; for q in ["flap", "hand", "sweep", "fold", "legs", "shin", "curl", "tail", "head", "look", "lift"]: o[q] = float(p.get(q, 0.0))
	return o
signal flapped(force: float) # 翼を打ち下ろした
var way := Way.AWAY
var speed := 0.0
var vel := Vector3.ZERO
var turn := Vector2.ZERO     # 旋回の勢い (横、縦)
var bank := 0.0              # 体の傾き
var _next := 0.0; var _floor := 0.0   # 下の地面を、次に調べるまで / その高さ
var _p: Planet               # いる星
var _t := 0.0                # いまの way になってからの秒数
var _from := Vector3.ZERO; var _goal := Vector3.ZERO; var _face := Vector3.FORWARD; var _away := Vector3.FORWARD   # 飛び去りはじめる所 / 降りる所 / 鼻先の向き / 飛び去る向き (星の座標)
var _raise := 0.0            # 飛び去る時、地面に押し上げられている高さ
var _slow := 0.0             # 飛び去る時、上がりはじめるまでの秒数。張り出しの下では、くぐり抜けてから上がる
var _body: Node3D; var _sk: Skeleton3D; var _plumage: ShaderMaterial
var _limbs: Array[PackedInt32Array] = []; var _spine: PackedInt32Array; var _pose := _full(STOOD); var _beat := 0.0; var _work := 0.0   # 羽ばたきの刻みと強さ

func _init() -> void: visible = false

# 体を着ける。呼ばれたコマで止まらないよう、画面が出たら裏で読み、読み終えたら、隠したまま着けておく (tick)。間に合わなければ、その場で読む
const FILES: Array[String] = ["res://creatures/earth/eagle.glb", "res://creatures/earth/eagle.png", "res://creatures/earth/eagle_far.png"]
var _asked := false
func _wear() -> void:
	if _body: return
	_body = Pelt.dress("eagle", LOOK, BIG); add_child(_body); _sk = _body.find_children("*", "Skeleton3D", true, false)[0]
	for m: MeshInstance3D in _body.find_children("*", "MeshInstance3D", true, false): m.custom_aabb = m.get_aabb().grow(.8)   # 翼を振り上げても、画面の端で消えない
	_plumage = (_body.find_child("near", true, false) as MeshInstance3D).get_surface_override_material(0)
	for side: String in ["_R", "_L"]: _limbs.append(PackedInt32Array(["wing", "fore", "tip", "foot", "leg", "shin"].map(func(q: String) -> int: return _sk.find_bone(q + side))))
	_spine = PackedInt32Array(["tail", "neck", "head"].map(func(q: String) -> int: return _sk.find_bone(q)))

func _go(to: Way) -> void: way = to; _t = 0; _next = 0; visible = to != Way.AWAY

# --- 飛び方 ---
const CRUISE := Vector2(75, 150)     # ふつうに飛ぶ速さ。低い所と高い所
const SPRINT := Vector2(150, 380)    # 力いっぱい羽ばたく速さ
const FASTEST := 480.0               # 急降下でも、これより速くはならない
const FALL := 62.0                   # 急降下の勢い (m/秒²)

func stop() -> void: speed = 0; vel = Vector3.ZERO; turn = Vector2.ZERO; bank = 0

# どこを向いていても、いまの向きから続ける。basis を置きかえれば、そこから飛ぶ
func steer(mouse: Vector2, near: Planet, alt: float, dt: float) -> void:
	var move := Controls.move(); var boost := Controls.on("boost"); var up := (position - near.position).normalized(); var nose := -basis.z
	var high := smoothstep(20, 420, alt); var top := lerpf(SPRINT.x, SPRINT.y, high) if boost else lerpf(CRUISE.x, CRUISE.y, high)
	var climb := nose.dot(up); var want := top if boost else top * move.y if move.y > 0 else 0.0 if move.y < -.2 else 42.0   # 何もしなければ、ゆっくり滑空する。引くと、その場で羽ばたく
	speed += (want - speed) * (1 - exp(-dt * (1.5 if move.y < -.2 else 1.1 if want > speed else .22)))   # 勢いは、なかなか落ちない
	speed = clampf(speed - climb * FALL * dt * (1.0 if climb < 0 else .4) * smoothstep(5, 60, speed), 0, FASTEST)
	var hand := mouse * .0022 / maxf(dt, .004) + Vector2(move.x * 1.05 if absf(move.x) > .2 else 0.0, 0)
	turn = turn.lerp(hand.limit_length(2.2), 1 - exp(-7 * dt))
	var flat := nose.slide(up); flat = flat.normalized() if flat.length() > .02 else basis.y.slide(up).normalized() * -signf(climb)
	var pitch := clampf(asin(clampf(climb, -1, 1)) - turn.y * dt, -1.35, 1.15)
	flat = flat.rotated(up, -turn.x * dt)
	var body := Loft.level(Basis.looking_at(flat, up) * Basis(Vector3.RIGHT, pitch), up, Loft.room(near, position), speed, dt)
	bank = lerpf(bank, clampf(-turn.x * .75, -1.05, 1.05), 1 - exp(-3.5 * dt))
	basis = (body * Basis(Vector3.BACK, bank)).orthonormalized()
	vel = Loft.hold(vel.lerp(-basis.z * speed, 1 - exp(-4 * dt)), up, Loft.room(near, position))
	var strain := 1.0 if boost or speed < 25 else clampf((want - speed) / 40, 0, .85); strain = maxf(strain, smoothstep(.12, .4, climb) * .85)
	if strain < .3 and sin(_t * .9) > .35: strain = .45   # 滑空のあいだに、ときどき打つ
	var dive := smoothstep(.22, .75, -climb); _t += dt
	var glance := (smoothstep(.8, .95, sin(_t * .52)) - smoothstep(.8, .95, sin(_t * .37 + 2.5))) * (1 - dive) * smoothstep(.5, .1, absf(turn.x))   # ときどき、右や左の下を見る
	_wing(strain * (1 - dive), dt); _bend(_between(GLIDE, DIVE, dive).merged({"look": glance * .75}, true), 3.5, dt)

# 地面や建物に当たった。勢いは、ぶつかった分だけ失う
func graze(away: Vector3) -> void:
	var hit := maxf(0, -vel.dot(away)) / maxf(speed, 1); vel = vel.slide(away); speed *= 1 - .5 * clampf(hit, 0, 1)

func aim_camera(cam: Camera3D, dt: float) -> void:
	cam.transform = seat(); cam.fov = lerpf(cam.fov, 75 + 13 * smoothstep(140, FASTEST, speed), 1 - exp(-2.5 * dt))
# 背からの眺め。傾きは体の六割にとどめ、羽ばたきでわずかに上下する
func seat() -> Transform3D:
	var b := basis * Basis(Vector3.BACK, -bank * .4)
	return Transform3D(b * Basis.from_euler(Vector3(-.07 - turn.y * .04, -turn.x * .06, 0)), position + b * SEAT + basis.y * _heave() * .28 * Settings.shake)
func _heave() -> float: return sin(_beat - .5) * .16 * _work   # 打ち下ろすと、体が持ち上がる

# --- 羽ばたきと姿勢 ---
func _wing(force: float, dt: float) -> void:
	_work = lerpf(_work, force, 1 - exp(-3 * dt)); var was := _beat; _beat += dt * lerpf(4.6, 7.2, _work)
	if floorf((_beat - 1.2) / TAU) != floorf((was - 1.2) / TAU) and _work > .12: flapped.emit(_work)

static func _between(a: Dictionary, b: Dictionary, k: float) -> Dictionary:
	var o := a.duplicate()
	for q: String in b: o[q] = lerpf(a.get(q, 0.0), b[q], k)
	for q: String in a: if not b.has(q): o[q] = a[q] * (1 - k)
	return o

func _bend(to: Dictionary, rate: float, dt: float) -> void:
	var by := 1 - exp(-rate * dt)
	for q: String in _pose: _pose[q] = lerpf(_pose[q], to.get(q, 0.0), by)
	if _body == null: return
	var fold: float = _pose.fold; var flap: float = _pose.flap; var palm: float = _pose.hand; var pull: float = _pose.sweep; var head: float = _pose.head; var legs: float = _pose.legs
	var open := 1 - fold; var amp := .62 * _work * open; var up_ := maxf(0, -sin(_beat)) * _work   # 振り上げる時は、手を少し引いて空気を逃がす
	var arm := (flap + cos(_beat) * amp) * open; var hand := (palm + cos(_beat - .95) * amp * .75) * open; var sweep := pull + up_ * .28 * open
	var small := Vector3(lerpf(1, .70, fold), 1, lerpf(1, .62, fold)); var toes := Vector3(-_pose.curl, 0, 0); var shin := Vector3(_pose.shin, 0, 0)
	for i in 2:
		var k := 1.0 - 2 * i; var b: PackedInt32Array = _limbs[i]   # 右、左
		_turn(b[0], Vector3(-.55 * fold, (-1.38 * fold - sweep * .25) * k, arm * k)); _turn(b[1], Vector3(0, (.16 * fold + sweep * .1) * k, arm * -.35 * k)); _turn(b[2], Vector3(0, (-sweep - .10 * fold) * k, hand * k))   # 畳むと、背に沿って後ろを向き、屋根のように重なる
		_sk.set_bone_pose_scale(b[0], small); _turn(b[3], toes); _turn(b[4], Vector3(-legs, 0, 0)); _turn(b[5], shin)
	var gaze := clampf(-turn.x * .45, -.6, .6) + float(_pose.look); var tail: float = _pose.tail; var lift: float = _pose.lift
	_turn(_spine[0], Vector3(tail, 0, -bank * .35)); _turn(_spine[1], Vector3(-head * .5, gaze * .35, 0)); _turn(_spine[2], Vector3(head * .75 if head < 0 else -head * .5, gaze * .75, 0))   # 滑空では首を伸ばし、顔だけは前を向く
	_body.transform = Transform3D(Basis(Vector3.RIGHT, lift).scaled_local(Vector3.ONE * BIG), Vector3(0, _heave(), 0))
	_plumage.set_shader_parameter("wind", .25 + clampf(speed / 200, 0, 1.6) + _work * .5)
func _turn(b: int, r: Vector3) -> void: _sk.set_bone_pose_rotation(b, Basis.from_euler(r).get_rotation_quaternion())

# --- 呼ばれて乗せる、降りる、飛び去る ---
# 頭の上が開けているか。石室、洞窟、低い張り出しの下では違う
static func open(p: Planet, me: Vector3) -> bool: var up := me.normalized(); return p.gloom_at(me) == 0 and p.crags(me).reach(me + up * 2, up, 70) >= 70

# 呼んだ人を、すぐ背に乗せて飛んでいる。me は人の足もと、face は人の向き
func carry(p: Planet, me: Vector3, face: Vector3) -> void:
	_wear(); var at := loft(p, me, face); _go(Way.RIDE); _place(p, at[0], at[1]); stop(); speed = 25; vel = at[1] * speed; _pose = _full(GLIDE); _work = 1
# 飛びはじめる [所, 向き]。人の頭の上で、翼の幅が、3 秒ほど先までの道も、地面、岩、家、木に触れない所。低くて、人の向きに近いものから
const WING := 9.5            # 体のまん中から翼の先まで
const AHEAD: Array[float] = [0.0, 12.0, 26.0, 42.0, 60.0, 80.0, 100.0]
static func _trees(p: Planet, at: Vector3, r: float) -> Array[Fragile]: return p.things_near(at, r).filter(func(f: Fragile) -> bool: return f.shown and f.kind == Fragile.TREE)
static func _tall(f: Fragile) -> float: return f.top * f.at.basis.y.length()
static func _broad(f: Fragile) -> float: var box := f.mesh().get_aabb(); return maxf(box.size.x, box.size.z) / 2 * f.at.basis.x.length()   # 枝の張り
static func loft(p: Planet, me: Vector3, face: Vector3) -> Array:
	var up := me.normalized(); var fore := face.slide(up).normalized(); var crags := p.crags(me, 140); var tries := []; var wood: Array[Vector4] = []   # 木の [向き, てっぺんの、星の中心からの距離]
	for f in _trees(p, me, 120): var o := f.pos(); var d := o.normalized(); wood.append(Vector4(d.x, d.y, d.z, o.length() + _tall(f)))
	for high: float in [8.0, 13.0, 20.0, 28.0, 38.0, 50.0, 64.0, 84.0, 110.0, 140.0]: for i in 12: var turn := ceilf(i / 2.0) * (1 - 2 * (i % 2)); tries.append([high + absf(turn) * 9, high, turn * TAU / 12])
	tries.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for q: Array in tries:
		var way_ := fore.rotated(up, q[2]); var side := way_.cross(up) * WING; var at := p.push_out(me + up * q[1], WING + 1)   # 高い塔のすぐ脇に立っていれば、塔から離れた側へ
		if AHEAD.any(func(far: float) -> bool: return not _airy(p, at + way_ * far, side, wood)): continue
		if [Vector3.ZERO, side, -side, up * 4, up * -4].all(func(o: Vector3) -> bool: return crags.reach(at + o - way_ * 7, way_, 110) >= 110) and crags.reach(at, side / WING, WING) >= WING and crags.reach(at, -side / WING, WING) >= WING and crags.reach(me + up * 2, up, q[1] + 4) >= q[1] + 4: return [at, way_]
	return [me + up * 64, fore]   # ponytail: どちらも塞がった深い谷。頭の上 70 m は開いている (open)
# at の鳥が、地面と水から離れ、家にも木にも触れないか
static func _airy(p: Planet, at: Vector3, side: Vector3, wood: Array[Vector4]) -> bool:
	var d := at.normalized(); var high := at.length()
	for t in wood: if t.w > high - 4 and Vector3(t.x, t.y, t.z).distance_to(d) * p.R < WING + 5: return false
	return [Vector3.ZERO, side, -side].all(func(o: Vector3) -> bool: var e := (at + o).normalized(); return p.R + p.open_ground(e) < high - 5) and p.push_out(at - d * 6, WING) == at - d * 6   # 屋根のすぐ上も通らない

# 降りはじめる。平らで、岩にも家にも触れない所を選ぶ。降りられなければ、そのわけを返す
func sink(p: Planet) -> String:
	var lp := position - p.position; var up := lp.normalized(); var why := ""
	for ahead: float in [.5, 0.0]:   # 勢いのまま少し先へ。そこが使えなければ、真下へ
		var at := p.crags(lp, 200).sight(lp, lp + vel.slide(up) * ahead, 8); var d := at.normalized(); at = d * minf(at.length(), p.R + p.ground(d) + 60)   # 高い所からは、そこの地面のそばで探す
		var crags := p.crags(at, 200); var spot := d * (p.R + p.deck(d, at.length()) + 1.5)
		if p.rocks and p.rocks.close(at):   # 自然遺産の上では、いちばん近い平らな所へ
			d = crags.flat(p, at); if d == Vector3.ZERO: why = "足もとが急で、降りられる平らな所がない"; continue
		elif crags.beside(at, 5) or p.push_out(spot, 5) != spot: d = crags.aside(p, at)   # 野の岩と家の上には降りず、すぐ脇へ
		_p = p; d = _choose(d, lp, crags, at.length())
		if not p.body.gem and p.ground(d) <= p.sea + 1: why = "水の上には降りられない"; continue
		_face = (-basis.z).slide(d); _face = (_face if _face.length() > .05 else basis.y.slide(d)).normalized(); _go(Way.SINK); return ""
	return why

# d のそばの、降りる所を決める。lp は、いまの所。top は、足場を探しはじめる高さ (星の中心から)
func _choose(d: Vector3, lp: Vector3, crags: Footing, top: float) -> Vector3:
	var wood := _trees(_p, d * (_p.R + _p.ground(d)), 110); _wood = wood.size()
	if not (_p.rocks and _p.rocks.close(d * top)): d = _glade(_p, crags, d, wood)
	_goal = d * (_p.R + _p.deck(d, top)); var way_ := (_goal - lp).slide(d); _crest = 0
	for f in wood: if Geometry3D.get_closest_point_to_segment(f.pos().slide(d), (_goal - way_).slide(d), _goal.slide(d)).distance_to(f.pos().slide(d)) < WING + 3: _crest = maxf(_crest, f.pos().length() + _tall(f) + 3 - _goal.length())
	return d
# d のそばで、枝に触れずに降りられる所。木の混んだ森では、いちばん空いた所
static func _glade(p: Planet, crags: Footing, d: Vector3, wood: Array[Fragile]) -> Vector3:
	var room := func(q: Vector3) -> float: var at := q * (p.R + p.ground(d)); return wood.reduce(func(far: float, f: Fragile) -> float: return minf(far, (f.pos() - at).slide(q).length() - 6 - _broad(f)), 0.0)
	var best := d; var most: float = room.call(d); var side := d.cross(Vector3(.3, .8, .5)).normalized()
	for i in range(1, 700):
		if most >= 0: break
		var q := (d + side.rotated(d, i * 2.4) * sqrt(i) * 2 / p.R).normalized(); var far: float = room.call(q); if far <= most: continue
		var h := p.height(q); var spot := q * (p.R + h + 1.5); if p.water(q) < h - .3 and p.normal_at(q).dot(q) > .85 and not crags.beside(spot, 5) and p.push_out(spot, 5) == spot: most = far; best = q
	return best

var _crest := 0.0            # 降りる道の脇の、いちばん高い梢。脇へ寄るあいだは、これより低くならない (降りる所から)
var _wood := 0; var _look := 0.0   # 降りる所を決めた時の、まわりの木の数 / 次に数え直すまで
const TOUCH := .15           # 足が着いたとみなす隔たり
# 降りる一コマ。高い所では速く、地面に近づくほどゆっくり。脇へ寄るあいだは、低くならずに待つ
func settle_down(dt: float) -> void:
	_look -= dt
	if _look <= 0:   # 速く飛んで来た先では、降りはじめてから木が生えそろう。増えていたら、選び直す
		_look = .3; var near_ := _trees(_p, _goal, 110).size(); if near_ > _wood and (position - _p.position).distance_to(_goal) > TALL + 3: _choose(_goal.normalized(), position - _p.position, _p.crags(_goal, 200), _goal.length() + 1)
	_t += dt; var up := _goal.normalized(); _goal = up * _under(_p, _goal, 8, dt); var to := _goal + up * TALL - (position - _p.position); var high := maxf(-to.dot(up), 0); var side := to.slide(up)   # 降りるあいだに地面が変わっても、地面に立つ
	var down := minf(9 * sqrt(high), .9 * high + .9) * clampf(1.4 - side.length() / (high + 3), 0, 1); var rise := vel.dot(up)
	if side.length() > 4 and high < _crest + TALL: down = -minf(_crest + TALL - high, 8)
	vel = vel.slide(up).lerp(side.limit_length(60), 1 - exp(-4 * dt)) + up * lerpf(rise, -down, 1 - exp(-6 * dt)); speed = vel.slide(up).length()
	turn = Vector2.ZERO; bank = lerpf(bank, 0, 1 - exp(-3 * dt)); basis = Basis(basis.get_rotation_quaternion().slerp(Basis.looking_at(_face, up).get_rotation_quaternion(), 1 - exp(-3 * dt))); pose_between(clampf(high / 25, 0, 1), .9, dt)
func landed() -> bool: var to := _goal + _goal.normalized() * TALL - (position - _p.position); return to.dot(_goal.normalized()) > -TOUCH and to.length() < 1

# me は、見送る人 (星の座標)
func leave(me: Vector3) -> void:
	_from = _goal; var up := _goal.normalized(); var off := (_goal - me).slide(up).normalized(); _away = off; _slow = 0; var crags := _p.crags(_goal, 200)
	if crags.near(_goal, 90) or _p.in_city(up, 60): _aim(crags, up, off)
	_raise = 0; _go(Way.LEAVE)
# 岩に当たらない向きと、上がりはじめる時を選ぶ。人の見ている先に近いものから
func _aim(crags: Footing, up: Vector3, off: Vector3) -> void:
	for wait: float in [0.0, 1.5, 3.0]:
		for i in 12:
			_slow = wait; _away = off.rotated(up, ceilf(i / 2.0) * (1 - 2 * (i % 2)) * TAU / 12)
			if _clear(_p, crags, range(11).map(func(k: int) -> Vector3: return _from + up * TALL + _path(k * .5, up))): return
	_slow = 0; _away = off   # ponytail: どこも塞がった穴の底なら、岩を抜けて飛び去る
# 跳び立ってから t 秒の所: 前へ跳び立ち、人の見ている先へ回りながら離れる
func _path(t: float, up: Vector3) -> Vector3:
	return (_face if _slow == 0 else _away) * 9 * (t - 1.2 * (1 - exp(-t / 1.2))) * exp(-t * .06) + _away * (2.6 * pow(t * t / (t + 1.6), 2.0) + 2 * t * t / (t + 1.6)) + up * 4.6 * pow(maxf(t - _slow, 0), 1.35)

# 道の上を、翼の幅で、岩にも家にも当たらずに通れるか
static func _clear(p: Planet, crags: Footing, path: Array) -> bool:
	if path.any(func(q: Vector3) -> bool: return p.push_out(q, 4) != q): return false
	for i in path.size() - 1:
		var a: Vector3 = path[i]; var way_: Vector3 = path[i + 1] - a; var far := way_.length(); if far < .01: continue
		var wide := way_.cross(a).normalized() * 6
		for o: Vector3 in [Vector3.ZERO, wide, -wide, a.normalized() * 3]: if crags.reach(a + o, way_ / far, far) < far: return false
	return true

# すぐ、そこに立たせる
func settle(p: Planet, at: Vector3, face: Vector3) -> void:
	_p = p; _wear(); _goal = at; _face = face.slide(at.normalized()).normalized(); stop(); _work = 0; _pose = _full(STOOD); _go(Way.STAND); tick(0)

# 人が乗っていない間の動き
func tick(dt: float) -> void:
	if way == Way.AWAY and _body == null and Engine.get_frames_drawn() > 2:   # 画面が出てから読む。始まりの読み込みを延ばさない
		if not _asked: _asked = true; for f in FILES: ResourceLoader.load_threaded_request(f)
		elif FILES.all(func(f: String) -> bool: return ResourceLoader.load_threaded_get_status(f) == ResourceLoader.THREAD_LOAD_LOADED): _wear()
	if way != Way.STAND and way != Way.LEAVE: return
	var p := _p; _t += dt; var up := _goal.normalized()
	if way == Way.STAND:
		speed = 0; _goal = up * _under(p, _goal, 3, dt)   # 地面がえぐれても、足もとに立つ
		_place(p, _goal + up * TALL, _face); _wing(0, dt); _bend(STOOD, 4, dt); return
	var t := maxf(_t - .45, 0)
	var at := _from + up * TALL + _path(t, up); var fwd := _path(t + .15, up) - _path(t, up); var over := _under(p, at, 8 if t < 5 else 60, dt) + TALL + minf(t * 6, 25 if _slow == 0 else 0); _raise = move_toward(_raise, maxf(over - at.length(), 0), 60 * dt); at += at.normalized() * _raise   # 岩が遅れて現れても、急に跳ね上がらない
	speed = minf(7 * t, 140); _place(p, at, _face.lerp(fwd.normalized(), smoothstep(0, .8, t)).normalized())
	_wing(0.0 if t == 0 else 1.0 if t < 9 else .4, dt); _bend(CROUCH if t == 0 else _between(FLARE, GLIDE, smoothstep(.5, 2.6, t)), 9, dt)
	if t > 20: _go(Way.AWAY)

# at の下の地面の高さ (星の中心から)。岩も見るので重い。毎秒 10 回だけ調べる
func _under(p: Planet, at: Vector3, high: float, dt: float) -> float:
	_next -= dt
	if _next <= 0: _next = .1; _floor = p.R + p.deck(at.normalized(), at.length() + high)
	return _floor

func _place(p: Planet, at: Vector3, fwd: Vector3) -> void: transform = Transform3D(Basis.looking_at(fwd, at.normalized()), p.position + at)

# 降りるあいだの姿勢。k は 0 (地面) から 1 (空)
func pose_between(k: float, force: float, dt: float) -> void: _wing(force, dt); _bend(_between(CROUCH, FLARE, smoothstep(0, .3, k)) if k < .5 else _between(FLARE, GLIDE, smoothstep(.5, 1, k)), 8, dt)
func ride() -> void: _wear(); _go(Way.RIDE); speed = maxf(speed, 25)   # 降りる途中からでも、そのまま飛びつづける
