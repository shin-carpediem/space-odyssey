class_name Grove
# 巨木の森 (redwoods.gd) に技が当たった時の、枝の落ち方。欠け (breakage.gd) のまわりの枝が付け根から折れ、折れ残りに明るい木の色がのぞき、太いものから順に根もとへ横たわる。先の方の枝がほとんど落ちた木は、若い梢も倒れる。
# どの枝が落ちているかは、いまの欠けだけで決まる。記録は増えず、前のセーブでも、欠けが戻る途中でも、いつも幹の姿と合う。
# shear は裏の糸で走るので、型については cut.gd のはじめを参照

const REACH := 3.4           # 欠けの半径に対する、枝の落ちる広さ
const LIE := 7               # 一本の木の根もとに横たわる枝の数
const YOUNG := .1            # これより細い枝は、若い梢の枝
const BARE := .6             # 梢の足もとの枝が、この割合を超えて落ちたら、若い梢も倒れる
const FALL := 1.5            # 落ちきるまでの秒

# 枝の番号は _limbs の並び。負の番号 -1 - 木 は、その木の若い梢ひとまとまり
var _tops: Array[PackedVector3Array] = []   # 木ごとの若い梢: [幹の芯で折れ口の高さ, 梢の足もと, 梢の先]
var node: MeshInstance3D; var at: Transform3D; var ground: Callable   # ground: その向きの地面の、星の中心からの距離
var _limbs: Array; var _whole: Array[Mesh] = []; var _kids: Array[MeshInstance3D] = []; var _arrays := []   # 枝の軸 / 無傷の枝葉と、それを見せる節 / 節ごとの、面ごとの [頂点などの配列, 三角ごとの付け根]
var wood: Array; var bark: Material   # 無傷の幹の形と材質
var _shown := {}; var _bed: MeshInstance3D; var _stem := []; var _ways := {}   # いま落ちている枝 / 横たわる枝 / 節ごとの、いま見せている落ちた枝の印

func _init(n: MeshInstance3D, land: Callable) -> void:
	node = n; at = n.transform; ground = land; _limbs = Redwoods.limbs
	for c in n.get_children(): if c is MeshInstance3D: _kids.append(c); _whole.append(c.mesh)
	for q: Array in _limbs:
		var t: int = q[0]; var w: float = q[1]; var p: Vector3 = q[2][0]
		if t >= _tops.size(): _tops.append(PackedVector3Array([p, Vector3.INF, p]))
		if w >= YOUNG: _tops[t][0] = _tops[t][0] if p.y + 1.4 < _tops[t][0].y else p + Vector3.UP * 1.4
		else:
			if p.y < _tops[t][1].y: _tops[t][1] = p
			if p.y > _tops[t][2].y: _tops[t][2] = p
func _of(i: int) -> int: return -1 - i if i < 0 else _limbs[i][0]
func _wide(i: int) -> float: return .42 if i < 0 else _limbs[i][1]
func _way(i: int) -> PackedVector3Array: return _limbs[i][2] if i >= 0 else PackedVector3Array([_tops[-1 - i][0], _tops[-1 - i][1], _tops[-1 - i][1].lerp(_tops[-1 - i][2], .3), _tops[-1 - i][1].lerp(_tops[-1 - i][2], .5), _tops[-1 - i][2]])
# 点が、木 t の若い梢のものか。折れ口の脇の足もとから上の、幹のまわり
func _young(t: int, p: Vector3) -> bool: var o := _tops[t][0]; return p.y > o.y - 3 and Vector2(p.x - o.x, p.z - o.z).length() < 7.5

