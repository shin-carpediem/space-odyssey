extends Node3D
# 敵一体の体と動き。どの種類がどう攻めるかは assault.gd。どこに現れるか、技がどう効くか、どんな姿かは monsters.gd
var form := ""         # 土地の姿の名 (haunts.gd)。もとの姿なら空
var kind: String; var row: Array   # 自分の寸法。大きさ・速さ・浮く高さには、倍率 (Monsters.GROW) が掛かっている
var base: float           # 倍率を掛ける前の大きさ。巨体かどうかは、こちらで決める
var hp: float; var pos: Vector3; var fwd: Vector3
var phase := randf() * TAU
var hurt := 0.0           # 打たれてのけぞっている残り秒
signal downed             # 倒された。放ちかけの攻めは、ここで消える (assault.gd)
var dying := -1.0:        # 倒れてからの秒
	set(v):
		if dying < 0 and v >= 0: downed.emit()
		dying = v
var gone := .6            # 倒れてから消えるまでの秒
var held := 0.0           # 封じられて動けない残り秒
var born := 0.0           # 現れてからの秒。はじめは時空の歪みから抜け出てくる
var lift := 0.0; var toss := 0.0   # 打たれて宙に浮いた高さと、その速さ
var slam := 12.0          # 攻める種類なら、次に攻めるまでの秒
var brace := 0.0          # 攻めの構え。立ち止まり、狙う人へ向く残り秒
var rage := false         # 攻める種類は、追い詰められると怒り狂い、攻めの間が詰まる
var foot := 0.0           # どちらの足を踏み出しているか
var stride := 0.0         # 0 立ち止まっている 〜 1 歩いている
var _go := Vector3.ZERO   # いまの歩み。急には出ず、急には止まらない
var _leg := 0.0           # 大きさ1のときの脚の長さ。脚の無い体は 0
var _swing := 0.0         # 脚の振れ幅 (creatures/moves.json)
var leaving := false      # 弱って、背を向けて離れていく
var pause := false; var timer := randf_range(8, 14)   # 立ち止まっているか、いまの歩みか休みの残り秒
var want: Vector3; var way: Vector3   # 向きたい向き / 歩いていく向き
var peer := false         # こちらを見つめている
var _bow := 0.0   # 見下ろす傾き
const BOW := {"shroud": .07, "massif": 0.0}   # 見下ろすときに、体ごと傾く角
var found := false        # 弱点を突かれたことがある
var worn := 0             # 外から見える弱り具合の段。0 無傷 〜 3 倒れる寸前
var skin: ShaderMaterial  # 傷ついた体の肌。傷ついた一体だけ複製する
var broke := false        # 巨体は体力が7割を切ると外殻が砕ける
var ward := ""            # 遺構の番人なら、その遺構の鍵。ふつうの敵は空
var home := Vector3.ZERO  # 番人のいる石室の中心。そこから出ない
var rise := 0.0           # 地の底から立ち上がる巨体なら、立ち上がりきるまでの秒
var asleep := false       # 番人は、近づかれるか打たれるまで、像のように動かない
var debut: RefCounted      # 登場の場面 (core/intro.gd) の前で、姿がまだない。その台本。狙えず、技も効かず、目も覚まさない
var whole := -1          # 無傷の時に当たった技 (何回目に唱えたか)。山の巨体は、その一度では倒れない (Monsters.LEFT)。黒い太陽だけは別
var poise := 0.0; var down := 0.0   # 巨体は、続けて大きく打たれると体勢を崩す。その残り秒
var _skel: Skeleton3D
var _moves := []          # [骨, 回転軸, 位相, 振れ幅, 型]
var tall: float           # 大きさ1のときの背丈
var girth: float          # 大きさ1のときの、中心から体の端まで

