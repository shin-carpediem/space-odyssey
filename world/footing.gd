class_name Footing
# 自然遺産の、立つ面。見えているメッシュそのものへ光線を当てて読むので、式の写しも当たり用の形も持たない。葉と水は除く。
# 使い方: 節を Planet.wonders に入れておけば、その mesh の上を歩ける。技で欠けたときは、mesh を差し替えるだけで、立つ面も変わる。
# 節の子のうち、回る部分 (メタ turn を持つもの) も、いまの向きのまま立つ面になる。向きを変えたら turned を呼ぶ
# 野の岩は、人と鳥とカメラにだけ当たる。それを足したものを Planet.crags が答える (afield)
# 高さはどれも星の中心からの距離。位置と向きは星の座標。表の糸からだけ尋ねる (節の mesh を見るため)
const NONE := -1e9
const HEAD := 2.0            # 頭の上に要るすき間。これより低い張り出しは、くぐれない
const LIP := .5              # 宙でぶつかったとき、そのまま乗れる段の高さ
const DROP := 1.0            # 25cm 先でこれより下がる所は、走っていれば飛び出す
const CELL := 320.0
const LOFTY := 2000.0       # 地上の岩も鳥も届かない高さ
const HOLLOW := ["leaf", "pool"]   # 体が通り抜ける材質 (シェーダーの名)
# 葉と水。立てず、割れもしない (breakage.gd)
static func hollow(m: Material) -> bool:
	if not m is ShaderMaterial: return false
	var file: String = m.shader.resource_path.get_file().get_basename(); return file in HOLLOW or m.has_meta("thin")   # thin: 枝珊瑚 (reef.gd)

