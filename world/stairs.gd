class_name Stairs
# 歯車の世界 (works.gd) の階段と、登れない岩のすそを囲う歯の板。座標は遺産の節。形は一つにまとめ、一度で描く
# 階段は、湯の華の白い段に、歯車の歯が一つおきに突き出たもの。段の縁の真鍮は、自分で光って見える (点の色の a。works_brass.gdshader)
# 立つ面は、見える段ではなく、段のまん中を通るなめらかな坂。段のままだと、走った時に目が激しく上下する。見える段とのずれは、段の高さの半分 (14 cm) まで
const RISE := .28; const TOOTH := .28; const SKIRT := 1.3   # 一段の高さ / 歯が横へ出る分 / 両わきの白い裾の幅
# [下から上へ、段の鼻を通る線, 幅の半分, 両わきに裾を付ける高さ]。岩の高さより、少しだけ上を通す。裾は、まわりの岩より高く浮く所だけ
static func flights() -> Array:
	var curl: Array[Vector3] = [Vector3(21.5, -20, 33.2), Vector3(21.9, -19, 35.2), Vector3(22.3, -17.78, 37.2), Vector3(22.1, -17.62, 39), Vector3(21.1, -17.48, 40.3)]   # せり出しから大空間の壁ぞいに下りる坂 (pamukkale.py の lean) の、いちばん下。岩のこぶを越えて、床へ向く
	for i in range(1, 33): var a := lerpf(1.25, 2.93, i / 32.0); curl.append(Vector3(12 + 28.3 * cos(a), -20 + 16.8 * (1 - clampf((PI - .24 - a) / (PI - 1.24), 0, 1)) + .08, 14 + 28.3 * sin(a)))
	return [[curl, 1.45, -17.4], [[Vector3(18.9, -20, 27), Vector3(24.5, -15.2, 27), Vector3(26.5, -13.95, 27)] as Array[Vector3], 1.9, INF], [[Vector3(29, -13.7, 27.2), Vector3(34.4, -9.3, 27.2), Vector3(36.8, -8, 27.2)] as Array[Vector3], 1.9, INF]]
# [床の高さ, すその線]。線の進む向きの左が岩。登れそうで、どこへも行けない斜面だけを囲う
const BANKS := [[-20.0, [Vector2(19.0, 35.4), Vector2(17.2, 35.1), Vector2(15.8, 35.7), Vector2(14.4, 36.5), Vector2(12.8, 35.8), Vector2(11.1, 35.0), Vector2(9.5, 34.1), Vector2(7.9, 33.1), Vector2(6.2, 33.0), Vector2(4.3, 33.4), Vector2(2.5, 34.0), Vector2(0.8, 34.4), Vector2(-0.9, 33.8), Vector2(-2.3, 32.8), Vector2(-3.9, 31.9), Vector2(-5.1, 30.4), Vector2(-5.9, 28.6), Vector2(-7.0, 27.0), Vector2(-8.5, 25.7), Vector2(-9.7, 24.3), Vector2(-10.8, 22.9), Vector2(-11.9, 21.5), Vector2(-12.6, 20.0), Vector2(-12.2, 18.4), Vector2(-11.6, 16.7), Vector2(-10.9, 14.8), Vector2(-10.1, 12.9), Vector2(-8.9, 11.3), Vector2(-7.6, 9.9), Vector2(-7.0, 8.0), Vector2(-6.7, 6.0), Vector2(-6.5, 3.9), Vector2(-5.7, 2.1), Vector2(-4.7, 0.3), Vector2(-4.3, -1.6), Vector2(-3.5, -3.4), Vector2(-1.9, -4.6), Vector2(-0.2, -5.7), Vector2(1.7, -6.3), Vector2(3.7, -6.6), Vector2(5.6, -7.1), Vector2(6.7, -8.6), Vector2(7.5, -10.5), Vector2(7.8, -12.5), Vector2(7.7, -14.5)]],
	[-20.0, [Vector2(16.2, -5.9), Vector2(17.7, -6.6), Vector2(18.2, -8.8), Vector2(18.0, -11.3), Vector2(17.2, -13.6)]], [-20.0, [Vector2(20.7, -14.1), Vector2(21.3, -12.3), Vector2(21.8, -10.3), Vector2(22.1, -8.5), Vector2(22.6, -7.0), Vector2(23.7, -6.4), Vector2(24.3, -5.6), Vector2(24.1, -3.9), Vector2(23.6, -2.2), Vector2(22.7, -0.5), Vector2(22.2, 1.4)]],
	[-14.0, [Vector2(22.1, -12.2), Vector2(24.2, -12.0), Vector2(26.2, -11.3), Vector2(27.8, -10.2), Vector2(29.8, -10.1), Vector2(31.7, -9.6), Vector2(33.0, -8.1), Vector2(33.9, -6.2), Vector2(34.1, -4.1)]]]
