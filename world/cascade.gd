class_name Cascade
extends RefCounted
# イグアスの滝の形: 横に長い崖に、岩と緑で分かれた幾筋もの流れが並び、段で受けられて二度落ちる。水の刻んだ崖、落ちる水、滝つぼ、水煙の網。立つ面と当たりは、見えている岩から footing.gd が読む。どこに置くか、地面をどう掘るかは falls.gd に、崖の後ろの土地は upland.gd にある。
# 地面の高さに使う関数 (summit, face, valley など) は、地面を作る裏の糸でも走る。型のない演算を裏の糸どうしが同時に走らせると落ちるので、そこで使う値には必ず型を付ける
# 座標は、滝つぼの水面を高さ 0、崖の奥から滝つぼへ向かう向きを +z とする、滝の節のもの
var pool := Vector2(0, 58)      # 滝つぼの中心 (x, z)
var girth := Vector2(33, 1.4)   # 滝つぼの半径と、横への広さ (1 が円)
var deep := 5.5                 # 滝つぼのいちばん深い所
var heart := Vector2(0, -100)   # 崖の中心
var rim: Array[float] = [122, 127, 137, 148, 146, 140, 134, 130, 128, 126, 125, 125, 125]   # 崖の外まわり。中心からの距離を、正面から真裏まで15度ごとに。正面は水に削られて奥へ引っこみ、両脇が前へ張り出す
var steps: Array[Vector2] = [Vector2(26, 15)]   # 崖の途中の段を、上から順に: 高さ、奥行き。水はここで受けられ、縁からもう一度落ちる
var lip := 64.0                 # 落ち口の水面の高さ
var chutes: Array[Vector2] = [Vector2(-.6, .018), Vector2(-.497, .07), Vector2(-.345, .016), Vector2(-.277, .027), Vector2(-.172, .038), Vector2(-.012, .084), Vector2(.15, .016), Vector2(.213, .023), Vector2(.337, .084), Vector2(.497, .026), Vector2(.6, .012)]   # 落ち口ごとの、向きの真ん中と幅の半分 (ラジアン)
var river := Vector2(40, 88)    # 上の川の幅の半分。奥と、落ち口
var stream := Vector3(230, 60, 4)   # 川をさかのぼる長さ、その間に横へ曲がる幅、上る高さ。奥ほど細り、丘のかげで消える
var wind := 9.0                 # 上の川が、岸から岸へくねる幅
var flank := Vector2(.72, 1.4)  # 崖の正面が終わり、まわりの斜面が崖の高さに届くまでの向き (ラジアン)
var table := Vector2(40, 170)   # 崖の縁から外へ、平らな土地の続く長さと、そこから元の地面へ下りる長さ
var span := 130.0               # 岩の模様を刻む半径。大きな崖ほど大きく
var land := {"top": 2.0, "swell": 3.0, "back": 3.0, "stair": 3.0}   # 崖の上の面: 落ち口からの高さ、うねり、奥の高まり、段
var splash := 1.5               # 落ちる水の外側へ、岩が濡れる幅
var green := .6                 # 崖じゅうに苔と草の付く濃さ
var shrubs := 100               # 段と岸と崖の上に茂る木の数
var rocks: Array[Vector3] = [Vector3(-44, 4.6, 41), Vector3(47, 5.4, 44), Vector3(-29, 3.0, 37), Vector3(19, 3.4, 34), Vector3(33, 2.4, 40), Vector3(-9, 2.2, 32), Vector3(-55, 2.8, 57)]   # 滝つぼの大岩: x, 半径, z

# 滝つぼの岸までの距離。v は中心からの (x, z)
func shore(v: Vector2, wavy := 1.0) -> float:   # wavy: 岸のくねりの強さ
	var a := v.angle(); return girth.x / sqrt(cos(a) ** 2 / girth.y ** 2 + sin(a) ** 2) + wavy * (3.4 * sin(a * 2 + .7) + 2.2 * sin(a * 5 + 2) + 1.1 * sin(a * 11)) + 8 * smoothstep(-.35, -.75, sin(a))   # 崖の側は、落ちる水の下まで広げる
