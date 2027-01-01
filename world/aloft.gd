class_name Aloft extends Node3D
# 武陵源の奥の、浮いた街の別世界。まん中の石柱の根もとの裂け目から入り、昇る石に乗って、上と下に同じ空のある所へ出る
# ほんとうは、ずっと上の空にある。昇る途中で、乗っている人を、石と穴ごと RISE m 上へ移す。中にいる間だけ現れるので、外からは見えず、鳥で通っても何もない
# 街の床は透けていて、下に同じ街がさかさに建つ。浮く石も群れも、下で同じように動く。だから鏡に見えるのに、自分だけが映らない
# 形は aloft.res に作り置く (aloft_bake.gd)。近づいたら裏で読み、一コマに一つずつ置き、離れたら放す。この節の座標は、昇る穴のまん中が原点で、街が -z の側
# ここだけの動きは二つ。昇り降りする石 (_ride) と、落ちた人を足場へ戻す風 (_lift)
const FILE := "res://world/aloft.res"
const RISE := 3400.0         # 地上の穴から、別世界の穴までの高さ。鳥の飛べる高さ (Loft.TOP) より、ずっと上
const TOP := 96.0; const HOLE := 5.5      # 穴の上の口の高さと半径。出た所の床の高さ
const MID := 50.0            # ここまで昇ったら、上へ移す
const TOWN := Vector3(-18, 108, -176); const SPAN := 104.0   # 街のまん中と、守りの円の広さ
const FIELD := Vector3(147, 102, -114); const WIDE := 44.0   # 怪物の足場
const PAD := 25.0            # 出た所の足場の半径
const FAR := 900.0           # 空の絵までの遠さ
const SOON := 260.0; const GONE := 420.0  # 読みはじめる近さと、放す遠さ
const ROUND := 7514.0        # 星の中心から、出た所の床までの隔たり。足場はどれも、自分の真下が星の中心を向くように、わずかに傾く

# 中か外かは、裂け目から昇ったかどうかだけで決まる
class Above extends Cave:
	var on := false
	func into(pos: Vector3) -> float: return 100.0 if on and pos.distance_to(node.position) < FAR else -1.0
	func marks(_rocks: Footing, _pos: Vector3, _r: float) -> Array[Vector3]: return []
	func over(_rocks: Footing, _pos: Vector3) -> bool: return false   # 山の中にはない
# 街の守りの円。家も住人も持たない
class Keep extends City:
	func roof() -> float: return 150.0

var p: Planet; var host: MeshInstance3D; var well: Cave; var sky: Above; var town: Keep
var stone := MeshInstance3D.new()          # 昇る石
var _res: Resource; var _todo: Array[Callable] = []; var _rocks: Array[Footing.Rock] = []; var _inside: Array[Node3D] = []; var _asked := false; var _skins := {}
var _hole: Node3D; var _veil: MeshInstance3D; var _sight := 0.0   # _sight: 地上で見える遠さ
var _t := -1.0; var _up := true; var _still := 0.0; var _armed := true   # 乗ってからの秒 (-1 なら止まっている)、昇りか、石に立っている秒、一度石を離れたか
var _spot := Vector3.ZERO; var _seen := Vector3.ZERO; var _since := 0.0; var _fell := -1.0; var _from := Vector3.ZERO; var _speed := 0.0   # 戻す所、次の候補、その秒 / 風に受けられてからの秒、その始まり

static func on(v: Vector3) -> Transform3D:   # 別世界の座標 v に、まっすぐ立つ置き方
	var up := Vector3(v.x, ROUND, v.z).normalized(); return Transform3D(Basis(Quaternion(Vector3.UP, up)), up * (ROUND + v.y - TOP) - Vector3.UP * (ROUND - TOP))