class Rock:
	var node: MeshInstance3D; var kind: String; var at: Transform3D; var inv: Transform3D; var high: float   # 節の置き場所は動かないので、写しておく。回る部分だけは turned で写し直す
	var seat: Transform3D; var unseat: Transform3D; var box: AABB; var mid: Vector3   # 地面に据えた姿勢 (Y が上) と、それで測った囲み。回る部分では、親の姿勢と、回りきる範囲
	var held := false        # 近いので、面を持っておくか (tick)
	var brim := 6.0; var wide := 0.0; var _own := false   # wide: まん中からこれより遠い所には、当たらない / brim: 真上から見て、囲みからこの隔たりまでを、そばとみなす / _own: 節は自分で持っている (野の岩)
	var _pose := Transform3D.IDENTITY; var _turns := false; var _twin: Rock   # _twin: 同じメッシュを先に読む岩。面を分けてもらう
	var _mesh: Mesh; var _tri: TriangleMesh; var _faces: PackedVector3Array; var _job := -1; var _next := []; var _parts := []   # _next: 裏の糸で読んでいる [mesh, 面, 三角形の木, 部品]
	func _init(n: MeshInstance3D, twin: Rock, base: Node3D = null) -> void:   # base: n が回る部分なら、その親
		node = n; _twin = twin; _turns = base != null; kind = Wonders.kind_of(base if base else n); seat = base.transform if base else n.transform; unseat = seat.affine_inverse()
		if base: _pose = n.transform
		turned(); _frame()
	func turned() -> void:
		at = seat * node.transform if _turns else seat; inv = at.affine_inverse()
		if _turns and node.has_meta("roam"): _pose = node.transform; _frame()   # 場所も動く物 (works.gd の受け台)
	func _frame() -> void:
		box = node.mesh.get_aabb()
		if _turns: var r := Vector2(maxf(-box.position.x, box.end.x), maxf(-box.position.z, box.end.z)).length(); box = _pose * AABB(Vector3(-r, box.position.y, -r), Vector3(r * 2, box.size.y, r * 2))
		high = seat.origin.length() + box.end.y + 8; mid = seat * box.get_center(); wide = box.size.length() / 2 + (1 if _turns else 60)   # 回る部分は、回りきる範囲の囲みを持つので、きっちり測れる

	# 立つ面を読む。頂点は表の糸で写し取り、並べ替えと木作りは裏の糸に任せる。wait なら、いま要るので、その場で読む (裏の糸は地形で埋まっていることがあり、待つと何百 ms も止まる)
	func read(wait: bool) -> void:
		if _twin and _twin.node.mesh == node.mesh:
			if _twin._mesh != node.mesh or _twin._job >= 0: _twin.read(wait)
			if _twin._mesh == node.mesh and _mesh != node.mesh: _take([_twin._mesh, _twin._faces, _twin._tri, _twin._parts])
			return
		_twin = null   # どちらかの形が変わった。ここからは自分で読む
		if _job < 0 and _mesh != node.mesh:
			var parts := []; var m := node.mesh; _frame()
			for q: Array in m.get_meta("parts", []): if not Footing.hollow(q[1]): parts.append([q[0][Mesh.ARRAY_VERTEX], q[0][Mesh.ARRAY_INDEX], q[1]])   # 欠けた形 (cut.gd) は、頂点を持っている。描く側から読み戻すと、画面が止まる
			for i in 0 if m.has_meta("parts") else m.get_surface_count():
				var skin := m.surface_get_material(i) as ShaderMaterial
				if Footing.hollow(skin): continue
				var a := m.surface_get_arrays(i); parts.append([a[Mesh.ARRAY_VERTEX], a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array(), skin])   # 番号のないメッシュは空
			var out := [m, PackedVector3Array(), TriangleMesh.new(), parts]
			if wait: Rock._knit(parts, out); _take(out); return
			_next = out; _job = WorkerThreadPool.add_task(func(): Rock._knit(parts, out), true)   # 地形より先に
		if _job < 0: return
		if WorkerThreadPool.is_task_completed(_job): WorkerThreadPool.wait_for_task_completion(_job); _job = -1; _take(_next); _next = []
		elif wait: var out := [_next[0], PackedVector3Array(), TriangleMesh.new(), _next[3]]; Rock._knit(_next[3], out); _take(out)   # 頼んだ分は、あとで終わったら受け取る。中身は同じ
	func _take(out: Array) -> void: _mesh = out[0]; _faces = out[1]; _tri = out[2]; _parts = out[3]
	static func _knit(parts: Array, out: Array) -> void:   # 裏の糸で走る。型の決まらない演算を二つの糸が同時に初めて行うとエンジンが落ちるので、値は型を付けて受ける
		var f := PackedVector3Array()
		for q: Array in parts:
			var v: PackedVector3Array = q[0]; var ix: PackedInt32Array = q[1]
			if ix.is_empty(): f.append_array(v); continue
			var n: int = f.size(); f.resize(n + ix.size())
			for i in ix.size(): f[n + i] = v[ix[i]]
		out[1] = f
		var tree: TriangleMesh = out[2]
		if not f.is_empty(): tree.create_from_faces(f)
	func _notification(what: int) -> void: if what == NOTIFICATION_PREDELETE and _own:   # 消える途中では、自分の関数を呼べない
			if _job >= 0: WorkerThreadPool.wait_for_task_completion(_job)
			node.free()
	func let_go() -> void: if _job < 0: _mesh = null; _tri = null; _faces = PackedVector3Array(); _parts = []
	func drop() -> void: if _job >= 0: WorkerThreadPool.wait_for_task_completion(_job); _job = -1

	func over(dir: Vector3, grow := brim) -> bool:   # 真上から見て、岩のあるあたりか
		var l := unseat * (dir * seat.origin.length()); return l.y > -60 and l.x > box.position.x - grow and l.x < box.end.x + grow and l.z > box.position.z - grow and l.z < box.end.z + grow
	func cast(from: Vector3, way: Vector3) -> Dictionary:
		if _mesh != node.mesh or _job >= 0: read(_tri == null)   # はじめの一度だけ、その場で読む。形が変わったときは、読み終えるまで前の面で答える
		return _tri.intersect_ray(inv * from, inv.basis * way) if not _faces.is_empty() else {}
	func skin(face: int) -> Material:   # その三角形の材質
		for q in _parts:
			var n: int = (q[0] if q[1].is_empty() else q[1]).size() / 3
			if face < n: return q[2]
			face -= n
		return null
	# 足の高さ foot の体が立つ面: [高さ, 当たった所]。頭がつかえずにくぐれる張り出しは、その下を答える。詰まった所にいるなら、その岩の上の面
	# again: 部品の継ぎ目をかすめて、入った数と出た数が合わなかったので、3cm ずつ別の向きへずらして数え直した回数。異物だけ (自然遺産には底のない形がある)
	func under(dir: Vector3, foot: float, again := 0) -> Array:
		var r := high; var best := []; var deep := 0; var last := []; var was := -1; var went := false; var sheet := kind != "" and node.mesh.has_meta("closed")   # last: いま出た塊の、上の面 / was、went: 前に当たった三角形と、入ったか / sheet: 一枚の面で閉じた自然遺産。歯車の世界のように、部品が重なる形では、角を分け合う面に続けて入ることがある
		for i in 64:   # 歯車のように、部品が縦に何枚も重なるものもある
			var hit := cast(dir * r, -dir)
			if hit.is_empty():
				if deep > 0 and kind == "" and not _own and again < 3: return _off(dir, r, foot, again)
				break   # 野の岩には、底の開いた形がある (水晶の星)。入ったまま出なければ、下まで詰まっている
			r = (at * (hit.position as Vector3)).length(); var f: int = hit.face_index * 3; var enter := (_faces[f + 2] - _faces[f]).cross(_faces[f + 1] - _faces[f]).dot(inv.basis * dir) > 0   # 表は時計回り
			if sheet and was >= 0 and enter == went and _meets(was, f): was = f; r -= .002; continue   # 垂直に近い面では、2mm 下ろしても、位置の丸めで、同じ三角形か、そのとなりに当たる。二度入ったと数えない
			var twice := was >= 0 and enter == went and _meets(was, f); was = f; went = enter
			if _own and not enter and deep == 0 and again < 3: return _off(dir, r, foot, again)   # 入らずに出た。玉の極では三角形がつぶれていて、入る面が数えられない
			if enter and deep == 0:
				best = [r, hit]
				if r <= foot + LIP: break
			var lost := not enter and deep == 0 and (kind == "" or not twice)   # 入らずに出た。欠けた異物では、重なった部品の切り口がぴったり重なり、二枚を一枚と数える。自然遺産では、天井のくぼみの先で、出た面の 2mm 以内にある入る面を飛び越す (同じ面に二度当たったのは、数えない)。ここまで、まだ塊の中
			deep = maxi(0, deep + (1 if enter else -1))
			if deep == 0:
				if r < foot + HEAD: return last if lost and best.is_empty() else best   # 体のある所まで詰まっている
				if not best.is_empty(): last = best
				best = []
			r -= .002
		return best
	func _meets(a: int, b: int) -> bool: return a == b or range(9).any(func(i: int) -> bool: return _faces[a + i / 3] == _faces[b + i % 3])   # 角を分け合う三角形か
	func _off(dir: Vector3, r: float, foot: float, again: int) -> Array: return under((dir * r + (seat.basis * Vector3(.02, 0, .025)).rotated(dir, again * 2.4)).normalized(), foot, again + 1)

