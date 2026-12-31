class_name Cut
# 形を削る計算だけを受け持つ。角ばった塊をくり抜き、割れ口に中身の材質を張る。星も技も知らず、節にも触れないので、裏の糸で動かせる (read と mesh だけは表の糸で)。
# 裏の糸で走る所では、計算と比較の両側の型を決めておく。型のない計算を二本の糸が同時に初めて行うと、エンジンごと落ちる。配列から取った値は、型のある変数に受けてから使う
# 塊 (chunk) は、外を向いた面の並び。すべての面の内側が塊の中。面が一枚なら、その裏側の全部を切り落とす

const FRESH := 1.12          # 風にさらされていない割れ口は、表面よりこれだけ明るい。色合いは変えない
const INDEX: int = Mesh.ARRAY_INDEX; const NIL: int = TYPE_NIL   # 列挙のままでは、比べるときに型が決まらない

# もとの形。中身の詰まった所を尋ねる
class Solid:
	# 歩いて入れる空洞のある形 (grotto.gd)。道 [中心, 半径] のまわりの割れ口は、外の面ではなく、中の壁の中身にする
	var hollow: Array[Vector4] = []; var lining: Material
	func lined(p: Vector3) -> bool:
		for i in hollow.size() - 1:
			var a := Vector3(hollow[i].x, hollow[i].y, hollow[i].z); var b := Vector3(hollow[i + 1].x, hollow[i + 1].y, hollow[i + 1].z)
			if Geometry3D.get_closest_point_to_segment(p, a, b).distance_to(p) < maxf(hollow[i].w, hollow[i + 1].w): return true
		return false
	var parts := []          # [頂点などの配列, 材質, 中身の材質 (null なら葉や水のような、中身のない板)]
	var box: AABB; var smooth := false; var soft := false   # smooth: 水晶。割れ口は、凹凸のない大きな平らな面 / soft: 砂。割れ口は、丸くなめらかなくぼみ
	var cover := PackedVector3Array(); var _veil: TriangleMesh   # 前にかかる水の幕や、水面の三角形。その裏の割れ口は、外から見えない
	var bed := PackedVector3Array()   # 抜いてはいけない点。上を流れる水を支える、川底の岩の中と、土手にもぐった水の端。森では、幹と太い枝の芯 (redwoods.gd)。抜けると、上だけが宙に残る
	var steps := false        # 段のある崖 (滝) と、溶岩の土手の盛り上がる山。割れ口のふちを細かく割らないと、段のへこみをまたいで、とげのように外へ出る
	var tufts := {}          # 塊ごと落ちる緑 (材質 -> 頂点ごとの塊の番号)。岩のようには割れない
	var way := Vector3(.0137, 1, .0071).normalized()   # inside が進む向き。閉じた部品だけの物 (形の meta "closed") は、くぐる面がいちばん少ない向きを選ぶ。板を積み重ねた物を真上へ調べると、何倍も遅い
	var closed := false
	func scope() -> AABB: return box   # 割れ口を探すのは、この中だけ
	var _faces := PackedVector3Array(); var _part := PackedInt32Array(); var _tri: TriangleMesh; var _lock := Mutex.new()
	func mold() -> void:   # 重いので裏の糸で。一度だけ。同じ形の物が同時に頼んでも、作るのは一人
		_lock.lock()
		if not _tri is TriangleMesh: _build()
		_lock.unlock()
	func _build() -> void:
		for k in parts.size():
			if not parts[k][2] is Material: continue
			var v: PackedVector3Array = parts[k][0][Mesh.ARRAY_VERTEX]; var idx: PackedInt32Array = parts[k][0][Mesh.ARRAY_INDEX]; var was := _part.size()
			for i in idx: _faces.append(v[i])
			_part.resize(floori(_faces.size() / 3.0)); for i in range(was, _part.size()): _part[i] = k
		_part_ways()
		if not cover.is_empty(): _veil = TriangleMesh.new(); _veil.create_from_faces(cover)
		for q: Array in parts: if tufts.has(q[1]): tufts[q[1]] = _clumps(q[0])
		var tri := TriangleMesh.new()
		if not _faces.is_empty(): tri.create_from_faces(_faces)
		var seen := {}
		for i in range(0, cover.size() if not _faces.is_empty() else 0, 3):
			if absf((cover[i + 1] - cover[i]).cross(cover[i + 2] - cover[i]).normalized().y) <= .7: continue
			for c: Vector3 in [cover[i], cover[i + 1], cover[i + 2], (cover[i] + cover[i + 1] + cover[i + 2]) / 3.0]:   # 土手にもぐった水の端そのものも。土手だけが欠けると、もぐっていた水の面が宙に出る
				var key := Vector3i((c * 10).round())
				if not seen.has(key): seen[key] = true; bed.append(c); bed.append(c + Vector3.DOWN * 1.5)
		_tri = tri   # 出来上がってから見せる
		if closed: _quicken()
	func _quicken() -> void:
		var rng := RandomNumberGenerator.new(); rng.seed = 1; var at := PackedVector3Array(); var best := INF; var pick := way
		for i in 60: var f := floori(rng.randf() * (_faces.size() / 3.0 - 1)) * 3; at.append((_faces[f] + _faces[f + 1] + _faces[f + 2]) / 3)
		for d: Vector3 in [way, Vector3(way.y, way.x, way.z), Vector3(way.x, way.z, way.y)]:
			var many: Array[float] = [0.0]
			for p in at: walk(p, d, func(_at: Vector3, _n: Vector3, _way: int, _part: int) -> bool: many[0] += 1; return false)
			if many[0] < best: best = many[0]; pick = d
		way = pick
	# つながった三角形に、同じ番号を付ける。同じ所の頂点は、つながっているとみなす
	static func _clumps(a: Array) -> PackedInt32Array:
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]; var to := PackedInt32Array(); to.resize(v.size()); var at := {}
		var root := func(i: int) -> int:
			while to[i] != i: to[i] = to[to[i]]; i = to[i]
			return i
		for i in v.size(): var key := Vector3i((v[i] * 100).round()); to[i] = at.get_or_add(key, i)
		for t in range(0, idx.size(), 3): var a0: int = root.call(idx[t]); for k in [1, 2]: var m: int = k; var b0: int = root.call(idx[t + m]); to[b0] = a0
		for i in v.size(): to[i] = root.call(i)
		return to
	# p から n の向きと、その左右の斜め前の near の内に、水がかかっているか
	func veiled(p: Vector3, n: Vector3, near: float) -> bool:
		if not _veil is TriangleMesh: return false
		for turn: float in [0.0, -.7, .7]: if not _veil.intersect_segment(p, p + n.rotated(Vector3.UP, turn) * near).is_empty(): return true
		return false
	# ちょうど同じ所で重なる二枚の面 (壁の上端と、載った屋根の下など) は、walk が片方を飛ばして、中と外を取り違える。どの頂点も外へわずかにふくらませて、引き離す
	func _part_ways() -> void:
		var out := {}; var by := (box.size.length() * 1e-5 + 1e-5) * 4
		for i in range(0, _faces.size(), 3):
			var n := (_faces[i + 2] - _faces[i]).cross(_faces[i + 1] - _faces[i]).normalized()
			for k in 3: var was: Vector3 = out.get(_faces[i + k], Vector3.ZERO); out[_faces[i + k]] = was + n
		for i in _faces.size(): var way: Vector3 = out[_faces[i]]; _faces[i] += way.normalized() * by
	# from から dir へ進んで、面をくぐるたびに [所, 外向きの面の向き, 出るなら 1 入るなら -1, 部品の番号]。step が真を返したら止める
	func walk(from: Vector3, dir: Vector3, step: Callable) -> void:
		if _faces.is_empty(): return
		var gone := 0.0; var skip := box.size.length() * 1e-5 + 1e-5
		for i in 64:
			var hit := _tri.intersect_ray(from + dir * gone, dir)
			if hit.is_empty(): return
			var face: int = hit.face_index; var f := face * 3; var at: Vector3 = hit.position; var n := (_faces[f + 2] - _faces[f]).cross(_faces[f + 1] - _faces[f]).normalized()   # 表は時計回り
			if step.call(at, n, 1 if n.dot(dir) > 0 else -1, _part[face]): return
			gone = from.distance_to(at) + skip
	# p が詰まった所なら、その部品の番号。外なら -1。重なり合った部品や、底の抜けた形でも分かるよう、上へ向かって、出た回数と入った回数を比べる。
	# いくつもの部品が重なる所では、先に組んだ方 (岩に埋まった茂みではなく、岩)
	func inside(p: Vector3) -> int:
		if not box.grow(.001).has_point(p): return -1
		var sum: Array[int] = []; sum.resize(parts.size() + 1); var all := parts.size()   # 部品ごとの差。最後は全部の合計
		walk(p, way, func(_at: Vector3, _n: Vector3, way: int, part: int) -> bool:
			sum[part] += way; sum[all] += way
			return false)
		if sum[all] <= 0: return -1
		for i in all: if sum[i] > 0: return i
		return -1
	# 表面の点から、中へ何 m で向こう側へ抜けるか。底が抜けていれば INF。gap より狭いすき間は、詰まっているとみなす (束になった柱は、束の太さで測る)
	func thick(p: Vector3, inward: Vector3, gap := 0.0) -> float:
		var open: Array[int] = [1]; var out: Array[float] = [INF]; inward = (inward + Vector3(.0031, .0047, .0023)).normalized()   # 辺の真上を通ると、数えそこなう
		walk(p + inward * (box.size.length() * 1e-4), inward, func(at: Vector3, _n: Vector3, way: int, _part: int) -> bool:
			var far := p.distance_to(at)
			if open[0] <= 0 and way < 0 and far - out[0] > gap: return true
			open[0] -= way
			if open[0] <= 0: out[0] = far
			return open[0] <= 0 and gap <= 0)
		return out[0] if open[0] <= 0 else INF
	# from から to へ進んで、はじめに当たる表面 [所, 外向き]。なければ []
	func first_face(from: Vector3, to: Vector3) -> Array:
		var out := []; var far := from.distance_to(to)
		walk(from, (to - from).normalized(), func(at: Vector3, n: Vector3, way: int, _part: int) -> bool:
			if way >= 0 or from.distance_to(at) > far: return false
			out.assign([at, n]); return true)
		return out

