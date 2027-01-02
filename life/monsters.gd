class_name Monsters
# 魔法で倒せる巨きなもの。街の外を歩いていると現れ、歩き、立ち止まり、見つめる (動きは foe.gd)。攻めるのは assault.gd に名のある種類だけで、ほかはだれも襲わず、ときどき静かなしぐさを見せる (gesture.gd)。技を当てれば倒せる。
const MAX := 3                 # 野に同時にいる数。遺構の番人は数えない
# 名前: [読み, 姿, 体色, 光る色, 大きさ, 体力, 速さ]
const KINDS := {
	"石番兵": ["いしばんぺい", "sentinel", "8a7a66", "ffb040", 2.6, 140.0, 3.0],
	"氷晶兵": ["ひょうしょうへい", "prism", "a8dcf0", "6ae8ff", 2.4, 110.0, 3.6],
	"鋼球兵": ["こうきゅうへい", "orb", "8c93a0", "ff5050", 2.2, 160.0, 3.2],
	# ここまでの三つは遺構の番人だけの姿で、外を歩いていても現れない。ここから下は見上げるほどの巨体
	"懸層岩": ["けんそうがん", "shroud", "57525c", "b06aff", 13.0, 900.0, 2.6],
	# 大地から生まれた二種。予兆のあとに攻める (beasts.gd)
	"鉱脈蛇": ["こうみゃくだ", "lode", "4a4d57", "ffc27a", 11.0, 850.0, 41.0],
	"泥甲獣": ["でいこうじゅう", "loam", "2b241e", "ffb35a", 14.0, 800.0, 3.4],
	# 地平に立つ、山のような一体
	"巨神": ["きょしん", "titan", "4a3e32", "1e1610", 22.0, 2500.0, 5.0],
	# 規格外。山そのものの姿をした、高さ740mほどの一体。手も足もなく、山のまま地を割って進む。大地が山のように盛り上がって、その中から立ち上がる。陸にだけ出る
	"山嶽": ["さんがく", "massif", "6a6d5e", "ffb45a", 125.0, 9000.0, 14.0]}
# 大きさの倍率。KINDS の大きさに掛かる。技の大きさに見合うように、ここだけで変える。速さはこの平方根だけ増え、歩みはそのぶんゆっくりになる
# 番兵の姿は、遺構の石室の天井に触れない、いちばん大きい倍率 (tests/assault_ward.gd が、体の点を一つずつ確かめる)
const GROW := {"石番兵": 1.35, "氷晶兵": 1.35, "鋼球兵": 1.35, "懸層岩": 1.4, "鉱脈蛇": 1.5, "泥甲獣": 1.5, "巨神": 1.4, "山嶽": 1.3}
const BOSS := "巨神"
const BRIEF := 1.3   # 鉱脈蛇と泥甲獣は早く去るので、そのぶん次までの間をあける。出会う回数を増やさないため
const VAST := "山嶽"
const GREAT := [VAST, "捲土"]   # 特別に大きいもの。rare を分け合い、同時には出ない。捲土 (peel.gd) は骨のある体ではないので、KINDS にはない
const VAST_FAR := 870.0; const SKIRT := 660.0   # 規格外の巨体が立ち上がる所までの隔たり / その裾の半径
const BASIN: float = Whorl.RIM[0]   # 渦の中心のくぼ地の半径。この中には、野の敵を一体も出さない。追ってきて入るのはよい。尾根の頂まで
const RISE := 10.0             # 規格外の巨体が立ち上がりきるまでの秒
const EMERGE := 1.3            # 歪みから出きるまでの秒。そのあいだは動かない
const SPAN := 2.6              # 裂け目のまわりで景色が乱れる幅。暗がりのまわりの幅の何倍か
const LOFT := 2.4              # 同じく、上へ何倍まで乱れるか
const HUGE := 3               # KINDS の先頭から、番人だけの姿の数


const Foe := preload("res://life/foe.gd")   # 一体の体と動き
var g: Game
var list: Array[Foe] = []
var planet: Planet
var wait := 36.0              # 次の出現まで
var ripe := ""                # 次に現れるもの (種類か、土地の姿の名)。AHEAD 秒前に選んで、その間に描き方を支度する
const AHEAD := 24.0
var late: Planet              # 支度が済むまで出番を延ばした星。延ばすのは、一体につき1回まで
var _need: Array = []         # ripe の支度

var busy := 0.0               # いま放っている巨体が、放ち終わるまでの秒。番人も含め、放つのは一度に一体だけ
var rest := 0.0               # 山の巨体の、次の一撃まで待つ秒 (Assault.REST)
var rare := .080             # 特別に大きいもの (GREAT) を試す割合。二つ合わせて。出会う敵のうち、山の巨体は 8% ほどで、歩き続けて 1 時間に一度。捲土は 1% ほど
var turf := .33               # そのうち、捲土を先に試す割合。なだらかな広い所がなければ山になるので、捲土になるのは九つに一つほど
var _last := ""               # 最後に現れた野の敵。山の巨体は、続けて 2 回は出さない
var _plan: Peel.Survey       # 捲土の居場所探し
static var _made := {}
static var _clod := []         # 割れて持ち上がる地面の形 (_clods)
const WARDS := ["石番兵", "氷晶兵", "鋼球兵"]   # 遺構の番人の姿。番兵と同じ形で、見上げる大きさ

func _init(game: Game) -> void: g = game

func clear() -> void:
	for f in list:
		if is_instance_valid(f): f.free()
	list.clear(); planet = null; _plan = null

