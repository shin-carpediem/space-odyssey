class_name Works extends Node3D
# パムッカレの丘の中 (pamukkale.gd) に組んだ、歯車と蒸気の仕掛け。大歯車とその列、壁に埋もれた歯車と管、街の一角、湯気。座標は遺産の節
# 人が触れる物 (大歯車、受け台、橋、家) は、遺産の節にじかに置き、メタ turn を付ける。立つ面と壁が、それを読む (footing.gd)
const LAP := 72.0            # 大歯車が一回りする秒。歯は 40 枚なので、1.8 秒に一枚進む
const HUB := Vector3(14, -1, 14); const SEAT := 18.7; const SEATS := 10   # 大歯車の中心 / 受け台の付く半径と、その数
const DECK := 17.6           # 受け台のまん中の x。歯車の、街の側の面の外
const SOON := 1500.0         # ここまで近づいたら、中の物と描き方を支度しはじめる。初めて来た人のブラウザでは、着くまでに時間がかかる
const NEAR := 110.0          # 入口からこれより遠ければ、中の物を描かない。通路の西の端は、入口から 100 m ある

const ROCK := preload("res://shaders/works_rock.gdshader"); const FAR := preload("res://shaders/works_far.gdshader")   # 中の岩の描き方。近くと遠く
var land: Planet; var hill: MeshInstance3D; var t := 0.0
var _spin := []              # 回る物 [節, 置いた姿勢, 一回りの秒 (負なら逆), はじめの角]
var _seats: Array[MeshInstance3D] = []; var _ships := []; var _rock: ShaderMaterial; var _open := true; var _deep := false; var _away := false; var _solid: Array[MeshInstance3D] = []

var _todo: Array[Callable] = [_train, _seat, _embed, _pipes, _town, _stairs, _fumes, Shape.shader.bind("works_rock"), Shape.shader.bind("sheet"), Shape.shader.bind("sheet_shade"), Shape.shader.bind("sheet_mark")]   # 近づいてから、一コマに少しずつ作る。星を作る時に全部作ると、始まりが遅くなる
func _soon(some: Array[Callable]) -> void: some.append_array(_todo); _todo = some   # 長い仕事は、分けて列の先へ入れる
func _init(p: Planet, n: MeshInstance3D) -> void: land = p; hill = n; _rock = Pamukkale.inner; visible = false
# 描き方の支度を、着く前に一つずつ済ませる (prewarm.gd)。まとめて作ると、初めて来た時に何秒も止まる。入口の湯気、岩、金物、街の順で、済んだ物から見せる。折り板は、着くころには済んでいる
var _kits := []; var _bits: Array[Array] = []; var _steps: Array[Array] = []; var _fit := 0; var _plain: Shader   # 段ごとに支度する物 / まだ小さな写しを作っていない物 / 支度の列 / そのうち済んだ数 / 岩の支度が済むまで代わりに使う、丘の外の面の描き方
func _plan() -> void:
	var lime: ShaderMaterial = Pamukkale.mesh().surface_get_material(0); _plain = lime.shader
	for u in _plain.get_shader_uniform_list(): var v: Variant = lime.get_shader_parameter(u.name); if v != null: _rock.set_shader_parameter(u.name, v)
	var kits := [[], [], [], [], []]; var seen := {}; _kits = kits; kits[0].append(Town._puffs.bind(1))
	kits[1].append([Pamukkale.mesh(), Shape.shader("works_rock"), true, Pamukkale.inner_at])
	for o: MeshInstance3D in (_solid + get_children()).filter(func(q): return q is MeshInstance3D):
		for i in o.mesh.get_surface_count():
			var m := o.get_active_material(i) as ShaderMaterial; if m == null: continue
			var key := [m.shader, o.mesh.surface_get_format(i)]; var town: bool = m.shader != brass().shader; if town: o.set_meta("fit", 4)
			if not seen.has(key): seen[key] = true; kits[3 if town else 2].append([o.mesh, m, false, i])
	for n: String in ["sheet", "sheet_shade", "sheet_mark"]: kits[4].append([PlaneMesh.new(), Shape.shader(n), false])
	for k: Array in kits: for q: Variant in k: if q is Array and q.size() > 3: _bits.append(q)
static func _kit(k: Array) -> Node3D:
	var top := Node3D.new()
	for q: Variant in k:
		if q is Callable: top.add_child(q.call()); continue
		var n := MeshInstance3D.new(); n.mesh = q[0]; n.material_override = q[1]; top.add_child(n)
		if not q[2]: n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return top
static func _bit(m: Mesh, i: int) -> ArrayMesh:   # 同じ頂点の並びの、三角一つ。形を読み戻すので、GPU を待つ。一コマに一つだけ作る
	var a := m.surface_get_arrays(i); var many: int = a[Mesh.ARRAY_VERTEX].size(); var o := ArrayMesh.new()
	for k in a.size(): if a[k] != null and k != Mesh.ARRAY_INDEX: a[k] = a[k].slice(0, a[k].size() / many * 3)
	if a[Mesh.ARRAY_INDEX] != null: a[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2])
	o.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, m.surface_get_format(i) & Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES); return o