var rocks: Array[Rock] = []
var _cells := {}             # 升 -> その近くの岩
var _level: float            # 星の半径

# 面は、近づいた遺産の分だけを持つ。全部を持つと 100 MB を超える。技の狙い (3000m) より遠くから、裏の糸で読みはじめ、離れたら手放す。いちばん速く飛んでも、着くまで 6 秒ある
# 読む前に尋ねられたら、その場で読んで答える (cast)。セーブを開いて遺産の上に出た時も、足場のない瞬間はない
const SOON := 3000.0; const AWAY := 4000.0   # 目から囲みの縁まで
func _init(nodes: Array, radius: float) -> void:
	_level = radius
	var first := {}   # メッシュ -> それを読む岩
	for n: MeshInstance3D in nodes:
		_add(Rock.new(n, first.get(n.mesh)), first)
		for m in n.get_children(): if m.has_meta("turn"): _add(Rock.new(m, first.get(m.mesh), n), first)
func _add(q: Rock, first: Dictionary) -> void: first.get_or_add(q.node.mesh, q); rocks.append(q); _enter(q)
func _enter(q: Rock) -> void:
	var c := q.mid; var r := q.box.size.length() / 2 + 60; var lo := Vector3i(((c - Vector3.ONE * r) / CELL).floor()); var hi := Vector3i(((c + Vector3.ONE * r) / CELL).floor())
	for x in range(lo.x, hi.x + 1): for y in range(lo.y, hi.y + 1): for z in range(lo.z, hi.z + 1): _cells.get_or_add(Vector3i(x, y, z), []).append(q)
