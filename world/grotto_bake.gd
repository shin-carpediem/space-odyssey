extends SceneTree
# 氷河と、その奥の水晶の別世界 (grotto.gd) の形を作り置く道具。icefield.gd か、ここの形を変えたら動かす: godot --headless --path . -s world/grotto_bake.gd
# 氷の塊と下の氷を一つにつなぎ、通路と大空洞をくり抜いて、内と外の境が一枚に閉じた形にする。歩く面も壁の当たりも、この形がそのまま受け持つ (footing.gd)
# 中の明かりは頂点に焼く。面の番号: 0 氷の塊 / 1 下の氷と土砂 / 2 中の壁と床 / 3 大きな柱
const HEART := Vector3(-15, -16, 0); const HALF := 35.0; const WIDE := 25.0; const TALL := 34.0   # 大空洞の床の真ん中、奥行きと幅の半分、高さ
# 大きな柱: [x, z, 高さ, 太さ, 石の色]。石の色は grotto.gdshaderinc の stones の番号
const PILLARS := [[-19, -21.5, 32, 2.6, 1.0], [19.5, -20, 36, 3.0, 1.9], [-23, -8, 37, 3.4, 2.0], [23, 0, 35, 3.3, 1.1], [-20.5, 16, 37, 3.1, 1.3], [19.5, 18.5, 39, 3.7, 2.1], [6, 30.5, 38, 3.5, 3.0], [-8, 31, 28, 2.3, 2.6], [-12.5, -28.5, 24, 1.7, 1.4], [13, -28.5, 22, 1.8, .6], [24, 10, 20, 1.6, .8], [-24, 6.5, 19, 1.6, 4.0]]
var curve := Curve3D.new(); var long := 0.0; var gate := 0.0; var noise := FastNoiseLite.new(); var rng := RandomNumberGenerator.new(); var glows: Array[Array] = []   # 通路の群れが、まわりの壁に落とす光 [所, 大きさ, 色, 道の s]
var lamps: Array[Array] = []   # [所, 強さ, 色, 大空洞のものか]
var ice_noise := Icefield._noise(); var peep_a: Vector3; var peep_b: Vector3; var peep_s := 0.0   # 途中の壁の窓

func _init() -> void: _go()
func _go() -> void:
	await process_frame
	Grotto._mesh = _stub(); var p := Planet.new(); p.setup(Galaxy.earth(), 1); p.pits.clear(); var n: Node3D = p.wonders.filter(func(q): return q.get_meta("name") == Grotto.WHERE)[0]; var ground := func(a: float, far := 128.0) -> Array: return Wonders._ground(p, n.transform, a, far)
	var land := func(x: float, z: float) -> float: var q := Vector2(x, z); return ground.call(q.angle(), q.length())[1]
	noise.seed = 11; noise.frequency = .09; noise.fractal_octaves = 3; rng.seed = 5; _way(land)
	# くり抜く
	var skins: Array[Material] = [StandardMaterial3D.new(), StandardMaterial3D.new(), StandardMaterial3D.new(), StandardMaterial3D.new()]; var ice := Icefield.solids(ground); var all := CSGCombiner3D.new(); root.add_child(all)
	for i in 2: _solid(all, ice[i], skins[i], CSGShape3D.OPERATION_UNION)
	_solid(all, _tube(), skins[2], CSGShape3D.OPERATION_SUBTRACTION); _solid(all, _pipe(), skins[2], CSGShape3D.OPERATION_SUBTRACTION)
	for m in _pillars(): _solid(all, m, skins[3], CSGShape3D.OPERATION_UNION)
	await process_frame; await process_frame
	var got: ArrayMesh = all.bake_static_mesh(); var out := ArrayMesh.new(); _lights(); var tri := got.generate_triangle_mesh(); var gems := _gems(tri); print("くり抜き ", range(got.get_surface_count()).map(func(i): return got.surface_get_array_len(i) / 3))
	for want in 4:
		for i in got.get_surface_count(): if got.surface_get_material(i) == skins[want]: _add(out, _dye(got.surface_get_arrays(i), want))
	if out.get_surface_count() != 4: print("NG 面がそろわない"); quit(1); return
	out.set_meta("path", _path()); out.set_meta("gems", gems); out.set_meta("spots", {"gate": gate, "long": long, "heart": HEART, "peep": [peep_s, peep_a, peep_b], "pillars": PILLARS.map(func(q): var h: float = q[2]; return [_foot(q), _foot(q) + Vector3.UP * h, h, float(q[3]), _s(_foot(q))]), "posts": PackedVector4Array(PILLARS.map(func(q): var o := _foot(q); return Vector4(o.x, o.z, q[3], q[4])))})
	print("道のり %.0f m、大空洞の口まで %.0f m、三角 %s" % [long, gate, range(4).map(func(i): return out.surface_get_array_index_len(i) / 3)])
	print("保存 ", ResourceSaver.save(out, Grotto.FILE, ResourceSaver.FLAG_COMPRESS), " ", FileAccess.get_file_as_bytes(Grotto.FILE).size()); p.rocks.drop(); p.free(); quit()