func _init(k: String, at: Vector3, face: Vector3) -> void:
	if not Monsters.KINDS.has(k): kind = k; row = [k, "", "6b5a4c", "ff5a3a", 1.0, 100.0, 1.0, 0.0]; base = 1; pos = at; return   # 決まった場所に棲む相手 (denizen.gd)。体は自分で作る
	kind = k; row = Monsters.KINDS[k].duplicate(); base = row[4]; var grow: float = Monsters.GROW[k]; row[4] *= grow; row[6] *= sqrt(grow); hp = row[5]; pos = at; fwd = face; want = face; way = face
	var m := Monsters.sculpt(k); add_child(m)
	_skel = m.find_children("*", "Skeleton3D", true, false)[0]
	var box: AABB = m.find_children("*", "MeshInstance3D", true, false)[0].get_aabb(); tall = box.end.y; girth = maxf(maxf(box.end.x, -box.position.x), maxf(box.end.z, -box.position.z))
	var leg := _skel.find_bone("leg_L"); if leg >= 0: _leg = _skel.get_bone_global_rest(leg).origin.y; _swing = Species.moves_of(row[1]).leg_L[2]
	var mv := Species.moves_of(row[1])
	for b in mv: _moves.append([_skel.find_bone(b), Vector3(mv[b][0][0], mv[b][0][1], mv[b][0][2]), mv[b][1], mv[b][2], int(mv[b][3])])

func big() -> float: return row[4]
func fierce() -> bool: return giant() and Assault.FIERCE.has(kind)   # 攻める種類か。番兵の姿は、遺構の番人の大きさのときだけ
func shown(_eye: Vector3) -> bool: return debut == null   # eye から、印を付けて狙ってよいか
# 閉じた場所の矢印 (ui/pointer.gd) への口。me (人の足もと、星の座標) と同じ閉じた場所にいるなら、矢印の指す所。ほかは ZERO で、矢印は出ない
func lead(_me: Vector3) -> Vector3: return Vector3.ZERO
func in_sight(_eye: Vector3, _at: Vector3) -> bool: return true   # 画面に入っていれば、さえぎられずに見えるか。見えている間は、矢印を消す
func giant() -> bool: return base > 4       # 見上げる巨体か
# 閉じた場所の相手との出会い (Monsters._face)。me は人の足もと (星の座標)
func meets(_me: Vector3) -> bool: return false   # 同じ部屋で、姿が見え、気づかれる少し手前まで来たか。もう起きていれば、部屋に入っただけで出会う
func faces(_me: Vector3) -> bool: return false   # 出会ったあと、まだ部屋にいるか。境で行き来しても切れないよう、少し外まで
func towering() -> bool: return base > 15   # 地平に立つ、山のような体か
func heart() -> Vector3: return pos + pos.normalized() * big() * .9    # 狙う所
func crown() -> Vector3: return pos + pos.normalized() * (big() * tall + .4)   # 名札を出す所

func open_to(_from: Vector3) -> bool: return true   # from から放った大きな技が届くか。閉じた場所の相手は、壁にさえぎられずに見通せる時だけ
# 中だけの技 (magic/close.gd) が当たる所: [体の面の上の点, 面の外への向き]。look は人の見ている向き
func face_at(eye: Vector3, _look: Vector3) -> Array[Vector3]: var d := (eye - heart()).normalized(); return [heart() + d * big() * .62, d]
var reeling := 0.0        # 足もとを突き上げられて、よろめいている残り秒 (Close._reel)
func beside(_eye: Vector3) -> bool: return true   # 同じ部屋にいるか。柱のかげへ回り込む水の糸は、同じ部屋の相手にだけ届く
func sheer() -> bool: return false   # 刃が切り抜ける、細い体か、形のない体か
func stagger(_at: Vector3) -> void: pass
func within(at: Vector3, r: float) -> bool: return pos.distance_to(at) < r + big()   # 技の当たる所に、体があるか
func live(_g: Game, _me: Vector3, _dt: float) -> void: pass   # 動くたびに、まわりの地面や木に起きること (lode.gd, loam.gd)

func take(dmg: float) -> void:
	hp -= dmg; hurt = .35; poise += dmg
	if giant() and down <= 0 and poise > row[5] * .3: down = 4.0; held = maxf(held, 4.0); poise = 0
	toss = clampf(dmg / row[5] * 60, 4, 26) / sqrt(big())   # 軽い敵ほど高く跳ね上がる

func sway() -> void:   # phase に合わせて骨を振る。立ち止まれば手足は静まり、息づく所だけが揺れ続ける
	for m in _moves:
		var s := sin(phase + m[2])
		_skel.set_bone_pose_rotation(m[0], Quaternion(m[1], (maxf(s, 0) if m[4] == 1 else s) * m[3] * (1.0 if m[4] == 2 else maxf(stride, .06))))

