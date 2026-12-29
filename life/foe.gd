extends Node3D
# 敵一体の体と動き。どこに現れるか、技がどう効くか、どんな姿かは monsters.gd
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

func _init(k: String, at: Vector3, face: Vector3) -> void:
	kind = k; row = Monsters.KINDS[k]; hp = row[5]; pos = at; fwd = face
	var m := Monsters.sculpt(k); add_child(m)
	_skel = m.find_children("*", "Skeleton3D", true, false)[0]
	tall = m.find_children("*", "MeshInstance3D", true, false)[0].get_aabb().end.y
	var mv := Species.moves_of(row[1])
	for b in mv: _moves.append([_skel.find_bone(b), Vector3(mv[b][0][0], mv[b][0][1], mv[b][0][2]), mv[b][1], mv[b][2], int(mv[b][3])])

func big() -> float: return row[4]
func heart() -> Vector3: return pos + pos.normalized() * big() * .9    # 狙う所
func crown() -> Vector3: return pos + pos.normalized() * (big() * tall + row[7] + .4)   # 名札を出す所

func take(dmg: float) -> void:
	hp -= dmg; hurt = .35; poise += dmg
	if big() > 4 and down <= 0 and poise > row[5] * .3: down = 4.0; held = maxf(held, 4.0); poise = 0
	toss = clampf(dmg / row[5] * 60, 4, 26) / sqrt(big())   # 軽い敵ほど高く跳ね上がる

func sway() -> void:   # phase に合わせて骨を振る
	for m in _moves:
		var s := sin(phase + m[2])
		_skel.set_bone_pose_rotation(m[0], Quaternion(m[1], (maxf(s, 0) if m[4] == 1 else s) * m[3]))

# me へ寄る
func tick(p: Planet, me: Vector3, dt: float) -> void:
	var up := pos.normalized(); var sz := big()
	if dying >= 0:
		dying += dt; scale = Vector3.ONE * sz * maxf(.01, 1 - dying * 1.6); position = pos - up * dying * sz
		return
	var to := (me - pos).slide(up); var reach := 1.6 + sz * 1.3
	if to.length() > .1: fwd = (fwd + to.normalized() * dt * 4).slide(up).normalized()
	var spd: float = (row[6] if to.length() > reach and held <= 0 else 0.0) * (-.8 if hurt > 0 else 1.0)
	held -= dt; down -= dt; born += dt; poise = maxf(0, poise - row[5] * .04 * dt)
	var lean := clampf(minf((4 - down) * 3, down * 2), 0, 1) if down > 0 else 0.0   # 崩れると前へ倒れ込み、やがて起き上がる
	var dir := (pos + fwd * spd * dt).normalized()
	if p.in_city(dir) or (p.danger(dir) != Vector3.ZERO and p.danger(up) == Vector3.ZERO): dir = up   # 街にも、隕石の落ちる所やえぐれた跡にも入らない(中にいたものは出られる)
	pos = dir * (p.R + (p.wade(dir) if ward != "" else maxf(p.height(dir), p.sea - (sz * .5 if rise > 0 else 0.0))) + row[7])   # 規格外の巨体は、海の底を踏んで歩く
	lift = maxf(0, lift + toss * dt); toss = toss - 30 * dt if lift > 0 else 0.0
	phase += dt * (3 + absf(spd)) / maxf(1, sz * .4); hurt = maxf(0, hurt - dt)
	transform = Transform3D((Basis.looking_at(fwd.slide(dir).normalized(), dir) * Basis(Vector3.RIGHT, -lean * .55)).scaled_local(Vector3.ONE * sz * (1 + hurt * .5) * (smoothstep(.25, Monsters.EMERGE, born) if rise <= 0 else 1.0)), pos + dir * (lift - (sz * tall * (1 - smoothstep(0, rise, born)) if rise > 0 else 0.0) + absf(sin(phase)) * .08 * sz + row[7] * .15 * sin(phase * .4) - lean * row[7] * .8))
	sway()
