class_name Lumen extends Node3D
# ハロン湾の洞窟の奥の、光の街の別世界。天井も果ても見えない闇と、黒い浅い水。光っている所だけが在る
# ほんとうは、ずっと上の空にある (aloft.gd と同じ)。この節の座標は、遺産の節を RISE m 持ち上げたもの。街の座標は TOWN で、+z が入口の側
# 暗い通路の途中で、歩いている人を、まわりの岩ごと RISE m 上へ移す。中にいる間だけ現れるので、外からは見えない
# 形は箱だけで、式で作る。線も面も、水への映りこみも、shaders/lumen.gdshader が描く
const RISE := 3400.0
const EXIT := Vector3(12, 1.6, -30); const AWAY := Vector3(.55, 0, -.835)   # 通路の出口と、その向き
const FAR := 205.0           # 出口から、まん中の塔まで
const FIELD := Vector3(215, 0, 120); const WIDE := 46.0   # 怪物のいる水の上 (街の座標) と、その半径
const DOME := 900.0; const SIGHT := 1500.0   # 闇の膜の半径 / 中で見える遠さ。下の地上は描かない
const SPEED := 7.0; const GAP := 330.0   # 灯りの波の速さ (m/秒) と、波どうしの間 (m)
const PINK := Color(1, .055, .40); const CYAN := Color(.045, .60, .85); const PALE := Color(1, .45, .68)

const WAYS := [[Vector2(0, 134), Vector2(24, 148)], [Vector2(0, 98), Vector2(-35, 90)], [Vector2(0, 98), Vector2(37, 103)], [Vector2(0, 60), Vector2(-35, 90)], [Vector2(0, 60), Vector2(37, 103)]]   # 道の通る所。塔を建てない

const UP_AT := 66.0; const DOWN_AT := 60.0; const OWN := 44.0   # 入口からこの奥行きで、上へ移す / 下へ戻す / 上にも置く通路の始まり (m)
const SOON := 260.0; const GONE := 420.0   # 作りはじめる近さと、放す遠さ
const EDGE := 390.0; const SINK := 5.0     # 街のまん中から歩いて行ける遠さ / 落ちる人を、この速さまでで降ろす (m/秒)

# 中か外かは、通路を通ったかどうかだけで決まる
class Above extends Cave:
	var on := false
	func into(pos: Vector3) -> float: return 100.0 if on and pos.distance_to(node.position) < DOME else -1.0
	func marks(_rocks: Footing, _pos: Vector3, _r: float) -> Array[Vector3]: return []
	func over(_rocks: Footing, _pos: Vector3) -> bool: return false   # 水の下の街は、山の中にない
# 街の守りの円。家も住人も持たない
class Keep extends City:
	func roof() -> float: return 190.0
# 灯りの波と一緒に現れる橋。乗っている間は消えない
class Span:
	var at: Transform3D; var size: Vector3; var rank: int; var rock: Footing.Rock; var k := 0.0; var left := 0.0   # 節の座標の置き方 / 箱の並びの何番目か / 立つ面 / 現れている度合い / 人が離れてからの秒
	func holds(l: Vector3) -> bool: var q := (at.affine_inverse() * l).abs(); return q.x < size.x / 2 + .6 and q.z < size.z / 2 + .6 and q.y < 2.5

var p: Planet; var host: MeshInstance3D; var round_: float; var town: Transform3D; var t := 0.0
var well: Cave; var sky: Above; var keep: Keep; var stage := Node3D.new(); var water: ShaderMaterial
var skins: Array[ShaderMaterial] = []    # 波と足もとを毎コマ受け取る材質
var spans: Array[Span] = []; var _rocks: Array[Footing.Rock] = []; var _sets: Array[MultiMesh] = []; var _todo: Array[Callable] = []; var _made := false; var _sight := 0.0; var _list := []