# 踏み出している足。符号が変わるときが、足の着く瞬間。脚のある体では、前へ振りきった足が着く
func footing() -> float: return signf(cos(phase) if _leg > 0 else sin(phase))
func landing() -> Vector3:   # その足の着いた所
	var side := fwd.cross(pos.normalized()) * footing() * big()
	return pos + (side * .26 + fwd * _leg * sin(_swing) * big() if _leg > 0 else side * .5)

func room() -> float: return big() * girth * 1.1 + 4   # 足もとの広さ。人へも、これより内へは踏み込まない

# どちらを向き (want)、どちらへどの速さで進むか。to は me への水平な向きと隔たり
func _will(to: Vector3, _me: Vector3, up: Vector3, dt: float) -> Vector3:
	var far := to.length(); var toward := to / far if far > .5 else fwd; peer = false
	if brace > 0: want = toward; peer = true; return Vector3.ZERO
	if leaving: want = -toward; return fwd * row[6]   # 弱ると、怒らずに背を向けて離れていく
	if not giant():   # 小さいものは、寄ってきて眺める
		want = toward; peer = true
		return toward * row[6] if far > room() + 6 else Vector3.ZERO
	timer -= dt   # 地を歩く巨体は、しばらく歩いては立ち止まり、こちらを見下ろす
	if timer < 0:
		pause = not pause; timer = randf_range(6, 10) if pause else randf_range(10, 17)
		way = (toward if far > room() + 60 else up.cross(toward) * (1 if randf() < .5 else -1)).rotated(up, randf_range(-.4, .4))
	peer = pause and far < room() + 260; want = toward if peer else way
	return Vector3.ZERO if pause else fwd * row[6]

# 人の足もとへは踏み込まず、わきへそれる。もう入っていれば、ゆっくり身を引く
func _yield(go: Vector3, at: Vector3, up: Vector3) -> Vector3:
	var d := (at - pos).slide(up); var l := d.length(); var r := room(); d = d / l if l > .5 else fwd
	if l < r + 2: go -= d * maxf(go.dot(d), 0)
	return go - d * row[6] * clampf((1 - l / r) * 4, 0, 1) if l < r else go

# go へ進んでも、体が海に入らないか。前と左右だけを見る。後ろは、もう通った所
# ひとまわりを .3 秒に分けて、正面から左右へ順に見る。規格外の巨体は裾が遠いので、細い入り江を見落とさないよう細かく
var _inland := true; var _eye := 0.0   # 前に見た答え / いくつめの向きまで見たか
func _dry(p: Planet, go: Vector3, dt: float) -> bool:
	if go.is_zero_approx(): return _inland
	var n := 8 if rise > 0 else 4; var ways := n * 2 + 1; var from := int(_eye); _eye += ways * dt / .3
	var out := go.normalized() * big() * girth; var up := pos.normalized()
	for i in range(from, mini(int(_eye), ways)):
		var o := out.rotated(up, ceili(i / 2.0) * (1 if i % 2 else -1) * 1.6 / n)
		if [1.0, .7, .4].any(func(k): return p.height((pos + o * k).normalized()) < p.sea): _inland = false; _eye = 0; return false
	if _eye >= ways: _inland = true; _eye = 0
	return _inland

# 規格外の巨体は、裾の差し渡しが 1km を超える。丸く起伏のある大地で、低い側の裾が宙に浮かないよう、裾の先がみな埋まるまで体を沈める
var _deep := 0.0; var _deeper := 0.0; var _look_deep := 0.0   # いま沈む深さ / 沈みたい深さ / 次に測るまでの秒
func _bury(p: Planet, dt: float) -> void:
	_look_deep -= dt
	if _look_deep <= 0:
		_look_deep = .3; var up := pos.normalized(); var low := pos - up * (_deeper + big() * .1); _deeper = 0   # 沈んだ体の裾は、星が丸い分だけ外の地面に着く。前に測った深さから見る
		for i in 32: var d := (low + fwd.slide(up).normalized().rotated(up, i * TAU / 16) * big() * (3.0 if i < 16 else 3.6)).normalized(); _deeper = maxf(_deeper, pos.length() - (p.R + maxf(p.height(d), p.sea - 6)) * d.dot(up) - big() * .1 + 12)   # 裾の先の芯は、足もとより大きさの 1 割低い
	_deep = _deeper if born < .5 else lerpf(_deep, _deeper, 1 - exp(-1.5 * dt))