func _ready_looks(warm: Prewarm) -> void:
	if _todo or _fit > 4: return
	if warm == null: _fit = 5; _show(); return
	if not _kits: _plan(); return
	if _bits: var q: Array = _bits.pop_back(); q[0] = _bit(q[0], q[3]); return
	if not _steps:
		for k: Array in _kits: _steps.append(Prewarm.steps(_kit.bind(k)))
		warm.also(_steps.reduce(func(a, q): return a + q, []))
	while _fit < 5 and warm.ready(_steps[_fit]): _fit += 1; _show()
var _plume: MultiMeshInstance3D   # 入口からもれる湯気は、外からの目印
func _show() -> void:
	if _plume: _plume.visible = _fit > 0
	for m: Node3D in _solid + get_children(): m.visible = (_deep or m == _ducts) and _fit >= m.get_meta("fit", 3)
var _ducts: MeshInstance3D   # 管と小さな灯り
func make(all := false) -> void:
	var t0 := Time.get_ticks_usec()
	while _todo:
		_todo.pop_front().call(); _show()
		if not _todo:
			var first := {}; for m in _solid: land.rocks.join(m, hill, first)
		if not all and Time.get_ticks_usec() - t0 > 4000: break

func _put(m: Mesh, at: Transform3D, solid := false) -> MeshInstance3D:   # solid: 人が触れる物
	var o := MeshInstance3D.new(); o.mesh = m; o.transform = at; o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if solid: o.set_meta("turn", []); hill.add_child(o); _solid.append(o)
	else: add_child(o)
	return o

# --- 形 --- 点の色は shaders/works_brass.gdshader の印 (すれ、汚れ、種類)
class Kit:
	var v := PackedVector3Array(); var n := PackedVector3Array(); var c := PackedColorArray(); var x := PackedInt32Array()
	func quad(a: Vector3, b: Vector3, d: Vector3, e: Vector3, ca: Color, cb := ca, cd := ca, ce := ca) -> void:   # 表から見て時計回り
		var m := (d - a).cross(b - a).normalized(); if m == Vector3.ZERO: m = (e - a).cross(d - a).normalized()
		var k := v.size(); v.append_array([a, b, d, e]); n.append_array([m, m, m, m]); c.append_array([ca, cb, cd, ce]); x.append_array([k, k + 1, k + 2, k, k + 2, k + 3])
	func add(m: Mesh, at: Transform3D, col: Color) -> void:
		var a := m.surface_get_arrays(0); var k := v.size(); var t := Transform3D(at.basis.inverse().transposed(), Vector3.ZERO); v.append_array(at * (a[Mesh.ARRAY_VERTEX] as PackedVector3Array)); n.append_array(t * (a[Mesh.ARRAY_NORMAL] as PackedVector3Array)); var own := PackedColorArray(); own.resize(v.size() - k); own.fill(col); c.append_array(own)
		for i: int in a[Mesh.ARRAY_INDEX]: x.append(k + i)
	func box(w: float, h: float, d: float, at: Transform3D, col: Color) -> void: add(Shape.box(w, h, d), at, col)
	func rod(a: Vector3, b: Vector3, r0: float, r1: float, col: Color, seg := 12) -> void:
		var y := (b - a).normalized(); var z := y.cross(Vector3(.3, .2, .9)).normalized(); add(Shape.cyl(r1, r0, a.distance_to(b), seg), Transform3D(Basis(z, y, z.cross(y)), (a + b) / 2), col)
	func mesh() -> ArrayMesh:
		var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_NORMAL] = n; a[Mesh.ARRAY_COLOR] = c; a[Mesh.ARRAY_INDEX] = x; var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); m.surface_set_material(0, Works.brass()); return m
static var _brass: ShaderMaterial
static func brass() -> ShaderMaterial:
	if _brass == null: _brass = Shape.shader("works_brass")
	return _brass

# 歯車の当たり: 歯先までの、なめらかな輪と、軸。歯と腕をそのまま当てると、下に立つ人や、輪の内へ落ちた人を、回ってきた歯や腕が巻き込む
static func _tread(m: ArrayMesh, teeth: int, w: float) -> ArrayMesh:
	var r := teeth / 2.0; var hole := maxf(r - 1.2 - maxf(1.5, r * .13), r * .3); var v := PackedVector3Array()
	for band: Vector2 in [Vector2(hole, r + .95), Vector2(0, r * .17)]: for i in 64:
		var a := Vector3(cos(i * TAU / 64), 0, sin(i * TAU / 64)); var b := Vector3(cos((i + 1) * TAU / 64), 0, sin((i + 1) * TAU / 64)); var y := Vector3.UP * w / 2
		for q: Array in [[b * band.y + y, a * band.y + y, a * band.y - y, b * band.y - y], [a * band.y + y, b * band.y + y, b * band.x + y, a * band.x + y], [b * band.y - y, a * band.y - y, a * band.x - y, b * band.x - y], [a * band.x + y, b * band.x + y, b * band.x - y, a * band.x - y]]: v.append_array([q[0], q[1], q[2], q[0], q[2], q[3]])
	var o := []; o.resize(Mesh.ARRAY_MAX); o[Mesh.ARRAY_VERTEX] = v; o[Mesh.ARRAY_INDEX] = PackedInt32Array(range(v.size())); m.set_meta("parts", [[o, brass()]]); return m