func reach() -> float: return girth.x * girth.y + 11   # 岸のいちばん遠い所
func bank() -> float: return 35 * pow(girth.y, 1.4)   # 岸から外へ、元の地面までなじませる幅。広い滝つぼほど、まわりの山を深く切るので広くとる

# 崖の裾の外まわり: 向き a (0 が正面) での、中心からの距離
func edge(a: float) -> float:
	a = wrapf(a, -PI, PI); var u := absf(a) / PI * 12; var i := mini(int(u), 11); var k := smoothstep(0, 1, u - i)
	return lerpf(rim[i], rim[i + 1], k) + (2.6 * sin(a * 7 + 1) + 1.8 * sin(a * 17 + a * a)) * smoothstep(.3, .7, absf(a))
# 段の奥行きが残る割合。正面のまん中には段がなく、水は一気に落ちる。そこから両脇へ、斜めにつながる
func _ledged(a: float) -> float: return smoothstep(.1, .34, absf(a) + .05 * sin(a * 40))
# 向き a での段。縦の割れ目で区切られた岩の塊ごとに、高さも奥行きもふぞろいで、所々で二段に割れる
func tiers(a: float) -> Array[Vector2]:
	var out: Array[Vector2] = []; var w := smoothstep(.1, .25, absf(a)); var s := a * span; var deep_ := _ledged(a)
	for q: Vector2 in steps:
		var low := clampf(q.x + w * (_block(s, 3) - .5) * 34, 9, lip - 20); var part := lerpf(1, clampf(_block(s, 8) * 1.5, .25, 1), w)
		out.append(Vector2(low, q.y * deep_ * part)); out.append(Vector2(minf(low + 8 + 16 * _block(s, 5), lip - 5), q.y * deep_ * (1 - part)))
	return out
func _block(s: float, sd: float) -> float:   # 幅 9〜15 m ほどの塊ごとに決まる、0〜1 の数。となりとの境は、切り立つ
	s = s / 12 + .35 * sin(s * .11 + sd); var i := floorf(s); return lerpf(fposmod(sin(i * 12.99 + sd) * 437.5, 1), fposmod(sin((i + 1) * 12.99 + sd) * 437.5, 1), smoothstep(.72, 1, s - i))
# 高さ y より下にある段が、崖を奥へ引っこめる長さ
func shelf(y := 1e9, a := 0.0) -> float:
	var sum := 0.0
	if y >= lip:   # 段はどれも縁より低い。地面を作る時は、いつもここで済む
		for q: Vector2 in steps: sum += q.y * _ledged(a)
		return sum
	for q: Vector2 in tiers(a): sum += q.y * smoothstep(q.x - 1.4, q.x + 1.4, y)
	return sum
func front() -> float: return heart.y + edge(0)   # 正面の崖の z
func side(a: float) -> float: return smoothstep(flank.x, flank.y, absf(a))   # 0 が正面の崖、1 が後ろの土地
func span_out() -> float: var far: float = rim.max(); return far + 5 + table.x + table.y   # 土地を上げる、いちばん遠い所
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
	for c: Vector2 in chutes: d = minf(d, (absf(wrapf(a - c.x, -PI, PI)) - c.y) * r)
	return d

static var _n: FastNoiseLite = _rough()   # 地面を作る裏の糸からも読むので、初めに作っておく
static func _rough() -> FastNoiseLite: var n := FastNoiseLite.new(); n.seed = 11; n.frequency = 1; n.fractal_octaves = 3; return n
static func _noise(p: Vector3) -> float: return _n.get_noise_3dv(p)

# 上の川の、真ん中の x、幅の半分、水面の高さ。奥へ s m さかのぼるほど細り、曲がりながら上る
func _river(z: float) -> Vector3:
	var s := front() - z; var k := clampf(s / stream.x, 0, 1)
	return Vector3(wind * sin(-s * .045) * smoothstep(2, 32, s) + stream.y * k * k * (1.6 - .6 * k) + 14 * sin(k * 9) * k, lerpf(river.y, river.x, smoothstep(10, 67, s)) * (1 - .9 * smoothstep(.3, 1, k)), lip + stream.z * pow(maxf(s - 70, 0) / (stream.x - 70), 1.4))