func _init(planet: Planet, n: MeshInstance3D) -> void:
	p = planet; host = n; set_meta("name", ""); transform = n.transform * Transform3D(Basis(), Vector3.UP * RISE); round_ = position.length()
	town = on(EXIT * Vector3(1, 0, 1) + AWAY * FAR) * Transform3D(Basis(Vector3.UP, atan2(-AWAY.x, -AWAY.z)), Vector3.ZERO)
	well = Cave.new(n, Wonders.HALONG); p.caves.append(well); var f := in_town(FIELD).origin; sky = Above.new(self, [Vector4(EXIT.x, EXIT.y, EXIT.z, 4), Vector4(f.x, f.y, f.z, WIDE)] as Array[Vector4]); sky.mouth = well.mouth; sky.out = well.out; p.caves.append(sky); well.song = "lumen"; sky.song = "lumen"
	sky.stuff = Stuff.new({"base": Vector3(.006, .007, .012), "cut": Vector3(.05, .05, .08), "high": Vector3(.30, .36, .46), "low": Vector3(.10, .05, .09), "key": Vector3(.55, .20, .36), "glint": .5, "spring": .5, "tone": 1.6, "line": Vector3(PINK.r, PINK.g, PINK.b), "tile": Vector2(2.6, 2.0), "borrow": 0.0, "square": true})   # 黒い水の面が、薄い板に固まって持ち上がる。見えるのは、縁の光の線
	p.dwellers.append([sky, func(g: Game, star: Planet, c: Cave, key: String) -> Denizen: return Section.new(g, star, c, key), func() -> Array: return Prewarm.steps(kit)])
	var o := transform * town.origin; keep = Keep.new(o.normalized(), 0, o.length(), 168); keep.set_process(false); p.add_child(keep); stage.hide(); add_child(stage)
# 初めて描く時に止まる物の見本。門の向こうにすぐ見える街の箱を、先頭に置く。頂点の並びも、描き方の内 (prewarm.gd)
static func kit() -> Node3D:
	var top := Node3D.new(); var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); for v: Vector3 in [Vector3.ZERO, Vector3.RIGHT, Vector3.UP]: st.add_vertex(v)
	st.index(); top.add_child(Grotto.flock(Shape.box(1, 1, 1), Shape.shader("lumen")))
	for q: Array in [[st.commit(), "lumen_water"], [SphereMesh.new(), "lumen_air"], [QuadMesh.new(), "section"]]: var n := MeshInstance3D.new(); n.mesh = q[0]; n.material_override = Shape.shader(q[1]); n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; top.add_child(n)
	return top
func inside() -> bool: return sky.on
# この節の座標 v に、まっすぐ立つ置き方。水の面が星の丸みに沿うので、遠い所ほど下がって傾く
func on(v: Vector3) -> Transform3D:
	var up := Vector3(v.x, round_, v.z).normalized(); return Transform3D(Basis(Quaternion(Vector3.UP, up)), up * (round_ + v.y) - Vector3.UP * round_)
func in_town(v: Vector3, turn := Basis()) -> Transform3D:   # 街の座標から、この節へ
	var yaw := Basis(Vector3.UP, atan2(-AWAY.x, -AWAY.z)); return on(Vector3(EXIT.x, 0, EXIT.z) + AWAY * FAR + yaw * v) * Transform3D(yaw * turn, Vector3.ZERO)

func skin(file: String, q := {}) -> ShaderMaterial:
	var m := Shape.shader(file, {"heart": town.origin, "round_": round_, "gap": GAP}.merged(q)); skins.append(m); return m
func _put(m: Mesh, skin_: Material, at := Transform3D()) -> MeshInstance3D:
	var n := MeshInstance3D.new(); n.mesh = m; n.material_override = skin_; n.transform = at; n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; n.extra_cull_margin = 1000; stage.add_child(n); return n
# 近づいたら、一コマに一つずつ作る
func _plan() -> void:
	_made = true
	_todo = [func() -> void: var d := SphereMesh.new(); d.radius = DOME; d.height = DOME * 2; d.radial_segments = 48; d.rings = 24; _put(d, skin("lumen_air"), town).sorting_offset = -5000,
		func() -> void: water = skin("lumen_water"); _put(_sea(), water),
		func() -> void: _stand(_bed()),
		func() -> void: _list = plan(),
		func() -> void: _boxes(0), func() -> void: _boxes(1),
		func() -> void: _stand(_solid(_list.filter(func(q: Array) -> bool: return q.size() < 9 and minf(q[0].x, minf(q[0].y, q[0].z)) > .22 and q[1].y - q[0].y / 2 < 40))),
		func() -> void: for q in spans: q.rock = _stand(_solid([_list[q.rank]]), false),
		_passage]
func make() -> void:
	if not _made: _plan()
	while _todo: _todo.pop_front().call()
