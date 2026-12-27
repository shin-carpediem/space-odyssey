class_name Monsters
# 魔法で倒す敵。街の外を歩いていると現れ、近づいて襲ってくる。倒すとクリスタルを落とす。
const MAX := 4
# 名前: [読み, 姿, 体色, 光る色, 大きさ, 体力, 速さ, 攻撃力, 浮く高さ]
const KINDS := {
	"影狼": ["かげおおかみ", "beast", "1c1826", "ff3a2a", 1.3, 45.0, 6.5, 3.5, 0.0],
	"岩巨像": ["いわきょぞう", "giant", "6a6156", "ffa52a", 2.4, 130.0, 3.0, 8.0, 0.0],
	"紫蜘蛛": ["むらさきぐも", "spider", "2c2140", "c05aff", 1.5, 60.0, 5.5, 4.5, 0.0],
	"夜竜": ["やりゅう", "wyrm", "27333f", "3ad8ff", 2.0, 90.0, 8.0, 6.0, 7.0],
	"凝視眼": ["ぎょうしがん", "gazer", "22302c", "7affc0", 1.3, 35.0, 4.5, 4.0, 1.2],
	"石番兵": ["いしばんぺい", "sentinel", "8a7a66", "ffb040", 2.6, 140.0, 3.0, 8.0, 0.0],
	"氷晶兵": ["ひょうしょうへい", "prism", "a8dcf0", "6ae8ff", 2.4, 110.0, 3.6, 7.0, 0.0],
	"鋼球兵": ["こうきゅうへい", "orb", "8c93a0", "ff5050", 2.2, 160.0, 3.2, 8.0, 0.0],
	# 人の姿をした剣の将。体は小さいが、どの敵よりも強い
	"蒼刃将": ["そうじんしょう", "duelist", "1a1c2a", "7af0ff", 1.3, 3000.0, 9.0, 18.0, 0.0],
	"紅刃将": ["こうじんしょう", "duelist2", "2a1416", "ff3a4a", 1.3, 3000.0, 9.0, 18.0, 0.0],
	"金刃将": ["きんじんしょう", "duelist3", "20241a", "ffd24a", 1.3, 3000.0, 9.0, 18.0, 0.0],
	# ここから下は見上げるほどの巨体
	"岩山獣": ["がんざんじゅう", "crag", "5a544c", "ff7a1a", 5.0, 260.0, 2.4, 9.0, 0.0],
	"氷山塊": ["ひょうざんかい", "berg", "8fc4e0", "5ae0ff", 5.0, 230.0, 2.6, 8.0, 2.0],
	"樹海主": ["じゅかいぬし", "treant", "4a3524", "b6ff4a", 4.5, 210.0, 2.8, 7.5, 0.0],
	"巨人": ["きょじん", "titan", "5d5a66", "ffd24a", 9.0, 450.0, 3.6, 10.0, 0.0],
	"天竜": ["てんりゅう", "wyrm", "2a2438", "ff5a8a", 6.0, 325.0, 7.0, 9.0, 16.0],
	"古巨像": ["こきょぞう", "colossus", "3f5a58", "ffd24a", 8.0, 420.0, 3.0, 10.0, 0.0],
	"冥衣影": ["めいいえい", "shroud", "14121c", "b06aff", 12.0, 900.0, 2.6, 12.0, 0.0],
	# 地平に立つ、山のような一体。まれに現れる
	"巨神": ["きょしん", "titan", "3a2226", "ff4a2a", 22.0, 2500.0, 5.0, 15.0, 0.0]}
const BOSS := "巨神"
const ELITE := 3              # ふつうの大きさの敵のうち、末尾のこの数は剣の将。まれにしか出ない
const RARE := .04
const HUGE := 11              # KINDS の先頭から、ふつうの大きさの敵の数

