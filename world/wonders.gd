class_name Wonders
# 地球の自然遺産。種類ごとの形を、設計図 (whorl.gd) の場所に据える。火山と高峰の形は、種類の中の何番目かで決まる (_carved)
# [名前, 種類]
const SITES := [
	["富士山", "火山"], ["キリマンジャロ", "火山"], ["サガルマータ", "高峰"], ["グランドキャニオン", "卓状台地"], ["武陵源", "石柱林"], ["ハロン湾", "海の奇岩"],
	["イグアスの滝", "滝"], ["パムッカレ", "石灰棚"], ["ロス・グラシアレス", "氷河"], ["グレートバリアリーフ", "珊瑚礁"], ["レッドウッド", "巨木の森"], ["ナミブ砂海", "砂丘"]]
# 種類: [置ける所 (1 陸 / -1 海 / 0 どちらでも), 足もとの半径 (草木を生やさない), Planet.spared を置かない半径 (0 なら岩の真下だけ), 高さ (目印を出す所)]
const KINDS := {"火山": [0, 135, 118, 160], "高峰": [1, 120, 85, 230], "卓状台地": [1, 110, 0, 85], "石柱林": [1, 75, 0, 120], "海の奇岩": [-1, 75, 0, 90],
	"滝": [1, 125, 0, 75], "石灰棚": [1, 70, 0, 40], "氷河": [0, 85, 0, 60], "珊瑚礁": [-1, 75, 0, 8], "巨木の森": [1, 70, 0, 110], "砂丘": [1, 130, 0, 30]}
static var _made := {}

static func build(p: Planet) -> void:   # 場所と向きは world/whorl.gd が決める
	for s: Array in SITES:
		var k: Array = KINDS[s[1]]; var dir := Whorl.spot(s[0]); var n := MeshInstance3D.new()
		n.transform = Transform3D(Whorl.stand(s[0]), dir * (p.R + maxf(p.natural_height(dir), p.sea)))
		n.mesh = mesh(s[1], s[0], func(a: float, far := 128.0) -> Array: return _ground(p, n.transform, a, far))
		n.set_meta("name", s[0]); n.set_meta("r", k[1]); n.set_meta("wall", k[2]); n.set_meta("top", k[3])
		p.add_child(n); p.wonders.append(n)
	for n in p.wonders:
		if n.get_meta("name") in Flock.OVER: Flock.dress(n)
		match kind_of(n):
			"滝": Falls.dress(p, n)
			"氷河": Grotto.dress(p, n)
			"巨木の森": Redwoods.dress(n)
			"石柱林": Pillars.dress(p, n)
			"卓状台地": var c := Cave.new(n, CAVE); c.song = "canyon"; c.stuff = Stuff.new({"base": Vector3(.105, .070, .036), "cut": Vector3(.20, .12, .06), "high": Vector3(.62, .50, .42), "low": Vector3(.13, .07, .05), "key": Vector3(.85, .62, .42), "spring": .15, "tone": .7, "loose": true, "tile": Vector2(2.4, 2.4)}); p.caves.append(c); p.dwellers.append([c, Breather.new, Prewarm.steps.bind(Breather.kit)])   # 残っているのは、グランドキャニオンだけ
			"石灰棚": Pamukkale.dress(p, n)
			"海の奇岩": p.lumen = Lumen.new(p, n); p.add_child(p.lumen)
			"火山": if n.mesh.has_meta("snow") and n.mesh.has_meta("lake"):
				Lava.dress(n)
				if n.get_meta("name") == "キリマンジャロ": var c := Cave.new(n, Lava.CELLAR); c.song = "void"; c.stuff = Stuff.new({"base": Vector3(.035, .030, .034), "cut": Vector3(.11, .090, .085), "high": Vector3(.26, .18, .16), "low": Vector3(.38, .070, .018), "key": Vector3(.60, .17, .055), "tone": .75, "borrow": .35}); var skin: ShaderMaterial = n.mesh.surface_get_material(0); skin.set_meta("hole", true); skin.set_shader_parameter("route", Lava.CELLAR); p.caves.append(c); p.dwellers.append([c, Umbra.new, Prewarm.steps.bind(Umbra.kit)])

