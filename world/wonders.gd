class_name Wonders
# 地球の自然遺産と、名高い自然の景観。実在の場所の緯度経度に、種類ごとの形を据える。街や遺構と重なるときは、近くの空いた所へずらす。
# [名前, 緯度, 経度, 種類]
const SITES := [
	["富士山", 35.058, 132.229, "火山"], ["キリマンジャロ", 5.200, 34.500, "火山"], ["ハワイの火山", 19.4, -155.3, "火山"], ["カムチャツカの火山群", 56.0, 160.6, "火山"], ["エトナ山", 37.7, 15.0, "火山"],
	["トンガリロ", -39.3, 175.6, "火山"], ["サンガイ", -2.0, -78.3, "火山"], ["テイデ", 28.3, -16.6, "火山"], ["ガラパゴス諸島", -0.700, -90.500, "火山"], ["ケニア山", 0.5, 38.5, "火山"],
	["サガルマータ", 29.356, 86.571, "高峰"], ["デナリ", 65.169, -156.313, "高峰"], ["アコンカグア", -32.700, -70.000, "高峰"], ["アオラキ", -43.6, 170.1, "高峰"], ["ユングフラウ", 46.5, 8.0, "高峰"], ["ナンダ・デヴィ", 34.399, 80.837, "高峰"],
	["ウルル", -13.500, 124.700, "一枚岩"], ["ヨセミテ", 39.217, -119.505, "一枚岩"], ["シュガーローフ", -23.5, -42.0, "一枚岩"],
	["グランドキャニオン", 36.100, -112.100, "卓状台地"], ["モニュメントバレー", 37.0, -110.1, "卓状台地"], ["ロライマ山", 5.1, -60.8, "卓状台地"], ["テーブルマウンテン", -34.3, 20.5, "卓状台地"],
	["ワディ・ラム", 29.6, 35.4, "卓状台地"], ["パーヌルル", -17.5, 128.4, "卓状台地"], ["タッシリ・ナジェール", 25.5, 9.0, "卓状台地"],
	["武陵源", 29.300, 110.500, "石柱林"], ["石林", 24.8, 103.3, "石柱林"], ["ツィンギ", -18.7, 44.7, "石柱林"], ["カッパドキア", 38.6, 34.8, "石柱林"], ["メテオラ", 39.7, 21.6, "石柱林"],
	["ドロミテ", 46.4, 11.8, "石柱林"], ["レナ石柱", 61.1, 127.3, "石柱林"],
	["ハロン湾", 11.200, 112.200, "海の奇岩"], ["パラオの岩の島々", 7.3, 134.4, "海の奇岩"], ["パンガー湾", 8.0, 98.0, "海の奇岩"],
	["イグアスの滝", -12.000, -57.100, "滝"], ["ヴィクトリアの滝", -17.9, 25.9, "滝"], ["エンジェルフォール", 17.047, -63.325, "滝"], ["ナイアガラの滝", 43.877, -79.367, "滝"], ["プリトヴィツェ", 42.165, 14.543, "滝"],
	["カイエトゥールの滝", 5.2, -59.5, "滝"], ["グトルフォス", 69.797, -34.791, "滝"],
	["パムッカレ", 37.900, 29.100, "石灰棚"], ["黄龍", 32.7, 103.8, "石灰棚"], ["九寨溝", 33.5, 105.0, "石灰棚"],
	["イエローストーン", 45.077, -111.972, "熱水泉"], ["エル・タティオ", -22.3, -68.0, "熱水泉"], ["ダロル", 14.2, 40.3, "熱水泉"],
	["イルリサット", 69.2, -51.1, "氷河"], ["ロス・グラシアレス", -50.000, -73.200, "氷河"], ["ヴァトナヨークトル", 64.4, -16.8, "氷河"], ["グレーシャー湾", 58.7, -136.9, "氷河"], ["フィヨルドランド", -45.4, 167.7, "氷河"],
	["グレートバリアリーフ", -18.300, 148.500, "珊瑚礁"], ["ベリーズ珊瑚礁", 17.3, -87.0, "珊瑚礁"], ["アルダブラ環礁", -9.4, 46.4, "珊瑚礁"], ["トゥバタハ岩礁", 8.9, 119.9, "珊瑚礁"], ["ニンガルー", -22.6, 112.5, "珊瑚礁"],
	["小笠原諸島", 27.1, 142.2, "珊瑚礁"],
	["レッドウッド", 41.655, -123.017, "巨木の森"], ["屋久島", 30.3, 130.5, "巨木の森"], ["セコイア", 36.5, -118.6, "巨木の森"], ["バオバブの並木", -20.2, 45.5, "巨木の森"], ["白神山地", 40.5, 140.1, "巨木の森"],
	["ビャウォヴィエジャの森", 52.7, 23.9, "巨木の森"],
	["ジャイアンツ・コーズウェー", 55.366, -5.943, "柱状節理"], ["済州の溶岩", 33.4, 126.5, "柱状節理"], ["デビルスタワー", 44.6, -104.7, "柱状節理"],
	["ナミブ砂海", -15.5, 24.0, "砂丘"], ["ルート砂漠", 30.2, 58.8, "砂丘"], ["タクラマカン", 38.9, 82.0, "砂丘"]]