class Foe extends Node3D:
	var kind: String; var row: Array
	var hp: float; var pos: Vector3; var fwd: Vector3
	var phase := randf() * TAU
	var bite := 1.0           # 次に噛みつけるまで
	var hurt := 0.0           # 打たれてのけぞっている残り秒
	var dying := -1.0         # 倒れてからの秒
	var held := 0.0           # 封じられて動けない残り秒
	var lift := 0.0; var toss := 0.0   # 打たれて宙に浮いた高さと、その速さ
	var slam := 4.0           # 次の大技(踏みつけ・光弾)まで
	var foot := 0.0           # どちらの足を踏み出しているか
	var found := false        # 弱点を突かれたことがある
	var broke := false        # 巨体は体力が7割を切ると外殻が砕け、クリスタルを落とす
	var rage := false         # 巨体は追い詰められると怒り狂う: 速く動き、大技の間が詰まる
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

	# me へ寄って噛みつく。噛みついたら true
	func tick(p: Planet, me: Vector3, dt: float) -> bool:
		var up := pos.normalized(); var sz := big()
		if dying >= 0:
			dying += dt; scale = Vector3.ONE * sz * maxf(.01, 1 - dying * 1.6); position = pos - up * dying * sz
			return false
		var to := (me - pos).slide(up); var reach := 1.6 + sz * 1.3
		if to.length() > .1: fwd = (fwd + to.normalized() * dt * 4).slide(up).normalized()
		var spd: float = (row[6] if to.length() > reach and held <= 0 else 0.0) * (-.8 if hurt > 0 else 1.0) * (1.5 if rage else 1.0) * (2.0 if (row[1] == "beast" or row[1].begins_with("duelist")) and to.length() < 28 else 1.0)   # 狼と剣の将は、間合いに入ると一気に飛びかかる
		held -= dt; down -= dt; poise = maxf(0, poise - row[5] * .04 * dt)
		var lean := clampf(minf((4 - down) * 3, down * 2), 0, 1) if down > 0 else 0.0   # 崩れると前へ倒れ込み、やがて起き上がる
		var dir := (pos + fwd * spd * dt).normalized()
		if p.in_city(dir) or (p.danger(dir) != Vector3.ZERO and p.danger(up) == Vector3.ZERO): dir = up   # 街にも、隕石の落ちる所やえぐれた跡にも入らない(中にいたものは出られる)
		pos = dir * (p.R + maxf(p.height(dir), p.sea) + row[8])
		lift = maxf(0, lift + toss * dt); toss = toss - 30 * dt if lift > 0 else 0.0
		phase += dt * (3 + absf(spd)) / maxf(1, sz * .4); hurt = maxf(0, hurt - dt); bite -= dt
		var lunge := maxf(0, bite - 1.2) * 2.5   # 噛みついた直後に前へ出る
		transform = Transform3D((Basis.looking_at(fwd.slide(dir).normalized(), dir) * Basis(Vector3.RIGHT, -lean * .55)).scaled_local(Vector3.ONE * sz * (1 + hurt * .5)), pos + dir * (lift + absf(sin(phase)) * .08 * sz + row[8] * .15 * sin(phase * .4) - lean * row[8] * .8) + fwd * lunge)
		for m in _moves:
			var s := sin(phase + m[2])
			_skel.set_bone_pose_rotation(m[0], Quaternion(m[1], (maxf(s, 0) if m[4] == 1 else s) * m[3]))
		if to.length() > reach + .6 or bite > 0 or held > 0 or absf(me.length() - pos.length()) > sz * 2 + 3: return false
		bite = 1.6
		return true

var g: Game
var list: Array[Foe] = []
var planet: Planet
var wait := 6.0              # 次の出現まで
var boss_wait := 45.0        # 巨神が現れるまで
var snare := 0.0             # 糸に絡まって足が鈍っている残り秒
var pack := .2               # 小さな敵が群れで現れる割合
var combo := 0; var combo_t := 0.0   # 続けて当てた数。途切れると 0 に戻る
var pops := []               # 浮かび上がる与えた傷の数字 [場所, 量, 経った秒]
static var _made := {}

func _init(game: Game) -> void: g = game

func clear() -> void:
	for f in list:
		if is_instance_valid(f): f.free()
	list.clear(); pops.clear(); planet = null

