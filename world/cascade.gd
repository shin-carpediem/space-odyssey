class_name Cascade
extends RefCounted
# 滝一つの形: 水の刻んだ崖、落ちる水、滝つぼ、水煙の網と、岩の当たり。どこに置くか、地面をどう掘るかは falls.gd が決める。
# 座標は、滝つぼの水面を高さ 0、崖の奥から滝つぼへ向かう向きを +z とする、滝の節のもの
var pool := Vector2(0, 58)      # 滝つぼの中心 (x, z)
var girth := Vector2(34, 1)     # 滝つぼの半径と、横への広さ (1 が円)
var deep := 5.5                 # 滝つぼのいちばん深い所
var heart := Vector2(0, -42)    # 崖の中心
var rim := [64, 65, 71, 84, 95, 102, 104, 101, 95, 87, 81, 78, 78]   # 崖の外まわり。中心からの距離を、正面から真裏まで15度ごとに。正面は水に削られて奥へ引っこみ、両脇が前へ張り出す
var skirt := Vector2.ZERO       # 崩れた岩が積もった裾の、高さと張り出し
var steps := []                 # 崖の途中の段を、上から順に: 高さ、奥行き、斜めの強さ (右へ行くほど深く、左へ行くほど浅い)。水はここで受けられ、縁からもう一度落ちる
var lip := 60.2                 # 落ち口の水面の高さ
var chutes := [Vector2(0, .37)] # 落ち口ごとの、向きの真ん中と幅の半分 (ラジアン)
var river := Vector2(4, 23)     # 上の川の幅の半分。奥と、落ち口
var land := {"top": 4.8, "swell": 9.0, "back": 15.0, "side": 15.0, "step": 6.0}   # 崖の上の面: 落ち口からの高さ、うねり、奥の高まり、両脇の下がり、段
var splash := 7.0               # 落ちる水の外側へ、岩が濡れる幅
var mist := 0.0                 # 落ちる途中で霧にほどける強さ
var shrubs := 0                 # 落ち口のあいだと段に茂る低い木の数
var rocks := [Vector3(-27, 6.5, 40), Vector3(30, 5.0, 45), Vector3(-34, 3.4, 52), Vector3(21, 3.0, 36), Vector3(36, 2.6, 62), Vector3(-13, 2.8, 33)]   # 滝つぼの大岩: x, 半径, z

static func named(who: String) -> Cascade:
	var c := Cascade.new()
	match who:
		"エンジェルフォール":   # 切り立った卓状の岩山の縁から、細い一筋がとても高く落ち、途中で霧にほどける
			c.lip = 172; c.skirt = Vector2(60, 17); c.rim = [54, 57, 66, 80, 90, 95, 96, 94, 91, 88, 86, 86, 86]; c.heart.y = -32; c.chutes = [Vector2(.03, .085)]; c.river = Vector2(2.5, 4.5); c.mist = 1
			c.land = {"top": 5.0, "swell": 12.0, "back": 10.0, "side": 8.0, "step": 7.0}; c.pool.y = 52; c.girth = Vector2(23, 1); c.deep = 5; c.splash = 9
			c.rocks = [Vector3(-19, 5.5, 34), Vector3(17, 4.2, 31), Vector3(25, 3.0, 47), Vector3(-26, 3.6, 50), Vector3(-9, 2.6, 27), Vector3(20, 2.4, 66)]
		"ナイアガラの滝":   # 低く平らな台地が、馬のひづめの形にえぐれ、その縁いっぱいから厚い水が落ちる
			c.lip = 25; c.rim = [46, 54, 96, 121, 121, 112, 104, 98, 92, 88, 85, 84, 84]; c.heart.y = -48; c.chutes = [Vector2(0, .66)]; c.river = Vector2(34, 74)
			c.land = {"top": 1.6, "swell": 1.6, "back": 1.5, "side": 0.0, "step": 1.0}; c.pool.y = 50; c.girth = Vector2(36, 1.34)
			c.rocks = [Vector3(-60, 3.2, 52), Vector3(61, 4.0, 50), Vector3(55, 2.4, 61), Vector3(-54, 2.0, 63), Vector3(-9, 1.8, 13), Vector3(12, 2.2, 12)]
		"イグアスの滝":   # 横に長い崖に、岩と緑で分かれた幾筋もの流れが並び、段で受けられて二度落ちる
			c.lip = 47; c.steps = [Vector3(21, 15, 0)]; c.rim = [68, 70, 78, 93, 112, 116, 108, 100, 92, 86, 82, 80, 80]; c.heart.y = -46; c.river = Vector2(40, 88); c.splash = 1.5; c.shrubs = 46
			c.chutes = [Vector2(-.86, .055), Vector2(-.69, .075), Vector2(-.47, .05), Vector2(-.31, .07), Vector2(-.02, .15), Vector2(.25, .045), Vector2(.4, .065), Vector2(.6, .09), Vector2(.82, .06)]
			c.land = {"top": 2.0, "swell": 3.0, "back": 6.0, "side": 3.0, "step": 3.0}; c.girth = Vector2(33, 1.4)
			c.rocks = [Vector3(-44, 4.6, 41), Vector3(47, 5.4, 44), Vector3(-29, 3.0, 37), Vector3(19, 3.4, 34), Vector3(33, 2.4, 40), Vector3(-9, 2.2, 32), Vector3(-55, 2.8, 57)]
	return c