# 川筋なら 0、岸を上がりきれば 1
func valley(at: Vector2) -> float: return 1.0 if front() - at.y > stream.x else maxf(_shore(at), _head(at.y))
func _shore(at: Vector2) -> float:   # 川の横の岸だけ
	var s := front() - at.y
	var r := _river(at.y); var d := absf(at.x - r.x) / _slant(at.y); var swell: float = land.swell
	return smoothstep(r.y - 2 * smoothstep(50, 20, s) if r.y > 4 else r.y * .5, r.y + lerpf(maxf(3, swell * 1.6), 20, smoothstep(12, 60, s)), d)   # 起伏の大きい崖の上では、落ち口の脇の岩も、幅を取って下りる
func _head(z: float) -> float: return smoothstep(stream.x - 95, stream.x - 5, front() - z)   # 川の終わりは、長い谷の頭で地面に消える
func spread(back: float) -> float: return 1 + lip / Galaxy.EARTH_R * smoothstep(-10, -60, back)
const SPRING := .82   # 川の水が見えはじめる所。上る長さのうち、落ち口からの割合
func _reach(z: float) -> float: return (_river(z).y * 1.1 + 4) * _slant(z)   # 川筋から横へ、見える水の端まで。端は土手にもぐる
func _slant(z: float) -> float: var lean := _river(z - 1).x - _river(z).x; return sqrt(1 + lean * lean)   # 川が斜めに走る所で、横に測った幅が伸びる割合

# 崖の上の面の高さ
func summit(at: Vector2) -> float:
	var v := at - heart; var a := atan2(v.x, v.y); var u := v.length() / (edge(a) - shelf(1e9, a)); var brow := (1 - side(a)) * smoothstep(.5, .75, u) * float(u < 1.2)   # brow: 崖の縁。中心の近くまで効かせると、向きの境が裂け目になる
	var top: float = land.top; var swell: float = land.swell; var back: float = land.back; var ledge: float = land.stair
	var h := lip + top + swell * _noise(Vector3(at.x, 0, at.y) * .021) + back * smoothstep(-10, -85, at.y)
	if brow > 0:   # 縁では、固い層ごとの段が出る。段の角は崩れて、なだらかに下りる
		h = lerpf(h, minf(h, lip + 2.5), brow * smoothstep(40, 4, aside(at)))   # 水が削った落ち口の脇は低い
		var t: float = (h + ledge * .5 * _noise(Vector3(at.x * .07, 4, at.y * .07))) / ledge; var floor_ := floorf(t)
		h = lerpf(h, (floor_ + smoothstep(.15, .85, t - floor_)) * ledge, .65 * brow) - minf(3.5, top) * smoothstep(.9, 1, u) ** 2 * brow
	var k := valley(at)
	if k >= 1: return h
	var bed := _river(at.y).z - .9 - 2.2 * smoothstep(45, 70, front() - at.y) + 1.2 * smoothstep(.12, .5, _noise(Vector3(at.x * .12, 5, at.y * .05))) * smoothstep(.84, .95, u) * brow   # 川は落ち口まで一続き。縁でだけ、川底の岩が水を分ける。水に洗われて、丸く低い
	bed = lerpf(bed, lip + 1.6 + 2.0 * _noise(Vector3(at.x * .2, 8, at.y * .2)), smoothstep(-.5, 2.5, aside(at)) * smoothstep(.72, .84, u) * brow)   # 落ち口のあいだの岩の島
	var bank := _river(at.y).z + .4; var e := _shore(at); bank = lerpf(bed, bank, sqrt(e / .1)) if e < .1 else lerpf(bank, h, smoothstep(.1, 1, e))   # 水ぎわで水面の上へ出る土手。低い土地へは、なだらかに下りる
	return maxf(lerpf(bed, h, k), lerpf(bank, h, _head(at.y)))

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
	a = wrapf(a, -PI, PI); var s := a * span   # 網は0から一周、水と当たりは左右に数える。どちらで尋ねても同じ岩になるように
	var ledge := _noise(Vector3(3, y * .085, a * .5)) * 3.4 + _noise(Vector3(9, y * .27, a)) * 1.3   # 固い層は張り出し、柔らかい層は引っこむ
	var cleft := pow(1 - minf(absf(_noise(Vector3(s * .045, y * .006, 2))) * 4, 1), 2) * 3.6 + absf(_noise(Vector3(s * .16, y * .03, 7))) * 2
	cleft += 9 * smoothstep(.2, .3, absf(a)) * maxf(_noise(Vector3(s * .021, y * .008, 12)), 0)   # 両脇では、崩れて引っこんだ所と、残って張り出した所の差が大きい
	return edge(a) * .985 - shelf(y, a) - .05 * maxf(y, 0) - maxf(cleft + 1.6 - ledge, 0)
