class_name Walker
# 惑星の上を歩くプレイヤー。pos は world 座標(原点シフトの対象)。
const EYE := 2.8             # 目の高さ。人の背より高いが、草や茂みの向こうまで見渡せる。体の当たりの高さは Footing.HEAD
const LOW := 1.75            # 天井の低い所で、いちばん下げた目の高さ。頭の上のすき間 (Footing.HEAD) より 25cm 下
var pos := Vector3.ZERO
var facing := Vector3.FORWARD
var pitch := 0.0
var tall := EYE              # いまの目の高さ。低い天井の下でだけ、EYE より下がる
var vel := Vector3.ZERO      # 接平面方向
var rise := 0.0              # 上向きの速さ
var grounded := true
var soft := false            # 魔法で宙に出た。次の着地では傷つかない
var grip := Vector3.ZERO     # 自然遺産の崖で、手をかけている壁の向き
var _stay := Vector3.ZERO; var _held := 0.0; var _drop := 0.0   # 手をかけたまま動けない所と、その秒数 / 手を離して落ちる残り秒
var _slip := Vector3.ZERO; var _base := 0.0   # 中の急な面で、滑り落ちている向き / 中で段に手をかけた時の、足の高さ
var _shut := false; var _asked := Vector3.INF   # 壁を登れない所 (Planet.sealed) にいるか。重いので、壁に押し付けて止まっている間 (5cm 動くまで) だけ使い回す。歩く、走る、場所が飛ぶ時は、毎コマ調べ直す / それを尋ねた場所
var _was := Vector3.ZERO      # 前のコマにいた所 (_stoop)
var lean := Vector3.ZERO     # 岩に目が入らないよう、頭をずらす分

func place(at: Vector3, face: Vector3) -> void:
	pos = at; facing = face
	halt()

func halt() -> void:
	pitch = 0; vel = Vector3.ZERO; rise = 0; grip = Vector3.ZERO; lean = Vector3.ZERO; _slip = Vector3.ZERO; _asked = Vector3.INF; tall = EYE

func look(mouse: Vector2) -> void:
	pitch = clampf(pitch - mouse.y * .0025, -1.45, 1.45)

# move: x=右 y=前 の入力。戻り値は着地したときの落下速度(空中や歩行中は0)
func step(p: Planet, mouse: Vector2, move: Vector2, run: bool, dt: float) -> float:
	var lp := pos - p.position
	var up := lp.normalized()
	var rad := lp.length()
	facing = facing.slide(up).normalized().rotated(up, -mouse.x * .0025)
	look(mouse)
	var wish := (facing * move.y + facing.cross(up) * move.x).limit_length(1) * (15.0 if run else 7.0)
	vel = vel.slide(up).lerp(wish, 1 - exp(-(10.0 if grounded else 2.5) * dt))
	rise -= (5.0 if p.body.type == "barren" else 11.0) * dt
	var crags := p.crags(lp)
	if crags.close(lp): return _climb(p, crags, lp, run, dt)
	grip = Vector3.ZERO; lean = Vector3.ZERO; _slip = Vector3.ZERO
	up = (lp + vel * dt).normalized()
	rad += rise * dt
	var floor_r := maxf(p.R + p.wade(up), p.perch(up * maxf(rad, lp.length())))   # 速く落ちても、床を突き抜けない
	if run and vel.length() > 11 and rad > p.R + p.water(up) - .3: floor_r = maxf(floor_r, p.R + p.water(up) + .05)   # 全力で走れば水の上も駆け抜けられる
	var impact := 0.0
	if rad <= floor_r or (grounded and rad - floor_r < .6):
		impact = 0.0 if soft else -rise
		soft = false
		rad = floor_r; rise = 0; grounded = true
	else: grounded = false
	pos = p.position + p.push_out(up * rad, .6); tall = lerpf(tall, EYE, 1 - exp(-4 * dt))
	return impact

# 縁の真上や、出っぱりのきわで、位置の丸めのために岩の中と出たときの、すぐそばの空いた所。なければ ZERO
static func _loose(lp: Vector3, ground: Callable) -> Vector3:
	var up := lp.normalized(); var side := up.cross(Vector3(.3, .8, .5)).normalized()
	for i in 24: var at: Vector3 = (lp + side.rotated(up, i * TAU / 8) * [.03, .15, .5][i / 8]).normalized() * lp.length(); if ground.call(at.normalized(), at.length()) <= at.length() + Footing.LIP / 2: return at   # 使う時と同じ丸めで確かめる
	return Vector3.ZERO

