class_name Redwoods
# 巨木の森 (レッドウッド)。根もとが根へ張り出し、縦に深く溝の走る幹。梢は昔の嵐で折れ、ささくれた折れ口のまわりから若い梢が伸びる。
# 幹と太い枝は閉じた管で、立つ面になる。細い梢と葉は体が通り抜ける (footing.gd の HOLLOW)
const BIG := 6      # 人が乗れる太い枝の数
const COARSE := .5   # 木肌の溝の細かさ。老木より太く、縦に長い
const RINGS := [-12.0, -2.0, .5, 1.6, 3.0, 5.0, 8.0]   # 根もとの輪の高さ。上は等間隔

const BAKED := "res://world/redwoods.res"
static var _core: PackedVector3Array   # 幹と太い枝の芯の点。欠けはここまで届かないので、何度当てても、上の枝葉が宙に残らない (cut.gd の bed)
static var limbs: Array   # 枝の軸: [木の番号, 太さ, 幹の中から先までの点]。技で落とす枝と、その葉を見分ける。葉の板の付け根は、必ず枝の軸の上にある
static var _crowns := []   # 木ごとの [近くの枝と葉, 外側の葉の房, 登る人の顔の前に来る房] と、最後に [若い梢, 葉の影]。立つ面ではないので、幹の mesh とは分ける
const FAR := 45.0          # 小枝を一本ずつ描くのは、ここまで
const NEAR_A := Vector2(-.96, -.76)   # 小枝の絵 (needle.png) の、透ける余白を除いた四角
const NEAR_B := Vector2(.94, .66)
const FULL := 38.0         # 登る人の顔の前に来る、幹のそばと頂のまわりの房は、これより近い木では描かない。地上からはどの木の真ん中もこれより遠いので、消える所は見えない

# 作り置きの形を読む。起動のたびに組み立てると 0.4 秒かかる。近くの葉だけは、受け取る量を減らすため、板ごとの 16 バイトから広げる
static func mesh(m: ArrayMesh = load(BAKED)) -> ArrayMesh:
	_crowns = m.get_meta("crowns"); limbs = _open(m.get_meta("limbs", PackedByteArray())); var leaves: Array = m.get_meta("leaves"); for i in leaves.size(): _crowns[i][0].add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, unfold(leaves[i])); _crowns[i][0].set_meta("leaves", leaves[i])
	var bark := Flora.bark(.22); bark.set_meta("grain", true); bark.set_shader_parameter("base", Color(.45, .31, .235))
	var leaf := Flora.woodland(Color(.15, .35, .14)); leaf.set_shader_parameter("twig", load("res://world/needle.png")); leaf.set_shader_parameter("clump", load("res://world/needles.png"))
	leaf.set_shader_parameter("wind", .1)   # 高い梢でも、幹から離れるほどは揺れない
	for q in _crowns + [[m]]: for o: ArrayMesh in q: for i in o.get_surface_count(): o.surface_set_material(i, bark if o.surface_get_format(i) & Mesh.ARRAY_FORMAT_TEX_UV2 else leaf)
	return m