func _init(planet: Planet, n: MeshInstance3D) -> void:
	p = planet; host = n; set_meta("name", ""); var way: Array[Vector4] = []; way.assign(n.mesh.get_meta("path")); well = Cave.new(n, way); p.caves.append(well)
	var out := Vector2(way[0].x, way[0].z).normalized(); transform = n.transform * Transform3D(Basis(Vector3.UP, atan2(out.x, out.y)), Vector3.UP * RISE)   # 入った人の正面が、街の側
	sky = Above.new(self, [Vector4(0, TOP, 0, PAD), Vector4(FIELD.x, FIELD.y, FIELD.z, WIDE)] as Array[Vector4]); var at := on(FIELD).origin; sky.path[1] = Vector4(at.x, at.y, at.z, WIDE); sky.mouth = well.mouth; sky.out = well.out; sky.song = "sky"; p.caves.append(sky)
	sky.stuff = Stuff.new({"base": Vector3(.40, .40, .39), "cut": Vector3(.50, .48, .45), "high": Vector3(.58, .64, .72), "low": Vector3(.36, .42, .50), "key": Vector3(.48, .44, .38), "spring": .5, "tone": 1.3})   # 空に照らされた、白い割れ石
	p.dwellers.append([sky, func(game: Game, star: Planet, c: Cave, key: String) -> Denizen: return Lacquer.new(game, star, c, key), Lacquer.stock])
	var o := transform * on(TOWN).origin; town = Keep.new(o.normalized(), 0, o.length(), SPAN); town.set_process(false); p.add_child(town); p.aloft = self
func turn() -> Basis: return (p.global_basis * basis).inverse()
func inside() -> bool: return sky.on

# --- 描き方 ---
static var _art: Array[ViewportTexture] = []; static var _desk: Array[SubViewport] = []
static func skin(file: String, q: Dictionary) -> ShaderMaterial:
	var m := Shape.shader(file, q); if _art.size() == 2: m.set_shader_parameter("clouds", _art[0]); m.set_shader_parameter("tile", _art[1])
	m.set_shader_parameter("ground", load("res://world/ground.png")); return m
func _draw_art() -> void:   # 雲と割れた板は、一度だけ絵に描いておく
	if _desk.size() == 2 and is_instance_valid(_desk[0]): return
	_art.clear(); _desk.clear()
	for k in 2:
		var v := SubViewport.new(); v.size = Vector2i.ONE * [1280, 768][k]; v.disable_3d = true; v.transparent_bg = true; v.render_target_update_mode = SubViewport.UPDATE_ONCE; var c := ColorRect.new(); c.size = v.size; c.material = Shape.shader("aloft_bake", {"kind": k}); v.add_child(c); add_child(v); _desk.append(v); _art.append(v.get_texture())
	_lining().set_shader_parameter("tile", _art[1])
func _lining() -> ShaderMaterial: return Pillars.mesh().surface_get_material(1)   # 裂け目と穴の中。石柱の形が持つ
func _skin(name_: String, file: String, q: Dictionary) -> ShaderMaterial:
	if not _skins.has(name_): _draw_art(); _skins[name_] = skin(file, q.merged({"turn": turn()})); _skins[name_].render_priority = int(name_ == "glass")
	return _skins[name_]
func arena_skin() -> ShaderMaterial: return _skin("arena", "aloft", {"kind": 0})
# 初めて描く時に止まる物の見本 (prewarm.gd)
static func kit() -> Node3D:
	var top := Node3D.new(); var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for v: Vector3 in [Vector3.ZERO, Vector3.RIGHT, Vector3.UP]: st.set_normal(Vector3.BACK); st.set_color(Color.WHITE); st.set_uv(Vector2.ZERO); st.add_vertex(v)
	st.index(); var m := st.commit()
	for file: String in ["aloft", "aloft_glass"]: var n := MeshInstance3D.new(); n.mesh = m; n.material_override = skin(file, {}); top.add_child(n)
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true; mm.mesh = m; mm.instance_count = 1; mm.set_instance_transform(0, Transform3D()); var b := MultiMeshInstance3D.new(); b.multimesh = mm; b.material_override = skin("aloft", {"many": true}); top.add_child(b)
	for n: GeometryInstance3D in top.get_children(): n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return top

# --- 置く --- 中にいる間だけ見せる物は _inside に入れる
func _put(to: Node3D, mesh: Mesh, m: Material, at := Transform3D(), solid := false) -> MeshInstance3D:
	var n := MeshInstance3D.new(); n.mesh = mesh; n.material_override = m; n.transform = at; n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; to.add_child(n)
	if solid: var q := Footing.Rock.new(n, null, self); _rocks.append(q); p.rocks.bring(q)
	return n