# core(材質) が中身の材質を返す
static func read(m: Mesh, core: Callable) -> Solid:
	var s := Solid.new(); s.box = m.get_aabb()
	s.steps = m.has_meta("cover") or m.has_meta("lake"); s.closed = m.has_meta("closed"); s.bed.append_array(m.get_meta("core", PackedVector3Array()))
	for w: Mesh in m.get_meta("cover", []): for i in w.get_surface_count(): s.cover.append_array(faces(w.surface_get_arrays(i)))
	for i in m.get_surface_count():
		var a := m.surface_get_arrays(i); var ma := m.surface_get_material(i); a[Mesh.ARRAY_TANGENT] = null
		if not a[Mesh.ARRAY_INDEX] is PackedInt32Array: a[Mesh.ARRAY_INDEX] = PackedInt32Array(range(a[Mesh.ARRAY_VERTEX].size()))
		var into: Variant = core.call(ma); s.parts.append([a, ma, into])
		if ma is Material and ma.has_meta("water"): s.cover.append_array(faces(a))
		if into is Material and into.has_meta("sand"): s.soft = true
		if ma is Material and ma.has_meta("gem"): s.smooth = true
		if into is ShaderMaterial and ma is ShaderMaterial and a[Mesh.ARRAY_COLOR] is PackedColorArray: _tone(into, ma, a[Mesh.ARRAY_COLOR], a[Mesh.ARRAY_VERTEX], s.box.position.y + s.box.size.y * .5)
	if m.has_meta("lining"): s.hollow.assign(m.get_meta("path")); s.lining = s.parts[m.get_meta("lining")][2]
	return s