func join(m: MeshInstance3D, n: MeshInstance3D, first: Dictionary) -> void: _add(Rock.new(m, first.get(m.mesh), n), first); _eye = Vector3.INF   # あとから付いた、n の回る部分。近いかは、次のコマに測り直す
func add(q: Rock) -> void: _add(q, {})   # 近づいてから置く物 (lumen.gd)
func part(q: Rock) -> void: rocks.erase(q); for l: Array in _cells.values(): l.erase(q)
# 別世界 (aloft.gd) の物。bring で面を読んでおき、solid で当たるようになる
func bring(q: Rock) -> void: rocks.append(q); q.held = true
func solid(q: Rock, on: bool) -> void:
	for l: Array in _cells.values(): l.erase(q)
	if on: _enter(q)
func drop() -> void: for q in rocks: q.drop()

# 近い岩の面を読み、読み終えた面を受け取り、形の変わった岩を読み直す。eye: 目の位置 (星の座標)
var _eye := Vector3.INF
func tick(eye: Vector3) -> void:
	if eye.distance_squared_to(_eye) > 100 * 100:
		_eye = eye; var held := {}   # 同じ形の岩は面を分け合うので、どれか一つでも近ければ、みな持つ
		for q in rocks:
			var far := q.mid.distance_to(eye) - q.wide
			if far < SOON or q.held and far < AWAY: held[q.node.mesh] = true
		for q in rocks:
			q.held = held.has(q.node.mesh)
			if not q.held: q.let_go()
	var begun := false   # 頂点の写し取りは表の糸を止めるので、一コマに一つだけ読みはじめる
	for q in rocks:
		if q._job >= 0:
			q.read(false)
			if not q.held: q.let_go()   # 読んでいる途中で離れた
		elif q.held and q._mesh != q.node.mesh and not begun: q.read(false); begun = true

func _by(pos: Vector3, far := 0.0) -> Array:
	var got: Array = _cells.get(Vector3i((pos / CELL).floor()), [])
	if field.is_empty(): return got
	if far > BESIDE: return got + field
	var on := pos * (_level / pos.length())   # 真上から見た隔たりで選ぶ。一歩のあいだに何十回も尋ねるので、1m 動くまでは選び直さない
	if on.distance_squared_to(_pick_at) > 1: _pick_at = on; _pick = field.filter(func(q): return on.distance_to(q.mid * (_level / q.mid.length())) < q.wide + BESIDE + 4)
	return got + _pick if got else _pick

# --- 野の岩 ---
# 自然遺産と異物 (base) に、近くの野の岩 (field) を足したもの。草木、動物、モンスター、技は base のほうに尋ねるので、野の岩では動きが変わらない
var field: Array[Rock] = []: set = _fill
func _fill(near: Array[Rock]) -> void: field = near; _pick_at = Vector3.INF
const BESIDE := 12.0
var _pick := []; var _pick_at := Vector3.INF   # field のうち、いまいる所のそばのもの
var _forms := {}             # 岩の Mesh -> 面を読んだ手本。同じ形の岩は、みな手本の面を分け合う
static func afield(base: Footing, radius: float) -> Footing:
	var f := Footing.new([], radius)
	if base: f.rocks = base.rocks; f._cells = base._cells
	return f
func learn(m: Mesh) -> bool:   # 読み終えているか。まだなら、裏の糸で読みはじめる
	if not _forms.has(m): _forms[m] = _lone(m, Transform3D.IDENTITY, null)
	_forms[m].read(false); return _forms[m]._mesh == m
func stone(m: Mesh, at: Transform3D) -> Rock:   # at に据えた岩。面を読み終えていなければ null
	if not learn(m): return null
	var q := _lone(m, at, _forms[m]); var s := at.basis.get_scale().x; q.read(false); q.brim = 2 / s; q.wide = q.box.size.length() / 2 * s; q.high = at.origin.length() + q.wide * 2 + 8; return q
static func _lone(m: Mesh, at: Transform3D, twin: Rock) -> Rock:
	var n := MeshInstance3D.new(); n.mesh = m; n.transform = at; n.set_meta("name", ""); var q := Rock.new(n, twin); q._own = true; return q
