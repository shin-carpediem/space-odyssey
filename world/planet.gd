class_name Planet extends Node3D
signal rang(what: String, at: Vector3, force: float, pitch: float)   # 星の上の物が鳴った (星の座標)。main.gd が技の音の鳴らし手へつなぐ
# キューブ球の四分木LOD地形。高さは height() が唯一の正で、当たり判定も同じ関数を使う。
const RES := 24
const W := RES + 3
const MAX_PENDING := 20
const RUSH := 60             # 隠して移る間に、一コマで地形を載せてよい長さ (ms)
const HEAP := 20             # その時に、一コマで載せてよい枚数。先に作ってある分を 100 枚いちどに載せると、描く側が受け取るのを 0.6 秒待たされる
static var haste := false   # 画面を隠して移っている間か (core/travel.gd)。一コマが少し長くても、早くそろえる
const AXES := [Vector3.RIGHT, Vector3.LEFT, Vector3.UP, Vector3.DOWN, Vector3.BACK, Vector3.FORWARD]
static var indices := PackedInt32Array()
static var detail_tex: ImageTexture; static var detail_img: Image   # 同じむらを、名のある山の裾の色 (wonders.gd) も読む

var body: Body
var R: float
var amp: float
var sea: float
var landable: bool
var max_depth := 0
var sys_id := 0
var chunks := {}        # Vector4i(face, depth, x, y) -> Dictionary
var pending := {}       # key -> task id
var done := []
var mutex := Mutex.new()
var shown := {}
var next_shown := {}
var frame := 0
var n_cont := FastNoiseLite.new()
var n_mtn := FastNoiseLite.new()
var n_det := FastNoiseLite.new()
var n_crater := FastNoiseLite.new()
var n_rift := FastNoiseLite.new()   # 水晶の星の、割れ目からの隔たり
var mat: ShaderMaterial
var atmo_mat: ShaderMaterial
var glaciers: PackedVector3Array = []   # 氷河の場所。吹雪が、まわりに出る (heavens.gd)
var wonders: Array[Node3D] = []   # 地球の自然遺産 (wonders.gd)。ほかの星では、野に立つ異物 (marvels.gd)
var rocks: Footing           # 自然遺産と異物の上の、立つ面 (footing.gd)
var pools: Array[Falls.Site] = []   # 地球の滝 (falls.gd)
var ruins: Array[Node3D] = []   # 古代遺構。それぞれの中に番人が眠る
var spared: Array[Transform3D] = []   # あけておく所。前に野の扉が立っていた。いまは何もないが、まわりの地面、柱、家の並びがこれをよけて決まるので、場所と順番は変えない (変えると、前のセーブの傷跡が別の物に移る)
var tree_mesh: Mesh
var tree_forms := []         # 地球の木: [近景の形たち, 遠景の形たち]。ほかの星は空
var rock_mesh: Mesh
var ledge_mesh: Mesh         # 水晶の星の、稜線に突き出る割れた棚
var rock_forms := []         # 水晶の星の、壊せる結晶の群れ: [近景の形たち, 遠景の形たち]
var rock_far: Mesh           # 遠くの岩(粗い版)
var grass_mesh: Mesh
var tree_far: Mesh           # 遠くの木(板の少ない版)
var flower_mesh: Mesh
var flower_mesh2: Mesh       # 色違いの花。半分ずつ咲く
static var earth_mask := PackedByteArray()   # 地球の気候: 寒さと、湿り気の足し引き (world/whorl.py が作る)
static var earth_trod := PackedByteArray(); static var earth_way := PackedByteArray()   # trodden と strewn、lane の表
static var earth_high := PackedFloat32Array()   # 地球の地面の高さ (同じく)
static var ridge_at := PackedInt32Array()   # 地球の山を水が削った深さ (world/ridges.py が作る): 札の表と、札ごとの深さ
static var ridge := PackedFloat32Array()
var air := 0.0               # 空の厚さのもと (m)。ふつうは半径。地球だけは、半径を 2500 m に縮めた時に、空と雲の高さを元のまま残した
var carved := false          # 街・遺構・自然遺産・あけておく所は、谷を刻む前の地形で決める。置き終えたら刻む
const STANDING := ["東京", "ニューヨーク", "カイロ", "パリ", "リオデジャネイロ", "シドニー"]   # 地球の街。場所は world/whorl.gd。番号は建物の並びと記録の鍵なので、消したり並べ替えたりしない
var cities: Array[City] = []
var lots: Array[City] = []      # 街の敷地の計画の全部。先頭から cities.size() 個だけに街が建つ (Themes.TOWNS。地球は STANDING)。残りは建てないが、遺構・岩・あけておく所の並びと番号は、ずれないよう全部の敷地で決める
var _city_c := PackedVector3Array()   # 街の中心と、敷地のならしが届く距離 (割合の二乗)。高さを調べるたびに全部の街を見るので、速く飛ばすため
var _city_near := 0.0
var scars: Scars
var reborn: Rebirth          # 壊れた木と岩が戻っている途中なら、その流れ
# 戻す技に物をつなぐ、ただ一つの入口。func(at, reach, k) -> bool を足しておくと、at から reach 以内を割合 k まで戻すよう頼まれる (星の座標)。
# 唱えた瞬間に k = 0 で一度: 戻す物があれば true を返し、記録はここで消す (途中のセーブを、戻り終わった扱いにするため)。true を返したら、そのあと毎コマ k が増え、
# 最後は必ず k = 1 で終わる (遠くへ離れても、星を離れても)。場所ごとの遅れは Rebirth.wave で付けられる
var healers: Array[Callable] = []
class Crater:
	var dir: Vector3; var r: float; var depth := 0.0   # depth はいまの深さ。from から goal へ、少しずつ移る
	var from := 0.0; var goal := 0.0; var t := 1.0; var sec := SINK   # sec は行き先に届くまでの秒。t が負の間は、まだ動かない
	func away(d: Vector3) -> float: return dir.distance_to(d)   # 向き d が、芯からどれだけ離れているか (星の半径を 1 として)。長い溝 (trench.gd) は、線からの隔たりを返す
	func far(d: Vector3, big: float) -> float: return d.distance_to(dir) * big / r   # 芯からの隔たりが、半径の何倍か
	func core(_d: Vector3) -> Vector3: return dir   # 向き d に、いちばん近い芯
	func lift(d: Vector3, big: float) -> float: return rim(far(d, big))   # 向き d での上げ下げ。big は星の半径
	func rim(q: float) -> float: return depth * (.24 * exp(-pow((q - 1.08) / .22, 2)) - maxf(0, 1 - q * q)) if q < 1.7 else 0.0   # q は、芯からの隔たりが半径の何倍か
	var kept: Array[Isle] = []   # この穴が及ばなかった所。守られていた街と、自然遺産の足もと
	func bank(d: Vector3) -> float: return kept.reduce(func(k: float, c: Isle): return k * c.bank(d, r), 1.0) if kept else 1.0
	func burns(d: Vector3) -> bool: return goal > 0 and not kept.any(func(c): return c.covers(d))
	func aim(to: float, over := SINK, wait := 0.0) -> void: if to != goal: from = depth; goal = to; sec = over; t = -wait / over
var craters: Array[Crater] = []   # 記録 (scars.craters) にあるものと、消えて埋まりかけているもの
var gem: Gem                 # 水晶の星の、見上げる大きさの柱と峰
var plants: Array[ShaderMaterial] = []   # 草木と岩の材質。地面と一緒に上げ下げする
var _told := Vector3.INF      # 草木に伝えてある、星の中心
var stumps: Stumps         # 折れた木の根もとと、割れた岩
var grand: Wounds           # 自然遺産のような大きな物の、欠けた所。降りられない星では null
var falling := []            # 落ちてくる隕石や、放たれた技: [その向き, 逃げるべき半径, 守られている街 (なくてもよい)]

func sphere(radius: float, m: Material, seg := 128) -> MeshInstance3D:
	var s := SphereMesh.new()
	s.radius = radius; s.height = radius * 2; s.radial_segments = seg; s.rings = seg / 2
	var mi := MeshInstance3D.new()
	mi.mesh = s; mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi

func setup(b: Body, sys: int, wounds := Scars.new()) -> void:
	body = b; R = b.R; sys_id = sys; scars = wounds
	position = body.pos; air = 4000.0 if body.map else R
	landable = body.landable()
	sea = body.sea
	amp = body.amp
	_noise(n_cont, 1.3 / R, 4, body.seed)
	_noise(n_mtn, 5.0 / R, 5, body.seed + 1)
	n_mtn.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	_noise(n_det, .02, 3, body.seed + 2)
	n_crater.noise_type = FastNoiseLite.TYPE_CELLULAR
	n_crater.seed = body.seed; n_crater.frequency = 7.0 / R
	n_crater.fractal_type = FastNoiseLite.FRACTAL_NONE
	n_crater.cellular_return_type = FastNoiseLite.RETURN_DISTANCE
	if body.gem: n_crater.cellular_return_type = FastNoiseLite.RETURN_CELL_VALUE; n_crater.frequency = 1 / 150.0; n_rift = n_crater.duplicate(); n_rift.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
	max_depth = int(ceil(log(R * 1.57 / 36.0) / log(2.0)))
	if indices.is_empty():
		for j in W - 1:
			for i in W - 1:
				var a := j * W + i
				indices.append_array([a, a + W, a + 1, a + 1, a + W, a + W + 1])
		var tn := FastNoiseLite.new()
		tn.frequency = .02; tn.fractal_octaves = 5
		var img := tn.get_seamless_image(512, 512)
		img.generate_mipmaps()
		detail_tex = ImageTexture.create_from_image(img); detail_img = img
	if body.map and earth_mask.is_empty():
		earth_mask = FileAccess.get_file_as_bytes("res://world/earth.bin"); var all := earth_mask.slice(194400).decompress_dynamic(-1, FileAccess.COMPRESSION_DEFLATE); var many := HIGH_W * HIGH_W / 2; earth_high = _floats(all.slice(0, many * 2), HIGH_W); earth_trod = all.slice(many * 2, many * 4); earth_way = all.slice(many * 4); earth_mask.resize(194400)
		var raw := FileAccess.get_file_as_bytes("res://world/ridges.bin")
		if not raw.is_empty():
			raw = raw.decompress_dynamic(-1, FileAccess.COMPRESSION_DEFLATE); ridge_at = raw.slice(0, 51200).to_int32_array(); raw = raw.slice(51200)
			ridge = _floats(raw, RIDGE_W * RIDGE_W)
	if landable: _plan_cities(); _spare_towns(); _read_craters()   # 避ける街が決まってから読む
	for c in craters: c.depth = c.goal; c.t = 1.0
	mat = Shape.shader("terrain", {"c_low": Shape.v3(body.cols[0]), "c_mid": Shape.v3(body.cols[1]), "c_high": Shape.v3(body.cols[2]), "c_rock": Shape.v3(body.cols[3]),
		"R": R, "dent_R": R, "dent_sea": Body.NO_SEA if body.gem else sea, "amp": amp, "sea": sea, "dunes": 1.0 if body.type == "desert" else 0.0, "tex": detail_tex, "ground": load("res://world/ground.png")})
	if body.map:
		var two := PackedByteArray(); two.resize(129600); for i in 64800: two[i * 2] = earth_mask[i]; two[i * 2 + 1] = earth_mask[129600 + i]
		mat.set_shader_parameter("chill", ImageTexture.create_from_image(Image.create_from_data(360, 180, false, Image.FORMAT_RG8, two))); mat.set_shader_parameter("trod", ImageTexture.create_from_image(Image.create_from_data(HIGH_W, HIGH_W / 2, false, Image.FORMAT_RG8, earth_trod))); var h := Whorl.heart(); mat.set_shader_parameter("heart", Vector4(h.x, h.y, h.z, Whorl.RIM[0]))
	if Themes.LOOK.has(body.theme): mat.shader = Shape.variant("terrain", "ELSE"); mat.set_shader_parameter("style", Themes.LOOK[body.theme])
	if body.gem: Gem.dye(mat)
	if not cities.is_empty():
		var th: Dictionary = Themes.INFO[body.theme]
		mat.set_shader_parameter("earth", 1.0 if body.map else 0.0)
		mat.set_shader_parameter("city_n", cities.size())
		mat.set_shader_parameter("city_c", PackedVector3Array(cities.map(func(c): return c.center)))
		mat.set_shader_parameter("city_t", PackedVector3Array(cities.map(func(c): return c.east)))
		mat.set_shader_parameter("city_r", PackedFloat32Array(cities.map(func(c): return c.skirt))); mat.set_shader_parameter("city_w", PackedFloat32Array(cities.map(func(c): return c.wide)))
		mat.set_shader_parameter("city_k", PackedFloat32Array(cities.map(func(c): return fmod(c.radius * .618 + c.no * .381, 1.0))))
		mat.set_shader_parameter("city_m", PackedFloat32Array(cities.map(func(c): return float(c.tile))))
		mat.set_shader_parameter("city_s", PackedFloat32Array(cities.map(func(c): return c.map.get("span", 680.0))))
		if body.map: mat.set_shader_parameter("fringe", load("res://world/fringe.png"))
		mat.set_shader_parameter("streets", load("res://world/streets.png" if body.map else "res://world/wide.png")); mat.set_shader_parameter("tile_px", 256.0 if body.map else 512.0)
		mat.set_shader_parameter("road", Shape.v3(th.road))
		mat.set_shader_parameter("road_line", Shape.v3(th.get("line", Color.BLACK)))
		mat.set_shader_parameter("road_glow", th.glow)
		mat.set_shader_parameter("lanes", 1.0 if body.theme in ["earth", "cyber", "future"] else 0.0)
	if body.has_sea() and not body.gem:   # 水晶の星の海は、地形そのもの (Gem.land)
		sphere(R + sea, Shape.shader("water", {"col": Shape.v3(body.water)}), 256).material_override.render_priority = -2   # 透ける物の中で、先に描く
	if body.clouds > 0:
		var cl := sphere(R + (456.0 if body.map else amp * 1.9), Shape.shader("clouds", {"cover": body.clouds, "seed": float(body.seed % 50), "sea": R + sea if body.has_sea() and not body.gem else 0.0, "tint": Shape.v3(body.atmo.lerp(Color.WHITE, .75))}), 96)
		cl.material_override.render_priority = 1  # 海(同じ中心の半透明)より後に描く
	if body.atmo != Color.BLACK:
		_atmosphere()
	_tell_wrecks()
	if landable: _make_props(); _tell_craters()
	if body.map:   # 遺構は、地球の三か所
		for i in 3: _make_ruin(Whorl.spot("遺構%d" % (i + 1)), "遺構%d" % (i + 1))
	if body.theme == "earth":
		Wonders.build(self); rocks = Footing.new(wonders, R)
		for n in wonders: if Wonders.kind_of(n) == "氷河": glaciers.append(n.position)
		_spare_feet()
	if landable: _spare_spots()
	carved = body.map and not ridge_at.is_empty()
	if body.theme == "earth":
		_free_spots()
		for q: Array in wonders.map(func(n): return [n.position, n.get_meta("r")]) + spared.map(func(t): return [t.origin, 12]): var d: Vector3 = q[0].normalized(); var r: float = q[1] + 8; if lots.any(func(c): return c.distance(d) < c.radius + 240 + r): _held.append(Vector4(d.x, d.y, d.z, r))
		Falls.settle(self)
	if not body.map:
		_wild = true
		spared.assign(spared.map(_settle_spot))
		if landable and body.theme != "earth":   # 街の建たない敷地が元の野山に戻り、あけておく所も決まってから。先に置くと、ならした仮の地面に合わせてしまう
			Marvels.build(self); _spare_feet()
			if not wonders.is_empty(): rocks = Footing.new(wonders, R)
	if body.gem and landable: gem = Gem.new(self)
	if landable:   # みな据え終わってから
		_crags = Footing.afield(rocks, R); for m: Mesh in rock_forms[0] if rock_forms else [rock_mesh]: _crags.learn(m)   # 面は、星を作る時に読む
		grand = Wounds.new(self); add_child(grand); stumps = Stumps.new(); stumps.adopt = adopt; add_child(stumps)
	for f in 6:
		var k := Vector4i(f, 0, 0, 0)
		_install(k, _build(k)); chunks[k].mi.visible = not landable