# 中心が高く、縁へ下がる山なりの面。f(中心からの割合 0〜1, その場所のゆらぎ -1〜1) が高さ。縁は地面の下へ沈めて、斜面でも浮かない
static func _mound(r: float, f: Callable, m: Material, sd := 0, at := Vector3.ZERO) -> Array:
	const RINGS := 26; const SEGS := 43
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := FastNoiseLite.new(); n.seed = sd; n.frequency = 1.3; n.fractal_octaves = 4
	var v := func(i: int, j: int) -> Vector3:
		var u := float(i) / RINGS; var a := TAU * (j % SEGS) / SEGS; var q := Vector3(cos(a), 0, sin(a)) * u
		return q * r + Vector3.UP * (f.call(u, n.get_noise_3dv(q * 1.6) * 2) - 30 * u * u)
	for i in RINGS: for j in SEGS:
		for t in [[v.call(i, j), v.call(i + 1, j), v.call(i, j + 1)], [v.call(i, j + 1), v.call(i + 1, j), v.call(i + 1, j + 1)]]:
			if (t[1] - t[0]).cross(t[2] - t[0]).y > 0: t = [t[0], t[2], t[1]]   # 面は上向きに (表は時計回り)
			for q in t: st.add_vertex(q)
	st.generate_normals()
	return [st.commit(), Transform3D(Basis(), at), m]

# 山の裾が触れる所の地面: [色, 山の根もとから見た高さ, 色が変わりきるまでの高さ]。色は shaders/terrain.gdshader の、草木を除いたおおまかな写し。水に入る所は、波に洗われた黒い岩
static func _ground(p: Planet, at: Transform3D, a: float, far: float) -> Array:
	var dir := (at * Vector3(cos(a) * far, 0, sin(a) * far)).normalized(); var h := p.natural_height(dir); var base := at.origin.length() - p.R + far * far / (2 * p.R)   # 星の丸みで、離れるほど地面は下がる
	if h < p.sea + 1: return [Color(.095, .09, .088), p.sea - base, 16.0]
	var tex := func(q: Vector2) -> float: return Planet.detail_img.get_pixel(posmod(int(q.x * 512), 512), posmod(int(q.y * 512), 512)).r
	var lin := func(c: Color) -> Vector3: return Vector3(pow(c.r, 1.75), pow(c.g, 1.75), pow(c.b, 1.75))
	var lp := dir * (p.R + h); var big: float = tex.call(Vector2(lp.y, lp.z) * .0013) - .5; var wv := p.moisture(dir, p.lowness(h)); var cold := p.chill(dir) + big * .25; var t := h / p.amp
	var c: Vector3 = lin.call(p.body.cols[0]).lerp(lin.call(p.body.cols[1]), maxf(smoothstep(.02, .14, t), smoothstep(-.42, -.12, wv) * .9)).lerp(lin.call(p.body.cols[2]), smoothstep(.75, 1.0, cold)) * Vector3(.9, .93, .87)
	c = c.lerp(c * Vector3(.4, .52, .34), smoothstep(-.08, .06, wv) * .85).lerp(Vector3(.33, .255, .14), smoothstep(-.26, -.5, wv) * .7)
	c *= minf(1, .14 / c.dot(Vector3(.3, .6, .1)))   # 斜面は日を正面から受ける。乾いた砂の色のままでは、裾だけが白く浮く
	c = c.lerp(Vector3(.62, .68, .78), smoothstep(.78, .9, cold)) * .7
	c = c.lerp(c.dot(Vector3(.4, .4, .2)) * Vector3(1.3, 1, .66), .6 * smoothstep(.9, .78, cold))   # 芝のすき間の土
	return [Color(pow(c.x, .4545), pow(c.y, .4545), pow(c.z, .4545)), h - base, 30.0]

