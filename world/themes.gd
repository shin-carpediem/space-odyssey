class_name Themes
# 世界観ごとの色・街並み・住人・乗り物。1テーマ = INFO の1項目 + build() の1分岐。
const CELL := 34.0        # 街区の一辺(terrain.gdshader の道路と一致させること)
const INFO := {
	"earth": {"jp": "地球 ・ 現代文明", "type": "terra", "road": Color(.16, .17, .19), "glow": 0.0, "skin": Color(.85, .65, .5), "cloth": Color(.2, .35, .7),
		"lines": ["おかえりなさい!空の旅はどうだった?", "あの大きな鳥、君を乗せてきたの?すごいなあ。", "月に古い石碑があるって、ニュースで見たよ。", "どこへ行っても、帰る場所は地球さ。"]},
	"future": {"jp": "近未来都市", "type": "terra", "road": Color(.75, .8, .85), "glow": .8, "line": Color(.2, .8, 1), "skin": Color(.9, .75, .65), "cloth": Color(.9, .95, 1),
		"lines": ["ようこそ。この街では渋滞も争いも300年前に終わりました。", "空の車は、考えるだけで行き先へ向かうんですよ。", "わたしたちの祖先も、青い星から来たそうです。"]},
	"cyber": {"jp": "電脳ネオン街", "type": "desert", "road": Color(.05, .05, .08), "glow": 1.6, "line": Color(1, .1, .7), "skin": Color(.75, .6, .6), "cloth": Color(.12, .1, .2),
		"over": {"cols": [Color(.12, .11, .18), Color(.16, .13, .24), Color(.3, .22, .4), Color(.1, .09, .14)], "atmo": Color(.42, .2, .7), "clouds": .45, "tree": -1},
		"lines": ["……見ない顔だな。あの鳥、どこで手なずけた。", "ここじゃ記憶だって売り物さ。", "ネオンが消えた夜は一度もない。だから誰も星を知らない。"]},
	"steam": {"jp": "蒸気機関の街", "type": "desert", "road": Color(.25, .2, .17), "glow": 0.0, "skin": Color(.85, .66, .52), "cloth": Color(.35, .22, .12),
		"over": {"cols": [Color(.42, .36, .27), Color(.34, .33, .2), Color(.6, .55, .48), Color(.3, .25, .21)], "atmo": Color(.75, .6, .42), "clouds": .6, "tree": 2, "leaf": Color(.35, .33, .13)},
		"lines": ["圧力よし、歯車よし!今日も街は動いとる!", "あんたの鳥、石炭はどこにくべるんだ?", "飛行船の終点は雲の上。その先は、あんたらの領分だ。"]},
	"crystal": {"jp": "水晶の聖域", "type": "exotic",
		"over": {"cols": [Color(.55, .6, .8), Color(.36, .4, .66), Color(.85, .88, 1), Color(.28, .26, .5)], "atmo": Color(.5, .45, .95), "tree": -1, "clouds": .15, "gem": 1}}}

# 地球のほかの星に街が建つ、敷地の番号 (Planet.lots の計画の番号)。ここにない文明は街なし
const TOWNS := {"future": [1], "cyber": [1], "steam": [0]}

# 地球と違う理屈でできた大地と空の番号 (shaders/alien.gdshaderinc、sky.gdshader の omen)。ここにない星は、土と石のまま
const LOOK := {"future": 1, "cyber": 2, "steam": 4, "crystal": 7}

# 街の名。文明ごとの頭と尾を組み合わせる。一つの星の中では重ならず、星系が違えば組み合わせがずれる
const CITY := {
	"future": ["白澄翔蒼風暁遥清", "環原台橋園帆路庭"], "cyber": ["紫宵影玻燐黒桃霓", "街線溝窓塔巷灯層"], "steam": ["煤錆釜鉄銅霧鋲汽", "坂町谷丘埠辻場堀"]}
static func city_name(theme: String, i: int, sys_id: int) -> String:
	return CITY[theme][0][i % 8] + CITY[theme][1][(i * 3 + i / 8 + sys_id) % 8]

static func mat(c: Color, emit := 0.0, metal := 0.0, rough := .85, kind := -1) -> ShaderMaterial:
	# 質感(surface.gdshader の kind)は指定がなければ色と光沢から推定する
	if kind < 0:
		if metal > 0: kind = 8 if rough < .36 else 4
		elif emit > 0 or rough < .5: kind = 9
		elif c.s > .4 and c.v < .5 and c.h > .015 and c.h < .13: kind = 1
		else: kind = 0
	return Shape.shader("surface", {"base": c, "emit": emit, "metal": metal, "rough": rough, "kind": kind})

# 同じ色で質感だけ変えた材質。結合時にまとまるよう元の材質に覚えさせる
static func skin(m: Material, kind: int) -> Material:
	if not m is ShaderMaterial or m.get_shader_parameter("kind") == null: return m
	var k := "skin%d" % kind
	if not m.has_meta(k):
		var o := Shape.shader("surface")
		for q in ["base", "emit", "metal", "rough"]: o.set_shader_parameter(q, m.get_shader_parameter(q))
		o.set_shader_parameter("kind", kind)
		m.set_meta(k, o)
	return m.get_meta(k)

static var _two: Shader
static func two_sided(m: ShaderMaterial) -> void:
	if _two == null:
		_two = Shader.new()
		_two.code = m.shader.code.replace("render_mode cull_back;", "render_mode cull_disabled;").replace('#include "', '#include "res://shaders/')
	m.shader = _two