# 噛み合う歯車。Y 軸まわりで、歯の中心の一つが +X を向く。m は歯一枚あたりの太さで、同じ m どうしが噛み合う。噛み合う円の半径は teeth * m / 2。faces は作る側 (壁に埋もれた物は、表だけ)
static func cog(teeth: int, m: float, w: float, spokes: int, kind := 0.0, faces := [1.0, -1.0]) -> ArrayMesh:
	var k := Kit.new(); var r := teeth * m / 2; var root := r - 1.2 * m; var tip := r + .95 * m; var hole := maxf(root - maxf(1.5 * m, r * .13), r * .3); var pitch := TAU / teeth; var h := w / 2; var b := minf(.12 * m, w * .1)
	var worn := Color(.95, .1, kind); var dull := Color(.35, .45, kind); var foul := Color(.05, 1, kind); var edge := Color(.8, .15, kind)
	var out := []   # 歯の輪郭: [角, 半径, 印]
	for i in teeth: for q in [[-.5, root, foul], [-.31, root, foul], [-.235, r, worn], [-.13, tip, edge], [.13, tip, edge], [.235, r, worn], [.31, root, foul]]: out.append([(i + q[0]) * pitch, q[1], q[2]])
	var at := func(q: Array, y: float, inset: float) -> Vector3: return Vector3(cos(q[0]), 0, sin(q[0])) * (q[1] - inset) + Vector3.UP * y
	for i in out.size():
		var p: Array = out[i]; var q: Array = out[(i + 1) % out.size()]
		k.quad(at.call(q, h - b, 0), at.call(p, h - b, 0), at.call(p, b - h, 0), at.call(q, b - h, 0), q[2], p[2], p[2], q[2])
		for s: float in faces:
			var e := [at.call(p, h * s, b), at.call(q, h * s, b), at.call(q, (h - b) * s, 0), at.call(p, (h - b) * s, 0)]; var f := [Vector3(cos(p[0]), 0, sin(p[0])) * hole + Vector3.UP * h * s, Vector3(cos(q[0]), 0, sin(q[0])) * hole + Vector3.UP * h * s, e[1], e[0]]
			if s > 0: e.reverse(); f.reverse()
			k.quad(e[0], e[1], e[2], e[3], edge); k.quad(f[0], f[1], f[2], f[3], dull)
		var c := Vector3(cos(p[0]), 0, sin(p[0])) * hole; var d := Vector3(cos(q[0]), 0, sin(q[0])) * hole; k.quad(c + Vector3.UP * h, d + Vector3.UP * h, d - Vector3.UP * h, c - Vector3.UP * h, foul)   # 輪の内側
	var hub := maxf(r * .17, m * .9)
	for s: float in faces:   # 輪の上の、一段高い帯と、鋲
		var wide := root - hole; var band := TorusMesh.new(); band.inner_radius = hole + wide * .18; band.outer_radius = hole + wide * .40; band.rings = mini(teeth * 2, 64); band.ring_segments = 6; k.add(band, Transform3D(Basis.from_scale(Vector3(1, .9, 1)), Vector3.UP * s * h), Color(.7, .3, kind))
		for i in teeth: if teeth < 30 and i % 2: continue
		else: var a := (i + .5) * pitch; k.add(Shape.ball(.17 * m, .3 * m, 6), Transform3D(Basis(), Vector3(cos(a), 0, sin(a)) * (hole + wide * .72) + Vector3.UP * s * h), Color(.75, .5, .5))
	for i in spokes:
		var bs := Basis(Vector3.UP, i * TAU / spokes); var from := hub * .8; var to := hole + .1 * m; var len := to - from
		k.box(len, w * .34, r * .105, Transform3D(bs, bs.x * (from + len / 2)), Color(.3, .5, kind))
		for s: float in [-1.0, 1.0]: k.box(len, w * .72, r * .022, Transform3D(bs, bs.x * (from + len / 2) + bs.z * s * r * .052), Color(.55, .35, kind))   # 両側の立ち上がり
		k.add(Shape.cyl(r * .085, r * .085, w * .8, 14), Transform3D(bs, bs.x * (to - r * .02)), Color(.5, .4, kind))
	k.add(Shape.cyl(hub, hub, w * 1.25, 28), Transform3D(), Color(.45, .5, kind)); k.add(Shape.cyl(hub * .66, hub * .66, w * 1.5, 24), Transform3D(), Color(.8, .3, .5)); k.add(Shape.cyl(hub * .36, hub * .36, w * 1.9, 18), Transform3D(), Color(.7, .4, 1))
	for i in 8: var a := i * TAU / 8; for s: float in faces: k.add(Shape.cyl(hub * .09, hub * .09, w * .1, 6), Transform3D(Basis(), Vector3(cos(a), 0, sin(a)) * hub * .83 + Vector3.UP * s * w * .66), Color(.8, .4, 1))
	return k.mesh()