# 森を組み立てる。形か、立つ場所の地面を変えたら、作り置きを作り直す (world/redwoods_bake.gd)
static func build(ground: Callable) -> ArrayMesh:
	var bark := StandardMaterial3D.new(); var leaf := StandardMaterial3D.new()   # 面を分けるためだけの印。作り置きには残さない
	var r := RandomNumberGenerator.new(); r.seed = "巨木の森".hash(); var spot := func(far: float) -> Vector3: var a := r.randf() * TAU; return Vector3(cos(a), 0, sin(a)) * sqrt(r.randf()) * far
	var wood := _begin(); var trees := []; for i in 10: var at: Vector3 = spot.call(56); trees.append([at, r.randf_range(65, 100) * .8])
	var tall: Array = trees.reduce(func(a, b): return a if a[1] > b[1] else b)
	for pass_ in 40: for a in trees: for b in trees:   # 幹が重なると、すき間に体が挟まる。いちばん高い木を動かさずに、間をあける
		var d: Vector3 = b[0] - a[0]; if not is_same(a, b) and not is_same(b, tall) and d.length() < 16: b[0] += d.normalized() * (16.1 - d.length())
	var land := func(q: Vector3) -> float: return minf(ground.call(atan2(q.z, q.x), Vector2(q.x, q.z).length())[1], 12) if ground.is_valid() else 0.0
	for t in trees: t[0].y = land.call(t[0])   # 一本ずつ、その場所の地面から生える
	tall[1] = trees.map(func(t): return t[0].y + t[1]).max() + 1.5 - tall[0].y   # 坂の上の木に抜かれない
	_core = PackedVector3Array(); limbs = []; var crowns := []; var leaves := []; var lead := _begin(); var shade := []   # shade: 影だけを落とす房。10 本を一つにまとめ、一つおきに大きめに描く。木ごとに落とすと、描く回数が 50 ほど増える
	for i in 10:
		var twigs := _begin(); var near := []; var far := []; _tree(trees[i][0], trees[i][1], i, wood, lead, twigs, near, far, land); var eye: Vector3 = trees[i][0] + Vector3.UP * (trees[i][1] + 1.5); near = near.filter(func(c): return c[0].distance_to(eye) > 5.5)   # 頂に立つ人の眺めをあける
		var foot: Vector3 = trees[i][0]; var face := func(c: Array) -> bool: return c[0].distance_to(eye) < 8 or Vector2(c[0].x - foot.x, c[0].z - foot.z).length() < 6
		var wide_ := func(c: Array) -> float: return Vector2(c[0].x - foot.x, c[0].z - foot.z).length_squared()
		for j in range(0, far.size(), 2): var c: Array = far[j].duplicate(); c[1] *= 1.3; c[2] *= 1.3; shade.append(c)
		for q in [near, far]: q.sort_custom(func(a, b): return wide_.call(a) > wide_.call(b))   # 外の葉から描くと、隠れる奥の葉を塗らずに済む
		twigs.generate_normals()
		crowns.append([Shape.merge([[twigs.commit(), Transform3D(), bark]]), Shape.merge([_cards(far.filter(func(c): return not face.call(c)), leaf)]), Shape.merge([_cards(far.filter(face), leaf)])].map(func(m): return Wonders._upright(Flora.tight(m)))); leaves.append(_fold(near))
	wood.generate_normals(); lead.generate_normals(); crowns.append([[[_long(lead.commit()), Transform3D(), bark]], [_cards(shade, leaf)]].map(func(m): return Wonders._upright(Shape.merge(m))))
	var out := Wonders._upright(Flora.tight(Shape.merge([[_long(wood.commit()), Transform3D(), bark]]))); out.set_meta("crowns", crowns); out.set_meta("leaves", leaves); for i in _core.size(): var o := _core[i]; var wide_ := 1 + o.y / Galaxy.EARTH_R; _core[i] = Vector3(o.x * wide_, o.y, o.z * wide_)
	out.set_meta("core", _core); out.set_meta("limbs", _close(limbs)); limbs = _open(out.get_meta("limbs"))
	for q in crowns + [[out]]: for o: ArrayMesh in q: for i in o.get_surface_count(): o.surface_set_material(i, null)   # 材質は mesh() が付ける
	return out
# 枝の軸を 32 バイトずつに: 木の番号、太さ、五つの点 (1/128 m)。星の丸みの分も入れる
static func _close(list: Array) -> PackedByteArray:
	var out := PackedByteArray(); out.resize(list.size() * 32)
	for k in list.size():
		out[k * 32] = list[k][0]; out[k * 32 + 1] = roundi(list[k][1] * 200)
		for j in 5: var o: Vector3 = list[k][2][j]; o *= Vector3(1 + o.y / Galaxy.EARTH_R, 1, 1 + o.y / Galaxy.EARTH_R); for i in 3: out.encode_s16(k * 32 + 2 + j * 6 + i * 2, roundi(o[i] * 128))
	return out
static func _open(b: PackedByteArray) -> Array:
	var out := []
	for k in b.size() / 32:
		var q := range(5).map(func(j): return Vector3(b.decode_s16(k * 32 + 2 + j * 6), b.decode_s16(k * 32 + 4 + j * 6), b.decode_s16(k * 32 + 6 + j * 6)) / 128); var way: Array = _curve(q.slice(1), [0.0, 0.0, 0.0, 0.0])[0]; way.push_front(q[0])
		out.append([b[k * 32], b[k * 32 + 1] / 200.0, PackedVector3Array(way)])
	return out