func ready_() -> bool: return _made and _todo.is_empty()
func _drop_all() -> void:
	for q in _rocks: p.rocks.part(q); q.drop()
	for q in spans: q.rock.node.free()
	for n in stage.get_children(): if not n is Section.Veil: n.queue_free()
	_rocks.clear(); spans.clear(); skins.clear(); _sets.clear(); _list.clear(); _todo.clear(); water = null; _made = false
func _exit_tree() -> void:
	for q in _rocks: q.drop()
	for q in spans: if q.rock: q.rock.drop(); q.rock.node.free()
func _process(dt: float) -> void:
	t += dt; if p.rocks == null: return
	var cam := get_viewport().get_camera_3d(); if cam == null: return
	var far := 0.0 if sky.on else p.to_local(cam.global_position).distance_to(well.mouth)
	if far < SOON and not _made: _plan()
	elif far < SOON and _todo: _todo.pop_front().call()
	elif far > GONE and ready_(): _drop_all()

# --- 立つ面 --- 見える箱や水とは別に、描かない網で持つ。星の丸みに沿う水の底は、水の面のすこし下
func _stand(m: Mesh, join := true) -> Footing.Rock:
	var n := MeshInstance3D.new(); n.mesh = m; n.set_meta("name", ""); n.hide(); stage.add_child(n)
	var q := Footing.Rock.new(n, null, self); if join: _rocks.append(q); p.rocks.add(q)
	return q
func _bed() -> ArrayMesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var c := town.origin; var N := 28
	for low in 2: for i in N + 1: for j in N + 1: st.add_vertex(on(Vector3(c.x + (i / float(N) - .5) * 1000, -.10 - low * 4, c.z + (j / float(N) - .5) * 1000)).origin)
	for low in 2: for i in N: for j in N: for k: int in ([0, 1, N + 1, N + 1, 1, N + 2] if low == 1 else [0, N + 1, 1, N + 1, N + 2, 1]): st.add_index(low * (N + 1) * (N + 1) + i * (N + 1) + j + k)
	return _own(st.commit_to_arrays())
func _solid(list: Array) -> ArrayMesh:
	var one := Shape.box(1, 1, 1).get_mesh_arrays(); var v: PackedVector3Array = one[Mesh.ARRAY_VERTEX]; var ix: PackedInt32Array = one[Mesh.ARRAY_INDEX]; var a := []; a.resize(Mesh.ARRAY_MAX); var all := PackedVector3Array(); var order := PackedInt32Array()
	for q: Array in list:
		for i in ix: order.append(all.size() + i)
		all.append_array(_at(q) * v)
	a[Mesh.ARRAY_VERTEX] = all; a[Mesh.ARRAY_INDEX] = order; return _own(a)
# 頂点を手もとにも持つ網。立つ面が描く側から読み戻すと、画面が止まる (footing.gd の read)
static func _own(a: Array, skin_: Material = null) -> ArrayMesh: return Cut.mesh([[a, skin_]], true)
# 暗い通路の奥の半分と同じ形。出口の行き止まりだけを除いて、外の黒い水へ開く
func _passage() -> void:
	var a: Array = Wonders.mesh("海の奇岩").get_meta("parts")[0][0].duplicate(); var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var c: PackedColorArray = a[Mesh.ARRAY_COLOR]; var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]; var keep_ := PackedInt32Array(); var low := .5 - OWN / 128
	for i in range(0, ix.size(), 3):
		if c[ix[i]].a < low and c[ix[i + 1]].a < low and c[ix[i + 2]].a < low and ((v[ix[i]] + v[ix[i + 1]] + v[ix[i + 2]]) / 3 - EXIT).dot(AWAY) < .2: keep_.append_array([ix[i], ix[i + 1], ix[i + 2]])
	a[Mesh.ARRAY_INDEX] = keep_; var n := MeshInstance3D.new(); n.mesh = _own(a, _rock()); n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; n.set_meta("name", ""); stage.add_child(n)
	var q := Footing.Rock.new(n, null, self); _rocks.append(q); p.rocks.add(q)
func _rock() -> ShaderMaterial: return Wonders.mesh("海の奇岩").surface_get_material(0)
func _sea() -> ArrayMesh:   # 星の丸みに沿う、水の面
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var c := town.origin; var N := 24
	for i in N + 1: for j in N + 1: st.add_vertex(on(Vector3(c.x + (i / float(N) - .5) * 1500, 0, c.z + (j / float(N) - .5) * 1500)).origin)
	for i in N: for j in N: for k: int in [0, 1, N + 1, N + 1, 1, N + 2]: st.add_index(i * (N + 1) + j + k)
	return st.commit()

