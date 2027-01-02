class_name Peel extends Monsters.Foe
# 捲土。大地をめくって進むもの。幅 400 m の草原の縁が、木を乗せたまま巻き上がり、まんなかの裂け目の奥に、暗い体が見える。顔も目も腕も脚もない。
# ゆっくり進んでは休み、人が前にいれば、地面に二本のひびを走らせ、8 秒あまりの地鳴りのあと、その間へ土の波を一つ送る。ひびの外へ歩けば当たらない。傷つくと裂け目が広がり、倒れると端から順に伏せて、ただの草原に戻る。
# 地形も木も壊さない。通った所は元に戻り、記録にも残らない。人のそばでは地面に戻るので、中へ巻き込まれることもない。山の巨体と、出会う回数を分け合う (Monsters.GREAT)。形は peel_sheet.gd
const KIND := "捲土"
const ROW := ["けんど", "peel", "5c6636", "8a6c4a", 30.0, 9000.0, 10.0]   # 並びは Monsters.KINDS と同じ
const FAR := 340.0; const RUN := 300.0          # 立ち上がる所までの隔たり / 一度に進む道のり
const UP := 7.0; const DOWN := 9.0              # 起き上がる秒 / 端から順に伏せて、草原に戻るまでの秒
const NEAR := 100.0                             # 人がこれより近ければ、進まずに待つ
const WARN := 8.5; const HALF := 21.0; const REACH := 330.0; const PACE := 24.0   # 前ぶれの長さ。人との隔たりによらない / 波の半幅 / 届く隔たり / 波の速さ
const PAST := 110.0; const GAP: Array[float] = [26.0, 40.0]   # 波が人の先まで進む長さ / 次の波まで
const PUSH := .45                               # 波に当たった人を流す強さ (Assault.toss)
const LOST := 6.0                               # 人が前からいなくなって、場所を変えるまでの秒

var sheet: PeelSheet; var surge: PeelSheet; var land: PeelSheet.Land
var act := "rise"; var _t := 0.0; var _v := 0.0; var _lost := 0.0; var _p: Planet; var _near := Vector3(0, 0, 1e5)   # 動き / それに入ってからの秒 / いまの速さ / 前に人がいない秒 / 人のいる所 (面の座標)
var _line: Array[Vector3] = []; var _hit := false; var _toll := ""; var _open := 0.0; var _growl := 0.0; var _survey: Survey

func _init(at: Vector3, face: Vector3) -> void:
	super(KIND, at, face); row = ROW.duplicate(); base = 10; hp = row[5]; fwd = face; gone = DOWN + 1; mood = INF; slam = 14; tall = 2; girth = 7
	sheet = PeelSheet.new(PeelSheet.BEAST); surge = PeelSheet.new(PeelSheet.WAVE); surge.visible = false; add_child(sheet); add_child(surge)
func _exit_tree() -> void: _let_go()

static func spread(p: Planet, at: Vector3, face: Vector3) -> PeelSheet.Land: return PeelSheet.Land.new(p, at, face, Vector2(-232, -350), Vector2(232, RUN + 110), 8)
# on の上に立ち上がる
func settle(on: PeelSheet.Land) -> void:
	_let_go(); land = on; sheet.run = 0; sheet.low = 1; sheet.lay(land); act = "rise"; _t = 0; _v = 0; _lost = 0; _toll = "quake"; _place()
func _place() -> void:
	var s := sheet.tears[0].x; var z := sheet.lead(s) + sheet.rad(s) * .35; pos = land.at(s, z, 0); fwd = land.fwd.slide(pos.normalized()).normalized(); sheet.pose()