# 一つずつ彫った火山と高峰。world/peaks.py が作った高さ・雪・岩の明るさを、輪と放射の網に載せる。色は頂点に持たせ、雪の量は a に入れる (surface.gdshader の岩が、雪の縁をざらつかせる)
static var _heights := PackedByteArray()
static func _carved(kind: String, name: String, ground: Callable) -> ArrayMesh:
	if _heights.is_empty(): _heights = FileAccess.get_file_as_bytes("res://world/peaks.bin").decompress_dynamic(-1, FileAccess.COMPRESSION_DEFLATE)
	var fire := kind == "火山"; var wide := 146.0 if fire else 126.0; var RINGS := 44 if fire else 56; var SEGS := 96 if fire else 132; var n := (RINGS + 1) * SEGS   # peaks.py の NET・WIDE と同じ
	var o := SITES.filter(func(s): return s[1] == kind).map(func(s): return s[0]).find(name) * n * 4 + (0 if fire else 2 * 45 * 96 * 4)   # 火山が二つ、そのあとに高峰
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
static func kind_of(n: Node3D) -> String: var i := SITES.find_custom(func(s): return s[0] == n.get_meta("name")); return SITES[i][1] if i >= 0 else ""   # 地球のほかの星の異物には、種類がない
# 湯に浸かる分だけ、足の高さを上げ下げする。石灰棚の湯には胸まで
static func wet(kind: String, l: Vector3) -> float:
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
		if name == "": name = SITES.filter(func(s): return s[1] == kind)[0][0]
		if not _made.has(name): _made[name] = Lava.mesh(name) if Lava.FORMS.has(name) and ResourceLoader.exists(Lava.baked(name)) else _carved(kind, name, ground)
		return _made[name]
	if name == "グランドキャニオン" or kind == "卓状台地" and name == "":
		if not _made.has(kind): _made[kind] = _canyon(ground)
		return _made[kind]
	if _made.has(kind): return _made[kind]
	var r := RandomNumberGenerator.new(); r.seed = kind.hash()
	var spot := func(far: float) -> Vector3: var a := r.randf() * TAU; return Vector3(cos(a), 0, sin(a)) * sqrt(r.randf()) * far
	var parts := []
	match kind:
		"海の奇岩": _made[kind] = _karst(); return _made[kind]
		"石柱林": _made[kind] = Pillars.mesh(); return _made[kind]
		"滝": return Falls.form.rock()   # 水は Falls.dress が付ける
		"石灰棚": _made[kind] = Pamukkale.mesh(); return _made[kind]   # 白い石灰の棚が段々に重なり、棚ごとに青い湯をたたえる丘。中に空洞がある
		"氷河": return Grotto.mesh()
		"珊瑚礁":   # 浅い海に、色とりどりの珊瑚が輪になって水面へ顔を出す。輪の中は明るい礁湖
			parts.append(Themes.C(70, 82, 6, 0, -7, 0, Themes.mat(Color(.78, .8, .68), 0, 0, .8, 0), 30)); var lagoon := Themes.mat(Color(.3, .8, .78), 0, 0, .1, 9); lagoon.set_meta("water", true); parts.append(Themes.C(46, 46, .5, 0, -.9, 0, lagoon, 30))   # 水は割れない (breakage.gd)
			var cols := [Color(.9, .45, .5), Color(.95, .6, .25), Color(.6, .35, .75), Color(.92, .88, .8), Color(.3, .7, .6)]
			for i in 34:
				var a := i * TAU / 34 + r.randfn() * .05; var d := r.randf_range(47, 66); var w := r.randf_range(3, 7)
				parts.append(Shape.blob(w, w * r.randf_range(.4, .8), w, cos(a) * d, r.randf_range(-1.6, .2), sin(a) * d, Themes.mat(cols[i % cols.size()], 0, 0, .7, 0)))
		"巨木の森": _made[kind] = Redwoods.mesh(); return _made[kind]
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
		for k in v.size(): var wide := 1 + v[k].y / Galaxy.EARTH_R; v[k].x *= wide; v[k].z *= wide   # 地球の半径
		a[Mesh.ARRAY_VERTEX] = v; out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); out.surface_set_material(i, m.surface_get_material(i))
	return out
