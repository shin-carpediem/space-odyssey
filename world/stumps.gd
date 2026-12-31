class_name Stumps extends Node3D
# 折れた木の根もと、割れた岩。元の形から一度だけ削り出し、同じ形の近くの分をまとめて一度で描くので、何百本折れても重くならない。
# 近くで折れたものだけ、上の部分が倒れて、しばらく横たわる。いつ見せるかは Planet.root、いつ倒すかは技 (magic/magic.gd) が決める
const SEEN := 200.0          # 描く距離
const LYING := 36            # 横たわる上の部分の数
class Form:
	var low: ArrayMesh; var top: ArrayMesh; var high := 0.0; var heap: Heap   # 残る下の部分、折れた上の部分、折れ目の高さ (元の形の座標)、横たわる上の部分の置き場
	var solid: Cut.Solid; var task := -1; var made := []; var rock := false

# 横たわる上の部分の一つ
class Fallen:
	var heap: Heap; var i: int; var xf: Transform3D; var t: Tween; var sinking := false; var root: Vector3   # root: 生えていた所

# 同じ形の根もと。at は、折れたものの id -> [元の MultiMesh への弱い参照, 置き方]
class Row:
	var node: MultiMeshInstance3D; var box: AABB; var at := {}; var stale := true

var adopt := Callable()      # 新しく作った材質を、地面と一緒に上げ下げする仲間に入れる (Planet.adopt)
var _forms := {}             # 元の Mesh -> Form
var _wanted := []            # これから形を作るもの [Mesh, 岩か]
var _making: Mesh             # いま作っている形
var _rows := {}              # 元の Mesh -> Row
var standing := {}           # 根もとが見えているものの id
var _late: Array[Fragile] = []   # 形が出来るのを待っているもの
var _lying: Array[Fallen] = []

# 形を先に作っておく。折れた瞬間に待たせないように。一つずつ、間をおいて進める
func want(m: Mesh, rock: bool) -> void: if not _forms.has(m) and _wanted.all(func(q): return q[0] != m): _wanted.append([m, rock])
func prepare(m: Mesh, rock: bool) -> void:
	if not m is Mesh or _forms.has(m): return
	var f := Form.new(); f.rock = rock; f.solid = Cut.read(m, Breakage.core_of); _forms[m] = f; f.task = WorkerThreadPool.add_task(_cut.bind(f))

static func _cut(f: Form) -> void:
	f.solid.mold(); var b := f.solid.box; var h := b.end.y; var cell := maxf(b.size.length() * .03, .05); var no: Array = []
	if f.rock:   # まん中から左右へ開いて割れ、上は斜めに欠け落ちる
		var gap: Array[Plane] = [Plane(Vector3(1, -.34, .25).normalized(), Vector3(.05 * b.size.x, b.position.y, 0) + b.get_center() * Vector3(1, 0, 1)), Plane(Vector3(-1, -.22, -.12).normalized(), Vector3(-.05 * b.size.x, b.position.y, 0) + b.get_center() * Vector3(1, 0, 1))]
		var cap: Array[Plane] = [Plane(Vector3(.45, -1, .2).normalized(), Vector3(0, h * .62, 0))]
		var base: Array[Plane] = [Plane(-cap[0].normal, Vector3(0, h * .62, 0))]
		f.made = [Cut.tidy(Cut.carve(Cut.carve(f.solid.parts, f.solid, cap, no, cell * 2), f.solid, gap, [cap], cell * 2)), Cut.tidy(Cut.carve(f.solid.parts, f.solid, base, no, cell * 2))]; f.high = h * .5; return
	f.high = clampf(h * .11, .3, 1.2); var two := Tear.split(f.solid, f.high); f.made = [Cut.tidy(two[0]), Cut.tidy(two[1])]   # 太い幹が曲がりはじめる手前の、胸から頭の高さで折れる

func form(m: Mesh) -> Form:   # 出来ていれば返す。まだなら null
	var f: Form = _forms.get(m)
	if f == null or f.task >= 0 and not WorkerThreadPool.is_task_completed(f.task): return null
	if f.task >= 0:
		WorkerThreadPool.wait_for_task_completion(f.task); f.task = -1
		f.low = _own(Cut.mesh(f.made[0], f.rock)); f.top = _own(Cut.mesh(f.made[1])); f.made = []; f.solid = null
	return f