static func faces(a: Array) -> PackedVector3Array:
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var out := PackedVector3Array()
	if not a[Mesh.ARRAY_INDEX] is PackedInt32Array: return v
	for i: int in a[Mesh.ARRAY_INDEX]: out.append(v[i])
	return out
# 色を頂点が持つ形では、割れ口の色も、その色の平均に合わせる
static func _tone(core: ShaderMaterial, skin: ShaderMaterial, of: PackedColorArray, at: PackedVector3Array, low: float) -> void:   # low: これより下は、地面の色に染まったすそ
	var got: Variant = skin.get_shader_parameter("vivid"); var own := false; if got is bool: own = got
	var done: bool = core.has_meta("toned")
	if done or not own: return
	var sum := Color(0, 0, 0); var step := maxi(floori(of.size() / 400.0), 1); var many := 0
	for i in range(0, of.size(), step): if of[i].a < .5 and at[i].y > low: sum += of[i]; many += 1   # a は雪
	if many > 0: core.set_meta("toned", true); core.set_shader_parameter("base", Color(sum.r, sum.g, sum.b) / many * (.8 if core.has_meta("deep") else FRESH))

static func mesh(parts: Array, keep := false) -> ArrayMesh:   # keep: 頂点を、立つ面 (footing.gd) が読めるように持たせる
	var out := ArrayMesh.new(); if keep: out.set_meta("parts", parts)
	for q in parts:
		if q[0][Mesh.ARRAY_INDEX].is_empty(): continue
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, q[0]); out.surface_set_material(out.get_surface_count() - 1, q[1])
	return out

# at を中心に、およそ半径 r の割れた塊。どの頂点も r より大きくは外へ出ない
static func chunk(at: Vector3, r: float, sd: int, sides := 18, low := .42) -> Array[Plane]:   # sides: 面の数 / low: いちばん深く落とす面の、中心からの割合。小さいほど、一枚の面が大きくなる
	var rng := RandomNumberGenerator.new(); rng.seed = sd; var out: Array[Plane] = []
	for i in sides:
		var y := 1 - (i + .5) * 2 / sides; var a := i * 2.399963 + fmod(sd, 7.0); var n := (Vector3(cos(a) * sqrt(1 - y * y), y, sin(a) * sqrt(1 - y * y)) + Vector3(rng.randfn(), rng.randfn(), rng.randfn()) * .14).normalized()
		out.append(Plane(n, n.dot(at) + r * minf(rng.randf_range(low, .92), .8)))
	return out
# 塊 c を囲む箱。solid の箱と交わらなければ、大きさ 0
static func bounds(c: Array[Plane], box: AABB) -> AABB:
	var lo := Vector3.INF; var hi := -Vector3.INF
	for i in c.size(): for p in _rim(c, i, box): lo = lo.min(p); hi = hi.max(p)
	return AABB(lo, hi - lo) if lo.x <= hi.x else AABB()
static func within(c: Array[Plane], p: Vector3, margin := 0.0) -> bool:
	for q in c: if q.distance_to(p) > margin: return false
	return true

