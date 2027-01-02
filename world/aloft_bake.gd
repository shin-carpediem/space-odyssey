extends SceneTree
# 浮いた街の別世界 (aloft.gd) の形を aloft.res に作り置く道具。ここの形か、昇る穴 (pillars_bake.gd) を変えたら動かす: godot --headless --path . -s world/aloft_bake.gd
# どの形も、床を高さ 0 に置く。街は床から上だけを作り、下は aloft.gd が同じ形をさかさに置く
# 頂点の色は、石では [0, 下ほど暗い, 0]、街の殻では [0, 0, 建物ごとの番号]
const Rock := preload("res://world/pillars_bake.gd")
const DECKS := [[Vector3.ZERO, 40.0], [Vector3(-62, 9, 20), 17.0], [Vector3(49, 15, -40), 15.0], [Vector3(-18, 6, -72), 20.0]]   # 街の床 [まん中, 半径]
const STAIRS := [[Vector3(-35.5, 0, 10), Vector3(-45.72, 9.38, 13.86), 20], [Vector3(33, 0, -11.5), Vector3(41.46, 15.38, -26.57), 34], [Vector3(-9, 0, -38), Vector3(-12.78, 6.38, -52.28), 16]]   # 高い床への階段 [下の端, 高い床の縁 (すきまができないよう、縁の帯に重ねる), 段の数]
var st: SurfaceTool; var _plain := false   # _plain: 塔や壁を、まっすぐ立つ形にする。見えない、ぶつかる形。張り出した面には、人が引っかかる

func _init() -> void:
	var out := Resource.new(); var all := 0
	var way: Array = Pillars.mesh().get_meta("path"); var host := Rock.Column.new(Vector4(0, 0, 14.5, 112), 70, atan2(way[0].z, way[0].x)); _open(); var high: float = host.bands.filter(func(b: Array) -> bool: return b[1] <= Aloft.MID + 9)[-1][1]; host.well(st, high); _flue(high)   # MID までは地上の穴と同じ形で、昇る途中で入れ替わる
	for i in host.seg: Rock.Column.put(st, [host.bore(1, 0, i), host.bore(1, 0, i + 1), Vector3.UP * Pillars.FLOOR])
	out.set_meta("well", _done())
	_open(); rock(Transform3D(), Aloft.PAD, 18, 3, .25, 72, 26, Aloft.HOLE + .15); out.set_meta("start", _done())
	_open(); rock(Transform3D(), Aloft.WIDE, 62, 11, .2, 84, 26); out.set_meta("arena", _done())
	_open(); rock(Transform3D(), Aloft.HOLE - .07, 5, 8, .45, 48, 12); out.set_meta("stone", _done())
	_open(); for q: Array in steps(): rock(Aloft.on(q[0]) * Transform3D(Basis(Vector3.UP, q[1]), Vector3.ZERO), q[2], q[2] * q[3], q[4], .3, 30, 12)
	out.set_meta("steps", _done())
	_open(); var ways := roads(); for i in ways.size(): _planks(ways[i], 90 + i)
	out.set_meta("road", _done())
	_open(); for q: Array in ways: _strip(q, 2.6)
	out.set_meta("walk", _done())
	for i in 4: _open(); rock(Transform3D(), 1, [2.4, 3.8, 1.6, 5.0][i], 20 + i, [.3, .5, .6, .3][i], 26, 12); out.set_meta("form%d" % i, _done())
	_open(); _town(); out.set_meta("town", _done())
	_open(); for q: Array in DECKS: _disc(q[0], q[1])
	out.set_meta("glass", _done())
	_open(); for q: Array in DECKS: _slab(q[0], q[1])
	for q in STAIRS: _ramp(q[0], q[1], 2.2)
	_plain = true; _town(); _plain = false
	out.set_meta("floor", _done())
	_open(); _slab(Vector3.ZERO, Aloft.HOLE + .1); out.set_meta("plug", _done())
	_open(); _sliver(); out.set_meta("sliver", _done())
	for k in out.get_meta_list(): var m: ArrayMesh = out.get_meta(k); all += m.surface_get_array_len(0); print("%s 頂点 %d、三角 %d" % [k, m.surface_get_array_len(0), m.surface_get_array_index_len(0) / 3])
	print("頂点 ", all, "  保存 ", ResourceSaver.save(out, Aloft.FILE, ResourceSaver.FLAG_COMPRESS), " ", FileAccess.get_file_as_bytes(Aloft.FILE).size()); quit()