# 割れ口の材質はほかの星とも分け合っているので、地面と動くものは写しを持つ
func _own(m: ArrayMesh) -> ArrayMesh:
	for i in m.get_surface_count(): var ma := m.surface_get_material(i); if ma in Breakage._cores.values(): m.surface_set_material(i, ma.duplicate())
	if adopt: adopt.call(m)
	return m

# f の、いま見えている残り。なければ null
func left(f: Fragile) -> Mesh: var made := form(f.mesh()) if standing.has(f.id) else null; return made.low if made else null
# f の根もとを見せる・隠す
func show_at(f: Fragile, on: bool) -> void:
	var mm: MultiMesh = f.slots[0]; var row: Row = _rows.get(mm.mesh)
	if on: standing[f.id] = true
	else:
		standing.erase(f.id); _late.erase(f)
		if row and row.at.erase(f.id): row.stale = true
		return
	var made := form(mm.mesh)
	if made == null:   # 待つ間に、また呼ばれることもある
		prepare(mm.mesh, f.kind == Fragile.ROCK)
		if not f in _late: _late.append(f)
		return
	if row == null:
		row = Row.new(); row.box = made.low.get_aabb(); row.node = MultiMeshInstance3D.new(); row.node.multimesh = MultiMesh.new(); row.node.multimesh.transform_format = MultiMesh.TRANSFORM_3D; row.node.multimesh.mesh = made.low
		row.node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(row.node); _rows[mm.mesh] = row
	row.at[f.id] = [weakref(mm), f.at if f.kind == Fragile.ROCK else f.at * _own_way(f)]; row.stale = true

# 見える近さの根もとだけを、前から詰めて置く。遠くなって片づいた地形の分は忘れる
func _fill(row: Row) -> void:
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null; var eye := to_local(cam.global_position) if cam else Vector3.INF; var near: Array[Transform3D] = []; row.stale = false
	for id: String in row.at.keys():
		var one: Array = row.at[id]; var xf: Transform3D = one[1]
		if (one[0] as WeakRef).get_ref() == null: row.at.erase(id)
		elif cam == null or xf.origin.distance_to(eye) < SEEN: near.append(xf)
	var mm := row.node.multimesh; row.node.visible = not near.is_empty()
	if near.size() > mm.instance_count: mm.instance_count = nearest_po2(near.size())
	mm.visible_instance_count = near.size(); var all := AABB()
	for i in near.size(): mm.set_instance_transform(i, near[i]); var one := near[i] * row.box; all = all.merge(one) if i > 0 else one
	row.node.custom_aabb = all

# 同じ形の木でも、折れ口の向きと高さは、一本ずつ違う
static func _own_way(f: Fragile) -> Transform3D: var k := absi(hash(f.id)); return Transform3D(Basis(Vector3.UP, posmod(k, 628) * .01) * Basis.from_scale(Vector3(1, .6 + posmod(floori(k / 628.0), 100) * .008, 1)), Vector3.ZERO)
var _clock := 0
func _process(_dt: float) -> void:
	if not _late.is_empty(): for f in _late.duplicate(): if form(f.slots[0].mesh): _late.erase(f); show_at(f, true)
	_clock += 1
	if _clock % 10 == 0 and (_making == null or form(_making)):
		var q: Array = _wanted.pop_front() if _wanted else [null, false]; _making = q[0]; prepare(q[0], q[1])
	if _clock % 15 == 0 and not _rows.is_empty(): (_rows.values()[posmod(floori(_clock / 15.0), _rows.size())] as Row).stale = true   # 歩いて近づいた分。一種ずつ
	for row: Row in _rows.values(): if row.stale: _fill(row)
func _exit_tree() -> void: for f: Form in _forms.values(): if f.task >= 0: WorkerThreadPool.wait_for_task_completion(f.task); f.task = -1

# 折れた上の部分。形がまだなら、元の形のまま
func upper(f: Fragile) -> Mesh: var made := form(f.mesh()); return made.top if made else f.mesh()