# まだ作り置きがなくても、星を作れるように
func _stub() -> ArrayMesh:
	var m := Shape.merge([[BoxMesh.new(), Transform3D(), StandardMaterial3D.new()]]); m.set_meta("path", [Vector4(0, 0, 0, 1), Vector4(1, 0, 0, 1)]); m.set_meta("gems", []); m.set_meta("spots", {}); return m

# --- 道 ---
func _way(land: Callable) -> void:
	var z := Icefield.DOOR + .5; var pts := [Vector3(56, 0, z - 1), Vector3(49, 0, z), Vector3(39, 0, z + 4), Vector3(29, -1.2, z + 13), Vector3(24, -2.8, 14), Vector3(18, -4.4, 31), Vector3(3, -6, 44), Vector3(-15, -7.4, 47.5), Vector3(-33, -8.6, 40), Vector3(-45.5, -9.6, 24), Vector3(-49.5, -10.6, 4), Vector3(-48, -11.6, -17), Vector3(-40, -13, -34), Vector3(-28, -14.4, -45.5), Vector3(-17, -15.7, -44.5), Vector3(-15, -16, -35), Vector3(-15, -16, 35)]
	for i in 3: pts[i].y = land.call(pts[i].x, pts[i].z) + .55   # 入口では、外の地面と同じ高さ
	curve.bake_interval = .4
	for i in pts.size(): var tan: Vector3 = Vector3(0, 0, 4) if i >= pts.size() - 2 else (pts[i + 1] - pts[maxi(i - 1, 0)]) / 6; curve.add_point(pts[i], -tan, tan)
	long = curve.get_baked_length(); gate = long - 2 * HALF; peep_s = curve.get_closest_offset(Vector3(-49.5, -10.6, 2))
	peep_a = _on(peep_s) + Vector3(0, 2.7, 0); peep_b = Vector3(-36, HEART.y + 7.5, 0)
func _on(s: float) -> Vector3: return curve.sample_baked(clampf(s, 0, long), true)
func _dir(s: float) -> Vector3: return (_on(s + 1) - _on(s - 1)).normalized()
func _size(s: float) -> Vector2:   # 半分の幅と、高さ。入口は背の高い割れ目、途中に広い所が二つ、大空洞の手前でいったん狭まる
	var q := s / gate; var w := 2.7 + .6 * noise.get_noise_2d(s * 1.3, 5) + 3.0 * exp(-pow((s - 66) / 8.0, 2)) + 2.2 * exp(-pow((q - .82) / .06, 2)); var h := lerpf(13.0, 5.8, smoothstep(9, 40, s)) + 5 * exp(-pow((s - 66) / 8.0, 2)) + 2.6 * exp(-pow((q - .82) / .07, 2))
	w = lerpf(w, 2.1, smoothstep(gate - 15, gate - 5, s)); h = lerpf(h, 4.6, smoothstep(gate - 15, gate - 5, s))
	var c := sqrt(maxf(1 - pow((s - gate - HALF) / HALF, 2), 0)); var near := s < gate + 4; return Vector2(maxf(w if near else 0.0, WIDE * pow(c, .8)), maxf(h if near else 0.0, TALL * pow(c, .6)))