# 自然遺産と野の岩の、上とそのそば: 面に沿って登り降りする
func _climb(p: Planet, crags: Footing, lp: Vector3, run: bool, dt: float) -> float:
	if not lp.distance_squared_to(_asked) < .05 * .05: _asked = lp; _shut = p.sealed(lp)
	var shut := _shut; var seen := {}; var fast := run and vel.length() > 11   # seen: 一コマに何十回も尋ねるので、地面と水面は向きごとに一度だけ計算する
	var ground := func(d: Vector3, foot: float) -> float:
		var land: Array[float] = seen[d] if seen.has(d) else p.footing(d); seen[d] = land
		return maxf(p.perch(d * foot), p.R + maxf(maxf(land[0], crags.under(d, foot) - p.R), land[1] + .05 if fast and foot > p.R + land[1] - .3 else -p.R))
	var low: float = ground.call(lp.normalized(), lp.length())
	if low > lp.length() + Footing.LIP:
		var free := _loose(lp, ground)
		if free: lp = free
		else: lp = lp.normalized() * low; grip = Vector3.ZERO; grounded = true   # 岩の形が変わったり、中へ置かれたりしたら、上へ出す
	if grip and vel.length() > 1 and lp.distance_to(_stay) < .15: _held += dt
	else: _held = 0; _stay = lp
	if _held > .6 and lp.length() - low > .05 and lp.length() - low < 3: _held = 0; _drop = .5; grounded = false   # 低いくぼみの中で、どちらへも頭がつかえる。手を離して降りる
	if _drop > 0: _drop = 0.0 if grounded else _drop - dt; grip = Vector3.ZERO; vel = Vector3.ZERO
	if not grip: _base = lp.length()
	var from := lp; var was := grounded; var to := _indoors(lp, (_slip * SLIDE if _slip else vel) * dt, ground, grounded, run, grip, _base + STEP) if shut else Footing.stride(lp, vel * dt, ground, grounded, run, grip); lp = to[0]; grip = to[1]
	if grip and not was: grounded = true   # 宙で壁に当たって、つかまる
	if ground.call(lp.normalized(), lp.length()) > lp.length() + Footing.LIP: var free := _loose(lp, ground); lp = free if free else from   # 登った先が、わずかな出っぱりの下。岩の中と見なして上へ放り出さず、すぐ外へよける
	var up := lp.normalized(); var foot := lp.length(); var impact := 0.0
	low = ground.call(up, foot)
	if grounded:
		if foot - low < .6 and (not grip or vel.length() < .5): foot = low; grip = Vector3.ZERO; rise = 0
		elif Footing.holds(lp, grip, ground):
			rise = 0
			if low < foot + Footing.LIP: foot = maxf(foot, low)
		else: grounded = false; grip = Vector3.ZERO
	if not grounded:
		var next := foot + rise * dt; low = ground.call(up, maxf(foot, next))
		if low > maxf(foot, next) + Footing.LIP: rise = minf(rise, 0); low = ground.call(up, foot); next = foot   # 張り出しに頭がつかえた
		if next <= low: impact = 0.0 if soft else -rise; soft = false; next = low; rise = 0; grounded = true
		foot = next
	else: soft = false
	_slip = _slope(up * foot, ground) if shut and grounded and not grip else Vector3.ZERO
	pos = p.position + p.push_out(up * foot, .6)
	_stoop(pos - p.position, crags, dt); var head := pos - p.position + up * (tall - .08)   # 歩く揺れで、いちばん下がった目
	var tall := up * .16; var clear := func(at: Vector3, far: float) -> Vector3: return crags.room(crags.room(at, far) + tall, far) - tall   # 揺れの底と上の、両方の高さで離れる
	var inside := func(to_: Vector3) -> bool: return crags.under((head + to_).normalized(), (head + to_).length()) > (head + to_).length()
	var want: Vector3 = clear.call(head, .5) - head; var held := lean; lean = lean.lerp(want, 1 - exp(-14 * dt))
	if not clear.call(head + lean, .3).is_equal_approx(head + lean) or crags.sight(head, head + lean, .2) != head + lean: lean = held if inside.call(want) and not inside.call(held) else want   # 間に合わなければ、すぐに離れる。頭がちょうど岩の面に触れたコマでは、よける先が岩の中になることがある。その時は動かない
	return impact