# 裏の糸で: 欠け [中心, 半径] (物の座標) から、落ちる枝を決め、幹の部品と枝葉を作り直す。[部品, 枝葉の差し替え {節の番号: 面の配列}, 落ちている枝 {番号: 横たわる置き場所か null}]
func shear(parts: Array, bites: Array) -> Array:
	var lost := {}; var trees := {}
	for i in _limbs.size():
		var way: PackedVector3Array = _limbs[i][2]; var root := way[1]
		for b: Array in bites:
			var mid: Vector3 = b[0]; var r: float = b[1]
			if root.distance_to(mid) < r * REACH: lost[i] = null; var t: int = _limbs[i][0]; var had: Array = trees.get_or_add(t, []); had.append(i); break
	for t: int in trees: _topple(t, lost, trees[t])
	var out := []
	for q: Array in parts: out.append([_bare(q[0], lost)] + q.slice(1))
	if not lost.is_empty(): out.append_array(_stubs(lost, bites))
	for t: int in trees: _lay(trees[t], lost)
	var crowns := {}; var marks := {}
	for k in _kids.size():
		var mine := PackedInt32Array()
		for i: int in lost: if (k == _kids.size() - 1 or floori(k / 3.0) == _of(i)) if k != _kids.size() - 2 else i < 0: mine.append(i)
		marks[k] = mine
		var had: PackedInt32Array = _ways.get(k, PackedInt32Array())
		if had == mine: continue
		crowns[k] = [] if mine.is_empty() else _trim(k, mine)
	return [out, crowns, lost, _pieces(lost), marks]

# 表の糸で: 出来た形を見せる。made が空なら無傷に戻す
func show(made: Array, struck: bool) -> void:
	if made.is_empty() and _shown.is_empty(): return
	if made.is_empty(): made = [[], {}, {}, [], {}]; for k in _kids.size(): _kids[k].mesh = _whole[k]
	_ways = made[4]; var crowns: Dictionary = made[1]
	for k: int in crowns:
		if crowns[k].is_empty(): _kids[k].mesh = _whole[k]; continue
		var m := ArrayMesh.new(); for i in crowns[k].size(): m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, crowns[k][i]); m.surface_set_material(i, _whole[k].surface_get_material(i))
		_kids[k].mesh = m
	var fresh: Array = made[3].filter(func(q): return struck and not _shown.has(q[0])); _shown = made[2]
	if _bed == null: _bed = MeshInstance3D.new(); node.add_child(_bed)
	var rest := func(list: Array) -> void: _bed.mesh = _heap(list)
	rest.call(made[3].filter(func(q): return not q in fresh))
	if fresh.is_empty(): return
	var t := node.create_tween().set_parallel(); var kin := []
	for q in fresh:
		var o := MeshInstance3D.new(); o.mesh = _heap([[q[0], q[1], q[2], Transform3D()]]); node.add_child(o); kin.append(o); var to: Transform3D = q[3]; var mid := _way(q[0])[3]; var late := fposmod(q[0] * .37, .35)
		t.tween_method(func(k: float) -> void: var turn := Quaternion.IDENTITY.slerp(to.basis.get_rotation_quaternion(), smoothstep(0.0, 1.0, k)); o.transform = Transform3D(Basis(turn), mid.lerp(to * mid, k) - turn * mid), 0.0, 1.0, FALL - late).set_delay(late).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	var all: Array = made[3]
	t.chain().tween_callback(func() -> void:
		for o in kin: o.queue_free()
		if _shown == made[2]: rest.call(all))
func _heap(list: Array) -> ArrayMesh:   # 枝 [番号, 木の配列, 葉の配列, 置き場所] を一つの形に
	if list.is_empty(): return null
	var m := ArrayMesh.new()
	for s in 2:
		var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for q in list:
			if q[1 + s].is_empty(): continue
			var one := ArrayMesh.new(); one.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, q[1 + s]); st.append_from(one, 0, q[3])
		st.set_material(_whole[0].surface_get_material(s)); st.commit(m)
	return m

# 表の糸で: 枝葉の形を、一度に一つ読む。画面の部品からの読み戻しは、裏の糸ではできず、まとめると止まる。近くの葉は重いので、作り置きのバイトから、裏の糸で作る。all: 残りを全部
func read(all := false) -> void:
	while _arrays.size() < _whole.size():
		var m := _whole[_arrays.size()]; var faces := []
		for s in m.get_surface_count():
			if s == 1: faces.append([]); continue
			var a := m.surface_get_arrays(s); faces.append([a])
			if not a[Mesh.ARRAY_INDEX] is PackedInt32Array: a[Mesh.ARRAY_INDEX] = PackedInt32Array(range(a[Mesh.ARRAY_VERTEX].size()))
		_arrays.append(faces)
		if not all: return
