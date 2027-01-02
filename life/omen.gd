class_name Omen
# 攻めの前ぶれ。攻めの届く所の地面に沿って、ひびから光がにじむ (shaders/omen.gdshader)。見せるだけで、何にも触れない

# どちらも、to の子として出す。at を中心に r まで。高い土地でも当たる広さ (Assault._near) と同じになるよう、海面の高さで測る。sec 秒かけて強まり、消える
static func disc(to: Node3D, p: Planet, at: Vector3, r: float, col: Color, sec: float) -> void:
	const N := 28; const RINGS := 5
	var up := at.normalized(); var side := up.cross(Vector3(.3, .8, .52)).normalized(); var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in RINGS + 1: for i in N + 1:
		var k := float(j) / RINGS; _dot(st, p, (up * p.R + side.rotated(up, i * TAU / N) * r * k).normalized(), Vector2(0, k))
	_weave(st, N, RINGS); var n := _show(to, st, col)
	Fx.flow(n, func(q): Fx.put(n, "heat", q), sec).tween_callback(n.queue_free)

# 線 line (始点と終点の向き) に沿って、芯から half までの帯と、両の縁に立つ低い光の幕
static func lane(to: Node3D, p: Planet, line: Array[Vector3], half: float, col: Color) -> MeshInstance3D:
	var n := clampi(int(line[0].distance_to(line[1]) * p.R / 18), 4, 90); var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var side := line[0].cross(line[1]).normalized() * half / p.R
	for y in 5: for i in n + 1: _dot(st, p, (line[0].slerp(line[1], float(i) / n) + side * (y - 2) / 2.0).normalized(), Vector2(float(i) / n, absf(y - 2) / 2.0))
	_weave(st, n, 4)
	for e in 2:
		for high in 2: for i in n + 1: _dot(st, p, (line[0].slerp(line[1], float(i) / n) + side * (e * 2 - 1)).normalized(), Vector2(float(i) / n, 1), high, 9.0)
		_weave(st, n, 1, (5 + e * 2) * (n + 1))
	return _show(to, st, col)

static func _dot(st: SurfaceTool, p: Planet, d: Vector3, uv: Vector2, high := 0.0, tall := 0.0) -> void:
	st.set_color(Color(high, 0, 0)); st.set_uv(uv); st.add_vertex(d * (p.R + p.ground(d) + .35 + high * tall))
# 横に n 升、縦に m 升の網を張る
static func _weave(st: SurfaceTool, n: int, m: int, from := 0) -> void:
	for j in m: for i in n:
		var q := from + j * (n + 1) + i
		for v in [q, q + 1, q + n + 1, q + 1, q + n + 2, q + n + 1]: st.add_index(v)
static func _show(to: Node3D, st: SurfaceTool, col: Color) -> MeshInstance3D: return Fx.part(to, st.commit(), "omen", col)