func _stage(at := Transform3D()) -> Node3D: var n := Node3D.new(); n.transform = at; n.visible = sky.on; add_child(n); _inside.append(n); return n
func _plan() -> void:
	var get_ := func(k: String) -> Mesh: return _res.get_meta(k)
	var flat := on(TOWN); var real := _stage(); var below := _stage(flat * Transform3D(Basis.from_scale(Vector3(1, -1, 1)), Vector3.ZERO) * flat.affine_inverse())   # below: 街の床をはさんだ、さかさの景色
	_todo = [func() -> void: stone.mesh = get_.call("stone"); stone.material_override = _skin("stone", "aloft", {"kind": 5}); stone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(stone); _seat(),
		func() -> void: _hole = Node3D.new(); _hole.transform.basis = basis.inverse() * host.basis; add_child(_hole); _put(_hole, get_.call("well"), _skin("well", "aloft", {"kind": 2})); _hole.hide(),
		func() -> void: var q := QuadMesh.new(); q.size = Vector2.ONE * HOLE * 2.1; q.orientation = PlaneMesh.FACE_Y; q.flip_faces = true; _veil = _put(self, q, _skin("veil", "aloft_glass", {"kind": 1}), Transform3D(Basis(), Vector3.UP * (TOP - .4))); _veil.hide(),
		func() -> void: var d := SphereMesh.new(); d.radius = FAR; d.height = FAR * 2; d.radial_segments = 48; d.rings = 24; d.flip_faces = true; _put(real, d, _skin("dome", "aloft", {"kind": 3}), flat),
		func() -> void: _put(real, get_.call("start"), _skin("pale", "aloft", {"kind": 0}), on(Vector3(0, TOP, 0)), true),
		func() -> void: _put(real, get_.call("plug"), null, on(Vector3(0, TOP, 0)), true).hide(),
		func() -> void: _put(real, get_.call("arena"), arena_skin(), on(FIELD), true),
		func() -> void: _put(real, get_.call("steps"), _skin("pale", "aloft", {"kind": 0}), Transform3D(), true); _put(real, get_.call("road"), _skin("town", "aloft", {"kind": 1})); _put(real, get_.call("walk"), null, Transform3D(), true).hide(),
		func() -> void: for to: Node3D in [real, below]: _put(to, get_.call("town"), _skin("town", "aloft", {"kind": 1}), flat),
		func() -> void: _put(real, get_.call("glass"), _skin("glass", "aloft_glass", {"kind": 0}), flat); _put(real, get_.call("floor"), null, flat, true).hide(),
		func() -> void: for i in 4: _drift(real, below, get_.call("form%d" % i), i),
		func() -> void: _flock(real, below, get_.call("sliver"), flat)]
func _many(to: Array, mesh: Mesh, m: Material, at: Array, own: Array) -> void:
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true; mm.mesh = mesh; mm.instance_count = at.size()
	for i in at.size(): mm.set_instance_transform(i, at[i]); mm.set_instance_custom_data(i, own[i])
	for n: Node3D in to: var b := MultiMeshInstance3D.new(); b.multimesh = mm; b.material_override = m; b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; b.custom_aabb = AABB(Vector3.ONE * -FAR, Vector3.ONE * FAR * 2); n.add_child(b)
# 浮く石。床より上に置くと、さかさの景色が下の半分を受け持つ
func _drift(real: Node3D, below: Node3D, mesh: Mesh, k: int) -> void:
	var r := RandomNumberGenerator.new(); r.seed = 5 + k; var at := []; var own := []
	while at.size() < 15:
		var a := r.randf() * TAU; var far := r.randf_range(125, 560); var v := TOWN + Vector3(cos(a) * far, r.randf_range(.0, .5) * far + 8, sin(a) * far)
		if Vector2(v.x, v.z).length() < 75 or Vector2(v.x - FIELD.x, v.z - FIELD.z).length() < 90 or absf(v.x) < 60 and v.z < 0 and v.z > -190 and v.y < TOWN.y + 60 or Geometry2D.get_closest_point_to_segment(Vector2(v.x, v.z), Vector2.ZERO, Vector2(FIELD.x, FIELD.z)).distance_to(Vector2(v.x, v.z)) < 40: continue
		var s := r.randf_range(4, 15) * (1 + far / 500); at.append(on(v) * Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3.ONE * s) * (Basis(Vector3.RIGHT, PI) if r.randf() < .3 else Basis()), Vector3.ZERO)); own.append(Color(r.randf() * TAU, r.randf_range(.1, .3), r.randf_range(.15, .4), s))
	_many([real, below], mesh, _skin("drift", "aloft", {"kind": 0, "many": true}), at, own)