# 滝つぼの岸までの距離。v は中心からの (x, z)
func shore(v: Vector2) -> float:
	var a := v.angle(); return girth.x / sqrt(cos(a) ** 2 / girth.y ** 2 + sin(a) ** 2) + 3.4 * sin(a * 2 + .7) + 2.2 * sin(a * 5 + 2) + 1.1 * sin(a * 11) + 8 * smoothstep(-.35, -.75, sin(a))   # 崖の側は、落ちる水の下まで広げる
func reach() -> float: return girth.x * girth.y + 11   # 岸のいちばん遠い所
func bank() -> float: return 35 * pow(girth.y, 1.4)   # 岸から外へ、元の地面までなじませる幅。広い滝つぼほど、まわりの山を深く切るので広くとる

# 崖の裾の外まわり: 向き a (0 が正面) での、中心からの距離
func edge(a: float) -> float:
	a = wrapf(a, -PI, PI); var u := absf(a) / PI * 12; var i := mini(int(u), 11); var k := smoothstep(0, 1, u - i)
	return lerpf(rim[i], rim[i + 1], k) + (2.6 * sin(a * 7 + 1) + 1.8 * sin(a * 17 + a * a)) * smoothstep(.3, .7, absf(a))
# 高さ y より下にある段が、崖を奥へ引っこめる長さ
func shelf(a: float, y := 1e9) -> float: return steps.reduce(func(sum, q): return sum + q.y * (1 + q.z * clampf(wrapf(a, -PI, PI) / .8, -1, 1)) * smoothstep(q.x - 1.4, q.x + 1.4, y), 0.0)
func front() -> float: return heart.y + edge(0)   # 正面の崖の z
func _to(a: float) -> Vector2: return Vector2(sin(a), cos(a))
func _off(a: float) -> Vector2: var t := (_to(a + .03) * edge(a + .03) - _to(a - .03) * edge(a - .03)).normalized(); return Vector2(-t.y, t.x)   # 崖の面が向く方

# 崖の裾に沿った道のり。向き a から b までを64に分けて足していく。曲がった縁でも、水の幅を同じ間隔で刻むため
func _along(a: float, b: float) -> Array:
	var way := [0.0]
	for i in 64: var p := lerpf(a, b, i / 64.0); var q := lerpf(a, b, (i + 1) / 64.0); way.append(way[-1] + (_to(q) * edge(q)).distance_to(_to(p) * edge(p)))
	return way

# 落ちる水の端から、横へ何 m 離れているか。水の中なら負
func aside(at: Vector2) -> float:
	var v := at - heart; var a := atan2(v.x, v.y); var r := edge(a); var d := 1e9
	for c in chutes: d = minf(d, (absf(wrapf(a - c.x, -PI, PI)) - c.y) * r)
	return d

static var _n: FastNoiseLite
static func _noise(p: Vector3) -> float:
	if not _n: _n = FastNoiseLite.new(); _n.seed = 11; _n.frequency = 1; _n.fractal_octaves = 3
	return _n.get_noise_3dv(p)

# 上の川の、真ん中の x と幅の半分
func _river(z: float) -> Vector2: var f := front(); return Vector2(9 * sin((z - f) * .045) * smoothstep(f - 2, f - 32, z), lerpf(river.x, river.y, smoothstep(f - 67, f - 10, z)))