# やめた遺産。SITES の行は消さない: 向きは並びの何番目か、場所は先に置いた物との間隔、火山と高峰の形は種類の中の何番目かで決まるので、行が減ると残る物が動く
const GONE := [   # 種類ごとに、姿のはっきり違うものだけを残した
	"ヴィクトリアの滝", "カイエトゥールの滝",
	"ハワイの火山", "カムチャツカの火山群", "エトナ山", "トンガリロ", "サンガイ", "テイデ", "ケニア山",
	"アオラキ", "ユングフラウ",
	"シュガーローフ",
	"モニュメントバレー", "ロライマ山", "テーブルマウンテン", "ワディ・ラム", "パーヌルル", "タッシリ・ナジェール",
	"石林", "ツィンギ", "カッパドキア", "メテオラ", "ドロミテ", "レナ石柱",
	"パラオの岩の島々", "パンガー湾",
	"黄龍", "九寨溝",
	"エル・タティオ", "ダロル",
	"イルリサット", "ヴァトナヨークトル", "グレーシャー湾", "フィヨルドランド",
	"ベリーズ珊瑚礁", "アルダブラ環礁", "トゥバタハ岩礁", "ニンガルー", "小笠原諸島",
	"屋久島", "セコイア", "バオバブの並木", "白神山地", "ビャウォヴィエジャの森",
	"済州の溶岩", "デビルスタワー",
	"ルート砂漠", "タクラマカン"]
# 種類: [置ける所 (1 陸 / -1 海 / 0 どちらでも), 足もとの半径 (草木を生やさない), Planet.spared を置かない半径 (0 なら岩の真下だけ), 高さ (目印を出す所)]
const KINDS := {"火山": [0, 135, 118, 160], "高峰": [1, 120, 85, 230], "一枚岩": [1, 110, 80, 50], "卓状台地": [1, 110, 0, 85], "石柱林": [1, 75, 0, 120], "海の奇岩": [-1, 75, 0, 90],
	"滝": [1, 125, 0, 75], "石灰棚": [1, 70, 0, 40], "熱水泉": [1, 65, 0, 12], "氷河": [0, 85, 0, 60], "珊瑚礁": [-1, 75, 0, 8], "巨木の森": [1, 70, 0, 110], "柱状節理": [1, 55, 0, 30], "砂丘": [1, 130, 0, 30]}
static var _made := {}

