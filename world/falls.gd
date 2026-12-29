class_name Falls
# 地球の滝。水の刻んだ崖、落ちる水、滝つぼ、水煙。形はどの滝も同じで、滝つぼだけは、その場所の地面を掘り、岸を地面になじませて作る。
# 座標は、滝つぼの水面を高さ 0、崖の奥から滝つぼへ向かう向きを +z とする、滝の節 (Wonders.build が置く) のもの
const POOL := Vector2(0, 58)      # 滝つぼの中心 (x, z)
const HEART := Vector2(0, -42)    # 崖の中心
const LIP := 60.2                 # 落ち口の水面の高さ
const DEEP := 5.5                 # 滝つぼのいちばん深い所
const HALF := 23.0                # 落ち口の幅の半分
const ROCKS := [Vector3(-27, 6.5, 40), Vector3(30, 5.0, 45), Vector3(-34, 3.4, 52), Vector3(21, 3.0, 36), Vector3(36, 2.6, 62), Vector3(-13, 2.8, 33)]   # 滝つぼの大岩: x, 半径, z

# 滝つぼの岸までの距離。v は中心からの (x, z)
static func shore(v: Vector2) -> float:
	var a := v.angle(); return 34 + 3.4 * sin(a * 2 + .7) + 2.2 * sin(a * 5 + 2) + 1.1 * sin(a * 11) + 8 * smoothstep(-.35, -.75, sin(a))   # 崖の側は、落ちる水の下まで広げる

# 崖の外まわり: 向き a (0 が正面) での、中心からの距離。正面は水に削られて奥へ引っこみ、両脇が前へ張り出す
const RIM := [64, 65, 71, 84, 95, 102, 104, 101, 95, 87, 81, 78, 78]   # 15度ごと
static func edge(a: float) -> float:
	var u := absf(wrapf(a, -PI, PI)) / PI * 12; var i := mini(int(u), 11); var k := smoothstep(0, 1, u - i)
	return lerpf(RIM[i], RIM[i + 1], k) + (2.6 * sin(a * 7 + 1) + 1.8 * sin(a * 17 + a * a)) * smoothstep(.3, .7, absf(a))

static var _n: FastNoiseLite
static func _noise(p: Vector3) -> float:
	if not _n: _n = FastNoiseLite.new(); _n.seed = 11; _n.frequency = 1; _n.fractal_octaves = 3
	return _n.get_noise_3dv(p)

# 上の川の、真ん中の x と幅の半分
static func _river(z: float) -> Vector2: return Vector2(9 * sin((z - 22) * .045) * smoothstep(20, -10, z), lerpf(4, HALF, smoothstep(-45, 12, z)))

# 崖の上の面の高さ
static func crown(at: Vector2) -> float:
	var v := at - HEART; var u := v.length() / edge(atan2(v.x, v.y))
	var h := 65 + 9 * _noise(Vector3(at.x, 0, at.y) * .021) + 15 * smoothstep(-10, -85, at.y) - 15 * smoothstep(48, 88, absf(at.x)) * smoothstep(-70, -30, at.y)
	h = lerpf(h, snappedf(h, 6), .65) - 3.5 * smoothstep(.9, 1, u) ** 2   # 固い層ごとの段
	var r := _river(at.y); var bed := LIP - .5 + 3.2 * maxf(_noise(Vector3(at.x * .16, 5, at.y * .05)), -.08)   # 川底の岩は、所々で水の上へ出る
	return lerpf(bed, h, smoothstep(r.y - 2, r.y + 3, absf(at.x - r.x))) if at.y > -58 else h