# 街の生き物。群れで、塔のまわりと、床のすぐ上を回る
func _flock(real: Node3D, below: Node3D, mesh: Mesh, flat: Transform3D) -> void:
	var r := RandomNumberGenerator.new(); r.seed = 3; var at := []; var own := []
	for q: Array in [[Vector3(0, 2.1, 0), 11.6, .32, 9, .55], [Vector3(-25, 34, 26), 17.0, -.26, 12, 1.1], [Vector3(-31, 62, -38), 21.0, .2, 14, 1.4], [Vector3(24, 26, -27), 15.0, .28, 10, 1.0], [Vector3(0, 46, 0), 58.0, -.12, 20, 1.7]]:
		var head := r.randf() * TAU
		for i: int in q[3]: var s := r.randf_range(.8, 1.25); at.append(flat * Transform3D(Basis(), (q[0] as Vector3) + Vector3(0, r.randf_range(-.5, .9) * float(q[4]) * (1.0 if q[0].y < 5 else 2.6), 0))); own.append(Color(float(q[1]) + r.randf_range(-1, 1) * float(q[4]), q[2], head + i * 2.6 * float(q[4]) / float(q[1]) * (1 + r.randf() * .3), s * float(q[4])))
	_many([real, below], mesh, _skin("flock", "aloft", {"kind": 4, "many": true}), at, own)

func _drop_all() -> void:
	for q in _rocks: p.rocks.part(q); q.drop()
	if stone.get_parent(): remove_child(stone)
	for n in get_children(): if not n is SubViewport: n.queue_free()
	_rocks.clear(); _inside.clear(); _todo.clear(); _hole = null; _veil = null; _res = null; _asked = false
	for k: String in _skins.keys(): if k != "arena": _skins.erase(k)
func _ready() -> void: _lining().set_shader_parameter("turn", turn())
func _exit_tree() -> void: for q in _rocks: q.drop()
func _notification(what: int) -> void: if what == NOTIFICATION_PREDELETE: if stone.get_parent() == null: stone.free()
func ready_() -> bool: return _res != null and _todo.is_empty()

func _process(_dt: float) -> void:
	var cam := get_viewport().get_camera_3d(); if cam == null or p.rocks == null: return
	var far := INF if sky.on else p.to_local(cam.global_position).distance_to(well.mouth)
	if sky.on or far < SOON:
		if not _asked: _asked = true; _draw_art(); ResourceLoader.load_threaded_request(FILE)
		elif _res == null and ResourceLoader.load_threaded_get_status(FILE) == ResourceLoader.THREAD_LOAD_LOADED: _res = ResourceLoader.load_threaded_get(FILE); _plan()
		elif not _todo.is_empty(): _todo.pop_front().call()
	elif _res and far > GONE: _drop_all()

# --- 人を運ぶ --- main が、歩いた後に毎コマ呼ぶ。at: 人の所 (この節の座標)
func carry(g: Game, dt: float) -> void:
	var me := g.walker.pos - p.position; var near: bool = sky.on or me.distance_to(host.position) < 160
	if sky.on and me.distance_to(position) > FAR: _show(g, false)   # よそへ移された
	if not near or not ready_(): return
	if _t >= 0: _ride(g, dt); return
	if _fell >= 0: _lift(g, dt); return
	var l := _local(me); var on_ := Vector2(l.x, l.z).length() < HOLE - .7 and absf(l.y - (TOP if sky.on else Pillars.FLOOR)) < .8 and g.walker.grounded
	if not on_: _still = 0; _armed = _armed or Vector2(l.x, l.z).length() > HOLE + .5
	elif _armed: _still += dt
	if _still > (1.6 if sky.on else .9): _still = 0; _armed = false; _t = 0; _up = not sky.on; p.rang.emit("heave", me, .5, .7); return
	if sky.on: _watch(g, l, dt)
