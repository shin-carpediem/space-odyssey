class_name Pamukkale
# パムッカレ: 白い石灰棚の丘と、その中の、歯車と蒸気の別世界。座標は遺産の節で、x が東、y が上
# 空洞の面と、入口のまわりの外の面は、world/pamukkale.py が焼いた world/pamukkale.bin。丘のほかの外の面は、ここで作る
const LEVEL := 7; const MOUTH := Vector2(-28, 0)   # 棚の段の数 / 入口のまわりで、外の面を焼いた方に任せる z の範囲 (下の三段だけ)。どちらも pamukkale.py と同じ
const BED := -25.5   # 丘の下の地面を、ここまで下げる
# 入口から奥へ、人の歩く道筋 [中心と半径]。矢印も、これに沿って先を指す (life/denizen.gd)。LEDGE 番めがせり出しで、そこから大空間の壁ぞいの坂を下り、大歯車の東の床を北へ抜け、下の歯車の裏を回って、広間へ
const WAY: Array[Vector4] = [Vector4(63, 5, -10, 6), Vector4(56, 3.5, -13, 6), Vector4(46, 2, -22, 6), Vector4(34, 3, -29, 9), Vector4(10, 2, -25, 6), Vector4(-17, .8, -23.5, 6), Vector4(-28, 2, -15, 6), Vector4(-34, 1, 0, 6), Vector4(-32, .2, 9.5, 6), Vector4(-28, -.5, 14, 7),
	Vector4(-22, -.7, 15, 8), Vector4(-16.5, -1, 17.5, 7), Vector4(-15.4, -1.4, 22.8, 7), Vector4(-11.6, -4, 30.5, 7), Vector4(-5.6, -6.5, 36.8, 7), Vector4(2.1, -9.3, 41.1, 7), Vector4(9.7, -11.7, 42.7, 7), Vector4(17.5, -14, 42.3, 7), Vector4(21, -15.5, 40.9, 7), Vector4(23, -16.4, 37.8, 7), Vector4(22.5, -17.3, 33, 7), Vector4(20.8, -17.5, 26, 7), Vector4(20.2, -17.5, 2, 7), Vector4(20, -17.5, -6, 7),
	Vector4(19.8, -17.5, -11, 7), Vector4(18.3, -17.5, -15, 7), Vector4(15, -17.5, -18, 7), Vector4(11.5, -17.5, -20, 7), Vector4(7.5, -17.5, -22, 7), Vector4(4, -17.5, -28, 7), Vector4(2, -16.5, -34, 17), Vector4(2, -13, -41.5, 21)]
const LEDGE := 10; const HALL := Vector4(12, -4, 14, 40)   # 大空間の囲み。道筋から離れた街や大歯車の上も、中と数える