# 岩の濡れ方。r: 落ちる水の近さ (0.5 が濡れる境)、g: しぶきで苔の付く所。b: 両端の、まわりの斜面に溶けこむ所。cliff.gdshader が読む
func _damp(v: Vector3) -> Color:
	var g := aside(Vector2(v.x, v.z)); var z := v.z - front(); var a := atan2(v.x - heart.x, v.z - heart.y)
	return Color(clampf(.5 + (splash - g) / 40, 0, 1) * smoothstep(-42, -14, z), maxf(smoothstep(27, 1, g) * smoothstep(-22, -2, z), green), smoothstep(.02, .4, side(a)))

# 平らな割れ口で削いだ、半径 1 ほどの岩。水面のすぐ下で切る。沈んだ輪郭は、水を透かして暗い弧に見える
static func _boulder(k: int, damp: Color, foot := 0.0) -> ArrayMesh:   # foot: 切る高さ。浅い川では川底まで
	var st := SurfaceTool.new(); st.create_from(Shape.ball(1, 2, 18), 0); var m := st.commit().surface_get_arrays(0); var v: PackedVector3Array = m[Mesh.ARRAY_VERTEX]
	for i in v.size():
		var p := v[i]; var far := 1.0
		for f in 9: var cut := Vector3(sin(f * 2.4 + k), cos(f * 1.7 + k * 2) * .8, sin(f * 1.1 + k * 3)).normalized(); far = minf(far, (.72 + .16 * sin(f * 5 + k)) / maxf(p.dot(cut), .01))
		v[i] = p * far; if v[i].y < foot: v[i] = Vector3(v[i].x * .5, foot, v[i].z * .5)   # 切り口は内へ寄せる。下のほうが太い岩で、薄いつばが外へ残ると、その下へもぐり込む
	var c := PackedColorArray(); c.resize(v.size()); c.fill(damp); m[Mesh.ARRAY_COLOR] = c
	m[Mesh.ARRAY_VERTEX] = v; st.clear(); st.create_from_arrays(m); st.generate_normals(); return st.commit()

# 上から下への高さの並び。段のまわりは細かく刻む。崖が段より低い所では、上の面にそろえる
func _steps(top: float, foot: float, n: int, curve: float, a: float) -> Array:
	var out := range(n + 1).map(func(i): return lerpf(top, foot, pow(float(i) / n, curve)))
	for q in tiers(a): out.append_array(range(7).map(func(i): return minf(top, q.x + 1.5 - i * .5)))
	out.sort(); out.reverse()
	return out

