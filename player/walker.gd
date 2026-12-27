class_name Walker
# 惑星の上を歩くプレイヤー。pos は world 座標(原点シフトの対象)。
const EYE := 1.75
var pos := Vector3.ZERO
var facing := Vector3.FORWARD
var pitch := 0.0
var vel := Vector3.ZERO      # 接平面方向
var rise := 0.0              # 上向きの速さ
var jet := 1.0               # ジェットパックの残量
var grounded := true
var floating := 0.0          # 浮遊の魔法の残り秒
var boost := 1.0             # 解放中は足が速く、高く跳べる
var dodging := 0.0           # 回避で駆け抜けている残り秒。その間は傷を受けない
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
func step(p: Planet, mouse: Vector2, move: Vector2, run: bool, jump: bool, jet_seconds: float, dt: float) -> float:
	var lp := pos - p.position
	var up := lp.normalized()
	var rad := lp.length()
	facing = facing.slide(up).normalized().rotated(up, -mouse.x * .0025)
	look(mouse)
	var wish := (facing * move.y + facing.cross(up) * move.x).limit_length(1) * (15.0 if run else 7.0) * boost
	dodging -= dt; dodge_wait -= dt
	vel = vel.slide(up) if dodging > 0 else vel.slide(up).lerp(wish, 1 - exp(-(10.0 if grounded else 2.5) * dt))
	if floating > 0:
		floating -= dt; soft = true
		var v := 32.0 if run else 14.0
		vel = vel.lerp(wish.limit_length(1) * v * cos(pitch), 1 - exp(-4 * dt))
		var climb := move.y * v * sin(pitch) + (9.0 if jump else 0.0)
		rise = lerpf(rise, climb, 1 - exp(-4 * dt))
		if climb > .5: grounded = false
	elif jump and grounded:
		rise = 8 * boost * boost; grounded = false
	elif jump and jet > 0:
		rise = maxf(rise, minf(rise + 26 * dt, 14)); jet -= dt / jet_seconds
	if floating <= 0: rise -= (5.0 if p.body.type == "barren" else 11.0) * dt
	if grounded: jet = minf(1, jet + dt * .7)
	up = (lp + vel * dt).normalized()
	rad += rise * dt
	var floor_r := p.R + p.wade(up)
	if run and vel.length() > 11 and rad > p.R + p.sea - .3: floor_r = maxf(floor_r, p.R + p.sea + .05)   # 全力で走れば水の上も駆け抜けられる
	var impact := 0.0
	if rad <= floor_r or (grounded and rad - floor_r < .6):
		impact = 0.0 if soft else -rise
		if floating <= 0: soft = false
		rad = floor_r; rise = 0; grounded = true
	else: grounded = false
	pos = p.position + p.push_out(up * rad, .6)
	return impact

# 溶岩や水に浸かっているか
func in_sea(p: Planet) -> bool:
	var lp := pos - p.position
	return p.height(lp.normalized()) < p.sea and lp.length() < p.R + p.sea + .5

func eye(p: Planet) -> Transform3D:
	var up := (pos - p.position).normalized()
	var bob := sin(Time.get_ticks_msec() * .011) * .05 * clampf(vel.length() / 7, 0, 1.5) * float(grounded)
	return Transform3D(Basis.looking_at(facing.slide(up).normalized(), up) * Basis(Vector3.RIGHT, pitch), pos + up * (EYE + bob))