static func glass(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c; m.metallic = .3; m.roughness = .08
	m.emission_enabled = true; m.emission = c; m.emission_energy_multiplier = .15
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m

static func win(base: Color, lit: Color, rate := .4, energy := 1.0, cell := Vector2(2.2, 3.2)) -> ShaderMaterial:
	return Shape.shader("building", {"base": base, "lit": lit, "lit_rate": rate, "energy": energy, "cell": cell})

# 部品: x,z=中心 y=底面。rot はオイラー角
static func _p(m: Mesh, h: float, x: float, y: float, z: float, ma: Material, rot: Vector3) -> Array:
	return [m, Transform3D(Basis.from_euler(rot), Vector3(x, y + h / 2, z)), ma]
static func B(w: float, h: float, d: float, x: float, y: float, z: float, m: Material, rot := Vector3.ZERO) -> Array:
	var b := BoxMesh.new(); b.size = Vector3(w, h, d)
	return _p(b, h, x, y, z, m, rot)
static func C(top: float, bottom: float, h: float, x: float, y: float, z: float, m: Material, seg := 12, rot := Vector3.ZERO) -> Array:
	return _p(Shape.cyl(top, bottom, h, seg), h, x, y, z, m, rot)
static func S(r: float, h: float, x: float, y: float, z: float, m: Material, seg := 16) -> Array:
	return _p(Shape.ball(r, h, seg), h, x, y, z, m, Vector3.ZERO)
static func roof(w: float, h: float, d: float, x: float, y: float, z: float, m: Material) -> Array:
	var b := PrismMesh.new(); b.size = Vector3(w, h, d)
	return _p(b, h, x, y, z, skin(m, 2), Vector3.ZERO)
static func pyr(w: float, h: float, x: float, y: float, z: float, m: Material, top := 0.0) -> Array:
	var base = m.get_shader_parameter("base") if m is ShaderMaterial else null
	return C(top * .7071, w * .7071, h, x, y, z, skin(m, 2 if base is Color and base.v < .4 else 3), 4, Vector3(0, PI / 4, 0))
static func ring(r: float, t: float, x: float, y: float, z: float, m: Material, rot := Vector3.ZERO) -> Array:
	var o := TorusMesh.new(); o.inner_radius = r - t; o.outer_radius = r + t; o.rings = 32; o.ring_segments = 8
	return _p(o, 0, x, y, z, m, rot)

# 部品に、材質の印を頂点の色の赤で付ける。緑と青には、軸のまわりの向きを入れる (shaders/shell.gdshader)。bend で頂点を動かし、斜めに切る・割る
static func dye(part: Array, mark: float, bend := Callable(), deep := 0.0) -> Array:
	var arr: Array = part[0].get_mesh_arrays(); var pts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]; var col := PackedColorArray(); var box: AABB = part[0].get_aabb(); var far := box.size.length() * .5
	for i in pts.size():
		var v := pts[i]; col.append(Color(mark + deep * (1 - (v.z - box.position.z) / box.size.z), .5 + v.x / far * .5, .5 + v.z / far * .5))   # deep: 奥の端で足す印
		if bend.is_valid(): pts[i] = bend.call(v)
	arr[Mesh.ARRAY_VERTEX] = pts; arr[Mesh.ARRAY_COLOR] = col
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr); return [m, part[1], part[2]]
# 岩の口: 傾いた岩の柱と、かぶさる岩に囲まれた、奥行きのある穴。光は突き当たりの脇からもれ、奥の壁ほど明るい。z は口の先
static func _mouth(m: Material, z: float) -> Array:
	var o := [dye(C(.75, 1.6, 9.0, -2.0, -5, z - 1.6, m, 6, Vector3(-.10, .4, -.08)), 0), dye(C(.6, 1.5, 8.8, 2.0, -5, z - 1.7, m, 5, Vector3(-.08, .9, .10)), 0), dye(C(.9, 1.0, 5.6, 0, .75, z - 1.7, m, 6, Vector3(0, 0, PI / 2 + .05)), 0)]
	for x in [-2.05, 2.05]: o.append(dye(B(1.2, 8.6, 5.6, x, -5, z - 3.7, m), 0))   # 口の脇と上は、切り株まで岩でふさぐ。でないと、光る奥の壁が外から見える
	return o + [dye(B(5.3, 1.5, 5.6, 0, 3.1, z - 3.7, m, Vector3(.10, 0, -.05)), 0),
		dye(B(.3, 4.2, 3.2, -1.35, -1, z - 2.7, m), .27, Callable(), .2), dye(B(.3, 4.2, 3.2, 1.35, -1, z - 2.7, m), .27, Callable(), .12), dye(B(3, .3, 3.2, 0, 2.95, z - 2.7, m), .27, Callable(), .14), dye(B(2.8, 4.1, 3.6, 0, -4.03, z - 2.5, m), .27, Callable(), .18),
		dye(B(3, 4.2, .3, 0, -1, z - 4.2, m), .36), dye(B(.7, 2.9, .2, -.85, 0, z - 4.0, m), .5)]
