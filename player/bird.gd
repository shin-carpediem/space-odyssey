class_name Bird extends Node3D
# 人を背に乗せて飛ぶ、大きな海鷲。呼ばれると空から舞い降り、降ろすと飛び去る。飛び方、姿勢、背からの眺めを受け持つ。鼻先は -Z、位置は体のまん中
enum Way { AWAY, COME, WAIT, RIDE, LEAVE }
const BIG := 8.0             # 本物の何倍か。翼を広げて約 19 m
const TALL := 3.25           # 立っている時の、足もとから体のまん中まで
const SEAT := Vector3(0, 2.85, 1.55)   # 背に乗った人の目
const REACH := 15.0          # 背に乗れる近さ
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
var afloat := false          # 足場のない所で、羽ばたいて待っている
var _p: Planet               # いる星
var _t := 0.0                # いまの way になってからの秒数
var _from := Vector3.ZERO; var _goal := Vector3.ZERO; var _face := Vector3.FORWARD; var _away := Vector3.FORWARD   # 星の座標
var _body: Node3D; var _sk: Skeleton3D; var _plumage: ShaderMaterial
var _limbs: Array[PackedInt32Array] = []; var _spine: PackedInt32Array; var _pose := _full(STOOD); var _beat := 0.0; var _work := 0.0   # 羽ばたきの刻みと強さ

func _init() -> void: visible = false

# 体を着ける。重いので、初めて呼ばれた時に裏で読む (描き方だけは、始まりに Pelt.warm が支度する)。wait でなければ、読み終わるまで false
const FILES := ["res://creatures/earth/eagle.glb", "res://creatures/earth/eagle.png", "res://creatures/earth/eagle_far.png"]
func _wear(wait := true) -> bool:
	if _body: return true
	if not wait and FILES.any(func(f: String) -> bool: return ResourceLoader.load_threaded_get_status(f) == ResourceLoader.THREAD_LOAD_IN_PROGRESS): return false
	_body = Pelt.dress("eagle", LOOK, BIG); add_child(_body); _sk = _body.find_children("*", "Skeleton3D", true, false)[0]
	for m: MeshInstance3D in _body.find_children("*", "MeshInstance3D", true, false): m.custom_aabb = m.get_aabb().grow(.8)   # 翼を振り上げても、画面の端で消えない
	_plumage = (_body.find_child("near", true, false) as MeshInstance3D).get_surface_override_material(0)
	for side: String in ["_R", "_L"]: _limbs.append(PackedInt32Array(["wing", "fore", "tip", "foot", "leg", "shin"].map(func(q: String) -> int: return _sk.find_bone(q + side))))
	_spine = PackedInt32Array(["tail", "neck", "head"].map(func(q: String) -> int: return _sk.find_bone(q)))
	return true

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

# --- 呼ばれて来る、待つ、飛び去る ---
# 降りる所。人の少し先から、近い順に: 乾いて平らで、木にも家にも岩にも触れない所。なければ、人のそばで羽ばたいて待つ。空の開けていない所なら ZERO
static func perch(p: Planet, me: Vector3, face: Vector3) -> Array:   # [足もと (星の座標), 羽ばたいて待つか]
	var up := me.normalized(); var side := face.cross(up).normalized(); var crags := p.crags(me, 150)
	if p.gloom_at(me) > 0 or crags.reach(me + up * 2, up, 70) < 70: return [Vector3.ZERO, false]
	var trees := p.things_near(me, 130).filter(func(f: Fragile) -> bool: return f.shown).map(func(f: Fragile) -> Vector3: return f.at.origin)
	var ahead := me + face * 14; var near_me := Vector3.ZERO
	for i in 520:
		var d := (ahead + (face.rotated(up, i * 2.4)) * sqrt(i) * 5).normalized(); var at := d * (p.R + p.deck(d, me.length() + 20)); var far := at.distance_to(me)
		if far < 9 or far > 125 or absf(at.length() - me.length()) > 25 or p.push_out(at + d * 5, 7) != at + d * 5: continue
		if far < 40 and (near_me == Vector3.ZERO or absf(far - 11) < absf(near_me.distance_to(me) - 11)): near_me = at   # 背に手の届く所
		if p.water(d) > at.length() - p.R - .3 or crags.beside(d, 6) or trees.any(func(t: Vector3) -> bool: return t.distance_to(at) < 7.5): continue
		if range(6).all(func(k: int) -> bool: var e := (at + side.rotated(up, k * TAU / 6) * 4).normalized(); return absf(p.deck(e, at.length() + 5) - at.length() + p.R) < 1.3): return [at, false]
	return [near_me + up * 2.5 if near_me else Vector3.ZERO, true]