func _open() -> void: st = SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
func _done() -> ArrayMesh: st.index(); st.generate_normals(); return st.commit()
func _tri(a: Vector3, b: Vector3, c: Vector3, col: Color, smooth: int, uv := Vector2(.5, 0)) -> void: st.set_smooth_group(smooth); for v in [a, b, c]: st.set_color(col); st.set_uv(uv); st.add_vertex(v)

# 渡っていく石: [所 (別世界の座標), 向き, 半径, 厚みの割合, 形の番号]。昇った足場から街へ七つ、怪物の足場へ六つ
static func steps() -> Array:
	var out := []; var start := Vector3(0, Aloft.TOP, 0); var town := Aloft.TOWN + Vector3(6, 0, 40); var field := Aloft.FIELD + Vector3(-40, 0, 20)
	for s in 7: var at := start.lerp(town, lerpf(.155, .99, (s + .35) / 7.0)) + Vector3(sin(s * 1.9) * 5, 0, 0); at.y = lerpf(start.y, town.y, (s + 1) / 8.0) + s % 2 * .3; out.append([at, s * 1.7, 4.8 + s % 3 * .8, 1.3 + s % 2 * .5, 40 + s])
	for s in 6: var at := (start + Vector3(20, 0, -14)).lerp(field, (s + .8) / 6.6) + Vector3(0, 0, sin(s * 1.7) * 4); at.y = lerpf(start.y, field.y, (s + 1) / 7.0) + s % 2 * .4; out.append([at, s * 2.3, 4.7 + s % 2 * 1.2, 1.4 + s % 3 * .4, 50 + s])
	return out

# 石から石へ渡る橋。板の継ぎ目の並び [別世界の座標…]。両端は石の上に重ね、街の床では、縁の帯に載せる。石の上では平らに、7cm から 10cm 出して置き (石に沈むと、染みに見える)、縁から縁までのあいだで、上り下りして反る。反り方と曲がり方は、橋ごとに変える
const HOLD := .76   # 足場のまん中から、半径のこの割合の所まで、橋を載せる。縁は欠けている。小さな石では、橋の角が縁の外へ出ないよう、もっと奥の SMALL まで
const SMALL := .5
static func roads() -> Array:
	var all := steps(); var first := [Vector3(0, Aloft.TOP, 0), 0, Aloft.PAD]; var out := []
	for road: Array in [[first] + all.slice(0, 7) + [[Aloft.TOWN + Vector3.UP * .36, 0, 39.6 / HOLD]], [first] + all.slice(7) + [[Aloft.FIELD, 0, Aloft.WIDE]]]: for i in road.size() - 1:
		var a: Vector3 = road[i][0]; var b: Vector3 = road[i + 1][0]; var way := ((b - a) * Vector3(1, 0, 1)).normalized(); var from := a + way * _edge(road[i][2]); var to := b - way * _edge(road[i + 1][2])
		var rng := RandomNumberGenerator.new(); rng.seed = 70 + out.size(); var far := from.distance_to(to); var side := way.cross(Vector3.UP) * far * rng.randf_range(.03, .07) * (1 if out.size() % 2 else -1); var arch := far * rng.randf_range(.0, .07); var near := minf(float(road[i][2]) - _edge(road[i][2]), far * .3); var last := maxf(far - (0.0 if out.size() == 7 else float(road[i + 1][2]) - _edge(road[i + 1][2])), far * .7); var line := [0.0]
		while line[-1] < far: line.append(line[-1] + rng.randf_range(1.2, 2.1))
		out.append(line.map(func(x: float) -> Vector3: var u := x / float(line[-1]); var bend := 4 * u * (1 - u); var v := clampf((x / float(line[-1]) * far - near) / (last - near), 0, 1); var at := from.lerp(to, u) + side * bend; at.y = lerpf(from.y, to.y, v) + .10 + arch * 4 * v * (1 - v); return Aloft.on(at).origin))
		if out.size() == 8: for k: Array in [[1.0, .25], [2.0, .10]]: out[-1].append(Aloft.on(Aloft.TOWN - way * (39.6 - k[0]) + Vector3.UP * k[1]).origin)   # 街の床の縁の帯から、床へ下りる
	return out