func tick(p: Planet, me: Vector3, dt: float) -> void:
	_p = p
	if not land: var on := spread(p, pos, fwd); on.fill(1 << 30); settle(on)
	born += dt; _t += dt; slam -= dt; held = maxf(0, held - dt); down -= dt; hurt = maxf(0, hurt - dt); poise = maxf(0, poise - row[5] * .04 * dt)
	_near = land.local(me); var was := sheet.low; sheet.tm += dt * (.35 if held > 0 else 1.0)
	if dying >= 0: dying += dt; sheet.low = maxf(was, minf(1, dying / DOWN))
	elif act == "rise":   # 1 行に詰めると、次の elif が中の if につながってしまう
		sheet.low = maxf(0, 1 - _t / UP)
		if _t >= UP: _do("go")
	elif act == "lie":
		sheet.low = minf(1, _t / DOWN)
		if _t >= DOWN: _let_go(); _do("seek"); _survey = Survey.new(p, me.normalized())
	elif act == "seek":
		if not _survey.step(): return
		if not _survey.land: dying = gone + 1; return   # 近くに出られる所がなければ、もう出てこない
		settle(_survey.land)
	sheet.put("way", -1.0 if act == "rise" else 1.0)
	var ahead := _near.z - sheet.foot(clampf(_near.x, -190, 190)); _lost = 0.0 if ahead > -10 and absf(_near.x) < 260 else _lost + dt
	_v = move_toward(_v, row[6] if act == "go" and held <= 0 and dying < 0 and (ahead > NEAR or ahead < 0 or absf(_near.x) > 260) else 0.0, 5 * dt); sheet.run += _v * dt
	if dying < 0 and act in ["go", "rest"]:
		if sheet.run > minf(RUN, land.reach) or _lost > LOST: _do("lie"); _toll = "quake"
		elif _t > (16.0 if act == "go" else 6.0): _do("rest" if act == "go" else "go")
	_wave(p, dt); sheet.put("man", Vector3(_near.x, _near.z, _beside())); _place(); _carry(p)
func _beside() -> float: return smoothstep(110, 80, _near.y)   # 人か鳥が、面の上の縁より低い所にいるか。そのそばでは地面に戻り、中へ入ることはない
func _do(what: String) -> void: act = what; _t = 0

# --- 攻め ---
func striking() -> bool: return act == "aim" or act == "wave"
# 前のふちの、人にいちばん近い所から、人の先まで。街や遺構の手前で終わり、海や急な斜面へは進まない
func lane(p: Planet) -> Array[Vector3]:
	var s := clampf(_near.x, -130, 130); var from := Vector2(s, sheet.foot(s) - 5); var to := Vector2(_near.x, _near.z) - from; if to.y < 12 or absf(to.x) > to.y or to.length() > REACH: return []
	var end := from + to.normalized() * (to.length() + PAST); var all := Trench.fit(p, land.dir(from.x, from.y), land.dir(end.x, end.y), HALF); if all.is_empty(): return []
	var n := int(all[0].distance_to(all[1]) * p.R / 10); var was := p.height(all[0])
	for i in range(1, n + 1):
		var h := p.height(all[0].slerp(all[1], i / float(n))); if h < p.sea + 1 or absf(h - was) > 7: all[1] = all[0].slerp(all[1], (i - 1) / float(n)); break
		was = h
	if all[0].distance_to(all[1]) * p.R < to.length() + 30: all.clear()
	return all
func hunt(p: Planet) -> bool:
	_line = lane(p); if _line.is_empty(): return false
	var span := _line[0].distance_to(_line[1]) * p.R; surge.land = PeelSheet.Land.new(p, _line[0], _line[1] - _line[0], Vector2(-45, -45), Vector2(45, span + 45), 5)
	_do("aim"); _t = -1; _open = 0; _hit = false; surge.run = 0; surge.low = 1; return true   # -1: 帯の地面を調べている。前ぶれが見えてから数えはじめる
func _wave(p: Planet, dt: float) -> void:
	if not surge.land: return
	if not striking() or dying >= 0:   # 放っている間に倒れたら、波もその場で沈む
		_open = move_toward(_open, 0, dt); surge.low = move_toward(surge.low, 1, dt); if _open <= 0 and surge.low >= 1: surge.land = null; surge.visible = false; return
	elif _t < 0:
		_t = -1; if not surge.land.fill(60): return
		surge.lay(surge.land); surge.put("span", _span()); surge.visible = true; _t = 0; _toll = "quake"
	elif act == "aim":
		_open = clampf(_t / 2, 0, 1); if _t >= WARN: _do("wave"); _toll = "surge"
	else:
		surge.run = minf(_t * PACE, _span()); surge.low = maxf(1 - _t / .9, smoothstep(_span() - 28, _span(), surge.run)); if surge.run >= _span(): _do("rest"); slam = randf_range(GAP[0], GAP[1])
	surge.tm += dt; surge.put("open", _open); surge.pose()