static func build(p: Planet) -> void:
	var spots := []   # [場所, 半径]。やめた遺産の場所も空けておく
	for i in SITES.size():
		var s: Array = SITES[i]; var k: Array = KINDS[s[3]]; var from := Planet.latlon(s[1], s[2]); var t := from.cross(Vector3(.3, .8, .5)).normalized(); var dir := from; var ok := false
		for j in 900:   # 実在の場所から渦を巻いて、置ける所を探す
			dir = (from + t.rotated(from, j * 2.4) * sqrt(j) * 25 / p.R).normalized()
			var h := p.natural_height(dir); var at := dir * (p.R + h)
			if (k[0] > 0 and h < p.sea + 3) or (k[0] < 0 and h > p.sea - 4) or p.in_lot(dir, k[1] + 40) or p.ruin_near(at, k[1] + 150): continue
			if k[0] > 0 and not range(6).all(func(q): return absf(p.natural_height((dir + t.rotated(dir, q * TAU / 6) * k[1] * .6 / p.R).normalized()) - h) < 14): continue   # 斜面には据えない。端が宙に浮く
			if spots.all(func(q): return q[0].distance_to(at) > k[1] + q[1] + 30): ok = true; break
		if not ok: continue
		spots.append([dir * (p.R + maxf(p.natural_height(dir), p.sea)), k[1]])
		if s[0] in GONE: continue
		var n := MeshInstance3D.new(); var x := dir.cross(Vector3(.3, .8, .5)).normalized().rotated(dir, i * 1.7)
		n.transform = Transform3D(Basis(x, dir, x.cross(dir)), dir * (p.R + maxf(p.natural_height(dir), p.sea)))
		n.mesh = mesh(s[3], s[0], func(a: float, far := 128.0) -> Array: return _ground(p, n.transform, a, far))
		n.set_meta("name", s[0]); n.set_meta("r", k[1]); n.set_meta("wall", k[2]); n.set_meta("top", k[3])
		p.add_child(n); p.wonders.append(n)
	for n in p.wonders:
		if n.get_meta("name") in Flock.OVER: Flock.dress(n)
		match kind_of(n):
			"滝": Falls.dress(p, n)
			"氷河": Grotto.dress(p, n)
			"巨木の森": Redwoods.dress(n)
			"熱水泉": n.add_child(Lava.plume([Vector3(0, 1, 0)], 26, [270.0, .95], 1, 0, 26))   # 水面じゅうから立つ湯気
			"卓状台地": var c := Cave.new(n, CAVE); c.song = "canyon"; c.stuff = Stuff.new({"base": Vector3(.105, .070, .036), "cut": Vector3(.20, .12, .06), "high": Vector3(.62, .50, .42), "low": Vector3(.13, .07, .05), "key": Vector3(.85, .62, .42), "spring": .15, "tone": .7, "loose": true, "tile": Vector2(2.4, 2.4)}); p.caves.append(c); p.dwellers.append([c, Breather.new, Prewarm.steps.bind(Breather.kit)])   # 残っているのは、グランドキャニオンだけ
			"石灰棚": Pamukkale.dress(p, n)
			"海の奇岩": p.lumen = Lumen.new(p, n); p.add_child(p.lumen)
			"火山": if n.mesh.has_meta("snow") and n.mesh.has_meta("lake"):
				Lava.dress(n)
				if n.get_meta("name") == "キリマンジャロ": var c := Cave.new(n, Lava.CELLAR); c.song = "void"; c.stuff = Stuff.new({"base": Vector3(.035, .030, .034), "cut": Vector3(.11, .090, .085), "high": Vector3(.26, .18, .16), "low": Vector3(.38, .070, .018), "key": Vector3(.60, .17, .055), "tone": .75, "borrow": .35}); var skin: ShaderMaterial = n.mesh.surface_get_material(0); skin.set_meta("hole", true); skin.set_shader_parameter("route", Lava.CELLAR); p.caves.append(c); p.dwellers.append([c, Umbra.new, Prewarm.steps.bind(Umbra.kit)])

# 中心が高く、縁へ下がる山なりの面。f(中心からの割合 0〜1, その場所のゆらぎ -1〜1) が高さ。縁は地面の下へ沈めて、斜面でも浮かない
static func _mound(r: float, f: Callable, m: Material, sd := 0, at := Vector3.ZERO, RINGS := 26, only := 1.0) -> Array:   # only: 中心からこの割合までだけを作る
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var SEGS := RINGS * 5 / 3
	var n := FastNoiseLite.new(); n.seed = sd; n.frequency = 1.3; n.fractal_octaves = 4
	var v := func(i: int, j: int) -> Vector3:
		var u := only * i / RINGS; var a := TAU * (j % SEGS) / SEGS; var q := Vector3(cos(a), 0, sin(a)) * u
		return q * r + Vector3.UP * (f.call(u, n.get_noise_3dv(q * 1.6) * 2) - 30 * u * u)
	for i in RINGS: for j in SEGS:
		for t in [[v.call(i, j), v.call(i + 1, j), v.call(i, j + 1)], [v.call(i, j + 1), v.call(i + 1, j), v.call(i + 1, j + 1)]]:
			if (t[1] - t[0]).cross(t[2] - t[0]).y > 0: t = [t[0], t[2], t[1]]   # 面は上向きに (表は時計回り)
			for q in t: st.add_vertex(q)
	st.generate_normals()
	return [st.commit(), Transform3D(Basis(), at), m]