# 崖: 上の面を奥から縁へ、縁から壁を下へたどる網。見える正面だけで、両端は上げた地面に埋まる。壁には、水平の層の出入りと、縦の割れ目を彫る
const CAP := 60.0   # 上の面の、縁から奥への幅。その先は本物の地面
func cliff() -> ArrayMesh:
	const RINGS := 14; var wide := flank.y + .12; var cols := clampi(int(2 * wide * span / 2.9), 90, 240); var down := []; var way := func(j: int) -> float: return lerpf(-wide, wide, float(j) / cols)
	for j in cols + 1: var a: float = way.call(j); down.append(_steps(summit(heart + _to(a) * (edge(a) - shelf(1e9, a)) * .98), -36, clampi(int((lip + 36) / 3.4), 18, 56), 1.1, a))
	var at := func(i: int, j: int) -> Array:
		var a: float = way.call(j); var y: float = down[j][maxi(i - RINGS, 0)]
		var q: Vector2 = heart + _to(a) * (face(a, y) - (minf(CAP, face(a, y) - 10) * (1 - pow(float(i) / RINGS, .7)) if i <= RINGS else 0.0))
		var v := Vector3(q.x, summit(q) - (4 * smoothstep(wide - .14, wide - .02, absf(a)) + ([5.0, 1.6][i] + 2 * _noise(Vector3(q.x * .05, 6, q.y * .05)) if i < 2 else 0.0)) if i <= RINGS else y, q.y)   # 奥と両端の縁は、地面へもぐらせる。遠くの粗い地面からも浮かないよう深めに
		return [v, _damp(v), Vector2.ZERO, Vector2.ZERO]
	var parts := [[grid(cols, RINGS + down[0].size() - 1, at, false), Transform3D(), Falls.skin("cliff", {"heart": heart, "span": span, "R": Galaxy.EARTH_R})]]
	for k in rocks.size(): var q: Vector3 = rocks[k]; parts.append([_boulder(k, _damp(Vector3(q.x, 0, q.z))), Transform3D(Basis.from_scale(Vector3(1.08, .85, 1) * q.y), Vector3(q.x, -.35, q.z)), parts[0][2]])   # 崖から落ちて、滝つぼに転がる大岩
	for i in clampi(int(river.y / 4), 2, 14):   # 上の川の所々に顔を出す岩
		var z := lerpf(front() - 48, front() - 7, fposmod(i * .618 + .2, 1)); var r := _river(z); var q := Vector2(r.x + r.y * .8 * sin(i * 2.4), z); var big := 1.1 + 1.2 * fposmod(i * .37, 1)
		var a := atan2(q.x - heart.x, q.y - heart.y)
		if summit(q) < r.z and (q - heart).length() < face(a, lip) - 4: parts.append([_boulder(i + 20, Color(.5, 0, 0), -1.2), Transform3D(Basis.from_scale(Vector3(1.5, .8, 1.1) * big).rotated(Vector3.UP, i), Vector3(q.x, r.z - .1, q.y)), parts[0][2]])
	return Shape.merge(parts)