# parts から塊 c をくり抜く。old は前に抜いた塊、solid は無傷の形、cell は割れ口の面の細かさ。戻り値は新しい parts
static func carve(parts: Array, solid: Solid, c: Array[Plane], old: Array, cell: float) -> Array:
	var rims: Array[PackedVector3Array] = []; var lo := Vector3.INF; var hi := -Vector3.INF
	for i in c.size(): rims.append(_rim(c, i, solid.box))
	for poly in rims: for p in poly: lo = lo.min(p); hi = hi.max(p)
	if c.size() < 8: lo = solid.box.position; hi = solid.box.end   # 閉じていない塊は、どこまでも続く
	var out := parts.map(func(q: Array) -> Array: return q if q[1] is Material and q[1].has_meta("water") else [_shed(q[0], solid.tufts[q[1]], c, lo, hi), q[1], q[2]] if solid.tufts.has(q[1]) else [_clip(q[0], c, lo, hi), q[1], q[2]] + q.slice(3))
	var caps := {}
	old = old.filter(func(o: Array[Plane]) -> bool: return not _apart(o, lo, hi))   # 離れた塊まで調べると、欠けが増えるほど遅くなる
	# 割れ口には凹凸があるので、塊が重なる所では、いまの形に尋ねる。新しい割れ口が、前の割れ口にぴったり届いて閉じる。すき間があくと向こうが見え、重ねると薄い面が穴へ突き出して、立つ面 (footing.gd) が岩の中と間違える
	var now: Solid = null if old.is_empty() or solid.smooth or solid.soft else _column(parts, solid, lo, hi)
	var room: Array[Plane] = []; var b := solid.scope().grow(cell * .5)
	for k in 3: var n := Vector3.ZERO; n[k] = 1; room.append(Plane(n, b.end[k])); room.append(Plane(-n, -b.position[k]))
	for i in c.size():
		for f in room: rims[i] = _within(rims[i], f)
		if rims[i].size() >= 3: _cap(caps, c, i, rims[i], old, solid, now, cell)
	for core: Material in caps:
		var v: PackedVector3Array = caps[core][0]; var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_NORMAL] = caps[core][1]; a[Mesh.ARRAY_COLOR] = caps[core][2]; a[Mesh.ARRAY_INDEX] = PackedInt32Array(range(v.size())); out.append([a, core, core, true])   # 四つ目は、割れ口の印
	return out

# 頂点の配列 src を、箱 all にかかる三角形と、そうでない三角形の番号に分ける
static func _split(src: Array, all: AABB) -> Array:
	var v: PackedVector3Array = src[Mesh.ARRAY_VERTEX]; var idx: PackedInt32Array = src[Mesh.ARRAY_INDEX]; var keep := PackedInt32Array(); var far := PackedInt32Array(); var lo := all.position; var hi := all.end
	for t in range(0, idx.size(), 3):
		var i := idx[t]; var j := idx[t + 1]; var k := idx[t + 2]; var a := v[i]; var b := v[j]; var c := v[k]
		if maxf(a.y, maxf(b.y, c.y)) < lo.y or minf(a.y, minf(b.y, c.y)) > hi.y or maxf(a.x, maxf(b.x, c.x)) < lo.x or minf(a.x, minf(b.x, c.x)) > hi.x or maxf(a.z, maxf(b.z, c.z)) < lo.z or minf(a.z, minf(b.z, c.z)) > hi.z: far.append(i); far.append(j); far.append(k)
		else: keep.append(i); keep.append(j); keep.append(k)
	var own := src.duplicate(); own[Mesh.ARRAY_INDEX] = keep; return [own, far]
# 削る前に、塊 all にかかりようのない三角形をよけておく。何万もの三角形を、塊ごとに調べないで済む。戻り値は [残した parts, よけた番号]。削ったら rejoin で戻す
static func aside(parts: Array, solid: Solid, all: Array[Array]) -> Array:
	var lo := Vector3.INF; var hi := -Vector3.INF; var near := []; var rest: Array[PackedInt32Array] = []
	for one: Array in all:
		var c: Array[Plane] = one; var b := bounds(c, solid.box)
		if b.size != Vector3.ZERO: lo = lo.min(b.position); hi = hi.max(b.end)
	for q: Array in parts:
		if solid.smooth or lo.x > hi.x or solid.tufts.has(q[1]): near.append(q); rest.append(PackedInt32Array()); continue
		var two := _split(q[0], _swept(solid, lo, hi)); near.append([two[0], q[1], q[2]] + q.slice(3)); rest.append(two[1])
	return [near, rest]
static func rejoin(parts: Array, rest: Array[PackedInt32Array]) -> void:   # 頂点の番号は変わらず、新しい割れ口は後ろに付くので、番号を足すだけでよい
	for i in rest.size():
		var q: Array = parts[i]; var src: Array = q[0]; var idx: PackedInt32Array = src[Mesh.ARRAY_INDEX]
		if not rest[i].is_empty(): src = src.duplicate(); idx.append_array(rest[i]); src[Mesh.ARRAY_INDEX] = idx; parts[i] = [src] + q.slice(1)

# 箱 lo〜hi の中の点を inside で調べる時に、通りうる所のすべて
static func _swept(solid: Solid, lo: Vector3, hi: Vector3) -> AABB:
	var b := AABB(lo, hi - lo); return b.merge(AABB(lo + solid.way * solid.box.size.length() * 1.2, hi - lo)).grow(.2)
# parts のうち、そこにかかる三角形だけの形。箱の中の点が詰まった所かを、早く調べる
static func _column(parts: Array, solid: Solid, lo: Vector3, hi: Vector3) -> Solid:
	var s := Solid.new(); s.box = solid.box; s.way = solid.way; var all := _swept(solid, lo, hi)
	for q: Array in parts:
		if not q[2] is Material: continue
		s.parts.append([_split(q[0], all)[0], q[1], q[2]])
	s.mold(); return s