func _span() -> float: return _line[0].distance_to(_line[1]) * _p.R
# at (星の座標) が、いま波に触れているか
func touched(at: Vector3) -> bool:
	if act != "wave" or surge.low > .6: return false
	var q := surge.land.local(at); return absf(q.x) < HALF * .95 and q.y < 9 and q.z < surge.foot(q.x) + 2 and q.z > surge.run - 14
# 流してよい向き。水の中、深い穴、岩、自然遺産の中へは押し込まない。横、後ろ、前の順に探し、なければ ZERO。野の岩にすぐぶつかる向きは、ほかにない時だけ
static func clear_way(p: Planet, at: Vector3, out: Vector3) -> Vector3:
	var up := at.normalized(); var h := p.solid(up); var spare := Vector3.ZERO
	for a: float in [0.0, .5, -.5, 1.0, -1.0, 1.57, -1.57, 2.3, -2.3, PI]:
		var to := out.slide(up).normalized().rotated(up, a); var ok := true
		for k: float in [5.0, 12.0, 20.0, 30.0]:
			var d := (at + to * k).normalized(); var low := p.height(d); if low < p.sea + .5 or p.water(d) > low + .1 or p.solid(d) > low + .5 or low < h - 9 or low > h + 14 or p.danger(d) != Vector3.ZERO or p.rocks and p.rocks.near(d * (p.R + low), 2): ok = false; break
		if ok and _flies(p, at, to): return to
		if ok and not spare: spare = to
	return spare
# at から to へ流された人の弧 (walker.gd の落ち方と、宙での弱まり) が、着く前に野の岩に触れないか。触れると、そこに着いたとみなされて止まってしまう
static func _flies(p: Planet, at: Vector3, to: Vector3) -> bool:
	var crags := p.crags(at, 20); var far := 60 * PUSH / 2.5
	for i in range(1, 30):
		var x := i * .35; var t := -log(1 - x / far) / 2.5; var foot := at.length() + 24 * PUSH * t - 5.5 * t * t
		if crags.under((at + to * x).normalized(), foot) > foot - .15: return false
	return true

func live(g: Game, me: Vector3, dt: float) -> void:
	var near := clampf(1 - (_near.z - sheet.foot(clampf(_near.x, -190, 190))) / 700, 0, 1) if act != "seek" else 0.0; _growl -= dt
	if _toll == "quake": g.sound.spells.hit("quake", land.at(0, sheet.foot(0), 2) if act != "aim" else surge.land.at(0, 8, 2), _p, 1.0, .85 if act in ["rise", "lie"] else 1.0); _growl = 9
	elif _toll == "surge": _roar(g)
	_toll = ""
	if dying < 0 and act in ["go", "rest"] and _growl < 0: _growl = 11; g.sound.spells.hit("quake", land.at(sheet.tears[0].x, sheet.foot(0), 2), _p, .35, .8)   # ふだんの、遠い唸り
	g.shake = maxf(g.shake, near * (.5 if act in ["rise", "lie"] or dying >= 0 and dying < DOWN else .25 + .9 * clampf(_t / WARN, 0, 1) if act == "aim" else 1.0 if act == "wave" else .12 * _v / row[6]))
	if dying >= 0: return
	if striking():
		Assault._hold(g)
		if not _hit and g.on_foot() and touched(me): _hit = true; _sweep(g, me)
	elif act in ["go", "rest"] and slam < 0 and held <= 0 and g.on_foot() and g.monsters.busy <= 0 and g.monsters.rest <= 0:
		if hunt(_p): g.hud.say("地鳴りがする ・ 二本のひびの外へ逃げろ", 5); Assault._hold(g)
		else: slam = 3
