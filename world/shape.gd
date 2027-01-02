class_name Shape
# 形を組み立てる共通の道具。部品は [Mesh, Transform3D, Material] で表し、merge() で1つにまとめる。
# 使ったシェーダーは手もとに残す。残さないと、使う物が消えるたびに捨てられ、次に出した瞬間に作り直して画面が止まる
# 表の糸だけで書く。裏の糸から Shape.shader を呼ばない
static var _shaders := {}
static func shader(n: String, params := {}) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	if not _shaders.has(n): _shaders[n] = load("res://shaders/%s.gdshader" % n)
	m.shader = _shaders[n]
	for k in params:
		m.set_shader_parameter(k, params[k])
	return m

# 同じシェーダーの、印 (#ifdef の word) を立てた別の形。元の形には何も足さない
static func variant(n: String, word: String) -> Shader:
	var k := n + word
	if not _shaders.has(k): var s := Shader.new(); s.code = "#define %s\n%s" % [word, load("res://shaders/%s.gdshader" % n).code.replace('#include "', '#include "res://shaders/')]; _shaders[k] = s
	return _shaders[k]

# 光を受けない物 (空、靄、技の光) を、手もとの灯りの対象から外す。対象のままだと、灯りが点く瞬間に、見た目は同じなのに描き方が作り直され、画面が止まる。加わる物を一つずつ見る (core/main.gd の node_added)
const UNLIT := 2             # 光を受けない物だけの層
static func unlit(n: Node) -> void:
	if n is GeometryInstance3D and glows(n): n.layers = UNLIT
static func glows(n: GeometryInstance3D) -> bool:   # 面のすべてが、光を受けない材質か
	if n.material_override: return _flat(n.material_override)
	var m: Mesh = n.multimesh.mesh if n is MultiMeshInstance3D and n.multimesh else n.mesh if n is MeshInstance3D or n is CPUParticles3D else null
	return m != null and m.get_surface_count() > 0 and range(m.get_surface_count()).all(func(i): return _flat(n.get_active_material(i) if n is MeshInstance3D else m.surface_get_material(i)))
static func _flat(m: Material) -> bool:
	if m is BaseMaterial3D: return m.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED
	return m is ShaderMaterial and m.shader != null and _plain(m.shader)
static var _plains := {}     # シェーダー: 光を受けないか
static func _plain(s: Shader) -> bool:
	if not _plains.has(s): _plains[s] = RegEx.create_from_string("(?m)^render_mode[^;]*\\bunshaded\\b").search(s.code) != null
	return _plains[s]

static func v3(c: Color) -> Vector3:
	return Vector3(c.r, c.g, c.b)

# 同じマテリアルは1サーフェスにまとめる
static func merge(parts: Array) -> ArrayMesh:
	var by := {}
	for p in parts:
		if not by.has(p[2]):
			by[p[2]] = SurfaceTool.new()
			by[p[2]].set_material(p[2])
		by[p[2]].append_from(p[0], 0, p[1])
	var out := ArrayMesh.new()
	for st in by.values():
		st.commit(out)
	return out

static func at(y: float, x := 0.0, z := 0.0) -> Transform3D:
	return Transform3D(Basis(), Vector3(x, y, z))

static func box(w: float, h: float, d: float) -> BoxMesh:
	var b := BoxMesh.new(); b.size = Vector3(w, h, d); return b

static func cyl(top: float, bottom: float, h: float, seg := 7) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = top; c.bottom_radius = bottom; c.height = h; c.radial_segments = seg; c.rings = 1
	return c

static func ball(r: float, h: float, seg := 9) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r; s.height = h; s.radial_segments = seg; s.rings = seg / 2
	return s

# 角の丸い断面を、前から後ろへつないだ形。rows は [z, 下端, 上端, 幅の割合] の並び。車体のような、絞りのある箱に
static func loft(hw: float, rows: Array, m: Material) -> Array:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); const N := 16
	var n := rows.size()
	for r in rows:
		for i in N:
			var a := TAU * i / N; var c := cos(a); var s := sin(a)
			st.add_vertex(Vector3(signf(c) * pow(absf(c), .45) * hw * r[3], lerpf(r[1], r[2], .5 + .5 * signf(s) * pow(absf(s), .45)), r[0]))
	for r in [rows[0], rows[-1]]: st.add_vertex(Vector3(0, (r[1] + r[2]) / 2, r[0]))
	for i in N:
		var k := (i + 1) % N
		for j in n - 1:
			var a := j * N + i; var b := j * N + k
			for v in [a, a + N, b, b, a + N, b + N]: st.add_index(v)
		for v in [n * N, i, k, n * N + 1, (n - 1) * N + k, (n - 1) * N + i]: st.add_index(v)
	st.generate_normals()
	return [st.commit(), Transform3D.IDENTITY, m]