func _noise(n: FastNoiseLite, freq: float, oct: int, s: int) -> void:
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = freq; n.fractal_octaves = oct; n.seed = s

func _atmosphere() -> void:
	atmo_mat = Shape.shader("atmosphere", {"col": Shape.v3(body.atmo)})
	atmo_mat.render_priority = 2
	sphere(R + air * .08, atmo_mat)

# --- 地形 ---
func height(dir: Vector3) -> float:
	var h := natural_height(dir); return h + dip(dir, craters, h)

# クレーターによる上げ下げ。bare は、わかっているなら、えぐれる前の高さ (natural_height。重いので、縁の盛り上がりに入った時だけ調べる)
func dip(dir: Vector3, some := craters, bare := NAN) -> float:
	var h := 0.0
	for c in some:
		var by := c.lift(dir, R)
		if by == 0: continue
		if by > 0 and body.has_sea() and not body.gem:
			if is_nan(bare): bare = natural_height(dir)
			by *= smoothstep(sea, sea + SHORE, bare)
		h += by * c.bank(dir)
	return h
const SHORE := 20.0   # 穴の縁は、海の中では盛り上がらない。海は海のまま残る。岸からこの高さまでに、だんだん元どおりになる (dent.gdshaderinc の dented と同じ)

# 魔法で変わる前の高さ
func natural_height(dir: Vector3) -> float:
	if not body.map: return _open_height(dir)
	var raw := _raw_height(dir); return _graded(dir, _city_c.size(), false, raw) - cut(dir, raw)

# 水が山を削った深さ。頂と平野と街では 0。升のあいだは、角の立たない重み (二次のBスプライン) でならす
const RIDGE_W := 18   # 札の一辺 (16 と、両脇の重なり)
# raw、gone: わかっているなら、街をならす前の高さと、_untrod の値。どちらも重い
func cut(dir: Vector3, raw := NAN, gone := NAN) -> float:
	if not carved: return 0.0 if body.map else _plain_height(dir) - _open_height(dir)
	var g := _gully(dir) + (_untrod(dir, raw) if is_nan(gone) else gone); if pools: g += Falls.dug(self, dir, g)
	for q in pits: if dir.dot(q.dir) >= q.near: g += q.deep(dir, R + _graded(dir, _city_c.size(), false, raw) - g)
	return g
# 滝を据える前に下がっている分: 谷と、街の建たない敷地や街のすそが、元の野山へ戻る分
func worn(dir: Vector3) -> float: return _gully(dir) + _untrod(dir)
var _held: Array[Vector4] = []   # 跡地のそばの自然遺産と、あけておく所: [向き, 半径]。ならした地面に据えてあるので、足もとは戻さず、離れるにつれて野山へつなぐ
func _untrod(dir: Vector3, raw := NAN) -> float:
	for i in _city_c.size():
		if dir.distance_squared_to(_city_c[i]) >= _city_near or i < cities.size() and dir.distance_to(_city_c[i]) * R < lots[i].brink(dir): continue   # 街の立つ台は平らなまま
		var k := 1.0
		for q in _held: k = minf(k, smoothstep(q.w, q.w + 60, dir.distance_to(Vector3(q.x, q.y, q.z)) * R))
		if k <= 0: return 0.0
		if is_nan(raw): raw = _raw_height(dir)
		return (_graded(dir, _city_c.size(), false, raw) - _graded(dir, cities.size(), true, raw)) * k
	return 0.0
func _gully(dir: Vector3) -> float:
	var u := (atan2(-dir.z, dir.x) / TAU + .5) * 2560 - .5; var v := (.5 - asin(clampf(dir.y, -1, 1)) / PI) * 1280 - .5
	var i := roundi(u); var j := clampi(roundi(v), 0, 1279)
	var o := ridge_at[(j >> 4) * 160 + (posmod(i, 2560) >> 4)]
	if o < 0: return 0.0
	o += (j & 15) * RIDGE_W + (i & 15)
	var x := u - i; var y := v - j
	var a := .5 * (.5 - x) * (.5 - x); var b := .75 - x * x; var c := .5 * (.5 + x) * (.5 + x)
	return (ridge[o] * a + ridge[o + 1] * b + ridge[o + 2] * c) * .5 * (.5 - y) * (.5 - y) + (ridge[o + 18] * a + ridge[o + 19] * b + ridge[o + 20] * c) * (.75 - y * y) + (ridge[o + 36] * a + ridge[o + 37] * b + ridge[o + 38] * c) * .5 * (.5 + y) * (.5 + y)

# 地球のほかの星の地面。あけておく所が決まったら、街の建たない敷地は、ならさずに元の野山へ戻る
var _wild := false
func _open_height(dir: Vector3) -> float:
	if not _wild: return _plain_height(dir)
	return Gem.land(self, dir) if body.gem else _graded(dir, cities.size())

const STREW := 40   # 転がる岩を試す数
const ROCK_WIDE := 3.6   # 大きさ 1 の岩の幅 (Flora.rock)
# 立っている尾根の幅: 両側とも 3m 下がるまでの差し渡しの、いちばん狭い向き。片側でも下がらない向きは尾根ではない (広いとみなす)
func ridge_width(dir: Vector3, h: float) -> float:
	var side := dir.cross(Vector3(.31, .8, .52)).normalized(); var narrow := 1e9
	for q in 4:
		var wide := 0.0
		for e: Vector3 in [side.rotated(dir, q * PI / 4), -side.rotated(dir, q * PI / 4)]:
			var last := 0.0; var was := 0.0; var reach := 1e9
			for r: float in [2, 4, 6, 8, 11, 14, 18, 23, 29, 35]:
				var drop := h - natural_height((dir + e * r / R).normalized())
				if drop >= 3: reach = lerpf(last, r, (3 - was) / (drop - was)); break
				last = r; was = drop
			wide += reach
			if wide >= narrow: break
		narrow = minf(narrow, wide)
	return narrow

# 谷を刻む前の高さ。木や岩の並びは常にこれで決める(番号がずれると記録と合わなくなる)
func _plain_height(dir: Vector3) -> float: return _graded(dir, _city_c.size())
# ragged: 台の縁 (City.brink) から外のすそを、所によって広くも狭くもする。どの向きも同じ幅だと、海辺の街が丸い島になる
func _graded(dir: Vector3, n: int, ragged := false, raw := NAN) -> float:
	var h := _raw_height(dir) if is_nan(raw) else raw
	for i in n:  # 都市の敷地は平らにならす
		if dir.distance_squared_to(_city_c[i]) > _city_near: continue
		var c := lots[i]
		var q: float = dir.distance_squared_to(c.center) * R * R
		var far: float = c.radius + 180
		if q < far * far:
			var flat: float = c.radius + 10
			if ragged: flat = c.brink(dir); far = flat + 170 * clampf(.55 + n_det.get_noise_3dv(dir * R * .3) * 1.7, .45, 1)
			h = lerpf(c.h, h, smoothstep(flat, far, sqrt(q)))
	return h

func _raw_height(dir: Vector3) -> float:
	var p := dir * R
	if body.map:
		var h := _high(dir); return h + n_det.get_noise_3dv(p) * lerpf(1.0, 3.0, smoothstep(6, 14, absf(h)))   # 岸と、低い陸の橋では、むらを小さく
	var c := n_cont.get_noise_3dv(p) + .06
	var h := c * 1.1 + maxf(0, c + .1) * maxf(0, n_mtn.get_noise_3dv(p) + .25) * 1.3
	if body.type == "barren":
		var q := n_crater.get_noise_3dv(p) + 1.0   # 中心で0
		h = h * .6 + .16 * smoothstep(.1, .38, q) - .1 * smoothstep(.38, .6, q)
		var q2 := n_crater.get_noise_3dv(p * 6.0 + Vector3.ONE * 31) + 1.0   # 小さなクレーターが一面に散る
		h += .03 * smoothstep(.1, .4, q2) - .022 * smoothstep(.4, .62, q2)
	return h * amp + n_det.get_noise_3dv(p) * 4.0

static func latlon(lat: float, lon: float) -> Vector3:
	var a := deg_to_rad(lat); var o := deg_to_rad(lon)
	return Vector3(cos(a) * cos(o), sin(a), -cos(a) * sin(o))

# 地球の地面の高さ。升のあいだは、角の立たない重みでならす (_gully と同じ)
const HIGH_W := 1280
static func _floats(half: PackedByteArray, wide: int) -> PackedFloat32Array: var im := Image.create_from_data(wide, half.size() / (2 * wide), false, Image.FORMAT_RH, half); im.convert(Image.FORMAT_RF); return im.get_data().to_float32_array()
static func _high(dir: Vector3) -> float:
	var u := (atan2(-dir.z, dir.x) / TAU + .5) * HIGH_W - .5; var v := (.5 - asin(clampf(dir.y, -1, 1)) / PI) * HIGH_W / 2 - .5; var i := roundi(u); var j := roundi(v); var x := u - i; var y := v - j; var out := 0.0
	var l := posmod(i - 1, HIGH_W); var m := posmod(i, HIGH_W); var n := posmod(i + 1, HIGH_W); var a := .5 * (.5 - x) * (.5 - x); var b := .75 - x * x; var c := .5 * (.5 + x) * (.5 + x)
	for k in 3: var o := clampi(j + k - 1, 0, HIGH_W / 2 - 1) * HIGH_W; out += (earth_high[o + l] * a + earth_high[o + m] * b + earth_high[o + n] * c) * (.75 - y * y if k == 1 else .5 * (.5 + y * (k - 1)) * (.5 + y * (k - 1)))
	return out
func chill(dir: Vector3) -> float: return _chart(dir, 0) if body.map else 0.0   # 地球の寒さ。.8 から雪が残り、1 で雪原。気候は緯度ではなく、渦に沿った表 (Whorl.CLIMATE) で決まる
func damp(dir: Vector3) -> float: return _chart(dir, 64800) * 2.008 - 1.008 if body.map else 0.0   # 行く先に向けて、足もとの草木と土を変える湿り気の足し引き
func lie(dir: Vector3) -> float: return _chart(dir, 129600) * 2.008 - 1.008 if body.map else 0.0   # まわりより高い尾根で正、谷で負。くぼ地の縁では 1 で、草木のない岩
static func trodden(dir: Vector3) -> float: return _spread(earth_trod, dir, 2) / 255.0   # 巨体に踏み固められた黒い地面。くぼ地と足跡の中で 1。草木の生えた古い跡では .4
static func lane(dir: Vector3) -> float: return _spread(earth_way, dir) / 6.0   # 道筋までの隔たり (m、40 まで)。尾根の頂の、先を見せる所では 0
static func strewn(dir: Vector3) -> float: return _spread(earth_trod, dir, 2, 1) / 255.0   # 岩と枯れ木の転がる多さ (0〜.5)。.5 より上は、跡にたまった水
static func _spread(img: PackedByteArray, dir: Vector3, many := 1, which := 0) -> float:
	var u := (atan2(-dir.z, dir.x) / TAU + .5) * HIGH_W - .5; var v := clampf((.5 - asin(clampf(dir.y, -1, 1)) / PI) * HIGH_W / 2 - .5, 0, HIGH_W / 2 - 2); var x := floori(u); var y := int(v); var a := posmod(x, HIGH_W) * many; var b := posmod(x + 1, HIGH_W) * many; var o := y * HIGH_W * many + which; var down := o + HIGH_W * many
	return lerpf(lerpf(img[o + a], img[o + b], u - x), lerpf(img[down + a], img[down + b], u - x), v - y)
func _chart(dir: Vector3, from: int) -> float:
	var u := fposmod(rad_to_deg(atan2(-dir.z, dir.x)) + 179.5, 360.0)
	var v := clampf(89.5 - rad_to_deg(asin(clampf(dir.y, -1, 1))), 0, 179)
	var x := int(u); var y := int(v)
	var x1 := posmod(x + 1, 360); var o := from + y * 360; var o1 := from + mini(y + 1, 179) * 360
	return lerpf(lerpf(earth_mask[o + x], earth_mask[o + x1], u - x), lerpf(earth_mask[o1 + x], earth_mask[o1 + x1], u - x), v - y) / 255.0

