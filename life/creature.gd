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

# --- 野生 --- me はプレイヤー(惑星ローカル)、loud は走行や大きな鳥など驚かせる動き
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
	if want.dot(fwd) < -.95: want = want.rotated(up, .5)   # 真後ろへは、どちらへ回るか決まらず向き直れない。片側へ回りはじめる
	spd = lerpf(spd, goal, 1 - exp(-3 * dt))
	var f := (fwd + want * dt * 3.5).slide(up)
	fwd = f.normalized() if f.length() > .05 else fwd.rotated(up, .3).slide(up).normalized()
	var dir := (pos + fwd * spd * dt).normalized()
	if hot == Vector3.ZERO and not species.lives_at(p, (pos + fwd * (spd * dt + 1 + sc)).normalized()):  # 水辺・街・岸で引き返す
		want = fwd.rotated(up, 2.2); timer = 1.5
		fwd = fwd.rotated(up, 2.5 * dt); spd *= .5
		dir = up
	phase += dt * (2.0 + spd * (2.6 / sqrt(sc)) if move != "fly" else 7.0 / sqrt(sc))
	var r := p.R; var lift := 0.0; var ahead := dir
	if species.flies() and placed and p.solid(dir) > pos.length() - p.R - 1: dir = up   # 行く手の岩より高く昇ってから、越える
	match move:
		"walk": r += p.height(dir)
		"hop": r += p.height(dir); lift = _hop()
		"fly", "float":
			r += p.ground(ahead)
			if placed: r = lerpf(pos.length(), r + cruise + sin(phase * .2) * .6, 1 - exp(-1.5 * dt))
			else: r += cruise
		"swim": r += p.sea + (sin(phase * .22) * 1.8 - .7 if species.plan == "dolphin" else -.35 * sc + sin(phase * .1) * .3)
	placed = true
	_pose(dir, r, lift, clampf(spd / base, .12, 1.3))

func _pose(dir: Vector3, r: float, lift: float, go: float) -> void:
	pos = dir * r
	var b := Basis.looking_at(fwd.slide(dir).normalized(), dir)
	if species.plan == "dolphin": b = b * Basis(Vector3.RIGHT, cos(phase * .22) * .5)
	transform = Transform3D(b.scaled_local(Vector3.ONE * sc), dir * (r + lift))
	sway(1.0 if species.move == "fly" else go)

func sway(go: float) -> void:
	for m in _moves:
		var s := sin(phase + m[2])
		_skel.set_bone_pose_rotation(m[0], Quaternion(m[1], (maxf(s, 0) if m[4] == 1 else s) * m[3] * (1.0 if m[4] == 2 else go)))

# 首と頭をもたげて、空を見上げる。k は 0〜1。sway のあとに呼ぶ
func crane(k: float) -> void:
	for n in [["neck", .35], ["head", .45]]:
		var i := _skel.find_bone(n[0])
		if i >= 0: _skel.set_bone_pose_rotation(i, _skel.get_bone_pose_rotation(i) * Quaternion(Vector3.RIGHT, n[1] * k))