const WALL := 2.0; const BACK := 3.4   # 板の高さ (人が上がれるのは 1.2 m まで) / 板の上の面が、岩へ入りこむ奥行き

var k := Works.Kit.new(); var seat := PackedVector3Array()   # 見える形 / 立つ面 (三つで一枚、表から見て時計回り)
static func todo(done: Callable) -> Array[Callable]:   # 一コマに少しずつ作る。終われば、できた形を done へ渡す
	var s := Stairs.new(); var out: Array[Callable] = []
	for f: Array in flights(): out.append(s._flight.bind(f[0], f[1], f[2]))
	for b: Array in BANKS: out.append(s._bank.bind(b[0], b[1]))
	out.append(func() -> void: done.call(s._mesh())); return out
func _mesh() -> ArrayMesh:
	var m := k.mesh(); var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = seat; a[Mesh.ARRAY_INDEX] = PackedInt32Array(range(seat.size())); m.set_meta("parts", [[a, Works.brass()]]); return m

const STONE := .8   # 白い石の印 (works_brass.gdshader)
func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, out: Vector3, ca: Color, cb := ca, cc := ca, cd := ca) -> void:   # 四隅を順に。out のほうが表
	if (c - a).cross(b - a).dot(out) < 0: var q := b; b = d; d = q; var e := cb; cb = cd; cd = e
	k.quad(a, b, c, d, ca, cb, cc, cd)
func _floor(a: Vector3, b: Vector3, c: Vector3, d: Vector3, out := Vector3.UP) -> void:
	if (c - a).cross(b - a).dot(out) < 0: var q := b; b = d; d = q
	seat.append_array([a, b, c, a, c, d])
# 上の面の四隅 (手前の左右、奥の右左) から下へ down の塊
func _slab(fl: Vector3, fr: Vector3, br: Vector3, bl: Vector3, down: float, top: Color, side: Color) -> void:
	var v := Vector3.DOWN * down; var mid := (fl + fr + br + bl) / 4; _quad(fl, fr, br, bl, Vector3.UP, top)
	for e: Array in [[fl, fr], [fr, br], [bl, fl]]: _quad(e[0], e[1], e[1] + v, e[0] + v, ((e[0] + e[1]) / 2 - mid) * Vector3(1, 0, 1), side)