# me は人 (星の座標)
func tick(p: Planet, me: Vector3, dt: float) -> void:
	var up := pos.normalized(); var sz := big()
	if dying >= 0:
		dying += dt; visible = dying < Fall.HIDE   # あとは、割れ石が崩れ落ちる (fall.gd)
		return
	var to := (me - pos).slide(up); var go := _will(to, me, up, dt)
	if want.slide(up).length() > .1: fwd = fwd.slide(up).normalized().rotated(up, clampf(fwd.signed_angle_to(want.slide(up), up), -1, 1) * dt * (.8 if giant() else 4.0))   # 大きな体は、ゆっくり向きを変える
	if hurt > 0 and to.length() > .5: go = -to.normalized() * row[6] * .8   # 打たれて、よろめき下がる
	else: go = _yield(go, me, up)
	_go = Vector3.ZERO if held > 0 else _go.lerp(go, 1 - exp(-2.5 * dt)); stride = clampf(_go.length() / row[6], 0, 1)
	# 脚のある体は、地に着いた足が滑らないように、脚の振りから進みを決める: 足が着くたびに、重く一歩ずつ
	var rate := (3 + _go.length()) / maxf(1, sz * .4); go = _go
	if _leg > 0:
		rate = lerpf(3 / maxf(1, sz * .4), row[6] * PI / 2 / (_leg * _swing * sz), stride)
		go = _go.normalized() * _leg * _swing * stride * sz * absf(cos(phase)) * cos(_swing * stride * sin(phase)) * rate
	held -= dt; down -= dt; brace -= dt; born += dt; poise = maxf(0, poise - row[5] * .04 * dt)
	var lean := clampf(minf((4 - down) * 3, down * 2), 0, 1) if down > 0 else 0.0   # 崩れると前へ倒れ込み、やがて起き上がる
	var dir := (pos + go * dt).normalized()
	if ward == "" and not _dry(p, go, dt) or p.in_city(dir) or (p.danger(dir) != Vector3.ZERO and p.danger(up) == Vector3.ZERO) or ward == "" and p.ruin_near(pos + go * dt, room() + 50) and not p.ruin_near(pos, room() + 50) or kind == Monsters.VAST and not Trench._free(p, dir, Monsters.SKIRT) and Trench._free(p, up, Monsters.SKIRT) or rise <= 0 and p.solid(dir) > p.height(dir) + 1 and p.solid(up) <= p.height(up) + 1: dir = up; timer = minf(timer, 0) if not pause else timer; _go = Vector3.ZERO   # 海にも、街にも、遺構のそばにも、自然遺産の岩にも、隕石の落ちる所やえぐれた跡にも入らない(中にいたものは出られる)
	pos = dir * (p.R + (p.wade(dir) if ward != "" else maxf(p.height(dir), p.sea)))
	if kind == Monsters.VAST: _bury(p, dt)
	lift = maxf(0, lift + toss * dt); toss = toss - 30 * dt if lift > 0 else 0.0
	_bow = lerpf(_bow, BOW.get(row[1], .1) if peer else 0.0, 1 - exp(-1.1 * dt))
	phase += dt * rate; hurt = maxf(0, hurt - dt)
	transform = Transform3D((Basis.looking_at(fwd.slide(dir).normalized(), dir) * Basis(Vector3.RIGHT, -_bow - lean * .55)).scaled_local(Vector3.ONE * sz * (1 + hurt * .5) * (smoothstep(.25, Monsters.EMERGE, born) if rise <= 0 else 1.0)), pos + dir * (lift - _deep - (sz * tall * (1 - smoothstep(0, rise, born)) if rise > 0 else 0.0) + sz * (_leg * (cos(_swing * stride * sin(phase)) - 1) if _leg > 0 else absf(sin(phase)) * .08 * stride)))
	sway()