# --- 大歯車の列 --- 軸はみな x。どれも同じ歯の太さ (1 m) で、実際に噛み合って回る
const AXLE := Basis(Vector3(0, -1, 0), Vector3(1, 0, 0), Vector3(0, 0, 1))   # 歯車の Y を、節の x へ。角 a の歯は、節の (0, -cos a, sin a) を向く
func _train() -> void:
	var big := [HUB, 40, LAP, 0.0]
	var up := _mesh(big, deg_to_rad(118), 16); var top := _mesh(up, deg_to_rad(168), 11)
	var low := _mesh(big, deg_to_rad(-58), 12); var side := _mesh(low, deg_to_rad(-150), 9)
	_soon([_wheel.bind(big, 3.4, 6, 0.0, true), _wheel.bind(up, 3.0, 5, .5), _wheel.bind(top, 3.0, 4, 0.0), _wheel.bind(low, 3.0, 4, 1.0, true), _wheel.bind(side, 3.0, 3, 0.0), _frame.bind([up, top, low, side])])
func _frame(small: Array) -> void:
	var k := Kit.new(); var iron := Color(.3, .6, 1); var rub := Color(.75, .3, .5)   # 軸と、それを支える脚
	k.rod(HUB + Vector3(-5.5, 0, 0), HUB + Vector3(9.5, 0, 0), 1.0, 1.0, Color(.7, .35, 1), 24)
	for x: float in [-4.6, 8.4]:
		for s in [-1, 1]: k.rod(HUB + Vector3(x, -19.6, s * 7.5), HUB + Vector3(x, .4, s * .6), .85, .6, iron); k.box(2.4, .5, 2.4, Transform3D(Basis(), HUB + Vector3(x, -18.9, s * 7.4)), iron)
		k.rod(HUB + Vector3(x, -9, -3.9), HUB + Vector3(x, -9, 3.9), .4, .4, iron); k.add(Shape.cyl(1.9, 1.9, 1.5, 24), Transform3D(Basis(Vector3.BACK, PI / 2), HUB + Vector3(x, 0, 0)), rub)
	for q: Array in small: k.rod(q[0] + Vector3(-2.6, 0, 0), q[0] + Vector3(3.2, 0, 0), .5, .5, Color(.7, .4, 1)); 
	# 上の段へ渡る橋。受け台が、その端をかすめて上がっていく
	var y := -7.8; var z := HUB.z - sqrt(SEAT * SEAT - (y - HUB.y) ** 2)
	k.box(19.6, .3, 3.2, Transform3D(Basis(), Vector3(DECK + 1.6 + 9.8, y - .15, z)), Color(.6, .4, 0)); for i in 13: k.box(.12, .1, 3.0, Transform3D(Basis(), Vector3(DECK + 2.2 + i * 1.55, y + .02, z)), Color(.9, .2, .5))
	k.box(2.8, .3, 6.4, Transform3D(Basis(), Vector3(DECK + 3.0, y - .16, z)), Color(.5, .4, 0))   # 受け台のどこに立っていても降りられるように、橋の端は広い
	for s in [-1, 1]: k.box(19.5, .5, .16, Transform3D(Basis(), Vector3(DECK + 11.45, y - .3, z + s * 1.6)), Color(.5, .5, 1))
	for i in 3: k.rod(Vector3(DECK + 5 + i * 5, -20, z + 1.2 * (i % 2 * 2 - 1)), Vector3(DECK + 5 + i * 5, y - .3, z), .28, .22, iron)
	_put(k.mesh(), Transform3D.IDENTITY, true)
func _seat() -> void:
	var s := Kit.new(); s.box(3.0, .28, 3.0, Transform3D(Basis(), Vector3.DOWN * .14), Color(.45, .5, 1))   # 受け台。上の面が、節の原点
	for e in 4: var bs := Basis(Vector3.UP, e * PI / 2); s.box(3.1, .42, .14, Transform3D(bs, bs.z * 1.5 + Vector3.DOWN * .2), Color(.9, .2, .5))
	for i in 5: s.box(2.7, .05, .1, Transform3D(Basis(), Vector3(0, .01, i * .55 - 1.1)), Color(.95, .1, 0))
	s.rod(Vector3(-1.4, -.5, 0), Vector3(-2.6, -.5, 0), .34, .34, Color(.6, .4, 1)); s.box(.5, .7, 1.6, Transform3D(Basis(), Vector3(-1.2, -.45, 0)), Color(.4, .5, .5)); var m := s.mesh()
	for i in SEATS: _seats.append(_put(m, Transform3D.IDENTITY, true)); _seats[i].set_meta("roam", true)