# 天井が低ければ、目を下げる。まわり 1.2m の天井も見て、近いほど下げるので、低い所へ着く前に、少しずつ下がる。体の当たりは変えない
func _stoop(at: Vector3, crags: Footing, dt: float) -> void:
	var up := at.normalized(); var from := at + up; var near := crags._by(from, 2); var want := clampf(crags.reach(from, up, EYE, near) + .75, LOW, EYE); var x := (at - _was).slide(up).normalized(); _was = at
	if x == Vector3.ZERO: x = facing.slide(up).normalized()
	for i in 8 if near else 0:
		var d := x.rotated(up, i * TAU / 8); var open := crags.reach(from, d, 1.5, near) - .1
		for k in 10 if i == 0 else 4:   # 進む先は、細い張り出しも見落とさないよう、細かく見る
			var s := (k + 1) * (.14 if i == 0 else .3); if s <= open: want = minf(want, clampf(crags.reach(from + d * s, up, EYE, near) + .75, LOW, EYE) + s * .8)
	tall = move_toward(tall, want, 18 * dt) if want < tall else lerpf(tall, want, 1 - exp(-4 * dt))

# --- 閉じた場所の中 --- 壁は登れない (Planet.sealed)。歩ける坂と STEP までの段だけを上り、壁に当たれば、沿って滑る。狭い通路で壁を登ると、すぐ天井につかえ、張り出しを外へ伝う動き (Footing._around) が、入口の方へ戻しつづけるため
const STEP := 1.2; const STEEP := .25 * 1.26; const SLIDE := 6.0   # ひとりでに上がれる段の高さ。これより高い段は、上がれない / 立っていられる、いちばん急な坂の、25cm ごとの上がり (およそ 51 度。Footing.stride の、歩ける坂と同じ) / 急な面を滑り落ちる速さ
static func _indoors(at: Vector3, move: Vector3, ground: Callable, stood: bool, leap: bool, hold: Vector3, top: float) -> Array:
	var up := at.normalized(); var way := move.slide(up)
	if way.length() > 1e-4: for a: float in [0.0, .5, -.5, 1.0, -1.0, 1.4, -1.4]:
		var to := way.rotated(up, a) * cos(a); var side := to.normalized(); var wall: bool = ground.call((at + side * .25).normalized(), at.length()) - at.length() > (STEEP if stood else Footing.LIP)
		var step := (wall or hold) and _ledge(at, side, top, ground); if wall and not step: continue
		var got := Footing.stride(at, to, ground, stood, leap, hold if step else Vector3.ZERO); var on: float = (got[0] - at).dot(side)   # step: 段に手をかけて、上がる途中
		if on > 1e-3 or on > -.03 and got[0].length() > at.length() + 1e-3: return got if step or got[1] and _ledge(at, side, top, ground) else [got[0], Vector3.ZERO]   # 頭がつかえて戻される向きは、やめる
	return [at, Vector3.ZERO]
# side のすぐ先に、高さ top (星の中心から) までで、50cm の奥行きの足場か、越えられる出っぱりがあるか。壁のこぶと、足より下の床は、足場に数えない (塔の角に手をかけたまま、先の床を段と間違えて、どこまでも登った)
static func _ledge(at: Vector3, side: Vector3, top: float, ground: Callable) -> bool:
	var was := -INF; var flat := 0
	for k in 7:
		var h: float = ground.call((at + side * .25 * (k + 1)).normalized(), maxf(top - Footing.LIP, at.length())); if h > top: return false
		flat = flat + 1 if h - was < STEEP else 0; was = h; if flat == 2: return at.length() <= top and h > at.length() - Footing.LIP
	return false
# 立っていられない急な面なら、滑り落ちる向き。くぼみの底と、段の角では ZERO
static func _slope(at: Vector3, ground: Callable) -> Vector3:
	var up := at.normalized(); var x := up.cross(Vector3(.3, .8, .5)).normalized(); var most := STEEP * 4; var out := Vector3.ZERO
	var fall := func(k: int) -> float: return ground.call((at + x.rotated(up, k * TAU / 8) * .5).normalized(), at.length()) - at.length()
	for k in 4:   # 向かい合う二方を、組にして見る。片方がなだらかなら、もう片方は調べない
		var a: float = fall.call(k); if absf(a) <= STEEP * 2: continue
		var b: float = fall.call(k + 4); if a * b < 0 and absf(b) > STEEP * 2 and absf(a - b) > most: most = absf(a - b); out = x.rotated(up, (k if a < 0 else k + 4) * TAU / 8)
	return out

# 歩くときの頭の揺れの進み。底に来たときが、足の着く瞬間 (sound.gd の足音もこれに合わせる)
static var clock := Time.get_ticks_msec   # 揺れの時計 (ミリ秒)。テストではコマ数で進める
static func sway() -> float: return clock.call() * .011

# 水に浸かっているか
func eye(p: Planet) -> Transform3D:
	var up := (pos - p.position).normalized()
	var bob := sin(sway()) * .05 * clampf(vel.length() / 7, 0, 1.5) * float(grounded)
	return Transform3D(Basis.looking_at(facing.slide(up).normalized(), up) * Basis(Vector3.RIGHT, pitch), pos + up * (tall + bob) + lean)