static var _made: ArrayMesh
static func mesh() -> ArrayMesh:
	if _made: return _made
	var st := SurfaceTool.new(); var lime := Themes.mat(Color(.7, .69, .65), 0, 0, .7, 0); var parts := []; var raw := FileAccess.get_file_as_bytes("res://world/pamukkale.bin").decompress_dynamic(-1, FileAccess.COMPRESSION_DEFLATE)
	# 丘の外の面。一枚の、下の開かない面にする。段ごとに [平らな棚, 縁から下の壁]
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in LEVEL:
		var w := 60.0 - i * 7.5; var hole := i < 3; var turns := _turns(i * 5.0, w, hole)
		for j in turns.size() - 1:
			var a: float = turns[j]; var b: float = turns[j + 1]; var skip := hole and (a + b) / 2 > -PI / 2 and (a + b) / 2 < PI / 2 and sin((a + b) / 2) * w > MOUTH.x and sin((a + b) / 2) * w < MOUTH.y
			var rim := func(t: float, r: float, y: float) -> Vector3: return Vector3(i * 5.0 + cos(t) * r, y, sin(t) * r)
			var drop := 6.0 if i == 0 else 5.0; var foot := w + drop * 3 / 8
			if not skip: _quad(st, rim.call(a, w, i * 5.0), rim.call(b, w, i * 5.0), rim.call(a, foot, i * 5.0 - drop), rim.call(b, foot, i * 5.0 - drop))
			if i == 0 and not skip: _quad(st, rim.call(a, foot, -6.0), rim.call(b, foot, -6.0), rim.call(a, 70, -22.0), rim.call(b, 70, -22.0))
			if i == LEVEL - 1: st.add_vertex(Vector3(i * 5.0, i * 5.0, 0)); st.add_vertex(rim.call(a, w, i * 5.0)); st.add_vertex(rim.call(b, w, i * 5.0)); continue
			var up := w - 7.5 + 5.0 * 3 / 8; var inner := func(t: float) -> Vector3: t = _bend(t, w, up) if hole else t; return Vector3(i * 5.0 + 5 + cos(t) * up, i * 5.0, sin(t) * up)   # 上の段の壁の裾
			if not skip: _quad(st, inner.call(a), inner.call(b), rim.call(a, w, i * 5.0), rim.call(b, w, i * 5.0))
	st.index(); st.generate_normals(); parts.append([st.commit(), Transform3D.IDENTITY, lime])
	var pool := Falls.water(Vector3(.05, .42, .45), 0)
	for i in LEVEL: var w := 58.5 - i * 7.5; parts.append([_ring(i, w, 1.5), Transform3D.IDENTITY, lime]); parts.append([_bath(i, w), Transform3D.IDENTITY, pool])   # 縁は湯の華の丸い土手
	_made = Shape.merge(parts); inner = Shape.shader("works_far"); var at := 12; var vec := func(o: int) -> Vector3: return Vector3(raw.decode_float(o), raw.decode_float(o + 4), raw.decode_float(o + 8))
	for m: Material in [lime, inner]:   # 入口のまわりの外の面と、中の面。中の面は、遠くでは描かない (works.gd の tick)
		var n := raw.decode_u32(at); var many := raw.decode_u32(at + 4); var a := []; a.resize(Mesh.ARRAY_MAX); at += 8
		a[Mesh.ARRAY_VERTEX] = raw.slice(at, at + n * 12).to_vector3_array(); at += n * 12; a[Mesh.ARRAY_NORMAL] = raw.slice(at, at + n * 12).to_vector3_array(); at += n * 12; a[Mesh.ARRAY_COLOR] = raw.slice(at, at + n * 16).to_color_array(); at += n * 16
		a[Mesh.ARRAY_TEX_UV] = raw.slice(at, at + n * 8).to_vector2_array(); at += n * 8; a[Mesh.ARRAY_INDEX] = raw.slice(at, at + many * 4).to_int32_array(); at += many * 4
		_made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); _made.surface_set_material(_made.get_surface_count() - 1, m)
	inner_at = _made.get_surface_count() - 1; gears = []; for i in raw.decode_u32(0): gears.append([vec.call(at), vec.call(at + 12), raw.decode_float(at + 24), raw.decode_float(at + 32), raw.decode_float(at + 36)]); at += 40
	pipes = []; for i in raw.decode_u32(4): var many := raw.decode_u32(at); pipes.append([raw.decode_float(at + 4), raw.decode_float(at + 8), range(many).map(func(k: int): var o: int = at + 12 + k * 32; return [vec.call(o), vec.call(o + 12), raw.decode_float(o + 24), raw.decode_float(o + 28)])]); at += 12 + many * 32
	lights = []; for i in raw.decode_u32(8): lights.append([vec.call(at), vec.call(at + 12)]); at += 24
	# 足場の当たり (footing.gd) には、中の面だけ粗い形を渡す
	var seat := []; seat.resize(Mesh.ARRAY_MAX); var n := raw.decode_u32(at); var many := raw.decode_u32(at + 4); at += 8; seat[Mesh.ARRAY_VERTEX] = raw.slice(at, at + n * 12).to_vector3_array(); at += n * 12; seat[Mesh.ARRAY_INDEX] = raw.slice(at, at + many * 4).to_int32_array()
	var solid := [[seat, inner]]
	for i in inner_at: if not Footing.hollow(_made.surface_get_material(i) as ShaderMaterial): solid.append([_made.surface_get_arrays(i), _made.surface_get_material(i)])
	_made.set_meta("parts", solid)
	return _made

static var inner: ShaderMaterial; static var inner_at := 0; static var gears := []; static var pipes := []; static var lights := []   # 中の面の材質と番号 / 壁の歯車 [場所, 向き, 半径, 一回りの秒, 沈み] / 管 [太さ, 材質, 点の並び (場所、壁への向き、壁までのすき間、灯りの明るさ)] / 壁の小さな灯り [場所, 向き]

# 円を分ける角度。入口の範囲の端に、ちょうど点が来るようにする
static func _turns(_x: float, w: float, hole: bool) -> Array:
	var o := range(49).map(func(k): return -PI + k * TAU / 48); if hole: o.append(asin(MOUTH.x / w)); o.append(asin(MOUTH.y / w))
	o.sort(); return o
# 半径 w の円の角度を、内側の円の角度へ。入口の範囲の端が、同じ z の線にそろう
static func _bend(t: float, w: float, r: float) -> float:
	var a := [-PI, -PI / 2, asin(MOUTH.x / w), asin(MOUTH.y / w), PI / 2, PI]; var b := [-PI, -PI / 2, asin(MOUTH.x / r), asin(MOUTH.y / r), PI / 2, PI]
	for k in 5: if t <= a[k + 1]: return remap(t, a[k], a[k + 1], b[k], b[k + 1])
	return t