# [中心, 歯の数, 一回りの秒, 角] の歯車を置く
func _wheel(q: Array, w: float, spokes: int, kind: float, solid := false) -> void:
	var m := cog(q[1], 1.0, w, spokes, kind); var n := _put(_tread(m, q[1], w) if solid else m, Transform3D(AXLE, q[0]), solid); _spin.append([n, Transform3D(AXLE, q[0]), q[2], q[3]])
# a の歯車の、角 way の側に噛み合う、歯が teeth 枚の歯車。歯と谷がちょうど向き合う角で置く
static func _mesh(a: Array, way: float, teeth: int) -> Array:
	var far: float = (a[1] + teeth) / 2.0; var k: float = float(a[1]) / teeth; return [a[0] + Vector3(0, -cos(way), sin(way)) * far, teeth, -a[2] / k, -(way + PI + PI / teeth) - (a[3] + way) * k]

# --- 壁に埋もれた物 ---
func _embed() -> void:   # 壁に埋もれた歯車。形は四つだけで、大きさを変えて使い回す
	var forms := []; var next: Array[Callable] = []
	for q: Array in [[12, 4, .5], [16, 5, 0.0], [20, 6, 1.0], [16, 4, .5]]: next.append(func() -> void: forms.append([cog(q[0], 1.0, 3.2, q[1], q[2], [1.0]), q[0] / 2.0]))
	next.append(_bury.bind(forms)); _soon(next)
func _bury(forms: Array) -> void:
	var k := Kit.new(); var rng := RandomNumberGenerator.new(); rng.seed = 5
	for q: Array in Pamukkale.gears:
		var y: Vector3 = q[1]; var x := y.cross(Vector3.UP).normalized(); var at := Transform3D(Basis(x, y, x.cross(y)), q[0] - y * q[4]); var form: Array = forms[rng.randi() % 4]; var n := _put(form[0], at)
		_spin.append([n, at * Transform3D(Basis.from_scale(Vector3.ONE * (q[2] / form[1])), Vector3.ZERO), q[3] if q[3] != 0 else INF, rng.randf() * TAU]); if q[3] != 0: k.rod(q[0] - y * minf(2.5, q[2]), q[0] - y * q[4], q[2] * .13, q[2] * .13, Color(.6, .5, 1))
	_put(k.mesh(), Transform3D.IDENTITY)
func _pipes() -> void:
	var k := Kit.new(); var next: Array[Callable] = []
	for q: Array in Pamukkale.pipes: next.append(_pipe.bind(k, q[2], q[0], [0.0, .5, 1.0][int(q[1])]))
	for q: Array in Pamukkale.lights: next.append(_lantern.bind(k, q[0], q[1]))
	next.append(_lanes.bind(k)); _soon(next)
func _lanes(k: Kit) -> void:
	for q: Vector3 in LANES: _lantern(k, q + Vector3(.42, 0, 0), Vector3.LEFT, 1.7); k.rod(q + Vector3(.42, -2.9, 0), q + Vector3(.42, .5, 0), .075, .045, Color(.4, .5, 1), 8); k.add(Shape.cyl(.1, .17, .4, 8), Transform3D(Basis(), q + Vector3(.42, -2.6, 0)), Color(.4, .5, 1))
	k.quad(Vector3(11.2, -20.7, .8), Vector3(16.8, -20.7, .8), Vector3(16.8, -20.7, 27.2), Vector3(11.2, -20.7, 27.2), Color(1, 0, 1))   # 大歯車のみぞにたまった湯。明るい海の面を隠す
	_ducts = _put(k.mesh(), Transform3D.IDENTITY)
const LANES: Array[Vector3] = [Vector3(25.7, -11.3, 7.6), Vector3(25.8, -11.3, 14.4), Vector3(35.6, -5.3, -.4), Vector3(35.7, -5.3, 6.8), Vector3(35.8, -5.3, 14), Vector3(35.8, -5.3, 20.6)]   # 街の道ばたの灯りの火。明るさは works.gdshaderinc の LANE
static func _lantern(k: Kit, from: Vector3, y: Vector3, big := 1.0) -> void:   # 小さな灯り: 腕と、火と、かご
	var at := from + y * .42; var fit := Basis.from_scale(Vector3.ONE * big); k.rod(from - y * .2 + Vector3.UP * .22, at + Vector3.UP * .22, .03, .03, Color(.6, .4, 0), 6); k.add(Shape.ball(.085, .2, 8), Transform3D(fit, at), Color(1, 0, .66)); k.add(Shape.cyl(.03, .15, .1, 10), Transform3D(fit, at + Vector3.UP * .17 * big), Color(.8, .3, 0)); k.add(Shape.cyl(.12, .12, .05, 10), Transform3D(fit, at + Vector3.DOWN * .15 * big), Color(.8, .3, 0))
	for i in 4: var d := Vector3.RIGHT.rotated(Vector3.UP, i * TAU / 4 + .4) * .115 * big; k.rod(at + d + Vector3.DOWN * .14 * big, at + d + Vector3.UP * .14 * big, .01, .01, Color(.7, .3, 0), 4)
