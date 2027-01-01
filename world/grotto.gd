class_name Grotto
# 氷河の奥の、水晶の別世界。氷の割れ目から青い氷の通路を下り、氷が水晶に変わり、柱の立ち並ぶ大空洞に出る。
# 外の氷河ごと、形は grotto.res に作り置く (grotto_bake.gd)。ここは、それを置き、地面を掘り、近くにいる時だけ結晶の群れを出す。中か外かは cave.gd が答える
const WHERE := "ロス・グラシアレス"
const FILE := "res://world/grotto.res"
const FORMS := 5             # 結晶の群れの形の数
const PLOTS := 9             # 群れを分けて置く区切り。前の八つが通路、終わりが大空洞
const SEEN := 80.0           # 通路の群れが見える遠さ
static func plot(s: float, gate: float) -> int: return PLOTS - 1 if s > gate - 1 else clampi(int(s / gate * (PLOTS - 1)), 0, PLOTS - 2)

static var _mesh: ArrayMesh
static func mesh() -> ArrayMesh:
	if _mesh == null:
		_mesh = load(FILE); var spots: Dictionary = _mesh.get_meta("spots"); _mesh.set_meta("lining", 2); for i in 2: _mesh.surface_set_material(i, Icefield.skin())
		_mesh.surface_set_material(2, Shape.shader("grotto", {"facets": load("res://world/facets.png"), "ground": load("res://world/ground.png"), "stones": stones(), "posts": spots.posts, "gate": spots.gate})); _mesh.surface_set_material(3, _gem({"gate": spots.gate}))
	return _mesh
static func stones() -> PackedVector3Array: return PackedVector3Array(([Gem.LOW.stone[1]] + Gem.HIGH.stone).map(func(c): return Shape.v3(c)))
static func _gem(q: Dictionary) -> ShaderMaterial: return Shape.shader("grotto_gem", {"facets": load("res://world/facets.png"), "stones": stones()}.merged(q))

# 初めて描く時に長く止まる物の見本。中の面、面の柱、群れ。頂点の並びも、描き方の内。輪の分と一緒に、一つずつ支度する (hoops.gd)
static func kit() -> Node3D:
	var top := Node3D.new(); top.add_child(flock(Glitter._form(0), _gem({"many": true})))   # 群れは戸口に近づくだけで出るので、先頭に置く
	for i in [2, 3]:
		var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for v: Vector3 in [Vector3.ZERO, Vector3.RIGHT, Vector3.UP]:
			st.set_normal(Vector3.BACK); st.set_tangent(Plane(1, 0, 0, 1)); st.set_color(Color.WHITE); st.set_uv(Vector2.ZERO)
			if i == 3: st.set_uv2(Vector2.ZERO)
			st.add_vertex(v)
		st.index(); var n := MeshInstance3D.new(); n.mesh = st.commit(); n.material_override = mesh().surface_get_material(i); top.add_child(n)
	for n: GeometryInstance3D in top.get_children(): n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return top
# 一つだけの群れ
static func flock(form: Mesh, skin: Material) -> MultiMeshInstance3D:
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.use_custom_data = true; mm.mesh = form; mm.instance_count = 1; mm.set_instance_transform(0, Transform3D())
	var m := MultiMeshInstance3D.new(); m.multimesh = mm; m.material_override = skin; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; return m

# --- 掘る --- 大空洞の床は、氷河の足もとの地面より低い。氷の下に隠れる所だけを掘る
const DEEP := -20.0          # 掘った底の高さ
class Pit extends Cave.Pit:
	func share(l: Vector3) -> float: return smoothstep(66.0, 58.0, Vector2(l.x, l.z).length()) * smoothstep(-7.0, -17.0, l.x - (Icefield.FRONT - l.z * l.z * .007))

# --- 置く ---
static func dress(p: Planet, n: Node3D) -> void:
	p.pits.append(Pit.new(p, n, DEEP, 68)); var way: Array[Vector4] = []; way.assign(n.mesh.get_meta("path")); p.caves.append(Cave.new(n, way)); p.caves[-1].song = "crystal_hall"; p.caves[-1].stuff = Stuff.new({"base": Vector3(.03, .17, .30), "cut": Vector3(.20, .58, .80), "high": Vector3(.52, .60, .74), "low": Vector3(.14, .15, .20), "key": Vector3(.62, .62, .66), "glint": .8, "spring": .6, "tone": 1.5}); n.add_child(Glitter.new(p, p.caves[-1], n.mesh.get_meta("gems"), n.mesh.get_meta("spots")))
	p.dwellers.append([p.caves[-1], func(game: Game, planet: Planet, cave: Cave, key: String) -> Denizen: return Hoops.new(game, planet, cave, key), func() -> Array: return Prewarm.steps(kit) + Prewarm.steps(Hoops.kit)])