func _over(dir: Vector3, foot: float) -> Array:   # [高さ, 当たった所, 岩] か []
	var best := []
	for q: Rock in _by(dir * (foot if foot > _level + LOFTY and foot < INF else minf(foot, _level))):   # 升は地上の高さで選ぶ。ずっと上の別世界 (lumen.gd、aloft.gd) だけは、その高さで
		if not q.over(dir): continue
		var h := q.under(dir, foot)
		if h and (best.is_empty() or h[0] > best[0]): best = [h[0] + (0.0 if q._turns else Wonders.wet(q.kind, h[1].position)), h[1], q]
	return best

# 足の高さ foot の体が立つ面の高さ。foot を省くと、いちばん上の面。岩がなければ NONE
func under(dir: Vector3, foot := INF) -> float: var h := _over(dir, foot); return h[0] if h else NONE
func close(pos: Vector3) -> bool: return _by(pos).any(func(q): return q.over(pos.normalized()))
func beside(pos: Vector3, far: float) -> bool: return field.any(func(q): return q.over(pos.normalized(), far * q.brim / 2))   # 野の岩から far m 以内か
# n の回る部分の向きが変わった
func turned(n: Node3D) -> void: for q in rocks: if q._turns and q.node.get_parent() == n: q.turned()
# 足もとが foot、背が tall の体から、n の回る部分までの隔たり。far より遠ければ far
func gap(n: Node3D, foot: Vector3, tall: float, far: float) -> float:
	var up := foot.normalized(); var side := up.cross(Vector3(.3, .8, .5)).normalized()
	for q in rocks:
		if not q._turns or q.node.get_parent() != n or not q.over(up, far) or foot.length() > q.high + far: continue
		for h: float in [.2, .8]:
			var from := foot + up * tall * h
			for d: Vector3 in [up, -up] + range(6).map(func(i): return side.rotated(up, i * TAU / 6)): var hit := q.cast(from, d); if not hit.is_empty(): far = minf(far, from.distance_to(q.at * (hit.position as Vector3)))
	return far
func near(pos: Vector3, r: float) -> bool: return rocks.any(func(q): return q.mid.distance_to(pos) < r + q.box.size.length() / 2)
# 足もとの岩: 足音の名。岩の上でなければ空
func tread(pos: Vector3) -> String:
	var h := _over(pos.normalized(), pos.length()); return Wonders.tread(h[2].kind, h[2].node.mesh, h[1], h[2].skin(h[1].face_index)) if h and h[0] > pos.length() - .3 else ""

# from から way へ far m のあいだで、はじめに当たる所までの距離。当たらなければ far
func reach(from: Vector3, way: Vector3, far: float, among: Variant = null) -> float:   # among: 当たりうる岩が分かっていれば、それだけを見る
	for q: Rock in among if among != null else rocks + field if far > 60 else _by(from, far):
		var c := q.mid; if c.distance_to(from) > q.wide + far or Geometry3D.get_closest_point_to_segment(c, from, from + way * far).distance_to(c) > q.wide: continue
		var hit := q.cast(from, way); if not hit.is_empty(): far = minf(far, from.distance_to(q.at * (hit.position as Vector3)))
	return far
# from から to を見通せる所まで。岩の margin 手前で止まる
func sight(from: Vector3, to: Vector3, margin: float) -> Vector3:
	var way := to - from; var far := way.length(); if far < .001: return to
	way /= far; var got := reach(from, way, far + margin); return from + way * maxf(minf(got - margin, far), 0)

# まわりの岩から margin 離れるまで、横へずらす
func room(at: Vector3, margin: float) -> Vector3:
	var up := at.normalized(); var x := up.cross(Vector3(.3, .8, .5)).normalized()
	var some := _by(at, margin).filter(func(q: Rock) -> bool: return q.mid.distance_to(at) < q.wide + margin * 5)   # 八方へ何度も尋ねるので、届かない岩は先に除く
	for i in 3 if some else 0:
		var least := margin; var way := Vector3.ZERO
		for k in 8: var d := x.rotated(up, k * TAU / 8); var got := reach(at, d, margin, some); if got < least: least = got; way = d
		if way == Vector3.ZERO: break
		at = sight(at, at - way * (margin - least), .05)
	return at