# 箱の並び [大きさ, まん中 (街の座標。高さは水の面から), 色, 段, 面, 残る, 強さ, 向き]。段は、正なら横、負なら縦の筋。水に映る分は、同じ箱をさかさに置く
func _at(q: Array) -> Transform3D: return in_town(q[1]) * Transform3D((q[7] as Basis if q.size() > 7 else Basis()) * Basis.from_scale(q[0]), Vector3.ZERO)
func _boxes(side: int) -> void:
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.use_custom_data = true; mm.mesh = Shape.box(1, 1, 1); mm.instance_count = _list.size(); _sets.append(mm)
	for i in _list.size():
		var q: Array = _list[i]; var v: Vector3 = q[1]; var x := Transform3D((q[7] as Basis if q.size() > 7 else Basis()) * Basis.from_scale(q[0]), Vector3.ZERO)
		if side: v.y = -v.y; x = Transform3D(Basis.from_scale(Vector3(1, -1, 1)), Vector3.ZERO) * x
		elif q.size() > 8: var s := Span.new(); s.at = in_town(v) * Transform3D(q[7], Vector3.ZERO); s.size = q[0]; s.rank = i; spans.append(s)
		mm.set_instance_transform(i, in_town(v) * x); mm.set_instance_color(i, q[2]); mm.set_instance_custom_data(i, Color(q[3], q[4], q[5], q[6]))
	var n := MultiMeshInstance3D.new(); n.multimesh = mm; n.material_override = skin("lumen", {"mirror": float(side)}); n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; n.custom_aabb = AABB(Vector3.ONE * -DOME, Vector3.ONE * DOME * 2); stage.add_child(n)