# --- エコトープ ---
# その場所の高さ・寒さ・湿り気で決まる、いちばん小さな生態の区分。草木も岩も生き物も、区分ごとの規則で住み分ける。
# 水 / 浜 / 湿地 / 草原 / 林縁 (森と草原の境。低木と花が多い) / 森 / 乾いた地 / 高山 (森林限界の上) / 雪
enum Eco {WATER, SHORE, WETLAND, GRASS, EDGE, FOREST, DRY, ALPINE, SNOW}
# 区分ごとの草木の規則: [木の残る割合, 木の背丈, 草, 花, 岩]
const ECO_FLORA := {Eco.WATER: [0, 1, 0, 0, .3], Eco.SHORE: [0, 1, .3, 0, .7], Eco.WETLAND: [.25, .6, 1, 1, .2], Eco.GRASS: [.04, 1.1, 1, .7, .4], Eco.EDGE: [.45, .5, 1, 1, .4],
	Eco.FOREST: [1, 1, .6, .25, .5], Eco.DRY: [.03, .7, .25, 0, 1], Eco.ALPINE: [.06, .45, .7, .2, 1], Eco.SNOW: [0, 1, 0, 0, .6]}
const ECO_COL := {"tree": 0, "grass": 2, "flower": 3, "rock": 4}
func lowness(h: float) -> float: return 1 - (h - sea) / maxf(amp * .55 - sea, 1)   # 海辺で1、森林限界で0。低い土地ほど水が集まって湿る
func moisture(dir: Vector3, low: float) -> float: return n_det.get_noise_3dv(dir * R * .25) + .25 * low - .12 + damp(dir) - .22 * lie(dir) - (.35 if body.type in ["desert", "barren"] else 0.0)
func ecotope(dir: Vector3, h := NAN) -> Eco:
	if is_nan(h): h = natural_height(dir) - Falls.raised(self, dir)
	if h < sea: return Eco.WATER
	if h < sea + (9 if body.map else 6): return Eco.SHORE
	var top := amp * .55   # 森林限界
	var cold := chill(dir) + .04 * n_det.get_noise_3dv(dir * R * .1) if body.map else h / top * .66   # 地球では、土地の高さではなく、その場所の寒さで決まる
	if cold > (.8 if body.map else .858): return Eco.SNOW
	if cold > .66 or body.map and lie(dir) > .42: return Eco.ALPINE   # 尾根は、岩が出て木のまばらな、低い草の地
	var low := lowness(h); var wet := moisture(dir, low)
	if wet > .28 and low > .8: return Eco.WETLAND
	if wet > 0: return Eco.FOREST
	if wet > -.08: return Eco.EDGE
	return Eco.DRY if wet < -.4 else Eco.GRASS

# --- 都市 ---
func _plan_cities() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = body.seed + 77
	var earth: bool = body.map
	var plan: Array[City] = []
	for i in (STANDING.size() if earth else 16):
		var dir := Vector3.UP; var found := earth
		if earth:
			dir = Whorl.spot(STANDING[i])
		else:
			for tries in 300:
				dir = Vector3(rng.randfn(), rng.randfn() * .7, rng.randfn()).normalized()
				var h := _raw_height(dir)
				# 4つに1つ以外は昼側に置く(惑星は自転しない)
				if h > sea + 6 and h < amp * .4 and (i % 4 == 3 or dir.dot(-body.pos.normalized()) > .25) and plan.all(func(o): return o.distance(dir) > 950):
					found = true; break
		if not found and i >= 4: continue   # 小さな星には、入るだけ
		var sz := RandomNumberGenerator.new(); sz.seed = body.seed + 177 + i   # 街の広さは大小さまざま。最初の街だけは決まった広さ
		var no := plan.size(); var stands: bool = no in Themes.TOWNS.get(body.theme, []); var c: City = (Town if stands else City).new(dir, maxf(_raw_height(dir), maxf(sea, -amp) + 7), R, 250.0 if i == 0 else sz.randf_range(110, 320), 0.0 if earth else sz.randf() * TAU)
		if earth: c.map = City.streets()[STANDING[i]]; c.title = STANDING[i]   # 地球の街は、その街の実在の道
		elif stands: c.map = Town.maps()["%s#%d" % [body.theme, no]]; c.wide = c.map.radius; c.skirt = c.wide; c.land = self; c.title = Themes.city_name(body.theme, no, sys_id)   # ほかの星の街は、world/wide.py の広い街
		c.tile = c.map.get("tile", -1)
		if c.map.has("full"): c._full = Marshalls.base64_to_raw(c.map.full); c.fringe = Marshalls.base64_to_raw(c.map.get("cover", ""))
		if c.map.has("guard"): c.wide = c.map.guard; c.skirt = c.map.skirt; c._brink = PackedFloat32Array(c.map.brink); c.land = self
		c.no = no; add_child(c); plan.append(c)
	var built := func(c: City) -> bool: return earth or c.no in Themes.TOWNS.get(body.theme, [])
	cities = plan.filter(built); lots = cities + plan.filter(func(c): return not built.call(c))
	for c in lots: _city_c.append(c.center); _city_near = maxf(_city_near, pow((c.radius + 181) / R, 2))

# 街の敷地、またはその縁から margin 以内か
func in_city(dir: Vector3, margin := 15.0) -> bool:
	for c in cities:
		if c.distance(dir) < c.wide + margin: return true
	return false
# 広い街の、道と家のある所か。街の外れでは、あいだに野の草木が残る
func built(dir: Vector3) -> bool:
	for c in cities:
		if c.distance(dir) < c.skirt + 15 and c.taken(dir): return true
	return false
# dir に立つ人から、街 c が見渡せるか: 乾いた平らな地面で、縁までのあいだに、街を隠す高まりがない
func overlooks(dir: Vector3, c: City) -> bool:
	var h := height(dir); var foot := dir * (R + h); var to := c.center - dir
	if h < sea + 1 or in_crater(dir): return false
	for s in [Vector3.UP, Vector3.RIGHT]: for k in [-8, 8]: if absf(height((foot + dir.cross(s).normalized() * k).normalized()) - h) > 2.5: return false
	for i in range(1, 12):
		var way := (dir + to * i / 12.0).normalized()
		if c.covers(way): break
		if height(way) > lerpf(h + 1.7, c.h + 12, i / 12.0): return false
	return true
# 街の建たない敷地も含めて、敷地の計画に入っているか。遺構・岩・あけておく所を選ぶとき用
func in_lot(dir: Vector3, margin := 15.0) -> bool: return lots.any(func(c: City): return c.distance(dir) < c.radius + margin)

var _city_style := {}
func _style() -> Dictionary:
	if _city_style.is_empty():
		_city_style = City.meshes(body.theme)
		if body.tree >= 0 and body.type == "terra": _city_style["tree"] = Flora.tree(body)
	return _city_style

func build_cities() -> void:
	if cities.is_empty(): return
	var style := _style()
	for i in cities.size():
		_build_city(style, i)
		if cities[i] is Town: cities[i].raise(Vector2.ZERO, true)

func _build_city(style: Dictionary, i: int) -> void:
	var c := cities[i]
	if c.begun: return
	c.begun = true; c.build(style, c.no, body.seed, "%s:%d:%d:%d" % ["b" if body.map else "w", sys_id, body.index, c.no])   # 広い街は建物の並びがまったく違うので、鍵の頭を変える。前の記録の b: の建物には当たらない
	for f in c.things:
		if scars.has(f.id): f.draw(false); c.set_broken(f, true)
	_seat_rubble()
	for n in c._rubble.values(): _ride(n)

func update_cities(cam: Vector3, t: float) -> void:
	if cities.is_empty() or cam.length() > R * 5: return
	for i in cities.size():   # 近づいた街から建てる
		if not cities[i].begun and cam.distance_to(cities[i].origin()) < 9000: _build_city(_style(), i)
	var zs := zones()
	for c in cities: c.animate(cam, t, ground, dip, zs)

# あけておく所: 星じゅうの陸に散らばる
const SPARED := 48
const NEAR := 90.0   # ここより遠い木と岩は粗い版
# 描き分ける距離は箱の中心から測られるので、近景と遠景に同じ箱を持たせる。形ごとの箱では中心がずれ、どちらも描かない所や、両方描く所ができる
static func same_box(at: Array, near: Mesh, far: Mesh) -> AABB:
	var one := near.get_aabb().merge(far.get_aabb()); return at.map(func(t): return t * one).reduce(func(a, b): return a.merge(b))
func _spare_spots() -> void:
	for i in SPARED * 8:   # 海・急斜面・街は飛ばす
		if spared.size() >= SPARED: break
		var dir := _scattered(i * 131 % (SPARED * 8))   # 飛び飛びに選んで、星じゅうへ散らす
		if natural_height(dir) < sea + 8 or normal_at(dir).dot(dir) < .95 or in_lot(dir, 60) or body.map and wonders.any(func(n): return n.position.distance_to(dir * R) < n.get_meta("r") + 60): continue
		spared.append(_spot(dir))
	if spared.size() & 1: spared.pop_back()
func _scattered(j: int) -> Vector3: var y := 1.0 - (j + .5) * 2.0 / (SPARED * 8); var a := j * 2.399963 + body.seed % 7; return Vector3(cos(a) * sqrt(1 - y * y), y, sin(a) * sqrt(1 - y * y))
func _spot(dir: Vector3) -> Transform3D: var x := dir.cross(Vector3.UP if absf(dir.y) < .9 else Vector3.RIGHT).normalized(); return Transform3D(Basis(x, dir, x.cross(dir)), dir * (R + natural_height(dir)))

# 地球のほかの星のあけておく所を、決まったあとの地面に据える。番号は変えない。急な斜面や水ぎわになった所だけ、渦を巻いて近くの平らな所へずらす
func _settle_spot(at: Transform3D) -> Transform3D:
	var from := at.origin.normalized(); var t := from.cross(Vector3(.3, .8, .5)).normalized(); var dir := from
	for i in 1500:
		dir = (from + t.rotated(from, i * 2.4) * sqrt(i) * 6 / R).normalized() if i else from
		if i == 0 and natural_height(dir) >= sea + 8 and normal_at(dir).dot(dir) > .9: break   # 今の場所に立てるなら、動かさない
		if natural_height(dir) >= sea + 8.5 and normal_at(dir).dot(dir) > .94 and not cities.any(func(c): return c.distance(dir) < c.radius + 60) and not ruin_near(dir * (R + natural_height(dir)), HALL + 25): break
	return _spot(dir)

# 自然遺産の岩や、押し返す所に重なる所だけを、中心から外へまっすぐ出す。番号は変えない (選び直すと、後の所がみなずれる)
func _free_spots() -> void:
	for k in spared.size():
		var o := spared[k].origin
		for n in wonders:
			if o.distance_to(n.position) > n.get_meta("r"): continue
			var rock: TriangleMesh = n.mesh.generate_triangle_mesh(); var up: Vector3 = n.basis.y; var out: Vector3 = (o - n.position).slide(up).normalized()
			if not _in_rock(o, n, rock): break
			for i in 72:   # 出した先に置けなければ、まわりを五度ずつ、左右交互に探す
				var dir: Vector3 = (n.position + out.rotated(up, deg_to_rad(5) * (i + 1 >> 1) * (1 if i & 1 else -1)) * (n.get_meta("r") + 15)).normalized(); var at := dir * (R + natural_height(dir))
				if natural_height(dir) < sea + 8 or normal_at(dir).dot(dir) < .95 or in_lot(dir, 60) or _gully(dir) + Falls.dug(self, dir, _gully(dir)) > 0 or _in_rock(at, n, rock) or wonders.any(func(q): return q != n and q.position.distance_to(at) < q.get_meta("r") + 15): continue
				spared[k] = _spot(dir); break
			break
func _in_rock(at: Vector3, n: Node3D, rock: TriangleMesh) -> bool:   # そことまわりが、押し返す所か、岩の下か、滝つぼとその土手にあるか
	return pools.any(func(q): return q.node == n and Falls.dug(self, at.normalized()) != 0) or range(9).any(func(q):
		var l: Vector3 = n.basis.inverse() * (at - n.position) + (Vector3(cos(q * TAU / 8), 0, sin(q * TAU / 8)) * 6 if q else Vector3.ZERO); var hit := rock.intersect_ray(Vector3(l.x, 1000, l.z), Vector3.DOWN)
		return Vector2(l.x, l.z).length() < n.get_meta("wall") + 1 or not hit.is_empty() and hit.position.y > l.y - 1)

func person_near(pos: Vector3) -> Person:
	for c in cities:
		var p := c.person_near(pos)
		if p: return p
	return null

# 建物や岩から押し戻す。欠けた所へは入れる。pos は惑星ローカル
func push_out(pos: Vector3, margin: float) -> Vector3:
	var to := _shove(pos, margin); return to if to == pos or grand == null else grand.slip(pos, to, margin)
func _shove(pos: Vector3, margin: float) -> Vector3:
	for c in cities:
		var q := c.push_out(pos, margin)
		if q != pos: return q
	if gem: var q := gem.push_out(pos, margin); if q != pos: return q
	var h := _in_hall(pos)   # 石室の壁。入口だけ通れる
	if not h.is_empty() and h[1].y < HALL_H + 4 and h[1].y > -6 and h[2] > HALL - margin and h[2] < HALL + 4 + margin and not (h[1].z > 0 and absf(h[1].x) < GATE - margin):
		var l: Vector3 = h[1]; var to: float = (HALL - margin if h[2] < HALL + 2 else HALL + 4 + margin) / h[2]
		return h[0].position + h[0].basis * Vector3(l.x * to, l.y, l.z * to)
	return pos