# その星に出る4種。ふつうの敵と巨体が2種ずつ
static func kinds(p: Planet) -> Array:
	var all := KINDS.keys(); var h := hash(p.body.name); var huge := all.size() - HUGE - 1
	return range(2).map(func(i): return all[(h + i) % (HUGE - ELITE)]) + range(2).map(func(i): return all[HUGE + (h + i) % huge])

# 地球の巨体は土地に合わせる: 雪の極地には氷山、乾いた帯には岩山
static func zone_kind(k: String, lat: float) -> String:
	return "氷山塊" if lat > .86 else ("岩山獣" if lat > .25 and lat < .5 else k)

func spawn(p: Planet, k: String, at: Vector3, face: Vector3) -> Foe:
	if planet != p: clear(); planet = p
	var f := Foe.new(k, at, face)
	p.add_child(f); list.append(f); f.tick(p, at + face, 0)
	Fx.burst(p, f.heart(), Color(KINDS[k][3]), f.big() * 2.5, .7)
	if f.big() > 4:   # 巨体は現れるなり咆哮する: 衝撃の輪が広がり、地が揺れる
		for i in 3: Magic._ring(p, f.heart(), Color(KINDS[k][3]), f.big() * (10 + i * 8), .8 + i * .3)
		g.shake = maxf(g.shake, 1.2)
	return f

# me(惑星ローカル)のまわり。街の中と海の上、遺構のそばには出ない
func tick(p: Planet, me: Vector3, dt: float) -> void:
	if planet != p: clear(); planet = p
	wait -= dt
	if wait < 0 and list.size() < MAX and g.on_foot() and not p.in_city(me.normalized()):
		var up := me.normalized(); var night: bool = (g.star.position - p.position).normalized().dot(up) < -.1   # 夜は敵が活気づく: 早く現れ、群れやすい
		wait = randf_range(5, 11) * (.6 if night else 1.0)
		var side := up.cross(Vector3(.3, .7, .64)).normalized().rotated(up, randf() * TAU)
		var dir := (up + side * randf_range(38, 65) / p.R).normalized()
		if p.height(dir) > p.sea + 1 and p.danger(dir) == Vector3.ZERO and not p.in_city(dir, City.RADIUS + 30) and not (p.ruin and (dir * p.R).distance_to(p.ruin.position) < 150):
			var ks := kinds(p); var k: String = ks[randi() % ks.size()]
			if randf() < RARE: k = KINDS.keys()[HUGE - ELITE + randi() % ELITE]   # どの星でも、まれに剣の将が現れる
			if p.body.map and KINDS[k][4] > 4: k = zone_kind(k, absf(dir.y))
			spawn(p, k, dir * (p.R + p.height(dir)), -side)
			if KINDS[k][4] < 4 and KINDS[k][5] < 1000 and randf() < pack * (2.5 if night else 1.0):   # ときどき群れで来る。まとめて薙ぎ払える
				for i in 5:
					var d2 := (dir + (side.rotated(up, randf() * TAU) * randf_range(5, 16)) / p.R).normalized()
					if p.height(d2) > p.sea + 1: spawn(p, k, d2 * (p.R + p.height(d2)), -side)
				g.hud.say("モンスターの群れが現れた", 3)
	boss_wait -= dt
	if boss_wait < 0 and g.on_foot() and not p.in_city(me.normalized()) and not list.any(func(f): return f.kind == BOSS):
		boss_wait = randf_range(120, 200)
		var up := me.normalized(); var side := up.cross(Vector3(.3, .7, .64)).normalized().rotated(up, randf() * TAU); var dir := (up + side * 280 / p.R).normalized()
		if p.height(dir) > p.sea + 1 and p.danger(dir) == Vector3.ZERO and not p.in_city(dir, City.RADIUS + 120) and not (p.ruin and (dir * p.R).distance_to(p.ruin.position) < 400):
			spawn(p, BOSS, dir * (p.R + p.height(dir)), -side); g.shake = maxf(g.shake, 1.5); g.hud.say("地平に、山のような巨神が現れた", 5)
	for f in list.duplicate():
		if f.big() > 15: g.shake = maxf(g.shake, pow(absf(sin(f.phase)), 8) * .7 * clampf(1 - f.pos.distance_to(me) / 400, 0, 1))   # 一歩ごとに地が揺れる
		var foot := signf(sin(f.phase))
		if f.big() > 4 and f.row[8] < 3 and f.dying < 0 and f.held <= 0 and foot != f.foot and f.pos.distance_to(me) > 2 + f.big() * 2.6:   # 巨体の一歩ごとに土煙
			Shape.spray(p, f.pos + f.fwd.cross(f.pos.normalized()) * foot * f.big() * .5, Color(.42, .38, .33), 14, f.big() * 2.2, 1.0, f.pos.normalized())
			g.shake = maxf(g.shake, .35 * clampf(1 - f.pos.distance_to(me) / (20.0 * f.big()), 0, 1))
			g.magic._break(p, p.things_near(f.pos, f.big() * 1.3).filter(func(t): return t.kind != Fragile.BUILDING and not p.scars.has(t.id)), false)   # 巨体は、行く手の木や岩を踏み倒して進む
		f.foot = foot
		if f.dying > .6 or f.pos.distance_to(me) > 330 + f.big() * 20: f.queue_free(); list.erase(f)
		elif f.tick(p, me, dt): g.damage(f.row[7], "モンスターに倒された")
		elif f.dying < 0 and f.held <= 0: _special(p, f, me, dt)
	g.heavens.dread = lerpf(g.heavens.dread, 1.0 if list.any(func(f): return f.big() > 15 and f.dying < 0) else 0.0, minf(dt * .7, 1))
	combo_t -= dt; snare = maxf(0, snare - dt)
	if combo_t < 0: combo = 0
	for q in pops: q[2] += dt
	pops = pops.filter(func(q): return q[2] < 1.0)

