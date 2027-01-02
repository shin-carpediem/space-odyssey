class_name Reef
# グレートバリアリーフ。浅い礁が輪になって、明るい礁湖を囲む。輪の外は急に深くなり、ひとすみに白い砂の洲が顔を出す。
# 珊瑚は、潮の引いた時に見える姿: 頭が海面のあたりでそろい、色は褐色、オリーブ、くすんだ紫。座標は遺産の節で、y は海面から。星の丸みの分は、置く時に下げる
const WIDE := 84.0; const SPOKES := 110
const RINGS: Array[float] = [0, 5, 10, 15, 20, 25, 30, 34, 38, 41, 44, 47, 50, 53, 56, 58, 60, 62, 64, 66, 69, 73, 78, 84]
const CAY := Vector2(-17, 12)   # 砂の洲
static var _noise: FastNoiseLite

static func mesh() -> ArrayMesh:
	_noise = FastNoiseLite.new(); _noise.seed = 11; _noise.frequency = .05; _noise.fractal_octaves = 3
	var r := RandomNumberGenerator.new(); r.seed = 5; var skin := Shape.shader("coral", {"R": Galaxy.EARTH_R}); var thin := Shape.shader("coral", {"R": Galaxy.EARTH_R}); thin.set_meta("thin", true)   # thin: 体が通り抜け、欠ける時は株ごと落ちる枝
	var parts := [[_floor(), Transform3D(), skin]]
	var domes := [Color(.50, .42, .25), Color(.43, .41, .24), Color(.58, .47, .27), Color(.40, .33, .30)].map(func(c): return _dome(r, c, r.randf_range(.55, .8)))
	var tables := [Color(.47, .37, .25), Color(.42, .43, .27), Color(.44, .34, .38)].map(func(c): return _table(r, c))
	var horns := [[Color(.42, .31, .19), Color(.86, .80, .66)], [Color(.55, .46, .26), Color(.90, .84, .62)], [Color(.33, .31, .44), Color(.58, .60, .82)], [Color(.37, .39, .22), Color(.72, .74, .50)], [Color(.52, .34, .32), Color(.86, .68, .62)]].map(func(q): return _horn(r, q[0], q[1]))
	var block := _dome(r, Color(.30, .29, .26), 2.0, .33)
	var put := func(m: Mesh, at: Vector2, big: float, sink: float, high: float, what: Material) -> void:   # high: 頭の高さの上限。潮の引いた海面より上には伸びない
		var y := level(at); var tall := minf(big, high - y + sink * big) if high < 9 else big; if tall < .25: return
		parts.append([m, Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3(big, tall, big)), Vector3(at.x, y - sink * tall - _dip(at.length()), at.y)), what])
	# 群れ: 礁の上に、同じ種類がかたまって生える。礁湖には、離れた根がいくつか
	for i in 78:
		var a := i * 2.39996; var far := r.randf_range(43, 65) * _rim(a) if i < 66 else r.randf_range(8, 34); var mid := Vector2(cos(a), sin(a)) * far
		if mid.distance_to(CAY) < 19 or level(mid) < -3.4: continue
		var kind := r.randf(); var horn: Mesh = horns[r.randi() % 5]; var table: Mesh = tables[r.randi() % 3]
		for j in r.randi_range(4, 7):
			var at := mid + Vector2.RIGHT.rotated(r.randf() * TAU) * r.randf_range(.3, 4.2); var high := r.randf_range(-.1, .55) if i < 66 else r.randf_range(-.3, .1)
			if kind < .55: put.call(horn, at, r.randf_range(1.0, 2.2), .1, high, thin)
			elif kind < .75: put.call(table, at, r.randf_range(.7, 1.9), .0, high - .15, skin)
			if j < 2: put.call(domes[r.randi() % 4], at + Vector2(r.randf_range(-3, 3), r.randf_range(-3, 3)), r.randf_range(.5, 1.9), .25, high - .1, skin)
	for i in 9: var a := i * TAU / 9 + r.randf_range(-.25, .25); put.call(block, Vector2(cos(a), sin(a)) * r.randf_range(57, 62) * _rim(a), r.randf_range(1.5, 2.9), .3, 99.0, skin)   # 嵐が礁の縁へ打ち上げた、黒ずんだ石灰岩
	_noise = null; return Shape.merge(parts)