static func _skin(n: String, more := {}) -> ShaderMaterial: return Shape.shader(n, {"tex": Planet.detail_tex}.merged(more))   # 模様は、地面と同じ画像から読む
static func _grid(cols: int, rows: int, at: Callable, wrap: bool) -> ArrayMesh:   # at(i, j) -> [位置, 色, UV, UV2]
	var v := PackedVector3Array(); var c := PackedColorArray(); var uv := PackedVector2Array(); var uv2 := PackedVector2Array(); var ix := PackedInt32Array()
	var wide := cols if wrap else cols + 1
	for i in rows + 1:
		for j in wide:
			var q: Array = at.call(i, j); v.append(q[0]); c.append(q[1]); uv.append(q[2]); uv2.append(q[3])
			if i < rows and j < cols: var k := i * wide + j; var w := i * wide + (j + 1) % wide; ix.append_array([k, w, k + wide, w, w + wide, k + wide])
	var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_COLOR] = c; a[Mesh.ARRAY_TEX_UV] = uv; a[Mesh.ARRAY_TEX_UV2] = uv2; a[Mesh.ARRAY_INDEX] = ix
	var st := SurfaceTool.new(); st.create_from_arrays(a); st.generate_normals(); return st.commit()

# 向き a、高さ y での、崖の中心から壁までの距離
static func face(a: float, y: float) -> float:
	var s := wrapf(a, -PI, PI) * 85
	var ledge := _noise(Vector3(3, y * .085, a * .5)) * 3.4 + _noise(Vector3(9, y * .27, a)) * 1.3   # 固い層は張り出し、柔らかい層は引っこむ
	var cleft := pow(1 - minf(absf(_noise(Vector3(s * .045, y * .006, 2))) * 4, 1), 2) * 3.6 + absf(_noise(Vector3(s * .16, y * .03, 7))) * 2
	return edge(a) * .985 - .05 * maxf(y, 0) - maxf(cleft + 1.6 - ledge, 0) * smoothstep(PI, 2.9, absf(wrapf(a, -PI, PI)))   # 真裏の継ぎ目では彫らない
# 岩の濡れ方。r: 落ちる水の近さ (0.5 が濡れる境)、g: しぶきで苔の付く所。cliff.gdshader が読む
static func _damp(v: Vector3) -> Color:
	return Color(clampf(.5 + (30 - absf(v.x)) / 40, 0, 1) * smoothstep(-20, 8, v.z), smoothstep(50, 24, absf(v.x)) * smoothstep(0, 20, v.z), 0)

# 崖: 上の面を中心から縁へ、縁から壁を下へたどる網。壁には、水平の層の出入りと、縦の割れ目を彫る
static func cliff() -> ArrayMesh:
	const COLS := 192; const CAP := 16; const WALL := 28
	var at := func(i: int, j: int) -> Array:
		var a := TAU * j / COLS; var d := Vector2(sin(a), cos(a)); var top := crown(HEART + d * edge(a) * .98); var y := top if i <= CAP else lerpf(top, -36, pow(float(i - CAP) / WALL, 1.1))
		var q: Vector2 = HEART + d * face(a, y) * (pow(float(i) / CAP, .7) if i <= CAP else 1.0)
		var v := Vector3(q.x, crown(q) if i <= CAP else y, q.y); return [v, _damp(v), Vector2.ZERO, Vector2.ZERO]
	var parts := [[_grid(COLS, CAP + WALL, at, true), Transform3D(), _skin("cliff", {"heart": HEART})]]
	for k in ROCKS.size():   # 崖から落ちて、滝つぼに転がる大岩
		var q: Vector3 = ROCKS[k]; var st := SurfaceTool.new(); st.create_from(Shape.ball(1, 2, 18), 0); var m := st.commit().surface_get_arrays(0); var v: PackedVector3Array = m[Mesh.ARRAY_VERTEX]
		for i in v.size():   # 平らな割れ口で削いだ塊
			var p := v[i]; var far := 1.0
			for f in 9: var cut := Vector3(sin(f * 2.4 + k), cos(f * 1.7 + k * 2) * .8, sin(f * 1.1 + k * 3)).normalized(); far = minf(far, (.72 + .16 * sin(f * 5 + k)) / maxf(p.dot(cut), .01))
			v[i] = p * far
		var c := PackedColorArray(); c.resize(v.size()); c.fill(_damp(q * Vector3(1, 0, 1))); m[Mesh.ARRAY_COLOR] = c
		m[Mesh.ARRAY_VERTEX] = v; st.clear(); st.create_from_arrays(m); st.generate_normals()
		parts.append([st.commit(), Transform3D(Basis.from_scale(Vector3(1.08, .85, 1) * q.y), Vector3(q.x, q.y * .1 - 1, q.z)), parts[0][2]])
	return Shape.merge(parts)