func spawn(p: Planet, k: String, at: Vector3, face: Vector3) -> Foe:
	if planet != p: clear(); planet = p
	var form := k; k = Haunts.kind_of(k); var f := Beasts.body(k, at, face); Haunts.dress(f, form)   # k は種類か、土地の姿の名
	if k == VAST: f.rise = RISE
	p.add_child(f); list.append(f)
	if f is Peel:   # 裂け目からではなく、草原の縁がそのまま巻き上がる
		if _plan and _plan.land: f.settle(_plan.land); _plan = null
		f.tick(p, at + face * 400, 0); g.hud.say("草原の端が巻き上がり、大地がこちらへ動きだす", 6); return f
	f.held = maxf(EMERGE, f.rise); f.tick(p, at + face, 0)
	var up := at.normalized(); var high: float = f.big() * f.tall * 1.25
	if k == VAST: _swell(p, f)
	elif not f is Lode: g.hush = EMERGE; rift(p, at + up * high * .45 - f.fwd * f.big() * .4, up, f.fwd, high, f.big() * 2.6)
	if f.giant() and not f is Lode:   # 巨体は現れるなり咆哮する: 衝撃の輪が広がり、地が揺れる
		f.create_tween().tween_callback(func():   # 歪みから出きってから吠える
			Shape.spray(p, f.pos, Color(.4, .36, .32), 50, f.big() * 6, 1.4, up)   # 足もとの土が吹き飛ぶ
			g.shake = maxf(g.shake, 1.2)).set_delay(f.held)
	return f

# 規格外の巨体は、裂け目からではない。大地が山のように盛り上がり、それを割って立ち上がる
func _swell(p: Planet, f: Foe) -> void:
	var up := f.pos.normalized(); var r := f.big() * 3.3; var high := f.big() * f.tall * .4; var base := up * (p.R + p.ground(up) - 2)
	var dome := MeshInstance3D.new(); p.add_child(dome)
	dome.mesh = _sod(Transform3D(Fx.toward(up).scaled_local(Vector3(r, high, r)), base)); dome.material_override = Shape.shader("rubble", {"soil": 1.0, "turf": _turf(p, up)})
	var side := up.cross(f.fwd); var speed := f.big() * .8
	f.tree_exiting.connect(dome.queue_free)   # 巨体が消えたら、盛り上がりも残さない
	Fx.flow(dome, func(q): dome.position = up * high * (pow(sin(PI * q), .7) - 1) * 1.3, RISE).tween_callback(dome.queue_free)
	var steps := []
	for i in int(RISE): steps.append([1.0 if i else .05, func():   # 盛り上がる間じゅう、土砂が噴き、地が揺れる
		g.shake = maxf(g.shake, 2.2)
		for j in 3: Shape.spray(p, base + up * high * .3 + side.rotated(up, randf() * TAU) * r * randf_range(.2, .8), Color(.4, .36, .32), 50, speed, 3.0, up, 2)])
	Fx.script(dome, steps)
	g.hud.say("大地が山のように盛り上がり、途方もない巨体が立ち上がる", 6)

# 割れて持ち上がる地面。模様が伸び縮みしないよう、頂点は星の座標で持ち、体ごと上げ下げする
static func _sod(to: Transform3D) -> ArrayMesh:
	if _clod.is_empty(): _clod = _clods()
	var arr := _clod.duplicate(); arr[Mesh.ARRAY_VERTEX] = to * (_clod[Mesh.ARRAY_VERTEX] as PackedVector3Array); arr[Mesh.ARRAY_NORMAL] = Transform3D(to.basis.inverse().transposed(), Vector3.ZERO) * (_clod[Mesh.ARRAY_NORMAL] as PackedVector3Array)
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr); return m
# その場所の地面の色。森の床は暗く、高い所は雪 (terrain.gdshader と同じ割合)
static func _turf(p: Planet, up: Vector3) -> Vector3:
	var h := p.height(up); var c: Color = p.body.cols[2 if h > p.amp * .8 or (p.body.map and p.ecotope(up, h) == Planet.Eco.SNOW) else 1]; var v := Vector3(pow(c.r, 1.75), pow(c.g, 1.75), pow(c.b, 1.75)) * .8
	return v * Vector3(.75, .82, .65) if p.body.map and p.ecotope(up, h) == Planet.Eco.FOREST else v
# 半径1、高さ1の、板のように割れて段になった土の山。縁の外は地面の下へ沈む
static func _clods() -> Array:   # 色の赤は、割れ目の深さ
	const N := 80
	var wave := FastNoiseLite.new(); wave.seed = 5; wave.frequency = 1.3
	var slab := FastNoiseLite.new(); slab.seed = 5; slab.noise_type = FastNoiseLite.TYPE_CELLULAR; slab.frequency = 3.6; slab.cellular_return_type = FastNoiseLite.RETURN_CELL_VALUE; slab.fractal_type = FastNoiseLite.FRACTAL_NONE
	var gap: FastNoiseLite = slab.duplicate(); gap.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
	var plane := PlaneMesh.new(); plane.size = Vector2(2.5, 2.5); plane.subdivide_width = N - 2; plane.subdivide_depth = N - 2
	var arr := plane.get_mesh_arrays(); var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]; var nor := PackedVector3Array(); var cuts := PackedColorArray(); nor.resize(v.size()); cuts.resize(v.size())
	for i in v.size():
		var x := v[i].x + wave.get_noise_2d(v[i].z * 4, 7) * .08; var z := v[i].z + wave.get_noise_2d(v[i].x * 4, 3) * .08; var far := x * x + z * z; var on := clampf((1 - far) * 2.5, 0, 1)
		var cut := smoothstep(.22, .02, gap.get_noise_2d(x, z) + 1)
		v[i].y = (1 - far) * (3.0 if far > 1 else 1.0) * (1 + wave.get_noise_2d(x, z) * .5) + (slab.get_noise_2d(x, z) * .13 - cut * .12) * on; cuts[i] = Color(cut * on, 0, 0)
	for i in v.size():
		var a := i % N; var b := floori(i / float(N)); var l := v[i - 1 if a > 0 else i]; var q := v[i + 1 if a < N - 1 else i]; var t := v[i - N if b > 0 else i]; var u := v[i + N if b < N - 1 else i]
		nor[i] = Vector3((l.y - q.y) / (q.x - l.x), 1, (t.y - u.y) / (u.z - t.z)).normalized()
	arr[Mesh.ARRAY_VERTEX] = v; arr[Mesh.ARRAY_NORMAL] = nor; arr[Mesh.ARRAY_COLOR] = cuts; arr[Mesh.ARRAY_TANGENT] = null; arr[Mesh.ARRAY_TEX_UV] = null; return arr