func plan() -> Array:
	var r := RandomNumberGenerator.new(); r.seed = 11; var L := []
	# まん中の黒い塔。遠くからも見分けられる目印で、先の水色の光は、いつも消えない
	for q: Array in [[Vector3(34, 95, 34), Vector3(0, 47.5, 0), PINK, 4.0, 0, .10, .9], [Vector3(24, 50, 24), Vector3(0, 120, 0), PINK, -2.0, 0, .12, 1.0], [Vector3(35.6, 1.6, 35.6), Vector3(0, 60, 0), PINK, 0, .8, .25, 1.0], [Vector3(35.6, 1.8, 35.6), Vector3(0, 94, 0), CYAN, 0, .8, .6, 1.1],
		[Vector3(25.4, 1.2, 25.4), Vector3(0, 128, 0), PINK, 0, .8, .25, 1.0], [Vector3(1.2, 46, 13), Vector3(17.8, 53, 0), PINK, 0, .5, .12, .9], [Vector3(13, 46, 1.2), Vector3(0, 53, 17.8), PINK, 0, .5, .12, .9], [Vector3(5, 7, 5), Vector3(0, 148, 0), CYAN, 1.2, .25, 1, 1.0], [Vector3(1.3, 40, 1.3), Vector3(0, 170, 0), CYAN, 0, 1.0, 1, 1.5],
		[Vector3(8, 78, 8), Vector3(-19, 39, 12), PINK, 3.0, 0, .08, .9], [Vector3(7, 64, 10), Vector3(20, 32, -9), CYAN, -1.6, 0, .08, .9]]: L.append(q)
	for i in 190:
		var a := i * 2.39996; var d := 36 + 8.5 * sqrt(i); var x := cos(a) * d + r.randf_range(-3, 3); var z := sin(a) * d + r.randf_range(-3, 3); if absf(x) < 14 and z > 18 or WAYS.any(func(q): return Geometry2D.get_closest_point_to_segment(Vector2(x, z), q[0], q[1]).distance_to(Vector2(x, z)) < 13): continue
		_tower(L, r, x, z, r.randf_range(7, 13), r.randf_range(7, 13), lerpf(76, 9, pow(d / 155, .8)) * r.randf_range(.55, 1.35), PINK if r.randf() < .8 else CYAN if r.randf() < .7 else PALE)
	# 歩ける一角。床と道は消えず、show の橋だけが、灯りの波と一緒に現れる
	var deck := func(x: float, y: float, z: float, w: float, d: float, c: Color) -> void:
		L.append([Vector3(w, .3, d), Vector3(x, y - .15, z), c, 1.6, .05, .55, 1.0])
		for s in [[-1, -1], [1, -1], [-1, 1], [1, 1]]: L.append([Vector3(.5, y, .5), Vector3(x + s[0] * (w / 2 - .6), y / 2, z + s[1] * (d / 2 - .6)), c, 0, 0, .12, .5])   # 脚
	var ramp := func(a: Vector3, b: Vector3, w: float, c: Color, show := false) -> void: L.append([Vector3(w, .25, a.distance_to(b)), (a + b) / 2 - Vector3.UP * .13, c, 1.2, .05, -.01 if show else .5, 1.0, Basis.looking_at(b - a)] + ([true] if show else []))
	deck.call(0, 6, 134, 11, 11, PINK); ramp.call(Vector3(5.5, 6, 134), Vector3(22, -.3, 146), 3.4, PINK); ramp.call(Vector3(0, 6, 128.5), Vector3(0, 8, 104), 3.4, PINK); deck.call(0, 8, 98, 13, 12, PINK)
	ramp.call(Vector3(-6.5, 8, 98), Vector3(-30, 11, 92), 3, CYAN, true); deck.call(-35, 11, 90, 10, 9, CYAN); ramp.call(Vector3(6.5, 8, 98), Vector3(32, 5, 102), 3, PINK); deck.call(37, 5, 103, 10, 10, PINK)
	ramp.call(Vector3(0, 8, 92), Vector3(0, 13, 66), 3.4, PINK); deck.call(0, 13, 60, 14, 12, PINK); ramp.call(Vector3(0, 13, 54), Vector3(0, 13, 18), 4, PINK, true); ramp.call(Vector3(-7, 13, 60), Vector3(-34, 11, 85.5), 2.8, PINK, true); ramp.call(Vector3(37, 5, 98), Vector3(7, 13, 60), 2.8, CYAN, true)
	for q in [[24.0, 84.0, 44.0, CYAN], [34.0, 50.0, 52.0, PINK], [17.0, 114.0, 40.0, PINK]]: L.append([Vector3(q[2], .3, 2.4), Vector3(0, q[0], q[1]), q[3], 1.6, .05, .06, .9])   # 頭の上を渡る、歩けない橋
	# 通って来た岩を包む、黒い門。戻る所が、遠くからも分かる
	for q: Array in [[Vector3(9, 15, 2), Vector3(-7.2, 7.5, FAR + 1.2), 0], [Vector3(9, 15, 2), Vector3(7.2, 7.5, FAR + 1.2), 0], [Vector3(5.4, 9.6, 2), Vector3(0, 10.2, FAR + 1.2), 0], [Vector3(1, 15, 52), Vector3(-12.2, 7.5, FAR + 27), 0], [Vector3(1, 15, 52), Vector3(12.2, 7.5, FAR + 27), 0], [Vector3(25.4, 1, 52), Vector3(0, 15.5, FAR + 27), 0], [Vector3(25.4, 15, 1), Vector3(0, 7.5, FAR + 53), 0]]: L.append([q[0], q[1], PINK, 0, 0, .25, .95])
	for x: float in [-2.9, 2.9]: L.append([Vector3(.3, 5.6, .3), Vector3(x, 2.8, FAR), CYAN, 0, .8, 1, 1.2])
	L.append([Vector3(6.1, .3, .3), Vector3(0, 5.6, FAR), CYAN, 0, .8, 1, 1.2])
	return L