# 山の裾が触れる所の地面: [色, 山の根もとから見た高さ, 色が変わりきるまでの高さ]。色は shaders/terrain.gdshader の、草木を除いたおおまかな写し。水に入る所は、波に洗われた黒い岩
static func _ground(p: Planet, at: Transform3D, a: float, far: float) -> Array:
	var dir := (at * Vector3(cos(a) * far, 0, sin(a) * far)).normalized(); var h := p.natural_height(dir); var base := at.origin.length() - p.R
	if h < p.sea + 1: return [Color(.095, .09, .088), p.sea - base, 16.0]
	var tex := func(q: Vector2) -> float: return Planet.detail_img.get_pixel(posmod(int(q.x * 512), 512), posmod(int(q.y * 512), 512)).r
	var lin := func(c: Color) -> Vector3: return Vector3(pow(c.r, 1.75), pow(c.g, 1.75), pow(c.b, 1.75))
	var lp := dir * (p.R + h); var big: float = tex.call(Vector2(lp.y, lp.z) * .0013) - .5; var wv := p.moisture(dir, p.lowness(h)); var lat := absf(dir.y) + big * .25; var t := h / p.amp
	var c: Vector3 = lin.call(p.body.cols[0]).lerp(lin.call(p.body.cols[1]), maxf(smoothstep(.02, .14, t), smoothstep(-.42, -.12, wv) * .9)).lerp(lin.call(p.body.cols[2]), smoothstep(.55, .8, t)) * Vector3(.9, .93, .87)
	c = c.lerp(Vector3(.5, .34, .165), smoothstep(.2, .3, lat) * smoothstep(.56, .46, lat) * smoothstep(.44, .56, tex.call(Vector2(lp.x, lp.z) * .00021) + big * .3) * smoothstep(.7, .4, t))
	c = c.lerp(c * Vector3(.4, .52, .34), smoothstep(-.08, .06, wv) * .85).lerp(Vector3(.33, .255, .14), smoothstep(-.26, -.5, wv) * .7)
	c *= minf(1, .14 / c.dot(Vector3(.3, .6, .1)))   # 斜面は日を正面から受ける。乾いた砂の色のままでは、裾だけが白く浮く
	c = c.lerp(Vector3(.62, .68, .78), smoothstep(.86, .93, lat)) * .7
	c = c.lerp(c.dot(Vector3(.4, .4, .2)) * Vector3(1.3, 1, .66), .6 * smoothstep(.93, .86, lat))   # 芝のすき間の土
	return [Color(pow(c.x, .4545), pow(c.y, .4545), pow(c.z, .4545)), h - base, 30.0]