static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:   # a b が上の縁、c d が下の縁。b と d が、角度の進む側
	for q: Vector3 in [a, c, b, b, c, d]: st.add_vertex(q)
static func _ring(i: int, r: float, t: float) -> ArrayMesh:   # 土手。入口の範囲では切る
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var turns := _turns(0, r + 1.5, i < 3)
	for j in turns.size() - 1:
		var a: float = turns[j]; var b: float = turns[j + 1]; var z := sin((a + b) / 2) * r
		if i < 3 and cos((a + b) / 2) > 0 and z > MOUTH.x and z < MOUTH.y: continue
		for k in 8:
			var at := func(h: float, u: int) -> Vector3: var s := u * TAU / 8; var q := r + cos(s) * t; return Vector3(i * 5.0 + cos(h) * q, i * 5.0 + .1 + sin(s) * t, sin(h) * q)
			_quad(st, at.call(a, k + 1), at.call(b, k + 1), at.call(a, k), at.call(b, k))
	st.index(); st.generate_normals(); return st.commit()

static func _bath(i: int, r: float) -> ArrayMesh:   # 棚の湯。見えている輪の所だけ。中の空洞と、入口の範囲には張らない
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); st.set_normal(Vector3.UP); var turns := _turns(0, r, i < 3); var x := i * 5.0; var y := x + 1.1
	for j in turns.size() - 1:
		var a: float = turns[j]; var b: float = turns[j + 1]; var z := sin((a + b) / 2) * r
		if i < 3 and cos((a + b) / 2) > 0 and z > MOUTH.x and z < MOUTH.y: continue
		var at := func(t: float, k: float) -> Vector3: return Vector3(x + cos(t) * r, y, sin(t) * r).lerp(Vector3(x + 5 + cos(t) * (r - 5), y, sin(t) * (r - 5)) if i < LEVEL - 1 else Vector3(x, y, 0), k)
		_quad(st, at.call(a, 1), at.call(b, 1), at.call(a, 0), at.call(b, 0))
	return st.commit()

# 丘に隠れる所だけ、地面を下げる
class Under extends Cave.Pit:
	func _init(p: Planet, n: Node3D) -> void: super(p, n, BED, 90)
	func share(l: Vector3) -> float: return smoothstep(58.5, 55.0, sqrt(l.x * l.x + l.z * l.z))
	# 入口の前は、床の高さまでのゆるい坂にする。平らな地面のままでは、床が 3 m 高く、歩いて入れない。もとの地面のほうが高ければ、そのまま
	func deep(d: Vector3, land: float) -> float:
		if d.dot(dir) < near: return 0.0
		var l: Vector3 = into * d * base; var lift := 0.0
		if l.x > 40: var want: float = base + (l.x * l.x + l.z * l.z) / (2 * Galaxy.EARTH_R) + 1.9 - .2 * maxf(l.x - 60, 0); lift = maxf(want - land, 0) * smoothstep(20.0, 9.0, absf(l.z + 10))
		return super(d, land + lift) - lift
# 空洞。大空間の囲みは丸く取ってあり、丘のてっぺんより上へはみ出すので、天井の岩より上は外と数える
class Hollow extends Cave:
	func into(pos: Vector3) -> float:
		var l := node.transform.affine_inverse() * pos; if l.x < 43 and l.y > top(l) - 2: return -1.0
		var deep := super(pos); if deep >= 0 or l.distance_to(Vector3(HALL.x, HALL.y, HALL.z)) > HALL.w: return deep
		var done := 0.0; var best := INF   # 大空間の、道筋から離れた所は、いちばん近い道筋の奥行き
		for i in path.size() - 1:
			var q := Geometry3D.get_closest_point_to_segment(l, _at(i), _at(i + 1)); if i >= LEDGE and q.distance_to(l) < best: best = q.distance_to(l); deep = done + q.distance_to(_at(i))
			done += _at(i).distance_to(_at(i + 1))
		return deep
	static func top(l: Vector3) -> float:   # 丘の外の面の高さ。pamukkale.py の outer と同じ
		var o := -6.0; for i in range(0, 35, 5): o = maxf(o, minf(i, i - (Vector2(l.x - i, l.z).length() - (60 - 1.5 * i)) * 8 / 3))
		return o
static func dress(p: Planet, n: MeshInstance3D) -> void:
	var c := Hollow.new(n, WAY); c.song = "gears"; c.stuff = Stuff.new({"base": Vector3(.30, .36, .44), "cut": Vector3(.50, .46, .38), "high": Vector3(.80, .84, .90), "low": Vector3(.30, .32, .36), "key": Vector3(.34, .32, .30), "spring": .55, "tone": 1.25, "square": true}); p.pits.append(Under.new(p, n)); p.caves.append(c); p.dwellers.append([c, Sheet.new]); p.works = Works.new(p, n); n.add_child(p.works)