func _flight(line: Array[Vector3], half: float, skirt: float) -> void:
	var far: Array[float] = [0.0]; for i in line.size() - 1: far.append(far[i] + Vector2(line[i + 1].x - line[i].x, line[i + 1].z - line[i].z).length())
	var all: float = far[-1]; var low := line[0].y; var high := line[-1].y; var many := roundi((high - low) / RISE)
	var on := func(s: float) -> Vector3:   # 道のり s の所
		var i := 0; while i < line.size() - 2 and far[i + 1] < s: i += 1
		return line[i].lerp(line[i + 1], (s - far[i]) / (far[i + 1] - far[i]))
	var side := func(s: float) -> Vector3: var d: Vector3 = (on.call(minf(s + .6, all)) - on.call(maxf(s - .6, 0))) * Vector3(1, 0, 1); return d.normalized().cross(Vector3.UP)   # 登る人の右
	var when := func(y: float) -> float:   # 高さ y になる道のり
		for i in line.size() - 1: if line[i + 1].y >= y - 1e-4: return lerpf(far[i], far[i + 1], clampf((y - line[i].y) / (line[i + 1].y - line[i].y), 0, 1))
		return all
	for i in many:
		var s0: float = when.call(lerpf(low, high, float(i) / many)); var s1: float = when.call(lerpf(low, high, (i + 1.0) / many)); var y := lerpf(low, high, (i + .5) / many); var tooth := i % 2 == 1; var near := exp(-minf(s0, all - s0) * .5)   # near: 登り口の灯りに近い
		var at := func(s: float, x: float, up := 0.0) -> Vector3: var p: Vector3 = on.call(s) + side.call(s) * x; p.y = y + up; return p
		var white := Color(.45 if tooth else .3, .2, STONE, .9 - .15 * near); var shade := Color(.1, .6, STONE, 1); _slab(at.call(s0, -half), at.call(s0, half), at.call(s1 + .04, half), at.call(s1 + .04, -half), .9, white, shade)
		for j in 6:   # 段の縁の真鍮。よく踏まれるまん中は磨かれて光り、両端と、石とのすき間は、くすんで緑青がふく
			var u := [j / 3.0 - 1, (j + 1) / 3.0 - 1]; var hue := func(x: float, edge: float) -> Color: var rub := clampf(1.15 - absf(x) * .95 - edge, 0, 1); return Color(rub, .15 + .6 * (1 - rub), 0, lerpf(.95, .8 - .1 * near, rub))
			var q := func(x: float, s: float, up: float) -> Vector3: return at.call(s, x * half, up)
			_quad(q.call(u[0], s0 - .05, .03), q.call(u[1], s0 - .05, .03), q.call(u[1], s0 + .09, .03), q.call(u[0], s0 + .09, .03), Vector3.UP, hue.call(u[0], 0.0), hue.call(u[1], 0.0), hue.call(u[1], .45), hue.call(u[0], .45))
			_quad(q.call(u[0], s0 - .05, .03), q.call(u[1], s0 - .05, .03), q.call(u[1], s0 - .05, -.1), q.call(u[0], s0 - .05, -.1), at.call(s0 - 1, 0) - at.call(s0, 0), hue.call(u[0], .1), hue.call(u[1], .1), hue.call(u[1], .6), hue.call(u[0], .6))
		if tooth: for e: float in [-1.0, 1.0]: _slab(at.call(s0 - .05, e * (half - .1), .07), at.call(s0 - .05, e * (half + TOOTH), .07), at.call(s1 - .03, e * (half + TOOTH), .07), at.call(s1 - .03, e * (half - .1), .07), .8, Color(.6, .4, 0, .96), Color(.35, .6, 0, .98))   # 突き出た歯
	# 立つ面と、両わきの裾。下の端は床の中まで、上の端は少し先まで延ばす
	var cut: Array[float] = [-.8]; var n := ceili(all / .7); for i in n + 1: cut.append(all * i / n)
	cut.append(all + .5); var rows := []
	for s in cut:
		var p: Vector3 = on.call(clampf(s, 0, all)); var x: Vector3 = side.call(clampf(s, 0, all)); var d := Vector3.UP.cross(x); p += d * (s - clampf(s, 0, all)); if s < 0: p.y += s * .6
		var w := half + TOOTH; rows.append([p - x * (w + SKIRT) + Vector3.DOWN * 2.4, p - x * w, p + x * w, p + x * (w + SKIRT) + Vector3.DOWN * 2.4])
	for i in rows.size() - 1: for j in 3:
		if j != 1 and rows[i][1].y > skirt: continue
		_floor(rows[i][j], rows[i][j + 1], rows[i + 1][j + 1], rows[i + 1][j]); var v := Vector3.DOWN * .12
		if j != 1: _quad(rows[i][j] + v, rows[i][j + 1] + v, rows[i + 1][j + 1] + v, rows[i + 1][j] + v, Vector3.UP, Color(.3, .2, STONE, .97))
	for s: float in [.1, all - .1]: for e: float in [-1.0, 1.0]: var p: Vector3 = on.call(s) + side.call(s) * e * (half + TOOTH + .25); _post(p + Vector3.DOWN * .5)

# 登り口の低い柱: 伏せた歯車から立つ鉄の軸と、かごに入った灯り
func _post(p: Vector3) -> void:
	var iron := Color(.5, .4, 1, .9); var gold := Color(.8, .2, 0, .87); var up := func(y: float) -> Transform3D: return Transform3D(Basis(), p + Vector3.UP * y)
	k.add(Shape.cyl(.10, .14, 1.5, 10), up.call(.55), iron)
	for q: Vector2 in [Vector2(.62, .32), Vector2(1.28, .22)]:   # 根もとの歯車と、灯りの受け皿
		k.add(Shape.cyl(q.y, q.y, .12, 16), up.call(q.x), gold)
		for i in 8: k.box(.14, .12, q.y * .42, Transform3D(Basis(Vector3.UP, i * TAU / 8), p + Vector3.UP * q.x).translated_local(Vector3(0, 0, q.y + .05)), gold)
	k.add(Shape.ball(.14, .32, 10), up.call(1.52), Color(1, 0, .66)); k.add(Shape.cyl(.05, .24, .14, 12), up.call(1.78), gold)
	for i in 4: var d := Vector3.RIGHT.rotated(Vector3.UP, i * TAU / 4 + .4) * .19; k.rod(p + d + Vector3.UP * 1.32, p + d + Vector3.UP * 1.74, .018, .018, gold, 5)
	var r := .16; var c := [Vector3(-r, 1.9, -r), Vector3(r, 1.9, -r), Vector3(r, 1.9, r), Vector3(-r, 1.9, r)].map(func(v: Vector3) -> Vector3: return p + v)
	_floor(c[0], c[1], c[2], c[3]); for i in 4: var a: Vector3 = c[i]; var b: Vector3 = c[(i + 1) % 4]; var v := Vector3.DOWN * 2; _floor(a, b, b + v, a + v, (a + b) / 2 - p - Vector3.UP * 1.9)