static func guard(p: Planet, i: int) -> String: return WARDS[(p.body.seed + i) % WARDS.size()]   # i 番目の遺構の番人

# 決まった場所に棲む相手 (遺構の番人と、洞窟などの Denizen) は、倒しても AGAIN 秒たてば、また静かにそこにいる。遊んでいる間だけ覚えていて、セーブには残さない
const AGAIN := 600.0
var _back := {}; var _clock := 0.0   # 倒した相手の鍵 -> また現れる時刻 / 数えた秒
# 倒されていて、まだ戻らないか。inside: そこに人がいる。その間は、時がたっても戻らない。目の前に急に現れないように
func fallen(key: String, inside := false) -> bool: return _back.has(key) and (inside or _clock < _back[key])
# 遺構へ近づいた時に止まる物の支度: 番人の体と、蔦の影。ほかは遠くから見えているので、world/ahead.gd が済ませる
const SOON := 2500.0; const DOOR := 65.0   # 支度を頼む近さ / 支度が済まなくても番人を出す近さ。石室の中にいるので、外からはほとんど見えない。鳥は 5 秒ほどで来るので、間に合わないことがある
func _hall(k: String) -> Array:   # 支度の前に星を離れてもよいように、遺構そのものには触れない
	var ivy := func() -> Node3D: var n := MeshInstance3D.new(); n.material_override = Flora.woodland(Color.BLACK); n.mesh = Flora._cards([[Vector3.ZERO, Vector3.RIGHT, Vector3.UP, Vector3.BACK, Color.WHITE]], n.material_override)[0]; return n
	return Prewarm.steps(Ward.new.bind(g, null, g, k, "")) + Prewarm.steps(ivy).filter(func(s): return s[0].ends_with(" 影")) + (Prewarm.steps(Intro.SCENES[Music.GUARD[k]].kit) if Intro.SCENES.has(Music.GUARD[k]) else [])

# 遺構の輪の中心に、番人が像のように眠っている。近づくか打つと目を覚ます
func _wards(p: Planet, me: Vector3, dt: float) -> void:
	var beside := false
	for i in p.ruins.size():
		var n := p.ruins[i]; var key := "%d:%d:%d" % [p.sys_id, p.body.index, i]
		if n.position.distance_to(me) < SOON and not n.has_meta("asked"): n.set_meta("asked", _hall(guard(p, i))); g.prewarm.also(n.get_meta("asked"))
		if n.position.distance_to(me) > 260: continue
		var here := list.any(func(f): return f.ward == key); var off := fallen(key, n.position.distance_to(me) < 60)   # 60: 敷居の外まで
		beside = true; if off and not here: Crypt.tell(n, Vector4.ZERO, Vector3.ZERO, move_toward(Crypt.lines, 1.9, dt * .7))   # 番人のいなくなった石室は、壁の光の筋が静かに明るくともる
		if off or here or n.position.distance_to(me) > DOOR and not g.prewarm.ready(n.get_meta("asked")): continue
		_back.erase(key); var f := Ward.new(g, p, n, guard(p, i), key)
		p.add_child(f); list.append(f); f.tick(p, n.position + n.basis.z, 0)
	if not beside: Crypt.leave()

# --- 出会い --- 閉じた場所の相手に出会ったかどうかは、ここだけで決める。曲 (sound/music.gd)、登場の場面、場所の音は、これを見る
# met は、出会ったコマに一度だけ出る。first: 初めて会ったか、倒した相手が戻ってから初めて会った。相手が目を覚ますより EARLY m 手前で出るので、場面の間に襲われたくなければ、相手を眠らせたまま近づけない
signal met(f: Foe, first: bool)
const EARLY := 6.0
var facing: Foe = null       # いま向き合っている相手。部屋を離れるか、倒すと null
var _known := {}             # もう会った相手の鍵。倒すと忘れる。セーブには残さない
func _face(me: Vector3) -> void:
	if g.mode == Game.Mode.TWEEN: me = g.walker.pos - planet.position   # 瞬間移動と、歩いていない場面の間
	if facing and (not is_instance_valid(facing) or facing not in list or facing.dying >= 0 or g.mode == Game.Mode.FLY or not facing.faces(me)): facing = null
	if facing or not g.on_foot(): return
	for f in list: if f.ward != "" and f.dying < 0 and f.meets(me): facing = f; var first := not _known.has(f.ward); _known[f.ward] = true; met.emit(f, first); return

# 洞窟などに棲む相手 (denizen.gd)。入口か部屋に近づくと、静かな姿でそこにいる。離れれば片づける
const REACH := 260.0; const AFAR := 1500.0   # 現れる近さ / そこの描き方の支度を始める近さ
func _dwell(p: Planet, me: Vector3, dt: float) -> void:
	for i in p.dwellers.size():
		var c: Cave = p.dwellers[i][0]; var key := "cave:%d" % i; var far := minf(me.distance_to(c.mouth), c.into(me) if c.into(me) >= 0 else INF); var here := list.filter(func(f): return f.ward == key)
		if far < AFAR and p.dwellers[i].size() > 2: g.prewarm.also(p.dwellers[i].pop_back().call())
		if far > REACH + 40: for f in here: list.erase(f); f.queue_free()
		if far > REACH or here or fallen(key, c.into(me) >= 0): continue
		_back.erase(key); var f: Denizen = p.dwellers[i][1].call(g, p, c, key); p.add_child(f); list.append(f)

