class_name Themes
# 世界観ごとの色・街並み・住人・乗り物。1テーマ = INFO の1項目 + build() の1分岐。
const CELL := 34.0        # 街区の一辺(terrain.gdshader の道路と一致させること)
const INFO := {
	"earth": {"jp": "地球 ・ 現代文明", "type": "terra", "road": Color(.16, .17, .19), "glow": 0.0, "skin": Color(.85, .65, .5), "cloth": Color(.2, .35, .7),
		"lines": ["おかえりなさい!宇宙はどうだった?", "空に浮かぶ船、あれ君の?すごいなあ。", "月に古い石碑があるって、ニュースで見たよ。", "どこへ行っても、帰る場所は地球さ。"]},
	"future": {"jp": "近未来都市", "type": "terra", "road": Color(.75, .8, .85), "glow": .8, "line": Color(.2, .8, 1), "skin": Color(.9, .75, .65), "cloth": Color(.9, .95, 1),
		"lines": ["ようこそ。この街では渋滞も争いも300年前に終わりました。", "空の車は、考えるだけで行き先へ向かうんですよ。", "わたしたちの祖先も、青い星から来たそうです。"]},
	"cyber": {"jp": "電脳ネオン街", "type": "desert", "road": Color(.05, .05, .08), "glow": 1.6, "line": Color(1, .1, .7), "skin": Color(.75, .6, .6), "cloth": Color(.12, .1, .2),
		"over": {"cols": [Color(.12, .11, .18), Color(.16, .13, .24), Color(.3, .22, .4), Color(.1, .09, .14)], "atmo": Color(.42, .2, .7), "clouds": .45, "tree": -1},
		"lines": ["……見ない顔だな。その船、いい改造してやがる。", "ここじゃ記憶だって売り物さ。", "ネオンが消えた夜は一度もない。だから誰も星を知らない。"]},
	"ancient": {"jp": "古代神殿文明", "type": "terra", "road": Color(.72, .66, .54), "glow": 0.0, "skin": Color(.75, .55, .4), "cloth": Color(.95, .93, .85),
		"lines": ["おお、天より降りし方よ。神殿はあなたを待っていました。", "石碑の光は、星渡りの民が残したものと伝わります。", "神々は去ったのではない。旅に出たのです。"]},
	"egypt": {"jp": "砂の王国", "type": "desert", "road": Color(.7, .52, .3), "glow": 0.0, "skin": Color(.55, .36, .24), "cloth": Color(.95, .9, .8),
		"lines": ["王の墓は、星の並びを写して建てられた。", "砂の下には、もっと古い都が眠っている。", "水は黄金より尊い。覚えておくがいい、旅人よ。"]},
	"wafu": {"jp": "和の都", "type": "terra", "road": Color(.6, .57, .5), "glow": 0.0, "skin": Color(.9, .72, .58), "cloth": Color(.6, .12, .2),
		"over": {"tree": 2, "leaf": Color(1, .55, .7), "atmo": Color(.5, .62, .95)},
		"lines": ["ようお越しやす。桜は一年中、散っては咲きますえ。", "鳥居の先は、別の星につながっていると申します。", "急がずとも、星は逃げませぬ。お茶でもいかがです?"]},
	"medieval": {"jp": "剣と城の王国", "type": "terra", "road": Color(.4, .34, .27), "glow": 0.0, "skin": Color(.88, .68, .55), "cloth": Color(.25, .4, .22),
		"lines": ["て、鉄の竜だ!……なに、乗り物だと?", "城の王様は、毎晩望遠鏡で空を見ておられる。", "風車の粉で焼いたパンは銀河一さ。"]},
	"steam": {"jp": "蒸気機関の街", "type": "desert", "road": Color(.25, .2, .17), "glow": 0.0, "skin": Color(.85, .66, .52), "cloth": Color(.35, .22, .12),
		"over": {"cols": [Color(.42, .36, .27), Color(.34, .33, .2), Color(.6, .55, .48), Color(.3, .25, .21)], "atmo": Color(.75, .6, .42), "clouds": .6, "tree": 2, "leaf": Color(.35, .33, .13)},
		"lines": ["圧力よし、歯車よし!今日も街は動いとる!", "あんたの船、石炭はどこにくべるんだ?", "飛行船の終点は雲の上。その先は、あんたらの領分だ。"]},
	"ruins": {"jp": "終末の廃都", "type": "desert", "road": Color(.2, .2, .19), "glow": 0.0, "skin": Color(.65, .5, .42), "cloth": Color(.3, .28, .22),
		"over": {"cols": [Color(.36, .34, .27), Color(.3, .32, .2), Color(.45, .43, .38), Color(.25, .24, .23)], "atmo": Color(.62, .62, .5), "clouds": .6, "tree": 2, "leaf": Color(.2, .32, .1)},
		"lines": ["……旅の者か。何年ぶりだろう。", "昔ここは灯りであふれていた。今は草木の街さ。", "それでも花は咲く。悪くない終わり方だろ?"]},
	"candy": {"jp": "お菓子の国", "type": "exotic", "road": Color(.45, .25, .14), "glow": 0.0, "skin": Color(.8, .52, .28), "cloth": Color(1, .5, .7),
		"over": {"cols": [Color(.98, .85, .6), Color(.95, .6, .72), Color(1, .97, .92), Color(.5, .3, .2)], "atmo": Color(.7, .75, 1), "water": Color(.45, .22, .1), "tree": 4, "leaf": Color(1, .35, .5)},
		"lines": ["ぼくジンジャーブレッド!かじらないでね!", "海はチョコレートだよ。泳ぐとおやつになっちゃう。", "雨の日はキャラメルが降るんだ〜"]},
	"machine": {"jp": "機械生命の星", "type": "barren", "road": Color(.12, .14, .16), "glow": 1.2, "line": Color(1, .45, .1), "robot": true, "skin": Color(.6, .64, .68), "cloth": Color(.35, .38, .42),
		"over": {"cols": [Color(.2, .21, .24), Color(.3, .31, .34), Color(.5, .5, .52), Color(.17, .17, .2)], "atmo": Color(.45, .5, .55), "clouds": .2},
		"lines": ["有機生命体ヲ検出。歓迎プロトコルヲ起動シマス。", "創造主ハ 9,412年前ニ 外出中。留守番ヲ継続。", "質問: 『夢』トハ 充電中ノ 何デスカ?"]},
	"crystal": {"jp": "水晶の聖域", "type": "exotic", "road": Color(.5, .55, .75), "glow": .9, "line": Color(.6, .5, 1), "skin": Color(.6, .8, 1), "cloth": Color(.7, .6, 1),
		"over": {"cols": [Color(.55, .6, .8), Color(.36, .4, .66), Color(.85, .88, 1), Color(.28, .26, .5)], "atmo": Color(.5, .45, .95), "tree": -1},
		"lines": ["……聴こえますか。水晶が、あなたの名を歌っています。", "わたしたちは光を食べ、音で話すのです。", "あなたの集める結晶は、星の涙なのですよ。"]},
	"fungus": {"jp": "きのこの隠れ里", "type": "exotic", "road": Color(.35, .28, .2), "glow": 0.0, "skin": Color(.95, .85, .7), "cloth": Color(.8, .2, .15),
		"over": {"cols": [Color(.5, .45, .3), Color(.22, .36, .22), Color(.6, .65, .5), Color(.3, .27, .24)], "atmo": Color(.45, .8, .65), "tree": 1, "leaf": Color(.75, .2, .15)},
		"lines": ["もこもこ〜。胞子がついても気にしないでね。", "森ぜんぶが、ひとつの大きな家族なんだよ。", "夜になると、傘の下で星の話をするの。"]},
	"primeval": {"jp": "恐竜の大地", "type": "terra", "road": Color(.38, .32, .2), "glow": 0.0, "skin": Color(.6, .4, .28), "cloth": Color(.5, .33, .15),
		"over": {"atmo": Color(.55, .75, .75), "tree": 1, "leaf": Color(.15, .42, .12)},
		"lines": ["ウホ!オマエ、ソラカラ キタ!", "クビナガ、トモダチ。フムナヨ、フマレルナヨ。", "ヒ、アタタカイ。ホシ、キレイ。ソレデ ジュウブン。"]},
	"colony": {"jp": "開拓ドーム基地", "type": "barren", "road": Color(.45, .45, .47), "glow": .5, "line": Color(1, .8, .3), "skin": Color(1, .8, .3), "cloth": Color(.92, .92, .95),
		"lines": ["こちら開拓基地。補給船……じゃないのか、残念!", "ここから見る地球は最高だよ。", "掘削中に光る石碑を見つけたんだ。気味が悪くてね。"]}}