func _roar(g: Game) -> void:   # 波と一緒に動く音。どちらから来て、どちらへ抜けるかが、耳でも分かる
	var n := Node3D.new(); add_child(n); var at := func(_q: float) -> void: if surge.land: n.position = surge.land.at(0, surge.run, 2)
	at.call(0.0); g.sound.spells.hit("surge", Vector3.ZERO, n, 1.1); var sec := _span() / PACE; var again := 4.6
	while again < sec: SpellSound._after(n, again, g.sound.spells.hit.bind("surge", Vector3.ZERO, n, 1.1)); again += 4.6
	Fx.flow(n, at, sec + 2).tween_callback(n.queue_free)
func _sweep(g: Game, me: Vector3) -> void:
	var q := surge.land.local(me); var to := clear_way(_p, me, surge.land.side * (signf(q.x) if absf(q.x) > .5 else 1.0) + surge.land.fwd * .5)
	if to != Vector3.ZERO: Assault.toss(g, to, PUSH)
	else: g.shake = maxf(g.shake, 1.2)   # どちらへ流しても危ない所なら、その場で揺さぶるだけ

# --- 技の当たり --- めくれた面、巻いた縁、裂け目の奥、背中の、どこにでも当たる
func within(at: Vector3, r: float) -> bool: return act != "seek" and sheet.gap(at) < r
func heart() -> Vector3:   # 狙う所。前にいる人には裂け目の奥、後ろや上にいる人には背中
	if not land: return super()
	var s := sheet.tears[0].x; var r := sheet.rad(s); var z := sheet.lead(s)
	if _near.z > sheet.foot(s) - r * .3: var q := sheet.prof(s, r, z, -.1, -4); return land.at(s, q.x, maxf(q.y, 2))
	s = clampf(_near.x, -120, 120); var b := sheet.back(s, sheet.rad(s), sheet.lead(s), .25); return land.at(s, b.x, maxf(b.y, 2))
func crown() -> Vector3: return land.at(0, sheet.lead(0), sheet.rad(0) * 2.3) if land else super()
func shown(_eye: Vector3) -> bool: return act != "seek" and act != "lie" and sheet.low < .5
func room() -> float: return 0.0

# 技を受けた。least は、この一度で残る体力。砕け散らず、土がこぼれるだけ
func strike(g: Game, dmg: float, least: float) -> void:
	hp = maxf(hp - dmg, least); poise += dmg; var fresh := hurt <= 0; hurt = .35; worn = 3 - int(clampf(hp / row[5], 0, .99) * 4)
	if down <= 0 and poise > row[5] * .3: down = 4; held = 4; poise = 0; g.hud.say("うねりが止まった! 今が好機", 3)
	var t := sheet.tears.duplicate(); t[0].z = 21 * (1 + .3 * (1 - clampf(hp / row[5], 0, 1))); sheet.tears = t; sheet.put("tears", t)   # 傷つくほど、裂け目が広がる
	if fresh: Assault._dirt(g, _p, heart(), 24, 36, 2.0, pos.normalized(), 1.6); g.shake = maxf(g.shake, .35)
	if hp > 0: return
	dying = 0; _toll = "quake"; g.hud.say("力の抜けた大地が、端から順に伏せていく", 6); g.hud.say("モンスターを討伐", 3)

# --- 木と岩 --- 本物を隠し、写しを面に乗せて運ぶ。過ぎれば本物に戻す。本物の記録には触れない
const BAND := 24   # 何コマかに分けて見て回る。運ぶ動きは、描き方の側で決まる (shaders/peel_ride.gdshaderinc)
var _riders := []; var _seen := {}; var _packs := {}; var _tour := 0; var _round := 0   # [本物, 横, 前, 組, 番号, 乗っているか] / 見た地形 / 形ごとの束
func _let_go() -> void:
	for r in _riders: if r[5] and is_instance_valid(_p): _back(r)
	for k in _packs: _packs[k][0].queue_free()
	_riders.clear(); _seen.clear(); _packs.clear(); sheet.wood.clear()