# 葉の板を 16 バイトずつに: 真ん中 (1/256 m)、二つの向き (1/48 m)、法線、樹冠の奥の暗さ。星の丸みの分 (Wonders._upright) も先に入れる
static func _fold(cards: Array) -> PackedByteArray:
	var out := PackedByteArray(); out.resize(cards.size() * 16)
	for k in cards.size():
		var c: Array = cards[k]; var o: Vector3 = c[0]; var wide_ := 1 + o.y / Galaxy.EARTH_R; var bend := func(v: Vector3) -> Vector3: return Vector3(v.x * wide_ + o.x * v.y / Galaxy.EARTH_R, v.y, v.z * wide_ + o.z * v.y / Galaxy.EARTH_R)
		var u: Vector3 = bend.call(c[1]) * 48; var w: Vector3 = bend.call(c[2]) * 48; var n: Vector3 = c[3] * 127; o *= Vector3(wide_, 1, wide_) * 256
		for i in 3: out.encode_s16(k * 16 + i * 2, roundi(o[i])); out.encode_s8(k * 16 + 6 + i, clampi(roundi(u[i]), -127, 127)); out.encode_s8(k * 16 + 9 + i, clampi(roundi(w[i]), -127, 127)); out.encode_s8(k * 16 + 12 + i, roundi(n[i]))
		out[k * 16 + 15] = roundi(c[4].g * 255)
	return out
static func unfold(b: PackedByteArray) -> Array:   # 四つの角は _cards と同じ
	var N := b.size() >> 4; var v := PackedVector3Array(); var n := PackedVector3Array(); var c := PackedColorArray(); var uv := PackedVector2Array(); var at := PackedInt32Array(); v.resize(N * 4); n.resize(N * 4); c.resize(N * 4); uv.resize(N * 4); at.resize(N * 6)
	for k in N:
		var i := k * 16; var j := k * 4; var t := k * 6; var o := Vector3(b.decode_s16(i), b.decode_s16(i + 2), b.decode_s16(i + 4)) / 256; var x := Vector3(b.decode_s8(i + 6), b.decode_s8(i + 7), b.decode_s8(i + 8)) / 48; var y := Vector3(b.decode_s8(i + 9), b.decode_s8(i + 10), b.decode_s8(i + 11)) / 48
		v[j] = o + x * NEAR_A.x + y * NEAR_A.y; v[j + 1] = o + x * NEAR_B.x + y * NEAR_B.y; v[j + 2] = o + x * NEAR_B.x + y * NEAR_A.y; v[j + 3] = o + x * NEAR_A.x + y * NEAR_B.y
		var up := Vector3(b.decode_s8(i + 12), b.decode_s8(i + 13), b.decode_s8(i + 14)).normalized(); var tint := Color(0, b[i + 15] / 255.0, 1); for q in 4: n[j + q] = up; c[j + q] = tint
		var tile := Vector2(.5 + (k & 1), .5 + (k >> 1 & 1)); uv[j] = NEAR_A * .498 + tile; uv[j + 1] = NEAR_B * .498 + tile; uv[j + 2] = Vector2(NEAR_B.x, NEAR_A.y) * .498 + tile; uv[j + 3] = Vector2(NEAR_A.x, NEAR_B.y) * .498 + tile
		at[t] = j; at[t + 1] = j + 1; at[t + 2] = j + 2; at[t + 3] = j; at[t + 4] = j + 3; at[t + 5] = j + 1
	var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_NORMAL] = n; a[Mesh.ARRAY_COLOR] = c; a[Mesh.ARRAY_TEX_UV] = uv; a[Mesh.ARRAY_INDEX] = at; return a
# 木肌の筋を縦に伸ばす。老木のままの長さだと、離れて見た時に、短く切れてうろこに見える
static func _long(m: ArrayMesh) -> ArrayMesh:
	var a := m.surface_get_arrays(0); var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV2]
	for i in uv.size(): uv[i].y *= .4
	a[Mesh.ARRAY_TEX_UV2] = uv; var o := ArrayMesh.new(); o.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); return o
static func _begin() -> SurfaceTool: var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); return st

# 枝葉を付ける。葉の影は、まとめた房だけが落とす
static func dress(n: MeshInstance3D) -> void:
	for q in _crowns.slice(0, -1): for o in [_hang(n, q[0], 0, FAR), _hang(n, q[1]), _hang(n, q[2], FULL)]: o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_hang(n, _crowns[-1][0]); _hang(n, _crowns[-1][1]).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