# 巨体は踏みつけて衝撃の輪を広げ(跳べばかわせる)、宙に浮く敵は光弾を撃つ(動けばかわせる)
func _special(p: Planet, f: Foe, me: Vector3, dt: float) -> void:
	f.slam -= dt
	var far := f.pos.distance_to(me); var huge := f.big() > 4
	var web: bool = f.row[1] == "spider"   # 大蜘蛛は糸を吐く。当たると足が鈍る
	var toss: bool = f.row[1] == "giant"   # 岩の巨像は、離れた相手の足もとを砕く
	if f.slam > 0 or not (huge or f.row[8] > 0 or web or toss) or far > (420.0 if f.big() > 15 or f.row[1] == "shroud" else (240.0 if huge else 110.0)): return
	f.slam = randf_range(5, 8) * (.45 if f.rage else 1.0); var col := Color(f.row[3])
	if (f.big() > 15 or f.row[1] == "shroud") and (far > 240 or randf() < .5):   # 巨神と衣の影のひとにらみ: 目から地を焼く光。輪の外へ逃げる
		var d := me.normalized(); var at := d * (p.R + p.ground(d) + .6); var eye := f.pos + f.pos.normalized() * f.big() * (f.tall * .86 if f.row[1] == "shroud" else 1.7); var r := 24.0
		Fx.circle(p, at, d, r, col, 1.4, .3, 8)
		var b := Fx.beam(p, col)
		Fx.flow(b[0], func(q): Fx.span(b, eye, at, .5 if q < .6 else 7 * (1 - pow((q - .6) / .4, 3))), 2.5).tween_callback(func(): for n in b: n.queue_free())
		Fx.script(f, [[1.5, func():
			Fx.burst(p, at + d * 5, col, r * 1.3, 1.0); Fx.light(p, at + d * 8, col, r * 6, 9, .8); Shape.spray(p, at, Color(.4, .36, .32), 70, r * 1.8, 1.6, d); g.shake = maxf(g.shake, 2.0)
			if g.on_foot() and (g.walker.pos - p.position).distance_to(at) < r: g.damage(f.row[7] * 1.5, "巨神の光に焼かれた")]])
		return
	var flier: bool = f.row[8] > 3   # 空を行く巨体は、踏みつけの代わりに光弾の雨を降らせる
	if toss and far < 14: return
	if (huge and not flier and far > 45 + f.big() * 2) or toss:   # 遠くの相手には、足もとから噴き上がる連弾。輪の外へ走って避ける
		var mu := me.normalized(); var side := mu.cross(f.pos - me).normalized()
		var steps := []
		for i in 3 if huge else 1:
			var d := (me + (side * randf_range(-22, 22) + side.cross(mu) * randf_range(-22, 22)) * (0.0 if i == 0 else 1.0)).normalized()
			var at := d * (p.R + p.ground(d) + .6); var r := 13.0 if huge else 7.0
			Fx.circle(p, at, d, r, col, 1.3 + i * .25, .15, 6)
			steps.append([1.3 if i == 0 else .25, func():
				Fx.burst(p, at + d * 4, col, r * 1.2, .7); Fx.light(p, at + d * 6, col, r * 4, 6, .5); Shape.spray(p, at, Color(.4, .36, .32), 30, r * 1.6, 1.2, d); g.shake = maxf(g.shake, .9)
				if g.on_foot() and (g.walker.pos - p.position).distance_to(at) < r: g.damage(f.row[7] * .8, "噴き上がる連弾に倒された")])
		Fx.script(f, steps)
	elif huge and not flier:
		var r := 30.0 + f.big() * 2; var up := f.pos.normalized(); var at := up * (p.R + p.ground(up) + .6)
		Fx.circle(p, at, up, r, col, 1.0, .15, 8)   # 予兆の輪
		Fx.script(f, [[1.15, func():
			Magic._ring(p, at, col, r * 1.1, .7); Shape.spray(p, at, Color(.4, .36, .32), 60, r * 1.5, 1.4, up); g.shake = maxf(g.shake, 1.6)
			if g.on_foot() and g.walker.grounded and (g.walker.pos - p.position).distance_to(at) < r: g.damage(f.row[7], "踏みつけの衝撃に倒された")]])
	else:
		var mu := me.normalized(); var side := mu.cross(f.pos - me).normalized(); var r := 9.0 if huge else 5.0
		for i in 3 if huge else 1:
			var from := f.heart(); var to := me + (side * randf_range(-16, 16) + side.cross(mu) * randf_range(-16, 16)) * (0.0 if i == 0 else 1.0)
			var o := Fx.orb(p, from, col); o.scale = Vector3.ONE * f.big() * .5; var h := Fx.halo(p, from, col, f.big() * 1.5)
			if huge: Fx.circle(p, to, mu, r, col, .8, .2, 6)
			var st := {"back": false}
			Fx.flow(o, func(q):
				o.position = from.lerp(to, q); h.position = o.position
				# 迫る光弾を光の刃で斬ると、撃った相手へ弾き返す
				if not st.back and g.magic._swing > .05 and g.on_foot() and o.position.distance_to(g.walker.pos - p.position) < 9 + r:
					st.back = true; o.visible = false; h.visible = false; var at := o.position
					var o2 := Fx.orb(p, at, Color.WHITE); o2.scale = o.scale * 1.3; g.hud.say("弾き返した", 1.5); g.shake = maxf(g.shake, .8); Fx.burst(p, at, Color.WHITE, 4, .3)
					Fx.flow(o2, func(q2): if is_instance_valid(f): o2.position = at.lerp(f.heart(), q2), .35).tween_callback(func():
						o2.queue_free()
						if is_instance_valid(f): Fx.burst(p, f.heart(), col, f.big() * 3, .7); _hit(f, f.row[7] * 8 * g.progress.blade())), clampf(far / 45, .6, 1.8) + i * .25).tween_callback(func():
				o.queue_free(); h.queue_free()
				if st.back: return
				Fx.burst(p, to, col, r, .6)
				if web and g.mode == Game.Mode.WALK and g.walker.dodging <= 0 and (g.walker.pos - p.position).distance_to(to) < r: snare = 4.0; g.hud.say("糸に絡め取られた ・ 足が鈍る", 3)
				if g.on_foot() and (g.walker.pos - p.position).distance_to(to) < r: g.damage(f.row[7] * .7, "光弾に倒された"))