# 塊 c にかかった緑を落とす。つながった塊の三分の一がかかれば、その塊ごと
static func _shed(src: Array, clump: PackedInt32Array, c: Array[Plane], lo: Vector3, hi: Vector3) -> Array:
	var idx: PackedInt32Array = src[Mesh.ARRAY_INDEX]; var v: PackedVector3Array = src[Mesh.ARRAY_VERTEX]; var keep := PackedInt32Array(); var box := AABB(lo, hi - lo)
	var hit := {}; var lost := {}; var all := {}   # かかった三角。塊ごとの、その数と全ての数
	for t in range(0, idx.size(), 3):
		var one := idx[t]; var k := clump[one]; var had: int = all.get(k, 0); all[k] = had + 1; var a0 := v[one]; var b0 := v[idx[t + 1]]; var c0 := v[idx[t + 2]]
		for p: Vector3 in [a0, b0, c0, (a0 + b0 + c0) / 3.0]:
			if box.has_point(p) and within(c, p): hit[t] = true; var was: int = lost.get(k, 0); lost[k] = was + 1; break
	if hit.is_empty(): return src
	for t in range(0, idx.size(), 3):
		var k := clump[idx[t]]; var some: int = lost.get(k, 0); var whole: int = all[k]
		if not hit.has(t) and some * 3 < whole: keep.append_array([idx[t], idx[t + 1], idx[t + 2]])
	var a := src.duplicate(); a[Mesh.ARRAY_INDEX] = keep; return a

# 塊 c が、lo から hi の箱と離れているか
static func _apart(c: Array[Plane], lo: Vector3, hi: Vector3) -> bool:
	for f in c:
		var n := f.normal; if n.dot(Vector3(lo.x if n.x > 0 else hi.x, lo.y if n.y > 0 else hi.y, lo.z if n.z > 0 else hi.z)) > f.d: return true
	return false

# 使われなくなった頂点を捨て、割れ口は同じ材質ごとに一つにまとめる (分けたままだと、欠けた数だけ描く回数が増える)。削り終えた形を見せる前に、裏の糸で
static func tidy(parts: Array) -> Array:
	var out := []; var caps := {}   # 中身の材質 -> 割れ口の頂点、向き、色、番号
	for q: Array in _spare(parts):
		if q.size() < 4: out.append(q); continue
		var ma: Material = q[1]; var src: Array = q[0]
		if not caps.has(ma): caps[ma] = [PackedVector3Array(), PackedVector3Array(), PackedColorArray(), PackedInt32Array()]
		var into: Array = caps[ma]; var v: PackedVector3Array = into[0]; var idx: PackedInt32Array = into[3]; var more: PackedInt32Array = src[Mesh.ARRAY_INDEX]; var first: int = v.size()
		for i in more: idx.append(first + i)
		into[0].append_array(src[Mesh.ARRAY_VERTEX]); into[1].append_array(src[Mesh.ARRAY_NORMAL]); into[2].append_array(src[Mesh.ARRAY_COLOR]); into[3] = idx
	for ma: Material in caps:
		var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = caps[ma][0]; a[Mesh.ARRAY_NORMAL] = caps[ma][1]; a[Mesh.ARRAY_COLOR] = caps[ma][2]; a[Mesh.ARRAY_INDEX] = caps[ma][3]; out.append([a, ma, ma, true])
	return out
static func _spare(parts: Array) -> Array:
	return parts.filter(func(q: Array) -> bool: var idx: PackedInt32Array = q[0][Mesh.ARRAY_INDEX]; return not idx.is_empty()).map(func(q: Array) -> Array:
		var src: Array = q[0]; var idx: PackedInt32Array = src[Mesh.ARRAY_INDEX]; var v: PackedVector3Array = src[Mesh.ARRAY_VERTEX]; var at := PackedInt32Array(); at.resize(v.size()); var used := PackedInt32Array(); var to := PackedInt32Array(); to.resize(idx.size())
		for n in at.size(): at[n] = -1   # fill は Planet にも同じ名があり、型の検査がそちらまでたどる
		for i in idx.size():
			var k := idx[i]
			if at[k] < 0: at[k] = used.size(); used.append(k)
			to[i] = at[k]
		if used.size() == at.size(): return q
		var a := src.duplicate(); a[Mesh.ARRAY_INDEX] = to
		for n in Mesh.ARRAY_MAX:
			if typeof(a[n]) == NIL or n == INDEX: continue
			var many: int = src[n].size()
			if many != at.size(): a[n] = null; continue
			var own = src[n].duplicate(); own.resize(used.size())
			for i in used.size(): own[i] = src[n][used[i]]
			a[n] = own
		return [a, q[1], q[2]] + q.slice(3))

# 割れた塊一つ。破片に使う。厚みがあり、面はでこぼこ。水晶は平らな面のまま
static func shard(sd: int, m: Material) -> ArrayMesh:
	var gem := m.has_meta("gem"); var a := _chip(sd, gem, m.has_meta("light") or m.has_meta("deep")).duplicate()
	if not gem:
		var got: Variant = m.get_shader_parameter("base") if m is ShaderMaterial else null; var base := Color.WHITE; if got is Color: base = got
		if m.has_meta("bare"): base = Color(0, 0, 0)
		var col: PackedColorArray = a[Mesh.ARRAY_COLOR].duplicate(); base.a = 0   # 写してから掛ける。そのまま掛けると、使い回す元の色が、作るたびに黒くなる
		for i in col.size(): col[i] *= base
		a[Mesh.ARRAY_COLOR] = col
	var out := ArrayMesh.new(); out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); out.surface_set_material(0, m); return out