# 崖の上の面の高さ
func crown(at: Vector2) -> float:
	var v := at - heart; var a := atan2(v.x, v.y); var u := v.length() / (edge(a) - shelf(a) - skirt.y)
	var h: float = lip + land.top + land.swell * _noise(Vector3(at.x, 0, at.y) * .021) + land.back * smoothstep(-10, -85, at.y) - land.side * smoothstep(48, 88, absf(at.x)) * smoothstep(-70, -30, at.y)
	h = lerpf(h, snappedf(h, land.step), .65) - minf(3.5, land.top) * smoothstep(.9, 1, u) ** 2   # 固い層ごとの段
	var r := _river(at.y); var bed := lip - .9 + 3.4 * smoothstep(.22, .45, _noise(Vector3(at.x * .16, 5, at.y * .05))) * smoothstep(.84, .95, u)   # 川は落ち口まで一続き。縁でだけ、川底の岩が水を分ける
	if chutes.size() > 1: bed = lerpf(bed, lip + 1.6 + 2 * _noise(Vector3(at.x * .2, 8, at.y * .2)), smoothstep(-.5, 2.5, aside(at)) * smoothstep(.72, .84, u))   # 落ち口のあいだの岩の島
	return lerpf(bed, h, smoothstep(r.y - 2, r.y + lerpf(14, 3, smoothstep(front() - 45, front() - 12, at.y)), absf(at.x - r.x))) if at.y > front() - 80 else h

static func grid(cols: int, rows: int, at: Callable, wrap: bool) -> ArrayMesh:   # at(i, j) -> [位置, 色, UV, UV2]
	var v := PackedVector3Array(); var c := PackedColorArray(); var uv := PackedVector2Array(); var uv2 := PackedVector2Array(); var ix := PackedInt32Array()
	var wide := cols if wrap else cols + 1
	for i in rows + 1:
		for j in wide:
			var q: Array = at.call(i, j); v.append(q[0]); c.append(q[1]); uv.append(q[2]); uv2.append(q[3])
			if i < rows and j < cols: var k := i * wide + j; var w := i * wide + (j + 1) % wide; ix.append_array([k, w, k + wide, w, w + wide, k + wide])
	var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_COLOR] = c; a[Mesh.ARRAY_TEX_UV] = uv; a[Mesh.ARRAY_TEX_UV2] = uv2; a[Mesh.ARRAY_INDEX] = ix
	var st := SurfaceTool.new(); st.create_from_arrays(a); st.generate_normals(); return st.commit()

# 向き a、高さ y での、崖の中心から壁までの距離
func face(a: float, y: float) -> float:
	a = wrapf(a, -PI, PI); var s := a * 85   # 網は0から一周、水と当たりは左右に数える。どちらで尋ねても同じ岩になるように
	var ledge := _noise(Vector3(3, y * .085, a * .5)) * 3.4 + _noise(Vector3(9, y * .27, a)) * 1.3   # 固い層は張り出し、柔らかい層は引っこむ
	var cleft := pow(1 - minf(absf(_noise(Vector3(s * .045, y * .006, 2))) * 4, 1), 2) * 3.6 + absf(_noise(Vector3(s * .16, y * .03, 7))) * 2
	return edge(a) * .985 - shelf(a, y) - (skirt.y * (1 - (1 - clampf(y / skirt.x, 0, 1)) ** 2) if skirt.y > 0 else 0.0) - .05 * maxf(y, 0) - maxf(cleft + 1.6 - ledge, 0) * smoothstep(PI, 2.9, absf(a))   # 真裏の継ぎ目では彫らない
# 岩の濡れ方。r: 落ちる水の近さ (0.5 が濡れる境)、g: しぶきで苔の付く所。cliff.gdshader が読む
func _damp(v: Vector3) -> Color:
	var g := aside(Vector2(v.x, v.z)); var z := v.z - front()
	return Color(clampf(.5 + (splash - g) / 40, 0, 1) * smoothstep(-42, -14, z), smoothstep(27, 1, g) * smoothstep(-22, -2, z), 0)