# 一つずつ彫った火山と高峰。world/peaks.py が作った高さ・雪・岩の明るさを、輪と放射の網に載せる。色は頂点に持たせ、雪の量は a に入れる (surface.gdshader の岩が、雪の縁をざらつかせる)
static var _heights := PackedByteArray()
static func _carved(kind: String, name: String, ground: Callable) -> ArrayMesh:
	if _heights.is_empty(): _heights = FileAccess.get_file_as_bytes("res://world/peaks.bin").decompress_dynamic(-1, FileAccess.COMPRESSION_DEFLATE)
	var fire := kind == "火山"; var wide := 146.0 if fire else 126.0; var RINGS := 44 if fire else 56; var SEGS := 96 if fire else 132; var n := (RINGS + 1) * SEGS   # peaks.py の NET・WIDE と同じ
	var o := SITES.filter(func(s): return s[3] == kind).map(func(s): return s[0]).find(name) * n * 4 + (0 if fire else 10 * 45 * 96 * 4)   # 火山が十、そのあとに高峰
	var rock := Color(.2, .18, .17) if fire else Color(.33, .31, .29); var foot := range(25).map(func(q): return ground.call(q * TAU / 24) if ground.is_valid() else [Color(.27, .25, .15), 0.0, 30.0])   # すそは、向きごとに、その場所の地面の色へなだらかに変わる
	var v := PackedVector3Array(); v.resize(n); var c := PackedColorArray(); c.resize(n); var at := PackedInt32Array(); at.resize(RINGS * SEGS * 6)
	for j in SEGS:
		var x := cos(TAU * j / SEGS); var z := sin(TAU * j / SEGS); var g := j * 24.0 / SEGS; var f0: Array = foot[int(g)]; var f1: Array = foot[int(g) + 1]; var soil: Color = f0[0].lerp(f1[0], fmod(g, 1)); var y0 := lerpf(f0[1], f1[1], fmod(g, 1)); var deep := lerpf(f0[2], f1[2], fmod(g, 1))
		for i in RINGS + 1:
			var k := i * SEGS + j; var r := wide * pow(float(i) / RINGS, 1.12); var y := _heights.decode_s16(o + k * 2) / 64.0 - (6.0 if i == RINGS else 0.0)   # いちばん外は、下り斜面でも宙に出ないよう、さらに沈める
			v[k] = Vector3(x * r, y, z * r); var q := rock.lerp(soil, smoothstep(y0 + deep, y0 + 2, y) * .9) * lerpf(.55, 1.45, _heights[o + n * 3 + k] / 255.0); q.a = _heights[o + n * 2 + k] / 255.0; c[k] = q
			if i == RINGS: continue
			var w := i * SEGS + (j + 1) % SEGS; var t := k * 6
			at[t] = k; at[t + 1] = k + SEGS; at[t + 2] = w; at[t + 3] = w; at[t + 4] = k + SEGS; at[t + 5] = w + SEGS
	var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_COLOR] = c; a[Mesh.ARRAY_INDEX] = at
	var st := SurfaceTool.new(); st.create_from_arrays(a); st.generate_normals()
	var skin := "岩肌" + kind
	if not _made.has(skin):
		var m := Themes.mat(rock, 0, 0, .95, 7); m.set_shader_parameter("vivid", true); _made[skin] = m
		if not fire: m.set_shader_parameter("crag", 1.0); m.set_shader_parameter("ground", load("res://world/ground.png"))
		else: m.set_meta("deep", true)   # 割れ口の色は、頂点の色の平均より濃い溶岩 (cut.gd)
	st.set_material(_made[skin]); var out := st.commit(); out.set_meta("snow", [at, c])
	return Lava.pour(name, out, v, RINGS, SEGS, wide) if Lava.FORMS.has(name) else out

# グランドキャニオン。world/canyon.py が彫った、閉じた一つの立体。谷は、元の地面を掘らずに、台地の中を通る。外のすそだけ、その場所の地面の色へなじませる
static func _canyon(ground: Callable) -> ArrayMesh:
	var b := FileAccess.get_file_as_bytes("res://world/canyon.bin").decompress_dynamic(-1, FileAccess.COMPRESSION_DEFLATE); var n := b.decode_s32(0); var count := b.decode_s32(4); var o := 8
	var v := b.slice(o, o + n * 12).to_vector3_array(); var c := b.slice(o + n * 24, o + n * 40).to_color_array()
	if ground.is_valid():
		var foot := range(25).map(func(q): return ground.call(q * TAU / 24, 100.0))
		for i in n:
			var p := v[i]; var far := Vector2(p.x, p.z).length(); if far < 90 or p.y > 14: continue
			var g := fposmod(atan2(p.z, p.x), TAU) * 24 / TAU; var f0: Array = foot[int(g)]; var f1: Array = foot[int(g) + 1]; var y: float = lerpf(f0[1], f1[1], fmod(g, 1))
			var soil: Color = f0[0].lerp(f1[0], fmod(g, 1)); soil.a = 0; c[i] = c[i].lerp(soil, smoothstep(90, 98, far) * smoothstep(y + 9, y + 1, p.y))
	var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_NORMAL] = b.slice(o + n * 12, o + n * 24).to_vector3_array(); a[Mesh.ARRAY_COLOR] = c; a[Mesh.ARRAY_INDEX] = b.slice(o + n * 40, o + n * 40 + count * 4).to_int32_array()
	var m := Shape.shader("canyon", {"base": Color(.56, .3, .19), "vivid": true, "way": CAVE}); var out := ArrayMesh.new(); out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); out.surface_set_material(0, m); out.set_meta("closed", true)
	out.set_meta("skin", b.slice(o + n * 40 + count * 4)); return out   # 奥の壁で息をする岩肌 (life/breather.gd)