func come(p: Planet, me: Vector3, face: Vector3) -> bool:
	var to := perch(p, me, face); if to[0] == Vector3.ZERO: return false
	if _body == null: for f: String in FILES: ResourceLoader.load_threaded_request(f)
	_p = p; var up := me.normalized(); var side := face.cross(up).normalized(); _goal = to[0]; afloat = to[1]
	_from = _goal + (face * .55 + side).normalized() * 620 + up * 300; _face = (_goal - _from).slide(_goal.normalized()).normalized(); _pose = _full(GLIDE); stop(); speed = 120; _go(Way.COME); return true

# me は、見送る人 (星の座標)
func leave(me: Vector3) -> void: _from = _goal; _away = (_goal - me).slide(_goal.normalized()).normalized(); _go(Way.LEAVE)

# すぐ、そこに立たせる
func settle(p: Planet, at: Vector3, face: Vector3) -> void:
	_p = p; _wear(); _goal = at; _face = face.slide(at.normalized()).normalized(); afloat = false; stop(); _work = 0; _pose = _full(STOOD); _go(Way.WAIT); tick(p.position + at, 0)

func can_mount(p: Planet, me: Vector3) -> bool: return way == Way.WAIT and p == _p and (position - p.position).distance_to(me) < REACH

const ARRIVE := 5.2
# 人が乗っていない間の動き。at_me は人
func tick(at_me: Vector3, dt: float) -> void:
	if way == Way.AWAY or way == Way.RIDE: return
	var p := _p; var me := at_me - p.position; _t += dt; var up := _goal.normalized()
	match way:
		Way.COME:
			if not _wear(false): _t = 0; return   # まだ読んでいる。遠くの空にいて、見えない
			var k := minf(_t / ARRIVE, 1); var u := 1 - pow(1 - k, 1.9); var stand := _goal + up * TALL; var bend := _goal - _face * 85 + up * 48
			var at := _from.lerp(bend, u).lerp(bend.lerp(stand, u), u); var fwd := _face * 2 + ((bend - _from) * (1 - u) + (stand - bend) * u).normalized() * 6 * (1 - u)
			var close := smoothstep(.62, .92, k); var floor_ := _under(p, at, 30, dt) + 7; if k < .8 and at.length() < floor_: at = at.normalized() * floor_
			_place(p, at, fwd.normalized()); speed = 130 * (1 - u); _wing(maxf(close, .35 * float(_t < 1.6)), dt); _bend(_between(GLIDE, FLARE, close), 6, dt)
			if k >= 1: _go(Way.WAIT)
		Way.WAIT:
			speed = 0; var foot := _under(p, _goal, 3, dt)
			if not afloat: _goal = up * foot   # 地面がえぐれても、足もとに立つ
			_place(p, _goal + up * TALL, _face); _wing(.8 if afloat else 0.0, dt)
			var still := _between(STOOD, {"look": .55 * smoothstep(-.3, .3, sin(_t * .7)) - .25}, 0).merged({"look": .55 * smoothstep(-.3, .3, sin(_t * .7)) - .25}, true); _bend(FLARE if afloat else still, 4, dt)
			if _t > 90 or me.distance_to(_goal) > 220: leave(me)
		Way.LEAVE:
			var t := maxf(_t - .45, 0);   # 前へ跳び立ち、人の見ている先へ回りながら離れる
			var way_ := func(q: float) -> Vector3: return _face * 9 * (q - 1.2 * (1 - exp(-q / 1.2))) * exp(-q * .06) + _away * (2.6 * pow(q * q / (q + 1.6), 2.0) + 2 * q * q / (q + 1.6)) + up * 4.6 * pow(q, 1.35)
			var at: Vector3 = _from + up * TALL + way_.call(t); var fwd: Vector3 = way_.call(t + .15) - way_.call(t); var over := _under(p, at, 60, dt) + TALL + minf(t * 6, 25); at = at.normalized() * maxf(at.length(), over)
			speed = minf(7 * t, 140); _place(p, at, _face.lerp(fwd.normalized(), smoothstep(0, .8, t)).normalized())
			_wing(0.0 if t == 0 else 1.0 if t < 9 else .4, dt); _bend(CROUCH if t == 0 else _between(FLARE, GLIDE, smoothstep(.5, 2.6, t)), 9, dt)
			if t > 20: _go(Way.AWAY)

# at の下の地面の高さ (星の中心から)。岩も見るので重い。毎秒 10 回だけ調べる
func _under(p: Planet, at: Vector3, high: float, dt: float) -> float:
	_next -= dt
	if _next <= 0: _next = .1; _floor = p.R + p.deck(at.normalized(), at.length() + high)
	return _floor

func _place(p: Planet, at: Vector3, fwd: Vector3) -> void: transform = Transform3D(Basis.looking_at(fwd, at.normalized()), p.position + at)

# 乗り降りのあいだの姿勢。k は 0 (地面) から 1 (空)
func pose_between(k: float, force: float, dt: float) -> void: _wing(force, dt); _bend(_between(CROUCH, FLARE, smoothstep(0, .3, k)) if k < .5 else _between(FLARE, GLIDE, smoothstep(.5, 1, k)), 8, dt)
func ride() -> void: _wear(); _go(Way.RIDE)