# 平らな割れ口で削いだ、半径 1 ほどの岩。水面のすぐ下で切る。沈んだ輪郭は、水を透かして暗い弧に見える
static func _boulder(k: int, damp: Color) -> ArrayMesh:
	var st := SurfaceTool.new(); st.create_from(Shape.ball(1, 2, 18), 0); var m := st.commit().surface_get_arrays(0); var v: PackedVector3Array = m[Mesh.ARRAY_VERTEX]
	for i in v.size():
		var p := v[i]; var far := 1.0
		for f in 9: var cut := Vector3(sin(f * 2.4 + k), cos(f * 1.7 + k * 2) * .8, sin(f * 1.1 + k * 3)).normalized(); far = minf(far, (.72 + .16 * sin(f * 5 + k)) / maxf(p.dot(cut), .01))
		v[i] = p * far; v[i].y = maxf(v[i].y, 0)
	var c := PackedColorArray(); c.resize(v.size()); c.fill(damp); m[Mesh.ARRAY_COLOR] = c
	m[Mesh.ARRAY_VERTEX] = v; st.clear(); st.create_from_arrays(m); st.generate_normals(); return st.commit()

# 上から下への高さの並び。段のまわりは細かく刻む
func _steps(top: float, foot: float, n: int, curve: float) -> Array:
	var out := range(n + 1).map(func(i): return lerpf(top, foot, pow(float(i) / n, curve)))
	if steps:
		for q in steps: out.append_array(range(7).map(func(i): return q.x + 1.5 - i * .5))
		out.sort(); out.reverse()
	return out

# 崖: 上の面を中心から縁へ、縁から壁を下へたどる網。壁には、水平の層の出入りと、縦の割れ目を彫る
func cliff() -> ArrayMesh:
	const COLS := 192; const CAP := 16; var down := []
	for j in COLS: var a := TAU * j / COLS; down.append(_steps(crown(heart + _to(a) * (edge(a) - shelf(a) - skirt.y) * .98), -36, clampi(int((lip + 36) / 3.4), 18, 56), 1.1))
	var at := func(i: int, j: int) -> Array:
		var a := TAU * j / COLS; var y: float = down[j][maxi(i - CAP, 0)]
		var q: Vector2 = heart + _to(a) * face(a, y) * (pow(float(i) / CAP, .7) if i <= CAP else 1.0)
		var v := Vector3(q.x, crown(q) if i <= CAP else y, q.y); return [v, _damp(v), Vector2.ZERO, Vector2.ZERO]
	var parts := [[grid(COLS, CAP + down[0].size() - 1, at, true), Transform3D(), Falls.skin("cliff", {"heart": heart})]]
	for k in rocks.size(): var q: Vector3 = rocks[k]; parts.append([_boulder(k, _damp(Vector3(q.x, 0, q.z))), Transform3D(Basis.from_scale(Vector3(1.08, .85, 1) * q.y), Vector3(q.x, -.35, q.z)), parts[0][2]])   # 崖から落ちて、滝つぼに転がる大岩
	for i in clampi(int(river.y / 4), 2, 14):   # 上の川の所々に顔を出す岩
		var z := lerpf(front() - 48, front() - 7, fposmod(i * .618 + .2, 1)); var r := _river(z); var q := Vector2(r.x + r.y * .8 * sin(i * 2.4), z); var big := 1.1 + 1.2 * fposmod(i * .37, 1)
		var a := atan2(q.x - heart.x, q.y - heart.y)
		if crown(q) < lip and (q - heart).length() < (edge(a) - shelf(a) - skirt.y) * .93: parts.append([_boulder(i + 20, Color(.5, 0, 0)), Transform3D(Basis.from_scale(Vector3(1.5, .8, 1.1) * big).rotated(Vector3.UP, i), Vector3(q.x, lip - .1, q.y)), parts[0][2]])
	var leaf := [Themes.mat(Color(.075, .15, .045), 0, 0, .95, 5), Themes.mat(Color(.11, .19, .06), 0, 0, .95, 5)]; var put := 0
	for i in shrubs * 12:   # 落ち口のあいだの岩の上と、段の上にだけ、重なり合って茂る
		if put >= shrubs: break
		var a := (fposmod(i * .618, 1) - .5) * 2.1; var low := i % 3 == 0 and not steps.is_empty(); var on: Vector3 = steps[i / 3 % steps.size()] if low else Vector3.ZERO; var q := heart + _to(a) * (face(a, on.x - 1.5) - 2.5 - fposmod(i * 2.7, 1) * (on.y - 4) if low else edge(a) * .985 - lip * .05 - shelf(a) - 5.5 - fposmod(i * 3.3, 1) * 12)
		if aside(q) < 2.5 or not low and crown(q) < lip + .5: continue
		put += 1
		for j in 5: var r := (.8 + 1.1 * fposmod(i * 1.37 + j * .43, 1)); var o := q + Vector2(sin(j * 2.4 + i), cos(j * 2.4 + i)) * r * 1.1 * mini(j, 1); parts.append([Shape.ball(1, 2, 7), Transform3D(Basis.from_scale(Vector3(r * 1.25, r * .75, r)).rotated(Vector3.UP, i + j), Vector3(o.x, (on.x - 1.3 if low else crown(o)) + r * .12, o.y)), leaf[(i + j) % 2]])
	return Shape.merge(parts)