# ハロン湾。world/halong.py が彫った、閉じた一つの立体
static func _karst() -> ArrayMesh:
	var b := FileAccess.get_file_as_bytes("res://world/halong.bin").decompress_dynamic(-1, FileAccess.COMPRESSION_DEFLATE); var n := b.decode_s32(0); var o := 8; var a := []; a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = b.slice(o, o + n * 12).to_vector3_array(); a[Mesh.ARRAY_NORMAL] = b.slice(o + n * 12, o + n * 24).to_vector3_array(); a[Mesh.ARRAY_COLOR] = b.slice(o + n * 24, o + n * 40).to_color_array(); a[Mesh.ARRAY_INDEX] = b.slice(o + n * 40, o + n * 40 + b.decode_s32(4) * 4).to_int32_array()
	var out := Cut.mesh([[a, Shape.shader("karst", {"vivid": true, "base": Color(.46, .44, .4)})]], true); out.set_meta("closed", true); out.set_meta("leaf", [a[Mesh.ARRAY_INDEX], a[Mesh.ARRAY_COLOR]]); return out
# その根もとの洞窟。奥は光の街 (lumen.gd) へ続く。halong.py の WAY に合わせる
const HALONG: Array[Vector4] = [Vector4(-41, 3.6, 47, 8), Vector4(-33, 3, 38, 6), Vector4(-24, 2.7, 29, 4.3), Vector4(-17, 2.5, 17, 4.1), Vector4(-7, 2.4, 9, 4), Vector4(-3, 2.3, -4, 4.1), Vector4(4, 2.3, -14, 4.3), Vector4(12, 2.3, -30, 4.3)]
# グランドキャニオンの奥の洞窟。入口から奥へ [中心, 半径] (cave.gd)。canyon.py の WAY と HALL に合わせ、彫った空洞より少し大きく取る
const CAVE: Array[Vector4] = [Vector4(-13, 5.3, -7, 5), Vector4(-11, 5.3, -18, 5.2), Vector4(-18, 5.4, -28, 5.2), Vector4(-21, 5.8, -36, 6), Vector4(-21, 6.5, -41, 8), Vector4(-21, 6.5, -46, 17), Vector4(-21, 6.5, -50, 20)]

# --- 立つ面 (footing.gd が尋ねる) --- l は節の座標で、足もとの面に当たった所
static func kind_of(n: Node3D) -> String: var i := SITES.find_custom(func(s): return s[0] == n.get_meta("name")); return SITES[i][3] if i >= 0 else ""   # 地球のほかの星の異物には、種類がない
# 湯に浸かる分だけ、足の高さを上げ下げする。石灰棚の湯には胸まで、熱水泉には膝まで
static func wet(kind: String, l: Vector3) -> float:
	if kind == "熱水泉": return -.45 * smoothstep(26.0, 14.0, Vector2(l.x, l.z).length())
	if kind != "石灰棚": return 0.0
	for i in 7:
		var level := i * 5.0 + 1.1; if absf(l.y - i * 5.0) < .05 and Vector2(l.x - i * 5.0, l.z).length() < 58.5 - i * 7.5: return level - .7 - l.y
	return 0.0
# 足音 (sound.gd の steps の名)。hit は当たった三角形
static func tread(kind: String, m: Mesh, hit: Dictionary, skin: ShaderMaterial) -> String:
	if m.has_meta("snow"): var s: Array = m.get_meta("snow"); return "snow" if s[1][s[0][hit.face_index * 3]].a > .5 else "stone"
	if wet(kind, hit.position) != 0: return "water"
	if m.has_meta("leaf"): var s: Array = m.get_meta("leaf"); return "grass" if s[1][s[0][hit.face_index * 3]].a > .75 else "stone"   # 棚と頂の木々
	return {"氷河": "snow", "砂丘": "soil", "巨木の森": "soil"}.get(kind, "stone")