# 岩から出て、壁を伝い、岩へ入る管。ところどころを、壁に打った留め具が抱える
static func _pipe(k: Kit, pts: Array, w: float, kind: float) -> void:
	var c := Curve3D.new(); c.bake_interval = .2; var lit := func(i: int) -> float: return 1 - clampf(pts[clampi(i, 0, pts.size() - 1)][3] / 4, 0, 1)
	for i in pts.size(): var t: Vector3 = (pts[mini(i + 1, pts.size() - 1)][0] - pts[maxi(i - 1, 0)][0]) / 6; c.add_point(pts[i][0], -t, t)
	var far := c.get_baked_length(); var steps := maxi(int(far / maxf(1.1, w * 2.5)), 2); var seg := 10 if w > .15 else 6; var side := Vector3.ZERO
	for i in steps + 1:
		var d := far * i / steps; var at := c.sample_baked(d); var y := (c.sample_baked(minf(d + .1, far)) - c.sample_baked(maxf(d - .1, 0))).normalized(); side = (side if side else y.cross(Vector3(.2, 1, .1))).slide(y).normalized(); var dim: float = lit.call(int(float(i) / steps * pts.size())); var at0 := k.v.size()
		for j in seg:
			var out := side.rotated(y, j * TAU / seg); k.v.append(at + out * w); k.n.append(out); k.c.append(Color(.45 + .3 * out.y, .5 - .3 * out.y, kind, dim)); var u := (j + 1) % seg
			if i > 0: k.x.append_array([at0 - seg + j, at0 + u, at0 + j, at0 - seg + j, at0 - seg + u, at0 + u])
	for i in range(2, pts.size() - 2, maxi(3, int(pts.size() * 2.6 / far))):   # 継ぎ手と、壁に打った留め具
		var at: Vector3 = pts[i][0]; var y: Vector3 = (pts[i + 1][0] - pts[i - 1][0]).normalized(); var wall: Vector3 = (pts[i][1] as Vector3).slide(y).normalized(); var dim: float = lit.call(i); var x := y.cross(wall); var gap: float = pts[i][2]
		k.rod(at - y * w * .5, at + y * w * .5, w * 1.3, w * 1.3, Color(.8, .4, kind, dim), 10); k.box(w * 2.2, gap + .3, w * .6, Transform3D(Basis(x, wall, y), at + wall * (gap + .3) / 2), Color(.3, .6, 1, dim)); k.box(w * 4, .1, w * 1.6, Transform3D(Basis(x, wall, y), at + wall * gap), Color(.4, .5, 1, dim))

func _stairs() -> void: _soon(Stairs.todo(func(m: ArrayMesh) -> void: _put(m, Transform3D.IDENTITY, true)))   # 階段 (stairs.gd)