# 茂る木の立つ所: 段の上、滝つぼの岸、落ち口のあいだの岩と崖の上の縁
func grove() -> Array:
	var out := []
	for i in shrubs * 12:
		if out.size() >= shrubs: break
		var a := (fposmod(i * .618, 1) - .5) * 2 * lerpf(flank.x, flank.y, .4); var spot := i % 4; var q: Vector2; var y: float
		if spot == 0 and tiers(a)[i / 4 % (2 * steps.size())].y < 5: continue
		if spot == 0: var on: Vector2 = tiers(a)[i / 4 % (2 * steps.size())]; q = heart + _to(a) * (face(a, on.x - 1.5) - 2.5 - fposmod(i * 2.7, 1) * (on.y - 4)); y = on.x - 1.3
		elif spot == 1: var ray := Vector2.from_angle(i * 2.4); var e := 2 + 20 * fposmod(i * .37, 1); q = pool + ray * (shore(ray) + e); y = .13 * e - .2
		else: q = heart + _to(a) * (edge(a) * .985 - lip * .05 - shelf(1e9, a) - 4.5 - fposmod(i * 3.3, 1) * 26); y = summit(q) - .15
		if spot == 1 and absf(q.x) < girth.x * girth.y + 7: continue   # 岸の正面は空けて、滝の全体を見せる
		if spot == 1 and _noise(Vector3(q.x, 4, q.y) * .045) < .06: continue   # 岸では、所々に寄り集まる
		if spot == 1 and (q - heart).length() < edge(atan2(q.x - heart.x, q.y - heart.y)) + 4 or spot != 1 and aside(q) < 2.5 or spot > 1 and valley(q) < .9 and y < lip + .5: continue
		out.append(Transform3D(Basis(Vector3.UP, i * 2.4).scaled(Vector3.ONE * lerpf(.34, .95, fposmod(i * .77, 1) ** 1.5)), Vector3(q.x, y, q.y)))
	return out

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
	var m := Falls.skin("falls", {"drop": lip}); m.render_priority = -2; var parts := []; var ends: Vector2 = Vector2(chutes[0].x - chutes[0].y, chutes[-1].x + chutes[-1].y); const UP := 36
	var top := func(i: int, j: int) -> Array:   # 上の川。星の丸みに沿わせ、端の列は、縁の線に重ねる
		var a := lerpf(ends.x, ends.y, j / 46.0); var to := heart + _to(a) * (face(a, lip) + .1); var k := float(i) / UP; var z := lerpf(front() - stream.x, to.y, 1 - (1 - k) ** 1.7); var r := _river(z); var wide := spread(z - to.y)   # 川筋は滝つぼの高さで測る。高い崖の上では、星の丸みのぶん外へ広がる
		return [Vector3(lerpf(r.x + (j / 23.0 - 1) * _reach(z), to.x, smoothstep(to.y - 30, to.y, z)) * wide, r.z - z * z / (2 * Galaxy.EARTH_R), z * wide), Color(.8 * smoothstep(.11, .45, k), 0, 0), Vector2((j / 23.0 - 1) * r.y, z - to.y - .1), Vector2(0, r.y + 4)]
	parts.append([grid(46, UP, top, false), Transform3D(), m])
	for c in chutes:
		var way := _along(c.x - c.y, c.x + c.y)
		var wide: float = way[-1]; var cols := clampi(int(wide), 8, 120); var down := _steps(lip - .05, 0.0, clampi(int(lip / 2.3), 12, 56), 2.0, c.x)
		var lie := range(cols + 1).map(func(j: int): var s: float = wide * j / cols; var i := clampi(way.bsearch(s), 1, 64); return lerpf(c.x - c.y, c.x + c.y, (i - 1 + (s - way[i - 1]) / (way[i] - way[i - 1])) / 64.0))
		for inner in [1.0, 0.0]:
			var held: Array[float] = []; held.resize(cols + 1); held.fill(-INF)   # 列ごとの、ここまでに岩が水を押し出した長さ
			var at := func(i: int, j: int) -> Array:
				var a: float = lie[j]; var h: float = down[i]; var y := lip - h; var k := sqrt(y / lip); var t := sqrt(2 * y / 9.8); var s := wide * j / cols - wide / 2
				var from := heart + _to(a) * face(a, lip); var off := _off(a); var rock_: float = face(a, h); var beside := 1.8 / span
				rock_ = maxf(rock_, maxf(face(a - beside, h), face(a + beside, h)))   # 崖の網は水の網より粗く、細いくぼみをまたぐ。となりの岩の角が、水の前へ出ないように
				var wall := (heart + _to(a) * rock_ - from).dot(off)
				wall = maxf(wall, held[j]); held[j] = wall   # 押し出された水は、岩のくぼみへ戻らず、そのまま落ちる。網は上の段から順に尋ねる
				var thick := clampf((lip - summit(from)) / .6, 0, 1)   # 川底の岩が水より高い所では、途切れる
				var fat := _noise(Vector3((s + c.x * 90) * .13, inner * 7, y * .012)) * 2.6 * k + thick * .8 * k   # 筋ごとに、手前へふくらむ
				var out := maxf(3 * t + fat - inner * 2 * k, wall + .15 + .9 * smoothstep(0, .2, k) - .1 * inner)   # 縁の岩で折れて、張り出した棚を伝い、下では壁から離れる
				for q in tiers(a): if h < q.x and q.y > 1: t += q.y / 7; out = maxf(out, (heart + _to(a) * face(a, q.x - 1.5) - from).dot(off) + 2.6 * sqrt(2 * (q.x - h) / 9.8) + fat * .6 - inner)   # 段の縁から、もう一度
				var at2 := from + off * out + Vector2(off.y, -off.x) * s * k * -.1   # 落ちるにつれて細る
				return [Vector3(at2.x, h, at2.y), Color(thick, inner, 0), Vector2(s, y), Vector2(t, wide / 2)]
			parts.append([grid(cols, down.size() - 1, at, false), Transform3D(), m])
	return Shape.merge(parts)

