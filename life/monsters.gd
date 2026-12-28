class_name Monsters
# 魔法で倒す敵。街の外を歩いていると現れ、近づいて襲ってくる。こちらは倒れない。相手の体力だけを削っていく。
const MAX := 4
# 名前: [読み, 姿, 体色, 光る色, 大きさ, 体力, 速さ, 攻撃力, 浮く高さ]
const KINDS := {
	"石番兵": ["いしばんぺい", "sentinel", "8a7a66", "ffb040", 2.6, 140.0, 3.0, 8.0, 0.0],
	"氷晶兵": ["ひょうしょうへい", "prism", "a8dcf0", "6ae8ff", 2.4, 110.0, 3.6, 7.0, 0.0],
	"鋼球兵": ["こうきゅうへい", "orb", "8c93a0", "ff5050", 2.2, 160.0, 3.2, 8.0, 0.0],
	# ここまでの三つは遺構の番人だけの姿で、外を歩いていても現れない。ここから下は見上げるほどの巨体
	"懸層岩": ["けんそうがん", "shroud", "57525c", "b06aff", 13.0, 900.0, 2.6, 12.0, 0.0],
	# 星の獣。天体をかたどった宙に浮く巨体。ほかの敵と同じく陸にだけ現れる
	"冥星鎌": ["めいせいれん", "dusk", "2a2430", "ff4a6a", 11.0, 700.0, 2.8, 11.0, 6.0],
	"氷星嵐": ["ひょうせいらん", "frost", "9cd0ea", "7af0ff", 10.0, 650.0, 3.0, 10.0, 6.0],
	"創星輪": ["そうせいりん", "nova", "6a5a3a", "ffe07a", 12.0, 800.0, 2.6, 12.0, 6.0],
	"虚星渦": ["きょせいか", "abyss", "1a1626", "c07aff", 12.0, 800.0, 2.6, 12.0, 6.0],
	# 地平に立つ、山のような一体
	"巨神": ["きょしん", "titan", "3a2226", "ff4a2a", 22.0, 2500.0, 5.0, 15.0, 0.0],
	# 規格外。山そのものの姿をした、高さ570mほどの一体 (地球の山の倍)。手も足もなく、山のまま地を割って進む。大地や海が山のように盛り上がって、その中から立ち上がる
	"山嶽": ["さんがく", "massif", "6a6d5e", "ffb45a", 125.0, 9000.0, 14.0, 18.0, 0.0]}
const BOSS := "巨神"
const VAST := "山嶽"
const RISE := 10.0             # 規格外の巨体が立ち上がりきるまでの秒
const ASTRAL := ["dusk", "frost", "nova", "abyss"]   # 星の獣の姿
const EMERGE := 1.3            # 歪みから出きるまでの秒。そのあいだは動かない
const SPAN := 2.6              # 裂け目のまわりで景色が乱れる幅。暗がりのまわりの幅の何倍か
const LOFT := 2.4              # 同じく、上へ何倍まで乱れるか
const HUGE := 3               # KINDS の先頭から、番人だけの姿の数


