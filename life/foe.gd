extends Node3D
# 敵一体の体と動き。だれも襲わない。どこに現れるか、技がどう効くか、どんな姿かは monsters.gd
var kind: String; var row: Array
var hp: float; var pos: Vector3; var fwd: Vector3
var phase := randf() * TAU
var hurt := 0.0           # 打たれてのけぞっている残り秒
var dying := -1.0         # 倒れてからの秒
var gone := .6            # 倒れてから消えるまでの秒
var held := 0.0           # 封じられて動けない残り秒
var born := 0.0           # 現れてからの秒。はじめは時空の歪みから抜け出てくる
var lift := 0.0; var toss := 0.0   # 打たれて宙に浮いた高さと、その速さ
var foot := 0.0           # どちらの足を踏み出しているか
var stride := 0.0         # 0 立ち止まっている 〜 1 歩いている
var leaving := false      # 弱って、背を向けて離れていく
var shy := randf() < .5   # 星の獣のうち、ついて来ずに、見つめたまま間をあけるもの
var pause := false; var timer := randf_range(8, 14)   # 立ち止まっているか、いまの歩みか休みの残り秒
var want: Vector3; var way: Vector3   # 向きたい向き / 歩いていく向き
var peer := false         # こちらを見つめている
var mood := randf_range(9, 16)   # 次の静かなしぐさ (gesture.gd) まで
var _bow := 0.0; var _rear := 0.0; var _neck := -1   # 見下ろす傾き / 天を仰ぐ傾き / 首の骨
const BOW := {"titan": .09, "shroud": .07, "massif": 0.0}   # 見下ろすときに、体ごと傾く角
var found := false        # 弱点を突かれたことがある
var worn := 0             # 外から見える弱り具合の段。0 無傷 〜 3 倒れる寸前
var skin: ShaderMaterial  # 傷ついた体の肌。傷ついた一体だけ複製する
var glint: ShaderMaterial # 透ける体の、光る所
var broke := false        # 巨体は体力が7割を切ると外殻が砕ける
var ward := ""            # 遺構の番人なら、その遺構の鍵。ふつうの敵は空
var home := Vector3.ZERO  # 番人のいる石室の中心。そこから出ない
var rise := 0.0           # 地の底から立ち上がる巨体なら、立ち上がりきるまでの秒
var asleep := false       # 番人は、近づかれるか打たれるまで、像のように動かない
var poise := 0.0; var down := 0.0   # 巨体は、続けて大きく打たれると体勢を崩す。その残り秒
var _skel: Skeleton3D
var _moves := []          # [骨, 回転軸, 位相, 振れ幅, 型]
var tall: float           # 大きさ1のときの背丈
var girth: float          # 大きさ1のときの、中心から体の端まで

func _init(k: String, at: Vector3, face: Vector3) -> void:
	kind = k; row = Monsters.KINDS[k]; hp = row[5]; pos = at; fwd = face; want = face; way = face
	var m := Monsters.sculpt(k); add_child(m)
	_skel = m.find_children("*", "Skeleton3D", true, false)[0]
	var box: AABB = m.find_children("*", "MeshInstance3D", true, false)[0].get_aabb(); tall = box.end.y; girth = maxf(maxf(box.end.x, -box.position.x), maxf(box.end.z, -box.position.z)); _neck = _skel.find_bone("neck")
	var mv := Species.moves_of(row[1])
	for b in mv: _moves.append([_skel.find_bone(b), Vector3(mv[b][0][0], mv[b][0][1], mv[b][0][2]), mv[b][1], mv[b][2], int(mv[b][3])])

func big() -> float: return row[4]
func heart() -> Vector3: return pos + pos.normalized() * big() * .9    # 狙う所
func crown() -> Vector3: return pos + pos.normalized() * (big() * tall + row[7] + .4)   # 名札を出す所

func take(dmg: float) -> void:
	hp -= dmg; hurt = .35; poise += dmg
	if big() > 4 and down <= 0 and poise > row[5] * .3: down = 4.0; held = maxf(held, 4.0); poise = 0
	toss = clampf(dmg / row[5] * 60, 4, 26) / sqrt(big())   # 軽い敵ほど高く跳ね上がる

func sway() -> void:   # phase に合わせて骨を振る。立ち止まれば手足は静まり、息づく所だけが揺れ続ける
	for m in _moves:
		var s := sin(phase + m[2])
		_skel.set_bone_pose_rotation(m[0], Quaternion(m[1], (maxf(s, 0) if m[4] == 1 else s) * m[3] * (1.0 if m[4] == 2 else maxf(stride, .06))))
	if _neck >= 0: _skel.set_bone_pose_rotation(_neck, Quaternion(Vector3.RIGHT, _rear * 1.4 - _bow * 2))

# sec 秒かけて、天を仰いで戻る
func rear(sec: float) -> void: create_tween().tween_method(func(q): _rear = sin(PI * q) * .22, 0.0, 1.0, sec)