# 時空の歪み: 景色が縦に引き伸ばされて色と光を失い、足もとから細い暗がりが立ちのぼる。敵はその奥から抜け出てくる。出きると、暗がりは上から消え、景色が戻る
static func rift(to: Planet, at: Vector3, up: Vector3, fwd: Vector3, high: float, wide: float) -> void:
	var r := Fx.part(to, Fx._keep("quad", func(): return QuadMesh.new()), "still", Color.WHITE, {"aspect": high / wide * 2, "seed": fposmod(at.x + at.z, TAU), "span": SPAN, "loft": LOFT, "water": Shape.v3((to.body.water * .7).linear_to_srgb())})
	r.basis = Basis(up, fwd.cross(up).normalized(), fwd) * Basis.from_scale(Vector3(high * LOFT, wide * SPAN, 1)); r.position = at + up * high * (LOFT - 1) / 2
	Fx.put(r, "hub", r.transform.affine_inverse() * Vector3.ZERO); Fx.put(r, "sea", to.R + to.sea if to.body.has_sea() else 0.0)
	r.material_override.render_priority = -3   # 半透明の物の中でいちばん先、海(-2)と靄(-1)よりも先に描く。後に描くと、透ける体の敵や技の光を塗りつぶす
	Fx.flow(r, func(q): Fx.put(r, "pull", smoothstep(0, .2, q) - smoothstep(.75, 1, q)); Fx.put(r, "rise", smoothstep(.08, .4, q) - smoothstep(.68, .95, q)), EMERGE + .7).tween_callback(r.queue_free)
	_hush(to, at - up * high * .4, up, wide)

static func _dust() -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES; m.billboard_keep_scale = true
	m.albedo_texture = Fx._keep("puff", Fx._puff); m.albedo_color = Color(.42, .39, .35, 0); m.render_priority = 3; return m

# 裂け目の足もとの土ぼこり。宙に止まったまま現れ、敵が出きるころ、思い出したように流れだす
static func _hush(to: Node3D, at: Vector3, up: Vector3, wide: float) -> void:
	var m := _dust(); var p := CPUParticles3D.new(); var q := QuadMesh.new(); q.material = m; p.mesh = q; p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.amount = 60; p.lifetime = 4; p.preprocess = 2; p.local_coords = true; p.basis = Fx.toward(up); p.position = at
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX; p.emission_box_extents = Vector3(wide * .7, wide * .16, wide * .7)
	p.direction = Vector3(1, .25, 0); p.spread = 25; p.gravity = Vector3.ZERO; p.initial_velocity_min = wide * .05; p.initial_velocity_max = wide * .16; p.scale_amount_min = wide * .012; p.scale_amount_max = wide * .06
	to.add_child(p); p.speed_scale = 0
	Fx.flow(p, func(k): m.albedo_color.a = .34 * smoothstep(0, .1, k) * (1 - smoothstep(.6, 1, k)); p.speed_scale = smoothstep(.36, .55, k), EMERGE * 2.4).tween_callback(p.queue_free)

# 次に現れるものを選び、支度を頼む。もう出番なら、支度の分だけ延ばす。規格外の巨体の居場所を探す間は、ripe が空のまま、次のコマに続ける
func _ripen(p: Planet, up: Vector3) -> void:
	if not _plan:
		var vast := _look > 0 or (randf() < rare and _last != VAST and not list.any(func(f): return f.kind in GREAT))   # 特別に大きいものは、まれに。山の裾まで陸に収まる所があれば
		if vast and not _scout(p, up): return
		ripe = VAST if vast and _site != Vector3.ZERO else Haunts.pick(p, up)
		if ripe == VAST and randf() < turf: ripe = ""; _plan = Peel.Survey.new(p, up)
	if _plan:   # 山の代わりに捲土。なだらかな所がなければ、山のまま。二つ合わせた回数は変わらない
		if not _plan.step(): return
		ripe = Peel.KIND if _plan.land else VAST
		if ripe == VAST: _plan = null   # 残すと、次からも抽選をせずに、ずっと山になる
	if wait < 0: wait = 0; late = p
	_need = steps(ripe) + _loose(p, up)
	if ripe == Peel.KIND: _need += Prewarm.steps(Peel.timber.bind(p)); g.prewarm.also(_need); g.prewarm.hurry(_need)   # 一つが重いので、先にブラウザの裏で組み立てさせる
	else: g.prewarm.want(_need, wait)
# 出してよいか。支度の間に別の土地へ移っていたら、選び直して、その支度が済むまで待つ。待つのは1回だけなので、歩き続けても、技を放ち続けても、いつかは出る
func _come(p: Planet, up: Vector3) -> bool:
	if ripe == "": return false   # まだ探している
	if late != p:
		if ripe == VAST and not _scout(p, up) or ripe == Peel.KIND and not _roam(p, up): return false
		if ripe == Peel.KIND and _plan.land and not _prepared(): return false   # 支度が多く、選んでから出番までには終わらない。終わらないまま出ると、立ち上がる時に、残りをみな組み立てて何秒も止まる
		if _plan.land != null if ripe == Peel.KIND else _site != Vector3.ZERO if ripe == VAST else Haunts.here(p, up, ripe): return true
		ripe = ""; _plan = null; _ripen(p, up); return ripe != "" and g.prewarm.ready(_need)
	return _prepared() and (ripe != VAST or _scout(p, up)) and (ripe != Peel.KIND or _roam(p, up))
# 支度が済んだか。済まなくても、待ちきれなくなったか
func _prepared() -> bool: return g.prewarm.ready(_need) or wait < (-Peel.LATE if ripe == Peel.KIND else -AHEAD)
# 捲土の居場所。待つ間に人が動いていたら、いまの所のまわりで探し直す。済んだら true
func _roam(p: Planet, up: Vector3) -> bool:
	if not _plan or _plan.p != p or _plan._ok and _plan.land.done >= _plan.land.map.size() and not _plan.fits(up): _plan = Peel.Survey.new(p, up)
	return _plan.step()