func _turn(s: float) -> float: return smoothstep(.34, .80, s / gate)   # 氷から水晶へ変わった度合い
func _skin(s: float, a: float) -> Vector3:   # 道の s、まわりの向き a の壁
	var o := _on(s); var d := _dir(s); var side := Vector3(-d.z, 0, d.x).normalized(); var z := _size(s); var big := smoothstep(gate + 1, gate + 12, s); var y := z.y * .5 + signf(sin(a)) * pow(absf(sin(a)), .7) * z.y * .5
	var x := signf(cos(a)) * pow(absf(cos(a)), .8) * z.x * (1 - lerpf(.60, .30, big) * pow(y / maxf(z.y, .1), 1.6)); var p := o + side * x + Vector3.UP * y
	var melt := noise.get_noise_3dv(p * 2.2) * .9 + .22 * absf(noise.get_noise_3dv(p * 7.0)); var cut := (Gem._tri(p.dot(Gem.AX[0]) / 5.0) + Gem._tri(p.dot(Gem.AX[3]) / 7.3) + Gem._tri(p.dot(Gem.AX[5]) / 3.9) - 1.5) * lerpf(.55, 2.4, big)
	var r := lerpf(melt, cut, _turn(s)); p += side * cos(a) * r + Vector3.UP * sin(a) * r
	var low := o.y + noise.get_noise_2d(p.x * 4, p.z * 4) * .22 - .5 * big; if sin(a) < -.2 or p.y < low: p.y = maxf(low, o.y + (p.y - o.y) * .25)
	return p
const ROUND := 44
func _tube() -> ArrayMesh:
	var at: Array[float] = []; var s := 0.0
	while s < long: at.append(s); s += 1.1 if s < gate + 6 else 1.7
	at.append(long); var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in at.size(): for j in ROUND: st.set_uv(Vector2(at[i], _turn(at[i]))); st.add_vertex(_skin(at[i], TAU * j / ROUND))
	for e in [0, at.size() - 1]:
		var mid := Vector3.ZERO; for j in ROUND: mid += _skin(at[e], TAU * j / ROUND) / ROUND
		st.set_uv(Vector2(at[e], _turn(at[e]))); st.add_vertex(mid)
	var last := at.size() * ROUND
	for i in at.size() - 1: for j in ROUND:
		var a := i * ROUND + j; var b := i * ROUND + (j + 1) % ROUND
		for v in [a, b, a + ROUND, b, b + ROUND, a + ROUND]: st.add_index(v)
	for j in ROUND:
		var k := (j + 1) % ROUND; var e := (at.size() - 1) * ROUND
		for v in [k, j, last, e + j, e + k, last + 1]: st.add_index(v)
	return _outward(st)
func _pipe() -> ArrayMesh:   # 窓。大空洞へ向かって、らっぱのように開く
	const A := 26; const N := 11; var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var d := (peep_b - peep_a).normalized(); var x := d.cross(Vector3.UP).normalized(); var y := x.cross(d)
	for i in N + 1: for j in A:
		var q := TAU * j / A; var o := peep_a.lerp(peep_b, i / float(N)); var way := x * cos(q) + y * sin(q) * 1.35; st.set_uv(Vector2(peep_s, .8)); st.add_vertex(o + way * (2.1 + 3.2 * pow(i / float(N), 1.4) + .5 * noise.get_noise_3dv(o * 5 + way * 9)))
	st.add_vertex(peep_a); st.add_vertex(peep_b)
	for i in N: for j in A:
		var a := i * A + j; var b := i * A + (j + 1) % A
		for v in [a, b, a + A, b, b + A, a + A]: st.add_index(v)
	for j in A: var k := (j + 1) % A; for v in [k, j, (N + 1) * A, N * A + j, N * A + k, (N + 1) * A + 1]: st.add_index(v)
	return _outward(st)