# 登れない岩のすそ: 歯を上へ向けた、鋲打ちの大きな歯ざお
func _bank(y: float, line: Array) -> void:
	var out := []   # 点ごとの、岩と反対の向き
	for i in line.size(): var d: Vector2 = (line[mini(i + 1, line.size() - 1)] - line[maxi(i - 1, 0)]).normalized(); out.append(Vector2(-d.y, d.x))
	var at := func(q: Vector2, h: float) -> Vector3: return Vector3(q.x, y + h, q.y)
	for i in line.size() - 1:
		var a: Vector2 = line[i] + out[i] * .3; var b: Vector2 = line[i + 1] + out[i + 1] * .3; var ba: Vector2 = line[i] - out[i] * BACK; var bb: Vector2 = line[i + 1] - out[i + 1] * BACK; var o: Vector2 = (out[i] + out[i + 1]).normalized(); var front := Vector3(o.x, 0, o.y)
		var skin: Color = [Color(.25, .5, 1, 1), Color(.35, .45, 0, 1), Color(.25, .55, .5, 1)][(i * 7 + line.size()) % 3]; var rim := Color(.3, .6, 0, 1)
		_quad(at.call(a, -.5), at.call(b, -.5), at.call(b, WALL), at.call(a, WALL), front, skin); _quad(at.call(a, WALL), at.call(b, WALL), at.call(bb, WALL), at.call(ba, WALL), Vector3.UP, Color(.1, .8, 1, 1))
		_floor(at.call(a, -.5), at.call(b, -.5), at.call(b, WALL), at.call(a, WALL), front); _floor(at.call(a, WALL), at.call(b, WALL), at.call(bb, WALL), at.call(ba, WALL))
		for h: Vector2 in [Vector2(.05, .22), Vector2(1.55, .2)]: _slab(at.call(a + o * .09, h.x + h.y), at.call(b + o * .09, h.x + h.y), at.call(b, h.x + h.y), at.call(a, h.x + h.y), h.y, rim, rim)   # 上下の帯
		for j in 4: var q := a.lerp(b, (j + .5) / 4); k.add(Shape.ball(.07, .1, 6), Transform3D(Basis(Vector3.RIGHT, PI / 2), at.call(q + o * .02, .5)), Color(.7, .4, .5)); k.add(Shape.ball(.07, .1, 6), Transform3D(Basis(Vector3.RIGHT, PI / 2), at.call(q + o * .02, 1.35)), Color(.7, .4, .5))
		for j in 3:   # 上の歯。先が細い
			var m := a.lerp(b, (j + .5) / 3); var x := (b - a).normalized(); var f := [m - x * .26, m + x * .26, m + x * .15, m - x * .15]; var dull := Color(.25, .6, 0, 1); var back := -o * .5
			_quad(at.call(f[0], WALL - .1), at.call(f[1], WALL - .1), at.call(f[2], WALL + .5), at.call(f[3], WALL + .5), front, dull); _quad(at.call(f[3], WALL + .5), at.call(f[2], WALL + .5), at.call(f[2] + back, WALL + .5), at.call(f[3] + back, WALL + .5), Vector3.UP, Color(.45, .4, 0, 1))
			for e: Array in [[f[0], f[3], -1.0], [f[1], f[2], 1.0]]: _quad(at.call(e[0], WALL - .1), at.call(e[1], WALL + .5), at.call(e[1] + back, WALL + .5), at.call(e[0] + back, WALL - .1), Vector3(x.x, 0, x.y) * e[2], dull)
	for e in [0, line.size() - 1]:   # 両はし
		var a: Vector2 = line[e] + out[e] * .3; var b: Vector2 = line[e] - out[e] * BACK; var d: Vector2 = (line[1] - line[0]) * -1 if e == 0 else line[e] - line[e - 1]; var way := Vector3(d.x, 0, d.y)
		_quad(at.call(a, -.5), at.call(b, -.5), at.call(b, WALL), at.call(a, WALL), way, Color(.25, .5, 1, 1)); _floor(at.call(a, -.5), at.call(b, -.5), at.call(b, WALL), at.call(a, WALL), way)