# --- 裏の糸の仕事 ---
# 折れ口に近い枝がほとんど落ちた木は、若い梢も倒す。細い棒の先に、梢だけが浮いて残らない
func _topple(t: int, lost: Dictionary, had: Array) -> void:
	var near := PackedInt32Array(); var gone := 0; var top := _tops[t][0].y
	for i in _limbs.size():
		var way: PackedVector3Array = _limbs[i][2]
		if _of(i) == t and _wide(i) >= YOUNG and way[0].y > top - 9: near.append(i); gone += int(lost.has(i))
	if gone < near.size() * BARE: return
	for i in _limbs.size():   # 梢の枝は梢と一緒に落ちる。折れ口のすぐ下に残った枝も折れる
		if _of(i) != t: continue
		var way: PackedVector3Array = _limbs[i][2]
		if _wide(i) < YOUNG: lost.erase(i); had.erase(i)
		elif way[0].y > top - 4 and not lost.has(i): lost[i] = null; had.append(i)
	lost[-1 - t] = null; had.append(-1 - t)
func _face(k: int, s: int) -> Array:   # [頂点などの配列, 三角ごとの付け根]。使う時に一度だけ作る
	var f: Array = _arrays[k][s]
	if f.is_empty(): f.append(Redwoods.unfold(_whole[k].get_meta("leaves")))
	if f.size() < 2: f.append(_roots(f[0], .94 if s == 1 else .45 / 1.3 if k == _whole.size() - 1 else .45))
	return f
# 三角ごとの、枝に付く所。葉の板は、絵の場所から板の付け根へさかのぼる。木の三角は、その真ん中
static func _roots(a: Array, back: float) -> PackedVector3Array:
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]; var out := PackedVector3Array(); out.resize(floori(idx.size() / 3.0)); var card := a[Mesh.ARRAY_TEX_UV] is PackedVector2Array and not a[Mesh.ARRAY_TEX_UV2] is PackedVector2Array; var uv := PackedVector2Array()
	if card: uv = a[Mesh.ARRAY_TEX_UV]
	for t in out.size():
		var i := idx[t * 3]; var j := idx[t * 3 + 1]; var k := idx[t * 3 + 2]; var p := v[i]
		if not card: out[t] = (p + v[j] + v[k]) / 3.0; continue
		var x := uv[j] - uv[i]; var y := uv[k] - uv[i]; var to := uv[i].floor() + Vector2(.5 - back * .498, .5) - uv[i]; var w := x.cross(y)
		out[t] = p + (v[j] - p) * (to.cross(y) / w) + (v[k] - p) * (x.cross(to) / w) if absf(w) > 1e-6 else p
	return out
# 点が、枝の軸から far より近いか
static func _on(way: PackedVector3Array, p: Vector3, far: float) -> bool:
	for i in way.size() - 1: if Geometry3D.get_closest_point_to_segment(p, way[i], way[i + 1]).distance_to(p) < far: return true
	return false
static func _box(way: PackedVector3Array, far: float) -> AABB:
	var b := AABB(way[0], Vector3.ZERO)
	for p in way: b = b.expand(p)
	return b.grow(far)
func _far(i: int, card: bool) -> float: var w: float = _limbs[i][1]; return .1 if card else w * 1.5 + .03
func _trim(k: int, gone: PackedInt32Array) -> Array:   # 落ちた枝の分の三角を除く
	var out := []
	for s: int in _arrays[k].size():
		var f := _face(k, s); var a: Array = f[0]; var at: PackedVector3Array = f[1]; var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]; var keep := PackedInt32Array(); var drop := _held(at, gone, not a[Mesh.ARRAY_TEX_UV2] is PackedVector2Array)
		for t in at.size(): if drop[t] < 0: keep.append(idx[t * 3]); keep.append(idx[t * 3 + 1]); keep.append(idx[t * 3 + 2])
		var b := a.duplicate(); b[Mesh.ARRAY_INDEX] = keep; out.append(b)
	return out