# 落ちる水: 上の川から落ち口を越え、弧を描いて滝つぼへ。UV は幅の位置と落ちた高さ (m)、UV2 は落ちるのにかかった秒と幅の半分。色の r は水の厚さ
static func sheet() -> ArrayMesh:
	const COLS := 46; const UP := 12; const DOWN := 26
	var at := func(i: int, j: int, inner: float) -> Array:
		var u := float(j) / COLS * 2 - 1
		if i < UP:   # 上の川
			var z := lerpf(-52, HEART.y + cos(u * HALF / 60.0) * face(u * HALF / 60.0, LIP) - .8, float(i) / (UP - 1)); var r := _river(z)
			return [Vector3(r.x + u * r.y * 1.1, LIP - inner * .3, z), Color(.8, 0, 0), Vector2(u * r.y, z - 22), Vector2(0, HALF)]
		var a := u * HALF / 60.0; var d := Vector2(sin(a), cos(a)); var k := float(i - UP) / DOWN; var y := .35 + LIP * k * k; var t := sqrt(2 * y / 9.8) - .27; var x := u * HALF * (1 - .1 * k)
		var thick := clampf((LIP - crown(HEART + d * face(a, LIP))) / .6, 0, 1)   # 川底の岩が水より高い所では、途切れる
		var fat := _noise(Vector3(x * .13, inner * 7, y * .012)) * 2.6 * k + thick * .8 * k   # 筋ごとに、手前へふくらむ
		var out := maxf(face(a, LIP) + 3 * t + fat - inner * 2 * k, face(a, LIP - y) + .15 + .9 * smoothstep(0, .2, k) - .1 * inner)   # 縁の岩で折れて、張り出した棚を伝い、下では壁から離れる
		return [Vector3(x, LIP - y, HEART.y + d.y * out), Color(thick, inner, 0), Vector2(x, y), Vector2(t, HALF)]
	var m := _skin("falls"); m.render_priority = -2
	return Shape.merge([[_grid(COLS, UP + DOWN, at.bind(1.0), false), Transform3D(), m], [_grid(COLS, UP + DOWN, at.bind(0.0), false), Transform3D(), m]])

# 滝つぼの水面。星の丸みに沿わせた円盤で、岸の線は地面との境目に任せる
static func pool() -> ArrayMesh:
	var at := func(i: int, j: int) -> Array:
		var a := TAU * j / 60; var q := POOL + Vector2(cos(a), -sin(a)) * (shore(Vector2(cos(a), -sin(a))) + 4) * i / 6; return [Vector3(q.x, -q.length_squared() / 8000, q.y), Color.WHITE, Vector2.ZERO, Vector2.ZERO]
	return Shape.merge([[_grid(60, 6, at, true), Transform3D(), water()]])
static func disc(r: float) -> ArrayMesh:
	return _grid(40, 3, func(i: int, j: int) -> Array: return [Vector3(cos(TAU * j / 40), 0, -sin(TAU * j / 40)) * r * i / 3, Color.WHITE, Vector2.ZERO, Vector2.ZERO], true)
static func water(col := Vector3(.035, .15, .14), churn := 1.0) -> ShaderMaterial:   # churn: 落ちる水の泡と波の輪
	var m := _skin("pool", {"col": col, "falls": churn, "spout": Vector2(HALF - 4, 29)}); m.render_priority = -2; return m

# 滝の足もとから立つ水煙。いつもこちらを向く板。UV2 が板の中心からのずれ
static func spray() -> ArrayMesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 9:   # 高く立つものが五つ、水面を這うものが四つ
		var low := i >= 5; var x := (i - 2) * 9.5 if not low else (i - 6.5) * 11.0; var big := 11.0 + 3 * sin(i * 2.3)
		for q in [[-1, -1], [1, 1], [1, -1], [-1, -1], [-1, 1], [1, 1]]:
			st.set_uv(Vector2(q[0], q[1])); st.set_uv2(Vector2(q[0] * big, q[1] * big * (.35 if low else .8))); st.set_color(Color(i / 9.0, 0, 0)); st.set_normal(Vector3.UP); st.add_vertex(Vector3(x, big * (.12 if low else .5), (37.0 if low else 31.0) + 2.5 * sin(i * 1.9)))
	var m := _skin("spray"); st.set_material(m); return st.commit()