# 上の部分が、away の向きへ倒れる。wait 秒あとに始まる。形がまだなら false
func fell(f: Fragile, away: Vector3, wait := 0.0) -> bool:
	var made := form(f.slots[0].mesh)
	if made == null: return false
	while _lying.size() >= LYING: _gone(_lying[0])
	if made.heap == null: made.heap = Heap.new(made.top, LYING); add_child(made.heap)
	var xf := f.at; var up := xf.origin.normalized(); var axis := up.cross(away.slide(up)).normalized(); var q := Fallen.new(); q.root = xf.origin; _lying.append(q)
	if axis == Vector3.ZERO: axis = xf.basis.x.normalized()
	var hinge := xf * Vector3(0, made.high, 0); var wide := made.top.get_aabb().size.length() * xf.basis.get_scale().x + 1   # 折れ目のまわりを、どちらへ倒れても入る広さ
	q.heap = made.heap; q.i = q.heap.take(AABB(hinge, Vector3.ZERO).grow(wide)); _lay(q, xf); var turn := func(a: float, drop: float) -> void: var b := Basis(axis, a); _lay(q, Transform3D(b * xf.basis, hinge + b * (xf.origin - hinge) - up * drop))
	var lean := randf_range(1.42, 1.58); var fall: float = (hinge - xf.origin).length() * .8; var t := create_tween(); q.t = t
	if wait > 0: t.tween_interval(wait)
	t.tween_method(func(k): turn.call(k * k * lean, fall * k * k * k), 0.0, 1.0, randf_range(.9, 1.4))
	t.tween_method(func(k): turn.call(lean - sin(k * PI) * .07, fall), 0.0, 1.0, .4)   # 地面で一度はねる
	t.tween_interval(randf_range(14, 22)); t.tween_method(func(k): turn.call(lean, fall + k * 3.0), 0.0, 1.0, 3.0); t.tween_callback(_gone.bind(q))
	return true
func _lay(q: Fallen, xf: Transform3D) -> void: q.xf = xf; q.heap.put(q.i, xf)
func _gone(q: Fallen) -> void: q.t.kill(); q.heap.give(q.i); _lying.erase(q)
# 生えていた地面ごと、溝にえぐられたもの。外へ跳ね飛んで消える。残すと、溝の底に立つ木に見える
func hurl(line: Trench, R: float) -> void:
	for q: Fallen in _lying.duplicate():
		var d := q.root.normalized(); var core := Trench.under([line], d, R)
		if q.sinking or core == Vector3.ZERO: continue
		var was := q.xf; var size := q.heap.multimesh.mesh.get_aabb().size.length() * was.basis.get_scale().x; var out := (d - core).slide(d).normalized(); if out == Vector3.ZERO: out = line.a.cross(line.b).normalized()
		var sec := randf_range(1.5, 1.9); var v := out * (line.r * 1.6 + size) / sec + d * 13 * sec; var axis := d.cross(out); var turn := randf_range(1.5, 3); q.sinking = true; q.t.kill(); q.t = create_tween()
		q.heap.custom_aabb = q.heap.custom_aabb.merge(AABB(was.origin, Vector3.ZERO).expand(was.origin + v * sec).grow(size + 13 * sec * sec / 4))
		q.t.tween_method(func(s: float): _lay(q, Transform3D(Basis(axis, turn * s) * was.basis, was.origin + v * s - d * 13 * s * s)), 0.0, sec, sec)
		q.t.tween_callback(func(): var end := q.xf; q.t = create_tween(); q.t.tween_method(func(k: float): _lay(q, Transform3D(end.basis.scaled(Vector3.ONE * k), end.origin)), 1.0, .01, .7); q.t.tween_callback(_gone.bind(q)))
# 戻すとき: 横たわっているものは、すぐに土へ沈む
func clear_near(at: Vector3, r: float) -> void:
	for q in _lying:
		if q.sinking or q.xf.origin.distance_to(at) > r: continue
		q.sinking = true; q.t.kill(); var was := q.xf; var down := -was.origin.normalized() * 4; q.t = create_tween()
		q.t.tween_method(func(k: float): _lay(q, was.translated(down * k)), 0.0, 1.0, 3.0); q.t.tween_callback(_gone.bind(q))