# 地面か水面か、自然遺産の面。foot は足の高さ (星の中心から) で、枝の下にいるなら下の地面を答える。省くと、いちばん上
func ground(dir: Vector3, foot := INF) -> float: return maxf(solid(dir, foot), water(dir))
func solid(dir: Vector3, foot := INF) -> float: return maxf(height(dir), rocks.under(dir, foot) - R) if rocks else height(dir)   # 水を除いた、地面か自然遺産の面
func open_ground(dir: Vector3) -> float: return maxf(height(dir), water(dir))   # 自然遺産を除いた、地面か水面

# その場所の水面の高さ。海か、滝つぼか、滝の上の川
func water(dir: Vector3) -> float: var top := _brook(dir); return top if top > sea else _still(dir)   # 落ち口は滝つぼの真上まで来るので、川を先に見る
func _brook(dir: Vector3) -> float: return Falls.brook(self, dir) if pools else -INF
func _still(dir: Vector3) -> float:   # 海か滝つぼ
	if pools: var q := Falls.pool_at(self, dir); if not q.is_empty() and q[0] < 5: return q[1]
	return Body.NO_SEA if body.gem else sea   # 固まった海は、地面と同じ
# 水に入った時、足が沈む深さ。海と滝つぼでは腿まで、滝の上の川では膝下まで
func sink(dir: Vector3) -> float: return .4 if _brook(dir) > sea else .7

# 人が立てる高さ。水には sink だけ浸かる。foot は ground と同じ
func wade(dir: Vector3, foot := INF) -> float: var low := footing(dir)[0]; return maxf(low, rocks.under(dir, foot) - R) if rocks else low
# 自然遺産を除いた、[人が立てる高さ, 水面の高さ]。重い式は一度ずつだけ計算する
func footing(dir: Vector3) -> Array[float]:
	var g := height(dir); var top := _brook(dir); var w := top if top > sea else _still(dir); var low := maxf(g, w - (.4 if top > sea else .7)); var h := _in_hall(dir * (R + g))   # 石室の中と基壇の上では、石の床に立つ
	if not h.is_empty(): low = lerpf(low, maxf(g, h[0].position.length() - R + 1.5), smoothstep(HALL + 16, HALL + 10.5, h[2]))   # 基壇の段は、なだらかに上る
	return [low, w]

# 水の下か。pos は惑星ローカル
func sunk(pos: Vector3) -> bool: return pos.length() < R + water(pos.normalized())

# 宙に張り出した足場 (水晶の星の棚) の上にいるなら、その高さ。星の中心から測る。なければ 0
func perch(pos: Vector3) -> float: return gem.perch(pos) if gem else 0.0

# カメラなどが地面に潜らないよう、地表から margin 以上に持ち上げる。eye を渡すと、そこから見て岩の向こうにあるとき手前へ寄せる。どちらも world 座標
func lift_above(pos: Vector3, margin: float, eye := Vector3.INF) -> Vector3:
	if eye.is_finite(): pos = position + crags(eye - position).sight(eye - position, pos - position, margin)
	var dir := (pos - position).normalized()
	var r := R + open_ground(dir) + margin
	return position + dir * r if pos.distance_to(position) < r else pos

func normal_at(dir: Vector3, plain := false) -> Vector3:   # plain: 谷を刻む前の地面の向き
	var at := func(d: Vector3) -> Vector3: return d * (R + (_plain_height(d) if plain else natural_height(d)))
	var t := dir.cross(Vector3.UP if absf(dir.y) < .9 else Vector3.RIGHT).normalized()
	var b := dir.cross(t)
	var e := 2.0 / R
	var p0: Vector3 = at.call(dir)
	var d1 := (dir + t * e).normalized()
	var d2 := (dir + b * e).normalized()
	var p1: Vector3 = at.call(d1); var p2: Vector3 = at.call(d2)
	var n := (p1 - p0).cross(p2 - p0).normalized()
	return n if n.dot(dir) > 0 else -n

static func face_dir(face: int, a: float, b: float) -> Vector3:
	var n: Vector3 = AXES[face]
	var u := Vector3(n.y, n.z, n.x)
	return (n + u * tan(a * PI / 4) + n.cross(u) * tan(b * PI / 4)).normalized()

func _build(k: Vector4i) -> Dictionary:
	var step := 2.0 / (1 << k.y)
	var a0 := -1.0 + k.z * step
	var b0 := -1.0 + k.w * step
	var pts := PackedVector3Array(); pts.resize(W * W)
	var cuts := PackedFloat32Array(); cuts.resize(W * W); var back := cuts.duplicate()   # back: cuts のうち、街の敷地が野山へ戻った分
	for j in W:
		for i in W:
			var dir := face_dir(k.x, a0 + (i - 1) * step / RES, b0 + (j - 1) * step / RES)
			if body.map: var raw := _raw_height(dir); back[j * W + i] = _untrod(dir, raw); cuts[j * W + i] = cut(dir, raw, back[j * W + i]); pts[j * W + i] = dir * (R + _graded(dir, _city_c.size(), false, raw) - cuts[j * W + i])
			else: pts[j * W + i] = dir * (R + _open_height(dir))   # natural_height(dir) と同じ値。えぐれた分は、描くときに足す (dent.gdshaderinc)
	var verts := PackedVector3Array(); verts.resize(W * W)
	var norms := PackedVector3Array(); norms.resize(W * W)
	var tint := PackedColorArray(); tint.resize(W * W)   # 地面の色をエコトープに合わせるための、湿り気と低さと、谷の深さ (terrain.gdshader が読む)
	var skirt := 1.0 - step * .03
	for j in W:
		for i in W:
			# 外周は端の頂点を下げたスカート(LOD境界の隙間隠し)
			var ci := clampi(i, 1, W - 2)
			var cj := clampi(j, 1, W - 2)
			var c := cj * W + ci
			verts[j * W + i] = pts[c] if ci == i and cj == j else pts[c] * skirt
			norms[j * W + i] = (pts[c + 1] - pts[c - 1]).cross(pts[c + W] - pts[c - W]).normalized()
			var low := lowness(pts[c].length() - R)
			tint[j * W + i] = Color(clampf(lerpf(moisture(pts[c].normalized(), low), .04, Falls.lush(self, pts[c])) * .5 + .5, 0, 1), clampf(low, 0, 1), clampf(-cuts[c] / amp, 0, .85), 1 - clampf((cuts[c] - back[c]) / 40, 0, 1))
	if body.gem: for i in W * W: tint[i] = Color(Gem.glowing(self, verts[i].normalized()), 0, 0)
	var out := {"center": pts[(W * W) / 2], "size": R * 1.57 / (1 << k.y), "v": verts, "n": norms, "c": tint}
	if k.y == max_depth - 2 or k.y == max_depth:
		_scatter(k, a0, b0, step, out)
	return out

func _scatter(k: Vector4i, a0: float, b0: float, step: float, out: Dictionary) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([body.seed, k])
	var fine := k.y == max_depth
	var kinds := ["grass", "flower"] if fine else ["tree", "rock"]
	var mid := face_dir(k.x, a0 + step / 2, b0 + step / 2); var vacant := (lots if body.map else lots.slice(cities.size())).any(func(c: City): return c.distance(mid) < c.radius + step * R)
	for kind: String in kinds:
		var list := []
		var n: int = {"grass": 700 if body.gem else 340, "flower": 16, "tree": 60, "rock": 60 if body.gem else 20}[kind]
		if (kind == "tree" and body.tree < 0) or (kind in ["grass", "flower"] and not body.type in ["terra", "exotic"]):
			n = 0
		if n > 0 and kind == "tree" and body.type == "desert":
			n = 8
		var fixed: bool = kind in ["tree", "rock"]   # 壊せるものの並びは、谷を刻む前の地面と、敷地の計画の全部で決める。番号がずれると記録と合わなくなる
		var first := rng
		var full := n * (2 if vacant and fixed else 1)   # 二巡目は、敷地の中の野を埋める分 (街の建たない敷地と、街の外れ)。並びの後ろに足す
		for i in full + (STREW if kind == "rock" and body.map else 0):   # その後ろに、くぼ地の手前の道の脇と、縁の崩れた跡に転がる岩
			var loose := i >= full
			if i == n or i == full: rng = RandomNumberGenerator.new(); rng.seed = hash([body.seed, k, kind, "vacant" if not loose else "loose"])
			var dir := face_dir(k.x, a0 + rng.randf() * step, b0 + rng.randf() * step)
			var yaw := rng.randf() * TAU
			var s := rng.randf_range(.6, 1.5)
			if kind == "tree":   # 低木と、森の主のような大木を混ぜる
				var t := (s - .6) / .9
				if t < .3: s = lerpf(.22, .45, t / .3)
				elif t > .9: s = lerpf(1.6, 2.4, (t - .9) / .1)
			if kind == "rock" and s > 1.38: s *= 3.2   # ときどき大岩
			if loose:
				var many := strewn(dir); if many > .5 or rng.randf() >= many: continue
				s = lerpf(.9, 3.4, pow(rng.randf(), 2))
			var gone := built(dir)
			if gone and (not fixed or i >= n) or fixed and in_lot(dir) == (i < n or loose):
				continue
			var h := _plain_height(dir) if fixed else natural_height(dir)
			var rule: Array = ECO_FLORA[ecotope(dir, h if fixed or pools.is_empty() else h + Falls.dredged(self, dir) - Falls.raised(self, dir))]   # その場所の区分の規則で、生えるか・どれだけ育つかが決まる。滝つぼの岸では、掘り下げる前の高さで決める
			if body.gem and not fixed and n_det.get_noise_3dv(dir * R * 1.7) < (.02 if kind == "grass" else -.1) + .12 * rng.randf(): continue   # 足もとの細かな結晶は、寄り集まって床を覆う
			if h < sea + 2.5 or not loose and rng.randf() >= (float(rule[ECO_COL[kind]]) if fixed or not body.gem else 1.0):
				continue
			if kind == "tree": s *= float(rule[1])
			var nor := normal_at(dir, fixed)
			if nor.dot(dir) < .86:
				continue
			if body.map:
				var ridge := lie(dir)
				if not fixed: if trodden(dir) > .5 or rng.randf() < (ridge - .75) * 4: continue
				if kind == "grass": s *= 1 - .35 * ridge   # 谷の草は深く、尾根の草は低い
				if fixed: gone = gone or not loose and trodden(dir) > .5 or lane(dir) < (5 + 1.5 * s if kind == "tree" else 3 + ROCK_WIDE * s) or kind == "tree" and ridge > .85
			if not fixed and h < water(dir) + .15: continue   # 滝つぼの中から草を生やさない
			var sink := .15
			if fixed and cut(dir) != 0:   # 刻まれた地面に据え直す。切り立った所の木は小さく、斜面の低い側が浮かない深さまで埋める
				h -= cut(dir); nor = normal_at(dir); gone = gone or kind == "tree" and h < sea + .6   # 川になった所の木は消す
				if kind == "tree": s *= lerpf(.35, 1.0, smoothstep(.68, .84, nor.dot(dir))); sink += .4 * s * sqrt(1 - pow(minf(nor.dot(dir), 1), 2)) / nor.dot(dir)
			if kind == "rock" and s > 2 and carved:   # 大岩は、立つ尾根の幅の半分までの大きさにして、深めに腰を据える。広い所では元のまま
				var fit := ridge_width(dir, h) / (2 * ROCK_WIDE)
				if fit < s: s = fit; sink += .3 * s
			var up := nor if kind != "tree" else dir
			if kind == "rock" and body.map: var push := dir - Whorl.heart(); up = (up + push.slide(dir).normalized() * .8 * smoothstep(1350, 1050, push.length() * R)).normalized()   # くぼ地の縁の岩は、中から押しのけられて外へ傾く
			var x := up.cross(Vector3(.31, .8, .52)).normalized()
			var b := Basis(x, up, x.cross(up)) * Basis(Vector3.UP, yaw)
			var form := Vector3.ONE if kind != "tree" else Vector3(1 + .28 * sin(s * 91.7), 1 + .3 * sin(s * 57.3), 1 + .28 * sin(s * 91.7))   # 木は一本ずつ、背丈と枝張りが違う
			list.append(Transform3D(b.scaled_local(form * s if not gone else Vector3.ONE * 1e-4), dir * (R + h - sink)))   # 街になった所の木と岩は、並びの番号だけ残して消す
		out[kind] = list; rng = first
	if body.gem and k.y == max_depth - 2: out["ledge"] = Gem.ledges(self, k, a0, b0, step)
	out["wild"] = Flora.wild(self, k, a0, b0, step, out.get("tree", []))   # 地球の森の下草と倒木 (飾りだけ)