static func _hang(n: Node3D, m: Mesh, from := 0.0, to := 0.0) -> MeshInstance3D: var o := MeshInstance3D.new(); o.mesh = m; o.visibility_range_begin = from; o.visibility_range_end = to; n.add_child(o); return o

static func _tree(at: Vector3, top: float, i: int, wood: SurfaceTool, lead: SurfaceTool, twigs: SurfaceTool, near: Array, far: Array, land: Callable) -> void:
	var r := RandomNumberGenerator.new(); r.seed = 40 + i; var turn := i * .8; var tip := top * 1.34   # tip: 若い梢の先。幹は top で折れている
	_trunk(at, top, turn, i, wood)
	for j in 6:   # 根。幹のひだの続きから、地面へ潜る
		var a := turn + j * TAU / 6; var d := Vector3(cos(a), 0, sin(a)); var s := d.cross(Vector3.UP) * r.randf_range(-2, 2); var out := 11.5 + 2.5 * sin(i + j * 1.9)
		var knee := at + d * 7.4 + s * .5; var end := at + d * out + s; knee.y = minf(at.y, land.call(knee)) - .9; end.y = minf(at.y, land.call(end)) - 4   # 下り坂でも、先が宙に出ない
		var way := _curve([at + d * 1.6 + Vector3.UP * 4.0, at + d * 4.4 + Vector3.UP * .9, knee, end], [1.5, 1.7, 1.4, .7]); Flora.tube(wood, way[0], way[1], 8)
	for j in BIG:   # 人が乗れる太い枝。幹を巡りながら上がる
		var a := j * 2.4 + i; var y := lerpf(9, top * .5, j / (BIG - 1.0)); _limb(i, at, y, wide(y, top), Vector3(cos(a), 0, sin(a)), r.randf_range(8.5, 11.5), r.randf_range(.5, .7), .16, y / tip, r, wood, near, far)
	var n := 84
	for j in n:   # 樹冠の枝。高さも長さも向きも不ぞろいで、段にならない
		var y := lerpf(top * .38, top - 1.2, pow((j + r.randf()) / n, .9)); var a := j * 2.4 + r.randfn() * .6; var k := y / tip; _limb(i, at, y, wide(y, top), Vector3(cos(a), 0, sin(a)), _reach(k) * r.randf_range(.7, 1.12), lerpf(.34, .13, k), lerpf(-.22, .30, k) + r.randfn() * .16, k, r, twigs, near, far)
	var a0 := turn + 2.0; var d0 := Vector3(cos(a0), 0, sin(a0)); var foot := at + d0 * wide(top, top) * .75 + Vector3.UP * (top - 3)   # 折れ口の脇から立ち上がって、いまの木の先になった若い梢。反対側の眺めはあく
	var up := Flora.smooth([foot, foot + d0 * .9 + Vector3.UP * 1.6, foot + d0 * 1.5 + Vector3.UP * (tip - top) * .45, foot + d0 * 1.0 + Vector3.UP * (tip - top + 3)], [.42, .32, .19, .02]); Flora.tube(lead, [at + Vector3.UP * (top - 12)] + up[0], [.42] + up[1], 9, .15, 0, 2)   # これも幹の芯から
	for j in 30:
		var u := lerpf(.17, .98, (j + r.randf()) / 30); var o: Vector3 = up[0][int(u * 12)].lerp(up[0][int(u * 12) + 1], fmod(u * 12, 1)); var a := a0 + j * 2.4 + r.randfn() * .5; var k := (o.y - at.y) / tip; var low := o.y - at.y < top + 4.5   # 頂に立つ人の頭のまわりの枝は、遠くの房だけに描く
		_limb(i, o - Vector3.UP * (o.y - at.y), o.y - at.y, .12, Vector3(cos(a), 0, sin(a)), _reach(k) * r.randf_range(.6, 1.1), lerpf(.09, .03, u), .18 + r.randfn() * .15, k, r, _begin() if low else twigs, [] if low else near, far)
	for j in 7:   # 梢の先。向きも長さも不ぞろいな小さな房で、十字に開いて見えない
		var a := j * 2.4 + r.randfn() * .4; var out := Vector3(cos(a), r.randf_range(.2, 2.2), sin(a)).normalized(); var s := r.randf_range(.7, 1.5); var flat := out.cross(Vector3.UP.rotated(out, r.randf_range(-1.4, 1.4))).normalized()
		far.append([up[0][-1] - Vector3.UP * r.randf_range(.1, 1.3) + out * s * .6, out * s, flat * s * .8, Vector3.UP, Color(1, r.randf_range(.75, 1), .5)])