static func mesh(kind: String, name := "", ground := Callable()) -> ArrayMesh:   # ground: 向きごとの、裾の地面の色 / name: 火山と高峰は、名前ごとに形が違う (省くと、その種類の最初の一つ)
	if kind in ["火山", "高峰"]:
		if name == "": name = SITES.filter(func(s): return s[3] == kind)[0][0]
		if not _made.has(name): _made[name] = Lava.mesh(name) if Lava.FORMS.has(name) and ResourceLoader.exists(Lava.baked(name)) else _carved(kind, name, ground)
		return _made[name]
	if kind == "一枚岩" and name == "ヨセミテ":
		if not _made.has(name): _made[name] = Shape.merge([_monolith(name)])
		return _made[name]
	if name == "グランドキャニオン" or kind == "卓状台地" and name == "":
		if not _made.has(kind): _made[kind] = _canyon(ground)
		return _made[kind]
	if _made.has(kind): return _made[kind]
	var rock := func(c: Color) -> Material: return Themes.mat(c, 0, 0, .95, 7)
	var grey: Material = rock.call(Color(.33, .31, .29)); var snow := Themes.mat(Color(.92, .95, 1), 0, 0, .6, 9)
	var r := RandomNumberGenerator.new(); r.seed = kind.hash()
	var spot := func(far: float) -> Vector3: var a := r.randf() * TAU; return Vector3(cos(a), 0, sin(a)) * sqrt(r.randf()) * far
	var parts := []
	match kind:
		"一枚岩":   # 平原にただ一つ盛り上がる、赤い岩
			parts = [_monolith()]
		"海の奇岩": _made[kind] = _karst(); return _made[kind]
		"石柱林":   # 細く高い岩の柱が林のように立つ
			for i in 16:
				var at: Vector3 = spot.call(62); var w := r.randf_range(8, 14); var h := r.randf_range(50, 115)
				var pillar := func(u: float, n: float) -> float: return h * pow(1 - u, .3) * (1 + .12 * n) + 30 * u * u - 25 * u
				parts.append(_mound(w, pillar, grey, i, at, 12))   # 根もとまで切り立つ
		"滝": return Falls.of(name).rock()   # 水は Falls.dress が付ける
		"石灰棚": _made[kind] = Pamukkale.mesh(); return _made[kind]   # 白い石灰の棚が段々に重なり、棚ごとに青い湯をたたえる丘。中に空洞がある
		"熱水泉":   # 中心は深い青、縁へ緑・黄・橙と色の帯が乱れながら広がる泉。まわりは白く乾いた湯の華の、低い丘
			parts.append(_mound(72, func(u, w): return 2.5 * smoothstep(.45, .8, u) * (1 + .3 * w) + 30 * u * u * smoothstep(1.0, .86, u), Shape.shader("spring"), 6, Vector3.ZERO, 40))
		"氷河": return Grotto.mesh()
		"珊瑚礁":   # 浅い海に、色とりどりの珊瑚が輪になって水面へ顔を出す。輪の中は明るい礁湖
			parts.append(Themes.C(70, 82, 6, 0, -7, 0, Themes.mat(Color(.78, .8, .68), 0, 0, .8, 0), 30)); var lagoon := Themes.mat(Color(.3, .8, .78), 0, 0, .1, 9); lagoon.set_meta("water", true); parts.append(Themes.C(46, 46, .5, 0, -.9, 0, lagoon, 30))   # 水は割れない (breakage.gd)
			var cols := [Color(.9, .45, .5), Color(.95, .6, .25), Color(.6, .35, .75), Color(.92, .88, .8), Color(.3, .7, .6)]
			for i in 34:
				var a := i * TAU / 34 + r.randfn() * .05; var d := r.randf_range(47, 66); var w := r.randf_range(3, 7)
				parts.append(Shape.blob(w, w * r.randf_range(.4, .8), w, cos(a) * d, r.randf_range(-1.6, .2), sin(a) * d, Themes.mat(cols[i % cols.size()], 0, 0, .7, 0)))
		"巨木の森": _made[kind] = Redwoods.mesh(); return _made[kind]
		"柱状節理":   # 六角の黒い石柱が、段々に敷きつめられている
			var basalt: Material = rock.call(Color(.13, .13, .14))
			for q in range(-9, 10): for s in range(-9, 10):
				var at := Vector3(q * 5.2 + s * 2.6, 0, s * 4.5)
				if at.length() < 46: parts.append(Themes.C(3.02, 3.02, 22 + 20 * smoothstep(40.0, -30.0, at.x) + r.randf() * 3, at.x, -22, at.z, basalt, 6))
		"砂丘":   # 風に削られた、稜の立つ大きな砂の山が連なる
			var sand := Themes.mat(Color(.66, .49, .30), 0, 0, .95, 14); sand.set_meta("sand", true)   # 角ばって割れず、なめらかに崩れる (breakage.gd)
			for i in 6:
				var at: Vector3 = spot.call(85)
				parts.append(_mound(r.randf_range(50, 75), func(u, w): return 26 * pow(1 - u, .9) * (1 + .15 * w), sand, i, at))
	_made[kind] = Shape.merge(parts)
	return _made[kind]