# up に立つ人から見て、規格外の巨体が、裾まで陸に収まり、街にも遺構にも自然遺産にもかからない向きを _site に探す。なければ ZERO。探し終えたら true
# 高さを調べる数が多いので、1 コマに、1 つの向きの、裾の 1 まわりだけ。細い入り江を見落とさないよう 24 に分けて見る
const WAYS := 16; const RINGS: Array[float] = [1.0, .85, .67, .45]   # 探す向きの数 / 裾の縁と、その内側
const STANDS: Array[float] = [VAST_FAR, 1080.0, 1290.0]; const WET := [24, 12, 6, 0]   # 試す隔たり / 裾まで陸の所がどこにもない時に、まわりごとに 24 のうちいくつまで海でよいか。岸の海に浸かった裾は、水の下へ沈める (foe.gd の _bury)
var _site := Vector3.ZERO; var _afar := VAST_FAR; var _look := 0; var _turn := 0.0   # 見つけた向きと隔たり / 次に見るまわり / 見始める向き
func _scout(p: Planet, up: Vector3) -> bool:
	if _look == 0: _turn = randf() * TAU
	var n := RINGS.size(); var ring := _look % n; var way := floori(_look / float(n)); var lap := floori(way / float(WAYS)); var far := STANDS[lap % STANDS.size()]; var wet: int = WET[ring] if lap >= STANDS.size() else 0; var s := up.cross(Vector3(.3, .7, .64)).normalized().rotated(up, _turn + way * TAU / WAYS)
	var mid := (up + s * far / p.R).normalized(); var out := mid.cross(up).normalized() * SKIRT * RINGS[ring] / p.R
	var dry := p.height(mid) > p.sea + 1 and not hollow(p, mid, SKIRT) and roomy(p, mid) and not p.ruin_near(mid * p.R, 910) and _soaked(p, mid, out, wet) <= wet
	_site = s if dry and ring == n - 1 else Vector3.ZERO; _afar = far
	_look = 0 if _site != Vector3.ZERO else (_look + 1 if dry else (way + 1) * n) % (WAYS * n * STANDS.size() * 2)
	return _look == 0
# ひとまわり 24 のうち、海に入る数。most を超えたら数えるのをやめる。早く見切れるよう、とびとびに見る
static func _soaked(p: Planet, mid: Vector3, out: Vector3, most: int) -> int:
	var n := 0
	for j in 24:
		n += int(p.height((mid + out.rotated(mid, j * 7 * TAU / 24)).normalized()) <= p.sea + 1)
		if n > most: break
	return n
# そこに立つ山の巨体の裾が、街にも遺構にも自然遺産にもかからないか
static func roomy(p: Planet, dir: Vector3) -> bool: return Trench._free(p, dir, SKIRT)
# dir のまわり room m が、渦の中心のくぼ地にかかるか
static func hollow(p: Planet, dir: Vector3, room := 0.0) -> bool: return p.body.map and Whorl.heart().angle_to(dir) * p.R < BASIN + room
static func roaming() -> Array: return KINDS.keys().filter(func(n): return n != VAST and n not in WARDS)

# me(惑星ローカル)のまわり。街の中と遺構のそばには出ない。陸にだけ出る
func tick(p: Planet, me: Vector3, dt: float) -> void:
	if planet != p: clear(); planet = p
	wait -= dt; busy -= dt; rest -= dt; _clock += dt
	for f in list: if f.ward != "" and f.dying >= 0 and not _back.has(f.ward): _back[f.ward] = _clock + AGAIN; _known.erase(f.ward)   # 倒された
	_wards(p, me, dt); _dwell(p, me, dt); _face(me)
	if ripe == "" and wait < AHEAD and g.on_foot() and p.gloom_at(me) == 0: _ripen(p, me.normalized())
	if wait < 0 and list.filter(func(f): return f.ward == "").size() < MAX and g.on_foot() and p.gloom_at(me) == 0 and not p.in_city(me.normalized()) and _come(p, me.normalized()):
		var up := me.normalized()
		wait = randf_range(126, 277)
		var form := ripe; var k := Haunts.kind_of(form); ripe = ""; late = null
		if k == Peel.KIND:
			if _plan.land: _last = k; spawn(p, k, _plan.land.up * _plan.land.base, _plan.land.fwd)
			_plan = null; return
		if KINDS[k][1] in ["lode", "loam"]: wait *= BRIEF
		if k == BOSS and list.any(func(f): return f.kind == BOSS): return
		var god := k == BOSS; var vast := k == VAST; var side := _site if vast else up.cross(Vector3(.3, .7, .64)).normalized().rotated(up, randf() * TAU); var dir := (up + side * (_afar if vast else 390.0 if god else 185.0) / p.R).normalized()   # 巨神だけは地平に立つ。垂れる岩の層は見上げる高さなので、離れて現れる
		if side != Vector3.ZERO and not hollow(p, dir, SKIRT if vast else 0.0) and p.height(dir) > p.sea + 1 and p.solid(dir) < p.height(dir) + 1 and p.danger(dir) == Vector3.ZERO and not p.in_city(dir, 590 if vast else 170 if god else 45) and not p.ruin_near(dir * p.R, 910 if vast else 560 if god else 210):
			_last = k; spawn(p, form, dir * (p.R + p.ground(dir)), -side)
			if k == BOSS: g.shake = maxf(g.shake, 1.5); g.hud.say("地平に、山のような巨神が現れた", 5)
	for f in list.duplicate():
		if f is Denizen:
			f.tick(p, me, dt)
			if f.dying > f.gone: f.queue_free(); list.erase(f)
			continue
		if f.towering() and not f is Cairn: g.shake = maxf(g.shake, pow(absf(sin(f.phase)), 8) * .7 * f.stride * clampf(1 - f.pos.distance_to(me) / (3900.0 if f.rise > 0 else 560.0), 0, 1))   # 一歩ごとに地が揺れる
		var foot: float = f.footing()
		if f.giant() and f.dying < 0 and f.held <= 0 and f.stride > .4 and foot != f.foot and f.pos.distance_to(me) > 2 + f.big() * 2.6:   # 巨体の一歩ごとに土煙
			Shape.spray(p, f.landing(), Haunts.fall(f, Color(.42, .38, .33)), 14, f.big() * 2.2, 1.0, f.pos.normalized())
			g.shake = maxf(g.shake, .35 * clampf(1 - f.pos.distance_to(me) / (20.0 * f.big()), 0, 1))
			g.magic._break(p, Force.new(p, p.cities).targets(f.pos, minf(f.big() * 1.3, 150)).filter(func(t): return t.kind in [Fragile.TREE, Fragile.ROCK] and not p.in_city(t.at.origin.normalized())), false)   # 巨体は、行く手の木や岩を踏み倒して進む。街のものは倒さない
		f.foot = foot
		if f.dying > f.gone or f.pos.distance_to(me) > 330 + f.big() * 20: f.queue_free(); list.erase(f)
		elif f.asleep:
			if f.debut or f.pos.distance_to(me) > Ward.NOTICE and f.hp >= f.row[5]: f.tick(p, f.pos + f.fwd, 0); continue
			f.asleep = false; g.hud.say("遺構の番人が目を覚ました", 4); g.shake = maxf(g.shake, 1.2); Shape.spray(p, f.pos, Color(.4, .36, .32), 50, f.big() * 6, 1.4, f.pos.normalized())
		else:
			f.tick(p, me, dt)
			f.live(g, me, dt)
			if f.ward != "" or f.held > 0 or f.dying >= 0: continue
			if f.fierce(): Assault.tick(g, p, f, me, dt); continue
	g.heavens.dread = lerpf(g.heavens.dread, 1.0 if list.any(func(f): return f.towering() and f.rise <= 0 and f.dying < 0) else 0.0, minf(dt * .7, 1))