# --- 街の一角 --- 煤町の形を小さくして、二つの段に置く。奥の列は、岩に半ば埋もれる [形の番号, x, z, 段の高さ, 大きさ, 向き]
const HOMES := [[1, 28.8, 4.4, -14.0, .42, 0.0], [2, 28.6, 10.8, -14.0, .42, 0.0], [1, 28.9, 17.8, -14.0, .44, 0.0], [2, 38.6, 3.0, -8.0, .42, 0.0], [0, 39.2, 10.4, -8.0, .34, 0.0], [1, 38.9, 17.6, -8.0, .46, 0.0], [2, 43.4, 6.6, -8.0, .56, 0.0], [1, 44.2, 14.0, -8.0, .62, 0.0], [6, 42.6, 22.0, -8.0, .62, 0.0]]
static var _indoor := {}
# 丘の中の明かりで照らす、同じ絵の材質
static func indoors(m: Material) -> Material:
	if not m is ShaderMaterial or m.shader.resource_path.ends_with("steam.gdshader"): return m
	if _indoor.has(m): return _indoor[m]
	var file: String = m.shader.resource_path; if not file.ends_with("building.gdshader"): _indoor[file] = brass().shader   # 家の壁と窓のほかは、歯車と同じ金物
	if not _indoor.has(file):
		var s := Shader.new(); var code: String = m.shader.code.replace("render_mode cull_back;", "").replace("shader_type spatial;", "shader_type spatial;\nrender_mode specular_disabled,cull_back,ambient_light_disabled,fog_disabled;\n#include \"works.gdshaderinc\"").replace("float day=clamp(length(haze_col)*1.3,0.0,1.0);", "float day=0.0;").replace("vec3(0.42,0.39,0.35)", "vec3(0.055,0.048,0.042)").replace("id=float(INSTANCE_ID);", "id=floor((works_to*MODEL_MATRIX[3]).z+0.15);").replace("sin(q.y*70.0)", "sin(q.y*26.0)").replace("vec3(2.4,1.5,0.7)", "vec3(1.5)").replace("step(1.0-lit_rate,rnd)", "step(1.0-lit_rate-0.2*ground,rnd)").replace("smoothstep(0.09,0.07,min(edge.x,edge.y)),mull*(1.0-door)", "smoothstep(0.09,0.07,min(edge.x,edge.y)),max(mull,smoothstep(0.03,0.02,abs(in_f.y-0.64)*(r.w-r.z)*cell.y)*step(rivet,0.5))*(1.0-door)").replace("inn=mix(inn*vec3(0.10,0.12,0.15),inn*lit_c,on);", ROOM).replace("haze_col*1.15", "vec3(0.05)").replace("haze_col*vec3(0.42,0.6,1.0)*0.75", "vec3(0.10,0.07,0.05)")
		var at := code.rfind("ALBEDO=enc(ALBEDO);"); code = code.insert(at, "{ vec3 wn=normalize(mat3(works_to)*mat3(INV_VIEW_MATRIX)*NORMAL), wq=(works_to*INV_VIEW_MATRIX*vec4(VERTEX,1.0)).xyz; vec3 wl, wm; works_shine(wq,wn,reflect(normalize(wq-(works_to*vec4(CAMERA_POSITION_WORLD,1.0)).xyz),wn),ROUGHNESS,wl,wm); EMISSION+=ALBEDO*(wl*0.55+works_street(wq,wn)*1.3)+0.45*METALLIC*ALBEDO*min(vec3(1.5),wm); ALBEDO*=0.3; EMISSION=mix(EMISSION,vec3(0.17,0.125,0.085),1.0-exp(-max(length(VERTEX)-8.0,0.0)*0.0075)); }\n\t")
		s.code = code.replace("#include \"", "#include \"res://shaders/"); _indoor[file] = s
	var o: ShaderMaterial = m.duplicate(); o.shader = _indoor[file]; _indoor[m] = o
	if file.ends_with("building.gdshader"): o.set_shader_parameter("base", Color(.40, .25, .15) if m.get_shader_parameter("rivet") else Color(.30, .185, .15))
	else: var c: Color = m.get_shader_parameter("base"); o.set_shader_parameter("coat", Vector4(.35, .5, 1, 1) if c.get_luminance() < .2 and c.s < .2 else Vector4(.22, .62, .5, 1) if float(m.get_shader_parameter("metal")) > .8 else Vector4(.6, .3, 0, 1))   # 骨組みは鉄、屋根と飾りは緑青のふいた銅、ほかは真鍮
	return o
# 窓の奥: 部屋ごとに明るさの違う灯りが一つ。離れるほど暗く、窓の両脇には布が下がる
const ROOM := "float own=fract(rnd*57.3); vec3 bulb=vec3(room.x*(0.3+0.4*rr),room.y*0.62,room.z*(0.3+0.4*own)); float bd=length(hit-bulb); inn*=mix(0.5,(0.10+0.90*own*own)*(1.5/(1.0+0.9*bd*bd)+0.05),on); inn=mix(inn,vec3(0.34,0.27,0.17)*(0.10+0.6*own)*(0.35+0.9*exp(-2.5*abs(in_f.y-0.5))),blind*on); float hem=(0.10+0.32*hash13(vec3(ij,id+33.0)))*(1.0-0.35*in_f.y), side_x=min(in_f.x,1.0-in_f.x), cloth=smoothstep(hem+0.02,hem-0.02,side_x)*step(0.3,hash13(vec3(ij,id+31.0)))*(1.0-ground)*step(rivet,0.5); inn=mix(inn,mix(vec3(0.40,0.10,0.06),vec3(0.36,0.30,0.20),rr)*(0.55+0.45*sin(in_f.x*62.0+rr*9.0))*(0.05+0.30*own*own),cloth); inn=mix(inn*vec3(0.35,0.42,0.50),inn*vec3(1.0,0.47,0.15),on);"
func _town() -> void:
	var plan := Themes.build("steam"); var by := {}
	var fit := func(parts: Array) -> ArrayMesh: return Shape.merge(parts.filter(func(e): return not (e[2] is ShaderMaterial and e[2].shader.resource_path.ends_with("steam.gdshader"))).map(func(e): return [e[0], e[1], indoors(e[2])]))
	for q: Array in HOMES:
		if not by.has(q[0]): by[q[0]] = fit.call(plan.kinds[q[0]][0])
		_put(by[q[0]], Transform3D(Basis(Vector3.UP, q[5] - PI / 2).scaled(Vector3.ONE * q[4]), Vector3(q[1], q[3], q[2])), true)
	var ship: ArrayMesh = fit.call(plan.movers[0][0]); for i in 2: _ships.append(_put(ship, Transform3D.IDENTITY))