# 表が外を向くようにそろえる (体積が負なら裏返す)
func _outward(st: SurfaceTool) -> ArrayMesh:
	var m := st.commit(); var a := m.surface_get_arrays(0); var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]; var size := 0.0
	for i in range(0, ix.size(), 3): size += v[ix[i]].dot(v[ix[i + 2]].cross(v[ix[i + 1]]))
	if size < 0: ix.reverse(); a[Mesh.ARRAY_INDEX] = ix; m = ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	st = SurfaceTool.new(); st.create_from(m, 0); st.generate_normals(); return st.commit()
func _solid(to: Node, m: Mesh, skin: Material, how: CSGShape3D.Operation) -> void: var c := CSGMesh3D.new(); c.mesh = m; c.material = skin; c.operation = how; to.add_child(c)

# --- 明かり ---
func _lights() -> void:
	for i in 7: var s := gate * (.42 + i * .092); lamps.append([_on(s) + Vector3.UP * .9 + _dir(s).cross(Vector3.UP) * (1.7 if i % 2 else -1.7), .8 + .16 * i, [Color(.10, .45, .75), Color(.05, .65, .75)][i % 2], false])
	lamps.append([peep_a + (peep_b - peep_a) * .45, 1.3, Color(.15, .55, .8), false])
	for q: Array in PILLARS: if q[3] > 1.75: lamps.append([_foot(q) + Vector3(-q[0], 0, -q[1]).normalized() * (q[3] + 1.0) + Vector3.UP * 2.6, 2.6, [Color(.05, .45, .6), Color(.05, .75, .85), Color(.12, .25, 1.0), Color(.55, .18, 1.0), Color(1.0, .22, .55)][clampi(roundi(q[4]), 0, 4)], true])
	for q in [[Vector3(0, 27, 0), 1.9, Color(.18, .42, .75)], [Vector3(0, 20, 22), 1.6, Color(.35, .3, .9)], [Vector3(0, 16, -20), 1.4, Color(.1, .5, .7)]]: lamps.append([HEART + q[0], q[1], q[2], true])
func _lit(p: Vector3, n: Vector3, s: float) -> Color:
	var e := Color(.004, .009, .017) * (.7 + .3 * n.y); var hall := smoothstep(gate - 7, gate + 1, s)
	for q in lamps:
		var l: Vector3 = q[0] - p; var d := l.length_squared(); var k: float = (hall if q[3] else 1 - hall) * q[1] * (maxf(n.dot(l / sqrt(d + .01)), 0) * .75 + .25) * 10 / (d + 14); e += (q[2] as Color) * k
	for q in glows: if absf(q[3] - s) < 5: var h: float = q[1]; e += (q[2] as Color) * (.24 * h * h / (p.distance_squared_to(q[0]) + .22 * h * h))
	return e
static func _store(c: Color) -> Color: return Color(sqrt(minf(c.r / 2, 1)), sqrt(minf(c.g / 2, 1)), sqrt(minf(c.b / 2, 1)), 1)   # 暗い所も段にならないよう、平方根で持つ。grotto.gdshader が戻す

# くり抜いた後の面に、頂点の色を戻す。塊は一面ずつ平ら
func _dye(a: Array, what: int) -> Array:
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]; var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]; var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(v.size())); var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(0, ix.size(), 3):
		var flat := (v[ix[i + 2]] - v[ix[i]]).cross(v[ix[i + 1]] - v[ix[i]]).normalized(); if flat == Vector3.ZERO: continue
		for k in 3:
			var j := ix[i + k]; var p := v[j]; var u := uv[j]
			match what:
				0: st.set_color(Color(u.x, u.y, 0)); st.set_normal(flat)
				1: st.set_color(Icefield.tint(p, u, ice_noise)); st.set_normal(n[j])
				2: st.set_uv(u); var up := n[j] if u.y < .5 else flat; st.set_normal(up); st.set_color(_store(_lit(p, up, u.x)))
				3:
					var best := 0; for b in PILLARS.size(): if absf(p.x - _foot(PILLARS[b]).x) / PILLARS[b][3] + absf(p.z - _foot(PILLARS[b]).z) / PILLARS[b][3] < absf(p.x - _foot(PILLARS[best]).x) / PILLARS[best][3] + absf(p.z - _foot(PILLARS[best]).z) / PILLARS[best][3]: best = b
					st.set_normal(flat); st.set_color(Color(fposmod(flat.x * 7.31 + flat.z * 3.17 + best * .618, 1), u.x, u.y)); st.set_uv(Vector2(_s(_foot(PILLARS[best])), PILLARS[best][4])); st.set_uv2(Vector2(.55, fposmod(best * .377, 1)))
			st.add_vertex(p)
	if what == 2: _floor(st)
	st.index(); return st.commit_to_arrays()