static func _edge(r: float) -> float: return r * (SMALL if r < 10 else HOLD)
static func _up(at: Vector3) -> Vector3: return (at + Vector3.UP * (Aloft.ROUND - Aloft.TOP)).normalized()   # その所の真上。石はみな、ここへ向いて立つ
func _planks(line: Array, sd: int) -> void:   # 板が一つずつ浮いて続く。街の階段と同じ
	var rng := RandomNumberGenerator.new(); rng.seed = sd
	for i in line.size() - 1:
		var way: Vector3 = line[i + 1] - line[i]; var up := _up(line[i]); var x := way.normalized().rotated(up, rng.randf_range(-.07, .07)); var z := x.cross(up).normalized()
		_block(Transform3D(Basis(x, z.cross(x), z), (line[i] + line[i + 1]) / 2 + z * rng.randf_range(-.25, .25) - up * (.14 + rng.randf() * .03)), Vector3(way.length() - .26, .28, 5.7 + rng.randf_range(-.3, .3)), true)
func _strip(line: Array, wide: float) -> void:   # 板に重ねる、見えない道。途切れない一枚の帯なので、板のすきまには落ちない
	var low := Vector3.DOWN * .3; var rim := []
	for i in line.size(): var side: Vector3 = _up(line[i]).cross(line[mini(i + 1, line.size() - 1)] - line[maxi(i - 1, 0)]).normalized() * wide; rim.append([line[i] - side, line[i] + side])
	var put := func(a: Vector3, b: Vector3, c: Vector3, d: Vector3, k: int) -> void: _tri(a, b, c, Color.BLACK, k); _tri(a, c, d, Color.BLACK, k)
	for i in line.size() - 1:
		var p: Array = rim[i]; var q: Array = rim[i + 1]
		put.call(p[0], p[1], q[1], q[0], 1); put.call(p[0] + low, q[0] + low, q[1] + low, p[1] + low, 2); put.call(p[1], p[1] + low, q[1] + low, q[1], 3); put.call(p[0], q[0], q[0] + low, p[0] + low, 4)
	put.call(rim[0][0], rim[0][0] + low, rim[0][1] + low, rim[0][1], 5); var e: Array = rim[-1]; put.call(e[0], e[1], e[1] + low, e[0] + low, 6)

# 石柱の一切れ。上は平らに切れ、下は折れて細る。hole: 上の面に空ける穴の半径
func rock(at: Transform3D, r: float, h: float, sd: int, tip: float, seg: int, rows: int, hole := 0.0) -> void:
	var n := FastNoiseLite.new(); n.seed = sd; n.frequency = .5; n.fractal_octaves = 4; var g := []; var rng := RandomNumberGenerator.new(); rng.seed = sd; var shelf := []; for i in 9: shelf.append([rng.randf(), rng.randf_range(-.05, .05)])
	for j in rows + 1:
		var u := pow(float(j) / rows, 1.15); var ring := []
		for i in seg:
			var a := TAU * i / seg; var d := Vector2(cos(a), sin(a)); var corner := 1.0 - .13 * absf(sin(a * 2.5 + sd)) - .07 * absf(sin(a * 4.5 + sd * 2.0)); var out := 0.0
			for s: Array in shelf: if u > float(s[0]): out += s[1]   # 層ごとの段
			var wall := n.get_noise_3d(d.x * 3.2, u * h / r * .9, d.y * 3.2); var taper := lerpf(1.0, tip, pow(smoothstep(.30, 1.0, u + n.get_noise_2d(d.x * 1.4, d.y * 1.4) * .25), 1.25))
			var w := r * corner * taper * (1 + wall * .20 + out) if j > 0 else r * corner * .985
			if hole > 0 and j < 3: w = maxf(w, hole + 3)
			if hole == 0 and h < r * 1.2 and j < 3: w = r   # 乗る石の上は、まるい
			ring.append(Vector3(d.x * w, -u * h * (1 + .22 * n.get_noise_2d(d.x * 2.4 + 9, d.y * 2.4) * smoothstep(.5, 1.0, u)), d.y * w))
		g.append(ring)
	var col := func(v: Vector3) -> Color: return Color(0, lerpf(1, .55, clampf(-v.y / h, 0, 1)), 0)
	for j in rows: for i in seg:
		var k := (i + 1) % seg
		for v: Vector3 in [g[j][i], g[j + 1][i], g[j][k], g[j][k], g[j + 1][i], g[j + 1][k]]: st.set_smooth_group(1); st.set_color(col.call(v)); st.set_uv(Vector2.ZERO); st.add_vertex(at * v)
	for i in seg:
		var a: Vector3 = g[0][i]; var b: Vector3 = g[0][(i + 1) % seg]; var c := a.normalized() * hole; var d := b.normalized() * hole; var low := Vector3(0, -h * 1.02, 0)
		_tri(at * c, at * a, at * b, Color(0, 1, 0), 2, Vector2.ZERO)
		if hole > 0:
			_tri(at * c, at * b, at * d, Color(0, 1, 0), 2, Vector2.ZERO); var deep := Vector3.DOWN * h * .5; _tri(at * c, at * d, at * (c + deep), Color(0, .6, 0), 4, Vector2.ZERO); _tri(at * (c + deep), at * d, at * (d + deep), Color(0, .6, 0), 4, Vector2.ZERO)   # 穴の内側
			_tri(at * (c + deep), at * (d + deep), at * deep, Color(0, .6, 0), 5, Vector2.ZERO)
		_tri(at * low, at * (g[rows][(i + 1) % seg] as Vector3), at * (g[rows][i] as Vector3), Color(0, .55, 0), 3, Vector2.ZERO)