# was から to へ動く大きさ margin の体が、岩に当たったら面に沿って滑る
func glide(was: Vector3, to: Vector3, margin: float) -> Vector3:
	var start := was
	for i in 3:
		var way := to - was; var far := way.length(); if far < .001: break
		way /= far; var got := reach(was, way, far + margin); if got >= far + margin: break
		var stop := was + way * maxf(got - margin, 0); var n := _slope(was + way * got, way); was = stop; to = stop + (to - stop).slide(n)
		if i == 2: to = stop
	return sight(start, room(to, margin), .05)   # 角を回り込むときも、岩を突っ切らない
func _slope(at: Vector3, way: Vector3) -> Vector3:   # way へ進んで当たる面の向き
	for q: Rock in _by(at): var hit := q.cast(at - way * .5, way); if not hit.is_empty(): return (q.at.basis * (hit.normal as Vector3)).normalized()
	return -way

# at の近くで、鳥の降りられる平らな所の向き。見通せる所だけ。なければ ZERO
func flat(p: Planet, at: Vector3) -> Vector3:
	var up := at.normalized(); var side := up.cross(Vector3(.3, .8, .5)).normalized()
	for i in 1200:
		var d := (up + side.rotated(up, i * 2.4) * sqrt(i) * 4 / p.R).normalized(); var h := p.deck(d, at.length())
		if beside(d, 5) or h > at.length() - p.R or p.water(d) > h - .3: continue
		var body := d * (p.R + h + Bird.TALL); if room(body, 2.4).distance_to(body) > .5: continue   # 幹や壁のすぐ脇では、鳥の体がつかえて足が着かない (2.4 は main.gd の _fly と同じ)
		if range(6).all(func(k): return absf(p.deck((d + side.rotated(up, k * TAU / 6) * 4.5 / p.R).normalized(), at.length()) - h) < 1.4) and sight(at, d * (p.R + h + 1.5), 0).distance_to(d * (p.R + h + 1.5)) < .1: return d
	return up if under(up) == NONE and p.height(up) > p.water(up) else Vector3.ZERO   # 岩の外の野山なら、斜面にも降りる

# at のいちばん近くで、野の岩に触れずに鳥の降りられる所の向き
func aside(p: Planet, at: Vector3) -> Vector3:
	var up := at.normalized(); var side := up.cross(Vector3(.3, .8, .5)).normalized()
	for i in 400:
		var d := (up + side.rotated(up, i * 2.4) * sqrt(i) * 2 / p.R).normalized(); var spot := d * (p.R + p.height(d) + 1.5)
		if not beside(d, 5) and p.water(d) < p.height(d) - .3 and p.push_out(spot, 5) == spot: return d
	return up