# --- 置く ---
# 場所が決まった滝に、水と崖を付ける。高さの元を滝つぼの水面に置き直すので、どの滝も同じ形を使える
static var _made := []
static func dress(p: Planet, n: MeshInstance3D) -> void:
	if _made.is_empty(): _made = [sheet(), pool(), spray()]
	var dir := n.position.normalized(); var lows := []
	for i in 60: var q := POOL + Vector2.from_angle(i * 2.4) * 38 * sqrt(i / 60.0); lows.append(p._plain_height((n.transform * Vector3(q.x, 0, q.y)).normalized()))
	lows.sort(); var level := maxf(lows[20], p.sea + 2)   # 低い側は土手に、高い側は切り通しになる。海辺では海面より高く盛り、海の水を滝つぼに重ねない
	for i in n.mesh.get_surface_count():   # 崖の上と棚は、まわりの地面と同じ雪・土・草で覆う
		var m: ShaderMaterial = n.mesh.surface_get_material(i).duplicate(); m.set_shader_parameter("at", dir * (p.R + level))
		m.set_shader_parameter("arid", maxf(smoothstep(-.2, -.5, p.moisture(dir, p.lowness(level))), smoothstep(p.sea + 7, p.sea + 3, level))); n.set_surface_override_material(i, m)
	n.position = dir * (p.R + level); p.pools.append([n, (n.transform * Vector3(POOL.x, 0, POOL.y)).normalized(), level, n.basis.inverse()])
	for i in _made.size():
		var c := MeshInstance3D.new(); c.mesh = _made[i]; c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; c.sorting_offset = [20, 0, 40][i]; n.add_child(c)
		if i == 2: c.extra_cull_margin = 12; c.visibility_range_end = 900

# dir が滝つぼのまわりなら [岸から外へ何 m か, 水面の高さ]。ほかは []
const BANK := 35.0
static func pool_at(p: Planet, dir: Vector3) -> Array:
	for q in p.pools:
		if dir.dot(q[1]) < .9998: continue   # 80m より遠い
		var l: Vector3 = q[3] * dir; l *= (p.R + q[2]) / l.y; var v := Vector2(l.x, l.z) - POOL; return [v.length() - shore(v), q[2]]
	return []

# 滝つぼを掘る深さ。岸はなだらかな浜にして、土手や切り通しから元の地面へつなぐ
static func dug(p: Planet, dir: Vector3, gully := 0.0) -> float:   # gully: そこで水がもう削っている深さ
	var q := pool_at(p, dir)
	if q.is_empty() or q[0] > BANK: return 0.0
	var e: float = q[0]; var h := p._plain_height(dir) - gully
	return (h - q[1] - (.1 * e - DEEP * smoothstep(0, -20, e) if e < 0 else .13 * e)) * (1 - smoothstep(8, BANK, e))

# 崖と大岩から押し戻す。l は滝の節の座標
static func push_out(l: Vector3, margin: float) -> Vector3:
	var v := Vector2(l.x, l.z) - HEART; var far := v.length()
	if far < 115 and l.y > -40:
		var r := edge(atan2(v.x, v.y)) - .8 + margin
		if far < r and l.y < crown(v + HEART): v = HEART + (v / maxf(far, .01) if far > .01 else Vector2(0, 1)) * r; return Vector3(v.x, l.y, v.y)
	for q in ROCKS:
		var b := Vector2(l.x - q.x, l.z - q.z); var r: float = q.y * .85 + margin
		if b.length() < r and l.y < q.y * .8: b = b.normalized() * r if b.length() > .01 else Vector2(0, r); return Vector3(q.x + b.x, l.y, q.z + b.y)
	return l