# 昇る穴の上のほう。白い筒に割れ目が開いていて、空と浮く石がのぞく。出た所の足場の厚みに入ると、また閉じる
func _flue(from: float) -> void:
	const CRACKS := 5; const WALL := 16; const MANY := CRACKS * (WALL + 1); var n := FastNoiseLite.new(); n.seed = 6; n.frequency = 1; n.fractal_octaves = 3; var rows := int((Aloft.TOP - from) / .8); var step := (Aloft.TOP - from) / rows
	var lip := func(m: int, y: float, side: float) -> float:   # 割れ目 m の、左右の縁の角度。縁は左右で別々に欠け、上と下の端では閉じる
		var wide := maxf(0, smoothstep(from + 1, from + 11, y) * smoothstep(82, 70, y) * (1.25 + .5 * sin(m * 2.3 + y * .2) + .9 * n.get_noise_2d(y * .9, m * 5.0 + side * 2)))
		return TAU * m / CRACKS + .5 * n.get_noise_2d(y * .09, m * 9.0) * smoothstep(from, from + 11, y) * smoothstep(84, 70, y) + side * wide / 6
	# 縦の列 i のうち、割れ目ごとの 0 番と 1 番が左右の縁。残りは、次の割れ目までを等しく分ける
	var at := func(j: int, i: int, out: float) -> Vector3: i = posmod(i, MANY); var m := floori(float(i) / (WALL + 1)); var c := posmod(i, WALL + 1); var rag := float(j > 0 and j < rows) * .7; var y := from + (j + rag * n.get_noise_2d(i * 2.7 + 50, j * 3.7)) * step; var right: float = lip.call(m, y, 1.0); var a: float = lip.call(m, y, -1.0) - out * .05 if c == 0 else lerpf(right, float(lip.call(m + 1, y, -1.0)) if m < CRACKS - 1 else float(lip.call(0, y, -1.0)) + TAU, (c - 1.0) / WALL) + out * .05; var k := y / Aloft.TOP; var layer := n.get_noise_1d(floorf(y / 3.1) * 3.7) * .35; var w := lerpf(6.1, Aloft.HOLE, smoothstep(.5, .85, k)) + maxf(0, (layer + .5 * n.get_noise_3d(cos(a) * 1.7, y * .22, sin(a) * 1.7)) * (1 - smoothstep(.7, .95, k))) + out; return Vector3(cos(a) * w, y, sin(a) * w) * Vector3(1 + y / Galaxy.EARTH_R, 1, 1 + y / Galaxy.EARTH_R)
	for j in rows: for i in MANY:
		var c := posmod(i, WALL + 1)
		if c > 0: _put([at.call(j, i, 0), at.call(j + 1, i, 0), at.call(j, i + 1, 0), at.call(j + 1, i + 1, 0)], 1)
		if c < 2:   # 割れ口の厚み。奥で一度折れて、岩の割れ面に見える
			var low := j + c; var high := j + 1 - c
			for d: Array in [[0.0, 1.1 + .5 * sin(i * 3.0)], [1.1 + .5 * sin(i * 3.0), 2.6]]: _put([at.call(low, i, d[0]), at.call(high, i, d[0]), at.call(low, i, d[1]), at.call(high, i, d[1])], 2 if d[0] == 0 else 3)
