class_name Stumps extends Node3D
# 折れた木の根もと、割れた岩。元の形から一度だけ削り出し、元と同じ区画ごとにまとめて描くので、何百本折れても重くならない。
# 近くで折れたものだけ、上の部分が倒れて、しばらく横たわる。いつ見せるかは Planet.root、いつ倒すかは技 (magic/magic.gd) が決める
const SEEN := 220.0          # 描く距離
const LYING := 36            # 横たわる上の部分の数
class Form:
	var low: ArrayMesh; var top: ArrayMesh; var high := 0.0; var heap: Heap   # 残る下の部分、折れた上の部分、折れ目の高さ (元の形の座標)、横たわる上の部分の置き場
	var solid: Cut.Solid; var task := -1; var made := []; var rock := false

# 横たわる上の部分の一つ
class Fallen:
	var heap: Heap; var i: int; var xf: Transform3D; var t: Tween; var sinking := false

var adopt := Callable()      # 新しく作った材質を、地面と一緒に上げ下げする仲間に入れる (Planet.adopt)
var _forms := {}             # 元の Mesh -> Form
var _wanted := []            # これから形を作るもの [Mesh, 岩か]
var _making: Mesh             # いま作っている形
var _rows := {}              # 元の MultiMesh の番号 -> [弱い参照, 根もとの MultiMesh, 節]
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
		f.low = _own(Cut.mesh(f.made[0])); f.top = _own(Cut.mesh(f.made[1])); f.made = []; f.solid = null
	return f
# 割れ口の材質はほかの星とも分け合っているので、地面と動くものは写しを持つ
func _own(m: ArrayMesh) -> ArrayMesh:
	for i in m.get_surface_count(): var ma := m.surface_get_material(i); if ma in Breakage._cores.values(): m.surface_set_material(i, ma.duplicate())
	if adopt: adopt.call(m)
	return m

# f の根もとを見せる・隠す
func show_at(f: Fragile, on: bool) -> void:
	var mm: MultiMesh = f.slots[0]; var key := mm.get_instance_id()
	if on: standing[f.id] = true
	else:
		standing.erase(f.id); _late.erase(f)
		if _rows.has(key): _rows[key][1].set_instance_transform(f.index, f.at.scaled_local(Vector3.ONE * 1e-4))
		return
	var made := form(mm.mesh)
	if made == null:   # 待つ間に、また呼ばれることもある
		prepare(mm.mesh, f.kind == Fragile.ROCK)
		if not f in _late: _late.append(f)
		return
	if not _rows.has(key):
		var row := MultiMesh.new(); row.transform_format = MultiMesh.TRANSFORM_3D; row.mesh = made.low; row.instance_count = mm.instance_count
		var none := Transform3D(Basis.from_scale(Vector3.ONE * 1e-4), f.at.origin)
		for i in row.instance_count: row.set_instance_transform(i, none)
		var n := MultiMeshInstance3D.new(); n.multimesh = row; n.visibility_range_end = SEEN; n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(n); _rows[key] = [weakref(mm), row, n]
	_rows[key][1].set_instance_transform(f.index, f.at if f.kind == Fragile.ROCK else f.at * _own_way(f))

# 同じ形の木でも、折れ口の向きと高さは、一本ずつ違う
static func _own_way(f: Fragile) -> Transform3D: var k := absi(hash(f.id)); return Transform3D(Basis(Vector3.UP, posmod(k, 628) * .01) * Basis.from_scale(Vector3(1, .6 + posmod(floori(k / 628.0), 100) * .008, 1)), Vector3.ZERO)
var _clock := 0
func _process(_dt: float) -> void:
	if not _late.is_empty(): for f in _late.duplicate(): if form(f.slots[0].mesh): _late.erase(f); show_at(f, true)
	_clock += 1
	if _clock % 10 == 0 and (_making == null or form(_making)):
		var q: Array = _wanted.pop_front() if _wanted else [null, false]; _making = q[0]; prepare(q[0], q[1])
	if _clock % 120: return
	for key in _rows.keys(): if _rows[key][0].get_ref() == null: _rows[key][2].queue_free(); _rows.erase(key)   # 遠くなって片づいた地形の分
func _exit_tree() -> void: for f: Form in _forms.values(): if f.task >= 0: WorkerThreadPool.wait_for_task_completion(f.task); f.task = -1

# 折れた上の部分。形がまだなら、元の形のまま
func upper(f: Fragile) -> Mesh: var made := form(f.mesh()); return made.top if made else f.mesh()

# 上の部分が、away の向きへ倒れる。wait 秒あとに始まる。形がまだなら false
func fell(f: Fragile, away: Vector3, wait := 0.0) -> bool:
	var made := form(f.slots[0].mesh)
	if made == null: return false
	while _lying.size() >= LYING: _gone(_lying[0])
	if made.heap == null: made.heap = Heap.new(made.top, LYING); add_child(made.heap)
	var xf := f.at; var up := xf.origin.normalized(); var axis := up.cross(away.slide(up)).normalized(); var q := Fallen.new(); _lying.append(q)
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
# 戻すとき: 横たわっているものは、すぐに土へ沈む
func clear_near(at: Vector3, r: float) -> void:
	for q in _lying:
		if q.sinking or q.xf.origin.distance_to(at) > r: continue
		q.sinking = true; q.t.kill(); var was := q.xf; var down := -was.origin.normalized() * 4; q.t = create_tween()
		q.t.tween_method(func(k: float): _lay(q, was.translated(down * k)), 0.0, 1.0, 3.0); q.t.tween_callback(_gone.bind(q))