# 姿ごとの弱点。その色の技を放ってしばらくの間は 1.5 倍効く
const WEAK := {"titan": Arcana.VOID, "massif": Arcana.MOON, "peel": Arcana.FIRE, "lode": Arcana.THUNDER, "loam": Arcana.JADE, "sentinel": Arcana.JADE, "prism": Arcana.FIRE, "orb": Arcana.THUNDER, "shroud": Arcana.GOLD}

# 山の巨体は、無傷から、一度放った技だけでは倒れず、これだけ残る。少しでも減っていれば、次の一度でふつうに倒れる
const LEFT := .1
# by は何回目に唱えた技か、crush は番人の殻を一度の当たりで砕く重い技か (crush は番人だけが使う)、fell は無傷の山の巨体も一度で倒す技か
func _hit(f: Foe, dmg: float, by := -1, crush := false, fell := false) -> void:
	if f.dying >= 0 or f.debut or g.intro.on: return
	var keen := false; var fresh := f.hurt <= 0   # 弱点に入ったか / 続けざまの当たりではないか
	if g.magic.imbue > 0 and WEAK.get(f.row[1]) == g.magic._tint:
		dmg *= 1.5; keen = true
		if not f.found: f.found = true; g.hud.say("弱点を突いた ・ この力がよく効く", 3)
	if f is Denizen: f.strike(dmg, by); return   # 効いたかどうかは、相手の姿が答える
	if f is Ward:
		if f.strike(dmg, by, crush):   # 殻の段と奥の光は ward.gdshader が受け持つ。ここでは当たりのかけらだけを飛ばし、ほかの敵の弱り方 (_wear) は重ねない
			g.shake = maxf(g.shake, .35); Shape.spray(planet, f.heart(), Ward.CHIP[f.row[1]], 10, f.big() * 5, .6, f.pos.normalized(), 1, Color(f.row[3]))
			if keen and fresh: _keen(f, Ward.CHIP[f.row[1]])
		return
	var up_before := f.down <= 0
	if not up_before: dmg *= 1.5   # 崩れている間は、よく効く
	if f.kind in GREAT and by >= 0 and f.hp >= f.row[5]: f.whole = by
	var least := minf(f.hp, f.row[5] * LEFT) if by >= 0 and by == f.whole and not fell else -INF   # 同じ一度の、遅れて届く当たりでも倒れない
	if f is Peel: f.strike(g, dmg, least); return   # 弱り方も倒れ方も、自分で見せる。砕け散らない
	f.take(dmg); f.hp = maxf(f.hp, least); _wear(f)
	if f.fierce():
		if not f.rage and f.hp > 0 and f.hp < f.row[5] * .4:
			f.rage = true; g.hud.say("巨体が怒り狂った", 3); g.shake = maxf(g.shake, 1.8)
			Shape.spray(planet, f.pos, Color(.4, .36, .32), 50, f.big() * 6, 1.4, f.pos.normalized())
			var lamp := OmniLight3D.new(); lamp.light_color = Color(1, .25, .1); lamp.omni_range = 5; lamp.light_energy = 6; lamp.position.y = f.tall * .6; f.add_child(lamp)   # 赤く燃え立つ (親の大きさぶん広がる)
	elif not f.leaving and f.hp > 0 and f.hp < f.row[5] * .4:
		f.leaving = true; if f.giant(): g.hud.say("巨体は背を向け、離れていく", 3)
	if f.giant() and not f.broke and f.hp > 0 and f.hp < f.row[5] * .7:
		f.broke = true; g.hud.say("外殻を砕いた" if not f is Cairn else "かけらが、こぼれ落ちはじめた", 3); g.shake = maxf(g.shake, 1.2)
		if not f is Cairn: Shape.spray(planet, f.heart(), _chip(f), 40, f.big() * 4, 1.6, f.pos.normalized(), 1, Color(f.row[3]))
	if up_before and f.down > 0 and f.hp > 0:
		g.hud.say("体勢を崩した! 今が好機", 3); g.shake = maxf(g.shake, 1.5); Shape.spray(planet, f.pos, Color(.4, .36, .32), 40, f.big() * 5, 1.2, f.pos.normalized())
	g.shake = maxf(g.shake, .35)
	var chip := _chip(f); Shape.spray(planet, f.heart(), chip, 10, f.big() * 5, .6, f.pos.normalized(), 1, Color(f.row[3]))   # 当たると、光ではなく体のかけらが飛ぶ
	if keen and fresh: _keen(f, chip)
	if f.hp > 0: return
	if f is Cairn: f.dying = 0; g.shake = maxf(g.shake, 1.5); g.hud.say("巨神を討ち取った", 6); return   # 倒れ方は、体のかけらが自分で見せる
	f.dying = 0; if not f is Lode: Fall.make(planet, f, chip)
	var sz := f.big()   # 倒れるときは、光ではなく体が砕けて散る
	Shape.spray(planet, f.heart(), chip, 70, sz * 9, 1.8, f.pos.normalized(), 1, Color(f.row[3])); Shape.spray(planet, f.pos, Color(.4, .36, .32), 40, sz * 6, 1.6, f.pos.normalized())
	g.shake = maxf(g.shake, minf(sz * .5, 3))
	Engine.time_scale = .12; g.get_tree().create_timer(.3 if f.giant() else .1, true, false, true).timeout.connect(func(): Engine.time_scale = 1)   # 仕留めた一瞬、時が止まる
	if f.towering():   # 山の巨体の最期: 岩と土ぼこりが高く舞う
		var up := f.pos.normalized()
		for i in 5: Shape.spray(planet, f.pos + up * i * sz * .55, chip, 60, 90, 3.0, up, 3, Color(f.row[3]))
		Shape.spray(planet, f.pos, Color(.4, .36, .32), 120, 140, 3.5, up, 2)
		g.shake = 3; g.hud.say("山のような巨体が崩れ落ちた", 6)
	g.hud.say("モンスターを討伐", 3)