func _back(r: Array) -> void: var f: Fragile = r[0]; f.shown = not _p.stands(f); f.draw(_p.stands(f))
func _carry(p: Planet) -> void:
	var keys := p.chunks.keys()
	for i in mini(24, keys.size()):   # 近くの新しい地形を、1 コマに一つまで
		_tour = (_tour + 1) % keys.size(); if _meet(p.chunks[keys[_tour]]): break
	_round = (_round + 1) % BAND
	for i in range(_round, _riders.size(), BAND): _ride(_riders[i])
func _meet(c: Dictionary) -> bool:
	if c.things.is_empty() or _seen.has(c.things[0].id) and is_same(_seen[c.things[0].id], c.things[0]) or c.center.distance_to(pos) > c.size + 520: return false
	_seen[c.things[0].id] = c.things[0]; var fresh := {}
	for f: Fragile in c.things:
		if f.kind not in [Fragile.TREE, Fragile.ROCK]: continue
		var q := land.local(f.at.origin); if absf(q.x) < 205 and q.z > -350 and q.z < RUN + 60: fresh[f.id] = [f, q.x, q.z, null, -1, false]
	for r in _riders.filter(func(o): return fresh.has(o[0].id)): _drop(r); _riders.erase(r)   # 作り直された地形の木は、新しい物に替える
	_riders.append_array(fresh.values()); return true
func _drop(r: Array) -> void: if r[4] >= 0: _packs[r[3]][1].append(r[4]); _packs[r[3]][0].multimesh.set_instance_transform(r[4], NONE); r[4] = -1
# 面が来る少し前に、本物を隠して写しに替え、過ぎたら戻す
func _ride(r: Array) -> void:
	var s: float = r[1]; var rr := sheet.rad(s); var ld := sheet.lead(s); var f: Fragile = r[0]
	if sheet.low >= 1 or rr <= 2 or r[2] > ld + rr + 12 or r[2] < ld + sheet.fore(s, rr) - sheet.tail(s, rr) or _p.scars.has(f.id):
		if r[5]: _drop(r); r[5] = false; _back(r)
		return
	if not r[5]: f.draw(false); r[5] = true
	if r[4] >= 0: return
	var m: Mesh = f.slots[-1].mesh; r[3] = m   # 遠景の形で足りる。人は 100 m ほど離れている
	if not _packs.has(m): _packs[m] = _pack(m)
	if _packs[m][1].is_empty(): return   # 束がいっぱいなら、その木は、過ぎるまで見えないだけ
	r[4] = _packs[m][1].pop_back(); var mm: MultiMesh = _packs[m][0].multimesh; mm.set_instance_custom_data(r[4], Color(s, r[2], 1.0 if f.kind == Fragile.ROCK else 0.0)); mm.set_instance_transform(r[4], f.at)
const PACK := 96; const NONE := Transform3D(Vector3.RIGHT * 1e-5, Vector3.UP * 1e-5, Vector3.BACK * 1e-5, Vector3.ZERO)
func _pack(m: Mesh) -> Array:
	var o := bundle(m, PACK); o.custom_aabb = AABB(pos - Vector3.ONE * 700, Vector3.ONE * 1400); add_child(o); sheet.join(o.material_override)
	for i in PACK: o.multimesh.set_instance_transform(i, NONE)
	return [o, range(PACK)]
# 面に乗る写しの束。元の材質の文に、運ばれる動きを足す
static func bundle(m: Mesh, n: int) -> MultiMeshInstance3D:
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.use_custom_data = true; mm.mesh = m; mm.instance_count = n
	for i in n: mm.set_instance_color(i, Color.WHITE)   # 色を持たせないと 0 と読まれ、葉まで幹の色になる
	var o := MultiMeshInstance3D.new(); o.multimesh = mm; o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; var skin: ShaderMaterial = m.surface_get_material(0).duplicate(); skin.shader = _riding(skin.shader); o.material_override = skin; return o