# 浮く塔: 半径 r、高さ top、cuts 個に切れて shift ずつ横へずれる。岩は高さ rock まで、塔の底は floor_ から、切れ目のすき間は gap
# way: 0 玉を連ねた形 / 1 縦に長い / 2 斜めに切れた / 3 縦に割れて片側がずれた。戻り値は kinds の一項目 (岩だけの半径と、塔の底の高さを添える)
static func _float(m: Material, way: int, r: float, top: float, cuts: int, shift: float, rock: float, floor_: float, gap: float, luck: int) -> Array:
	var rng := RandomNumberGenerator.new(); rng.seed = luck * 97 + 5; var foot := r * .5; var o := [dye(C(foot * .62, foot * 1.05, rock + 2, 0, -2, 0, m, 11), 0), dye(C(foot * 1.05, foot * 1.7, Town.PLINTH, 0, -1.9 - Town.PLINTH, 0, m, 9), 0)] + _mouth(m, foot * .98 + 4.0)
	var y := floor_; var part := []; var sum := 0.0
	for i in cuts: part.append(rng.randf_range(.6, 1.5) * (1.5 if i == 0 else 1.0)); sum += part[i]
	for i in cuts:
		var h: float = (top - floor_ - gap * (cuts - 1)) * part[i] / sum; var u := i / float(cuts); var a := rng.randf() * TAU; var out := r * shift * minf(i, 1); var x := cos(a) * out; var z := sin(a) * out
		var wide: float = r * ([.92, .50, .80, .86][way] * lerpf(1, .55, u) * rng.randf_range(.85, 1.05)); var seg: int = [20, 7, 12, 9][(luck + i) % 4]; var low: float = h * [.34, .22, .16, .20][way]; var tip: float = wide * [[.8, .55, .92, .85][way], [.28, .16, .78, .60][way]][int(i == cuts - 1)]
		var slim := Basis(Vector3.UP, rng.randf() * TAU) * Basis.from_scale(Vector3(1, 1, [.92, .85, .55, .75][way])); var slope: float = [0.0, .5, rng.randf_range(.9, 1.5), .35][way]; var sides: Array = [-1.0, 1.0] if way == 3 else [0.0]
		for side: float in sides:   # 割れた塔は、半分ずつ作って、片側を落とす
			var half := func(v: Vector3) -> Vector3: return v if side == 0 else Vector3(minf(v.x, 0) if side < 0 else maxf(v.x, 0), v.y, v.z)
			var over := func(v: Vector3) -> Vector3: v = half.call(v); return v + Vector3.UP * (v.x * slope * float(v.y > 0))   # 上の口を斜めに切る
			var at := Transform3D(slim, Vector3(x, 0, z)) * Transform3D(Basis(), Vector3(side * r * .07, side * h * .11 + (h * .11 if side else 0.0), side * r * .05))
			for q in [[C(wide, wide * [.5, .22, .62, .5][way], low, 0, y, 0, m, seg), half], [C(tip, wide, h - low, 0, y + low, 0, m, seg), over]]: var p := dye(q[0], 1, q[1]); p[1] = at * p[1]; o.append(p)
		if way == 3: o.append(dye(C(wide * .10, wide * .10, h * .7, x, y + h * .15, z, m, 6), .5))   # 割れ目の奥の光
		if i > 0: o.append(dye(C(wide * .13, wide * .13, gap + 2, x * .5, y - gap - 1, z * .5, m, 6), .5))   # 切れ目に見える光の芯
		y += h + gap
	return [o, r, top, false, foot * 1.05, floor_]

