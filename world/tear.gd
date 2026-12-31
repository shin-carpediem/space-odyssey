class_name Tear
# 立っている木を、ほぼ水平に折って、下と上に分ける計算。折れ口には、裂けた繊維がぎざぎざに立つ。下と上は同じ裂け目で分かれるので、合わせれば元の幹に戻る。
# 繊維の高さの分だけ形を下げてから、まっすぐな面で切り (Cut.carve)、元の高さへ戻す。裏の糸で走るので、型については cut.gd のはじめを参照

# 繊維の高さだけずらした形。中身の詰まった所は、元の形に尋ねる
class Torn extends Cut.Solid:
	var whole: Cut.Solid; var wide := 1.0; var middle: Vector3   # 折れ目での幹の太さの半分と、その中心
	func inside(p: Vector3) -> int: return whole.inside(p + Vector3.UP * lift(p))
	func scope() -> AABB: return AABB(middle - Vector3.ONE * wide * 1.8, Vector3.ONE * wide * 3.6)
	# その所の繊維が、折れ目からどれだけ立つか。繊維の束ごとに高さが違い、先は斜めに欠ける。大きなとげに見えないよう、低く不ぞろいに。片側は、倒れるときに引かれて少し長く裂ける
	func lift(p: Vector3) -> float:
		var q := Vector2(p.x - middle.x, p.z - middle.z) / wide; var out := maxf(q.length() - 1.15, 0); var s := q * Vector2(3.0, 6.5); var far := Tear._far.get_noise_2dv(s) + 1; var tall := (Tear._tall.get_noise_2dv(s) + 1) / 2   # 束は、裂けた板のように平たい
		return wide * ((tall * tall * .6 * clampf(1.5 - far * 1.1, 0, 1) + .14 * clampf(q.x, -1.2, 1.2)) * maxf(1 - out * 4, 0) - minf(out, .5))   # 幹の外では下がる。低い枝は、切れ端を宙に残さず、上に付いて倒れる
static var _far := _noise(FastNoiseLite.RETURN_DISTANCE)
static var _tall := _noise(FastNoiseLite.RETURN_CELL_VALUE)
static func _noise(what: FastNoiseLite.CellularReturnType) -> FastNoiseLite:
	var n := FastNoiseLite.new(); n.seed = 11; n.frequency = 1; n.fractal_type = FastNoiseLite.FRACTAL_NONE; n.noise_type = FastNoiseLite.TYPE_CELLULAR; n.cellular_distance_function = FastNoiseLite.DISTANCE_EUCLIDEAN; n.cellular_return_type = what; return n

# 高さ high で折る: [下の部品, 上の部品]。下に葉は残さない
static func split(solid: Cut.Solid, high: float) -> Array:
	var t := Torn.new(); t.whole = solid; t.middle = Vector3(0, high, 0); t.wide = _girth(solid, t.middle, high * .5); t.box = solid.box.grow(t.wide * 2); var cell := t.wide * (.13 if t.wide > .4 else .2)
	var wood := []; var leaves := []
	for q: Array in solid.parts:
		if not q[2] is Material: leaves.append(q); continue   # 下へ垂れた葉も、上に付いて倒れる
		var a := _fine(q[0], high - cell * 2 - t.wide * .3, high + t.wide * 1.4, cell * 1.5); _shift(a, t, -1); wood.append([a, q[1], q[2]])
	t.parts = wood; var up: Array[Plane] = [Plane(Vector3.DOWN, -high)]; var down: Array[Plane] = [Plane(Vector3.UP, high)]
	return [_back(Cut.carve(wood, t, up, [], cell), t), leaves + _back(Cut.carve(wood, t, down, [], cell), t)]

# 折れ目での幹の太さの半分
static func _girth(solid: Cut.Solid, at: Vector3, other: float) -> float:
	var sum := 0.0
	for d: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD, Vector3.BACK]:
		var far := solid.thick(at, d)
		if far == INF or solid.inside(at) < 0: return other
		sum += far / 4
	return maxf(sum, .02)