# 群れの並びを、MultiMesh の並びにする
static func pack(all: Array) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for q in all:
		var t: Transform3D = q[0]; var c: Color = q[1]
		for i in 3: out.append_array([t.basis.x[i], t.basis.y[i], t.basis.z[i], t.origin[i]])
		out.append_array([1, 1, 1, 1, c.r, c.g, c.b, c.a])   # 頂点の色に掛かる色 (白) と、INSTANCE_CUSTOM
	return out

# 結晶の群れ。中に入る時に作り、離れたら消す。触れるか技が届くと鳴り、光が奥へ走って、大空洞が和音で応える
class Glitter extends Node3D:
	const NEAR := 30.0       # 入口からこの近さで作る
	const SOON := 250.0      # この近さから、結晶の形を一コマに一つずつ作っておく
	const GONE := 90.0       # これより離れたら消す
	const PEEK := 20.0       # 通路のここまで来てから描く。手前からは、壁に隠れて見えない
	static var _forms: Array[ArrayMesh] = []
	var p: Planet; var cave: Cave; var gems: Array; var spots: Dictionary; var skin: ShaderMaterial
	# --- 応える水晶 --- 高さは、曲 (ロ長調) のどこでも合う五音。大きな結晶ほど低い。元の音は嬰ハ (make.py の chime)
	const NOTES := [[3.2, 0], [1.9, 2], [1.4, 5], [1.05, 7], [.8, 10], [.55, 12], [0.0, 14]]   # [この高さ (m) から上, 半音]
	const REST := 1.3        # 光を走らせる間隔の下限
	const LAST := 9.0        # 一つの光が、応え終わって消えるまで
	var _all: Array[Array] = []        # [根もと, 先, 大きさ, 太さ, 道のり]。大きな柱も入る
	var waves: Array[Array] = []       # [始まりの道のり, 秒, 強さ, 所, もう応えたか]
	var _new := true
	var bare := false        # 中の面に、まだ外の氷と同じ描き方を当てているか
	var _tick := 0; var _on := {}; var _quiet := 0.0; var _hush := 0.0; var answered := 0
	func _init(planet: Planet, c: Cave, all: Array, at: Dictionary) -> void:
		p = planet; cave = c; gems = all; spots = at; c.struck.connect(_struck); c.rippled.connect(_ripple)
		for part: Array in all: for b: PackedFloat32Array in part: for i in range(0, b.size(), 20):
			var foot := Vector3(b[i + 3], b[i + 7], b[i + 11]); var y := Vector3(b[i + 1], b[i + 5], b[i + 9]); _all.append([foot, foot + y * .95, y.length(), .16 * y.length(), b[i + 16]])
		for q: Array in at.get("pillars", []): _all.append(q)
	# 中の面の描き方は、組み立てに長くかかる。遠くに見えただけでは使わず、支度が済むか、戸口に近づくまで、外の氷の描き方で描く
	func _veil() -> void:   # 星を作り終えてから。途中で付けると、欠けの仕組み (wounds.gd の _node) が形の側へ移してしまう
		_new = false; bare = cave.node.mesh == Grotto.mesh(); if bare: _coat(cave.node.mesh.surface_get_material(0))
	func clad() -> void: if bare: bare = false; _coat(null)
	func _coat(m: Material) -> void: for i in [2, 3]: if i < cave.node.get_surface_override_material_count(): cave.node.set_surface_override_material(i, m)
	func _process(dt: float) -> void:
		if _new: _veil()
		if bare and cave.node.mesh != Grotto.mesh(): clad()   # 欠けて、面の番号が変わった
		_flow(dt); var cam := get_viewport().get_camera_3d(); if cam == null: return
		var eye := p.to_local(cam.global_position); var deep := cave.into(eye); var inside := deep >= 0; var far := eye.distance_to(cave.mouth)
		if get_child_count() == 0:
			if inside or far < NEAR: _grow()
			elif far < SOON and _forms.size() < Grotto.FORMS: _form(_forms.size())
		elif not inside and far > GONE:
			for c in get_children(): c.queue_free()
		else:
			skin.set_shader_parameter("home", global_transform.affine_inverse())
			for c in get_children(): c.visible = deep >= PEEK
		if inside: _feel(cave.node.transform.affine_inverse() * eye)
	# 体が触れた結晶を鳴らす。一コマに六つに一つずつ見る
	func _feel(eye: Vector3) -> void:
		_tick += 1; var low := eye + Vector3.DOWN * 1.6
		for i in range(_tick % 6, _all.size(), 6):
			var q := _all[i]; var at: Vector3 = q[0]; if at.distance_squared_to(eye) > pow(float(q[2]) + 3, 2): _on.erase(i); continue
			var c := Geometry3D.get_closest_points_between_segments(at, q[1], low, eye); var gap := c[0].distance_to(c[1]) - float(q[3])
			if gap > 1.0: _on.erase(i)
			elif gap < .55 and not _on.has(i): _on[i] = true; ring(i, c[0], .7)
	func _struck(at: Vector3, r: float) -> void:
		var l := cave.node.transform.affine_inverse() * at; var hit := []; if _hush > 0: return
		for i in _all.size(): var d := Geometry3D.get_closest_point_to_segment(l, _all[i][0], _all[i][1]).distance_to(l) - float(_all[i][3]); if d < maxf(minf(r, 16), 5): hit.append([d, i])
		if hit.is_empty(): return
		hit.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0]); _hush = .25
		for k in mini(hit.size(), 3): var i: int = hit[k * (hit.size() - 1) / 2 if hit.size() > 2 else k][1]; create_tween().tween_callback(ring.bind(i, _all[i][0], 1.0)).set_delay(.02 + .09 * k)
	func ring(i: int, at: Vector3, force: float) -> void:
		var semi: int = NOTES.filter(func(n): return float(_all[i][2]) >= n[0])[0][1]; p.rang.emit("chime", cave.node.transform * at, .55 * force, pow(2, semi / 12.0))
		if _quiet > 0: return
		_quiet = REST; _send(float(_all[i][4]), force, at)
	func _send(from: float, force: float, at: Vector3) -> void: waves.append([from, 0.0, force, at, false]); if waves.size() > 3: waves.pop_front()
	# 床を走る震えの輪 (magic/close.gd) が触れた所から、順に光る。部屋じゅうが一度に応えることはない
	func _ripple(at: Vector3, speed: float) -> void: _send(0.0, 1.0, cave.node.transform.affine_inverse() * at); waves[-1][4] = true; waves[-1].append(speed)
	# 大空洞の真ん中から、部屋じゅうが一度に大きく鳴る
	func toll(force: float) -> void: _send(float(spots.gate) + 30, force, spots.heart)
	func _flow(dt: float) -> void:
		_quiet -= dt; _hush -= dt; if waves.is_empty(): return
		for w in waves:
			w[1] += dt; if w[4] or w[1] < maxf(float(spots.gate) - w[0], 0) / 48 + .3: continue
			w[4] = true; answered += 1; p.rang.emit("chorus", cave.node.transform * (spots.heart as Vector3 + Vector3.UP * 12), .8 * w[2], 1.0)
		waves = waves.filter(func(w): return w[1] < LAST); var a := PackedVector4Array(); var b := PackedVector3Array()
		for i in 3: var w: Array = waves[i] if i < waves.size() else [0.0, 0.0, 0.0, Vector3.ZERO]; a.append(Vector4(w[0], w[1], w[2], w[5] if w.size() > 5 else 0.0)); b.append(w[3])
		for m: ShaderMaterial in [skin, Grotto.mesh().surface_get_material(2), Grotto.mesh().surface_get_material(3)]: if m: m.set_shader_parameter("waves", a); m.set_shader_parameter("froms", b)
	func _grow() -> void:
		_new = false; clad()
		skin = Grotto._gem({"many": true, "home": global_transform.affine_inverse(), "gate": spots.gate})
		for i in gems.size(): for f in Grotto.FORMS:
			var b: PackedFloat32Array = gems[i][f]; if b.is_empty(): continue
			var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.use_custom_data = true; mm.mesh = _form(f); mm.instance_count = b.size() / 20; mm.buffer = b
			var m := MultiMeshInstance3D.new(); m.multimesh = mm; m.material_override = skin; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; m.hide(); add_child(m)
			if i < Grotto.PLOTS - 1: m.visibility_range_end = Grotto.SEEN
	# 一つの主と、根もとを囲む子。根は壁に埋まる
	static func _form(f: int) -> ArrayMesh:
		while _forms.size() <= f:
			var k := _forms.size(); var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var r := RandomNumberGenerator.new(); r.seed = 40 + k
			Gem.shard(st, r, Vector3(0, -.45, 0), Vector3(r.randfn() * .06, 1, r.randfn() * .06), 1.45, [.13, .17, .11, .20, .15][k], [6, 6, 5, 4, 6][k], [0.0, .5, 0.0, 0.0, .7][k], [1.0, .45, 1.0, 1.0, .8][k])
			for i in 3: Gem.shard(st, r, Vector3(cos(i * 2.1 + k) * .16 * minf(i, 1), -.30, sin(i * 2.1 + k) * .16 * minf(i, 1)), Vector3(r.randfn() * .2, 1, r.randfn() * .2), .62 - .06 * i, .50 - .07 * i, 7, 0, 1, false)   # 低い岩座。壁から生えて見える
			for i in 9 + k % 3: var a := i * 2.4 + k; var o := .06 + .016 * i; Gem.shard(st, r, Vector3(cos(a) * o, -.35, sin(a) * o), Vector3(cos(a), r.randf_range(1.7, 3.0) - .05 * i, sin(a)), r.randf_range(.62, 1.05) - .02 * i, r.randf_range(.06, .12), 5, 0, 1, false)
			st.index(); _forms.append(st.commit())
		return _forms[f]