static func _dip(far: float) -> float: return far * far / (2 * Galaxy.EARTH_R)
static func _rim(a: float) -> float: return 1 + .16 * _noise.get_noise_2d(cos(a) * 22, sin(a) * 22) + .05 * _noise.get_noise_2d(cos(a) * 90, sin(a) * 90)
# 底の高さ
static func level(q: Vector2) -> float:
	var a := q.angle(); var u := q.length() / _rim(a); var n := _noise.get_noise_2d(q.x * 1.6, q.y * 1.6); var fine := _noise.get_noise_2d(q.x * 7, q.y * 7)
	var gap := smoothstep(.22, .42, _noise.get_noise_2d(cos(a) * 34 + 200, sin(a) * 34))   # 礁の切れ目。潮の通り道
	var flat := lerpf(-1.45 + n * .5, -3.2, gap) + (1.35 + n * .9) * smoothstep(50, 57, u) * (1 - gap); var y := lerpf(-2.7 + n * .6, flat, smoothstep(36, 46, u + n * 5))
	y = lerpf(y, -11.0 + 6 * n, pow(smoothstep(60, 86, u + 1.1 * sin(a * 41 + n * 4) * smoothstep(60, 66, u)), .8))   # 外の斜面。波が彫った溝が並ぶ
	return maxf(y + fine * .28, .75 - pow(q.distance_to(CAY) / 15.0 * (1 + n * .5), 2) * 2.2 + n * .2)

static func _floor() -> ArrayMesh:   # 下まで閉じた一つの塊
	var st := _begin(); var tint := func(q: Vector2, y: float) -> Color:
		var u := q.length() / _rim(q.angle()); var n := _noise.get_noise_2d(q.x * 3 + 70, q.y * 3); var hard := clampf(smoothstep(39, 46, u + n * 9) + smoothstep(.25, .5, n) * .7, 0, 1) * smoothstep(8, 17, q.distance_to(CAY))
		var c := Color(.84, .79, .66).lerp(Color(.47, .42, .30), hard * .85).lerp(Color(.52, .48, .38), smoothstep(-2, -4, y) * smoothstep(58, 64, u)); c.a = hard / 3; return c
	for i in RINGS.size(): for j in SPOKES:
		var q := Vector2.RIGHT.rotated(j * TAU / SPOKES) * RINGS[i]; var y := level(q); st.set_color(tint.call(q, y)); st.add_vertex(Vector3(q.x, y - _dip(q.length()), q.y))
	for j in SPOKES: var q := Vector2.RIGHT.rotated(j * TAU / SPOKES) * (WIDE + 2); st.set_color(Color(.2, .2, .17, .33)); st.add_vertex(Vector3(q.x, -24, q.y))
	for i in RINGS.size(): _band(st, i * SPOKES, SPOKES)
	_lid(st, RINGS.size() * SPOKES, SPOKES, Vector3(0, -24, 0), Color(.2, .2, .17, .33), (RINGS.size() + 1) * SPOKES)
	st.generate_normals(); return st.commit()

# 塊の珊瑚。低い丸い山で、頭は干上がって平らになり、白っぽく死んでいる。flat: 平らになる高さ (1 を超えれば丸いまま) / kind: shaders/coral.gdshader の種類
static func _dome(r: RandomNumberGenerator, c: Color, flat: float, kind := .66) -> ArrayMesh:
	const SEG := 12; const N := 6; var st := _begin(); var sd := r.randf() * 500; var rough := .5 if kind < .5 else .22
	for i in N: for j in SEG:
		var a := j * TAU / SEG; var t := lerpf(.16, 2.0, float(i) / (N - 1)); var d := Vector3(sin(t) * cos(a), cos(t), sin(t) * sin(a)); var k := 1 + rough * _noise.get_noise_3dv(d * 24 + Vector3.ONE * sd) * 2
		var v := d * k * Vector3(1, .85, 1); v.y = minf(v.y, flat + .04 * _noise.get_noise_2d(v.x * 60 + sd, v.z * 60)); var old := c.lerp(Color(.66, .62, .52), .75 * smoothstep(flat - .1, flat - .01, v.y)); old.a = kind; st.set_color(old); st.add_vertex(v)
	for i in N - 1: _band(st, i * SEG, SEG)
	var top := c.lerp(Color(.66, .62, .52), .75 if flat < 1 else 0.0); top.a = kind; c.a = kind
	_lid(st, 0, SEG, Vector3(0, minf(.85, flat), 0), top, N * SEG, true); _lid(st, (N - 1) * SEG, SEG, Vector3(0, -.4, 0), c, N * SEG + 1); st.generate_normals(); return st.commit()