func _put(q: Array, smooth: int) -> void: st.set_smooth_group(smooth); Rock.Column.put(st, [q[0], q[1], q[2]]); Rock.Column.put(st, [q[1], q[3], q[2]])

# --- 街 --- 間をあけた塔、まるく立つ薄い壁、歩く帯。どれも床から上へだけ伸びる
func _town() -> void:
	for q in [[1, -25.0, 26.0, 9.0, 104.0, .62, .9, 2], [2, 24.0, -27.0, 8.0, 82.0, 1.0, .7, 1], [3, -31.0, -38.0, 11.0, 150.0, .55, 1.1, 3], [4, 62.0, -68.0, 7.0, 120.0, .8, .6, 2], [5, -88.0, 38.0, 8.0, 70.0, .7, -.9, 1], [6, 56.0, 26.0, 5.5, 58.0, 1.0, .8, 1], [7, -80.0, -52.0, 9.0, 96.0, .5, -.8, 2], [8, 12.0, -112.0, 12.0, 170.0, .6, 1.0, 3], [9, -128.0, -20.0, 6.0, 64.0, .9, .7, 1]]:
		_spire(Vector3(q[1], 0, q[2]), q[3], q[4], q[0], q[5], q[6], q[7], 36, 12)
	for i in 14:
		var a := i * 2.4; var far := 50.0 + i * 5; var at := Vector3(cos(a) * far, 0, sin(a) * far - 20)
		if (at.z < 26 or absf(at.x) > 25) and DECKS.all(func(d: Array) -> bool: return Vector2(at.x - d[0].x, at.z - d[0].z).length() > float(d[1]) + 5): _spire(at, 2.2 + i % 4, 22 + (i * 37 % 40), 40 + i, .7, .9, 1 + i % 2, 20, 6)
	for q: Array in DECKS: _band(q[0], float(q[1]) - .5, float(q[1]) + .6, .35)
	_band(Vector3.ZERO, 27.0, 31.0, .16); _band(Vector3.ZERO, 7.0, 9.0, .16)
	for i in 5: _block(Transform3D(Basis(Vector3.UP, i * TAU / 5 + .5), Vector3(18, .08, 0).rotated(Vector3.UP, i * TAU / 5 + .5)), Vector3(18.4, .16, 3.2))
	for q in STAIRS: for s: int in q[2]: var way: Vector3 = q[1] - q[0]; _block(Transform3D(Basis(Vector3.UP, atan2(-way.z, way.x)), q[0] + way * (s + 1.0) / q[2] + (way * Vector3(1, 0, 1)).normalized() * .75 - Vector3.UP * .14), Vector3(1.5, .28, 4.4))   # 段が一つずつ浮く階段。段の手前の縁が、坂にそろう
	for q in [[16, -8, 6.0, 15.0, 2.6, .5, .4], [19, -5, 3.6, 9.0, 2.2, .3, 2.9], [-17, 8, 6.5, 19.0, 2.8, .45, -.6], [-14, 12, 3.5, 8.0, 2.4, .2, 2.0], [-13, -17, 7.0, 24.0, 2.4, .5, 1.6], [6, 19, 4.5, 10.0, 2.9, .35, .9], [17, 15, 3.4, 7.0, 2.7, .3, 3.9], [3, -21, 4.6, 13.0, 2.5, .4, 5.2], [-64, 24, 5.5, 17.0, 2.6, .4, 1.0], [-56, 14, 4.0, 10.0, 2.6, .4, 3.4], [51, -43, 5.0, 16.0, 2.6, .4, 2.2], [44, -35, 3.2, 8.0, 2.6, .4, .2], [-22, -76, 7.0, 22.0, 2.6, .4, .8], [-10, -68, 4.5, 12.0, 2.6, .4, 2.8]]:
		var base := 0.0; for d: Array in DECKS: if Vector2(q[0] - d[0].x, q[1] - d[0].z).length() < d[1]: base = d[0].y
		_petal(Transform3D(Basis(Vector3.UP, q[6]), Vector3(q[0], base, q[1])), q[2], q[3], q[4], q[5], absf(q[0]) * .137)
		if base > 0: _petal(Transform3D(Basis(Vector3.UP, q[6]) * Basis.from_scale(Vector3(1, -1, 1)), Vector3(q[0], base, q[1])), q[2], q[3], q[4], q[5], absf(q[0]) * .137)   # 高い床でも、下に同じ形がある