static func _shift(a: Array, t: Torn, way: float) -> void:
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	for i in v.size(): v[i].y += way * t.lift(v[i])
	a[Mesh.ARRAY_VERTEX] = v

static func _back(parts: Array, t: Torn) -> Array:
	for q: Array in parts:
		_shift(q[0], t, 1)
		if q.size() < 4: continue
		var core: ShaderMaterial = q[1]; var got: Variant = core.get_shader_parameter("kind"); var kind := -1; if got is int: kind = got
		var wood := kind == 6
		if wood: q[1] = _split; q[2] = _split
		var a: Array = q[0]; var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var nor: PackedVector3Array = a[Mesh.ARRAY_NORMAL]; var col: PackedColorArray = a[Mesh.ARRAY_COLOR]
		for i in range(0, v.size(), 3):   # 割れ口は、立てた繊維の向きに。谷は暗い
			var n := (v[i + 2] - v[i]).cross(v[i + 1] - v[i]).normalized()
			for k in 3:
				var p := v[i + k]; var c := _ring(Vector2(p.x - t.middle.x, p.z - t.middle.z).length() / t.wide) if wood else col[i + k]; var s := lerpf(.55, 1.15, clampf(t.lift(p) / t.wide * 2.5 + .2, 0, 1)); nor[i + k] = n; col[i + k] = Color(c.r * s, c.g * s, c.b * s, c.a)
		a[Mesh.ARRAY_NORMAL] = nor; a[Mesh.ARRAY_COLOR] = col
	return parts

# 縦に裂けた木目の材質。裏の糸で材質を複製すると、ブラウザでは止まったまま戻らないので、読み込んだ時に作る。割れ口の材質の仲間に入れておくと、星ごとの写しは Stumps._own が作る
static var _split := _grained()
static func _grained() -> ShaderMaterial:
	var m := Themes.mat(Breakage.WOOD, 0, 0, .9, 13); m.set_shader_parameter("vivid", true); Breakage._cores[m] = m; return m
# 木の中の色。芯は赤みのある茶、まわりは明るい木肌、張り出した根の切り口は樹皮になじむ色
static func _ring(far: float) -> Color: return Color(.44, .29, .18).lerp(Color(.58, .45, .3), smoothstep(.2, .6, far)).lerp(Color(.36, .3, .25), smoothstep(1.0, 1.25, far))

# 高さ low から high にかかる三角形を、size より細かく分けた写し。大きな三角形のままでは、皮の側がぎざぎざにならない
static func _fine(src: Array, low: float, high: float, size: float) -> Array:
	var a := src.duplicate(true); var idx: PackedInt32Array = src[Mesh.ARRAY_INDEX]; var keep := PackedInt32Array(); var known := {}; var heap: Array[Vector3i] = []
	for t in range(0, idx.size(), 3): heap.append(Vector3i(idx[t], idx[t + 1], idx[t + 2]))
	while not heap.is_empty():
		var t: Vector3i = heap.pop_back(); var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var most := 0.0; var e := 0
		for k in 3: var d := v[t[k]].distance_squared_to(v[t[posmod(k + 1, 3)]]); if d > most: most = d; e = k
		var y := Vector3(v[t.x].y, v[t.y].y, v[t.z].y)
		if most <= size * size or y[y.min_axis_index()] > high or y[y.max_axis_index()] < low: keep.append(t.x); keep.append(t.y); keep.append(t.z); continue
		var g := t[e]; var h := t[posmod(e + 1, 3)]; var o := t[posmod(e + 2, 3)]; var key := Vector2i(mini(g, h), maxi(g, h))
		v = PackedVector3Array()
		if not known.has(key): known[key] = Cut._mix(a, g, h, .5)
		var m: int = known[key]; heap.append(Vector3i(g, m, o)); heap.append(Vector3i(m, h, o))
	a[Mesh.ARRAY_INDEX] = keep; return a
