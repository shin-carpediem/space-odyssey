class_name Walker
# 惑星の上を歩くプレイヤー。pos は world 座標(原点シフトの対象)。
const EYE := 1.75
var pos := Vector3.ZERO
var facing := Vector3.FORWARD
var pitch := 0.0
var vel := Vector3.ZERO      # 接平面方向
var rise := 0.0              # 上向きの速さ
var grounded := true
var dodging := 0.0           # 回避で駆け抜けている残り秒。その間に攻めが届けば、見切りになる
var dodge_wait := 0.0
var soft := false            # 魔法で宙に出た。次の着地では傷つかない

func place(at: Vector3, face: Vector3) -> void:
	pos = at; facing = face
	halt()

func halt() -> void:
	pitch = 0; vel = Vector3.ZERO; rise = 0

# 回避: 入力の向き(なければ正面)へ一気に駆け抜ける
func dash(move: Vector2, up: Vector3) -> bool:
	if dodge_wait > 0: return false
	var d := facing * move.y + facing.cross(up) * move.x
	vel = (d.normalized() if d.length() > .1 else facing) * 42; dodging = .3; dodge_wait = .8
	return true

func look(mouse: Vector2) -> void:
	pitch = clampf(pitch - mouse.y * .0025, -1.45, 1.45)

# move: x=右 y=前 の入力。戻り値は着地したときの落下速度(空中や歩行中は0)
func step(p: Planet, mouse: Vector2, move: Vector2, run: bool, jump: bool, dt: float) -> float:
	var lp := pos - p.position
	var up := lp.normalized()
	var rad := lp.length()
	facing = facing.slide(up).normalized().rotated(up, -mouse.x * .0025)
	look(mouse)
	var wish := (facing * move.y + facing.cross(up) * move.x).limit_length(1) * (15.0 if run else 7.0)
	dodging -= dt; dodge_wait -= dt
	vel = vel.slide(up) if dodging > 0 else vel.slide(up).lerp(wish, 1 - exp(-(10.0 if grounded else 2.5) * dt))
	if jump and grounded:
		rise = 8; grounded = false
	rise -= (5.0 if p.body.type == "barren" else 11.0) * dt
	up = (lp + vel * dt).normalized()
	rad += rise * dt
	var floor_r := p.R + p.wade(up)
	if run and vel.length() > 11 and rad > p.R + p.water(up) - .3: floor_r = maxf(floor_r, p.R + p.water(up) + .05)   # 全力で走れば水の上も駆け抜けられる
	var impact := 0.0
	if rad <= floor_r or (grounded and rad - floor_r < .6):
		impact = 0.0 if soft else -rise
		soft = false
		rad = floor_r; rise = 0; grounded = true
	else: grounded = false
	pos = p.position + p.push_out(up * rad, .6)
	return impact

# 歩くときの頭の揺れの進み。底に来たときが、足の着く瞬間 (sound.gd の足音もこれに合わせる)
static var clock := Time.get_ticks_msec   # 揺れの時計 (ミリ秒)。テストではコマ数で進める
static func sway() -> float: return clock.call() * .011

# 溶岩や水に浸かっているか
func eye(p: Planet) -> Transform3D:
	var up := (pos - p.position).normalized()
	var bob := sin(sway()) * .05 * clampf(vel.length() / 7, 0, 1.5) * float(grounded)
	return Transform3D(Basis.looking_at(facing.slide(up).normalized(), up) * Basis(Vector3.RIGHT, pitch), pos + up * (EYE + bob))