# --- 歩み ---
# 急な所ほど遅い。平らで 1、垂直な崖をよじ登るときは CLIMB
const CLIMB := .42
const SKIN := .012   # 壁からこれだけ離しておく。星の半径が大きく、位置の丸めが 0.5mm ほどあるので、ぴったり付けると岩の中と間違える
static func pace(rise: float, run: float) -> float: return lerpf(1, CLIMB, smoothstep(.45, 1.45, atan2(absf(rise), run)))
# 立つ面に沿って move だけ歩く。道のりの長さで数えるので、急なほど横へは進まない。ほぼ垂直なら、壁に手をかけて登り降りする。
# ground(向き, 足の高さ) が立つ面の高さ。stood: 立っているか / leap: 縁から飛び出すか / grip: いま手をかけている壁の向き。戻り値 [着いた所, 手をかけている壁の向き]
static func stride(at: Vector3, move: Vector3, ground: Callable, stood := true, leap := false, grip := Vector3.ZERO) -> Array:
	var left := move.length(); if left < 1e-4: return [at, grip]
	var way := move / left
	for i in 64:
		if left < 1e-4: break
		var up := at.normalized(); var foot := at.length(); var s := minf(left, .25); var side := way.slide(up).normalized(); var rise: float = ground.call((at + side * s).normalized(), foot) - foot
		if not stood or leap and rise < -DROP:
			if rise > LIP: return [at, side]
			stood = false; at = (at + side * s).normalized() * foot; left -= s; continue
		if grip and side.dot(grip) > -.5 and rise < (-DROP if side.dot(grip) < .5 else 0.0):   # 壁に手をかけたまま、横へ伝う。少し離れた壁へも寄る
			var next := (at + side * s).normalized() * foot
			if holds(next, grip, ground): at = next; left -= s / CLIMB; continue
		if grip and rise < 0:   # 壁に手をかけたまま、まっすぐ降りる
			var low: float = ground.call(up, foot); if low > foot + LIP: low = 0   # 縁の丸め
			var y := maxf(foot - left * CLIMB, low); return [up * y, grip if y > low else Vector3.ZERO]
		var tilt := atan2(absf(rise), s)
		var cost := Vector2(s, rise).length() / pace(rise, s)
		if cost <= left + 1e-6:
			var ahead := (at + side * s).normalized(); if _shut(ahead, foot + rise, foot, ground): return [_around(at, side, foot, foot + rise, left, ground), side]
			at = ahead * (foot + rise); left -= cost; grip = Vector3.ZERO; continue
		if tilt < .9:
			var d := (at + side * s * left / cost).normalized(); var h: float = ground.call(d, foot)
			if h > maxf(foot, foot + rise) + LIP / 2: d = (at + side * s).normalized(); h = foot + rise   # 25cm より薄い岩の角。上へ跳ね上がらず、向こう側へ回る
			if _shut(d, h, foot, ground): return [_around(at, side, foot, h, left, ground), side]
			return [d * h, Vector3.ZERO]
		var y := foot + rise * left / cost; var lo := 0.0; var hi := s   # この高さで壁に触れる所を探す
		for k in 10: var mid := (lo + hi) / 2; if (ground.call((at + side * mid).normalized(), foot) <= y) == (rise > 0): lo = mid
		else: hi = mid
		var to := (at + side * (lo if rise > 0 else hi)).normalized(); var low: float = ground.call(to, y); var off := (at + side * (lo - SKIN if rise > 0 else hi + SKIN)).normalized(); var by: float = ground.call(off, y)
		if absf(low - y) < .1 and absf(low - by) < .3 and (rise < 0 or low > lerpf(foot, y, .5)) and not _shut(to, low, foot, ground): return [to * low, Vector3.ZERO]   # なめらかな斜面
		to = off; low = by   # 垂直に近い壁。少し離れて、手でつかまる
		if low > minf(y, foot) + LIP: return [_around(at, side, foot, y, left * CLIMB, ground), side]
		return [to * maxf(y, low), side if rise > 0 else -side]
	return [at, grip]
# 登った先で頭がつかえるか。つかえる所へ登ると、岩の中と見なされて、張り出しの上へ放り出される
static func _shut(d: Vector3, h: float, foot: float, ground: Callable) -> bool: return h > foot and ground.call(d, h) > h + LIP
# 登る先を、張り出しがふさいでいる。少し外へ出るか、横へ伝って避ける
static func _around(at: Vector3, side: Vector3, foot: float, y: float, step: float, ground: Callable) -> Vector3:
	var free := func(d: Vector3, h: float) -> bool: return ground.call(d, h) <= h + LIP
	for k in 6: var d := (at - side * .05 * (k + 1)).normalized(); if free.call(d, y): return d * y
	for k in 12:   # 大きな張り出しの下は、手をかけたまま外へ伝う
		if not free.call((at - side * .25 * (k + 2)).normalized(), y): continue
		var d := (at - side * minf(step, .25 * (k + 2))).normalized()
		if free.call(d, foot): return d * foot
		break
	var along := side.cross(at.normalized())
	for k in 10: for e in [along, -along]:
		if not free.call((at + e * .4 * (k + 1)).normalized(), y): continue
		var d: Vector3 = (at + e * minf(step, .4 * (k + 1))).normalized(); return d * foot if free.call(d, foot) else at
	return at
static func holds(at: Vector3, grip: Vector3, ground: Callable) -> bool:
	if grip == Vector3.ZERO: return false
	if [.35, .1].any(func(q): return ground.call((at + grip * q).normalized(), at.length()) > at.length() - .3): return true   # 近くも見る。岩の角は 35cm より薄いことがある
	var hand := at.length() + HEAD + .6; return ground.call(at.normalized(), hand) > hand + LIP   # 手の届く高さの、張り出しの裏