# 形は、材質ごとに作り直さない。当たった瞬間に何種類も作ると、画面が止まる。色は白い岩としての濃淡
static var _chips := {}
static func _chip(sd: int, gem: bool, light: bool) -> Array:
	var key := "%d %s %s" % [sd, gem, light]
	if _chips.has(key): return _chips[key]
	var m := StandardMaterial3D.new(); if light: m.set_meta("light", true)
	var c := chunk(Vector3.ZERO, 1.0, sd); var rng := RandomNumberGenerator.new(); rng.seed = sd; var box := AABB(Vector3.ONE * -2, Vector3.ONE * 4); var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); st.set_smooth_group(-1)
	for i in c.size(): c[i].d = rng.randf_range(.72, 1.0)
	for i in c.size():
		var poly := _rim(c, i, box); var heap := []; var mid := Vector3.ZERO
		for p in poly: mid += p / poly.size()
		for k in poly.size(): heap.append([mid, poly[k], poly[posmod(k + 1, poly.size())]])
		while not heap.is_empty():
			var t: Array = heap.pop_back(); var e := 0
			for k in 3: if t[k].distance_to(t[(k + 1) % 3]) > t[e].distance_to(t[(e + 1) % 3]): e = k
			if not gem and t[e].distance_to(t[(e + 1) % 3]) > .55: var h: Vector3 = (t[e] + t[(e + 1) % 3]) / 2; heap.append([t[e], h, t[(e + 2) % 3]]); heap.append([h, t[(e + 1) % 3], t[(e + 2) % 3]]); continue
			for p: Vector3 in _facing(t[0], t[1], t[2], c[i].normal): st.set_color(_glint(c, i, p, box) if gem else _shade(p, .2, m)); st.add_vertex(p if gem else p * (1 - .2 * _bump(p, .15)))
	st.generate_normals(); _chips[key] = st.commit_to_arrays(); return _chips[key]

# --- 中の仕事 ---
static func _facing(a: Vector3, b: Vector3, c: Vector3, n: Vector3) -> Array: return [a, b, c] if (c - a).cross(b - a).dot(n) > 0 else [a, c, b]

# 塊の i 番目の面の、ふち
static func _rim(c: Array[Plane], i: int, box: AABB) -> PackedVector3Array:
	var n := c[i].normal; var u := n.cross(Vector3.UP if absf(n.y) < .9 else Vector3.RIGHT).normalized(); var w := n.cross(u); var o := c[i].project(box.get_center()); var s := box.size.length() * 1.5
	var poly := PackedVector3Array([o + u * s + w * s, o - u * s + w * s, o - u * s - w * s, o + u * s - w * s])
	for j in c.size():
		if j == i: continue
		poly = _within(poly, c[j])
		if poly.size() < 3: return PackedVector3Array()
	return poly

# 多角形のうち、面 f の内側
static func _within(poly: PackedVector3Array, f: Plane) -> PackedVector3Array:
	var next := PackedVector3Array()
	for k in poly.size():
		var a := poly[k]; var b := poly[posmod(k + 1, poly.size())]; var da := f.distance_to(a); var db := f.distance_to(b)
		if da <= 0: next.append(a)
		if (da <= 0) != (db <= 0): next.append(a.lerp(b, da / (da - db)))
	return next

# 三角形から塊の中を取り除く。塊にかからない三角形は、番号も頂点もそのまま
static func _clip(src: Array, c: Array[Plane], lo: Vector3, hi: Vector3) -> Array:
	var a := src.duplicate(); var idx: PackedInt32Array = src[Mesh.ARRAY_INDEX]; var v: PackedVector3Array = src[Mesh.ARRAY_VERTEX]; var keep := PackedInt32Array(); var own := false
	for t in range(0, idx.size(), 3):
		var i := idx[t]; var j := idx[t + 1]; var k := idx[t + 2]; var p := v[i]; var q := v[j]; var s := v[k]
		var whole := maxf(p.x, maxf(q.x, s.x)) < lo.x or minf(p.x, minf(q.x, s.x)) > hi.x or maxf(p.y, maxf(q.y, s.y)) < lo.y or minf(p.y, minf(q.y, s.y)) > hi.y or maxf(p.z, maxf(q.z, s.z)) < lo.z or minf(p.z, minf(q.z, s.z)) > hi.z
		if not whole: for f in c: if f.distance_to(p) >= 0 and f.distance_to(q) >= 0 and f.distance_to(s) >= 0: whole = true; break
		if whole: keep.append(i); keep.append(j); keep.append(k); continue
		if not own:   # はじめて切るときに、頂点の写しを作る
			own = true
			for n in Mesh.ARRAY_MAX: if typeof(a[n]) != NIL and n != INDEX: a[n] = a[n].duplicate()
			v = a[Mesh.ARRAY_VERTEX]
		var poly: Array[int] = [i, j, k]; var shed := []
		for f in c:
			v = a[Mesh.ARRAY_VERTEX]; var out: Array[int] = []; var within: Array[int] = []
			for n in poly.size():
				var g := poly[n]; var h := poly[posmod(n + 1, poly.size())]; var dg := f.distance_to(v[g]); var dh := f.distance_to(v[h])
				if dg >= 0: out.append(g)
				if dg <= 0: within.append(g)
				if dg * dh < 0: var m := _mix(a, g, h, dg / (dg - dh)); out.append(m); within.append(m)
			if out.size() >= 3: shed.append(out)
			poly = within
			if poly.size() < 3: break
		if poly.size() < 3: keep.append(i); keep.append(j); keep.append(k); continue   # 面の延長にかかっただけで、塊には触れていない
		for piece: Array in shed: for n in range(1, piece.size() - 1): keep.append(piece[0]); keep.append(piece[n]); keep.append(piece[n + 1])
	a[Mesh.ARRAY_INDEX] = keep; return a