func _install(k: Vector4i, r: Dictionary) -> void:
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = r.v
	arr[Mesh.ARRAY_NORMAL] = r.n
	arr[Mesh.ARRAY_COLOR] = r.c
	arr[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh; mi.material_override = mat; mi.visible = false
	if k.y < max_depth - 3:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	var c := {"mi": mi, "base": r.center, "center": r.center, "size": r.size, "seen": frame, "props": null, "things": []}
	if r.has("rock") or r.has("grass"):
		var root := Node3D.new()
		root.visible = false
		if r.has("flower"): var half: int = r.flower.size() / 2; r["flower2"] = r.flower.slice(half); r.flower = r.flower.slice(0, half)
		Flora.plant(self, root, body.leaf, Flora.clear_of(self, r.wild, r.center, r.size, k))
		if r.has("tree") and not tree_forms.is_empty(): Flora.plant_trees(self, root, r.tree, k, c.things)
		if r.has("rock") and not rock_forms.is_empty(): Flora.plant_trees(self, root, r.rock, k, c.things, "rock", rock_forms)
		if r.has("ledge"): gem.shelve(self, k, r.ledge, ledge_mesh, root); if grand: grand.shelved(k)
		if ruin_near(r.center, HALL + 15 + r.size): for kind in ["grass", "flower", "flower2"]: if r.has(kind): r[kind] = r[kind].filter(func(x): return not _paved(x.origin))   # 石の床から草花を生やさない
		if rocks and rocks.near(r.center, r.size): for kind in ["grass", "flower", "flower2"]: if r.has(kind): r[kind] = r[kind].filter(func(x): return not sunken(x.origin))
		for kind in ["tree", "rock", "grass", "flower", "flower2"]:
			if r.has(kind) and not r[kind].is_empty() and not (kind == "tree" and not tree_forms.is_empty() or kind == "rock" and not rock_forms.is_empty()):
				var mm := MultiMesh.new()
				mm.transform_format = MultiMesh.TRANSFORM_3D
				mm.mesh = {"tree": tree_mesh, "rock": rock_mesh, "grass": grass_mesh, "flower": flower_mesh, "flower2": flower_mesh2}[kind]
				var arid: bool = kind == "grass" and body.map   # 乾いた地と寒い所では草が枯れ色になる。色の r を 1 から引いた分が乾き
				mm.use_colors = arid
				mm.instance_count = r[kind].size()
				for i in r[kind].size():
					mm.set_instance_transform(i, r[kind][i])
					if arid: var d: Vector3 = r[kind][i].origin.normalized(); mm.set_instance_color(i, Color(1 - maxf(smoothstep(-.35, -.7, damp(d)) * (1 - Falls.lush(self, r[kind][i].origin)), smoothstep(.5, .72, chill(d))), 1, 1))   # 乾いた地と、寒い所の草は枯れ色
				var slots := [mm]
				var mmi := MultiMeshInstance3D.new()
				mmi.multimesh = mm
				if kind in ["grass", "flower", "flower2"]:
					mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					mmi.visibility_range_end = 170.0 if kind == "grass" else 80.0   # 小さな草花は、遠くでは描かない(花は形が細かいので、より近くだけ)
				var far: Mesh = {"tree": tree_far, "rock": rock_far}.get(kind)
				if far:   # 遠くの木と岩は粗い版に替える
					mmi.visibility_range_end = NEAR; mm.custom_aabb = same_box(r[kind], mm.mesh, far)
					var fm := MultiMesh.new(); fm.transform_format = MultiMesh.TRANSFORM_3D; fm.mesh = far; fm.instance_count = r[kind].size(); fm.custom_aabb = mm.custom_aabb   # duplicate() は、画面の無いテストでは並びを写せず、エラーになる
					for i in r[kind].size(): fm.set_instance_transform(i, r[kind][i])
					var fi := MultiMeshInstance3D.new()
					fi.multimesh = fm; fi.visibility_range_begin = NEAR
					fi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					root.add_child(fi); slots.append(fm)
				if kind == "grass" and not body.gem: mmi.set_meta("tufts", r[kind])   # 穴や溝が動き終わったら、置き直す (_press)
				root.add_child(mmi)
				if kind in ["tree", "rock"]:
					for i in r[kind].size():
						_add_thing(c.things, kind, k, i, r[kind][i], slots, i)
		add_child(root)
		c.props = root
	chunks[k] = c; var big: Array = c.things.filter(func(f): return f.kind == Fragile.ROCK and f.mesh().get_aabb().end.y * f.at.basis.x.length() - .15 > KNEE); if big: _stony[k] = big
	if craters.is_empty(): _dress(c, false)
	else:
		_follow(c)
		if not still() and _over(c, _moving, 1.7): _under.append(k)

# 壊せる木や岩を一つ載せる。i はその地形の中の通し番号 (記録に残る)、slot は描く側の番号
func _add_thing(things: Array, kind: String, k: Vector4i, i: int, at: Transform3D, slots: Array, slot: int) -> void:
	if at.basis.x.length_squared() < 1e-6: return
	var f := Fragile.new(Fragile.TREE if kind == "tree" else Fragile.ROCK, "%s:%d:%d:%d:%d:%d:%d" % [kind, sys_id, body.index, k.x, k.z, k.w, i], at, slots, slot); f.land = self
	if ruin_near(at.origin, HALL + 20): f.draw(false); return   # 石室の中と基壇の上の木や岩は、はじめから無い。壊す・戻すの対象にも入れない (入れると、技のたびに中へ現れる)
	things.append(f)
	stumps.want(f.mesh(), kind == "rock")
	if not stands(f): f.draw(false); root(f)

# 立っていて見えるか。壊れたもの、えぐれた跡・自然遺産の中のものは描かない
func stands(f: Fragile) -> bool:
	if scars.has(f.id) or reborn and reborn.held.has(f.id): return false
	return f.land == null or not _cleared(f)
func _cleared(f: Fragile) -> bool: return in_crater(f.at.origin) or wonders.any(func(n): return n.position.distance_to(f.at.origin) < n.get_meta("r")) or sunken(f.at.origin)
# 折れた根もと、割れた岩を見せるか決め直す。街の物には無い。えぐれた跡には残らない。戻る途中は、戻りきるまでそのまま (Rebirth がまた呼ぶ)
func root(f: Fragile) -> void: if f.land and not (reborn and reborn.held.has(f.id)): stumps.show_at(f, scars.has(f.id) and not _cleared(f))

# 自然遺産と異物に、pos のまわり r m の野の岩を足した、立つ面と壁。人と鳥とカメラが、いるコマごとに尋ねる。岩は、割れていれば割れた形で、消えていれば当たらない
const NIGH := 40.0           # 近くとみなす広さ。鳥の一コマの動きより広く
const KNEE := .5             # 地面からこれより高い岩に当たる
var _crags: Footing; var _crag_at := Vector3.INF; var _crag_r := 0.0; var _crag_t := 0
var _crag := {}              # 岩の id -> Footing.Rock
var _stony := {}             # 当たる岩のある地形の升 -> そこの岩
func crags(pos: Vector3, r := NIGH) -> Footing:
	if r <= _crag_r and pos.distance_to(_crag_at) < _crag_r - NIGH + 5 and Engine.get_process_frames() - _crag_t < 6: return _crags
	_crag_at = pos; _crag_r = r; _crag_t = Engine.get_process_frames(); var now := {}; var near: Array[Footing.Rock] = []
	for k: Vector4i in _stony:
		var c: Dictionary = chunks[k]
		if c.center.distance_to(pos) > c.size + r: continue
		for f: Fragile in _stony[k]:
			var at := f.xf
			if at.origin.distance_to(pos) > r + ROCK_WIDE * at.basis.x.length(): continue
			var m := f.mesh() if f.shown and not (reborn and reborn.held.has(f.id)) else stumps.left(f); var q: Footing.Rock = _crag.get(f.id)
			if m == null: continue
			if q == null or q.node.mesh != m or q.at != at: var fresh := _crags.stone(m, at); q = fresh if fresh else q   # 割れた形を読み終えるまでは、前の形のまま
			if q: now[f.id] = q; near.append(q)
	_crag = now; _crags.field = near; return _crags
# 鳥が降りる高さ。野の岩も数える。foot は ground と同じ
func deck(dir: Vector3, foot: float) -> float: return maxf(open_ground(dir), crags(dir * foot).under(dir, foot) - R)

func sunken(pos: Vector3) -> bool: return rocks != null and rocks.close(pos) and rocks.under(pos.normalized(), INF if body.map else pos.length()) > pos.length() + .3   # 自然遺産の岩か、異物に埋もれているか。宙に浮く異物の下は、埋もれていない

# t は魔法で止まるゲーム内の時計
func update_lod(cam: Vector3, t: float) -> void:
	if not landable:
		return
	update_cities(cam, t)
	if rocks: rocks.tick(cam)
	if not body.map: Marvels.look(self, cam)
	if pools: Falls.prepare(self, cam)
	if wonders: Flock.prepare(self)
	if _told != position:   # 原点が動いたら、草木に星の中心を伝え直す
		_told = position
		for m in plants + _calm.values(): if m: m.set_shader_parameter("dent_at", _told)
		_mess = [null]
	if craters or _close: _pick_close(cam)
	_pick_mess(cam)
	frame += 1
	var whole := _patience > 0 and _ground_ready()
	mutex.lock()
	var ready := done.slice(0, done.size() if whole else HEAP if haste else 2)   # 一コマに載せる地形は二枚まで。始まりの場所の地面だけは、画面が出る前にそろえば、いちどに載せる
	done = done.slice(ready.size())
	mutex.unlock()
	if whole: ready.sort_custom(func(a, b): return a[0].y < b[0].y)   # 細かい地面の草は、粗い地面の木を見て植える
	var t0 := Time.get_ticks_msec()
	for i in ready.size():
		if haste and not whole and Time.get_ticks_msec() - t0 > RUSH: mutex.lock(); done = ready.slice(i) + done; mutex.unlock(); ready.resize(i); break
		var r: Array = ready[i]
		if pending[r[0]] >= 0: WorkerThreadPool.wait_for_task_completion(pending[r[0]])
		pending.erase(r[0])
		_install(r[0], r[1])
	if _crew and pending.is_empty():
		for id in _crew: WorkerThreadPool.wait_for_task_completion(id)
		_crew.clear(); _quiet = false
	for n in _trial: n.visible = false; n.transform = Transform3D.IDENTITY
	_trial.clear()
	if _crew and not _quiet:
		var eye := get_viewport().get_camera_3d(); var speck := global_transform.affine_inverse() * eye.global_transform * Transform3D(Basis.from_scale(Vector3.ONE * 1e-5), Vector3(0, 0, -2))
		for q in ready: for n in [chunks[q[0]].mi, chunks[q[0]].props]: if n: n.transform = speck; n.visible = true; _trial.append(n)
	next_shown = {}
	for f in 6:
		_visit(Vector4i(f, 0, 0, 0), cam)
	for n in shown:
		if not next_shown.has(n):
			n.visible = false
	for n in next_shown:
		n.visible = true
	shown = next_shown
	if frame % 60 == 0 and _crew.is_empty():
		for k in chunks.keys():
			var c: Dictionary = chunks[k]
			if k.y > 0 and frame - c.seen > 300: _drop(k)

func _drop(k: Vector4i) -> void:
	var c: Dictionary = chunks[k]
	for n in [c.mi, c.props]:
		if n: shown.erase(n); n.queue_free()
	if gem:
		if grand: grand.unshelved(k)
		gem.unshelve(k)
	chunks.erase(k); _stony.erase(k)

# 始まりの場所の地面を、画面が出る前に作っておく。cam から見える細かさまでの全部を、粗い順に、裏の糸へいちどに頼む。
# ふつうは一段ずつ、裏の糸の一部だけで細かくしていくので、画面が出てから数秒、粗い地面の段差が溝に見え、そのすき間に海がのぞいてしまう。
# 間に合わない遅い機械では、いつものように二枚ずつ、見せずに載せておき、そろったコマで見せる。それまでは粗い地面のままで、途中の段差は見せない。
# 初めて描く物は、描く側の支度に時間がかかる。そろったコマに集まると 1 秒より長く止まるので、載せたコマだけ、目の前で見えない大きさに縮めて描いておく
const PATIENCE := 400   # はじめの一コマで、出来上がりを待つ長さ (ミリ秒)
const CREW := 3   # 使う裏の糸の数。ブラウザには4本しかなく、描く側も同じ糸を使って待つので、1本は空けておく。全部ふさぐと、出来上がるまで画面が出ない
var _patience := 0
var _crew: Array[int] = []   # 先に作っている仕事の番号。空でなければ、まだそろっていない
var _trial: Array[Node3D] = []   # いま、縮めて描いている物
var _ahead: Array[Vector4i] = []   # まだ手を付けていない区画。裏の糸と分け合うので、mutex を通す
var _working := 0        # いま走っている仕事の数。mutex を通す
var _quiet := false      # 先に頼んだ地面が、行くかもしれない所の分か。そろうのを待たずに、いまの所の地面を見せておく
# patience: はじめの一コマで待つ長さ / way: 向く側。あれば、着いた時に見える分だけを作る。残りは、着いてからいつものように細かくなる / quiet: まだ行かない所の分か。戻り値は、もうそろっているか
func prepare_ground(cam: Vector3, patience := PATIENCE, way := Vector3.ZERO, quiet := false) -> bool:
	_quiet = quiet; var todo: Array[Vector4i] = []
	var at: Array[Vector4i] = []; for f in 6: at.append(Vector4i(f, 0, 0, 0))
	while not at.is_empty():
		var k: Vector4i = at.pop_front(); var step := 2.0 / (1 << k.y); var mid := face_dir(k.x, -1 + (k.z + .5) * step, -1 + (k.w + .5) * step)
		var spot := mid * (R + natural_height(mid)); if not _fine(k, spot, cam) or way != Vector3.ZERO and not _faced(spot, R * 1.57 / (1 << k.y) * .75, cam, way): continue
		for q in _kids(k):
			at.append(q)
			if not chunks.has(q) and not pending.has(q): pending[q] = -1; todo.append(q)
	if todo.is_empty() and settled(): return true
	_patience = patience; mutex.lock(); _ahead.append_array(todo); var more := CREW - _working; _working = CREW; mutex.unlock()   # 前に頼んだ分を、裏の糸がまだ取り出していることがある。鍵をかけずに足すと、同じ区画が二度作られる
	for i in more: _crew.append(WorkerThreadPool.add_task(_work_ahead, true))
	return false
# 頼んで、まだ手を付けていない分をやめる
func forget_ahead() -> void:
	mutex.lock()
	for k in _ahead: pending.erase(k)
	_ahead.clear(); mutex.unlock()
# 差し渡しの半分が wide の区画が、cam から way を向いて見えるか。足もとのまわりは、どちら側でも見えるとみなす。遠くは、地平線の上に山の頭が出るところまで
func _faced(mid: Vector3, wide: float, cam: Vector3, way: Vector3) -> bool:
	var to := mid - cam; var far := to.length() - wide
	return far < 40 or far < 1550 + sqrt(2 * R * maxf(cam.length() - R - sea, 0)) and to.slide(cam.normalized()).angle_to(way) - asin(minf(wide / to.length(), 1)) < 1.1
func settled() -> bool: return _crew.is_empty() and pending.is_empty() and done.is_empty()   # 頼んだ地面が、みな載ったか
func _ground_ready() -> bool:
	var till := Time.get_ticks_msec() + _patience; _patience = 0
	while Time.get_ticks_msec() < till:
		mutex.lock(); var whole := done.size() == pending.size(); mutex.unlock()
		if whole: return true
		OS.delay_msec(2)
	return false

# cam から見て、区画 k (中心は mid) を四つに割るか
func _fine(k: Vector4i, mid: Vector3, cam: Vector3) -> bool: return k.y < max_depth and cam.distance_to(mid) < R * 1.57 / (1 << k.y) * 1.9
func _kids(k: Vector4i) -> Array[Vector4i]:
	var out: Array[Vector4i] = []; for i in 4: out.append(Vector4i(k.x, k.y + 1, k.z * 2 + (i & 1), k.w * 2 + (i >> 1)))
	return out

func _visit(k: Vector4i, cam: Vector3) -> void:
	var c: Dictionary = chunks[k]
	c.seen = frame
	if c.props:
		next_shown[c.props] = true
	if (_crew.is_empty() or _quiet) and _fine(k, c.center, cam):
		var all := true
		var kids := _kids(k)
		for q in kids:
			if chunks.has(q):
				chunks[q].seen = frame
			else:
				all = false
				if not haste and not pending.has(q) and pending.size() < MAX_PENDING:   # 隠して移るあいだは、着いた時に見える分 (prepare_ground) だけ
					pending[q] = WorkerThreadPool.add_task(_job.bind(q))
		if all:
			for q in kids:
				_visit(q, cam)
			return
	next_shown[c.mi] = true

# ここから先は裏の糸で、何本も同時に走る。通る関数では、演算 (== や + や in) の両側の型を決めておく。決まっていないと、初めて走る時が重なった時に、エンジンごと落ちる (tests/typed.gd が調べる)
func _job(k: Vector4i) -> void:
	var r := _build(k)
	mutex.lock()
	done.append([k, r])
	mutex.unlock()

func _work_ahead() -> void:
	while true:
		mutex.lock()
		if _ahead.is_empty(): _working -= 1; mutex.unlock(); return
		var k: Vector4i = _ahead.pop_front()
		mutex.unlock()
		_job(k)

func _exit_tree() -> void:
	if rocks: rocks.drop()
	mutex.lock(); _ahead.clear(); mutex.unlock()
	for id in _crew + pending.values().filter(func(t): return t >= 0): WorkerThreadPool.wait_for_task_completion(id)
	_crew.clear(); pending.clear()

# --- 傷跡 ---
func _crater_key() -> String: return "%d:%d" % [sys_id, body.index]

# 記録に合わせて、それぞれの穴の行き先の深さを決める。新しい穴は 0 から深くなり、記録から消えた穴は 0 まで埋まる
const DENTS := 20   # 一度に動かせる穴の数。dent.gdshaderinc の配列の長さと一致させること
func _read_craters(over := SINK, wait := 0.0) -> void:
	var old := craters.duplicate(); var now := Trench.read(self, old)   # 地面を作る裏の糸も craters を読むので、出来上がってから差し替える
	for a in scars.craters.get(_crater_key(), []):
		var d := Vector3(a[0], a[1], a[2]).normalized(); var i := old.find_custom(func(c): return c.dir.is_equal_approx(d) and is_equal_approx(c.r, a[3]))
		var c: Crater = old.pop_at(i) if i >= 0 else Crater.new()
		c.dir = d; c.r = a[3]; c.aim(a[4]); c.kept.assign(_named(a[5] if a.size() > 5 else [])); _keep_isles(c); now.append(c)
	for c in old: c.aim(0.0, over, wait)
	now.append_array(old.slice(0, DENTS - now.size())); craters = now   # ponytail: 埋まりかけが五つ以上重なったら、余りはその場で消す。二秒に五つ埋める技はない

# 自然遺産の足もとは、えぐれずに島のように残る。地面だけが下がると、岩が宙に浮く。場所は決まっているので、記録には書かない
var isles: Array[Isle] = []
func _spare_feet() -> void:
	for n in wonders: isles.append(Isle.around(n.position, n.get_meta("r"), R)); add_child(isles[-1])
	for c in craters: _keep_isles(c)
	_tell_craters()
func _keep_isles(c: Crater) -> void: c.kept.append_array(isles.filter(func(q): return _reaches(q, c.dir, c.r)))

func _tell_craters() -> void: _tell_dents([mat], craters); _tell_dents(plants, _close)
func _tell_dents(to: Array, list: Array) -> void:
	list = Trench.tell(to, list)
	var at := PackedVector4Array(list.map(func(c): return Vector4(c.dir.x, c.dir.y, c.dir.z, c.r)))
	var held: Array = list.reduce(func(a, c): return a + c.kept.filter(func(q): return not q in a), []).slice(0, 24); var mask := PackedInt32Array(list.map(func(c): return _mask(c.kept, held)))
	for m in to:
		m.set_shader_parameter("dent_n", list.size()); m.set_shader_parameter("dent", at)
		if not held.is_empty(): m.set_shader_parameter("held", PackedVector4Array(held.map(func(c): return Vector4(c.center.x, c.center.y, c.center.z, c.span()))))
		m.set_shader_parameter("held_n", held.size()); m.set_shader_parameter("dent_k", mask)
	_tell_depth(to, list)
func _tell_depth(to: Array, list: Array) -> void:
	list = Trench.tell_depth(to, list); if list.is_empty(): return   # 丸い穴がなければ、送る深さもない
	var deep := PackedFloat32Array(list.map(func(c): return c.depth))
	for m in to: m.set_shader_parameter("dent_d", deep)

# 守られた街の記録。番号も名前も変わりうるので、中心の向きで覚え、広さはいまの街から読む
static func _marks(kept: Array) -> Array: return kept.map(func(c): return [c.center.x, c.center.y, c.center.z])
func _named(list: Array) -> Array[City]:
	return cities.filter(func(c): return list.any(func(q): return c.distance(Vector3(q[0], q[1], q[2])) < 40))
# list のうち、dir を中心に半径 r の穴が、ふちの盛り上がりや土手まで含めて届く街。届かなかった街まで覚えない
func _met(list: Array[City], dir: Vector3, r: float) -> Array[City]: return list.filter(func(c): return _reaches(c, dir, r))
static func _reaches(c: Isle, dir: Vector3, r: float) -> bool: return c.distance(dir) < c.span() + r * 1.7 + 4 + maxf(12, r * .2)

# 街は壊れない。街が壊れえた頃の記録から、街の中の穴と跡を消す。縁にかかるものは、街を避けたものとして覚え直し、外の側だけを残す。何度通しても同じ
func _spare_towns() -> void:
	for q in [[scars.craters, 5], [scars.wrecks, 4]]:   # [記録, 避けた街を書く桁]
		if not q[0].has(_crater_key()): continue
		var left := []
		for a in q[0][_crater_key()]:
			var d := Vector3(a[0], a[1], a[2]).normalized(); var hit := _met(cities, d, a[3])
			if hit.any(func(c): return c.distance(d) + a[3] * 1.7 <= c.span()): continue
			left.append(a.slice(0, q[1]) + ([_marks(hit)] if hit or a.size() > q[1] + 1 else []) + a.slice(q[1] + 1))   # 街のあとに、浅い跡の種類が続く
		q[0][_crater_key()] = left
static func _mask(kept: Array, held: Array) -> int: return kept.reduce(func(m, c): return m | (1 << held.find(c)) if c in held else m, 0)   # held の何番目かを、桁で表す。24 まで (dent.gdshaderinc の held の長さ)

# 草木に伝える穴は、カメラのまわりに描く草木へ届くものだけ。頂点ごとに全部の穴を調べるので、遠い穴まで渡すとスマホで重い
var _close: Array[Crater] = []
func _pick_close(cam: Vector3) -> void:
	var up := cam.normalized(); var reach := R * 1.57 / (1 << maxi(max_depth - 3, 0)) * 2.8   # 草木を載せるいちばん粗い地形は、親が大きさの 1.9 倍に入ると出る (_visit)。その親の隅まで
	var now := craters.filter(func(c): return c.away(up) * R < c.r * 1.7 + reach)
	if now != _close: _close = now; _tell_dents(plants, _close)

# 壊した跡のうち、草花の描かれる近さにあるもの。頂点ごとに調べるので、八つまで。草花はえぐれる前の高さで置いてあるので、跡の中心もその高さで伝える
var _mess := []   # いま伝えてあるもの。[null] なら、伝え直す
func _pick_mess(cam: Vector3) -> void:
	var up := cam.normalized(); var now: Array = (scars.wrecks.get(_crater_key(), []) + _healing).filter(func(w): return Vector3(w[0], w[1], w[2]).distance_to(up) * R < w[3] + 220).map(func(w): return [Vector3(w[0], w[1], w[2]), w[3]]).slice(-8)
	if now == _mess: return
	_mess = now; var list := PackedVector4Array(now.map(func(w): var at: Vector3 = position + w[0] * (R + natural_height(w[0])); return Vector4(at.x, at.y, at.z, maxf(w[1], .01))))
	for m in plants + _calm.values(): if m: m.set_shader_parameter("mess_n", now.size()); if now: m.set_shader_parameter("mess", list)

# 地面と一緒に上げ下げする形。その材質に、えぐれた跡を伝える
func adopt(mesh: Mesh) -> void:
	for i in (mesh.get_surface_count() if mesh else 0):
		var m := mesh.surface_get_material(i) as ShaderMaterial
		if m == null or m in plants: continue
		plants.append(m); m.set_shader_parameter("dent_R", R); m.set_shader_parameter("dent_sea", Body.NO_SEA if body.gem else sea); m.set_shader_parameter("dent_at", _told); _tell_dents([m], _close); _mess = [null]

# 草の揺れる大きさ。k: 風の強さ 0〜1 (sound/sound.gd の風の波)。凪の間も、少しは揺れる
func sway(k: float) -> void:
	if grass_mesh and not body.gem: (grass_mesh.surface_get_material(0) as ShaderMaterial).set_shader_parameter("wind", lerpf(.35, 1.1, k))

# 壊した跡を残す。同じ所なら広げるだけ
func wreck(pos: Vector3, r: float, kept: Array[City] = [], mark: int = Scars.Mark.NONE) -> void:
	var a: Array = scars.wrecks.get_or_add(_crater_key(), []); var d := pos.normalized()
	kept = _met(kept, d, r); var spare := _marks(kept)
	var near := a.filter(func(w): return Vector3(w[0], w[1], w[2]).distance_to(d) * R < w[3] * .5 and _named(w[4] if w.size() > 4 else []) == kept)
	if near.is_empty(): near = [[d.x, d.y, d.z, r] + ([spare] if spare else [])]; a.append(near[0])
	else: near[0][3] = maxf(near[0][3], r)
	if mark: near[0].resize(6); near[0][4] = spare; near[0][5] = mark
	if a.size() > Scars.MAX_CRATERS: a.pop_front()   # 古いものから風化する
	_tell_wrecks()

# dir が、壊した跡かえぐれた穴の中か。木はもう立っていない
func razed(dir: Vector3) -> bool:
	return in_crater(dir) or scars.wrecks.get(_crater_key(), []).any(func(w): return Vector3(w[0], w[1], w[2]).distance_to(dir) * R < w[3] and not (w.size() > 4 and _named(w[4]).any(func(c): return c.covers(dir))))

# pos から r 以内の壊した跡を消す。記録からはすぐに、見た目は wait 秒待ってから over 秒かけて、縁から縮んで消える
func mend(pos: Vector3, r: float, over := 0.0, wait := 0.0) -> void:
	var a: Array = scars.wrecks.get(_crater_key(), []); var near := func(w) -> bool: return Vector3(w[0], w[1], w[2]).distance_to(pos.normalized()) * R <= r
	scars.wrecks[_crater_key()] = a.filter(func(w): return not near.call(w))
	if over > 0:
		var gone := a.filter(near); _healing.append_array(gone); var full := gone.map(func(w): return w[3]); var t := create_tween(); t.tween_interval(wait)
		t.tween_method(func(k): for i in gone.size(): gone[i][3] = full[i] * (1 - k); if i == gone.size() - 1: _tell_wrecks(), 0.0, 1.0, over)
		t.tween_callback(func(): _healing = _healing.filter(func(w): return not gone.has(w)); _tell_wrecks())
	_tell_wrecks()
var _healing := []   # 記録からは消え、地面にまだ薄れていく途中の跡

func _tell_wrecks() -> void:
	var a: Array = (scars.wrecks.get(_crater_key(), []) + _healing).slice(-Scars.MAX_CRATERS)
	mat.set_shader_parameter("wreck_n", a.size())
	mat.set_shader_parameter("wreck_c", PackedVector3Array(a.map(func(w): return Vector3(w[0], w[1], w[2]))))
	mat.set_shader_parameter("wreck_r", PackedFloat32Array(a.map(func(w): return w[3])))
	mat.set_shader_parameter("wreck_m", PackedInt32Array(a.map(func(w): return int(w[5]) if w.size() > 5 else 0)))
	mat.set_shader_parameter("wreck_k", PackedInt32Array(a.map(func(w): return _mask(_named(w[4]), cities) if w.size() > 4 else 0)))   # こちらの桁は、街の番号 (city_c の並び)

# 誰も寄りつかない所: [向き, 半径, 落下中か, 守られていて逃げなくてよい街]。隕石が落ちてくる一帯と、えぐれた跡
func zones() -> Array:
	return falling.map(func(f): return [f[0], f[1], true, f[2] if f.size() > 2 else []]) + craters.filter(func(c): return c.goal > 0).map(func(c): return [c.dir, c.r * 1.15, false, c.kept])

# pos が危ない所なら、その中心(惑星ローカル)。安全なら ZERO
func danger(pos: Vector3) -> Vector3:
	var d := pos.normalized(); var t := Trench.under(craters, d, R)
	if t != Vector3.ZERO: return t * R
	for z in zones():
		if d.distance_to(z[0]) * R < z[1] and not z[3].any(func(c): return c.covers(d)): return z[0] * R
	return Vector3.ZERO

func in_crater(pos: Vector3) -> bool:
	if Trench.under(craters, pos.normalized(), R) != Vector3.ZERO: return true
	return craters.any(func(c): return c.burns(pos.normalized()) and pos.normalized().distance_to(c.dir) * R < c.r * 1.15)

func dig(pos: Vector3, r: float, depth: float, kept: Array[City] = []) -> void:
	var a: Array = scars.craters.get_or_add(_crater_key(), [])
	var dir := pos.normalized()
	if isles.any(func(c): return c.distance(dir) + r * 1.7 <= c.span()): return   # 自然遺産の足もとに収まる穴は、できない
	kept = _met(kept, dir, r)
	a.append([dir.x, dir.y, dir.z, r, depth] + ([_marks(kept)] if kept else []))
	if a.size() > Scars.MAX_CRATERS: a.pop_front()   # 古いものから風化する
	_reshape()

# pos から r 以内のクレーターを埋める。記録からはすぐに消え、地面は wait 秒待ってから over 秒かけて元の高さへ戻る
func fill(pos: Vector3, r: float, over := SINK, wait := 0.0) -> bool:
	var a: Array = scars.craters.get(_crater_key(), [])
	var hit := func(c) -> bool: return Vector3(c[0], c[1], c[2]).distance_to(pos.normalized()) * R <= r + c[3]
	var line := Trench.fill(self, pos, r)
	if not a.any(hit) and not line: return false
	scars.craters[_crater_key()] = a.filter(func(c): return not hit.call(c))
	_reshape(over, wait)
	return true

# えぐれた跡は、地形を作り直さず、深さだけを毎コマ少しずつ動かす。見える地面 (dent.gdshaderinc) も立つ高さ (dip) も同じ深さから出すので、機械が重くても食い違わない
const SINK := 2.0      # 深さが行き先に届くまでの秒
var _redraw := []      # 木と岩を隠すか現すか、確かめ直す地形。一コマに少しずつ
func still() -> bool: return craters.all(func(c): return c.t >= 1)

func _reshape(over := SINK, wait := 0.0) -> void:
	_read_craters(over, wait)
	_moving = craters.filter(func(c): return c.t < 1); _under = []
	for k in chunks:
		var c: Dictionary = chunks[k]
		if not _over(c, _moving, 1.7): continue
		_loosen(c); _margin(c); _under.append(k)
		if not c.things.is_empty() and not k in _redraw and _over(c, _moving, 1.15): _redraw.append(k)
	_riding = []
	for c in cities:
		for n in c._rubble.values(): _ride(n)
	_tell_craters(); _trail = _under.duplicate()

# 動く穴のそばの瓦礫を、一緒に運ぶものとして控える。動かない分の高さ (元の地面と、動いていない穴) は変わらないので、ここで一度だけ求める
var _moving: Array[Crater] = []   # いま動いている穴。全部が止まるまで減らさない
var _under := []                  # 動く穴にかかる地形
var _riding := []                 # [物, 向き, 動かない分の高さ, 水に沈めば隠すか]
func _ride(n: Node3D, hides := true) -> void:
	if still(): return
	var d := n.position.normalized()
	if _moving.any(func(q): return q.away(d) * R < q.r * 1.7): _riding.append([n, d, _bare(n) + dip(d, craters, _bare(n)) - dip(d, _moving, _bare(n)), hides])

# 瓦礫の下の、えぐれる前の地面の高さ。向きは変わらないので、一度だけ求めて覚えておく
func _bare(n: Node3D) -> float:
	if not n.has_meta("bare"): n.set_meta("bare", natural_height(n.position.normalized()))
	return n.get_meta("bare")

func _over(c: Dictionary, list: Array, reach: float) -> bool:
	var d: Vector3 = c.base.normalized()
	return list.any(func(q): return q.away(d) * R < c.size * .8 + q.r * reach)

# 穴の深さを一コマ分進める。地面が動いたら true。誰かが地面の高さを使う前に呼ぶ
func stir(dt: float) -> bool:
	for k in _redraw.slice(0, 4):
		if chunks.has(k): for f in chunks[k].things:
			if f.shown: f.draw(not in_crater(f.at.origin))   # 重い確かめは、隠れていたものだけ
			elif stands(f):   # 埋まった穴の木。戻る途中なら、その流れに合わせて生える
				if reborn: reborn.sprout(f)
				else: f.draw(true)
			else: root(f)
	_redraw = _redraw.slice(4)
	for k in _trail.slice(0, 12): if chunks.has(k): _follow(chunks[k])
	_trail = _trail.slice(12)
	_press()
	if still(): return false
	var fires := get_tree().get_nodes_in_group("fire").filter(func(n): return n.get_parent() == self)
	var was := fires.map(func(n): return dip(n.position.normalized(), _moving, _bare(n)))
	for c in _moving:
		c.t = minf(c.t + dt / c.sec, 1); c.depth = c.goal if c.t >= 1 else lerpf(c.from, c.goal, smoothstep(0, 1, c.t))
	var left := craters.filter(func(c): return c.goal > 0 or c.t < 1)
	if left.size() < craters.size(): craters = left; _tell_craters()   # 埋まりきった
	else: _tell_depth([mat], craters); _tell_depth(plants, _close)
	for i in fires.size():
		var up: Vector3 = fires[i].position.normalized(); fires[i].position += up * (dip(up, _moving, _bare(fires[i])) - was[i])   # 火も瓦礫も、地面と一緒に動く
		if sunk(fires[i].position): Fx.quench(fires[i])
	for q in _riding:
		if not is_instance_valid(q[0]): continue
		var h: float = q[2] + dip(q[1], _moving, _bare(q[0])); q[0].position = q[1] * (R + h)
		if q[3]: q[0].visible = h > sea - 1
	if still() or _trail.is_empty() and _moving.any(func(c): return not c is Trench): _trail = _under.duplicate()   # 動き終わったら、もう一巡して合わせきる。溝の箱は、はじめから行き先の形で決まるので、刻む間は回さない
	return true

# 描くときの上げ下げは描画の側の当たりに入らないので、細かさを決める中心と、画面の外かどうかを見る箱を、地面に合わせて動かす。余裕を持たせてあるので、一コマに少しずつでよい
var _trail := []
func _margin(c: Dictionary) -> void:   # 地面は上下にしか動かない。まわり全部へ広げると、写らない地形まで描く
	var deep: float = craters.reduce(func(sum, q): return sum + (maxf(q.depth, q.goal) if _over(c, [q], 1.7) else 0.0), 0.0); var box: AABB = c.mi.mesh.get_aabb(); var up: Vector3 = c.base.normalized()
	c.mi.custom_aabb = box.merge(AABB(box.position - up * deep, box.size)).merge(AABB(box.position + up * deep * .24, box.size)).grow(deep * c.size / R) if deep > 0 else AABB(); _dress(c, deep > 0)   # .24 は縁の盛り上がり。足す分は、一枚の端と端での上の向きの違い

# えぐれた所にかからない地形の草木は、上げ下げを調べない材質で描く。点の数だけ調べるので、かからない所まで調べさせると重い
var _calm := {}   # 形 → 調べない材質。材質が二つある近くの木は、調べるまま (null)
func _dress(c: Dictionary, dented: bool) -> void:
	for n: MultiMeshInstance3D in (c.props.get_children() if c.props else []):
		var m: Material = null if dented and not n.has_meta("loose") else _calm_of(n.multimesh.mesh)
		if n.material_override != m: n.material_override = m

# 溝や穴が動き終わった地形の草は、動いた先の高さに置き直し、毎コマの計算をやめる。草は草木の点のほとんどを占める。何もかからない草と同じ軽さになる
var _heap := []   # 置き直す途中: [描く物, 置き直した草, 次に見る番号, その地形にかかる穴]
func _press() -> void:
	var stop := Time.get_ticks_usec() + 500   # 一コマに少しずつ
	while not _heap.is_empty() and Time.get_ticks_usec() < stop:
		var q: Array = _heap[0]
		if not is_instance_valid(q[0]): _heap.pop_front(); continue
		var n: MultiMeshInstance3D = q[0]; var tufts: Array = n.get_meta("tufts"); var had := n.multimesh; var i: int = q[2]; q[2] += 1
		if i < tufts.size():
			var to := _pressed(tufts[i], q[3]); var tint := had.get_instance_color(i) if had.use_colors else Color.WHITE
			if to[1] > .02: q[1].append([(to[0] as Transform3D).scaled_local(Vector3.ONE * to[1]), Color(tint, 1.0 - to[2])])
			continue
		_heap.pop_front(); var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.mesh = had.mesh; mm.custom_aabb = had.get_aabb(); mm.instance_count = q[1].size()
		for j in mm.instance_count: mm.set_instance_transform(j, q[1][j][0]); mm.set_instance_color(j, q[1][j][1])
		n.set_meta("loose", had); n.multimesh = mm; n.material_override = _calm_of(mm.mesh)
# 一株の [動いた先, 焼け残る割合, 焦げた度合い]。dent.gdshaderinc の dent_stand・charred・burnt_off と同じ式
func _pressed(at: Transform3D, near: Array[Crater]) -> Array:
	var d := at.origin.normalized(); var left := 1.0; var burnt := 0.0
	for c in near:
		if not c is Trench and c.kept.any(func(q): return q.covers(d)): continue
		var q: float = c.far(d, R); var k := smoothstep(0.0, .05, c.depth / c.r); burnt = maxf(burnt, smoothstep(1.6, .85, q) * k); left = minf(left, lerpf(1.0, smoothstep(.35, .8, q), k))
	return [Transform3D(at.basis, at.origin + d * dip(d, near, at.origin.length() - R)), left, burnt]
# また動き出す地形の草を、元の置き方へ戻す
func _loosen(c: Dictionary) -> void:
	if c.props: _heap = _heap.filter(func(q): return is_instance_valid(q[0]) and q[0].get_parent() != c.props)
	for n in (c.props.get_children() if c.props else []): if n.has_meta("loose"): n.multimesh = n.get_meta("loose"); n.remove_meta("loose")
func _calm_of(mesh: Mesh) -> Material:
	if not _calm.has(mesh):
		var m: Material = mesh.surface_get_material(0) if mesh.get_surface_count() == 1 else null; _calm[mesh] = m.duplicate() if m in plants else null
		if _calm[mesh]: for k in ["dent_n", "trench_n"]: _calm[mesh].set_shader_parameter(k, 0)
	return _calm[mesh]
func _follow(c: Dictionary) -> void:
	c.center = c.base + c.base.normalized() * dip(c.base.normalized(), craters, c.base.length() - R)
	_margin(c); var pits := craters.filter(func(q): return not q is Trench); var cuts := craters.filter(func(q): return q is Trench); var deep: float = pits.reduce(func(sum, q): return sum + (maxf(q.depth, q.goal) if _over(c, [q], 1.7) else 0.0), 0.0)
	for n in (c.props.get_children() if c.props else []):
		if not n.has_meta("box"): n.set_meta("box", (n.get_meta("loose") if n.has_meta("loose") else n.multimesh).get_aabb())
		var box: AABB = n.get_meta("box"); var up := box.get_center().normalized(); var by := dip(up, pits, box.get_center().length() - R)
		# 中心から上下に、どこまで動くか。横へは広げない (広げると、写らない草木まで描く)。.24 は縁の盛り上がり
		var play: float = maxf(by + deep, .24 * deep - by) if by != 0 else 0.0
		# 溝は浅く (18 m)、深い所には草木が残らない。地形一枚 (36 m) に広がる草木の箱は、そのままで動いた先まで収まる。小さくまとまった箱だけを、深さの半分まで広げる
		if box.get_longest_axis_size() < 24: play += cuts.reduce(func(sum, q): return sum + (maxf(q.depth, q.goal) * .5 if q._q(up, R, 1.0) < 1.7 else 0.0), 0.0)
		var side: Vector3 = (up.abs() * play).min(Vector3.ONE * c.size * .3)
		n.custom_aabb = AABB(box.position + up * by - side, box.size + side * 2) if play > 0 else AABB()   # 中心は葉の芽吹き (emerge.gdshaderinc) が測る所と同じ
	if not c.props or not _over(c, craters, 1.7) or _over(c, _moving.filter(func(q): return q.t < 1), 1.7): return
	for n in c.props.get_children(): if n.has_meta("tufts") and not n.has_meta("loose") and not _heap.any(func(q): return is_same(q[0], n)): _heap.append([n, [], 0, craters.filter(func(q): return _over(c, [q], 1.7))])

# pos から r 以内にある壊せるもの(すでに壊れたものも含む)。近い順
func things_near(pos: Vector3, r: float) -> Array[Fragile]: return _near(pos, r, false)
# そのうち、壊れているものだけ。広い範囲でも、並べるのは壊れたものだけで済む
func broken_near(pos: Vector3, r: float) -> Array[Fragile]: return _near(pos, r, true)
func _near(pos: Vector3, r: float, broken: bool) -> Array[Fragile]:
	var out: Array[Fragile] = []; var far := PackedFloat32Array()
	for c in chunks.values():
		if not c.things.is_empty() and c.center.distance_to(pos) < c.size + r:
			for f in c.things:
				if broken and not scars.has(f.id): continue
				var d: float = f.pos().distance_to(pos)
				if d < r: out.append(f); far.append(d)
	for c in cities:
		if c.origin().distance_to(pos) > c.reach() + r: continue
		for f in c.things:
			if broken and not scars.has(f.id): continue
			var d: float = f.pos().distance_to(pos)
			if d < r + f.size: out.append(f); far.append(d)
	var got: Array[Fragile] = []; got.assign(nearest(far).map(func(i): return out[i]))
	return got

# 距離の並びから、近い順の番号を返す。二つずつ比べる関数で並べるより、ずっと速い (千個を超えると、一コマが目に見えて止まる)
static func nearest(far: PackedFloat32Array) -> Array:
	var keys := PackedInt64Array(); keys.resize(far.size())
	for i in far.size(): keys[i] = int(far[i] * 256) << 24 | i
	keys.sort()
	return Array(keys).map(func(k): return k & 0xffffff)

# pos から r 以内の、木と岩を出すか隠すか、少しずつ確かめ直す
func recheck(pos: Vector3, r: float) -> void:
	for k in chunks: if not chunks[k].things.is_empty() and chunks[k].center.distance_to(pos) < chunks[k].size + r and not k in _redraw: _redraw.append(k)

func set_broken(f: Fragile, on: bool) -> void:
	scars.mark(f.id, on)
	if on and reborn: reborn.drop(f)
	f.draw(stands(f)); root(f)
	if f.kind in [Fragile.LAMP, Fragile.BUILDING]:
		for c in cities:
			if f in c.things:
				c.set_broken(f, on)
				settle_rubble(c, f)   # いま出来た瓦礫だけ。全部を置き直すと、まとめて壊したときに画面が止まる

func settle_rubble(c: City, f: Fragile) -> void:
	if c._rubble.has(f.id): _seat(c._rubble[f.id]); _ride(c._rubble[f.id])

# 瓦礫は、えぐれた地面まで下ろす。水に沈んだものは見せない
func _seat(n: Node3D) -> void:
	var d := n.position.normalized(); var h := _bare(n) + dip(d, craters, _bare(n))
	n.position = d * (R + h); n.visible = h > sea - 1
func _seat_rubble() -> void:
	for c in cities:
		for n in c._rubble.values(): _seat(n)

# 視線が地面か建物に当たる点(惑星ローカル)。届かなければ INF
func raycast(from: Vector3, dir: Vector3, far: float) -> Vector3:
	var big := grand.ray(from, dir, far) if grand else Vector3.INF   # 押し返さない石柱なども、見えている形に当たる
	if big != Vector3.INF: far = from.distance_to(big)
	var t := 0.0; var rock := rocks.reach(from, dir, far) if rocks else far
	while t < rock:
		var p := from + dir * t
		var h := p.length() - R - open_ground(p.normalized())
		if h < .15 or push_out(p, 0) != p: return p
		t += clampf(h * .4, .4, 2.5 if h < 180 and in_city(p.normalized(), 50) else 60.0)
	return from + dir * rock if rock < far else big

# --- 小物メッシュ ---
func _make_props() -> void:
	tree_mesh = Flora.tree(body); tree_far = Flora.tree(body, true)
	if body.map: tree_forms = [Flora.woods(body, false), Flora.woods(body, true)]
	if body.gem:
		rock_forms = [Gem.forms(body, false), Gem.forms(body, true)]; ledge_mesh = Gem.ledge(body); grass_mesh = Gem.floor_bits(body, 0, false); flower_mesh = Gem.floor_bits(body, 1, true); flower_mesh2 = Gem.floor_bits(body, 2, true)
		for m in rock_forms[0] + rock_forms[1] + [ledge_mesh, grass_mesh, flower_mesh, flower_mesh2]: adopt(m)
		return
	rock_mesh = Oddity.rock(body, false); rock_far = Oddity.rock(body, true)
	grass_mesh = Flora.grass(body.cols[1].lerp(body.leaf, .35))
	flower_mesh = Flora.flower(Color.from_hsv(fposmod(body.seed * .37, 1), .55, .95))
	flower_mesh2 = Flora.flower(Color.from_hsv(fposmod(body.seed * .37 + .42, 1), .4, 1))
	for m in [tree_mesh, tree_far, rock_mesh, rock_far, grass_mesh, flower_mesh, flower_mesh2]: adopt(m)
	for list in tree_forms: for m in list: adopt(m)

const HALL := 36.0; const HALL_H := 26.0; const GATE := 5.0   # 石室の内のりの半径と高さ、入口の半幅
# 古代遺構: 窓のない円い石室。入口は一つ。中は暗く、奥に石柱が立ち、中心に番人が眠る
func _make_ruin(dir: Vector3, who: String) -> void:
	# 水没せず、石室が載るだけの平らな場所まで、決定的にずらす
	var from := dir; var t := from.cross(Vector3(.3, .8, .5)).normalized()
	for i in 1500:   # 元の場所から渦を巻いて外へ探す
		dir = (from + t.rotated(from, i * 2.4) * sqrt(i) * 90 / R).normalized()
		var h := natural_height(dir)
		if h < sea + 5 or in_lot(dir, 250) or normal_at(dir).dot(dir) < .97: continue
		var d := dir   # 下の無名関数に渡すため
		if range(6).all(func(q): return absf(natural_height((d + t.rotated(d, q * TAU / 6) * 32 / R).normalized()) - h) < 1.3): break
	var stone := Themes.mat(Color(.15, .15, .17), 0, .1, .9, 3)   # つやを消す。敷石が日を照り返すと、暗い神殿に見えない
	var parts := []
	const N := 20
	for i in range(1, N):   # 0 番は +Z。そこだけ壁がなく、入口になる
		var a := i * TAU / N; var at := Transform3D(Basis(Vector3.UP, a), Vector3(sin(a), 0, cos(a)) * (HALL + 2) + Vector3.UP * (HALL_H - 8) / 2)
		var wall := BoxMesh.new(); wall.size = Vector3(12.6, HALL_H + 8, 4); parts.append([wall, at, stone])
	# 神殿の構え。石室を列柱がぐるりと囲み、深い軒がその上を覆う。三段の基壇、入口の上の楣、列柱の参道。動くものも灯りもない
	parts.append([Shape.cyl(HALL + 11.5, HALL + 11.5, 3, N * 2), Shape.at(HALL_H + 1.5), stone])   # 屋根。軒が列柱の外まで張り出し、足もとを陰にする
	for i in 3: parts.append([Shape.cyl(HALL + 10.5 + i * 2.6, HALL + 10.5 + i * 2.6, 8.5, N * 2), Shape.at(-2.75 - i * .5), stone])   # 基壇。いちばん上の面が地面より 1.5 高く、起伏と草を覆う
	for i in N:   # 壁の外を巡る列柱。入口は柱と柱のあいだ
		var a := (i + .5) * TAU / N; var c := Vector3(sin(a), 0, cos(a)) * (HALL + 8)
		parts.append([Shape.cyl(1.5, 1.9, 23, 10), Shape.at(13, c.x, c.z), stone])
		var cap := BoxMesh.new(); cap.size = Vector3(4.4, 1.5, 4.4); parts.append([cap, Transform3D(Basis(Vector3.UP, a), c + Vector3.UP * 25.25), stone])
	var lintel := BoxMesh.new(); lintel.size = Vector3(12.6, HALL_H - 9, 4); parts.append([lintel, Shape.at((HALL_H + 17) / 2.0, 0, HALL + 2), stone])   # 入口の上をふさぐ楣。口は高さ 13 に狭まる
	var way := BoxMesh.new(); way.size = Vector3(15, 9, 60); parts.append([way, Shape.at(-4.2, 0, HALL + 15 + 30), stone])   # 参道の敷石
	var old := RandomNumberGenerator.new(); old.seed = body.seed * 13 + ruins.size()
	var posts := []   # 技で折れる柱 [足もと, 頂, 太さの半径]
	for j in 12:   # 参道の両脇の柱。いくつかは折れ、胴が転がっている
		var x := (j % 2 * 2 - 1) * 9.5; var z := HALL + 22 + (j / 2) * 9.5; var tall := 16.0 if old.randf() < .55 else old.randf_range(3, 9); posts.append([Vector3(x, 0, z), Vector3(x, tall, z), 1.5])
		parts.append([Shape.cyl(1.2, 1.5, tall + 8, 10), Shape.at(tall / 2 - 4, x, z), stone])
		if tall > 15: var cap := BoxMesh.new(); cap.size = Vector3(3.4, 1.2, 3.4); parts.append([cap, Shape.at(tall + .6, x, z), stone])
		else: parts.append([Shape.cyl(1.2, 1.3, 5, 10), Transform3D(Basis(Vector3(1, 0, .3).normalized(), PI / 2).rotated(Vector3.UP, old.randf() * TAU), Vector3(x * 1.45, 1.0, z + old.randf_range(-2, 2))), stone])
	var spire := BoxMesh.new(); spire.size = Vector3(4, 44, 4); parts.append([spire, Shape.at(HALL_H + 25), stone])   # 屋根の上の黒い尖塔。遠くからの目印
	var ruin := Node3D.new()
	ruin.transform = Transform3D(Whorl.stand(who, dir), dir * (R + natural_height(dir)))
	var mi := MeshInstance3D.new()
	mi.mesh = Relic.weathered(self, ruin, parts, stone)
	Crypt.line(ruin); ruin.add_child(mi)
	var ivy: Array = ruin.get_meta("ivy", []); ruin.set_meta("body", mi); ruin.set_meta("posts", posts.filter(func(q): return not Vector2(q[0].x, q[0].z) in ivy))   # 蔦のからむ柱は折れない。蔦だけが宙に残るので
	add_child(ruin); ruins.append(ruin)

# pos (星の座標) を、いちばん近い石室から見た位置にする: [遺構, 石室の中の座標, 中心軸からの距離]。近くになければ空
var caves: Array[Cave] = []   # 自然遺産の中の空洞 (cave.gd)
var works: Works   # パムッカレの丘の中の仕掛け
var pits: Array[Cave.Pit] = []   # 空洞のために、遺産の下で掘り下げた地面 (cave.gd)
var lumen: Lumen              # ハロン湾の洞窟の奥の、光の街の別世界 (lumen.gd)。地球だけ
var aloft: Aloft              # 武陵源の奥の、浮いた街の別世界 (aloft.gd)。地球だけ
# 守りの円で囲む街。別世界の中では、そこの街だけ
func kept() -> Array[City]:
	if lumen and lumen.inside(): return [lumen.keep]
	return [aloft.town] if aloft and aloft.inside() else cities
var dwellers := []            # そこに棲む相手: [空洞, 作る関数 (Game, Planet, Cave, 鍵) -> Denizen, 描き方の支度の列を返す関数 (なくてもよい。頼んだら外す)] (monsters.gd の _dwell)
func cave_at(pos: Vector3) -> Cave: var i := caves.find_custom(func(c: Cave) -> bool: return c.into(pos) >= 0); return caves[i] if i >= 0 else null
# 閉じた場所 (空洞か石室) の中か。方角の矢印も、使える技の入れかえも、これで決まる
func shut(pos: Vector3) -> bool:
	var c := cave_at(pos); return gloom_at(pos) > 0 if c == null else not (c.into(pos) > 20 and pos.length() > rocks.under(pos.normalized(), INF) and c.over(rocks, pos))   # 広い部屋の真上の、山の上は外
func _in_hall(pos: Vector3) -> Array:
	for n in ruins:
		if n.position.distance_squared_to(pos) > 6400: continue
		var l := n.basis.inverse() * (pos - n.position)
		return [n, l, Vector2(l.x, l.z).length()]
	return []

# eye から見て、pos が石室の壁の向こうにあるか (どちらも星の座標)。中にいるなら、外のものはすべて壁の向こう
func walled(eye: Vector3, pos: Vector3) -> bool:
	var c := cave_at(eye); if c: return c.gloom(eye) > 0 and c.into(pos) < 0
	var h := _in_hall(eye)
	if h.is_empty() or h[1].y > HALL_H: return false
	if h[2] < HALL + 2: return true
	var to: Vector3 = h[0].basis.inverse() * (pos - h[0].position); var a := Vector2(h[1].x, h[1].z); var d := Vector2(to.x, to.z) - a
	if Vector2(to.x, to.z).length() < HALL + 2: return false   # 遺構そのものの印
	var k := clampf(-a.dot(d) / d.length_squared(), 0, 1)
	return (a + d * k).length() < HALL + 2 and lerpf(h[1].y, to.y, k) < HALL_H + 3

# 壁を登れない所か (walker.gd)。洞窟、別世界、石室の中と、入口の前 PORCH m までの、岩の屋根の下。空の下の岩は、入口の上の崖も、洞窟の上の丘も、外と同じに登れる。入口から遠く離れた、空に浮く別世界は、天井がなくても中
const PORCH := 6.0
func sealed(pos: Vector3) -> bool:
	var i := caves.find_custom(func(c: Cave) -> bool: var far := c.into(pos - c.out * PORCH); return far >= 0 and far <= PORCH + 1 or c.into(pos) >= 0)
	return gloom_at(pos) > 0 if i < 0 else pos.distance_to(caves[i].mouth) > 900 or caves[i].into(pos + pos.normalized() * 2) > Cave.DARK.y or rocks.reach(pos + pos.normalized(), pos.normalized(), 60) < 60
# 石室や洞窟の奥へ入るほど 1 に近づく。外は 0
func gloom_at(pos: Vector3) -> float:
	var c := cave_at(pos); if c: return c.gloom(pos)
	var h := _in_hall(pos)
	return 0.0 if h.is_empty() or h[1].y > HALL_H else smoothstep(HALL + 2, HALL - 12, h[2])

# 雨や綿毛を出す箱の [置き場所, 奥行きの半幅]。遺構のそばでは箱を薄くして軒の外に収め、軒先ぎりぎりまで降らせる。石室の中にいるなら、入口の先に降らせる
func open_air(pos: Vector3) -> Array:
	for c in caves: var box := c.open_air(pos); if box: return box
	var h := _in_hall(pos)
	if h.is_empty() or h[1].y > HALL_H + 14: return [Transform3D(Basis(), pos), 22.0]
	var b: Basis = h[0].basis; var l: Vector3 = h[1]; var out: float = h[2] if h[2] > HALL + 2 else 0.0; var d := Vector3(l.x, 0, l.z).normalized() if out > 0 else Vector3.BACK
	var eave := HALL + 12.5; var half := clampf(out - eave, 7, 22)
	return [Transform3D(b * Basis(Vector3.UP, atan2(d.x, d.z)), h[0].position + b * (d * maxf(out, eave + half) + Vector3.UP * l.y)), half]

# 遺構のまわりは、外でも薄暗い。近づくほど 1 に近づく
func dusk_at(pos: Vector3) -> float:
	var k := 0.0
	for n in ruins: k = maxf(k, smoothstep(130.0, HALL + 12, n.position.distance_to(pos)))
	return k

# pos (星の座標) から r 以内に遺構があるか
func _paved(pos: Vector3) -> bool:   # 石室と基壇。参道の敷石は、草に埋もれかけている
	return ruin_near(pos, HALL + 15)
func ruin_near(pos: Vector3, r: float) -> bool: return ruins.any(func(n: Node3D): return n.position.distance_to(pos) < r)