# 高い所ほど外へ開き、どの場所でも、縦の線が星の中心を向くようにする。そうしないと、端に立つ高い木や氷の塔は、立つ人から見て覆いかぶさる
static func _upright(m: ArrayMesh) -> ArrayMesh:
	var out := ArrayMesh.new()
	for i in m.get_surface_count():
		var a := m.surface_get_arrays(i); var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		for k in v.size(): var wide := 1 + v[k].y / 4000; v[k].x *= wide; v[k].z *= wide   # 地球の半径
		a[Mesh.ARRAY_VERTEX] = v; out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); out.surface_set_material(i, m.surface_get_material(i))
	return out

# 赤い一枚岩。なだらかな頂から壁へ、雨の流れた浅い溝が縦に下りる。溝は内へだけ彫り、外まわりと高さは変えない。地層の帯は surface.gdshader の strata
static func _monolith(granite := "") -> Array:   # granite: 灰色の花こう岩の名。頂を丸くし、溝を浅く、地層の帯をなくす
	const RINGS := 26; const SEGS := 215
	var n := FastNoiseLite.new(); n.seed = 7 + granite.length(); n.frequency = 1.3; n.fractal_octaves = 4; var cut := FastNoiseLite.new(); cut.seed = 3 + granite.length(); cut.frequency = 1; cut.fractal_octaves = 2
	var v := PackedVector3Array(); var c := PackedColorArray(); var at := PackedInt32Array()
	for i in RINGS + 1:
		var u := float(i) / RINGS; var wall := smoothstep(.5, .78, u)
		for j in SEGS:
			var q := Vector3(cos(TAU * j / SEGS), 0, sin(TAU * j / SEGS)); var y := 46 * smoothstep(1.0, .7, u) * (1 + .24 * n.get_noise_3dv(q * u * 1.6)) - 30 * u * u
			if granite != "": y = 81.97 * (1 - pow(u, 2.7)) - 30 + 7 * n.get_noise_3dv(q * u * 1.1) * smoothstep(.2, .6, u) * smoothstep(1.0, .8, u)
			var g := pow(1 - minf(absf(cut.get_noise_3dv(q * 7 + Vector3.UP * u * .5)) * 3.2, 1), 1.5) * wall   # 溝の底で 1
			v.append(q * Vector3(1, 1, .6) * (110 * u - (1.5 if granite != "" else 5.5) * g) + Vector3.UP * y); c.append(Color((Color(.44, .43, .41) if granite != "" else Color(.5, .25, .14)) * (1 - (.22 if granite != "" else .45) * g), 0))
			if i == RINGS: continue
			var k := i * SEGS + j; var w := i * SEGS + (j + 1) % SEGS; at.append_array([k, k + SEGS, w, w, k + SEGS, w + SEGS])
	var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_COLOR] = c; a[Mesh.ARRAY_INDEX] = at
	var st := SurfaceTool.new(); st.create_from_arrays(a); st.generate_normals()
	var m := Themes.mat(Color(.5, .25, .14), 0, 0, .95, 7); m.set_shader_parameter("vivid", true); m.set_shader_parameter("strata", 0.0 if granite != "" else 1.0)
	if granite != "": m.set_shader_parameter("crag", .5); m.set_shader_parameter("ground", load("res://world/ground.png"))
	return [st.commit(), Transform3D(), m]