static func _mix(a: Array, g: int, h: int, t: float) -> int:
	for n in Mesh.ARRAY_MAX:
		if typeof(a[n]) == NIL or n == INDEX: continue
		if a[n] is PackedVector3Array or a[n] is PackedVector2Array or a[n] is PackedColorArray: a[n].append(a[n][g].lerp(a[n][h], t))
		else: a[n] = null   # 骨や独自の値は、削る物には使っていない
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; return v.size() - 1

const FINE := 2              # 段のある崖で、もとの形のふちにかかる三角を、四つに割る回数
const SPLIT := [0, 3, 5, 3, 1, 4, 5, 4, 2, 3, 4, 5]   # 辺のまん中 3, 4, 5 を足した四つの三角
# 塊の i 番目の面のうち、もとの形の中にある所へ、割れ口を張る。caps: 中身の材質 -> [頂点, 向き, 色]
static func _cap(caps: Dictionary, c: Array[Plane], i: int, rim: PackedVector3Array, old: Array, solid: Solid, now: Solid, cell: float) -> void:
	var known := {}; var n := -c[i].normal; var mid := Vector3.ZERO
	for p in rim: mid += p / rim.size()
	var part := func(p: Vector3) -> int:
		var key := Vector3i((p / cell * 256).round())
		if known.has(key): return known[key]
		var deep := INF   # いちばん深く入っている前の塊の、面までの距離。負なら中
		for one: Array in old:
			var o: Array[Plane] = one; var far := -INF
			for f in o: far = maxf(far, f.distance_to(p))
			deep = minf(deep, far)
		var out := -1
		if deep > 0: out = solid.inside(p)
		elif now is Solid and deep > -cell * 3 and now.inside(p) >= 0: out = solid.inside(p)   # 前の割れ口の、出っぱりの中
		known[key] = out
		return known[key]
	var bump := {}   # 凹凸を付けた所。薄いふちで外へ出る所は、付けない。外へめくれた薄い三角に見える
	var place := func(p: Vector3) -> Vector3:
		if solid.smooth or solid.soft: return p
		var key := Vector3i((p / cell * 256).round())
		if not bump.has(key):
			var way := _rough(p, c, cell) - p; bump[key] = p
			for much: float in [1.0, .5, .25] if solid.steps else [1.0]: if solid.inside(p + way * much * (3.0 if solid.steps else 1.4)) >= 0: bump[key] = p + way * much; break
		return bump[key]
	var heap: Array[PackedVector3Array] = []
	for k in rim.size(): heap.append(PackedVector3Array([mid, rim[k], rim[posmod(k + 1, rim.size())]]))
	while not heap.is_empty():
		var t: PackedVector3Array = heap.pop_back(); var most := 0.0; var e := 0
		for k in 3: var d: float = t[k].distance_squared_to(t[posmod(k + 1, 3)]); if d > most: most = d; e = k
		if most > cell * cell:   # 長い辺をまん中で割る。隣の面とも同じ点で割れるので、すき間ができない
			var h := (t[e] + t[posmod(e + 1, 3)]) / 2; heap.append(PackedVector3Array([t[e], h, t[posmod(e + 2, 3)]])); heap.append(PackedVector3Array([h, t[posmod(e + 1, 3)], t[posmod(e + 2, 3)]])); continue
		var flip: bool = (t[2] - t[0]).cross(t[1] - t[0]).dot(n) < 0   # 表裏は、凹凸を付ける前の向きで決める
		var ids := PackedInt32Array(); var set := PackedVector3Array()   # set: 凹凸を付けた所。外の点は、そのまま
		for q in t:
			var id: int = part.call(q); var to := q
			if id >= 0: to = place.call(q)
			ids.append(id); set.append(to)
		var leaves: Array[Array] = [[t, set, ids, FINE if solid.steps else 0]]
		while not leaves.is_empty():
			var leaf: Array = leaves.pop_back(); t = leaf[0]; set = leaf[1]; ids = leaf[2]; var left: int = leaf[3]
			var many := 0
			for id in ids: if id >= 0: many += 1
			if many == 0: continue
			if many < 3 and left > 0:   # ふちにかかる三角。粗いままだと、岩の段のへこみをまたいで、とげのように外へ出る
				for k in 3:   # 辺のまん中を足して、六つの点にする
					var m := posmod(k + 1, 3); var h := (t[k] + t[m]) / 2; var id: int = ids[k]
					if ids[k] < 0 or ids[m] < 0: id = part.call(h)   # 両方が中なら、隣の三角は割れていないかもしれない。まっすぐのままにして、すき間をあけない
					t.append(h); set.append((set[k] + set[m]) / 2); ids.append(id)   # 凹凸は、ふちへ近づくほど小さい。急に無くなると、櫛の歯のように見える
				for n0 in range(0, 12, 3):
					var f := PackedInt32Array(SPLIT.slice(n0, n0 + 3))
					leaves.append([PackedVector3Array([t[f[0]], t[f[1]], t[f[2]]]), PackedVector3Array([set[f[0]], set[f[1]], set[f[2]]]), PackedInt32Array([ids[f[0]], ids[f[1]], ids[f[2]]]), left - 1])
				continue
			var poly := PackedVector3Array(); var core := -1
			for k in 3:
				var q := t[k]; var next := t[posmod(k + 1, 3)]; var here := ids[k]; var there := ids[posmod(k + 1, 3)]
				if here >= 0: core = here; poly.append(set[k])
				if (here >= 0) != (there >= 0):   # 境目を、中の点から外の点へ探す
					var a := q if here >= 0 else next; var b := next if here >= 0 else q
					for s in 7: var h := (a + b) / 2; var in_part: int = part.call(h); if in_part >= 0: a = h
					else: b = h
					poly.append(b)
			if poly.size() < 3: continue
			var ma: Material = solid.parts[core][2]; if solid.lining and solid.lined(poly[0]): ma = solid.lining
			if not caps.has(ma): caps[ma] = [PackedVector3Array(), PackedVector3Array(), PackedColorArray()]
			for k in range(1, poly.size() - 1):
				var f := PackedVector3Array([poly[0], poly[k + 1], poly[k]] if flip else [poly[0], poly[k], poly[k + 1]]); var nor: Vector3 = (f[2] - f[0]).cross(f[1] - f[0]).normalized()
				for p in f: caps[ma][0].append(p); caps[ma][1].append(_round(c, p, cell, true) if solid.soft else nor); caps[ma][2].append(_glint(c, i, p, solid.box) if solid.smooth else _grain(p, _round(c, p, cell, false), cell, ma) if solid.soft else _shade(p, cell, ma))