func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, tone: float, smooth: int, uv: Array, turn: bool) -> void:   # a b が下の段、c d が上の段
	var q := [[a, uv[0]], [c, uv[0]], [b, uv[1]], [b, uv[1]], [c, uv[0]], [d, uv[1]]]; if turn: q.reverse()
	for v: Array in q: st.set_smooth_group(smooth); st.set_color(Color(0, 0, tone)); st.set_uv(Vector2(v[1], 0)); st.add_vertex(v[0])
# 塔。切れ目 (cuts) ごとに、わずかにずれて宙に浮く
func _spire(at: Vector3, r: float, h: float, sd: int, oval: float, slope: float, cuts: int, seg: int, rows: int) -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = sd; var tone := rng.randf(); var spin := Basis(Vector3.UP, rng.randf() * TAU); var ends := [0.0]
	if _plain: cuts = 0; rows = 1; seg = 16; slope = 0
	for i in cuts: ends.append((i + 1.0 + rng.randf_range(-.18, .18)) / (cuts + 1))
	ends.append(1.0)
	for c in cuts + 1:
		var a: float = ends[c] + (.012 if c > 0 else 0.0); var b: float = ends[c + 1] - .012; var side := Vector3(cos(c * 2.4 + sd), 0, sin(c * 2.4 + sd)) * r * .16 * (1 if c > 0 else 0); var g := []
		for j in rows + 1:
			var u := lerpf(a, b, float(j) / rows); var w := r * (pow(sin(PI * clampf(.18 + u * .82, 0, 1)), .62) * lerpf(1.0, .62, u) + .05 * (1 - u)); if _plain: w = r * pow(sin(PI * (.18 + 4.1 / h)), .62)
			var ring := []; var tilt := slope * (float(j) / rows if c < cuts else 1.0) * float(j > 0 or c > 0) * float(c < cuts or j < rows)
			for i in seg + 1: var q := TAU * i / seg; var v := Vector3(cos(q) * w, 0, sin(q) * w * oval); v.y = maxf(u * h + v.x * tilt, 0); ring.append(at + spin * v + side)
			g.append(ring)
		for j in rows: for i in seg: _quad(g[j][i], g[j][i + 1], g[j + 1][i], g[j + 1][i + 1], tone, c + 1, [float(i) / seg * 8, float(i + 1) / seg * 8], false)
		for lid in 2:
			var ring: Array = g[lid * rows]; var mid := Vector3.ZERO; for i in seg: mid += ring[i] / seg
			for i in seg: if lid: _tri(mid, ring[i], ring[i + 1], Color(0, 0, tone), 100)
			else: _tri(mid, ring[i + 1], ring[i], Color(0, 0, tone), 101)
# まるく立つ薄い壁。arc: まわる角、slant: 上の縁の傾き
func _petal(at: Transform3D, r: float, h: float, arc: float, slant: float, tone: float) -> void:
	const SEG := 30; const ROWS := 8; var turn := at.basis.determinant() < 0
	var pos := func(j: int, i: int, o: float) -> Vector3: var u := float(i) / SEG; var a := (u - .5) * arc; var y := float(j) / ROWS * h * (1 - slant * u) * (.35 + .65 * pow(sin(PI * clampf(u, .04, .96)), .35)); var w := (r + o) * (1.0 if _plain else 1 - .22 * pow(float(j) / ROWS, 2.2)); return at * Vector3(cos(a) * w, y, sin(a) * w)
	for i in SEG:
		for j in ROWS: for o in 2: _quad(pos.call(j, i, o * .45), pos.call(j, i + 1, o * .45), pos.call(j + 1, i, o * .45), pos.call(j + 1, i + 1, o * .45), tone, 200 + o, [i * .09, i * .09 + .09], (o == 0) != turn)
		_quad(pos.call(ROWS, i, .45), pos.call(ROWS, i + 1, .45), pos.call(ROWS, i, 0), pos.call(ROWS, i + 1, 0), .3, 202, [.5, .5], turn)
	for e in 2: for j in ROWS: _quad(pos.call(j, e * SEG, 0), pos.call(j, e * SEG, .45), pos.call(j + 1, e * SEG, 0), pos.call(j + 1, e * SEG, .45), .3, 203, [.5, .5], (e == 1) != turn)