func _held(at: PackedVector3Array, limbs: PackedInt32Array, card: bool) -> PackedInt32Array:   # 三角ごとの、付いている枝の番号。若い梢は枝の数、なければ -1
	var out := PackedInt32Array(); out.resize(at.size())
	for t in at.size(): out[t] = -1   # fill は Planet にも同じ名があり、型の検査がそちらまでたどる
	for i in limbs:
		if i < 0:
			for t in at.size(): if _young(-1 - i, at[t]): out[t] = _limbs.size()
			continue
		var way: PackedVector3Array = _limbs[i][2]; var far := _far(i, card); var box := _box(way, far)
		for t in at.size(): if out[t] < 0 and box.has_point(at[t]) and _on(way, at[t], far): out[t] = i
	return out
# 幹の面から、落ちた太い枝を、つながった形ごと除く。幹そのものは、軸から離れた点があるので残る
func _bare(a: Array, lost: Dictionary) -> Array:
	var thick := PackedInt32Array()
	for i: int in lost: if _wide(i) >= .5: thick.append(i)
	if thick.is_empty(): return a
	var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]; var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var clump := Cut.Solid._clumps(a); var keep := PackedInt32Array(); var where := {}
	for n in v.size():   # かたまりごとの、すべての点が乗っている枝
		var c := clump[n]; var on: int = where.get(c, -2)
		if on == -1: continue
		if on >= 0: var w0: float = _limbs[on][1]; if _on(_limbs[on][2], v[n], w0 * 1.6 + .1): continue
		where[c] = -1
		if on == -2: for i in thick: var w: float = _limbs[i][1]; if _on(_limbs[i][2], v[n], w * 1.6 + .1): where[c] = i; break
	for t in range(0, idx.size(), 3): var on: int = where[clump[idx[t]]]; if on < 0: keep.append(idx[t]); keep.append(idx[t + 1]); keep.append(idx[t + 2])
	var b := a.duplicate(); b[Mesh.ARRAY_INDEX] = keep; return b
# 折れ残り。皮はささくれ、中は明るい木の色
func _stubs(lost: Dictionary, bites: Array) -> Array:
	var skin := _blank(); var core := _blank(); skin[Mesh.ARRAY_TEX_UV2] = PackedVector2Array()
	for i: int in lost:
		var w := _wide(i); var way := _way(i); var rough := 1.0; var foot := 1.35; var seg := 9 if w >= .5 else 5
		if i < 0:   # 梢の倒れた幹の先は、平らな切り口に見えないよう、太いささくれで囲む。先までえぐれていれば、囲む物がない
			var top := way[0]; w = 1.06; rough = 1.7; foot = .8; seg = 17; way = PackedVector3Array([top - Vector3.UP * 3, top - Vector3.UP * 1.5, top])
			if bites.any(func(b: Array) -> bool: var mid: Vector3 = b[0]; var r: float = b[1]; return mid.distance_to(top) < r + 1.5): continue
		var d := (way[2] - way[1]).normalized(); var end := way[1] + d * (w * 1.6 + .25); var tip := end - d * w * .35; var x := d.cross(Vector3(.21, .32, .93)).normalized(); var y := d.cross(x); var long := way[0].distance_to(end); var ring: Array[Vector3] = []; var out: Array[Vector3] = []
		for k in seg + 1: var a := posmod(k, seg) * TAU / seg; out.append(x * cos(a) + y * sin(a)); ring.append(end + out[k] * w * 1.15 + d * w * rough * (.55 * sin(posmod(k, seg) * 2.7 + i) + .45 * sin(posmod(k, seg) * 4.9 + i)))
		for k in seg:
			var face := (ring[k + 1] - ring[k]).cross(tip - ring[k]).normalized()
			if face.dot(d) < 0: face = -face
			var turn := out[k].cross(out[k + 1]).dot(d) > 0
			for e: int in ([0, 2, 1, 1, 2, 3] if turn else [0, 1, 2, 1, 3, 2]):   # 表は時計回り。1 と 3 は隣の筋、2 と 3 は折れ口の側
				var n := k + (e & 1); var far := e > 1
				skin[Mesh.ARRAY_VERTEX].append(ring[n] if far else way[0] + out[n] * w * foot); skin[Mesh.ARRAY_NORMAL].append(out[n]); skin[Mesh.ARRAY_COLOR].append(Color(minf(w / 2, 1), .8, 0, .25)); skin[Mesh.ARRAY_TEX_UV2].append(Vector2(n * TAU / seg, long * .3 if far else 0.0))
			for e: int in ([0, 2, 1] if turn else [0, 1, 2]): core[Mesh.ARRAY_VERTEX].append(tip if e == 2 else ring[k + e]); core[Mesh.ARRAY_NORMAL].append(face); core[Mesh.ARRAY_COLOR].append(Tear._ring(.1 if e == 2 else .95))
	for a: Array in [skin, core]: a[Mesh.ARRAY_INDEX] = PackedInt32Array(range(a[Mesh.ARRAY_VERTEX].size()))
	return [[skin, bark, bark], [core, Tear._split, Tear._split]]