class Foe extends Node3D:
	var kind: String; var row: Array
	var hp: float; var pos: Vector3; var fwd: Vector3
	var phase := randf() * TAU
	var bite := 1.0           # 次に噛みつけるまで
	var hurt := 0.0           # 打たれてのけぞっている残り秒
	var dying := -1.0         # 倒れてからの秒
	var held := 0.0           # 封じられて動けない残り秒
	var born := 0.0           # 現れてからの秒。はじめは時空の歪みから抜け出てくる
	var lift := 0.0; var toss := 0.0   # 打たれて宙に浮いた高さと、その速さ
	var slam := 12.0           # 次の大技(踏みつけ)まで
	var foot := 0.0           # どちらの足を踏み出しているか
	var found := false        # 弱点を突かれたことがある
	var worn := 0             # 外から見える弱り具合の段。0 無傷 〜 3 倒れる寸前
	var skin: ShaderMaterial  # 傷ついた体の肌。傷ついた一体だけ複製する
	var glint: ShaderMaterial # 透ける体の、光る所
	var broke := false        # 巨体は体力が7割を切ると外殻が砕ける
	var rage := false         # 巨体は追い詰められると怒り狂う: 速く動き、大技の間が詰まる
	var ward := ""            # 遺構の番人なら、その遺構の鍵。ふつうの敵は空
	var home := Vector3.ZERO  # 番人のいる石室の中心。そこから出ない
	var rise := 0.0           # 地の底から立ち上がる巨体なら、立ち上がりきるまでの秒
	var asleep := false       # 番人は、近づかれるか打たれるまで、像のように動かない
	var poise := 0.0; var down := 0.0   # 巨体は、続けて大きく打たれると体勢を崩す。その残り秒
	var _skel: Skeleton3D
	var _moves := []          # [骨, 回転軸, 位相, 振れ幅, 型]
	var tall: float           # 大きさ1のときの背丈

	func _init(k: String, at: Vector3, face: Vector3) -> void:
		kind = k; row = KINDS[k]; hp = row[5]; pos = at; fwd = face
		var m := Monsters.sculpt(k); add_child(m)
		_skel = m.find_children("*", "Skeleton3D", true, false)[0]
		tall = m.find_children("*", "MeshInstance3D", true, false)[0].get_aabb().end.y
		var mv := Species.moves_of(row[1])
		for b in mv: _moves.append([_skel.find_bone(b), Vector3(mv[b][0][0], mv[b][0][1], mv[b][0][2]), mv[b][1], mv[b][2], int(mv[b][3])])

	func big() -> float: return row[4]
	func heart() -> Vector3: return pos + pos.normalized() * big() * .9    # 狙う所
	func crown() -> Vector3: return pos + pos.normalized() * (big() * tall + row[8] + .4)   # 名札を出す所

	func take(dmg: float) -> void:
		hp -= dmg; hurt = .35; poise += dmg
		if big() > 4 and down <= 0 and poise > row[5] * .3: down = 4.0; held = maxf(held, 4.0); poise = 0
		toss = clampf(dmg / row[5] * 60, 4, 26) / sqrt(big())   # 軽い敵ほど高く跳ね上がる

	func sway() -> void:   # phase に合わせて骨を振る
		for m in _moves:
			var s := sin(phase + m[2])
			_skel.set_bone_pose_rotation(m[0], Quaternion(m[1], (maxf(s, 0) if m[4] == 1 else s) * m[3]))

	# me へ寄って噛みつく。噛みついたら true
	func tick(p: Planet, me: Vector3, dt: float) -> bool:
		var up := pos.normalized(); var sz := big()
		if dying >= 0:
			dying += dt; scale = Vector3.ONE * sz * maxf(.01, 1 - dying * 1.6); position = pos - up * dying * sz
			return false
		var to := (me - pos).slide(up); var reach := 1.6 + sz * 1.3
		if to.length() > .1: fwd = (fwd + to.normalized() * dt * 4).slide(up).normalized()
		var spd: float = (row[6] if to.length() > reach and held <= 0 else 0.0) * (-.8 if hurt > 0 else 1.0) * (1.5 if rage else 1.0)
		held -= dt; down -= dt; born += dt; poise = maxf(0, poise - row[5] * .04 * dt)
		var lean := clampf(minf((4 - down) * 3, down * 2), 0, 1) if down > 0 else 0.0   # 崩れると前へ倒れ込み、やがて起き上がる
		var dir := (pos + fwd * spd * dt).normalized()
		if p.in_city(dir) or (p.danger(dir) != Vector3.ZERO and p.danger(up) == Vector3.ZERO): dir = up   # 街にも、隕石の落ちる所やえぐれた跡にも入らない(中にいたものは出られる)
		pos = dir * (p.R + maxf(p.height(dir), p.sea - (sz * .5 if rise > 0 else 0.0)) + row[8])   # 規格外の巨体は、海の底を踏んで歩く
		lift = maxf(0, lift + toss * dt); toss = toss - 30 * dt if lift > 0 else 0.0
		phase += dt * (3 + absf(spd)) / maxf(1, sz * .4); hurt = maxf(0, hurt - dt); bite -= dt
		var lunge := maxf(0, bite - 4.4) * 2.5   # 噛みついた直後に前へ出る
		transform = Transform3D((Basis.looking_at(fwd.slide(dir).normalized(), dir) * Basis(Vector3.RIGHT, -lean * .55)).scaled_local(Vector3.ONE * sz * (1 + hurt * .5) * (smoothstep(.25, EMERGE, born) if rise <= 0 else 1.0)), pos + dir * (lift - (sz * tall * (1 - smoothstep(0, rise, born)) if rise > 0 else 0.0) + absf(sin(phase)) * .08 * sz + row[8] * .15 * sin(phase * .4) - lean * row[8] * .8) + fwd * lunge)
		sway()
		if to.length() > reach + .6 or bite > 0 or held > 0 or absf(me.length() - pos.length()) > sz * 2 + 3: return false
		bite = 4.8
		return true

var g: Game
var list: Array[Foe] = []
var planet: Planet
var wait := 18.0              # 次の出現まで

var rare := .06              # 規格外の巨体が現れる割合
static var _made := {}
const WARDS := ["石番兵", "氷晶兵", "鋼球兵"]   # 遺構の番人の姿。番兵と同じ形で、見上げる大きさ

func _init(game: Game) -> void: g = game

func clear() -> void:
	for f in list:
		if is_instance_valid(f): f.free()
	list.clear(); planet = null