func _tower(L: Array, r: RandomNumberGenerator, x: float, z: float, w: float, d: float, h: float, c: Color) -> void:
	var step: float = [3.2, 4.0, -1.8, -2.6, 5.5, 0.0][r.randi() % 6]; var form := r.randi() % 5; L.append([Vector3(w, h, d), Vector3(x, h / 2, z), c, step, 0, .05, .85]); var k := r.randf_range(.45, .75); var u := h * r.randf_range(.2, .5)
	match form:
		0, 1: L.append([Vector3(w * k, u, d * k), Vector3(x + w * r.randf_range(-.12, .12), h + u / 2, z), c, step, 0, .05, .85])   # 上が細い
		2: for i in 3: L.append([Vector3(w * (1.18 - i * .1), 1.0, d * (1.18 - i * .1)), Vector3(x, h * (.62 + .17 * i), z), c, 0, .35, .05, .8])   # 張り出した棚
		3: L.append([Vector3(w * .42, h * 1.28, d * .9), Vector3(x + w * .36, h * .64, z + d * .2), c, -1.2, 0, .05, .85])   # 二枚が食い違う
	if r.randf() < .5: L.append([Vector3(.25, h * r.randf_range(.25, .5), d * .34), Vector3(x + (w / 2 + .2) * (1 if r.randf() < .5 else -1), h * .55, z), CYAN if c == PINK and r.randf() < .35 else c, 0, .42, .03, .85])   # 光の面
	if r.randf() < .35: L.append([Vector3(w + .9, .5, d + .9), Vector3(x, h * r.randf_range(.5, .9), z), CYAN if r.randf() < .3 else c, 0, .6, .04, .9])
	if r.randf() < .25: L.append([Vector3(.35, h * .35, .35), Vector3(x, h * 1.1, z), c, 0, .8, .1, 1.0])

# feet: 人の足もと (この節の座標)。灯りは、いつも数歩先まで届く
func light(feet: Vector3, reach := 11.0, front := -1.0) -> void:
	var at := Vector4(feet.x, feet.y, feet.z, reach); var far := front if front >= 0 else _front(); _rock().set_shader_parameter("feet", at)
	for m in skins: m.set_shader_parameter("home", global_transform.affine_inverse()); m.set_shader_parameter("front", far); m.set_shader_parameter("feet", at)
func _front() -> float: return GAP * 3 + fposmod(t * SPEED, GAP)
func since(l: Vector3) -> float: return fposmod(_front() - Vector2(l.x - town.origin.x, l.z - town.origin.z).length(), GAP)   # 灯りの波の先が、その所を過ぎてから進んだ隔たり (m)
func _bridges(l: Vector3, dt: float) -> void:
	for q in spans:
		q.left = 0.0 if q.holds(l) and q.k > .2 else q.left + dt; var want := 1.0 if q.left < 3 or since(q.at.origin) < GAP * .55 else 0.0; var was := q.k; q.k = move_toward(q.k, want, dt / 1.8)
		if q.k != was or dt == 0: var c: Array = _list[q.rank]; for mm in _sets: mm.set_instance_custom_data(q.rank, Color(c[3], c[4], -.01 - q.k, c[6]))
		var here: bool = q.rock in _rocks
		if not here and q.k > .25: _rocks.append(q.rock); p.rocks.add(q.rock)
		elif here and q.k < .2: _rocks.erase(q.rock); p.rocks.part(q.rock)

# --- 人を運ぶ --- main が、歩いた後に毎コマ呼ぶ
func carry(g: Game, dt: float) -> void:
	var w := g.walker; var me := w.pos - p.position; if not sky.on and me.distance_to(well.mouth) > 200: return
	if sky.on and me.distance_to(position) > DOME: show_(g, false); return   # よそへ移された
	var rise := host.basis.y * RISE; var deep := well.into(me - rise if sky.on else me)
	if not sky.on and deep > UP_AT and ready_(): w.pos += rise; show_(g, true)
	elif sky.on and deep >= 0 and deep < DOWN_AT: w.pos -= rise; show_(g, false)
	var l := transform.affine_inverse() * (w.pos - p.position) if sky.on else host.transform.affine_inverse() * me; light(l, 11.0 if sky.on or deep > 0 else 0.0)
	if not sky.on: return
	_bridges(l, dt); var flat := (l - town.origin) * Vector3(1, 0, 1)
	if flat.length() > EDGE: w.pos = p.position + transform * (town.origin + flat.normalized() * EDGE + Vector3.UP * (l.y - town.origin.y)); w.vel = w.vel.slide((transform.basis * flat).normalized())
	if not w.grounded and w.rise < -SINK: w.rise = -SINK; w.soft = true   # 床から落ちても、黒い浅い水へ、ゆっくり降りる
func show_(g: Game, on_: bool) -> void:
	sky.on = on_; stage.visible = on_; if is_instance_valid(g.star): g.star.visible = not on_
	if on_: _sight = g.cam.far; g.cam.far = SIGHT
	elif _sight: g.cam.far = _sight
	g.fauna.clear(); if on_: _bridges(Vector3.INF, 0)