# 樹冠の太さ。細長い円すい
static func _reach(k: float) -> float: return lerpf(13.0, 1.0, pow(clampf((k - .3) / .7, 0, 1), 1.1)) * lerpf(.55, 1, smoothstep(.26, .4, k))

# 一本の枝と、その葉。wide_: 幹の太さ / k: 木の中での高さ
static func _limb(tree: int, at: Vector3, y: float, wide_: float, d: Vector3, L: float, w: float, rise: float, k: float, r: RandomNumberGenerator, st: SurfaceTool, near: Array, far: Array) -> void:
	var big := w >= .5; var from := at + Vector3.UP * y + d * wide_ * .55; var side := d.cross(Vector3.UP) * r.randfn() * L * .1
	var bend := [from - Vector3.UP * w * .6, from + d * (wide_ * .45 + w * .8) + Vector3.UP * L * rise * .1, from + d * L * .55 + side + Vector3.UP * L * rise * .6, from + d * L + side * 2 + Vector3.UP * L * (rise + .06)]; limbs.append([tree, w, [from - d * wide_ * .45] + bend])
	var way := _curve(bend, [w * 1.35, w * 1.1, w * .72, w * .16]); Flora.tube(st, [from - d * wide_ * .45] + way[0], [way[1][0]] + way[1], 8 if big else 4)   # 付け根は、幹へ溶け込むように太る。幹の芯から始めて、技で幹がえぐれても宙に浮かない
	if big: for i in way[0].size() - 1: for q in 4: _core.append(way[0][i].lerp(way[0][i + 1], q / 4.0))
	_sprays(way[0], L, .3 if big else .15, k, at, r, near)
	var x := d.cross(Vector3.UP)
	for u in ([.5, .85] if big else [.35, .9]):   # 遠くの房。枝先は垂れ、樹冠の奥は暗い
		var o: Vector3 = way[0][int(u * (way[0].size() - 1))]
		for t in (3 if big else 2):   # 屋根のように傾けて重ね、横からも上からも透けない。まばらな太い枝は、短い房を不ぞろいな向きに
			var out: Vector3 = (d * r.randf_range(.3, 1.0) + x * [-.5, .5, 0.0][t] + Vector3.UP * r.randf_range(-.5, .05)).normalized(); var s := (L * .27 + .7) * r.randf_range(.95, 1.35) * (.7 if big else 1.0); var flat: Vector3 = out.cross(Vector3.UP.rotated(out, [.9, -.9, 0.0][t] + r.randfn() * (.5 if big else .25))).normalized()
			far.append([o + out * s * .45, out * s, flat * s * .8, (d + Vector3.UP * .55).normalized(), Color(1, clampf(.3 + u * .7 + r.randf_range(-.12, .1), .1, 1), .5)])

# 枝に沿って両側へ平たく広がり、先が垂れる葉の小枝。bare: 付け根から、葉のない割合 / k: 木の中での高さ (上ほど細かい。頂に立つ人の目の前に来る)
static func _sprays(way: Array, L: float, bare: float, k: float, mid: Vector3, r: RandomNumberGenerator, cards: Array) -> void:
	var size := lerpf(1.7, .5, clampf(k / .8, 0, 1)); var n := int(L * (1 - bare) / size * 3.2) + 2
	for q in n:
		var u := lerpf(bare, 1, (q + r.randf()) / n); var f := u * (way.size() - 1); var o: Vector3 = way[int(f)].lerp(way[mini(int(f) + 1, way.size() - 1)], fmod(f, 1)); var d: Vector3 = (way[-1] - way[0]).normalized(); var side := d.cross(Vector3.UP).normalized() * (1 if q & 1 else -1)
		var out := (d * lerpf(.45, 1.3, u) + side * lerpf(1.1, .45, u) + Vector3.UP * r.randf_range(-.55, .12)).normalized(); var s := size * r.randf_range(.75, 1.25); var flat := out.cross(Vector3.UP.rotated(out, r.randfn() * .45 + (1.2 if q % 3 == 0 else 0.0))).normalized()   # 三枚に一枚は立てて、横から見ても薄い層にならない
		var n0 := (flat.cross(out) * signf(flat.cross(out).y) + (o - mid).slide(Vector3.UP).normalized() * .5 + Vector3.UP * .2).normalized()
		cards.append([o + out * s * .94, out * s, flat * s, n0, Color(0, clampf(.35 + .6 * u + r.randf_range(-.12, .12), 0, 1), 1)])