func _add(m: ArrayMesh, a: Array) -> void:   # 高い所ほど外へ開く (Wonders._upright と同じ)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; for i in v.size(): v[i] = _tall(v[i])
	a[Mesh.ARRAY_VERTEX] = v; m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
static func _tall(p: Vector3) -> Vector3: var k := 1 + p.y / Galaxy.EARTH_R; return Vector3(p.x * k, p.y, p.z * k)

# --- 大空洞の中 ---
func _foot(q: Array) -> Vector3: return HEART + Vector3(q[0], -1.0, q[1])
func _s(p: Vector3) -> float: return gate + HALF + p.z - HEART.z
# 水晶の切り株を敷きつめた床。一枚ずつ高さが違い、すき間は深い割れ目になる。隣との段は、またげる高さ
func _floor(st: SurfaceTool) -> void:
	var seeds: Array[Vector2] = []; var r := RandomNumberGenerator.new(); r.seed = 8
	for i in range(-9, 10): for j in range(-7, 8): seeds.append(Vector2((j + (i & 1) * .5) * 4.3 + r.randfn() * .95, i * 4.0 + r.randfn() * .95))
	for c in seeds:
		if pow(c.x / (WIDE + 1), 2) + pow(c.y / (HALF + 1), 2) > 1: continue
		var cell := PackedVector2Array([c + Vector2(-9, -9), c + Vector2(9, -9), c + Vector2(9, 9), c + Vector2(-9, 9)])
		for d in seeds:
			if d == c or d.distance_to(c) > 17: continue
			var n := (d - c).normalized(); var m := (c + d) / 2 - n * .07; var half := Geometry2D.intersect_polygons(cell, PackedVector2Array([m + n.orthogonal() * 60, m - n.orthogonal() * 60, m - n.orthogonal() * 60 - n * 90, m + n.orthogonal() * 60 - n * 90])); if half.is_empty(): break
			cell = half[0]
		var high := .12 + .26 * noise.get_noise_2d(c.x * 1.5, c.y * 1.5) + r.randf_range(0, .16) * smoothstep(0, 6, c.y + HALF - 3); var tilt := Vector2(r.randfn(), r.randfn()) * .012; var top: Array[Vector3] = []; var low: Array[Vector3] = []; var mid := Vector3(c.x, high, c.y) + HEART
		if Geometry2D.is_polygon_clockwise(cell): cell.reverse()
		for q in cell: var e := q.lerp(c, .035); top.append(HEART + Vector3(e.x, high + (e - c).dot(tilt), e.y)); low.append(HEART + Vector3(q.x, -1.4, q.y))
		for k in cell.size():
			var l := (k + 1) % cell.size()
			for tri: Array in [[mid, top[k], top[l]], [top[k], low[k], low[l]], [top[k], low[l], top[l]]]:
				var n: Vector3 = (tri[2] - tri[0]).cross(tri[1] - tri[0]).normalized()
				if n.dot((tri[0] + tri[1] + tri[2]) / 3 - (mid + Vector3.DOWN)) < 0: n = -n; tri = [tri[0], tri[2], tri[1]]
				for p: Vector3 in tri: st.set_normal(n); st.set_uv(Vector2(_s(p), 1.0 if n.y > .5 else 1.5)); st.set_color(_store(_lit(p, n, _s(p)))); st.add_vertex(p)   # 1.5: 割れ目の横腹。奥がかすかに光る