func spawn(p: Planet, k: String, at: Vector3, face: Vector3) -> Foe:
	if planet != p: clear(); planet = p
	var f := Foe.new(k, at, face)
	if k == VAST: f.rise = RISE
	p.add_child(f); list.append(f); f.held = maxf(EMERGE, f.rise); f.tick(p, at + face, 0)
	var up := at.normalized(); var high: float = f.big() * f.tall * 1.25 + f.row[8]
	if k == VAST: _swell(p, f)
	else: g.hush = EMERGE; rift(p, at + up * high * .45 - f.fwd * f.big() * .4, up, f.fwd, high, f.big() * 2.6, smoothstep(.1, -.15, (g.star.position - p.position).normalized().dot(up)))
	if f.big() > 4:   # 巨体は現れるなり咆哮する: 衝撃の輪が広がり、地が揺れる
		f.create_tween().tween_callback(func():   # 歪みから出きってから吠える
			Shape.spray(p, f.pos, Color(.4, .36, .32), 50, f.big() * 6, 1.4, up)   # 足もとの土が吹き飛ぶ
			g.shake = maxf(g.shake, 1.2)).set_delay(f.held)
	return f

# 規格外の巨体は、裂け目からではない。大地や海が山のように盛り上がり、それを割って立ち上がる
func _swell(p: Planet, f: Foe) -> void:
	var up := f.pos.normalized(); var wet := p.height(up) < p.sea; var r := f.big() * 3.3; var high := f.big() * f.tall * .4; var base := up * (p.R + p.ground(up) - 2)
	var dome := MeshInstance3D.new(); dome.mesh = Fx._keep("asteroid", Magic._asteroid); p.add_child(dome)   # でこぼこの山なりに
	dome.material_override = Themes.mat(Color(.16, .36, .46), 0, 0, .12) if wet else Shape.shader("rubble", {"tint": Color(.3, .27, .22)})
	var b := Fx.toward(up); var chip := Color(.6, .68, .72) if wet else Color(.4, .36, .32); var side := up.cross(f.fwd); var speed := f.big() * .8
	f.tree_exiting.connect(dome.queue_free)   # 巨体が消えたら、盛り上がりも残さない
	Fx.flow(dome, func(q): dome.transform = Transform3D(b.scaled_local(Vector3(r * (.6 + .4 * q), maxf(high * pow(sin(PI * q), .7), .01), r * (.6 + .4 * q))), base), RISE).tween_callback(dome.queue_free)
	var steps := []
	for i in int(RISE): steps.append([1.0 if i else .05, func():   # 盛り上がる間じゅう、土砂か水しぶきが噴き、地が揺れる
		g.shake = maxf(g.shake, 2.2)
		for j in 3: Shape.spray(p, base + up * high * .3 + side.rotated(up, randf() * TAU) * r * randf_range(.2, .8), chip, 50, speed, 3.0, up, 2)])
	Fx.script(dome, steps)
	g.hud.say("海が山のように盛り上がり、途方もない巨体が立ち上がる" if wet else "大地が山のように盛り上がり、途方もない巨体が立ち上がる", 6)

# 遺構の輪の中心に、番人が像のように眠っている。近づくか打つと目を覚ます
func _wards(p: Planet, me: Vector3) -> void:
	var beside := false
	for i in p.ruins.size():
		var n := p.ruins[i]; var key := "%d:%d:%d" % [p.sys_id, p.body.index, i]
		if n.position.distance_to(me) < 260: beside = true; Crypt.tell(n)   # 石室の明かりを、その中で飛び散る土くれへも
		if n.position.distance_to(me) > 260 or p.scars.wards.has(key) or list.any(func(f): return f.ward == key): continue
		var f := Foe.new(WARDS[(p.body.seed + i) % WARDS.size()], n.position, n.basis.z)
		f.row = f.row.duplicate(); f.row[4] = 6.0; f.row[5] = 2600.0; f.hp = 2600; f.ward = key; f.home = n.position; f.asleep = true; f.born = 9; f.slam = 6
		p.add_child(f); list.append(f); f.tick(p, n.position + n.basis.z, 0)
	if not beside: Crypt.leave()

# 時空の歪み: 景色が縦に引き伸ばされて色と光を失い、足もとから細い暗がりが立ちのぼる。敵はその奥から抜け出てくる。出きると、暗がりは上から消え、景色が戻る
static func rift(to: Planet, at: Vector3, up: Vector3, fwd: Vector3, high: float, wide: float, dark: float) -> void:
	var r := Fx.part(to, Fx._keep("quad", func(): return QuadMesh.new()), "still", Color.WHITE, {"aspect": high / wide * 2, "seed": fposmod(at.x + at.z, TAU), "span": SPAN, "loft": LOFT, "dark": dark, "water": Shape.v3((to.body.water * lerpf(.7, .015, dark)).linear_to_srgb())})
	r.basis = Basis(up, fwd.cross(up).normalized(), fwd) * Basis.from_scale(Vector3(high * LOFT, wide * SPAN, 1)); r.position = at + up * high * (LOFT - 1) / 2
	Fx.put(r, "hub", r.transform.affine_inverse() * Vector3.ZERO); Fx.put(r, "sea", to.R + to.sea if to.body.has_sea() and to.body.type != "lava" else 0.0)
	r.material_override.render_priority = -3   # 半透明の物の中でいちばん先、海(-2)と靄(-1)よりも先に描く。後に描くと、透ける体の敵や技の光を塗りつぶす
	Fx.flow(r, func(q): Fx.put(r, "pull", smoothstep(0, .2, q) - smoothstep(.75, 1, q)); Fx.put(r, "rise", smoothstep(.08, .4, q) - smoothstep(.68, .95, q)), EMERGE + .7).tween_callback(r.queue_free)
	_hush(to, at - up * high * .4, up, wide)

