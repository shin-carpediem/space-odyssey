class_name Creature extends Node3D
# 生き物1体。惑星の子で、pos は惑星ローカルの足元(跳ねた分は含まない)。
var species: Species
var sc: float                # 個体の大きさ
var pos: Vector3
var fwd: Vector3
var want: Vector3            # 向きたい方向
var spd := 0.0
var goal := 0.0              # 出したい速さ
var timer := 0.0             # 次に気が変わるまで
var phase := 0.0             # 手足の動きの位相
var cruise: float            # 空の生き物が保つ高さ
var follow := 0.0            # 残り秒数だけプレイヤーについてくる
var scared := 0.0            # 魔法に驚いて逃げている残り秒
var placed := false          # 一度でも高さが決まったか
# 騎乗中
var rider: Node3D
var vy := 0.0
var landed := true
var tilt := 0.0
var _skel: Skeleton3D
var _moves := []             # [骨, 回転軸, 位相, 振れ幅, 型]

func _init(kind: Species, at: Vector3, face: Vector3, big: float) -> void:
	species = kind; pos = at; fwd = face; want = face; sc = big
	var m := species.sculpt(); add_child(m)
	_skel = m.find_children("*", "Skeleton3D", true, false)[0]
	var mv := species.moves()
	for b in mv: _moves.append([_skel.find_bone(b), Vector3(mv[b][0][0], mv[b][0][1], mv[b][0][2]), mv[b][1], mv[b][2], int(mv[b][3])])

func crown() -> Vector3: return pos + pos.normalized() * sc * .7   # 目を向ける先
func reach() -> float: return 2.8 + sc * 1.4
func panic(from: Vector3) -> void:
	scared = 6; follow = 0
	want = (pos - from).slide(pos.normalized()).normalized()
	if want == Vector3.ZERO: want = fwd
func _hop() -> float: return absf(sin(phase * .5)) * .7 * sc * clampf(absf(spd), 0, 1)
func _low() -> float: return sc * (1.5 if species.move == "float" else .45)   # 地面すれすれの高さ

# --- 野生 --- me はプレイヤー(惑星ローカル)、loud は走行や宇宙船など驚かせる動き
func roam(p: Planet, me: Vector3, dt: float, loud: bool) -> void:
	var up := pos.normalized()
	var to := (me - pos).slide(up)
	var dist := pos.distance_to(me)
	var move := species.move
	var base: float = {"walk": 1.6, "hop": 2.4, "fly": 8.0, "float": .8, "swim": 3.5}[move] * sqrt(sc) + .4
	timer -= dt; follow = maxf(0, follow - dt)
	scared = maxf(0, scared - dt)
	var hot := p.danger(pos)   # 隕石が落ちてくる所や、えぐれた跡にいたら、外へ出るまで走りつづける
	if hot != Vector3.ZERO: panic(hot)
	if scared > 0:
		goal = base * (7 if hot != Vector3.ZERO else 4); timer = 1
	elif move in ["walk", "hop"] and follow <= 0 and ((species.temper == Species.TIMID and dist < 7) or (loud and species.temper != Species.FRIENDLY and dist < 26)):
		want = -to.normalized() if to.length() > .1 else fwd
		goal = base * 4; timer = 1.5   # 逃げる
	elif follow > 0 or (species.temper == Species.FRIENDLY and dist < 16 and move != "fly"):
		if to.length() > .1: want = to.normalized()
		goal = base * (3.0 if dist > 9 else 1.2) if dist > 2.2 + sc * 1.3 else 0.0
	elif timer < 0:
		timer = randf_range(2, 7)
		want = fwd.rotated(up, randfn(0, 1) * 1.1)
		goal = base if move in ["fly", "swim", "float"] or randf() < .6 else 0.0
	spd = lerpf(spd, goal, 1 - exp(-3 * dt))
	var f := (fwd + want * dt * 3.5).slide(up)
	fwd = f.normalized() if f.length() > .05 else fwd.rotated(up, .3).slide(up).normalized()
	var dir := (pos + fwd * spd * dt).normalized()
	var called := follow > 0 and species.flies()   # 呼ばれた鳥は街の上にも来る
	if not called and hot == Vector3.ZERO and not species.lives_at(p, (pos + fwd * (spd * dt + 1 + sc)).normalized()):  # 水辺・街・岸で引き返す
		want = fwd.rotated(up, 2.2); timer = 1.5
		fwd = fwd.rotated(up, 2.5 * dt); spd *= .5
		dir = up
	phase += dt * (2.0 + spd * (2.6 / sqrt(sc)) if move != "fly" else 7.0 / sqrt(sc))
	var r := p.R; var lift := 0.0
	match move:
		"walk": r += p.height(dir)
		"hop": r += p.height(dir); lift = _hop()
		"fly", "float":
			r += p.ground(dir)
			if placed: r = lerpf(pos.length(), r + (_low() + .3 if called and to.length() < 30 else cruise + sin(phase * .2) * .6), 1 - exp(-1.5 * dt))
			else: r += cruise
		"swim": r += p.sea + (sin(phase * .22) * 1.8 - .7 if species.plan == "dolphin" else -.35 * sc + sin(phase * .1) * .3)
	placed = true
	_pose(dir, r, lift, clampf(spd / base, .12, 1.3))