# 水の落ちる所を、滝つぼの泡に伝える: 幅の半分、真ん中の z、両端が手前へ曲がる強さ
func _spout() -> Vector3:
	var a: float = chutes[-1].x + chutes[-1].y; var end := heart + _to(a) * edge(a); return Vector3(minf(end.x, girth.x * girth.y) - 4 if end.x > 8 else 3.0, front() + 7, maxf(end.y - front(), 0) / end.x ** 2 if end.x > 30 else 0.0)

# 滝つぼの水面。星の丸みに沿わせた円盤で、岸の線は地面との境目に任せる
func basin() -> ArrayMesh:
	var at := func(i: int, j: int) -> Array:
		var a := TAU * j / 60; var q := pool + Vector2(cos(a), -sin(a)) * (shore(Vector2(cos(a), -sin(a))) + 4) * i / 6; return [Vector3(q.x, -q.length_squared() / (2 * Galaxy.EARTH_R), q.y), Color.WHITE, Vector2.ZERO, Vector2.ZERO]
	var parts := [[grid(60, 6, at, true), Transform3D(), Falls.water(Vector3(.035, .15, .14), 1.0, _spout())]]
	return Shape.merge(parts)

# 滝の大きさ 0〜1。水の幅と高さから決める。音 (sound.gd) が読む
func might() -> float: return clampf((sqrt(chutes.reduce(func(a: float, c: Vector2) -> float: return a + 2 * c.y * edge(c.x), 0.0) * lip) - 28) / 44, 0, 1)

# 滝の幅いっぱいに立つ霧の、根もとの五か所
func veil() -> Array:
	var ends := Vector2(chutes[0].x - chutes[0].y, chutes[-1].x + chutes[-1].y) * .85
	return [0.0, .25, .5, .75, 1.0].map(func(k: float) -> Vector3: var a := lerpf(ends.x, ends.y, k); var q := heart + _to(a) * edge(a) + _off(a) * (11 + 5 * sin(k * 9)); return Vector3(q.x, 4, q.y))

# 滝の足もとから立つ水煙。いつもこちらを向く板。UV2 が板の中心からのずれ
func spray() -> ArrayMesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var boards := []   # [場所, 幅と高さの半分]
	var ends := Vector2(chutes[0].x - chutes[0].y, chutes[-1].x + chutes[-1].y); var span: float = _along(ends.x, ends.y)[-1]
	var tall := clampi(roundi(span / 9.5), 3, 8); var low := clampi(roundi(span / 12), 2, 6); var big := clampf(span / tall / 9.5, .8, 1.5) * clampf(sqrt(steps[-1].x / 60), .55, 1.1)
	for i in tall + low:   # 高く立つものと、水面を這うもの
		var flat_ := i >= tall; var a := lerpf(ends.x, ends.y, (i - tall + .5) / low if flat_ else (i + .5) / tall)
		var q := heart + _to(a) * edge(a) + _off(a) * ((15.0 if flat_ else 9.0) + 2.5 * sin(i * 1.9)); var r := (11.0 + 3 * sin(i * 2.3)) * big
		boards.append([Vector3(q.x, r * (.12 if flat_ else .5), q.y), Vector2(r, r * (.35 if flat_ else .8))])
	for i in boards.size():
		for q in [[-1, -1], [1, 1], [1, -1], [-1, -1], [-1, 1], [1, 1]]:
			st.set_uv(Vector2(q[0], q[1])); st.set_uv2(Vector2(q[0], q[1]) * boards[i][1]); st.set_color(Color(fposmod(i / 9.0, 1), 0, 0)); st.set_normal(Vector3.UP); st.add_vertex(boards[i][0])
	var m := Falls.skin("spray"); st.set_material(m); return st.commit()
