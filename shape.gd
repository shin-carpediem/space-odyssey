class_name Shape
# 形を組み立てる共通の道具。部品は [Mesh, Transform3D, Material] で表し、merge() で1つにまとめる。
static func shader(n: String, params := {}) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/%s.gdshader" % n)
	for k in params:
		m.set_shader_parameter(k, params[k])
	return m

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

# 楕円体の部品
static func blob(rx: float, ry: float, rz: float, x: float, y: float, z: float, m: Material) -> Array:
	return [ball(1, 2, 14), Transform3D(Basis.from_scale(Vector3(rx, ry, rz)), Vector3(x, y, z)), m]

# a から b へ伸びる、太さの変わる棒の部品
static func bone(a: Vector3, b: Vector3, r0: float, r1: float, m: Material) -> Array:
	var y := (b - a).normalized()
	var x := y.cross(Vector3(.2, .3, .93)).normalized()
	return [cyl(r1, r0, a.distance_to(b), 9), Transform3D(Basis(x, y, x.cross(y)), (a + b) / 2), m]