func _pose(dir: Vector3, r: float, lift: float, go: float) -> void:
	pos = dir * r
	var b := Basis.looking_at(fwd.slide(dir).normalized(), dir)
	if species.plan == "dolphin": b = b * Basis(Vector3.RIGHT, cos(phase * .22) * .5)
	b = b * Basis(Vector3.RIGHT, tilt)
	transform = Transform3D(b.scaled_local(Vector3.ONE * sc), dir * (r + lift))
	sway(1.0 if species.move == "fly" else go)

func sway(go: float) -> void:
	for m in _moves:
		var s := sin(phase + m[2])
		_skel.set_bone_pose_rotation(m[0], Quaternion(m[1], (maxf(s, 0) if m[4] == 1 else s) * m[3] * (1.0 if m[4] == 2 else go)))

# --- 騎乗 ---
func mount() -> void:
	sc = maxf(sc, {"fly": 2.0, "swim": 1.6}.get(species.move, 1.0))   # 小さな生き物は人を乗せられる大きさになる
	vy = 0.0; landed = not species.flies()
	rider = Node3D.new()   # 乗っている印。姿は描かない
	add_child(rider)

func dismount() -> void:
	rider.queue_free(); rider = null
	tilt = 0.0

# 人を乗せて行ける場所か
func can_carry(p: Planet, dir: Vector3) -> bool:
	if species.flies(): return true
	var h := p.height(dir)
	if species.move == "swim": return h < p.sea - 1 - sc * .5
	return h > p.water(dir) + (.3 if p.body.type == "lava" else -.8 * minf(sc, 2))

# gas: 前後の入力(-1..1)。空の生き物は pitch の向きに昇り降りする
func ride(p: Planet, face: Vector3, pitch: float, gas: float, boost: bool, jump: bool, dt: float) -> void:
	var up := pos.normalized()
	var air := species.flies(); var move := species.move
	var base: float = {"walk": 9.0, "hop": 10.0, "fly": 20.0, "float": 9.0, "swim": 15.0}[move] * clampf(sqrt(sc), .9, 1.7)
	spd = lerpf(spd, base * (gas if gas > 0 else gas * .4) * (1.9 if boost else 1.0), 1 - exp(-2.5 * dt))
	var f := fwd.slide(up).normalized()
	fwd = f.rotated(up, f.signed_angle_to(face.slide(up), up) * (1 - exp(-5 * dt)))
	var dir := (pos + fwd * spd * (cos(pitch) if air else 1.0) * dt).normalized()
	if not can_carry(p, dir) and can_carry(p, up): dir = up; spd *= .5   # 深い水・岸で止まる
	var r := pos.length()
	var low := p.R + (p.ground(dir) + _low() if air else (p.sea - .2 * sc if move == "swim" else maxf(p.height(dir), p.sea - 2)))
	if air:
		var rise := clampf((low - p.R - p.ground(up) - _low()) / dt, 0, absf(spd)) * smoothstep(60, 20, r - low)   # 低く飛ぶあいだは、上り坂に沿って一緒に上がる。でないと、坂に向かって羽ばたいても地面に追いつかれ、飛び立てない
		vy = lerpf(vy, spd * sin(pitch) + (9.0 if jump else 0.0) + rise, 1 - exp(-4 * dt))
		r = clampf(r + vy * dt, low, low + 700)
		landed = r - low < 5
	else:
		vy -= 15 * dt
		r += vy * dt
		if r <= low or (landed and r - low < .9):
			r = low; landed = true; vy = 0.0
			if jump: vy = 8.5; landed = false; r += .01
		else: landed = false
	tilt = lerpf(tilt, pitch * .6 * clampf(spd / base, 0, 1) if air else clampf(vy * .05, -.5, .5), 1 - exp(-5 * dt))
	var safe := p.push_out(dir * r, .6 + .4 * sc)
	if safe != dir * r: spd *= .9; dir = safe.normalized(); r = safe.length()
	phase += dt * (2.0 + absf(spd) * (1.5 / sqrt(sc)) if move != "fly" else 7.0 / sqrt(sc))
	_pose(dir, r, _hop() if move == "hop" and landed else 0.0, clampf(absf(spd) / base, .12, 1.3))