func _band(at: Vector3, a: float, b: float, high: float) -> void:
	for i in 72: for e in [[a, high, b, high], [b, high, b, 0.0], [b, 0.0, a, 0.0], [a, 0.0, a, high]]:
		var g := func(r: float, y: float, k: int) -> Vector3: return at + Vector3(cos(TAU * k / 72) * r, y, sin(TAU * k / 72) * r)
		_quad(g.call(e[0], e[1], i), g.call(e[0], e[1], i + 1), g.call(e[2], e[3], i), g.call(e[2], e[3], i + 1), .5, 300 + int(e[1] * 9 + e[3]), [i / 3.0, (i + 1) / 3.0], false)
func _block(at: Transform3D, s: Vector3, flat := false) -> void:   # flat: 角を立てる。広い板は、丸めるとくぼんで見える
	if _plain: return   # 段には坂がある
	for q in [[Vector3.RIGHT, Vector3.BACK], [Vector3.LEFT, Vector3.FORWARD], [Vector3.UP, Vector3.RIGHT], [Vector3.DOWN, Vector3.LEFT], [Vector3.BACK, Vector3.UP], [Vector3.FORWARD, Vector3.DOWN]]:
		var n: Vector3 = q[0]; var x: Vector3 = q[1]; var y := n.cross(x); var g := func(u: float, v: float) -> Vector3: return at * ((n + x * u + y * v) * s * .5)
		_quad(g.call(-1, -1), g.call(1, -1), g.call(-1, 1), g.call(1, 1), .5, 400 + int(flat) * (1 + int(n.x + 2) + int(n.y + 2) * 4 + int(n.z + 2) * 16), [.5, .5], false)
func _disc(at: Vector3, r: float) -> void:
	for i in 72: for v in [Vector2.ZERO, Vector2.from_angle(TAU * i / 72) * r, Vector2.from_angle(TAU * (i + 1) / 72) * r]: st.set_color(Color(r / 40, 0, 0)); st.set_uv(v); st.add_vertex(at + Vector3(v.x, 0, v.y))
func _slab(at: Vector3, r: float) -> void:   # 見えない、立つ面
	for i in 72:
		var a := Vector3(cos(TAU * i / 72), 0, sin(TAU * i / 72)) * r; var b := Vector3(cos(TAU * (i + 1) / 72), 0, sin(TAU * (i + 1) / 72)) * r; var low := Vector3.DOWN * .8
		_tri(at, at + a, at + b, Color.BLACK, 1); _tri(at + low, at + b + low, at + a + low, Color.BLACK, 2); _tri(at + a, at + a + low, at + b, Color.BLACK, 3); _tri(at + b, at + a + low, at + b + low, Color.BLACK, 3)
func _ramp(a: Vector3, b: Vector3, wide: float) -> void:   # 階段に重ねる、見えない坂。別世界では、段を手でよじ登れない (walker.gd)
	var side := Vector3.UP.cross(b - a).normalized() * wide; var low := Vector3.DOWN * .3; var q := [a - side, a + side, b + side, b - side]
	for t: Array in [[0, 1, 2], [0, 2, 3]]: _tri(q[t[0]], q[t[1]], q[t[2]], Color.BLACK, 1); _tri(q[t[0]] + low, q[t[2]] + low, q[t[1]] + low, Color.BLACK, 2)
	for i in 4: var c: Vector3 = q[i]; var d: Vector3 = q[(i + 1) % 4]; _tri(c, c + low, d, Color.BLACK, 3); _tri(d, c + low, d + low, Color.BLACK, 3)
# 群れの一つ。細長い薄い身。前が +z
func _sliver() -> void:
	var g := []; for j in 9: var u := float(j) / 8; g.append([pow(sin(PI * pow(u, .7)), 1.2) * .62, (u - .5) * 3.4, .05 * sin(PI * u)])
	for j in 8: for s: float in [1.0, -1.0]: for up: float in [1.0, -1.0]:
		var a := Vector3(0, g[j][2] * up, g[j][1]); var b := Vector3(0, g[j + 1][2] * up, g[j + 1][1]); var c := Vector3(s * g[j][0], 0, g[j][1]); var d := Vector3(s * g[j + 1][0], 0, g[j + 1][1]); var q := [[a, 0.0], [b, 0.0], [c, 1.0], [c, 1.0], [b, 0.0], [d, 1.0]]; if s * up > 0: q.reverse()
		for v: Array in q: st.set_smooth_group(int(up)); st.set_color(Color(v[1], 0, 0)); st.set_uv(Vector2.ZERO); st.add_vertex(v[0])