# 戻り値: centers/kinds = [parts, 衝突半径, 高さ, 一つきりの形か (省くと、組み替えた形も作る), 浮く塔の岩の半径, 底の高さ], movers = [parts, 数, 最小半径, 最大半径, 高度, 速度]
static func build(t: String) -> Dictionary:
	var ce := []; var k := []; var mv := []
	match t:
		"earth":
			var gr := win(Color(.45, .5, .56), Color(1, .85, .6), .35, .7)
			var br := win(Color(.62, .5, .42), Color(1, .8, .5), .35, .6); gr.set_shader_parameter("vary", 1.0)
			var wh := mat(Color(.88, .87, .84)); var red := mat(Color(.85, .22, .1)); var iron := mat(Color(.36, .28, .22), 0, .3)
			var gre := mat(Color(.3, .55, .48)); var tile := mat(Color(.35, .22, .2)); var sand := mat(Color(.8, .66, .42)); var car := mat(Color(.8, .1, .1), 0, .4, .3)
			var home := win(Color(.86, .84, .8), Color(1, .85, .6), .3, .6, Vector2(2.5, 2.45)); home.set_shader_parameter("shop", 0.0)
			var con := mat(Color(.5, .5, .48)); var unit := mat(Color(.62, .64, .66), 0, .4, .5)
			var top := func(w: float, d: float, y: float) -> Array:   # 屋上: ふちの立ち上がり、室外機の列、給水塔
				return [B(w, 1.1, .4, 0, y, d / 2 - .2, con), B(w, 1.1, .4, 0, y, .2 - d / 2, con), B(.4, 1.1, d, w / 2 - .2, y, 0, con), B(.4, 1.1, d, .2 - w / 2, y, 0, con),
					B(1.6, 1.2, 1.1, -w * .28, y, -d * .25, unit), B(1.6, 1.2, 1.1, -w * .28, y, -d * .25 + 1.6, unit), B(1.6, 1.2, 1.1, -w * .28, y, -d * .25 + 3.2, unit),
					C(1.3, 1.3, 2.4, w * .22, y + 1.2, -d * .28, con, 14), B(.2, 1.2, .2, w * .22 - .8, y, -d * .28, iron), B(.2, 1.2, .2, w * .22 + .8, y, -d * .28, iron)]
			var lattice := func(h0: float, y0: float, h1: float, y1: float, n: int, r: float, m: Material) -> Array:   # 鉄骨の塔身: 四隅の柱を、水平材と筋交いでつなぐ
				var o := []; m = skin(m, 9)   # 塗装した鋼材
				for i in n:
					var ka := i / float(n); var kb := (i + 1) / float(n)
					for j in 4:
						var ca := Vector3(lerpf(h0, h1, ka), lerpf(y0, y1, ka), lerpf(h0, h1, ka)).rotated(Vector3.UP, j * PI / 2); var cb := Vector3(lerpf(h0, h1, kb), lerpf(y0, y1, kb), lerpf(h0, h1, kb)).rotated(Vector3.UP, j * PI / 2)
						var na := ca.rotated(Vector3.UP, PI / 2); var nb := cb.rotated(Vector3.UP, PI / 2)
						o.append_array([Shape.bone(ca, cb, r, r, m), Shape.bone(cb, nb, r * .6, r * .6, m), Shape.bone(ca, nb, r * .45, r * .45, m), Shape.bone(na, cb, r * .45, r * .45, m)])
				return o
			var tower := func(a: Material, b: Material) -> Array:
				return lattice.call(17.0, -1.0, 5.5, 45.0, 4, .75, a) + lattice.call(4.5, 46.0, .8, 112.0, 8, .32, a) + [B(20, 2, 20, 0, 24, 0, b), B(12, 4, 12, 0, 44, 0, b), B(6, 3, 6, 0, 82, 0, b), C(.2, .8, 24, 0, 108, 0, b)]
			ce = [[tower.call(red, wh), 17, 130], [[B(30, 60, 24, 0, -1, 0, gr), B(22, 45, 18, 0, 59, 0, gr), B(13, 25, 11, 0, 104, 0, gr), C(.3, 2, 28, 0, 129, 0, iron)], 18, 155],
				[[pyr(80, 52, 0, -1, 0, sand), pyr(34, 23, 46, -1, 40, sand)], 32, 45], [tower.call(iron, iron), 17, 130],
				[[pyr(36, 22, 0, -1, 0, mat(Color(.35, .4, .28)), 14), C(1.8, 3, 26, 0, 20, 0, wh), B(27, 3, 2.6, 0, 38, 0, wh), S(2.2, 5, 0, 46, 0, wh)], 16, 50],
				[[B(60, 5, 36, 0, -1, 0, sand)] + range(5).map(func(i): return S(9 - i, 38 - i * 5, -20 + i * 10, -8, 0, wh)), 28, 22]]
			k = [[[B(16, 42, 16, 0, -1, 0, gr), B(6, 3, 6, 2, 41, 2, iron)] + top.call(16, 16, 41), 11, 44], [[B(20, 24, 14, 0, -1, 0, br), B(5, 2, 4, 4, 23, 0, iron)] + top.call(20, 14, 23), 11, 26],
				[[B(10, 6, 9, 0, -1, 0, home), roof(12, 4, 10, 0, 5, 0, tile), B(2, 3, .3, 0, 0, 4.6, iron)], 7, 9],
				[[B(6, .5, 1.5, 0, 0, 0, iron)] + Flora.at(Flora.broad(Color(.13, .34, .1), 1), -6, 5) + Flora.at(Flora.broad(Color(.2, .4, .12), 2), 7, -5), 0, 5]]
			mv = [[[C(.6, 1.6, 24, 0, -1.6, 0, wh, 12, Vector3(-PI / 2, 0, 0)), B(30, .4, 4, 0, 0, 1, wh), B(9, .3, 2.5, 0, 0, 11, wh), B(.4, 5, 3, 0, 0, 11, red)], 2, 500, 800, 190, 70.0]]
			k += [[[B(22, 7, 10, 0, -1, 0, br), C(5, 5, 22, 0, -5, 0, gre, 16, Vector3(0, 0, PI / 2)), B(24, .5, 4, 0, 3.6, 7, con), B(.3, 4.6, .3, -10, -1, 8.6, iron), B(.3, 4.6, .3, 0, -1, 8.6, iron), B(.3, 4.6, .3, 10, -1, 8.6, iron), B(3.4, 15, 3.4, -9, -1, -3.4, br), pyr(4.4, 3.5, -9, 14, -3.4, gre), C(1.2, 1.2, .3, -9, 10.5, -1.6, wh, 16, Vector3(PI / 2, 0, 0))], 11, 17, true],   # 駅
				[[B(20, 8, 16, 0, -1, 0, con)] + range(4).map(func(i): return roof(5, 3, 16, -7.5 + i * 5, 7, 0, unit)) + [C(1, 1.4, 24, 7, -1, -10, br), C(1, 1.4, 19, 4, -1, -10, br), C(3, 3, 7, -7, -1, -11.5, wh, 16)], 12, 23, true],   # 工場
				[[B(3, 6.5, 3, -9.5, -1, 0, con), B(3, 6.5, 3, 9.5, -1, 0, con), B(22, .8, 3, 0, 5, 0, con), B(22, 1.1, .15, 0, 5.8, 1.4, iron), B(22, 1.1, .15, 0, 5.8, -1.4, iron), B(1.6, .3, 6, -9.5, 2, 3.5, con, Vector3(.6, 0, 0)), B(1.6, .3, 6, 9.5, 2, -3.5, con, Vector3(-.6, 0, 0))], 0, 7, true],   # 歩道橋
				[[S(8, 16, 0, 2, 0, wh, 20), C(8.3, 8.3, .5, 0, 9.8, 0, iron, 20), B(1.2, .3, 9, 0, 17.6, 0, iron)] + range(4).map(func(i): return C(.45, .45, 9, cos(i * PI / 2 + .8) * 6, -1, sin(i * PI / 2 + .8) * 6, iron)), 8, 18, true]]   # 球形タンク
			var lampm := mat(Color(1, .9, .6), 2.0)
			k += [[range(4).map(func(i): return C(.3, .3, 14, (i % 2 * 2 - 1) * 3.4, -1, (i / 2 * 2 - 1) * 3.4, iron)) + [C(5, 5, 6, 0, 12.6, 0, wh, 16), C(0, 5.5, 3, 0, 18.6, 0, red, 16), C(.45, .45, 14, 0, -1, 0, iron), ring(5.1, .2, 0, 15.6, 0, iron), B(7.2, .25, .25, 0, 6, 3.4, iron), B(7.2, .25, .25, 0, 6, -3.4, iron), B(.25, .25, 7.2, 3.4, 6, 0, iron), B(.25, .25, 7.2, -3.4, 6, 0, iron)], 5, 22, true],   # 給水塔
				[[ring(10, .3, 0, 12, 0, wh, Vector3(PI / 2, 0, 0)), ring(9, .15, 0, 12, 0, wh, Vector3(PI / 2, 0, 0)), C(.9, .9, 2.6, 0, 10.7, 0, red, 12, Vector3(PI / 2, 0, 0)), B(9, .6, 5, 0, -.4, 0, con)] + range(4).map(func(i): return B(.2, 20, .2, 0, 2, 0, wh, Vector3(0, 0, i * PI / 4))) + range(8).map(func(i): return B(1.7, 1.7, 1.7, cos(i * PI / 4) * 10, 10.2 + sin(i * PI / 4) * 10, 0, [red, gre, sand, car][i % 4])) + [-1, 1].map(func(s): return B(.5, 14, .5, s * 3, -1.4, 1.5, iron, Vector3(0, 0, s * .42))) + [-1, 1].map(func(s): return B(.5, 14, .5, s * 3, -1.4, -1.5, iron, Vector3(0, 0, s * .42))), 4, 23, true],   # 観覧車
				[[ring(8.4, 2.6, 0, 1.4, 0, con), ring(8.4, 1.6, 0, 3.2, 0, wh), C(6.2, 6.2, .3, 0, 0, 0, gre, 24), B(8, .3, .2, 0, .05, 0, wh)] + range(4).map(func(i): return B(.4, 14, .4, cos(i * PI / 2 + .8) * 10.4, -1, sin(i * PI / 2 + .8) * 10.4, iron)) + range(4).map(func(i): return B(2.6, 1.6, .5, cos(i * PI / 2 + .8) * 10.2, 12.6, sin(i * PI / 2 + .8) * 10.2, lampm, Vector3(0, -i * PI / 2 - .8 + PI / 2, 0))), 11, 14, true],   # 競技場
				[[C(2.2, 3.4, 22, 0, -1, 0, wh, 16), C(2.92, 3.12, 3.4, 0, 6, 0, red, 16), C(2.5, 2.68, 3, 0, 14, 0, red, 16), C(3.3, 3.3, .5, 0, 21, 0, iron, 16), C(1.6, 1.6, 2.6, 0, 21.5, 0, lampm, 12), C(0, 2.3, 2.2, 0, 24.1, 0, red, 16), B(6, 4.5, 5, 5, -1, 0, wh), roof(7, 2.4, 6, 5, 3.5, 0, tile)], 6, 26, true],   # 灯台
				[[C(.5, 1.0, 27, 0, -1, 0, wh, 12), B(1.5, 1.5, 4.4, 0, 25.4, -.4, wh), S(.9, 1.8, 0, 25.2, -3.2, wh, 10)] + range(3).map(func(i): return B(.9, 11, .22, -sin(i * TAU / 3 + .3) * 5.5, 20.6 + cos(i * TAU / 3 + .3) * 5.5, -3.2, wh, Vector3(0, 0, i * TAU / 3 + .3))), 1, 37, true],   # 風の発電塔
				[range(5).map(func(i): return B(20, .5, 14, 0, -1 + i * 3, 0, con)) + range(5).map(func(i): return B(20, 1, .25, 0, -.5 + i * 3, 6.9, wh)) + range(8).map(func(i): return B(.8, 12.5, .8, (i % 4 - 1.5) * 6.2, -1, (i / 4 * 2 - 1) * 6.4, con)) + range(6).map(func(i): return B(1.8, 1.3, 4, (i % 3 - 1) * 5.5 + (i / 3) * 1.5, 2.5 + (i / 3) * 6, 2.5, [car, wh, gre][i % 3])) + [B(3.4, 14.5, 3.4, -8.3, -1, -5.3, br)], 11, 14, true]]   # 立体駐車場
		"future":
			# 火星: 赤い岩の切り株の上に、途中で切れた白い殻の塔が、触れずに浮く。岩の口から、住人が出入りする
			var w := Shape.shader("shell"); var wh := mat(Color(.92, .95, 1), 0, .2, .3); var cy := mat(Color(.2, .8, 1), 2.0)
			ce = [_float(w, 2, 15, 175, 4, .34, 14, 40, 9, 3)]
			k = [_float(w, 1, 9, 92, 1, 0, 5, 17, 4.5, 1), _float(w, 2, 9, 48, 2, .30, 5, 27, 4, 2),
				[[S(11, 16, 0, -8, 0, glass(Color(.5, .85, 1, .35)), 24), ] + Flora.at(Flora.broad(Color(.13, .42, .16), 6), 1, 1) + Flora.at(Flora.broad(Color(.2, .5, .2), 7), -4, -3) + [dye(C(11.3, 12.5, Town.PLINTH, 0, .4 - Town.PLINTH, 0, w, 20), 0)], 11, 8, false, 0.0, 0.0],   # 硝子の庭。岩の台に載る
				_float(w, 2, 9, 38, 1, 0, 5, 26, 4, 4), _float(w, 3, 11, 43, 1, 0, 4.5, 27, 3.5, 5), _float(w, 3, 10, 58, 2, .28, 5, 18, 5, 6), _float(w, 1, 8, 104, 2, .30, 6, 20, 6, 7), _float(w, 0, 9, 66, 3, .2, 5, 18, 5, 8), _float(w, 2, 10, 72, 2, .34, 6, 19, 6, 9)]
			mv = [[[S(2, 1.8, 0, 0, 0, wh), B(3.4, .3, 6, 0, .5, 0, wh), B(3, .2, .3, 0, .6, 3, mat(Color(1, .3, .2), 3)), B(3, .2, .3, 0, .6, -3, cy)], 40, 50, 260, 55, 28.0]]
			k += [[[S(11, 22, 0, -11, 0, w, 24), ring(11.4, .5, 0, 1.5, 0, cy), C(.25, .25, 9, 0, 10, 0, cy), B(4, 4.5, 1, 0, -1, 10.6, w)], 11, 12, true],   # 円屋根の広間
				[[ring(10, 1.3, 0, 7, 0, wh, Vector3(PI / 2, 0, 0)), ring(7.6, .25, 0, 7, 0, cy, Vector3(PI / 2, 0, 0)), S(1.8, 3.6, 0, 5.2, 0, cy)], 0, 18, true],   # 輪の門
				[[C(1.6, 2.6, 22, 0, -1, 0, w, 12), C(10, 2.5, 4, 0, 20, 0, wh, 24), ring(10, .35, 0, 24.2, 0, cy), S(2, 2, 0, 24, 0, cy, 12)], 3, 26, true]]   # 高い発着台
			var gn := mat(Color(.15, .5, .22)); var wat := mat(Color(.2, .6, .8), .3, .4, .1); var jet := glass(Color(.6, .9, 1, .5))
			k += [[[C(.9, 1.4, 25, 0, -1, 0, wh, 12)] + range(3).map(func(i): return C(8 - i * 1.8, 1.5, 2.2, 0, 6 + i * 7.5, 0, wh, 24)) + range(3).map(func(i): return S(7 - i * 1.8, 3.4, 0, 7.4 + i * 7.5, 0, gn, 16)) + range(3).map(func(i): return ring(8 - i * 1.8, .18, 0, 8.2 + i * 7.5, 0, cy)), 3, 27, true],   # 空の庭の皿
				[range(10).map(func(i): return B(10 - i * .5, 3, 5.5, 0, -1 + i * 3, 0, w, Vector3(0, i * .32, 0))) + [C(.15, .6, 7, 0, 29, 0, cy)] + range(10).map(func(i): return B(10.2 - i * .5, .25, 5.7, 0, 1.8 + i * 3, 0, cy, Vector3(0, i * .32, 0))), 6, 36, true],   # ねじれる塔
				[[S(6.5, 33, 0, -1, 0, w, 24), ring(7.6, .4, 0, 14, 0, cy, Vector3(.35, 0, .2)), ring(5.4, .3, 0, 24, 0, cy, Vector3(-.3, 0, .25)), C(7.5, 8, 1.2, 0, -1, 0, wh, 24)], 7, 32, true],   # しずくの塔
				[[C(.4, .6, 27, 0, -1, 0, wh, 10), ring(4.2, .25, 0, 9, 0, wh), ring(4.2, .25, 0, 25, 0, wh), C(2.4, 3, 3, 0, -1, 0, w, 12), B(8.4, .3, .3, 0, 8.85, 0, wh), B(8.4, .3, .3, 0, 24.85, 0, wh)] + range(3).map(func(i): return B(.3, 16, 2, cos(i * TAU / 3) * 4.2, 9, sin(i * TAU / 3) * 4.2, cy, Vector3(0, -i * TAU / 3 + .5, 0))), 3, 27, true],   # 縦の羽根車
				[[C(10, 10, 1.3, 0, -1, 0, wh, 24), C(9, 9, .2, 0, .25, 0, wat, 24), C(.2, 1.3, 9, 0, .3, 0, jet, 12), S(1.2, 2.4, 0, 8.2, 0, cy, 12)] + range(6).map(func(i): return C(.1, .5, 4, cos(i * TAU / 6) * 5.5, .3, sin(i * TAU / 6) * 5.5, jet, 8)), 0, 10, true]]   # 光の噴水
			for q in k: q[0] = q[0].map(func(p): return dye(p, 1) if p[2] == w and p[0] is PrimitiveMesh else p)   # 白い殻の壁に、光の割れ目を入れる
		"cyber":
			var a := win(Color(.07, .07, .11), Color(.2, .85, 1), .45, 1.6); var b := win(Color(.09, .06, .1), Color(1, .2, .75), .45, 1.6); var dk := mat(Color(.08, .08, .1), 0, .5, .4)
			var pk := mat(Color(1, .08, .6), 3); var cy := mat(Color(.05, .9, 1), 3); var ye := mat(Color(1, .8, .1), 2.5)
			ce = [[[B(34, 95, 34, 0, -1, 0, a), B(24, 50, 24, 0, 94, 0, b), B(35, 2, 35, 0, 60, 0, pk), B(35, 2, 35, 0, 93, 0, cy), B(1, 45, 14, 17.6, 30, 0, pk), C(.3, 1.5, 40, 0, 144, 0, cy)], 23, 170]]
			k = [[[B(17, 72, 17, 0, -1, 0, a), B(.6, 30, 5, 8.8, 25, 3, pk), B(18, 1, 18, 0, 70, 0, cy)], 12, 72], [[B(20, 44, 14, 0, -1, 0, b), B(8, 14, .6, 3, 22, 7.4, cy), C(1, 1, 8, -5, 43, 0, dk)], 11, 46],
				[[B(20, 13, 20, 0, -1, 0, a), B(14, 4, .6, 0, 7, 10.3, ye), B(.6, 9, 3, 10.3, 2, 4, pk), C(2.4, 2.4, 4, 5, 12, 5, dk)], 12, 14], [[B(11, 105, 11, 0, -1, 0, b), B(12, 1, 12, 0, 80, 0, pk), B(12, 1, 12, 0, 60, 0, pk)], 8, 105]]
			mv = [[[B(2.4, 1, 5.4, 0, 0, 0, dk), B(2.5, .2, .3, 0, .4, -2.8, cy), B(2.5, .3, .3, 0, .4, 2.8, pk)], 46, 40, 270, 38, 32.0]]
			k += [[[B(4, 52, 4, 0, -1, 0, dk), B(16, 10, .6, 0, 30, 2.4, pk), B(12, 6, .6, 0, 17, -2.4, cy), B(.6, 14, 8, 2.4, 40, 0, ye), C(.2, .6, 10, 0, 51, 0, cy)], 3, 60, true],   # 看板の塔
				[range(6).map(func(i): return B(9, 4.6, 7, (i % 2) * 5 - 2.5, i * 4.8 - 1, (i % 3) * 2.5 - 2.5, a if i % 2 else b)) + range(6).map(func(i): return B(.5, 4.6, 7.2, (i % 2) * 5 + 2.1, i * 4.8 - 1, (i % 3) * 2.5 - 2.5, [pk, cy, ye][i % 3])), 9, 28, true],   # 積み上げた箱の住まい
				[[C(.6, .9, 18, 0, -1, 0, dk), C(7, .5, 3, 0, 15, 2, dk, 20, Vector3(.7, 0, 0)), S(.7, 1.4, 0, 19, 4.5, cy), B(7, 4, 7, -5, -1, -5, a), B(7.4, .4, 7.4, -5, 3, -5, pk)], 6, 22, true]]   # 大きな受信皿
			var stm := mat(Color(.6, .65, .75))
			k += [[[B(2.4, 12, 2.4, -9, -1, 0, dk), B(2.4, 12, 2.4, 9, -1, 0, dk), B(24, 1, 4.4, 0, 11, 0, dk), B(24, .25, .3, 0, 12, 1.2, cy), B(24, .25, .3, 0, 12, -1.2, cy), B(15, 3.2, 3.2, -2, 12.3, 0, a), B(15.2, .4, 3.4, -2, 13.4, 0, pk), B(1.2, 1.6, 3, -9.8, 13, 0, ye)], 0, 16, true],   # 高架を走る列車
				[[C(5, 8.5, 9, 0, -1, 0, dk, 20), C(6.6, 5, 8, 0, 8, 0, dk, 20), ring(5.2, .3, 0, 8, 0, pk), ring(6.7, .25, 0, 15.8, 0, cy), S(4.4, 5, 0, 15, 0, stm, 12), S(3.4, 5, 2, 18.5, 1, stm, 12)], 9, 23, true],   # 冷却塔
				[range(3).map(func(i): return B(5.4, 3, 4, -7 + i * 7, -1, 0, dk)) + range(3).map(func(i): return B(6, .3, 4.6, -7 + i * 7, 2.9, 2.4, [pk, cy, ye][i], Vector3(.35, 0, 0))) + range(3).map(func(i): return B(4, 1.4, .3, -7 + i * 7, 3.6, -1, [cy, ye, pk][i])) + range(6).map(func(i): return S(.4, .8, -9 + i * 3.6, 2.2, 4.6, [ye, pk][i % 2], 8)), 9, 6, true],   # 屋台の並び
				[[B(5.5, 5, 4.5, -5, -1, -3, dk), B(5.5, 4, 4.5, 4.5, -1, -3, dk), B(5.7, .3, 4.7, -5, 2, -3, ye), B(22, .3, .3, 0, 2.5, 8, dk), B(22, .3, .3, 0, 1.2, 8, dk), B(16.4, .15, .15, 0, 7.6, 3.5, pk)] + range(6).map(func(i): return C(.25, .4, 8 + (i % 2) * 2, -8 + i * 3.2, -1, 3.5, dk)) + range(6).map(func(i): return S(.6, 1.2, -8 + i * 3.2, 7 + (i % 2) * 2, 3.5, cy, 8)) + range(5).map(func(i): return B(.3, 3.6, .3, -10 + i * 5, -1, 8, dk)), 9, 10, true],   # 変電所
				[[B(10, 26, 10, 0, -1, 0, dk), ring(3.8, .45, 0, 17, 5.1, cy, Vector3(PI / 2, 0, 0)), B(10.4, .5, 10.4, 0, 9, 0, pk), B(6, 3, .5, 0, 3, 5.1, ye), C(1.4, 1.4, 3, -2.5, 25, -2, dk), C(1.4, 1.4, 4.5, 2, 25, 1, dk)] + range(3).map(func(i): return B(7, .9, .3, 0, 16.55, 5.2, a, Vector3(0, 0, i * TAU / 6))), 7, 30, true]]   # 大きな換気塔
		"steam":
			var br := win(Color(.45, .22, .15), Color(1, .6, .2), .5, 1.2, Vector2(2.6, 4)); var bs := mat(Color(.8, .55, .22), 0, .85, .3); var ir := mat(Color(.17, .16, .16), 0, .6, .5); var cv := mat(Color(.75, .62, .42)); var sm := Shape.shader("steam")   # 印。湯気の出る所を表し、形には入らない (City.meshes)
			var bo := win(Color(.6, .38, .13), Color(1, .55, .15), .7, 2.2, Vector2(3.2, 4.2)); for q in [["rivet", 1.0], ["shop", 0.0], ["metal", 1.4]]: bo.set_shader_parameter(q[0], q[1])   # 鋲で継いだ真鍮の釜
			var gear := func(r: float, x: float, y: float, z: float) -> Array:
				var o := [ring(r, r * .16, x, y, z, bs, Vector3(PI / 2, 0, 0))]
				for i in 8: o.append(B(r * .28, r * .4, r * .3, x + cos(i * PI / 4) * r * 1.2, y + sin(i * PI / 4) * r * 1.2 - r * .2, z, bs, Vector3(0, 0, i * PI / 4 - PI / 2)))
				for i in 2: o.append(B(r * 1.9, r * .16, r * .16, x, y - r * .08, z, bs, Vector3(0, 0, i * PI / 2)))
				return o
			ce = [[[B(18, 70, 18, 0, -1, 0, br), B(21, 14, 21, 0, 69, 0, bs), C(6, 6, .5, 0, 75.6, 10.7, mat(Color(1, .92, .7), 1), 24, Vector3(PI / 2, 0, 0)), B(.6, 5, .3, 0, 76, 11.2, ir), B(3.5, .6, .3, 1.6, 75.7, 11.2, ir), pyr(22, 22, 0, 83, 0, ir), C(.2, .5, 9, 0, 104, 0, bs)] + gear.call(8.0, 0.0, 34.0, 10.0), 13, 110]]
			k = [[[B(20, 13, 15, 0, -1, 0, br), roof(21, 5, 16, 0, 12, 0, ir), C(1.5, 2.2, 30, 7, -1, -4, br), S(1, 1, 7, 29, -4, sm)], 12, 17], [[B(12, 20, 12, 0, -1, 0, br), pyr(14, 7, 0, 19, 0, bs)] + gear.call(3.4, 0.0, 11.0, 6.6), 8, 25],
				[[C(6, 6, 15, 0, 3, 0, bo, 20), S(6, 7, 0, 14.5, 0, bo, 20), C(4.4, 4.9, 5, 0, -1, 0, bo, 16)] + range(3).map(func(i): return ring(6.1, .28, 0, 3.2 + i * 7.2, 0, ir)) + range(4).map(func(i): return C(.55, .7, 6, cos(i * PI / 2 + .8) * 5.2, -1, sin(i * PI / 2 + .8) * 5.2, ir, 8))
					+ [C(.8, .8, 18, 7.1, -1, 0, ir, 10), C(.45, .45, 15.5, 6.4, -1, 2.4, ir, 8), C(.45, .45, 11, 5.9, -1, -3.2, ir, 8), C(.8, .8, 5, 5.2, 14.5, 0, ir, 10, Vector3(0, 0, PI / 2)), B(1.9, 1.1, 1.9, 6.9, 7.5, 0, ir), S(1, 1, 0, 17.5, 0, sm)], 7, 20]]
			mv = [[[[Shape.ball(6, 34, 16), Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0, 9, 0)), cv], ring(6, .35, 0, 9, 0, bs, Vector3(PI / 2, 0, 0)), B(3, 2.6, 11, 0, 0, 0, ir), B(.4, 8, 5, 0, 5, 15, mat(Color(.6, .15, .1))), C(1, 1, 1, 2.4, 1, 5, bs, 8, Vector3(PI / 2, 0, 0))], 6, 60, 300, 105, 9.0]]
			k += [[[C(9, 9, 15, 0, -1, 0, ir, 20), S(9, 7, 0, 10.5, 0, ir, 20), ring(10.2, .3, 0, 21, 0, bs), ring(10.2, .3, 0, 11, 0, bs)] + range(8).map(func(i): return C(.3, .3, 22.5, cos(i * PI / 4) * 10.2, -1, sin(i * PI / 4) * 10.2, bs, 8)), 10, 22, true],   # ガスだめ
				[range(3).map(func(i): return B(3, 10, 5, -9.5 + i * 9.5, -1, 0, br)) + [B(24, 1.4, 5.4, 0, 9, 0, ir), C(1.5, 1.5, 7, -2.5, 8.6, 0, ir, 14, Vector3(0, 0, PI / 2)), B(3.2, 3.6, 3.2, 3, 10.4, 0, mat(Color(.5, .12, .1))), C(.45, .7, 2.4, -5, 13.4, 0, bs), S(1, 1, -5, 15.3, 0, sm)], 0, 20, true],   # 鉄道橋と機関車
				[[B(2.2, 27, 2.2, 0, -1, 0, ir), B(21, 1.2, 1.2, 5, 24, 0, ir), B(4, 3, 3, -4, 22, 0, bs), B(.15, 12, .15, 13.5, 12, 0, ir), B(1.2, 1.2, 1.2, 13.5, 10.8, 0, bs), B(3, 2.6, 3, 0, 22.4, 0, br)], 2, 27, true]]   # 起重機
			var gla := glass(Color(.6, .8, .75, .35)); var leaf := mat(Color(.15, .42, .15))
			k += [[[C(3, 3.6, 11, 0, -1, 0, br, 14), C(5.2, 5.2, 6.5, 0, 10, 0, ir, 18), ring(5.3, .25, 0, 11.5, 0, bs), ring(5.3, .25, 0, 15, 0, bs), C(0, 5.6, 3, 0, 16.5, 0, bs, 18), B(.7, .7, 7, 0, 10.4, 7.5, ir, Vector3(.5, 0, 0)), C(.2, .2, 11, 4.4, -1, 0, ir)], 5, 20, true],   # 給水の塔
				[[B(.9, 25, .9, -4.6, -1.6, 0, ir, Vector3(0, 0, -.2)), B(.9, 25, .9, 4.6, -1.6, 0, ir, Vector3(0, 0, .2)), B(.9, 26, .9, -2, -2, -5, ir, Vector3(.42, 0, 0)), B(.9, 26, .9, 2, -2, -5, ir, Vector3(.42, 0, 0)), B(7, .7, .7, 0, 10, 0, ir), B(6, .9, 3, 0, 22.6, 0, ir), ring(3.2, .3, 0, 23.4, 0, bs, Vector3(0, 0, PI / 2)), B(.2, 6.4, .2, 0, 20.2, 0, bs, Vector3(PI / 4, 0, 0)), B(.2, 6.4, .2, 0, 20.2, 0, bs, Vector3(-PI / 4, 0, 0)), B(8, 6, 7, 6, -1, 6, br), roof(9, 2.6, 8, 6, 5, 6, ir), B(.15, 23, .15, 0, -1, 1.6, ir)], 6, 27, true],   # 巻き上げの櫓
				[[B(22, 5, 7, 0, -1, 0, gla), S(5.6, 11, 0, -.5, 0, gla, 16), B(22.3, .4, 7.3, 0, 4, 0, bs), B(22.3, .5, 7.3, 0, -1, 0, ir), C(.15, .4, 3, 0, 10.2, 0, bs), ring(5.6, .2, 0, 4.4, 0, bs)] + range(6).map(func(i): return B(.3, 5.2, 7.3, -10 + i * 4, -1, 0, bs)) + range(4).map(func(i): return S(1.4, 2.6, -8 + i * 5.2, -.6, 0, leaf, 8)), 8, 13, true],   # 硝子の温室
				[[B(1.3, 27, 1.3, 0, -1, 0, ir), C(3.4, 3.4, .5, 0, 20, 0, bs, 14), C(4, 5, 2, 0, -1, 0, br, 10), [Shape.ball(4.2, 13, 14), Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0, 27.5, 7)), cv], ring(4.25, .2, 0, 27.5, 7, bs, Vector3(PI / 2, 0, 0)), B(1.6, 1.4, 4, 0, 21.9, 7, ir), B(.25, .25, 2.4, 0, 26.6, .6, ir), B(.5, 3, 2.4, 0, 26, 12.4, mat(Color(.6, .15, .1)))], 3, 33, true],   # 飛行船のつなぎ塔
				[[B(3.4, 17, 4.4, -9.6, -1, 0, br), B(3.4, 17, 4.4, 9.6, -1, 0, br), B(22.6, 1.2, 4.8, 0, 16, 0, ir), pyr(4.4, 3, -9.6, 17.2, 0, bs), pyr(4.4, 3, 9.6, 17.2, 0, bs), C(.5, .5, 5, 0, 7.5, 0, ir, 10, Vector3(PI / 2, 0, 0))] + gear.call(5.0, 0.0, 10.0, 0.0), 0, 20, true]]   # 大歯車の門
	return {"centers": ce, "kinds": k, "movers": mv}

# 街角の小物: 街灯
static func street(t: String) -> ArrayMesh:
	var i: Dictionary = INFO[t]
	var me := mat(Color(.16, .17, .19), 0, .6, .45); var li := mat(Color(.78, .79, .76), 0, 0, .3) if t == "earth" else mat(i.get("line", Color(1, .85, .6)), 2.5)   # 地球の街灯は、昼は灯を消している
	return Shape.merge([C(.16, .26, .5, 0, 0, 0, me), C(.07, .1, 5, 0, .4, 0, me), B(.09, .09, 1.5, 0, 5.3, -.6, me), B(.3, .12, .75, 0, 5.2, -1.2, me), B(.22, .04, .62, 0, 5.17, -1.2, li), C(.13, .13, .08, 0, 1.4, 0, me)])