# 割れ口の凹凸。0 (くぼみ) から 1 (出っぱり)。所だけで決まるので、隣り合う面の境でもずれない
static var _n := _noise()
static func _noise() -> FastNoiseLite: var n := FastNoiseLite.new(); n.seed = 5; n.frequency = .16; n.fractal_octaves = 3; n.fractal_type = FastNoiseLite.FRACTAL_RIDGED; return n
static func _bump(p: Vector3, cell: float) -> float: return clampf(.5 + .62 * _n.get_noise_3dv(p / cell), 0, 1)
# 残る側へは動かさず、穴の中へだけふくらませる
static func _rough(p: Vector3, c: Array[Plane], cell: float) -> Vector3:
	var mid := Vector3.ZERO
	for f in c: mid += f.project(p) / c.size()
	var way := mid - p; return p + way.limit_length(1) * cell * _bump(p, cell) if way.length() > .001 else p
# 砂のくぼみの向き。まわりの面の向きを混ぜて、角をなくす
static func _round(c: Array[Plane], p: Vector3, cell: float, runs: bool) -> Vector3:
	var n := Vector3.ZERO
	for f in c: n -= f.normal * exp(f.distance_to(p) / (cell * .5))
	n = n.normalized(); return (n + Vector3.UP.cross(n) * .5 * _run(p, n, cell)).normalized() if runs else n
# 砂が下へ流れた筋。坂を下る向きには変わらず、横へだけ波打つ
static func _run(p: Vector3, n: Vector3, cell: float) -> float: var side := Vector3.UP.cross(n); return _n.get_noise_2d(p.dot(side.normalized()) / cell * 1.4, p.y / cell * .12) * clampf(side.length() * 1.6, 0, 1)
static func _grain(p: Vector3, n: Vector3, cell: float, ma: Material) -> Color:   # 崩れたばかりの、日に焼けていない砂は濃い
	var got: Variant = ma.get_shader_parameter("base") if ma is ShaderMaterial else null; var base := Color.WHITE; if got is Color: base = got
	var o := base * (.66 + .16 * _run(p, n, cell)); o.a = 0; return o
# 水晶の割れ口の色。意味は gem.gdshader: 面ごとの濃さ、根もとから先への高さ、面のふちで 0 (角が日を返して光る)
static func _glint(c: Array[Plane], i: int, p: Vector3, box: AABB) -> Color:
	var edge := INF; var wide := 0.0
	for k in c.size(): if k != i: edge = minf(edge, absf(c[k].distance_to(p))); wide = maxf(wide, absf(c[k].distance_to(p)))
	return Color(.45 + .4 * fposmod(i * .618, 1.0), clampf((p.y - box.position.y) / box.size.y, .6, .85), clampf(edge / maxf(wide * .3, 1e-4), 0, 1))
# くぼみは暗く、出た所と、所々の筋は明るい
static func _shade(p: Vector3, cell: float, ma: Material) -> Color:
	if ma.has_meta("bare"): return Color(0, 0, 0, 0)   # 頂点の色を、色ではなく濡れ方などに使う材質
	var got: Variant = ma.get_shader_parameter("base") if ma is ShaderMaterial else null; var base := Color.WHITE; if got is Color: base = got
	if ma.has_meta("grain"): var g := base * (.9 + .3 * _n.get_noise_3dv(p / cell * Vector3(2.2, .12, 2.2))); g.a = 0; return g   # 縦に通る繊維
	var k := lerpf(.62 if ma.has_meta("light") or ma.has_meta("deep") else .42, 1.18, _bump(p, cell)) * (1 + .3 * _n.get_noise_3dv(p / cell * Vector3(.4, 2.2, .4) + Vector3.ONE * 40))
	var o := base * k; o.a = 0; return o