static func _riding(s: Shader) -> Shader: return Fx._keep("peel_ride %x" % s.code.hash(), func(): var n := Shader.new(); n.code = s.code.replace('#include "res://shaders/', '#include "').replace('#include "noise.gdshaderinc"', '#include "peel_ride.gdshaderinc"').replace('#include "', '#include "res://shaders/').replace("void vertex(){", "void vertex(){ mat4 rode=ride(MODEL_MATRIX,INSTANCE_CUSTOM); MODELVIEW_MATRIX=VIEW_MATRIX*rode; MODELVIEW_NORMAL_MATRIX=mat3(VIEW_MATRIX)*mat3(rode);"); return n)
# 木と岩の写しの、支度の見本
static func timber(p: Planet) -> Node3D:
	var top := Node3D.new(); for m: Mesh in p.tree_forms[1] + [p.rock_far]: top.add_child(bundle(m, 1))
	return top

# 初めて描く時に止まる物の見本 (Prewarm)
static func sample() -> Node3D:
	var top := Node3D.new(); for form: Dictionary in [PeelSheet.BEAST, PeelSheet.WAVE]: top.add_child(PeelSheet.new(form))
	return top

# --- 居場所 --- 人から FAR 先の、幅 460 m・奥行き 750 m の広くなだらかな陸を探し、高さの絵まで作る。数が多いので、何コマにも分ける。済んだら true、見つかっていれば land がある
class Survey:
	const WAYS := 24; const WIDE := 46.0; const SLOPE := [.42, .32]; const LEAST := 166.0; const A_TICK := 4; const FINE := 20   # 試す向きの数 / 荒く見る升の幅と、一升と二升で許す傾き / 少なくともここまで先が開けていること / 1 コマに調べる数 (荒く見る時、高さの絵を作る時)
	const OFF: Array[float] = [FAR, 270, 420]   # 人からの隔たりも変えてみる
	var land: PeelSheet.Land; var p: Planet; var up: Vector3; var _from := randf() * TAU; var _way := 0; var _i := 0; var _rough := PackedFloat32Array(); var _ok := false
	func _init(planet: Planet, at: Vector3) -> void: p = planet; up = at
	func step() -> bool:
		if _ok: return land.fill(FINE)
		if not land:
			if _way >= WAYS: return true
			var to := up.cross(Vector3(.3, .7, .64)).normalized().rotated(up, _from + _way * 7 * TAU / WAYS); var at := (up + to * OFF[_way % 3] / p.R).normalized(); land = Peel.spread(p, at * p.R, (-to).rotated(up, randf_range(-.2, .2))); _way += 1; _i = 0; _rough.clear()
		for q in A_TICK:
			var x := _i % 11; var y := floori(_i / 11.0); if y > 16: _ok = true; return false
			var d := land.dir((x - 5) * WIDE, y * WIDE - 340); var h := p.height(d); _rough.append(h); _i += 1; var bad := not open(p, d, h)
			for k: int in [1, 2]:   # 両端は低くて土に溶けるので、傾きは問わない
				if x > k and x < 10: bad = bad or absf(h - _rough[-1 - k]) > WIDE * k * SLOPE[k - 1]
				if y >= k and x > 0 and x < 10: bad = bad or absf(h - _rough[-1 - k * 11]) > WIDE * k * SLOPE[k - 1]
			if not bad: continue
			if (y - 1) * WIDE - 340 < LEAST: land = null
			else: _ok = true; land.reach = (y - 1) * WIDE - 340 - 46   # 体の入る所が開けていれば、行ける所まで進む
			return false
		return false
	# 街、遺構と洞窟と自然遺産、水のそば、えぐれた跡を避ける
	static func open(p: Planet, d: Vector3, h: float) -> bool:
		return h > p.sea + 4 and p.water(d) < h and not p.in_city(d, 160) and Trench._free(p, d, 60) and p.danger(d) == Vector3.ZERO and p.solid(d) < h + 1 and p.caves.all(func(c): return c.mouth.distance_to(d * p.R) > 220)
	# しばらくして、up に移った人の前に、まだふさわしいか
	func fits(at: Vector3) -> bool: var q := land.local(at * (p.R + p.height(at))); return absf(q.x) < 170 and q.z > 170 and q.z < 480 and land.pits == p.craters.size()