# --- 湯気 --- 街の煙突と、床の口から
func _fumes() -> void:
	for q in [["machine", Vector3(14, -14, 14), .5, 1.0], ["steam", Vector3(30, -8, 12), .55, 1.0], ["steam", Vector3(8, -18, -22), .3, .8]]:   # 歯車の回る音と、湯気の音
		var a := AudioStreamPlayer3D.new(); a.stream = Sound.loop(q[0]); a.position = q[1]; a.volume_linear = q[2]; a.pitch_scale = q[3]; a.bus = &"Out"; a.unit_size = 14; a.max_distance = 75; a.autoplay = true; add_child(a)
	var at: Array[Vector3] = [Vector3(28.6, -4.6, 10.8), Vector3(38.9, 4.4, 17.6), Vector3(38.6, 1.4, 3), Vector3(28.9, -2.4, 17.8), Vector3(5, -20, 31), Vector3(6, -20, -6), Vector3(-9, -20, -31), Vector3(13.5, -21, 4)]; var o := Town._puffs(at.size())
	for i in at.size(): o.multimesh.set_instance_transform(i, Shape.at(at[i].y, at[i].x, at[i].z))
	add_child(o); _plume = Town._puffs(1); _plume.multimesh.set_instance_transform(0, Shape.at(4.5, 59.5, -10.2)); hill.add_child(_plume)

# --- 動き ---
func _pose() -> void:
	for q in _spin: q[0].transform = q[1] * Transform3D(Basis(Vector3.UP, fposmod(TAU * t / q[2] + q[3], TAU)), Vector3.ZERO)
	for i in SEATS: var a := i * TAU / SEATS - TAU * t / LAP; _seats[i].transform = Shape.at(HUB.y - cos(a) * SEAT, DECK, HUB.z + sin(a) * SEAT)
	for i in _ships.size(): var a := t * TAU / 95 + i * 2.6; var r := 6.5 + i * 2; _ships[i].transform = Transform3D(Basis(Vector3.UP, -a + PI).scaled(Vector3.ONE * (.2 - i * .05)), Vector3(32 + cos(a) * r, 2.0 + i * 3 + .5 * sin(t * .5 + i), 14 + sin(a) * r * 1.6))
	_rock.set_shader_parameter("turn", fposmod(TAU * t / LAP, TAU))
# 街の段の上か。ここでは技を使えない (magic.gd)。坂と、その下の床では使える
func town(pos: Vector3) -> bool: var l := hill.transform.affine_inverse() * pos; return l.x > 22.5 + .008 * (l.z - 14) ** 2 and l.x < 46 and l.y > -14.6 and l.y < 20 and l.z > -14
# 入口の見えない奥では、カメラが見る距離を縮めて、丘の外の世界を描かない。いちばん長く見通せるのは通路で、98 m ほど
const SEALED := 110.0
var _far := 0.0   # 縮める前の距離。縮めていなければ 0
func _seal(on: bool) -> void:
	if on == (_far > 0): return
	var cam := get_viewport().get_camera_3d(); if cam == null: return
	if on: _far = cam.far; cam.far = SEALED
	else: cam.far = _far; _far = 0
# cam: 星の中心からのカメラの場所。walker は、歩いている時だけ
func tick(cam: Vector3, dt: float, walker: Walker, warm: Prewarm = null) -> void:
	var far := cam.distance_to(hill.transform * Vector3(62, 4, -10)); var inside := far < NEAR; if far < SOON: make(inside); _ready_looks(warm)
	var at := hill.transform.affine_inverse() * cam; var cave := inside and land.cave_at(cam) != null; _seal(cave and (at.x < 44 or at.y < -4))
	var away := inside and not cave and far > 12; if away != _away: _away = away; _rock.set_shader_parameter("away", 1.0 if away else 0.0)
	visible = inside; var deep := inside and at.x < 60 and not _away   # 入口の外から見えるのは、通路のはじめの管だけ
	if deep != _deep: _deep = deep; _show()
	if not inside and _open: _open = false; _rock.shader = FAR; RenderingServer.global_shader_parameter_set("works_to", Projection(Vector4.ZERO, Vector4.ZERO, Vector4.ZERO, Vector4.ZERO))
	if not inside: return
	_open = true; var look := ROCK if _fit > 1 else _plain if _plain else FAR; if _rock.shader != look: _rock.shader = look
	RenderingServer.global_shader_parameter_set("works_to", Projection(hill.global_transform.affine_inverse()))
	if not _deep: t += dt; return   # 外からは、動く物が一つも見えない。姿勢と当たりは、入る時に置き直す
	var ride := -1; var l := Vector3.ZERO
	if walker and walker.grounded: l = hill.transform.affine_inverse() * (walker.pos - land.position); ride = _seats.find_custom(func(m: MeshInstance3D) -> bool: var d := l - m.position; return absf(d.x) < 1.6 and absf(d.z) < 1.6 and absf(d.y) < .35)
	var was := _seats[ride].position if ride >= 0 else Vector3.ZERO
	t += dt; _pose(); land.rocks.turned(hill)
	if ride >= 0: walker.pos += hill.basis * (_seats[ride].position - was)   # 受け台に立つ人を、一緒に運ぶ