# 裂け目の足もとの土ぼこり。宙に止まったまま現れ、敵が出きるころ、思い出したように流れだす
static func _hush(to: Node3D, at: Vector3, up: Vector3, wide: float) -> void:
	var m := StandardMaterial3D.new(); m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES; m.billboard_keep_scale = true
	m.albedo_texture = Fx._keep("puff", Fx._puff); m.albedo_color = Color(.42, .39, .35, 0); m.render_priority = 3
	var p := CPUParticles3D.new(); var q := QuadMesh.new(); q.material = m; p.mesh = q; p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.amount = 60; p.lifetime = 4; p.preprocess = 2; p.local_coords = true; p.basis = Fx.toward(up); p.position = at
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX; p.emission_box_extents = Vector3(wide * .7, wide * .16, wide * .7)
	p.direction = Vector3(1, .25, 0); p.spread = 25; p.gravity = Vector3.ZERO; p.initial_velocity_min = wide * .05; p.initial_velocity_max = wide * .16; p.scale_amount_min = wide * .012; p.scale_amount_max = wide * .06
	to.add_child(p); p.speed_scale = 0
	Fx.flow(p, func(k): m.albedo_color.a = .34 * smoothstep(0, .1, k) * (1 - smoothstep(.6, 1, k)); p.speed_scale = smoothstep(.36, .55, k), EMERGE * 2.4).tween_callback(p.queue_free)

# me(惑星ローカル)のまわり。街の中と遺構のそばには出ない。陸の敵は陸に、星の獣は海の上にだけ出る
func tick(p: Planet, me: Vector3, dt: float) -> void:
	if planet != p: clear(); planet = p
	wait -= dt; _wards(p, me)
	if wait < 0 and list.size() < MAX and g.on_foot() and not p.in_city(me.normalized()):
		var up := me.normalized(); var night: bool = (g.star.position - p.position).normalized().dot(up) < -.1   # 夜は敵が活気づく: 早く現れる
		wait = randf_range(15, 33) * (.6 if night else 1.0)
		var side := up.cross(Vector3(.3, .7, .64)).normalized().rotated(up, randf() * TAU)
		var k: String = KINDS.keys().filter(func(n): return n != VAST and n not in WARDS).pick_random()   # どの敵も、どの星でも、同じ割合で出る
		if randf() < rare and not list.any(func(f): return f.kind == VAST): k = VAST   # 規格外の巨体だけは、まれに。陸にも海にも現れる
		if k == BOSS and list.any(func(f): return f.kind == BOSS): return
		var god := k == BOSS; var vast := k == VAST; var astral: bool = KINDS[k][1] in ASTRAL; var dir := (up + side * (800.0 if vast else 280.0 if god else (130.0 if astral or KINDS[k][1] == "shroud" else randf_range(38, 65))) / p.R).normalized()   # 巨神だけは地平に立つ。垂れる岩の層と星の獣は見上げる高さなので、離れて現れる
		if (vast or p.height(dir) > p.sea + 1) and p.danger(dir) == Vector3.ZERO and not p.in_city(dir, 450 if vast else 120 if god else 30) and not p.ruin_near(dir * p.R, 700 if vast else 400 if god else 150):
			spawn(p, k, dir * (p.R + p.ground(dir)), -side)
			if astral: g.hud.say("星をかたどる巨きな影が現れた", 5)
			if k == BOSS: g.shake = maxf(g.shake, 1.5); g.hud.say("地平に、山のような巨神が現れた", 5)
	for f in list.duplicate():
		if f.big() > 15: g.shake = maxf(g.shake, pow(absf(sin(f.phase)), 8) * .7 * clampf(1 - f.pos.distance_to(me) / (3000.0 if f.rise > 0 else 400.0), 0, 1))   # 一歩ごとに地が揺れる
		var foot := signf(sin(f.phase))
		if f.big() > 4 and f.row[8] < 3 and f.dying < 0 and f.held <= 0 and foot != f.foot and f.pos.distance_to(me) > 2 + f.big() * 2.6:   # 巨体の一歩ごとに土煙
			Shape.spray(p, f.pos + f.fwd.cross(f.pos.normalized()) * foot * f.big() * .5, Color(.42, .38, .33), 14, f.big() * 2.2, 1.0, f.pos.normalized())
			g.shake = maxf(g.shake, .35 * clampf(1 - f.pos.distance_to(me) / (20.0 * f.big()), 0, 1))
			g.magic._break(p, p.things_near(f.pos, minf(f.big() * 1.3, 150)).filter(func(t): return t.kind != Fragile.BUILDING and not p.scars.has(t.id)), false)   # 巨体は、行く手の木や岩を踏み倒して進む
		f.foot = foot
		if f.dying > .6 or f.pos.distance_to(me) > 330 + f.big() * 20: f.queue_free(); list.erase(f)
		elif f.asleep:
			if f.pos.distance_to(me) > 24 and f.hp >= f.row[5]: continue
			f.asleep = false; g.hud.say("遺構の番人が目を覚ました", 4); g.shake = maxf(g.shake, 1.2); Shape.spray(p, f.pos, Color(.4, .36, .32), 50, f.big() * 6, 1.4, f.pos.normalized())
		elif f.tick(p, me, dt): g.struck()
		if f.ward != "" and f.pos.distance_to(f.home) > 24:   # 番人は石室を出ない
			var d: Vector3 = (f.home + (f.pos - f.home).limit_length(24)).normalized(); f.pos = d * (p.R + p.height(d))
		elif f.dying < 0 and f.held <= 0: _special(p, f, me, dt)
	g.heavens.dread = lerpf(g.heavens.dread, 1.0 if list.any(func(f): return f.big() > 15 and f.rise <= 0 and f.dying < 0) else 0.0, minf(dt * .7, 1))