func room() -> float: return big() * girth * 1.1 + 4   # 足もとの広さ。人にも、置いてある船にも、これより内へは踏み込まない

# どちらを向き (want)、どちらへどの速さで進むか。to は me への水平な向きと隔たり
func _will(to: Vector3, _me: Vector3, up: Vector3, dt: float) -> Vector3:
	var far := to.length(); var toward := to / far if far > .5 else fwd; peer = false
	if leaving: want = -toward; return fwd * row[6]   # 弱ると、怒らずに背を向けて離れていく
	if big() <= 4 or row[1] in Monsters.ASTRAL and far < 170:   # 星の獣は、向きを変えて見つめたまま、ついて来るか、間をあける。小さいものは、寄ってきて眺める
		want = toward; peer = true
		if shy and big() > 4: return -toward * row[6] if far < room() + 70 else Vector3.ZERO
		return toward * row[6] if far > room() + 6 else Vector3.ZERO
	timer -= dt   # 地を歩く巨体は、しばらく歩いては立ち止まり、こちらを見下ろす
	if timer < 0:
		pause = not pause; timer = randf_range(6, 10) if pause else randf_range(10, 17)
		way = (toward if far > room() + 60 else up.cross(toward) * (1 if randf() < .5 else -1)).rotated(up, randf_range(-.4, .4))
	peer = pause and far < room() + 260; want = toward if peer else way
	return Vector3.ZERO if pause else fwd * row[6]

# 人や船の足もとへは踏み込まず、わきへそれる。もう入っていれば、ゆっくり身を引く
func _yield(go: Vector3, at: Vector3, up: Vector3) -> Vector3:
	var d := (at - pos).slide(up); var l := d.length(); var r := room(); d = d / l if l > .5 else fwd
	if l < r + 2: go -= d * maxf(go.dot(d), 0)
	return go - d * row[6] * clampf((1 - l / r) * 4, 0, 1) if l < r else go

# me は人 (星の座標)、ship は置いてある船
func tick(p: Planet, me: Vector3, dt: float, ship := me) -> void:
	var up := pos.normalized(); var sz := big(); var floats: bool = row[7] > 0
	if dying >= 0:
		dying += dt; scale = Vector3.ONE * sz * maxf(.01, 1 - dying * 1.6); position = pos - up * dying * sz
		return
	var to := (me - pos).slide(up); var go := _will(to, me, up, dt)
	if want.slide(up).length() > .1: fwd = fwd.slide(up).normalized().rotated(up, clampf(fwd.signed_angle_to(want.slide(up), up), -1, 1) * dt * (4.0 if sz < 4 else .9))   # 大きな体は、ゆっくり向きを変える
	if hurt > 0 and to.length() > .5: go = -to.normalized() * row[6] * .8   # 打たれて、よろめき下がる
	else:
		go = _yield(go, me, up)
		if ship != me: go = _yield(go, ship, up)
	if held > 0: go = Vector3.ZERO
	held -= dt; down -= dt; born += dt; poise = maxf(0, poise - row[5] * .04 * dt)
	var lean := clampf(minf((4 - down) * 3, down * 2), 0, 1) if down > 0 else 0.0   # 崩れると前へ倒れ込み、やがて起き上がる
	var dir := (pos + go * dt).normalized()
	if p.in_city(dir) or (p.danger(dir) != Vector3.ZERO and p.danger(up) == Vector3.ZERO) or ward == "" and p.ruin_near(pos + go * dt, room() + 50) and not p.ruin_near(pos, room() + 50): dir = up; timer = minf(timer, 0) if not pause else timer; go = Vector3.ZERO   # 街にも、遺構のそばにも、隕石の落ちる所やえぐれた跡にも入らない(中にいたものは出られる)
	pos = dir * (p.R + (p.wade(dir) if ward != "" else maxf(p.height(dir), p.sea - (sz * .5 if rise > 0 else 0.0))) + row[7])   # 規格外の巨体は、海の底を踏んで歩く
	lift = maxf(0, lift + toss * dt); toss = toss - 30 * dt if lift > 0 else 0.0
	stride = lerpf(stride, clampf(go.length() / row[6], 0, 1), 1 - exp(-2.5 * dt)); _bow = lerpf(_bow, BOW.get(row[1], .1) if peer else 0.0, 1 - exp(-1.1 * dt))
	phase += dt * (3 + go.length()) / maxf(1, sz * .4); hurt = maxf(0, hurt - dt)
	transform = Transform3D((Basis.looking_at(fwd.slide(dir).normalized(), dir) * Basis(Vector3.RIGHT, _rear - _bow - lean * .55)).scaled_local(Vector3.ONE * sz * (1 + hurt * .5) * (smoothstep(.25, Monsters.EMERGE, born) if rise <= 0 else 1.0)), pos + dir * (lift - (sz * tall * (1 - smoothstep(0, rise, born)) if rise > 0 else 0.0) + absf(sin(phase)) * .08 * sz * (1.0 if floats else stride) + row[7] * .15 * sin(phase * .4) - lean * row[7] * .8))
	sway()