# 楕円体の部品
static func blob(rx: float, ry: float, rz: float, x: float, y: float, z: float, m: Material, seg := 14) -> Array:
	return [ball(1, 2, seg), Transform3D(Basis.from_scale(Vector3(rx, ry, rz)), Vector3(x, y, z)), m]

# a から b へ伸びる、太さの変わる棒の部品
static func bone(a: Vector3, b: Vector3, r0: float, r1: float, m: Material, seg := 9) -> Array:
	var y := (b - a).normalized()
	var x := y.cross(Vector3(.2, .3, .93)).normalized()
	return [cyl(r1, r0, a.distance_to(b), seg), Transform3D(Basis(x, y, x.cross(y)), (a + b) / 2), m]

# 火花の材質。日に照らされず、自分で光る
static func spark(col: Color) -> StandardMaterial3D: var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.albedo_color = col; return m

# 見えない大きさの粒を一つだけ入れた束。粒の描き方の支度に使う (Fx.glimpse)
static func speck(mesh: Mesh) -> MultiMeshInstance3D:
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.use_custom_data = true; mm.mesh = mesh; mm.instance_count = 1
	mm.set_instance_transform(0, Transform3D(Basis.from_scale(Vector3.ONE * 1e-5), Vector3.ZERO)); mm.set_instance_custom_data(0, Color(0, 0, 0, 0)); mm.set_instance_color(0, Color.BLACK)
	var o := MultiMeshInstance3D.new(); o.multimesh = mm; return o

# 割れた石の塊。差し渡しはおよそ 1。平らな割れ口が、不ぞろいに並ぶ。頂点の並びは PrismMesh と同じなので、描き方を新しく作らずに済む
static var _stone: ArrayMesh
static func stone() -> ArrayMesh:
	if _stone: return _stone
	var c := Cut.chunk(Vector3.ZERO, .7, 5, 11, .32); var box := AABB(Vector3.ONE * -2, Vector3.ONE * 4); var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in c.size():
		var poly := Cut._rim(c, i, box); var side := Plane(c[i].normal.cross(Vector3(.3, .9, .2)).normalized(), 1)
		for k in range(1, poly.size() - 1): for p: Vector3 in Cut._facing(poly[0], poly[k], poly[k + 1], c[i].normal): st.set_normal(c[i].normal); st.set_tangent(side); st.set_uv(Vector2.ZERO); st.add_vertex(p)
	st.index(); _stone = st.commit(); return _stone

# 四方に散って消える粒。明るい色(1を超える値)は光って見える
static func spray(to: Node3D, at: Vector3, col: Color, n: int, speed: float, sec: float, up := Vector3.ZERO, big := 1.0, ember := Color.BLACK) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	var m: Material = shader("rubble", {"tint": col, "ember": ember})   # 土くれや岩は、石の肌で日に照らされる
	if col.v > .75: m = spark(col)
	if ember != Color.BLACK: p.mesh = stone(); p.material_override = m   # 敵の体のかけらは、割れ石の形
	else: var chip := PrismMesh.new(); chip.size = Vector3(1.7, 1.2, .8); chip.left_to_right = .3; p.mesh = chip; chip.material = m   # 角ばったかけら。丸い粒だと近くで平たい六角形に見える
	p.particle_flag_align_y = true   # 飛ぶ向きに寝かせる。でないと全部が同じ向きに並ぶ
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF   # すぐ消える小さな粒の影は見えないのに、描く回数が倍になる
	p.one_shot = true; p.amount = n; p.explosiveness = 1; p.lifetime = sec; p.local_coords = true
	p.spread = 180 if up == Vector3.ZERO else 80; p.direction = Vector3.UP if up == Vector3.ZERO else up
	p.gravity = -up * speed * .6
	p.initial_velocity_min = speed * .16; p.initial_velocity_max = speed
	p.scale_amount_min = minf(.006 * speed, .7) * big; p.scale_amount_max = minf(.02 * speed, 2.2) * big   # 大技でも、土くれが視界をふさがない大きさまで
	var c := Curve.new(); c.add_point(Vector2(0, 1)); c.add_point(Vector2(1, 0))
	p.scale_amount_curve = c
	p.position = at
	to.add_child(p)
	p.emitting = true
	var t := p.create_tween()
	t.tween_interval(sec + .3); t.tween_callback(p.queue_free); return p