# 大きな柱。壁と一つにつなぐので、岩の中の部分は残らない。残っていると、柱を登って氷の中へ抜けられる
# つなぐと頂点の色が消えるので、色の g と b を UV で運び、つないだ後に _dye が戻す
func _pillars() -> Array[ArrayMesh]:
	var out: Array[ArrayMesh] = []
	for q: Array in PILLARS:
		var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); st.set_color(Color.WHITE); st.set_normal(Vector3.UP); var o := _foot(q)
		Gem.shard(st, rng, o, Vector3(-q[0] * .005 + rng.randfn() * .04, 1, -q[1] * .003 + rng.randfn() * .04), q[2], q[3], 6, 0.0 if rng.randf() < .75 else .5, rng.randf_range(.78, 1), true, 2.0)
		var a := st.commit_to_arrays(); var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var c: PackedColorArray = a[Mesh.ARRAY_COLOR]; var low: Array[Vector3] = []; var mid := Vector3.ZERO; st = SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in v.size(): st.set_uv(Vector2(c[i].g, c[i].b)); st.add_vertex(v[i]); if c[i].g < .01 and c[i].b < .01 and not low.any(func(l: Vector3) -> bool: return l.distance_to(v[i]) < .01): low.append(v[i])
		for l in low: mid += l / low.size()
		low.sort_custom(func(l: Vector3, m: Vector3) -> bool: return atan2(l.z - mid.z, l.x - mid.x) < atan2(m.z - mid.z, m.x - mid.x)); st.set_uv(Vector2.ZERO)   # 底をふさぐ
		for i in low.size(): for l: Vector3 in [low[(i + 1) % low.size()], low[i], mid]: st.add_vertex(l)
		st.index(); out.append(_outward(st))
	return out