# 姿ごとの弱点。その色の技を放った直後(刃に力が宿っている間)は 1.5 倍効く
const WEAK := {"beast": Arcana.GOLD, "giant": Arcana.THUNDER, "spider": Arcana.FIRE, "wyrm": Arcana.AZURE, "gazer": Arcana.MOON, "crag": Arcana.JADE, "berg": Arcana.FIRE, "treant": Arcana.FIRE, "titan": Arcana.VOID, "sentinel": Arcana.JADE, "prism": Arcana.FIRE, "orb": Arcana.THUNDER, "colossus": Arcana.MOON, "duelist": Arcana.GOLD, "duelist2": Arcana.AZURE, "duelist3": Arcana.VOID, "shroud": Arcana.GOLD}

func _hit(f: Foe, dmg: float) -> void:
	if f.dying >= 0: return
	if g.magic.imbue > 0 and WEAK.get(f.row[1]) == g.magic._tint:
		dmg *= 1.5
		if not f.found: f.found = true; g.hud.say("弱点を突いた ・ この力がよく効く", 3)
	var up_before := f.down <= 0
	if not up_before: dmg *= 1.5   # 崩れている間は、よく効く
	f.take(dmg)
	if f.big() > 4 and not f.rage and f.hp > 0 and f.hp < f.row[5] * .4:
		f.rage = true; g.hud.say("巨体が怒り狂った", 3); g.shake = maxf(g.shake, 1.8)
		for i in 3: Magic._ring(planet, f.heart(), Color(1, .2, .1), f.big() * (8 + i * 8), .7 + i * .3)
		var lamp := OmniLight3D.new(); lamp.light_color = Color(1, .25, .1); lamp.omni_range = 5; lamp.light_energy = 6; lamp.position.y = f.tall * .6; f.add_child(lamp)   # 赤く燃え立つ (親の大きさぶん広がる)
	if f.big() > 4 and not f.broke and f.hp > 0 and f.hp < f.row[5] * .7:
		f.broke = true; g.progress.crystals += 5; g.hud.say("外殻を砕いた ・ クリスタル +5", 3); g.shake = maxf(g.shake, 1.2)
		Shape.spray(planet, f.heart(), Color(f.row[2]), 40, f.big() * 4, 1.6, f.pos.normalized()); Fx.motes(planet, f.heart(), Color(f.row[3]), 40, f.big() * 3, 1.2)
		var mi: MeshInstance3D = f.find_children("*", "MeshInstance3D", true, false)[0]   # 砕けた体は、ひびが強く光る。その一体だけ肌を複製する
		var skin: ShaderMaterial = mi.get_surface_override_material(0).duplicate(); skin.set_shader_parameter("veins", 2.6); mi.set_surface_override_material(0, skin)
	if up_before and f.down > 0 and f.hp > 0:
		g.hud.say("体勢を崩した! 今が好機", 3); g.shake = maxf(g.shake, 1.5); Magic._ring(planet, f.pos + f.pos.normalized(), Color(f.row[3]), f.big() * 8, .9)
	pops.append([f.heart() + Vector3(randf() - .5, randf() - .5, randf() - .5) * f.big(), dmg, 0.0]); g.shake = maxf(g.shake, .35)
	combo += 1; combo_t = 4.0; g.magic.gain(dmg * (1 + minf(combo, 30) * .1))   # 続けて当てるほど、解放が早くたまる
	Fx.burst(planet, f.heart(), Color(f.row[3]), f.big() * 1.5, .4)
	if f.hp > 0: return
	f.dying = 0
	var sz := f.big(); var col := Color(f.row[3])   # 倒れるときは光になって散る
	Fx.burst(planet, f.heart(), col, sz * 5, 1.4); Fx.motes(planet, f.heart(), col, 140, sz * 9, 2.2, 0, sz * .12); Magic._ring(planet, f.heart(), col, sz * 14, 1.1)
	g.shake = maxf(g.shake, minf(sz * .5, 3)); if sz > 4: g.hud.flash = maxf(g.hud.flash, .35)
	Engine.time_scale = .12; g.get_tree().create_timer(.3 if sz > 4 else .1, true, false, true).timeout.connect(func(): Engine.time_scale = 1)   # 仕留めた一瞬、時が止まる
	if sz > 15:   # 巨神の最期: 天へ抜ける光の柱と、幾重もの輪
		var up := f.pos.normalized(); var b := Fx.beam(planet, col); var base := f.pos
		Fx.flow(b[0], func(q): Fx.span(b, base, base + up * 900 * minf(q * 4, 1), 40 * (1 - pow(q, 3))), 3.0).tween_callback(func(): for n in b: n.queue_free())
		for i in 6: Magic._ring(planet, base + up * (2 + i), col if i % 2 == 0 else Color.WHITE, 150 + i * 90, 1.2 + i * .35)
		Fx.motes(planet, base + up * 40, col, 300, 220, 4.0, 60, .5); Fx.light(planet, base + up * 60, col, 900, 14, 2.5)
		g.hud.flash = 1; g.shake = 3; g.hud.say("巨神を討ち取った", 6)
	var prize := "colossus" if f.big() > 15 else ("giant" if f.big() > 4 or f.row[5] > 1000 else "monster")   # 巨体は実入りも大きい
	var was: int = g.progress.rank()
	var won: int = g.progress.defeat_monster(prize); g.reward("モンスターを討伐", prize, 3)
	if won > 0: g.hud.say("依頼を達成 ・ クリスタル +%d ・ 次の依頼: %sを討伐" % [won, g.progress.quest_now()[3]], 6)
	if g.progress.rank() > was: g.hud.say("狩人の位が %d「%s」に上がった ・ 光の刃が強くなる" % [g.progress.rank(), g.progress.title()], 5)