# 飛び散るかけらの色。体が黒に近い巨体のかけらは、そのままだと空に黒い穴があいたように見えるので、割れたての石の明るさまで上げる
func _chip(f: Foe) -> Color:
	var c := Color(f.row[2])
	if c.v < .45: c.s *= .55; c.v = .5
	c.v = minf(c.v, .7); return c

# 弱り具合を体に出す。残りの体力が減るほど、ひびの光が増し、段が進むたびに殻が一度に剝がれ落ちる (描き方は fur.gdshader の wear)
const STAGES := [1.0, .7, .4, .15, 0.0]   # 段の境。一段目は「外殻が砕ける」、二段目は「怒り狂う」か「離れていく」と同じ
func _wear(f: Foe) -> void:
	var left := clampf(f.hp / f.row[5], 0, 1); var n := STAGES.slice(1, 4).filter(func(k): return left < k).size()
	if not f.skin and not f is Cairn:   # 浮くかけらの体は、こぼれ落ちる数で見せる (cairn.gd)
		var mi: MeshInstance3D = f.find_children("*", "MeshInstance3D", true, false)[0]
		f.skin = mi.get_surface_override_material(0).duplicate(); mi.set_surface_override_material(0, f.skin)
	if f.skin: f.skin.set_shader_parameter("wear", minf(n + inverse_lerp(STAGES[n], STAGES[n + 1], left), 3.99))
	if n > f.worn and not f is Cairn: Shape.spray(planet, f.heart(), _chip(f), 26 + n * 12, f.big() * 6, 1.8, f.pos.normalized(), 2.2, Color(f.row[3]))   # 剝がれた殻
	f.worn = n

# 弱点に入った一撃: 大きなかけらが何倍も飛び散り、傷口から光がほとばしる
func _keen(f: Foe, chip: Color) -> void:
	var r := f.big(); var up := f.pos.normalized(); var at := f.heart() + (g.cam.position - planet.position - f.heart()).normalized() * r * 1.1   # こちらを向いた側の傷口
	if g.magic.nook: Shape.spray(planet, at, chip, 24, r * 5, 1.1, up, 1.2); return   # 閉じた場所の技は、石や氷そのものの動きを見せる。光では隠さない
	Shape.spray(planet, at, chip, 60, r * 9, 1.4, up, 2.0, Color(f.row[3]))
	var k := lerpf(.3, 1, Settings.flash)   # 閃光の強さを下げている人には、光を小さく少なく
	Fx.burst(planet, at, Color(f.row[3]), r * (.9 if f.giant() else .4) * lerpf(.6, 1, Settings.flash), .9); Fx.motes(planet, at, Color(f.row[3]), int((40 if f.giant() else 16) * k), r * 2.4, 1.1, 0, r * .045 * k)

# at から r 以内の敵を打つ。打った数を返す。from は放った人の所。洞窟や石室の中の相手には、そこから見通せる時だけ届く
func hit_near(at: Vector3, r: float, dmg: float, by := -1, crush := false, fell := false, from := Vector3.INF) -> int:
	var hits := list.filter(func(f): return f.dying < 0 and f.within(at, r) and (from == Vector3.INF or f.open_to(from)))
	for f in hits: _hit(f, dmg, by, crush, fell)
	return hits.size()

# 向きの印を出す、起きている敵
func threats(eye: Vector3) -> Array: return list.filter(func(f): return f.dying < 0 and not f.asleep and f.shown(eye))
# 怪物の棲む決まった場所のうち、いま倒されていない所 [入口のまん中, 外への向き]。遺構と、Planet.dwellers に入っている空洞の全部。戻って来ていれば、また入る
func lairs(p: Planet) -> Array:
	var out := []
	for i in p.ruins.size(): if not fallen("%d:%d:%d" % [p.sys_id, p.body.index, i]): out.append([p.ruins[i].transform * Vector3(0, 6, Planet.HALL + 4), p.ruins[i].basis.z])
	for i in p.dwellers.size(): var key := "cave:%d" % i; if not fallen(key): out.append([p.dwellers[i][0].mouth, p.dwellers[i][0].out])
	return out