# 葉の板。flora.gd の _cards と同じ持たせ方で、絵のまわりの透ける余白 (needle.png の35%、needles.png の15%) を切り落とす。塗る広さがそのまま重さになる
static func _cards(list: Array, ma: Material) -> Array:
	var st := _begin(); var a := Vector2(-.98, -.8); var b := Vector2(.87, .71)
	for k in list.size():
		var c: Array = list[k]; st.set_color(c[4]); st.set_normal(c[3])
		for q in [a, b, Vector2(b.x, a.y), a, Vector2(a.x, b.y), b]: st.set_uv(q * .498 + Vector2(.5 + k % 2, .5 + k / 2 % 2)); st.add_vertex(c[0] + c[1] * q.x + c[2] * q.y)
	return [st.commit(), Transform3D(), ma]

static func _curve(pts: Array, rad: Array) -> Array: return Flora.smooth(pts, rad).map(func(q): return q.slice(0, q.size(), 2))   # 遠くからも見る数の多い枝なので、輪は半分に

static func wide(y: float, top: float) -> float: return lerpf(3.5, 1.15, pow(clampf(y / top, 0, 1), .85)) + 1.5 * exp(-maxf(y, 0) / 4)

static func _trunk(at: Vector3, top: float, turn: float, sd: int, st: SurfaceTool) -> void:
	const SEG := 32
	var n := FastNoiseLite.new(); n.seed = sd; n.frequency = 1; n.fractal_octaves = 2; var ys := RINGS.duplicate(); var up := 12
	for j in range(1, up + 1): ys.append(lerpf(8, top - 1.2, j / float(up)))
	var rings := []; var mids := []
	for y: float in ys: rings.append([y, 1.0, 0.0])
	rings.append_array([[top - .5, .95, .25], [top - .1, .66, .32], [top - .5, .4, .15], [top - .55, .02, 0.0]])   # 折れ口: 外の皮はささくれて立ち、中は朽ちてくぼむ。[高さ, 太さの割合, ささくれ]
	for i in int(top * 2) - 4: var y := i * .5; var turn_ := i * 2.4; _core.append_array([at + Vector3.UP * y, at + Vector3.UP * y + Vector3(cos(turn_), 0, sin(turn_)) * wide(y, top) * .25])   # 芯と、そのまわり
	var pos := []; var along := []
	for q in rings:
		var y: float = q[0]; var ring := []; var lean := Vector3(sin(y * .05 + sd), 0, cos(y * .043 + sd * 2)) * minf(maxf(y, 0) * .01, .15); mids.append(at + lean + Vector3.UP * y)
		for k in SEG:
			var a := k * TAU / SEG; var d := Vector3(cos(a), 0, sin(a)); var g := n.get_noise_3d(d.x * 4.5, y * .022, d.z * 4.5)   # 縦に長く続く溝
			var w: float = wide(y, top) * q[1] * (1 + .17 * exp(-maxf(y, 0) / 7) * cos(6 * (a - turn)) + .13 * g - .10 * pow(1 - minf(absf(g) * 4, 1), 2))
			ring.append(mids[-1] + d * w + Vector3.UP * q[2] * (sin(k * 2.7) * .5 + sin(k * 4.9 + sd) * .5))
		pos.append(ring); along.append(range(SEG).map(func(k): return along[-1][k] + ring[k].distance_to(pos[-2][k]) if pos.size() > 1 else 0.0))
	for i in rings.size() - 1: for k in SEG:
		for v in [[i, k], [i, k + 1], [i + 1, k], [i, k + 1], [i + 1, k + 1], [i + 1, k]]:   # 表は時計回り
			var p: Vector3 = pos[v[0]][v[1] % SEG]; st.set_color(Color(minf(p.distance_to(mids[v[0]]) / 2 * COARSE, 1), .8, 0, 13 / 16.0)); st.set_uv2(Vector2(v[1] * TAU / SEG, along[v[0]][v[1] % SEG] * COARSE)); st.add_vertex(p)   # flora.gd の tube と同じ持たせ方。溝は COARSE の分だけ太く長い