const GAPS := [Vector3(.1, 3.2, -.85), Vector3(.85, 4.05, -.5), Vector3(.35, .9, -.75)]   # 垂れる岩の層の、正面から見えるすきま (姿の座標)

# 巨体は踏みつけて衝撃の輪を広げる(跳べばかわせる)
func _special(p: Planet, f: Foe, me: Vector3, dt: float) -> void:
	f.slam -= dt
	var far := f.pos.distance_to(me); var huge := f.big() > 4
	if f.slam > 0 or not huge or far > (3000.0 if f.rise > 0 else 420.0 if f.big() > 15 or f.row[1] == "shroud" else 240.0): return
	f.slam = randf_range(15, 24) * (.45 if f.rage else 1.0); var col := Color(f.row[3])
	if f.ward != "" and far < 60 and randf() < .65:   # 番人だけの大技。姿ごとに違うものが床を破る
		f.slam *= .6; var up := me.normalized(); var to := (me - f.pos).slide(up).normalized(); var spots := []
		match f.row[1]:
			"sentinel":   # 岩の柱が、番人から足もとへ一列に突き上がる
				for i in 8: spots.append(me + to * (i - 5) * 5.0)
				_thrust(p, spots, Fx._keep("pillar", func(): return Flora.rock(Color(.3, .28, .25), 5)), Vector3(2.4, 9, 2.4), Color(.34, .31, .28), false)
			"prism":   # 氷の棘が、まわりを囲んでから足もとを貫く
				for i in 9: spots.append(me + to.rotated(up, i * TAU / 9) * 7.0)
				spots.append(me)
				_thrust(p, spots, Fx._keep("spike", func(): var c := Shape.cyl(0, 1, 1, 6); c.material = Themes.mat(Color(.62, .82, .92), 0, .1, .2); return c), Vector3(1.3, 8, 1.3), Color(.68, .86, .94), false)
			_:   # 鋼の刃が、天井から降って突き立つ
				spots.append(me)
				for i in 9: spots.append(me + (to * randf_range(-10, 10) + to.cross(up) * randf_range(-10, 10)))
				_thrust(p, spots, Fx.blade(), Vector3(6, 6, 6), Color(.62, .64, .68), true)
		return
	if (f.big() > 15 or f.row[1] == "shroud") and (far > 240 or randf() < .5):   # 巨神のひとにらみと、垂れる岩の層のすきまからもれる光: 地を焼く。光の当たる所から逃げる
		var d := me.normalized(); var at := d * (p.R + p.ground(d) + .6); var eye := f.pos + f.pos.normalized() * f.big() * (f.tall * .32 if f.rise > 0 else 1.7); var r := 24.0
		var from: Array = GAPS.map(func(v): return f.transform * v) if f.row[1] == "shroud" else [eye]   # 光の出どころ。垂れる岩の層は、層のすきまの三か所からもれて一点に集まる
		for i in from.size():
			var b := Fx.beam(p, col); var k := 1.0 if i == 0 else .4
			if from.size() > 1: b.append(Fx.halo(p, from[i], col, 1))
			Fx.flow(b[0], func(q):
				Fx.span(b, from[i], at, k * (.5 if q < .6 else 7 * (1 - pow((q - .6) / .4, 3))))
				if b.size() > 2: b[2].scale = Vector3.ONE * k * 34 * (q / .6 if q < .6 else 1 - (q - .6) / .4), 2.5).tween_callback(func(): for n in b: n.queue_free())
		Fx.script(f, [[1.5, func():
			Fx.burst(p, at + d * 5, col, r * 1.3, 1.0); Fx.light(p, at + d * 8, col, r * 6, 9, .8); Shape.spray(p, at, Color(.4, .36, .32), 70, r * 1.8, 1.6, d); g.shake = maxf(g.shake, 2.0)
			if g.on_foot() and (g.walker.pos - p.position).distance_to(at) < r: g.struck()]])
		return
	if far > 45 + f.big() * 2:   # 遠くの相手には、足もとから噴き上がる連弾。土が舞いはじめた所から走って離れる
		var mu := me.normalized(); var side := mu.cross(f.pos - me).normalized()
		var steps := []
		for i in 3:
			var d := (me + (side * randf_range(-22, 22) + side.cross(mu) * randf_range(-22, 22)) * (0.0 if i == 0 else 1.0)).normalized()
			var at := d * (p.R + p.ground(d) + .6); var r := 13.0
			Shape.spray(p, at, Color(.4, .36, .32), 10, r * .5, 1.0, d)   # 予兆は魔法陣ではなく、足もとから舞いはじめる土
			steps.append([1.3 if i == 0 else .25, func():
				Fx.burst(p, at + d * 4, col, r * 1.2, .7); Fx.light(p, at + d * 6, col, r * 4, 6, .5); Shape.spray(p, at, Color(.4, .36, .32), 30, r * 1.6, 1.2, d); g.shake = maxf(g.shake, .9)
				if g.on_foot() and (g.walker.pos - p.position).distance_to(at) < r: g.struck()])
		Fx.script(f, steps)
	else:
		var r := 30.0 + f.big() * 2; var up := f.pos.normalized(); var at := up * (p.R + p.ground(up) + .6)
		Shape.spray(p, at, Color(.4, .36, .32), 10, r * .5, 1.0, up)   # 予兆は魔法陣ではなく、足もとから舞いはじめる土
		Fx.script(f, [[1.15, func():
			Magic._ring(p, at, col, r * 1.1, .7); Shape.spray(p, at, Color(.4, .36, .32), 60, r * 1.5, 1.4, up); g.shake = maxf(g.shake, 1.6)
			if g.on_foot() and g.walker.grounded and (g.walker.pos - p.position).distance_to(at) < r: g.struck()]])