# 閉じた場所の矢印が指す一体。人 me と同じ場所にいる、いちばん近いもの
func quarry(me: Vector3) -> Foe:
	var best: Foe; var gap := INF
	for f in list:
		var at := f.lead(me) if f.dying < 0 else Vector3.ZERO
		if at != Vector3.ZERO and at.distance_to(me) < gap: gap = at.distance_to(me); best = f
	return best
# 視線の先の敵(少しそれていても狙いが吸いつく)
func ahead(eye: Vector3, look: Vector3, far: float) -> Foe:
	var best: Foe; var ba := .3
	for f in list:
		var to := f.heart() - eye
		if f.dying < 0 and to.length() < far and look.angle_to(to) < ba and f.shown(eye): ba = look.angle_to(to); best = f
	return best

# --- 姿 --- 形は creatures/make.py が彫った骨つきの体。肌は shaders/fur.gdshader、目や紋は光る
const COAT := {"massif": 12, "sentinel": 9, "prism": 7, "orb": 10, "shroud": 13}   # 姿ごと: 石・氷・鋼板・なめらか・山・垂れる岩の層
const ACCENT := {"massif": "e4e8ec", "lode": "6e4228", "prism": "e6f8ff", "orb": "c8ccd4", "shroud": "71675c"}   # 無ければ体色を少し明るく
static func sculpt(k: String) -> Node3D:
	if k == BOSS: return Cairn.sample()   # 巨神の体は、彫った形ではない
	var row: Array = KINDS[k]
	if not _made.has(k):
		if Beasts.SKIN.has(row[1]): _made[k] = [Beasts.skin(k, Color(ACCENT.get(row[1], row[2]))), Themes.mat(Color(row[3]).darkened(.5), .5)]   # 目は、影の奥の鈍い光
		else: _made[k] = [Shape.shader("fur", {"skin": Color(row[2]), "accent": Color(ACCENT[row[1]]) if ACCENT.has(row[1]) else Color(row[2]).lightened(.18), "coat": COAT[row[1]], "seed": float(k.hash() % 97), "vein": Color(row[3]), "size": row[4], "grow": GROW[k]}), Themes.mat(Color(row[3]), 3.5)]
		if k == VAST: _made[k][0].shader = Shape.variant("fur", "VAST")   # 霞を弱めて掛ける
	var n: Node3D = load("res://creatures/%s.glb" % row[1]).instantiate()
	var mi: MeshInstance3D = n.find_children("*", "MeshInstance3D", true, false)[0]
	for i in mi.mesh.get_surface_count(): mi.set_surface_override_material(i, _made[k][i])
	return n

# k (種類か、土地の姿の名) が現れる時に初めて使う描き方の支度 (Prewarm)。種類や姿を足しても、KINDS と FORMS だけから決まる。体の外の物は、山嶽が割って出る土の山、ほかの敵が出てくる歪みと土ぼこり、大地の二種の土くれと泥
static func steps(k: String) -> Array:
	if k == Peel.KIND: return Prewarm.steps(Peel.sample)
	var kind := Haunts.kind_of(k); var body := Prewarm.steps(func(): var f := Beasts.body(kind, Vector3.UP, Vector3.FORWARD); Haunts.dress(f, k); return f)
	if k == VAST: return Prewarm.steps(func(): var n := MeshInstance3D.new(); n.mesh = _sod(Transform3D()); n.material_override = Shape.shader("rubble", {"soil": 1.0}); return n) + body
	if Beasts.SKIN.has(KINDS[kind][1]): body = Prewarm.steps(Clods.sample.bind(KINDS[kind][1] == "loam")) + body
	if KINDS[kind][1] == "lode": return body   # 地中から跳び出すので、歪みは無い
	return [["歪み", func(to: Node3D):
		Fx.part(to, Fx._keep("quad", func(): return QuadMesh.new()), "still", Color.WHITE); to.add_child(Prewarm.grain(QuadMesh.new(), _dust()))]] + body
# 巨体に倒される木と岩は、地面に立つ時と描き方が違う。どの敵も倒すので、近くの一本ずつの、丸ごと飛ぶ形と、折れて根もとの残る形も支度する
static func _loose(p: Planet, up: Vector3) -> Array:
	var near := p.things_near(up * (p.R + p.ground(up)), 600); var out: Array[Mesh] = []; var seen := {}; var name := "木と岩"
	for t in near:
		var m := t.mesh(); if t.kind not in [Fragile.TREE, Fragile.ROCK] or seen.has(m): continue
		var key := Prewarm.form(m); seen[m] = true   # 描き方か頂点の並びの違う物を、一本ずつ
		for k in m.get_surface_count(): var skin := m.surface_get_material(k) as ShaderMaterial; if skin: key += " %x" % skin.shader.code.hash()
		if not seen.has(key): seen[key] = true; out.append(m); name += " " + key; p.stumps.prepare(m, t.kind == Fragile.ROCK)   # 折れた形は、裏で作っておく
	if out.is_empty(): return []
	return [[name, func(to: Node3D): for m in out: var n := MeshInstance3D.new(); n.mesh = m; to.add_child(n)],
		[name + " 折れた形", func(to: Node3D):   # 倒れる時と同じ、束ねて描く置き場で
			for m in out:
				var cut := p.stumps.form(m); if cut: for part: Mesh in [cut.low, cut.top]: var h := Heap.new(part, Stumps.LYING); h.put(h.take(AABB()), Transform3D()); to.add_child(h)]]
# 始まりの画面で、よく出る種類から順に
static func first() -> Array: return (roaming() + GREAT).map(func(k): return steps.bind(k))