func _local(me: Vector3) -> Vector3: return transform.affine_inverse() * me if sky.on else Transform3D(transform.basis, host.position).affine_inverse() * me
func _world(l: Vector3) -> Vector3: return transform * l if sky.on else Transform3D(transform.basis, host.position) * l
func _seat() -> void: _lay(TOP if sky.on else Pillars.FLOOR)   # 止まっている石。上では、口をふさぐ床になる
func _lay(y: float) -> void: stone.position = Vector3.UP * (y + .03 - (0.0 if sky.on else RISE)); _skin("stone", "aloft", {"kind": 5}).set_shader_parameter("high", y)

const RIDE := 10.5           # 昇りきるまでの秒
func _ride(g: Game, dt: float) -> void:
	_t += dt; var k := clampf(_t / RIDE, 0, 1); k = k * k * (3 - 2 * k); var y := lerpf(Pillars.FLOOR, TOP, k if _up else 1 - k); var w := g.walker; var l := _local(w.pos - p.position)
	if (y > MID) != sky.on and (y > MID) == _up: var me := w.pos - p.position + host.basis.y * RISE * (1 if _up else -1); w.pos = p.position + me; _show(g, _up); l = _local(me)
	var flat := Vector2(l.x, l.z).limit_length(HOLE - 1.1); l = Vector3(flat.x, y, flat.y); w.pos = p.position + _world(l); w.rise = 0; w.grounded = true; w.grip = Vector3.ZERO; w.lean = Vector3.ZERO
	_lay(y); g.shake = maxf(g.shake, .10 * sin(PI * k))
	_hole.visible = sky.on and _t < RIDE; _veil.visible = _hole.visible
	if _t >= RIDE: _t = -1; _seat(); _spot = l; _seen = l; _hole.hide(); _veil.hide(); p.rang.emit("crumble", w.pos - p.position, .35, 1.4)
func _show(g: Game, on_: bool) -> void:
	if on_ and not sky.on: _sight = g.cam.far
	sky.on = on_; for n in _inside: n.visible = on_
	for q in _rocks: p.rocks.solid(q, on_)
	g.cam.far = FAR * 1.5 if on_ else _sight   # 雲の下の地上は描かない。太陽は隠さない。隠すと、見えている物の描き方がみな作り直されて止まる
	g.fauna.clear(); _fell = -1; _seat()
	if on_: for k: String in _skins: _skins[k].set_shader_parameter("turn", turn())

# --- 落ちた人を戻す --- しっかり立っていた最後の所へ、下から風で押し上げる。どこから落ちても、終わりにはならない
const DROP := 15.0           # 立っていた所から、これだけ落ちたら
const BACK := 3.0            # 戻すのにかける秒
func _watch(g: Game, l: Vector3, dt: float) -> void:
	if g.walker.grounded:
		_since += dt; if _since > .35: _since = 0; _spot = _seen; _seen = l
	elif l.y < minf(_spot.y, _seen.y) - DROP: _fell = 0; _from = l; _speed = g.walker.rise; p.rang.emit("push", g.walker.pos - p.position, .6, .8)
func _lift(g: Game, dt: float) -> void:
	_fell += dt; var k := clampf(_fell / BACK, 0, 1); var w := g.walker; var to := _spot + Vector3.UP * .15
	var l := _from.bezier_interpolate(_from + Vector3.UP * _speed * BACK / 3, Vector3(lerpf(_from.x, to.x, .6), to.y + 16, lerpf(_from.z, to.z, .6)), to, k)   # 落ちる勢いが受けとめられ、いちど床より高く上がって、静かに降りる
	w.pos = p.position + _world(l); w.vel = Vector3.ZERO; w.rise = 0; w.grounded = false; w.soft = true
	if int(_fell / .12) != int((_fell - dt) / .12) and k < .85: Fx.motes(p, w.pos - p.position - w.pos.direction_to(p.position) * -2.0, Color(.85, .93, 1), 14, 2.2, .9, 6)
	if k >= 1: _fell = -1; _seen = _spot; _since = 0
# 中で開き直された時に始まる所 (resume.gd)。裂け目の前
func outside() -> Vector3: return well.mouth + well.out * 9