# 崖と水の網は、一度作ったら使い回す
var _rock: ArrayMesh; var _water := []
func rock() -> ArrayMesh:
	if not _rock: _rock = cliff()
	return _rock
func water() -> Array:   # 落ちる水 / 滝つぼ / 水煙
	if _water.is_empty(): _water = [sheet(), basin(), spray()]
	return _water

# 落ちる水: 上の川から落ち口を越え、弧を描いて滝つぼへ。UV は幅の位置と落ちた高さ (m)、UV2 は落ちるのにかかった秒と幅の半分。色の r は水の厚さ、g は奥の幕なら1
func sheet() -> ArrayMesh:
	var m := Falls.skin("falls", {"drop": lip, "mist": mist}); m.render_priority = -2; var parts := []; var ends: Vector2 = Vector2(chutes[0].x - chutes[0].y, chutes[-1].x + chutes[-1].y); const UP := 12
	var top := func(i: int, j: int) -> Array:   # 上の川。端の列は、縁の線に重ねる
		var a := lerpf(ends.x, ends.y, j / 46.0); var to := heart + _to(a) * (face(a, lip) + .1); var k := float(i) / UP; var z := lerpf(front() - 74, to.y, k); var r := _river(z)
		return [Vector3(lerpf(r.x + (j / 23.0 - 1) * r.y * 1.1, to.x, smoothstep(.6, 1, k)), lip, z), Color(.8 * smoothstep(0, .2, k), 0, 0), Vector2((j / 23.0 - 1) * r.y, (k - 1) * 74 - .1), Vector2(0, r.y + 4)]
	parts.append([grid(46, UP, top, false), Transform3D(), m])
	for c in chutes:
		var way := _along(c.x - c.y, c.x + c.y)
		var wide: float = way[-1]; var cols := clampi(int(wide), 8, 120); var down := _steps(lip - .05, 0.0, clampi(int(lip / 2.3), 12, 56), 2.0)
		var lie := range(cols + 1).map(func(j: int): var s: float = wide * j / cols; var i := clampi(way.bsearch(s), 1, 64); return lerpf(c.x - c.y, c.x + c.y, (i - 1 + (s - way[i - 1]) / (way[i] - way[i - 1])) / 64.0))
		for inner in ([1.0, 0.0] if mist == 0 else [0.0]):
			var at := func(i: int, j: int) -> Array:
				var a: float = lie[j]; var h: float = down[i]; var y := lip - h; var k := sqrt(y / lip); var t := sqrt(2 * y / 9.8); var s := wide * j / cols - wide / 2
				var from := heart + _to(a) * face(a, lip); var off := _off(a); var wall := (heart + _to(a) * face(a, h) - from).dot(off)
				var thick := clampf((lip - crown(from)) / .6, 0, 1)   # 川底の岩が水より高い所では、途切れる
				var fat := _noise(Vector3((s + c.x * 90) * .13, inner * 7, y * .012)) * 2.6 * k + thick * .8 * k   # 筋ごとに、手前へふくらむ
				var out := maxf(lerpf(3, 4.4, mist) * t + fat - inner * 2 * k, wall + .15 + .9 * smoothstep(0, .2, k) - .1 * inner)   # 縁の岩で折れて、張り出した棚を伝い、下では壁から離れる
				for q in steps: if h < q.x: out = maxf(out, (heart + _to(a) * face(a, q.x - 1.5) - from).dot(off) + 2.6 * sqrt(2 * (q.x - h) / 9.8) + fat * .6 - inner)   # 段の縁から、もう一度
				var at2 := from + off * out + Vector2(off.y, -off.x) * s * k * lerpf(-.1, 1.1, mist)   # 落ちるにつれて細る。霧にほどける水は広がる
				return [Vector3(at2.x, h, at2.y), Color(thick, inner, 0), Vector2(s, y), Vector2(t, wide / 2)]
			parts.append([grid(cols, down.size() - 1, at, false), Transform3D(), m])
	return Shape.merge(parts)