# 番人の大技: spots(星の座標) に、土ぼこりの予兆から .7 秒で突き出て、しばらく残り、砕ける。そのとき 3.5m 以内にいると当たる。fall なら上から降って突き立つ
func _thrust(p: Planet, spots: Array, mesh: Mesh, size: Vector3, chip: Color, fall: bool) -> void:
	for i in spots.size():
		var d: Vector3 = spots[i].normalized(); var at := d * (p.R + p.wade(d)); var wait := i * .09
		var n := MeshInstance3D.new(); n.mesh = mesh; n.visible = false; p.add_child(n)
		var b := Fx.toward(-d if fall else d).rotated(d, randf() * TAU)
		Fx.script(n, [[wait + .01, func(): Shape.spray(p, at, Color(.4, .36, .32), 10, 6, .7, d)],
			[.7, func():
				g.shake = maxf(g.shake, .5)
				if g.on_foot() and (g.walker.pos - p.position).distance_to(at) < 3.5: g.struck()],
			[1.6, func(): Shape.spray(p, at + d * size.y * .4, chip, 12, size.y * 1.4, 1.0, d); n.queue_free()]])
		Fx.flow(n, func(q: float):
			n.visible = true; var k := minf(q * 7, 1)
			if fall: n.transform = Transform3D(b.scaled_local(size), at + d * (size.y * .75 + 26 * (1 - k)))   # 刃は切っ先を下に。三割ほど埋まる
			else: n.transform = Transform3D(b.scaled_local(Vector3(size.x, size.y * maxf(k, .02), size.z)), at + d * (size.y * k * .5 - .4)), 1.6, wait + .7)

# 姿ごとの弱点。その色の技を放ってしばらくの間は 1.5 倍効く
const WEAK := {"dusk": Arcana.GOLD, "frost": Arcana.FIRE, "nova": Arcana.VOID, "abyss": Arcana.MOON, "titan": Arcana.VOID, "massif": Arcana.MOON, "sentinel": Arcana.JADE, "prism": Arcana.FIRE, "orb": Arcana.THUNDER, "shroud": Arcana.GOLD}