# at から r 以内の敵を打つ。打った数を返す
func hit_near(at: Vector3, r: float, dmg: float) -> int:
	var hits := list.filter(func(f): return f.dying < 0 and f.pos.distance_to(at) < r + f.big() + f.row[8])
	for f in hits: _hit(f, dmg)
	return hits.size()

# from から to への線に触れる敵を打つ
func hit_line(from: Vector3, to: Vector3, width: float, dmg: float) -> int:
	var hits := list.filter(func(f): return f.dying < 0 and Geometry3D.get_closest_point_to_segment(f.heart(), from, to).distance_to(f.heart()) < width + f.big())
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
const COAT := {"beast": 0, "giant": 4, "spider": 0, "wyrm": 2, "gazer": 5, "crag": 4, "berg": 7, "treant": 8, "titan": 4, "sentinel": 4, "prism": 7, "orb": 5, "colossus": 4, "duelist": 5, "duelist2": 5, "duelist3": 5, "shroud": 4}   # 姿ごと
const ACCENT := {"berg": "e6f8ff", "treant": "2f6a25", "titan": "8a6a3a", "prism": "e6f8ff", "orb": "c8ccd4", "colossus": "b89a4a", "duelist": "d8d2c0", "duelist2": "d8d2c0", "duelist3": "d8d2c0", "shroud": "cfc8b8"}   # 無ければ体色を少し明るく
static func sculpt(k: String) -> Node3D:
	var row: Array = KINDS[k]
	if not _made.has(k): _made[k] = [Shape.shader("fur", {"skin": Color(row[2]), "accent": Color(ACCENT[row[1]]) if ACCENT.has(row[1]) else Color(row[2]).lightened(.18), "coat": COAT[row[1]], "seed": float(k.hash() % 97), "vein": Color(row[3]), "veins": 1.0 if row[4] > 4 else 0.0}), Themes.mat(Color(row[3]), 3.5)]
	var n: Node3D = load("res://creatures/%s.glb" % row[1]).instantiate()
	var mi: MeshInstance3D = n.find_children("*", "MeshInstance3D", true, false)[0]
	for i in mi.mesh.get_surface_count(): mi.set_surface_override_material(i, _made[k][i])
	return n