# 水の落ちる所を、滝つぼの泡に伝える: 幅の半分、真ん中の z、両端が手前へ曲がる強さ
func _spout() -> Vector3:
	var a: float = chutes[-1].x + chutes[-1].y; var end := heart + _to(a) * edge(a); return Vector3(minf(end.x, girth.x * girth.y) - 4 if end.x > 8 else 3.0, front() + 7, maxf(end.y - front(), 0) / end.x ** 2 if end.x > 30 else 0.0)

# 滝つぼの水面。星の丸みに沿わせた円盤で、岸の線は地面との境目に任せる
func basin() -> ArrayMesh:
	var at := func(i: int, j: int) -> Array:
		var a := TAU * j / 60; var q := pool + Vector2(cos(a), -sin(a)) * (shore(Vector2(cos(a), -sin(a))) + 4) * i / 6; return [Vector3(q.x, -q.length_squared() / 8000, q.y), Color.WHITE, Vector2.ZERO, Vector2.ZERO]
	return Shape.merge([[grid(60, 6, at, true), Transform3D(), Falls.water(Vector3(.035, .15, .14), 1.0, _spout())]])

# 滝の足もとから立つ水煙。いつもこちらを向く板。UV2 が板の中心からのずれ、色の g は濃さ
func spray() -> ArrayMesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var boards := []   # [場所, 幅と高さの半分, 濃さ]
	var ends := Vector2(chutes[0].x - chutes[0].y, chutes[-1].x + chutes[-1].y); var span: float = _along(ends.x, ends.y)[-1]
	var tall := clampi(roundi(span / 9.5), 3, 8); var low := clampi(roundi(span / 12), 2, 6); var big := clampf(span / tall / 9.5, .8, 1.5) * clampf(sqrt((steps[-1].x if steps else lip) / 60), .55, 1.1); if chutes.size() == 1 and span > 60: ends *= .72   # 曲がった縁では、奥にこもる
	for i in tall + low:   # 高く立つものと、水面を這うもの
		var flat_ := i >= tall; var a := lerpf(ends.x, ends.y, (i - tall + .5) / low if flat_ else (i + .5) / tall); var q := heart + _to(a) * edge(a) + _off(a) * ((15.0 if flat_ else 9.0) + 2.5 * sin(i * 1.9)); var r := (11.0 + 3 * sin(i * 2.3)) * big
		boards.append([Vector3(q.x, r * (.12 if flat_ else .5), q.y), Vector2(r, r * (.35 if flat_ else .8)), lerpf(1, .6, mist)])
	if mist > 0:   # 落ちる途中でほどけた水。下ほど大きく淡い
		for i in 9:
			var k := i / 8.0; var y := lip * lerpf(.66, .07, k); var c: Vector2 = chutes[0]; var q := heart + _to(c.x) * face(c.x, lip) + _off(c.x) * (4.4 * sqrt(2 * (lip - y) / 9.8) + 5); var r := lerpf(7, 18, k)
			boards.append([Vector3(q.x + sin(i * 2.4) * 4 * k, y, q.y), Vector2(r, r * 1.25), lerpf(.4, .7, k) * mist])
	for i in boards.size():
		for q in [[-1, -1], [1, 1], [1, -1], [-1, -1], [-1, 1], [1, 1]]:
			st.set_uv(Vector2(q[0], q[1])); st.set_uv2(Vector2(q[0], q[1]) * boards[i][1]); st.set_color(Color(fposmod(i / 9.0, 1), boards[i][2], 0)); st.set_normal(Vector3.UP); st.add_vertex(boards[i][0])
	var m := Falls.skin("spray"); st.set_material(m); return st.commit()

# 崖と大岩から押し戻す。l は滝の節の座標
func push_out(l: Vector3, margin: float) -> Vector3:
	var v := Vector2(l.x, l.z) - heart; var far := v.length()
	if far < 115 and l.y > -40:
		var r := edge(atan2(v.x, v.y)) - .8 + margin
		if far < r and l.y < crown(v + heart): v = heart + (v / maxf(far, .01) if far > .01 else Vector2(0, 1)) * r; return Vector3(v.x, l.y, v.y)
	for q in rocks:
		var b := Vector2(l.x - q.x, l.z - q.z); var r: float = q.y * .85 + margin
		if b.length() < r and l.y < q.y * .8: b = b.normalized() * r if b.length() > .01 else Vector2(0, r); return Vector3(q.x + b.x, l.y, q.z + b.y)
	return l