func _hit(f: Foe, dmg: float) -> void:
	if f.dying >= 0: return
	var keen := false; var fresh := f.hurt <= 0   # 弱点に入ったか / 続けざまの当たりではないか
	if g.magic.imbue > 0 and WEAK.get(f.row[1]) == g.magic._tint:
		dmg *= 1.5; keen = true
		if not f.found: f.found = true; g.hud.say("弱点を突いた ・ この力がよく効く", 3)
	var up_before := f.down <= 0
	if not up_before: dmg *= 1.5   # 崩れている間は、よく効く
	f.take(dmg); _wear(f)
	if f.big() > 4 and not f.rage and f.hp > 0 and f.hp < f.row[5] * .4:
		f.rage = true; g.hud.say("巨体が怒り狂った", 3); g.shake = maxf(g.shake, 1.8)
		Shape.spray(planet, f.pos, Color(.4, .36, .32), 50, f.big() * 6, 1.4, f.pos.normalized())
		var lamp := OmniLight3D.new(); lamp.light_color = Color(1, .25, .1); lamp.omni_range = 5; lamp.light_energy = 6; lamp.position.y = f.tall * .6; f.add_child(lamp)   # 赤く燃え立つ (親の大きさぶん広がる)
	if f.big() > 4 and not f.broke and f.hp > 0 and f.hp < f.row[5] * .7:
		f.broke = true; g.hud.say("外殻を砕いた", 3); g.shake = maxf(g.shake, 1.2)
		Shape.spray(planet, f.heart(), _chip(f), 40, f.big() * 4, 1.6, f.pos.normalized(), 1, Color(f.row[3]))
	if up_before and f.down > 0 and f.hp > 0:
		g.hud.say("体勢を崩した! 今が好機", 3); g.shake = maxf(g.shake, 1.5); Shape.spray(planet, f.pos, Color(.4, .36, .32), 40, f.big() * 5, 1.2, f.pos.normalized())
	g.shake = maxf(g.shake, .35)
	var chip := _chip(f); Shape.spray(planet, f.heart(), chip, 10, f.big() * 5, .6, f.pos.normalized(), 1, Color(f.row[3]))   # 当たると、光ではなく体のかけらが飛ぶ
	if keen and fresh: _keen(f, chip)
	if f.hp > 0: return
	f.dying = 0
	if f.ward != "": planet.scars.wards[f.ward] = true; g.progress.save_soon(); g.hud.say("遺構の番人を倒した", 5)
	var sz := f.big()   # 倒れるときは、光ではなく体が砕けて散る
	Shape.spray(planet, f.heart(), chip, 70, sz * 9, 1.8, f.pos.normalized(), 1, Color(f.row[3])); Shape.spray(planet, f.pos, Color(.4, .36, .32), 40, sz * 6, 1.6, f.pos.normalized())
	g.shake = maxf(g.shake, minf(sz * .5, 3))
	Engine.time_scale = .12; g.get_tree().create_timer(.3 if sz > 4 else .1, true, false, true).timeout.connect(func(): Engine.time_scale = 1)   # 仕留めた一瞬、時が止まる
	if sz > 15:   # 巨神の最期: 鎧が崩れ落ち、岩と土ぼこりが高く舞う
		var up := f.pos.normalized()
		for i in 5: Shape.spray(planet, f.pos + up * i * sz * .55, chip, 60, 90, 3.0, up, 3, Color(f.row[3]))
		Shape.spray(planet, f.pos, Color(.4, .36, .32), 120, 140, 3.5, up, 2)
		g.shake = 3; g.hud.say("巨神を討ち取った" if f.kind == BOSS else "山のような巨体が崩れ落ちた", 6)
	g.hud.say("モンスターを討伐", 3)

# 飛び散るかけらの色。体が黒に近い巨体のかけらは、そのままだと空に黒い穴があいたように見えるので、割れたての石の明るさまで上げる
func _chip(f: Foe) -> Color:
	var c := Color(f.row[2])
	if c.v < .45: c.s *= .55; c.v = .5
	c.v = minf(c.v, .7); return c

# 弱り具合を体に出す。残りの体力が減るほど、ひびの光が増し、段が進むたびに殻が一度に剝がれ落ちる (描き方は fur.gdshader の wear)
const STAGES := [1.0, .7, .4, .15, 0.0]   # 段の境。一段目は「外殻が砕ける」、二段目は「怒り狂う」と同じ
func _wear(f: Foe) -> void:
	var left := clampf(f.hp / f.row[5], 0, 1); var n := STAGES.slice(1, 4).filter(func(k): return left < k).size()
	if not f.skin:   # 透ける体は、光る輪や粒まで一緒に欠けていくので、同じ肌で描く
		var mi: MeshInstance3D = f.find_children("*", "MeshInstance3D", true, false)[0]
		f.skin = mi.get_surface_override_material(0).duplicate(); mi.set_surface_override_material(0, f.skin)
		if f.row[1] in ASTRAL: f.glint = f.skin.duplicate(); f.glint.set_shader_parameter("lit", true); mi.set_surface_override_material(1, f.glint)
	for m in [f.skin, f.glint]: if m: m.set_shader_parameter("wear", minf(n + inverse_lerp(STAGES[n], STAGES[n + 1], left), 3.99))
	if n > f.worn: Shape.spray(planet, f.heart(), _chip(f), 26 + n * 12, f.big() * 6, 1.8, f.pos.normalized(), 2.2, Color(f.row[3]))   # 剝がれた殻
	f.worn = n