static func _blank() -> Array: var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = PackedVector3Array(); a[Mesh.ARRAY_NORMAL] = PackedVector3Array(); a[Mesh.ARRAY_COLOR] = PackedColorArray(); return a
# 太い枝から順に、根もとのまわりへ横たえる置き場所を決める
func _lay(list: Array, lost: Dictionary) -> void:
	list.sort_custom(func(a: int, b: int) -> bool: return _wide(a) > _wide(b))
	for n in mini(list.size(), LIE):
		var i: int = list[n]; var w := _wide(i); var way := _way(i); var out := (way[1] - way[0]).slide(Vector3.UP).normalized().rotated(Vector3.UP, sin(i * 2.1) * .5); var along := out.rotated(Vector3.UP, (.7 + .5 * sin(i * 3.7)) * (1.0 if i & 1 else -1.0)); var L := way[1].distance_to(way[-1]); var land: Array[Vector3] = []
		for s: float in [0.0, 1.0]: var p := Vector3(way[0].x, 0, way[0].z) + out * (5.0 + 1.1 * n) + along * L * s; var far: float = ground.call((at * p).normalized()); land.append(at.affine_inverse() * ((at * p).normalized() * far))
		var y := (way[-1] - way[1]).normalized(); var z := (land[1] - land[0]).normalized(); var turn := Basis(Quaternion(y, z)); lost[i] = Transform3D(turn, land[0] + Vector3.UP * (w * 1.1 + .15) - turn * way[1])
# 横たわる枝の形: [番号, 木の配列, 葉の配列, 置き場所]
func _pieces(lost: Dictionary) -> Array:
	var out := []
	for i: int in lost:
		if not lost[i] is Transform3D: continue
		var one := PackedInt32Array([i]); var t := _of(i); var w := _wide(i); var leaf := _only(_face(t * 3, 1), one, true); var stem := []
		if i < 0: stem = _only(_face(_kids.size() - 2, 0), one, false)
		elif w < .5: stem = _only(_face(t * 3, 0), one, false)
		else:
			if _stem.is_empty(): _stem = [wood, _roots(wood, 0)]
			stem = _only(_stem, one, false)
		out.append([i, stem, leaf, lost[i]])
	return out
func _only(f: Array, one: PackedInt32Array, card: bool) -> Array:   # その枝の三角だけを、使う頂点だけで
	var a: Array = f[0]; var on := _held(f[1], one, card); var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]; var keep := PackedInt32Array()
	for t in on.size(): if on[t] >= 0: keep.append(idx[t * 3]); keep.append(idx[t * 3 + 1]); keep.append(idx[t * 3 + 2])
	if keep.is_empty(): return []
	var b := a.duplicate(); b[Mesh.ARRAY_INDEX] = keep; return Cut._spare([[b, null, null]])[0][0]