# 卓状の珊瑚。細い柄の上に、ふちの不ぞろいな薄い板が広がる。高さ 1 で、ふちほどわずかに上がる
static func _table(r: RandomNumberGenerator, c: Color) -> ArrayMesh:
	const SEG := 16; var st := _begin(); var sd := r.randf() * 500; var rim := range(SEG).map(func(j): var a: float = j * TAU / SEG; return 1 + .3 * _noise.get_noise_2d(cos(a) * 30 + sd, sin(a) * 30) + r.randf_range(-.05, .05))
	for q: Array in [[.3, .88, 0.0], [.72, .93, .1], [1.0, 1.0, .75], [.97, .93, .5], [.5, .78, -.45], [.16, .5, -.6], [.24, -.1, -.6]]:   # [半径, 高さ, 明るさ]
		var col := c.lerp(Color(.82, .76, .62), q[2]) if q[2] >= 0 else c.darkened(-q[2]); col.a = .85; var even := smoothstep(.3, .1, float(q[0]))
		for j in SEG: var a := j * TAU / SEG; var far: float = q[0] * lerpf(rim[j], 1, even); st.set_color(col); st.add_vertex(Vector3(cos(a) * far, q[1], sin(a) * far))
	for i in 6: _band(st, i * SEG, SEG)
	c.a = .85; _lid(st, 0, SEG, Vector3(0, .87, 0), c, 7 * SEG, true); _lid(st, 6 * SEG, SEG, Vector3(0, -.1, 0), c, 7 * SEG + 1); st.generate_normals(); return st.commit()

# 枝珊瑚の茂み。根もとから外へ反りながら枝分かれし、先だけが明るい。高さはおよそ 1。数が多いので、枝は三角の筒
static func _horn(r: RandomNumberGenerator, c: Color, tip: Color) -> ArrayMesh:
	var st := _begin(); var n := [0]; tip = tip.lerp(c, .35); c.a = 1; tip.a = 1
	var limb := func(at: Array, w: float, cols: Array) -> void:   # 先の細い枝。at は節の場所
		var way: Vector3 = (at[-1] - at[0]).normalized(); var x := way.cross(Vector3(.3, .2, .9)).normalized(); var z := way.cross(x)
		for i in at.size(): st.set_color(cols[i]); for j in 3: st.add_vertex(at[i] + (x * cos(j * TAU / 3) + z * sin(j * TAU / 3)) * w * lerpf(1, .35, float(i) / (at.size() - 1)))
		for i in at.size() - 1: _band(st, n[0] + i * 3, 3)
		n[0] += 3 * at.size()
	for i in 11:
		var a := i * 2.39996; var out := sqrt((i + .5) / 11.0); var way := Vector3(cos(a) * out * .9, 1, sin(a) * out * .9).normalized(); var far := r.randf_range(.75, 1.05) * (1 - .18 * out)
		var from := Vector3(cos(a), 0, sin(a)) * out * .32 - Vector3.UP * .1; var mid := from + way * far * .5; limb.call([from, mid, mid + (way * 1.5 + Vector3.UP * .35).normalized() * far * .5], .06, [c.darkened(.45), c, tip])
		for k in 2: var b := r.randf() * TAU; var at := mid - way * far * .15 * k; limb.call([at, at + (way * .8 + Vector3(cos(b), .1, sin(b)) * .75).normalized() * far * r.randf_range(.34, .5)], .042, [c, tip])
	st.generate_normals(); return st.commit()

static func _begin() -> SurfaceTool: var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); return st
# 輪 from と、その次の輪のあいだを、外向きに張る
static func _band(st: SurfaceTool, from: int, n: int) -> void:
	for j in n: var k := (j + 1) % n; for v: int in [j, j + n, k, k, j + n, k + n]: st.add_index(from + v)
static func _lid(st: SurfaceTool, from: int, n: int, mid: Vector3, c: Color, at: int, top := false) -> void:
	st.set_color(c); st.add_vertex(mid)
	for j in n: var k := (j + 1) % n; for v: int in ([at, from + j, from + k] if top else [at, from + k, from + j]): st.add_index(v)