static func key(id: int, i: int) -> String:
	# 地球と基地は太陽系側で指定し、それ以外の星へ偏りなく割り振る
	var ks := INFO.keys().filter(func(k): return k != "earth")
	return ks[posmod(id * 5 + i * 3, ks.size())]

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

# 戻り値: centers/kinds = [parts, 衝突半径, 高さ], movers = [parts, 数, 最小半径, 最大半径, 高度, 速度]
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
			mv = [[[B(1.9, .8, 4.4, 0, .4, 0, car), B(1.6, .7, 2.2, 0, 1.2, .2, mat(Color(.05, .07, .1), 0, .5, .1))], 14, 270, 290, 0, 14.0],
				[[C(.6, 1.6, 24, 0, -1.6, 0, wh, 12, Vector3(-PI / 2, 0, 0)), B(30, .4, 4, 0, 0, 1, wh), B(9, .3, 2.5, 0, 0, 11, wh), B(.4, 5, 3, 0, 0, 11, red)], 2, 500, 800, 190, 70.0]]
			k += [[[B(22, 7, 10, 0, -1, 0, br), C(5, 5, 22, 0, -5, 0, gre, 16, Vector3(0, 0, PI / 2)), B(24, .5, 4, 0, 3.6, 7, con), B(.3, 4.6, .3, -10, -1, 8.6, iron), B(.3, 4.6, .3, 0, -1, 8.6, iron), B(.3, 4.6, .3, 10, -1, 8.6, iron), B(3.4, 15, 3.4, -9, -1, -3.4, br), pyr(4.4, 3.5, -9, 14, -3.4, gre), C(1.2, 1.2, .3, -9, 10.5, -1.6, wh, 16, Vector3(PI / 2, 0, 0))], 11, 17, true],   # 駅
				[[B(20, 8, 16, 0, -1, 0, con)] + range(4).map(func(i): return roof(5, 3, 16, -7.5 + i * 5, 7, 0, unit)) + [C(1, 1.4, 24, 7, -1, -10, br), C(1, 1.4, 19, 4, -1, -10, br), C(3, 3, 7, -7, -1, -11.5, wh, 16)], 12, 23, true],   # 工場
				[[B(3, 6.5, 3, -9.5, -1, 0, con), B(3, 6.5, 3, 9.5, -1, 0, con), B(22, .8, 3, 0, 5, 0, con), B(22, 1.1, .15, 0, 5.8, 1.4, iron), B(22, 1.1, .15, 0, 5.8, -1.4, iron), B(1.6, .3, 6, -9.5, 2, 3.5, con, Vector3(.6, 0, 0)), B(1.6, .3, 6, 9.5, 2, -3.5, con, Vector3(-.6, 0, 0))], 0, 7, true],   # 歩道橋
				[[S(8, 16, 0, 2, 0, wh, 20), C(8.3, 8.3, .5, 0, 9.8, 0, iron, 20), B(1.2, .3, 9, 0, 17.6, 0, iron)] + range(4).map(func(i): return C(.45, .45, 9, cos(i * PI / 2 + .8) * 6, -1, sin(i * PI / 2 + .8) * 6, iron)), 8, 18, true]]   # 球形タンク
		"future":
			var w := win(Color(.86, .9, .95), Color(.35, .85, 1), .55, .8, Vector2(3, 4)); var wh := mat(Color(.92, .95, 1), 0, .2, .3); var cy := mat(Color(.2, .8, 1), 2.0)
			ce = [[[C(5, 15, 130, 0, -1, 0, w, 24), ring(24, 2, 0, 62, 0, cy), ring(18, 1.5, 0, 92, 0, cy), S(9, 12, 0, 126, 0, wh, 24), C(.2, 1, 40, 0, 137, 0, cy)], 15, 175]]
			k = [[[C(5, 9, 62, 0, -1, 0, w, 20), S(5, 8, 0, 57, 0, wh, 20), ring(11, .7, 0, 40, 0, cy)], 9, 66], [[C(9, 6, 38, 0, -1, 0, w, 6), C(9.4, 9.4, 1, 0, 37, 0, cy, 6)], 9, 38],
				[[S(11, 16, 0, -8, 0, glass(Color(.5, .85, 1, .35)), 24), ] + Flora.at(Flora.broad(Color(.13, .42, .16), 6), 1, 1) + Flora.at(Flora.broad(Color(.2, .5, .2), 7), -4, -3), 11, 8], [[B(12, 80, 7, -3, -1, 0, w), B(8, 62, 7, 7, -1, 3, w), B(14, 1.5, 8, 2, 50, 1, cy)], 11, 80]]
			mv = [[[S(2, 1.8, 0, 0, 0, wh), B(3.4, .3, 6, 0, .5, 0, wh), B(3, .2, .3, 0, .6, 3, mat(Color(1, .3, .2), 3)), B(3, .2, .3, 0, .6, -3, cy)], 40, 50, 260, 55, 28.0]]
			k += [[[S(11, 22, 0, -11, 0, wh, 24), ring(11.4, .5, 0, 1.5, 0, cy), C(.25, .25, 9, 0, 10, 0, cy), B(4, 4.5, 1, 0, -1, 10.6, w)], 11, 12, true],   # 円屋根の広間
				[[ring(10, 1.3, 0, 7, 0, wh, Vector3(PI / 2, 0, 0)), ring(7.6, .25, 0, 7, 0, cy, Vector3(PI / 2, 0, 0)), S(1.8, 3.6, 0, 5.2, 0, cy)], 0, 18, true],   # 輪の門
				[[C(1.6, 2.6, 22, 0, -1, 0, w, 12), C(10, 2.5, 4, 0, 20, 0, wh, 24), ring(10, .35, 0, 24.2, 0, cy), S(2, 2, 0, 24, 0, cy, 12)], 3, 26, true]]   # 高い発着台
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
		"ancient":
			var st := mat(Color(.86, .82, .72)); var gold := mat(Color(1, .72, .2), .15, .7, .3); var rd := mat(Color(.65, .28, .18))
			var temple := func(w: float, h: float, d: float, n: int) -> Array:
				var o := [B(w + 6, 2, d + 6, 0, -1, 0, st), B(w + 3, 1.5, d + 3, 0, 1, 0, st), B(w, 2, d, 0, 2.5 + h, 0, st), roof(w + 2, h * .45, d + 2, 0, 4.5 + h, 0, rd), B(w * .5, h, d * .6, 0, 2.5, 0, st)]
				for i in n:
					for s in [-1, 1]:
						o.append(C(.8, 1, h, lerpf(-w / 2 + 1.2, w / 2 - 1.2, i / (n - 1.0)), 2.5, s * (d / 2 - 1.2), st, 10))
				return o
			ce = [[temple.call(46, 18, 30, 8) + [S(3, 6, 0, 28, 0, gold)], 25, 33], [[pyr(64, 10, 0, -1, 0, st, 54), pyr(48, 10, 0, 9, 0, st, 38), pyr(32, 10, 0, 19, 0, st, 22), B(12, 8, 12, 0, 29, 0, rd), C(4, 5, 2, 0, 37, 0, gold)], 28, 38]]
			k = [[temple.call(17, 8, 12, 5), 9, 15], [[pyr(4, 20, 0, 0, 0, st, 2.4), pyr(2.4, 2.4, 0, 20, 0, gold), B(7, 2, 7, 0, -1, 0, st)], 4, 22], [[B(11, 6, 11, 0, -1, 0, st), B(12, .6, 12, 0, 5, 0, rd), B(6, 4, 6, -2, 5, 2, st)], 8, 9],
				[[C(.9, 1.1, 9, -6, -1, 0, st), C(.9, 1.1, 5, 0, -1, 5, st), C(.9, 1.1, 9, 6, -1, 0, st), B(15, 1.4, 2, 0, 8, 0, st)], 0, 9]]
			var fire := mat(Color(1, .5, .12), 2.5)
			k += [[[C(9.5, 9.5, 1.6, 0, -1, 0, st, 24), C(8.6, 8.6, 1.4, 0, 9.6, 0, st, 24), S(7.5, 13, 0, 4.5, 0, rd, 20)] + range(10).map(func(i): return C(.7, .85, 9, cos(i * TAU / 10) * 7.6, .6, sin(i * TAU / 10) * 7.6, st, 10)), 9, 17, true],   # 円い列柱堂
				[range(3).map(func(i): return B(2.6, 14, 4.4, -10 + i * 10, -1, 0, st)) + [B(24, 2.4, 4.4, 0, 13, 0, st), B(24, 1.2, 3.6, 0, 19.4, 0, st)] + range(6).map(func(i): return B(1.1, 4, 3.2, -11 + i * 4.4, 15.4, 0, st)), 0, 21, true],   # 水道橋
				[[B(6.5, 1.6, 6.5, 0, -1, 0, st), C(1.5, 2, 9, 0, .6, 0, st, 10), C(4, 2.2, 3, 0, 9.6, 0, gold, 12), S(2.4, 5, 0, 11.6, 0, fire)], 3, 16, true]]   # 大きな火皿
		"egypt":
			var sa := mat(Color(.86, .68, .4)); var gold := mat(Color(1, .7, .15), .2, .8, .25); var bl := mat(Color(.1, .3, .65)); var wh := mat(Color(.93, .86, .7))
			ce = [[[pyr(96, 64, 0, -1, 0, sa), pyr(15, 10.5, 0, 53.5, 0, gold)], 38, 60],
				[[B(16, 10, 44, 0, -1, 6, sa), B(14, 14, 12, 0, 8, -14, sa), S(6, 13, 0, 20, -16, sa), B(17, 10, 5, 0, 19, -12, bl), B(5, 5, 22, -6, -1, -26, sa), B(5, 5, 22, 6, -1, -26, sa), B(3, 1, 1, 0, 32, -17, gold)], 22, 30]]
			k = [[[B(12, 7, 12, 0, -1, 0, wh), B(13, .8, 13, 0, 6, 0, sa), B(2, 4, .3, 0, 0, 6.1, bl)], 8, 7], [[pyr(24, 17, 0, -1, 0, sa), pyr(5, 3.6, 0, 13, 0, gold)], 10, 14], [[pyr(4, 26, 0, -1, 0, sa, 2.2), pyr(2.2, 3, 0, 25, 0, gold)], 3, 28],
				[[C(.3, .5, 9, 0, -1, 0, mat(Color(.4, .28, .16)))] + range(7).map(func(i): return B(.9, .15, 5, sin(i * .9) * 2.2, 7.6, cos(i * .9) * 2.2, mat(Color(.2, .42, .12)), Vector3(.35, i * .9, 0))), 0, 9]]
			var pond := mat(Color(.12, .4, .5), 0, .3, .15); var trunk := mat(Color(.4, .28, .16)); var frond := mat(Color(.2, .42, .12))
			var palm := func(x: float, z: float) -> Array: return [C(.3, .5, 9, x, -1, z, trunk)] + range(7).map(func(i): return B(.9, .15, 5, x + sin(i * .9) * 2.2, 7.6, z + cos(i * .9) * 2.2, frond, Vector3(.35, i * .9, 0)))
			k += [[[pyr(10, 19, -8, -1, 0, sa, 6.5), pyr(10, 19, 8, -1, 0, sa, 6.5), B(7, 11, 5, 0, -1, 0, sa), B(4, 7, 5.4, 0, -1, 0, bl), B(8, 1.2, 6, 0, 10, 0, gold), C(.2, .2, 24, -8, -1, 5.4, gold), C(.2, .2, 24, 8, -1, 5.4, gold)], 11, 19, true],   # 塔門
				[[B(21, 1.6, 21, 0, 12.4, 0, sa), B(22, .8, 22, 0, -1.2, 0, sa)] + range(9).map(func(i): return C(1.3, 1.6, 12, (i % 3 - 1) * 7.5, -.4, (i / 3 - 1) * 7.5, wh, 10)) + range(9).map(func(i): return C(2.1, 1.3, 1.5, (i % 3 - 1) * 7.5, 10.9, (i / 3 - 1) * 7.5, bl, 10)), 0, 14, true],   # 列柱の広間
				[[C(10.5, 10.5, .5, 0, -.6, 0, sa, 24), C(9.2, 9.2, .5, 0, -.5, 0, pond, 24)] + palm.call(-7.0, 6.0) + palm.call(8.0, -5.0) + palm.call(4.0, 9.0), 0, 9, true]]   # 泉と椰子
		"wafu":
			var rd := mat(Color(.78, .13, .08)); var wh := mat(Color(.94, .92, .86)); var ti := mat(Color(.2, .23, .28)); var wd := mat(Color(.32, .2, .12)); var gold := mat(Color(1, .72, .25), .2, .7, .3); var pinkt := mat(Color(1, .6, .74)); var lan := mat(Color(1, .5, .15), 2.2)
			var pag := []
			for i in 5:
				var w := 20.0 - i * 2.4
				pag.append_array([B(w * .7, 9, w * .7, 0, i * 10 - 1, 0, wh if i % 2 else rd), pyr(w * 1.5, 4, 0, i * 10 + 7.5, 0, ti, w * .7)])
			ce = [[pag + [C(.2, .5, 14, 0, 51, 0, gold)], 12, 60], [[B(44, 14, 36, 0, -1, 0, mat(Color(.5, .5, .48))), B(32, 9, 26, 0, 13, 0, wh), pyr(42, 6, 0, 21, 0, ti, 24), B(22, 8, 18, 0, 26, 0, wh), pyr(30, 6, 0, 33, 0, ti, 14), roof(14, 7, 13, 0, 38, 0, ti), S(1, 3, -6, 44, 0, gold), S(1, 3, 6, 44, 0, gold)], 26, 45]]
			k = [[[B(12, 5, 9, 0, -.5, 0, wh), B(12.3, .6, 9.3, 0, 1.5, 0, wd), roof(16, 5, 12, 0, 4.5, 0, ti), S(.6, 1.4, 5, 2.4, 5.2, lan), S(.6, 1.4, -5, 2.4, 5.2, lan)], 7, 9],
				[[C(.6, .7, 11, -5, -1, 0, rd), C(.6, .7, 11, 5, -1, 0, rd), B(16, 1.3, 1.5, 0, 9.8, 0, rd), B(12, .9, 1, 0, 7.2, 0, rd), B(17, .5, 2, 0, 11.1, 0, ti)], 0, 12],
				[[B(1, 2, 1, 1, 0, 0, ti), S(.6, 1, 1, 2, 0, lan)] + Flora.at(Flora.broad(Color(1, .55, .7), 3), -5, 4) + Flora.at(Flora.broad(Color(1, .66, .78), 4), 6, -5), 0, 8],
				[[B(11, 9, 11, 0, -1, 0, wd), pyr(17, 4, 0, 7.5, 0, ti, 8), B(8, 6, 8, 0, 11, 0, wh), pyr(14, 5, 0, 16.5, 0, ti)], 7, 21]]
			mv = [[[S(.9, 2.2, 0, 0, 0, lan)], 60, 20, 280, 28, 1.6]]
			var pond := mat(Color(.15, .35, .4), 0, .3, .15)
			k += [[[C(10, 10, .4, 0, -.75, 0, pond, 24), ring(9, .35, 0, -4, 1.7, rd, Vector3(PI / 2, 0, 0)), ring(9, .35, 0, -4, -1.7, rd, Vector3(PI / 2, 0, 0))] + range(13).map(func(i): return B(1.7, .3, 3.6, sin((i - 6) * .18) * 8.6, -4 + cos((i - 6) * .18) * 8.6, 0, wd, Vector3(0, 0, -(i - 6) * .18))), 0, 6, true],   # 太鼓橋
				[range(4).map(func(i): return B(.5, 16, .5, (i % 2 * 2 - 1) * 2.6, -1, (i / 2 * 2 - 1) * 2.6, wd)) + [B(6.4, .4, 6.4, 0, 12, 0, wd), B(5.6, .3, .3, 0, 6, 2.6, wd), B(5.6, .3, .3, 0, 6, -2.6, wd), B(.3, .3, 5.6, 2.6, 6, 0, wd), B(.3, .3, 5.6, -2.6, 6, 0, wd), pyr(8.5, 3, 0, 15, 0, ti), S(.7, 1.4, 0, 13.2, 0, gold)], 3, 18, true],   # 火の見櫓
				[range(5).map(func(i): return [C(.35, .42, 7, -3, -1, -8 + i * 4, rd), C(.35, .42, 7, 3, -1, -8 + i * 4, rd), B(8.6, .7, .8, 0, 5.7, -8 + i * 4, rd), B(7, .5, .6, 0, 4.3, -8 + i * 4, rd)]).reduce(func(acc, v): return acc + v, []), 0, 7, true],   # 連なる鳥居
				[[B(9, 8, 7, 0, -1, 0, wh), B(9.3, 2.6, 7.3, 0, -1, 0, ti), roof(11.5, 4, 9, 0, 7, 0, ti), B(2, 3.2, .3, 0, 0, 3.7, wd), B(1.2, 1.2, .3, 0, 4.6, 3.6, wd)], 6, 11]]   # 蔵
		"medieval":
			var st := mat(Color(.52, .51, .49)); var pl := mat(Color(.86, .79, .64)); var wd := mat(Color(.3, .19, .11)); var rf := mat(Color(.55, .2, .13)); var bl := mat(Color(.18, .25, .5)); var fl := mat(Color(.85, .12, .1)); var gr := mat(Color(.18, .42, .2))
			var cas := [B(26, 34, 22, 0, -1, 0, st), pyr(24, 12, 0, 33, 0, bl), B(8, 10, 2, 0, 0, 30, wd)]
			for s in [-1, 1]:
				cas.append_array([B(60, 13, 4, 0, -1, s * 29, st), B(4, 13, 60, s * 29, -1, 0, st)])
				for q in [-1, 1]:
					cas.append_array([C(5, 5.5, 26, s * 29, -1, q * 29, st), C(0, 6.8, 11, s * 29, 25, q * 29, bl), B(.2, 2.5, 4, s * 29, 36, q * 29 + 2, fl), C(3, 3, 20, s * 11, 32, q * 9, st), C(0, 4.2, 9, s * 11, 52, q * 9, bl)])
			ce = [[cas, 40, 45]]
			var hs := func(w: float, h: float, d: float) -> Array: return [B(w, h, d, 0, -1, 0, pl), B(w + .3, .6, d + .3, 0, h * .45, 0, wd), B(.6, h, d + .3, -w / 2 + .4, -1, 0, wd), B(.6, h, d + .3, w / 2 - .4, -1, 0, wd), roof(w + 2.5, h * .8, d + 2, 0, h - 1, 0, rf), B(1.4, 4, 1.4, w * .3, h + 1, 0, st), B(1.8, 3, .3, 0, 0, d / 2 + .1, wd)]
			var mill := [C(3.2, 5, 15, 0, -1, 0, pl), C(0, 4.2, 5, 0, 14, 0, rf)]
			for i in 4: mill.append(B(1.6, 11, .3, cos(i * PI / 2 + .4) * 5.5, 12 - 5.5 + sin(i * PI / 2 + .4) * 5.5, 4.6, wd, Vector3(0, 0, i * PI / 2 + .4 - PI / 2)))
			k = [[hs.call(10.0, 6.0, 9.0), 7, 11], [hs.call(12.0, 9.0, 10.0), 8, 16], [mill, 5, 19], [[C(1.6, 1.6, 1.6, -4, -.5, -3, st), roof(4, 1.6, 3, -4, 3, -3, rf), B(.3, 3.4, .3, -5.4, 0, -3, wd), B(.3, 3.4, .3, -2.6, 0, -3, wd)] + Flora.at(Flora.broad(Color(.18, .36, .1), 5), 5, 4), 0, 8]]
			var dg := mat(Color(.5, .08, .07))
			mv = [[[S(2, 3, 0, -1.5, 0, dg), C(.3, 1.4, 9, 0, -4.5, 6, dg, 8, Vector3(PI / 2, 0, 0)), C(.8, 1.2, 6, 0, -2.5, -4, dg, 8, Vector3(-PI / 2 + .3, 0, 0)), S(1.2, 1.8, 0, .6, -7.5, dg), B(9, .2, 5, -5.5, .8, 0, dg, Vector3(0, .25, -.25)), B(9, .2, 5, 5.5, .8, 0, dg, Vector3(0, -.25, .25))], 3, 120, 330, 85, 20.0]]
			k += [[[B(9, 9, 16, 0, -1, 0, st), roof(10.5, 6, 17, 0, 8, 0, rf), B(5, 23, 5, 0, -1, -9.5, st), pyr(6.4, 13, 0, 22, -9.5, bl), B(2, 4, .3, 0, 0, 8.1, wd)], 9, 35, true],   # 尖塔のある礼拝堂
				[range(6).map(func(i): return B(.7, 6.5, .7, (i % 3 - 1) * 7, -1, (i / 3 * 2 - 1) * 5, wd)) + [roof(17, 6, 12.5, 0, 5.5, 0, rf), B(3.4, 1.3, 1.6, -4, -1, 0, wd), B(3.4, 1.3, 1.6, 4, -1, 1, wd), B(3.6, .2, 1.8, -4, 2, 0, fl), B(3.6, .2, 1.8, 4, 2, 1, gr)], 0, 12, true],   # 市の立つ屋根
				[[C(4, 4.6, 26, 0, -1, 0, st, 12), C(5.2, 4.6, 3, 0, 25, 0, st, 12), C(0, 5.8, 8, 0, 28, 0, rf, 12), C(.12, .12, 5, 0, 35, 0, wd), B(.15, 1.8, 3, 0, 38, 1.5, fl)], 5, 38, true]]   # 見張りの塔
		"steam":
			var br := win(Color(.45, .22, .15), Color(1, .6, .2), .5, 1.2, Vector2(2.6, 4)); var bs := mat(Color(.8, .55, .22), 0, .85, .3); var ir := mat(Color(.17, .16, .16), 0, .6, .5); var cv := mat(Color(.75, .62, .42)); var sm := mat(Color(.6, .57, .53))
			var gear := func(r: float, x: float, y: float, z: float) -> Array:
				var o := [ring(r, r * .16, x, y, z, bs, Vector3(PI / 2, 0, 0))]
				for i in 8: o.append(B(r * .28, r * .4, r * .3, x + cos(i * PI / 4) * r * 1.2, y + sin(i * PI / 4) * r * 1.2 - r * .2, z, bs, Vector3(0, 0, i * PI / 4 - PI / 2)))
				for i in 2: o.append(B(r * 1.9, r * .16, r * .16, x, y - r * .08, z, bs, Vector3(0, 0, i * PI / 2)))
				return o
			ce = [[[B(18, 70, 18, 0, -1, 0, br), B(21, 14, 21, 0, 69, 0, bs), C(6, 6, .5, 0, 75.6, 10.7, mat(Color(1, .92, .7), 1), 24, Vector3(PI / 2, 0, 0)), B(.6, 5, .3, 0, 76, 11.2, ir), B(3.5, .6, .3, 1.6, 75.7, 11.2, ir), pyr(22, 22, 0, 83, 0, ir), C(.2, .5, 9, 0, 104, 0, bs)] + gear.call(8.0, 0.0, 34.0, 10.0), 13, 110]]
			k = [[[B(20, 13, 15, 0, -1, 0, br), roof(21, 5, 16, 0, 12, 0, ir), C(1.5, 2.2, 30, 7, -1, -4, br), S(3, 4, 7, 30, -4, sm), S(4, 5, 9, 34, -4, sm)], 12, 17], [[B(12, 20, 12, 0, -1, 0, br), pyr(14, 7, 0, 19, 0, bs)] + gear.call(3.4, 0.0, 11.0, 6.6), 8, 25],
				[[C(6, 6, 15, 0, 3, 0, bs, 18), S(6, 7, 0, 14.5, 0, bs, 18), C(.6, .6, 6, 4, -1, 4, ir), C(.6, .6, 6, -4, -1, 4, ir), C(.6, .6, 6, 0, -1, -5, ir), C(1, 1, 16, 7.5, 0, 0, ir)], 7, 20]]
			mv = [[[[Shape.ball(6, 34, 16), Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0, 9, 0)), cv], ring(6, .35, 0, 9, 0, bs, Vector3(PI / 2, 0, 0)), B(3, 2.6, 11, 0, 0, 0, ir), B(.4, 8, 5, 0, 5, 15, mat(Color(.6, .15, .1))), C(1, 1, 1, 2.4, 1, 5, bs, 8, Vector3(PI / 2, 0, 0))], 6, 60, 300, 105, 9.0]]
			k += [[[C(9, 9, 15, 0, -1, 0, ir, 20), S(9, 7, 0, 10.5, 0, ir, 20), ring(10.2, .3, 0, 21, 0, bs), ring(10.2, .3, 0, 11, 0, bs)] + range(8).map(func(i): return C(.3, .3, 22.5, cos(i * PI / 4) * 10.2, -1, sin(i * PI / 4) * 10.2, bs, 8)), 10, 22, true],   # ガスだめ
				[range(3).map(func(i): return B(3, 10, 5, -9.5 + i * 9.5, -1, 0, br)) + [B(24, 1.4, 5.4, 0, 9, 0, ir), C(1.5, 1.5, 7, -2.5, 8.6, 0, ir, 14, Vector3(0, 0, PI / 2)), B(3.2, 3.6, 3.2, 3, 10.4, 0, mat(Color(.5, .12, .1))), C(.45, .7, 2.4, -5, 13.4, 0, bs), S(1.6, 2, -5, 16, 0, sm), S(2.2, 2.6, -3.5, 18, 0, sm)], 0, 20, true],   # 鉄道橋と機関車
				[[B(2.2, 27, 2.2, 0, -1, 0, ir), B(21, 1.2, 1.2, 5, 24, 0, ir), B(4, 3, 3, -4, 22, 0, bs), B(.15, 12, .15, 13.5, 12, 0, ir), B(1.2, 1.2, 1.2, 13.5, 10.8, 0, bs), B(3, 2.6, 3, 0, 22.4, 0, br)], 2, 27, true]]   # 起重機
		"ruins":
			var co := win(Color(.36, .35, .32), Color(.5, .45, .3), .02, .3, Vector2(2.6, 3.4)); var ru := mat(Color(.4, .22, .13)); var iv := mat(Color(.17, .32, .1)); var cc := mat(Color(.42, .41, .38))
			ce = [[[B(22, 80, 22, 6, -8, 0, co, Vector3(0, .2, .2)), B(24, 30, 22, -14, -1, 6, co), B(16, 8, 16, -22, -3, -18, cc, Vector3(.4, .3, .2)), S(9, 8, -14, 26, 6, iv)], 22, 70]]
			k = [[[B(15, 36, 15, 0, -4, 0, co, Vector3(.07, 0, -.09)), B(8, 9, 9, 2, 30, -2, co, Vector3(.07, 0, -.09)), S(5, 5, -5, 28, 4, iv), B(.4, 18, 7, -7.9, 2, 2, iv)], 10, 38], [[B(18, 11, 14, 0, -1, 0, co), B(6, 7, 5, -5, 9, 3, co), B(8, 3, 7, 9, -1.5, 9, cc, Vector3(.3, .5, .2)), S(4, 3, 5, 9, 0, iv)], 11, 14],
				[[B(4, 1.4, 1.9, -4, 0, 3, ru, Vector3(0, .5, .1)), B(2.2, 1, 1.7, -4, 1.2, 3, ru, Vector3(0, .5, .1)), B(4, 1.4, 1.9, 5, 0, -4, ru, Vector3(0, 1.8, 0)), S(3, 3, 4, -.5, 5, iv)], 0, 3], [[B(1, 26, 1, -3, -1, 0, ru, Vector3(0, 0, .12)), B(1, 26, 1, 4, -1, 0, ru, Vector3(0, 0, -.12)), B(9, 1, 1, 0, 14, 0, ru), S(5, 7, 0, 22, 0, ru)], 4, 29]]
			k += [[[B(3, 9, 3, -8, -1, 0, cc), B(3, 9, 3, 8, -1, 0, cc), B(13, 1.5, 7, -4, 6.4, 0, cc, Vector3(0, 0, .22)), B(10, 1.5, 7, 7, -.6, 2, cc, Vector3(.1, .3, -.38)), B(.3, 5, .3, 2, 4, 2, ru, Vector3(.3, 0, .5)), S(4, 3, -8, 8, 0, iv)], 0, 11, true],   # 落ちた高架
				[range(6).map(func(i): return B(.8, 24, .8, (i % 3 - 1) * 6.4, -1, (i / 3 * 2 - 1) * 6, ru)) + range(3).map(func(i): return B(13.6, .6, .8, 0, 7 + i * 8, 6, ru)) + range(3).map(func(i): return B(13.6, .6, .8, 0, 7 + i * 8, -6, ru)) + range(3).map(func(i): return B(.8, .6, 12.8, (i - 1) * 6.4, 15, 0, ru)) + [B(7, .5, 12, -3, 7.4, 0, cc), S(4, 4, 5, 13, 4, iv)], 0, 24, true],   # 錆びた骨組み
				[[C(4, 4, 8, -2, -3.4, 1, ru, 14, Vector3(0, .3, 1.25)), B(.5, 12, .5, 5, -1, 2, ru, Vector3(0, 0, .5)), B(.5, 12, .5, 6, -1, -2, ru, Vector3(.3, 0, .35)), B(.5, 9, .5, 3, -1, -3, ru, Vector3(-.4, 0, .2)), S(3, 3, -5, 2.6, 2, iv)], 5, 8, true]]   # 倒れた給水塔
		"candy":
			var cr := mat(Color(1, .95, .88)); var pk := mat(Color(1, .5, .68), 0, 0, .35); var ch := mat(Color(.34, .17, .09), 0, 0, .4); var bi := mat(Color(.85, .58, .3)); var rd := mat(Color(.92, .1, .16), 0, 0, .2); var mi := mat(Color(.5, .95, .75), 0, 0, .3); var ye := mat(Color(1, .85, .25), 0, 0, .3)
			var cake := []
			for i in 4: cake.append_array([C(24 - i * 5, 24 - i * 5, 11, 0, i * 11 - 1, 0, [bi, pk, ch, mi][i], 28), C(24.6 - i * 5, 24.6 - i * 5, 2.4, 0, i * 11 + 9, 0, cr, 28)])
			for i in 8: cake.append_array([S(2, 4, cos(i * PI / 4) * 21, 11, sin(i * PI / 4) * 21, rd), C(.4, .4, 6, cos(i * PI / 4) * 6, 45, sin(i * PI / 4) * 6, ye)])
			ce = [[cake + [S(4, 8, 0, 45, 0, rd)], 25, 50]]
			k = [[[B(11, 7, 10, 0, -1, 0, bi), roof(14, 6, 12, 0, 6, 0, ch), B(14.3, .7, 12.3, 0, 5.8, 0, cr), S(1, 2, -4, 9, 3, rd), S(1, 2, 3, 9, 3, mi), S(1, 2, 0, 11.5, 0, ye), B(2, 4, .4, 0, 0, 5, pk)], 7, 12],
				[[C(.5, .5, 13, -4, -1, 3, cr), C(4.4, 4.4, 1.2, -4, 13, 3, pk, 24, Vector3(PI / 2, 0, 0)), ring(2.6, .5, -4, 13.6, 3.7, cr, Vector3(PI / 2, 0, 0)), C(.4, .4, 9, 5, -1, -3, cr), C(3.3, 3.3, 1.2, 5, 9, -3, mi, 24, Vector3(PI / 2, 0, 0))], 0, 17],
				[[C(1.2, 5, 14, 0, 7, 0, bi, 16, Vector3(PI, 0, 0)), S(6, 10, 0, 18, 0, cr), S(5, 8, 0, 24, 0, pk), S(1.4, 2.8, 0, 31, 0, rd), C(6, 7, 8, 0, -1, 0, ch, 20)], 7, 32],
				[[C(5, 5, 4, 0, -1, 0, pk, 20), C(4.6, 4.6, 3, 0, 3, 0, cr, 20), C(5, 5, 4, 0, 6, 0, pk, 20)], 5, 10]]
			mv = [[[S(3.5, 4, 0, 0, 0, cr), S(2.6, 3.4, 2.6, -.4, 0, pk), S(2.6, 3.2, -2.6, -.2, 0, cr)], 26, 40, 300, 45, 3.0]]
			k += [[[C(9, 9, 1.2, 0, -1, 0, pk, 24), C(.7, .7, 9, 0, 0, 0, cr), C(0, 10, 5, 0, 8.6, 0, rd, 24), C(10.2, 10.2, .7, 0, 8.2, 0, cr, 24), S(1.2, 2.4, 0, 13.2, 0, ye)] + range(8).map(func(i): return C(.2, .2, 8.4, cos(i * PI / 4) * 7, 0, sin(i * PI / 4) * 7, ye)) + range(8).map(func(i): return S(1.1, 1.8, cos(i * PI / 4) * 7, 2 + (i % 2) * 1.6, sin(i * PI / 4) * 7, [mi, pk][i % 2])), 9, 15, true],   # 回る木馬の屋根
				[[ring(8, .9, 0, 0, 1, rd, Vector3(PI / 2, 0, 0)), ring(8, .9, 0, 0, -1, cr, Vector3(PI / 2, 0, 0)), S(1.6, 3.2, -8, -.5, 0, mi), S(1.6, 3.2, 8, -.5, 0, ye)], 0, 9, true],   # 飴の門
				[range(5).map(func(i): return ring(4.6, 2, 0, 1 + i * 3.7, 0, [bi, pk, ch, mi, ye][i])) + [S(2.2, 4.4, 0, 18.4, 0, rd), C(.5, .5, 19, 0, -1, 0, cr)], 7, 22, true],   # 輪菓子の塔
				[[C(10, 10, .7, 0, -1, 0, cr, 24), C(5.6, 8, 8, 0, -.3, 0, ye, 24), C(5.7, 5.7, 1.3, 0, 7.4, 0, ch, 24), S(2, 2.6, 0, 8.4, 0, cr, 14), S(1, 2, 0, 10.6, 0, rd, 10)] + range(6).map(func(i): return S(1.3, 1.6, cos(i * TAU / 6) * 8.4, -.4, sin(i * TAU / 6) * 8.4, [cr, pk][i % 2], 10)), 9, 13, true]]   # 皿にのった焼き菓子
		"machine":
			var me := mat(Color(.36, .38, .42), 0, .8, .4); var dk := mat(Color(.12, .13, .15), 0, .7, .5); var orr := mat(Color(1, .42, .08), 2.5); var pan := win(Color(.2, .22, .25), Color(1, .5, .12), .3, 1.6, Vector2(4, 1.5))
			ce = [[[B(40, 30, 40, 0, -1, 0, pan), B(30, 30, 30, 0, 29, 0, pan, Vector3(0, PI / 4, 0)), B(20, 30, 20, 0, 59, 0, pan), S(12, 24, 0, 92, 0, orr, 24), ring(20, 1.6, 0, 104, 0, me), ring(20, 1.6, 0, 104, 0, me, Vector3(PI / 2, 0, 0)), ring(26, 1.2, 0, 104, 0, dk, Vector3(.6, 0, .6))], 24, 90]]
			k = [[[B(15, 15, 15, 0, -1, 0, pan), B(11, 11, 11, 0, 14, 0, pan, Vector3(0, .5, 0)), C(.4, .4, 14, 0, 25, 0, me), S(1.3, 2.6, 0, 38, 0, orr)], 10, 26], [[C(8, 8, 9, 0, -1, 0, dk, 8), C(8.3, 8.3, .8, 0, 5, 0, orr, 8), C(5, 7, 9, 0, 8, 0, me, 8)], 8, 17],
				[[C(1, 1.6, 22, 0, -1, 0, me), C(9, .5, 4, 0, 20, 2, me, 20, Vector3(.7, 0, 0)), S(.9, 1.8, 0, 25, 4.5, orr)], 2, 26], [[B(5, 40, 5, -6, -1, 0, pan), B(5, 30, 5, 6, -1, 0, pan), B(17, 3, 3, 0, 22, 0, me)], 10, 40]]
			mv = [[[S(1.6, 3.2, 0, -1.6, 0, me), S(.7, 1.4, 0, -.7, -1.3, orr), ring(2.6, .2, 0, 0, 0, dk)], 36, 30, 260, 30, 18.0]]
			k += [[[S(8, 16, 0, 4, 0, dk, 24), ring(9.4, .6, 0, 12, 0, orr), ring(9.4, .4, 0, 12, 0, me, Vector3(PI / 2, 0, 0)), C(10, 11, 2, 0, -1, 0, me, 8)] + range(3).map(func(i): return B(1.4, 13, 1.4, cos(i * TAU / 3) * 8.6, -1, sin(i * TAU / 3) * 8.6, me)), 9, 21, true],   # 炉の球
				[[B(15, 2.4, 15, 0, -1, 0, dk)] + range(4).map(func(i): return C(2.6, 2.6, [10, 17, 23, 13][i], (i % 2 * 2 - 1) * 4, 1, (i / 2 * 2 - 1) * 4, me, 14)) + range(4).map(func(i): return C(3, 3, 1, (i % 2 * 2 - 1) * 4, [10, 17, 23, 13][i] + 1, (i / 2 * 2 - 1) * 4, orr, 14)), 8, 25, true],   # 上下する筒の束
				[[B(4, 9, 4, -9, -1, 0, pan), B(4, 15, 4, 9, -1, 0, pan), B(21, 1, 3.2, 0, 10.4, 0, dk, Vector3(0, 0, .28)), B(21, .2, .7, 0, 11.1, 0, orr, Vector3(0, 0, .28)), B(2, 2, 2, 0, 11.4, 0, me, Vector3(0, 0, .28))], 0, 17, true]]   # 運び帯の橋
		"crystal":
			var a := mat(Color(.55, .5, 1), .7, .1, .08); var b := mat(Color(.35, .9, 1), .7, .1, .08); var c := mat(Color(1, .55, .95), .7, .1, .08); var wh := mat(Color(.85, .88, 1), .15, .3, .15)
			var sp := func(h: float, w: float, ms: Array) -> Array:
				var o := []
				for i in 6:
					var q := i * 1.9; var hh := h * (1.0 - i * .13); var l := .1 + i * .07
					o.append(C(0, w, hh, sin(q) * w * i * .3 + sin(q) * sin(l) * hh / 2, -2, cos(q) * w * i * .3 + cos(q) * sin(l) * hh / 2, ms[i % ms.size()], 6, Vector3(cos(q) * l, 0, -sin(q) * l) if i else Vector3.ZERO))
				return o
			ce = [[sp.call(120.0, 11.0, [a, b, c]) + [ring(34, .8, 0, 60, 0, wh, Vector3(.2, 0, .1)), ring(26, .7, 0, 82, 0, b, Vector3(-.2, 0, .2))], 18, 100]]
			k = [[sp.call(34.0, 4.0, [a, b]), 7, 28], [sp.call(22.0, 3.4, [c, a]), 6, 18], [[C(6, 7, 8, 0, -1, 0, wh, 6), C(0, 7.5, 13, 0, 7, 0, b, 6)], 7, 17], [[C(0, 2.4, 6, 0, 12, 0, c, 6), C(2.4, 0, 6, 0, 6, 0, c, 6), C(4, 5, 1.5, 0, -1, 0, wh, 6)], 4, 3]]
			mv = [[[C(0, 1.2, 2.6, 0, 1.3, 0, c, 6), C(1.2, 0, 2.6, 0, -1.3, 0, c, 6)], 50, 25, 280, 35, 5.0]]
			k += [[[C(0, 3, 24, -6, -2, 0, a, 6, Vector3(0, 0, -.5)), C(0, 3, 24, 6, -2, 0, b, 6, Vector3(0, 0, .5)), C(0, 2.2, 5, 0, 21.5, 0, c, 6), C(2.2, 0, 5, 0, 16.5, 0, c, 6)], 0, 26, true],   # 寄りかかる二本の門
				[[S(9, 18, 0, -9, 0, wh, 10)] + sp.call(17.0, 2.4, [c, a, b]), 9, 15, true],   # 結晶の突き出た丸屋根
				[range(8).map(func(i): return C(.5, 1.7, 7 + (i % 3) * 2.5, cos(i * PI / 4) * 9, -1, sin(i * PI / 4) * 9, [a, b, c][i % 3], 6)) + [C(3, 4, 1.6, 0, -1, 0, wh, 6), C(0, 1.6, 4, 0, 3, 0, b, 6), C(1.6, 0, 4, 0, -.6, 0, b, 6)], 0, 12, true]]   # 立ち並ぶ石の輪
		"fungus":
			var stm := mat(Color(.93, .87, .74)); var rd := mat(Color(.8, .16, .1), 0, 0, .5); var pu := mat(Color(.5, .25, .65), 0, 0, .5); var wh := mat(Color(1, .97, .9)); var wd := mat(Color(.35, .22, .13)); var gl := mat(Color(1, .8, .35), 1.6); var bl := mat(Color(.25, .95, .8), 1.4)
			var mush := func(r: float, h: float, cap: Material) -> Array:
				var o := [C(r * .42, r * .55, h, 0, -1, 0, stm, 16), S(r, r * 1.1, 0, h - r * .45, 0, cap, 22), C(r * .95, r * .4, r * .25, 0, h - r * .2, 0, wh, 22), B(r * .3, r * .55, .4, 0, 0, r * .5, wd), S(r * .1, r * .2, r * .25, h * .5, r * .43, gl), S(r * .1, r * .2, -r * .25, h * .5, r * .43, gl)]
				for i in 6: o.append(S(r * .16, r * .12, cos(i * 1.05) * r * .62, h + r * .3, sin(i * 1.05) * r * .62, wh, 8))
				return o
			ce = [[mush.call(30.0, 48.0, rd), 16, 70]]
			k = [[mush.call(8.0, 8.0, rd), 5, 13], [mush.call(10.0, 13.0, pu), 6, 19], [mush.call(6.0, 5.0, mat(Color(.85, .55, .2))), 4, 8], [[C(.3, .5, 4, -4, -1, 3, stm), S(1.6, 2, -4, 2.6, 3, bl), C(.3, .4, 3, 4, -1, -2, stm), S(1.2, 1.5, 4, 1.7, -2, bl), C(.3, .5, 6, 1, -1, 5, stm), S(2, 2.4, 1, 4.4, 5, bl)], 0, 6]]
			mv = [[[S(.35, .7, 0, 0, 0, mat(Color(.6, 1, .7), 3), 6)], 90, 10, 280, 9, 2.0]]
			k += [[[C(2.4, 3.6, 28, 0, -1, 0, wd, 12), S(3.4, 4, 0, 25.4, 0, pu, 16)] + range(7).map(func(i): return C(4.6 - i * .35, 2.6 - i * .2, 1.1, cos(i * 2.1) * 3.6, 3 + i * 3.4, sin(i * 2.1) * 3.6, [rd, pu][i % 2], 14)) + range(7).map(func(i): return S(.35, .7, cos(i * 2.1) * 6.4, 2.6 + i * 3.4, sin(i * 2.1) * 6.4, gl, 8)), 4, 29, true],   # 棚きのこの塔
				[[S(6.5, 11, 0, -2, 0, wh, 18), S(4.4, 7.5, 6.5, -1.5, 3, wh, 16), S(3.4, 5.6, -5.5, -1.2, -4, wh, 16), B(1.7, 2.8, .5, 0, -.5, 6.2, wd), S(.5, 1, 2.4, 3, 5.8, gl, 8), S(.5, 1, -2.4, 3, 5.8, gl, 8)], 7, 9, true],   # ほこり茸の家
				[[ring(8, 1, 0, -1, 0, stm, Vector3(PI / 2, 0, 0)), S(2.6, 2.6, 0, 7, 0, pu, 16), S(1.6, 1.6, -4.5, 5.6, 0, rd, 14), S(1.6, 1.6, 4.5, 5.6, 0, rd, 14)] + range(5).map(func(i): return S(.55, 1.1, (i - 2) * 2.4, 4.6 - absf(i - 2) * 1.5, 0, bl, 8)), 0, 10, true]]   # 菌糸の門
		"primeval":
			var th := mat(Color(.62, .48, .26)); var wd := mat(Color(.33, .22, .13)); var bo := mat(Color(.9, .86, .74)); var gr := mat(Color(.3, .42, .22)); var br := mat(Color(.45, .3, .2)); var fi := mat(Color(1, .5, .1), 3); var st := mat(Color(.45, .43, .4))
			var bones := [S(5, 7, 0, 0, -34, bo)]
			for i in 7:
				bones.append(B(2.4, 2, 5, 0, 19, -20 + i * 7, bo))
				for s in [-1, 1]: bones.append_array([B(1.2, 15, 1.4, s * 9, 5.5, -20 + i * 7, bo, Vector3(0, 0, s * .15)), B(1.2, 11, 1.4, s * 5, 15.5, -20 + i * 7, bo, Vector3(0, 0, s * 1.1)), B(1.1, 8, 1.2, s * 8.6, -1.5, -20 + i * 7, bo, Vector3(0, 0, -s * .25))])
			ce = [[bones, 0, 20]]
			k = [[[C(0, 5.5, 8, 0, -1, 0, th, 12), B(1.8, 3, .5, 0, 0, 3.8, wd), B(.2, 4, .2, .3, 6, 0, wd, Vector3(0, 0, .4))], 5, 7], [[B(2.4, 11, 2, -4, -1, 0, st), B(2.4, 11, 2, 4, -1, 0, st), B(12, 2, 2.6, 0, 10, 0, st)], 0, 12],
				[[C(0, 1.6, 2.6, 0, 0, 0, fi, 7), B(4, .6, .6, 0, 0, 0, wd, Vector3(0, .6, 0)), B(4, .6, .6, 0, 0, 0, wd, Vector3(0, 2.1, 0)), S(1, 1.2, 4, -.3, 3, st), S(1, 1.2, -4, -.3, 2, st)], 0, 3], [[C(.5, .8, 11, 0, -1, 0, wd)] + range(9).map(func(i): return B(1.4, .15, 7, sin(i * .7) * 3, 9.3, cos(i * .7) * 3, gr, Vector3(.4, i * .7, 0))), 0, 11]]
			var bron := [S(4.6, 8, 0, 6, 0, gr), S(3.8, 6.5, 0, 6.4, 4, gr), C(1, 2.2, 13, 0, 8.6, -7.3, gr, 10, Vector3(-.6, 0, 0)), S(1.5, 2.2, 0, 19.6, -11.6, gr), C(.2, 2.2, 15, 0, 1, 13, gr, 10, Vector3(PI / 2 + .12, 0, 0))]
			var trex := [S(2.4, 5, 0, 4.6, 0, br), S(1.9, 3.8, 0, 7, -2, br), B(2, 2.4, 4, 0, 9.4, -4.4, br), B(1.7, .6, 3.4, 0, 8.6, -4.2, bo), C(.2, 1.7, 9, 0, 2, 5.6, br, 9, Vector3(PI / 2, 0, 0)), B(.4, 1.6, .4, 1.4, 6, -3.4, br, Vector3(.7, 0, 0)), B(.4, 1.6, .4, -1.4, 6, -3.4, br, Vector3(.7, 0, 0))]
			for s in [-1, 1]:
				bron.append_array([C(1, 1.2, 8, s * 2.6, -.2, -2.6, gr, 9), C(1, 1.2, 8, s * 2.6, -.2, 4, gr, 9)])
				trex.append_array([C(.9, .6, 6, s * 1.5, -.2, .4, br, 8), B(1.2, .5, 2.4, s * 1.5, 0, -.4, br)])
			mv = [[bron, 9, 250, 420, 0, 2.2], [trex, 5, 270, 460, 0, 5.0], [[S(.7, 1, 0, -.5, 0, br), B(6, .15, 1.8, 3, 0, 0, br, Vector3(0, -.2, .15)), B(6, .15, 1.8, -3, 0, 0, br, Vector3(0, .2, -.15)), C(0, .4, 3, 0, -1.5, -1.6, bo, 6, Vector3(-PI / 2, 0, 0))], 9, 60, 350, 60, 15.0]]
			k += [[range(4).map(func(i): return B(.5, 12.5, .5, (i % 2 * 2 - 1) * 3, -1, (i / 2 * 2 - 1) * 3, wd)) + [B(8, .5, 8, 0, 9, 0, wd), C(0, 5.6, 5, 0, 10.4, 0, th, 10), B(1.2, 11.5, .3, 0, -1, 4.6, wd, Vector3(.22, 0, 0)), B(.3, 1.2, 8, 3.9, 9.5, 0, wd), B(.3, 1.2, 8, -3.9, 9.5, 0, wd)], 0, 15, true],   # 高床の見張り台
				[range(7).map(func(i): return B(2.2, 6.5 + (i % 3) * 1.5, 1.4, cos(i * TAU / 7) * 9, -1, sin(i * TAU / 7) * 9, st, Vector3(0, -i * TAU / 7 + PI / 2, 0))) + [C(0, 1.6, 2.6, 0, 0, 0, fi, 7), B(4, .6, .6, 0, 0, 0, wd, Vector3(0, .6, 0)), B(4, .6, .6, 0, 0, 0, wd, Vector3(0, 2.1, 0)), B(4.4, 1.4, 3, 0, -1, -4, st)], 0, 10, true],   # 立石の輪
				[[roof(11, 7.5, 18, 0, -1, 0, th), B(.45, .45, 19.5, 0, 6.2, 0, wd), C(.15, .8, 9, -2.6, -1, 10.5, bo, 8, Vector3(0, 0, -.3)), C(.15, .8, 9, 2.6, -1, 10.5, bo, 8, Vector3(0, 0, .3)), B(2.4, 3.4, .4, 0, -1, 9.1, wd)], 7, 8, true]]   # 牙の門の長屋
		"colony":
			var wh := mat(Color(.9, .91, .93), 0, .2, .4); var gl := glass(Color(.55, .8, 1, .3)); var orr := mat(Color(.95, .45, .1)); var so := mat(Color(.06, .1, .3), 0, .6, .15); var gr := mat(Color(.15, .45, .17)); var li := mat(Color(1, .8, .4), 2); var dk := mat(Color(.25, .26, .28), 0, .5)
			ce = [[[S(30, 52, 0, -26, 0, gl, 32), C(30.5, 31, 3, 0, -1, 0, wh, 32), C(4, 6, 18, 0, -1, 0, win(Color(.9, .9, .92), Color(1, .85, .5), .5), 12), S(5, 9, 13, 1, 6, gr), S(4, 7, -12, 1, 9, gr), S(5, 8, -9, 1, -13, gr)], 0, 26],
				[[C(2.5, 3.5, 44, 0, 4, 0, wh, 18), C(0, 2.5, 10, 0, 48, 0, orr, 18), B(.6, 10, 7, 0, 4, 4, orr), B(7, 10, .6, 0, 4, 0, orr), B(4, 52, 4, 11, -1, 0, dk), B(8, 1, 2, 6, 36, 0, dk), C(14, 15, 1.5, 0, -1, 0, dk, 20)], 7, 55]]
			k = [[[S(9, 15, 0, -7.5, 0, wh, 20), B(3.4, 4.5, 5, 0, -1, 8, wh), B(2, 3, .3, 0, 0, 10.6, li), ring(8.2, .4, 0, 3, 0, orr)], 9, 7], [[C(4, 4, 19, 0, -5, 0, wh, 16, Vector3(PI / 2, 0, 0)), C(4.2, 4.2, 1.4, 0, 3.8, 5, orr, 16, Vector3(PI / 2, 0, 0)), B(1, 1, 12, 3.7, 4.5, 0, li)], 8, 8],
				[[B(1, 5, 1, -5, -1, 0, dk), B(9, .3, 14, -5, 4, 0, so, Vector3(0, 0, .4)), B(1, 5, 1, 7, -1, 0, dk), B(9, .3, 14, 7, 4, 0, so, Vector3(0, 0, .4))], 0, 6], [[C(6, 6, 9, 0, -1, 0, wh, 16), S(6, 6, 0, 5, 0, wh, 16), C(.3, .5, 16, 0, 10, 0, dk), S(.6, 1.2, 0, 26, 0, li)], 6, 11]]
			mv = [[[B(3, 1.2, 5, 0, 1, 0, wh), B(2.6, 1.2, 2, 0, 2.2, -1.2, gl), B(3.6, .3, 1, 0, 2, 2, so)] + [-1, 1].map(func(s): return C(.8, .8, .6, s * 1.7, .1, -1.6, dk, 12, Vector3(0, 0, PI / 2))) + [-1, 1].map(func(s): return C(.8, .8, .6, s * 1.7, .1, 1.6, dk, 12, Vector3(0, 0, PI / 2))), 8, 260, 300, 0, 6.0]]
			k += [[[C(6, 6, 20, 0, -10, 0, gl, 18, Vector3(PI / 2, 0, 0)), B(13, .6, 21, 0, -1, 0, dk)] + range(4).map(func(i): return ring(6, .25, 0, 0, -9 + i * 6, wh, Vector3(PI / 2, 0, 0))) + range(6).map(func(i): return S(1.5, 2.4, (i % 2 * 2 - 1) * 2.6, -.5, -7.5 + (i / 2) * 7.5, gr, 10)), 7, 6, true],   # 畑の覆い
				[[C(.9, 1.3, 10, 0, -1, 0, dk), C(9, .6, 3.6, 0, 8.4, 2, wh, 24, Vector3(.6, 0, 0)), C(.12, .12, 6, 0, 10.5, 4.4, dk, 6, Vector3(.6, 0, 0)), S(.6, 1.2, 0, 14.6, 6.4, li), B(4, 3, 4, -5, -1, -5, wh)], 4, 16, true],   # 電波を聴く大皿
				[range(3).map(func(i): return S(4.2, 8.4, [-5, 5, 0][i], 2, [-3.5, -3.5, 5][i], wh, 18)) + range(3).map(func(i): return C(1.6, 2.6, 3.6, [-5, 5, 0][i], -1, [-3.5, -3.5, 5][i], dk, 10)) + [B(10, .5, .5, 0, 3, -3.5, orr), B(.5, .5, 8, 2.5, 3, .8, orr, Vector3(0, .55, 0))], 9, 11, true]]   # 燃料の球
	return {"centers": ce, "kinds": k, "movers": mv}

# 街角の小物(Interiors の家具を流用)
const STREET := {"earth": "lamp", "future": "lamp", "cyber": "lamp", "ancient": "torch", "egypt": "torch", "wafu": "lantern", "medieval": "lamp", "steam": "lamp", "ruins": "rubble", "candy": "lolli", "machine": "lamp", "crystal": "crystal", "fungus": "mush", "primeval": "bones", "colony": "lamp"}
static func street(t: String) -> ArrayMesh:
	var i: Dictionary = INFO[t]
	if STREET[t] == "lamp":
		var me := mat(Color(.16, .17, .19), 0, .6, .45); var li := mat(i.get("line", Color(1, .85, .6)), 2.5)
		return Shape.merge([C(.16, .26, .5, 0, 0, 0, me), C(.07, .1, 5, 0, .4, 0, me), B(.09, .09, 1.5, 0, 5.3, -.6, me), B(.3, .12, .75, 0, 5.2, -1.2, me), B(.22, .04, .62, 0, 5.17, -1.2, li), C(.13, .13, .08, 0, 1.4, 0, me)])
	var r := RandomNumberGenerator.new()
	return Shape.merge(Interiors.furniture(STREET[t], t, r))