# 結晶の群れの置き場所: 道の区切りごとの、形ごとの [置き方, (道の s, 石の色, 明るさ, 乱数)]
func _gems(tri: TriangleMesh) -> Array:
	var stones := Grotto.stones()
	# from から to の向きに見える本当の壁 [所, 表の向き]。くり抜きは輪と輪のあいだをまっすぐつなぐので、_skin の答えより引っこんでいることがある
	var wall := func(from: Vector3, to: Vector3) -> Array:
		var h := tri.intersect_ray(from, from.direction_to(to)); return [h.position, h.normal] if not h.is_empty() else []
	var out := []; for i in Grotto.PLOTS: out.append(range(Grotto.FORMS).map(func(_f): return []))
	var put := func(p: Vector3, up: Vector3, size: float, s: float, hue: float, form: int) -> void:
		var x := up.cross(Vector3(.21, .32, .93)).normalized().rotated(up, rng.randf() * TAU); var e := _lit(p + up * size * .4, up, s); out[Grotto.plot(s, gate)][form].append([Transform3D(Basis(x, up, x.cross(up)) * Basis.from_scale(Vector3.ONE * size), _tall(p)), Color(s, clampf(hue, 0, 4), (e.r + e.g + e.b) / 3, rng.randf())])
	for i in 620:   # 通路の壁。奥ほど多く、大きい。足もとの高さでは、歩く幅を残す
		var s := rng.randf_range(gate * .30, gate + 1); var k := _turn(s); if rng.randf() > .04 + .75 * k: continue
		var a := rng.randf() * TAU; if sin(a) < -.75: continue
		var p := _skin(s, a); if p.distance_to(peep_a) < 4.6 or p.distance_to(peep_a.lerp(peep_b, .3)) < 4: continue
		var mid := _on(s) + Vector3.UP * _size(s).y * .45; var at: Array = wall.call(mid, p); if at.is_empty() or (at[0] as Vector3).distance_to(p) > 2: continue
		p = at[0]; var up := ((mid - p).normalized() + (at[1] as Vector3)).normalized(); var h := rng.randf_range(.4, 1.0 + 1.3 * k) * (1.5 if rng.randf() < .12 else 1.0); var low := p.y - _on(s).y < 3.4
		if low: h = minf(h, (p - _on(s)).slide(_dir(s)).slide(Vector3.UP).length() - 1.7); up = (up + Vector3.UP * .7).normalized(); if h < .2: continue
		if p.y - _on(s).y - h < 2.6 and not low: h = minf(h, p.y - _on(s).y - 2.6); if h < .2: continue
		var n: Vector3 = at[1]; var side := n.cross(Vector3(.21, .32, .93)).normalized(); var hole := 0.0   # 足もとの壁のへこみ。その分だけ深く埋め、深すぎる所には生やさない
		for q in 8: var foot := p + side.rotated(n, q * TAU / 8) * h * .42; var back: Array = wall.call(mid, foot); hole = maxf(hole, (foot - (back[0] as Vector3)).dot(n) if back else h)
		if hole > h * .30: continue
		up = (up + Vector3(rng.randfn(), rng.randfn(), rng.randfn()) * .16).normalized(); var hue := clampf(lerpf(.1, 1.6, k) + rng.randfn() * .35, 0, 3.99); var c := stones[int(hue)].lerp(stones[int(hue) + 1], smoothstep(.3, .7, fmod(hue, 1))); glows.append([p, h, Color(c.x, c.y, c.z), s]); put.call(p - n * (h * .10 + hole), up, h, s, hue, rng.randi() % Grotto.FORMS)
	for q: Array in PILLARS: for j in 5:   # 柱の根もと
		var a := j * 2.4 + float(q[0]); var f := Vector3(cos(a), 0, sin(a)); var o := _foot(q) + Vector3.UP * .9 + f * float(q[3]) * rng.randf_range(.85, 1.25); put.call(o, (f * rng.randf_range(.25, .7) + Vector3.UP).normalized(), float(q[2]) * rng.randf_range(.07, .17), _s(o), float(q[4]) + rng.randfn() * .3, rng.randi() % Grotto.FORMS)
	for i in 420:   # 床のへりと、天井
		var a := rng.randf() * TAU; var d := sqrt(rng.randf())
		if i % 5 < 2:
			var s := gate + HALF + sin(a) * HALF * d * .8; var w := _skin(s, rng.randf_range(.9, PI - .9)); if w.y < HEART.y + 12: continue
			var at: Array = wall.call(HEART + Vector3(0, 9, w.z - HEART.z), w); if at.is_empty(): continue
			w = at[0] + Vector3.UP * .5; put.call(w, (Vector3.DOWN + Vector3(rng.randfn(), 0, rng.randfn()) * .16).normalized(), rng.randf_range(1.5, 6.0), s, rng.randf_range(.5, 2.5), rng.randi() % Grotto.FORMS)
		else:
			var o := HEART + Vector3(cos(a) * WIDE * d, .15, sin(a) * HALF * d); if d < .80 or absf(o.x - HEART.x) < 5 and o.z < HEART.z: continue
			put.call(o, Vector3(-cos(a) * .3 + rng.randfn() * .2, 1, -sin(a) * .3 + rng.randfn() * .2).normalized(), rng.randf_range(.5, 3.0), _s(o), rng.randf_range(.6, 2.7), rng.randi() % Grotto.FORMS)
	for i in 70: var a := rng.randf() * TAU; var d := sqrt(rng.randf()) * .78; var o := HEART + Vector3(cos(a) * WIDE * d, .1, sin(a) * HALF * d); put.call(o, Vector3(rng.randfn() * .2, 1, rng.randfn() * .2).normalized(), rng.randf_range(.12, .30), _s(o), rng.randf_range(.5, 2.5), rng.randi() % Grotto.FORMS)   # 床の割れ目の、足首ほどの結晶
	print("群れ ", out.map(func(q): return q.reduce(func(n, l): return n + l.size(), 0)))
	return out.map(func(q): return q.map(func(l): return Grotto.pack(l)))

func _path() -> Array[Vector4]:   # 洞窟の中かどうかを決める道 (cave.gd)。形の幅より少し大きく
	var out: Array[Vector4] = []; var s := 8.0
	while s < gate - 1: var z := _size(s); var h := z.y; var o := _tall(_on(s) + Vector3.UP * h * .45); out.append(Vector4(o.x, o.y, o.z, maxf(z.x, h * .55) + 1.6)); s += 6
	for q: Array in [[-31.0, 14.0], [-20.0, 25.0], [0.0, 31.0], [20.0, 25.0], [31.0, 14.0], [0.0, 31.0]]: var o := _tall(HEART + Vector3(0, 14, q[0])); out.append(Vector4(o.x, o.y, o.z, q[1]))
	return out