# 弱点に入った一撃: 大きなかけらが何倍も飛び散り、傷口から光がほとばしる
func _keen(f: Foe, chip: Color) -> void:
	var r := f.big(); var up := f.pos.normalized(); var at := f.heart() + (g.cam.position - planet.position - f.heart()).normalized() * r * 1.1   # こちらを向いた側の傷口
	Shape.spray(planet, at, chip, 60, r * 9, 1.4, up, 2.0, Color(f.row[3]))
	var k := lerpf(.3, 1, Settings.flash)   # 閃光の強さを下げている人には、光を小さく少なく
	Fx.burst(planet, at, Color(f.row[3]), r * (.9 if r > 4 else .4) * lerpf(.6, 1, Settings.flash), .9); Fx.motes(planet, at, Color(f.row[3]), int((40 if r > 4 else 16) * k), r * 2.4, 1.1, 0, r * .045 * k)

# at から r 以内の敵を打つ。打った数を返す
func hit_near(at: Vector3, r: float, dmg: float) -> int:
	var hits := list.filter(func(f): return f.dying < 0 and f.pos.distance_to(at) < r + f.big() + f.row[8])
	for f in hits: _hit(f, dmg)
	return hits.size()

# 視線の先の敵(少しそれていても狙いが吸いつく)
func ahead(eye: Vector3, look: Vector3, far: float) -> Foe:
	var best: Foe; var ba := .3
	for f in list:
		var to := f.heart() - eye
		if f.dying < 0 and to.length() < far and look.angle_to(to) < ba: ba = look.angle_to(to); best = f
	return best

# --- 姿 --- 形は creatures/make.py が彫った骨つきの体。肌は shaders/fur.gdshader、目や紋は光る
const COAT := {"dusk": 9, "frost": 7, "nova": 5, "abyss": 5, "titan": 10, "massif": 12, "sentinel": 9, "prism": 7, "orb": 10, "shroud": 13}   # 姿ごと: 石・氷・鋼板・なめらか・山・垂れる岩の層
const VEINS := {"titan": .1, "dusk": .2, "abyss": .2}   # 肌を光のひびが走る姿と、その強さ。無傷のうちはほのかに。傷みの光 (wear) と見分けがつくように。ほかは素材の肌理だけで見せる
const ACCENT := {"dusk": "8a7f96", "frost": "e6f8ff", "nova": "ffd98a", "abyss": "6a4a9a", "titan": "8a6a3a", "massif": "e4e8ec", "prism": "e6f8ff", "orb": "c8ccd4", "shroud": "71675c"}   # 無ければ体色を少し明るく
static func sculpt(k: String) -> Node3D:
	var row: Array = KINDS[k]
	if not _made.has(k):
		_made[k] = [Shape.shader("fur", {"skin": Color(row[2]), "accent": Color(ACCENT[row[1]]) if ACCENT.has(row[1]) else Color(row[2]).lightened(.18), "coat": COAT[row[1]], "seed": float(k.hash() % 97), "vein": Color(row[3]), "veins": VEINS.get(row[1], 0.0), "size": row[4]}), Themes.mat(Color(row[3]), 3.5)]
		if k == VAST:   # 山ほどの体は、霞に溶けて青い影になってしまう。この一体だけ霞をかけない
			var sh := Shader.new(); sh.code = _made[k][0].shader.code.replace("shader_type spatial;", "shader_type spatial;\nrender_mode fog_disabled;").replace("#include \"", "#include \"res://shaders/"); _made[k][0].shader = sh   # ponytail: 肌のシェーダーを文字で差し替えている。霞を弱めてかけたくなったら、fur に強さの値を足す
		if row[1] in ASTRAL:   # 星の獣は硝子のように透ける。正面は向こうの空がうっすら見え、輪郭ほど濃い
			var sh := Shader.new(); sh.code = _made[k][0].shader.code.replace("shader_type spatial;", "shader_type spatial;\nrender_mode depth_prepass_alpha;").replace("#include \"", "#include \"res://shaders/").replace("NORMAL=bump(NORMAL,VERTEX,h*near);", "NORMAL=bump(NORMAL,VERTEX,h*near); ALPHA=clamp(0.65+0.35*fr+length(em)*0.5,0.0,1.0); ROUGHNESS=min(ro,0.3); SPECULAR=0.65; if(lit){ ALBEDO=vein.rgb; EMISSION=vein.rgb*3.5; ALPHA=1.0; } if(hole>0.5) discard;").replace("uniform float wear", "uniform bool lit=false; uniform float wear"); _made[k][0].shader = sh; _made[k][1] = Themes.mat(Color(row[3]).darkened(.12), 1.8)   # 透けて見える芯は、白く飛ばない明るさに。 ponytail: 上と同じ文字の差し替え。透ける体が増えたら、fur に透け具合の値を足す
	var n: Node3D = load("res://creatures/%s.glb" % row[1]).instantiate()
	var mi: MeshInstance3D = n.find_children("*", "MeshInstance3D", true, false)[0]
	for i in mi.mesh.get_surface_count(): mi.set_surface_override_material(i, _made[k][i])
	return n
