class_name Dome extends MeshInstance3D
# 守りの円の姿。街一つに一枚で、星の子として置く。いつ囲み、いつ消すかは haven.gd が決める。
const HITS := 8              # 一度に見せる波紋の数。haven.gdshader の hit の長さと一致させること
# 星ごとの膜の二つの色。地球は色を抑えた白と淡い青
const LIGHT := {"earth": [Color(.86, .94, 1), Color(.62, .82, 1)], "future": [Color(.45, 1, .86), Color(.55, .5, 1)], "cyber": [Color(1, .35, .85), Color(.3, .55, 1)], "ancient": [Color(.5, .95, .85), Color(.95, .6, .85)],
	"steam": [Color(.75, .95, .8), Color(.8, .6, .95)], "candy": [Color(1, .65, .85), Color(.6, .9, 1)], "machine": [Color(.6, 1, .6), Color(.4, .8, 1)], "crystal": [Color(.7, .6, 1), Color(.5, 1, 1)], "colony": [Color(.8, .85, 1), Color(.65, 1, .9)]}
static var _net := {}         # 半径1の半球と、縁の平らな輪。形も大きさも、描くときに街へ合わせる。true: 起伏に沿う細かい網
var _mat: ShaderMaterial
var _city: City
var _now := 0.0
var _hits := []              # [当たった所 (m), 始まった時刻, 強さ]

# from は術者のいる所 (星の座標)。光の円は、そちら側から走り出す
func _init(c: City, theme: String, from: Vector3) -> void:
	_city = c
	c.sill(c.center); var hilly := c.brim != null
	if not _net.has(hilly): _net[hilly] = _weave(hilly)
	mesh = _net[hilly]; cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var up := c.center; var face := (from.normalized() - up).slide(up); face = face.normalized() if face.length() > 1e-6 else c.east
	transform = Transform3D(Basis(face, up, face.cross(up)), c.origin())
	var col: Array = LIGHT.get(theme, LIGHT.earth); var high := c.roof()
	_mat = Shape.shader("haven", {"r": c.span(), "R": c.R, "base": c.R + c.h, "high": high, "tint": Fx.tone(col[0]), "tint2": Fx.tone(col[1]), "odd": 0.0 if theme == "earth" else 1.0})
	_mat.render_priority = 3   # 雲と大気 (1, 2) より後に描く。でないと昼の空に塗りつぶされる
	material_override = _mat
	var low := 0.0; var over := 0.0
	if hilly: _mat.set_shader_parameter("brim", c.brim); _mat.set_shader_parameter("hilly", 1.0); _mat.set_shader_parameter("spin", atan2(face.dot(c.south), face.dot(c.east)) / TAU); low = -c.span() * .4; over = c.span() * .6
	var w := c.span() * 1.05; custom_aabb = AABB(Vector3(-w, low - w * w / c.R, -w), Vector3(w * 2, high + over - low + w * w / c.R + 1, w * 2))

# 一コマ分の姿。run, rise: 円が走った割合と膜が立った割合 / seal: 閉じてからの秒 / show: 消え残り / lum: 空の明るさ
func pose(dt: float, run: float, rise: float, seal: float, show: float, lum: float) -> void:
	_now += dt; _hits = _hits.filter(func(h): return _now - h[1] < 7)
	for q in [["run", run], ["rise", rise], ["seal", maxf(seal, 0) if rise >= 1 else 9.0], ["show", show], ["lum", lum], ["now", _now], ["hit_n", _hits.size()]]: _mat.set_shader_parameter(q[0], q[1])
	if _hits.is_empty(): return
	_mat.set_shader_parameter("hit", PackedVector4Array(_hits.map(func(h): return Vector4(h[0].x, h[0].y, h[0].z, h[1])))); _mat.set_shader_parameter("hit_p", PackedFloat32Array(_hits.map(func(h): return h[2])))

# 力が当たった。at は星の座標、power は 0〜1.5
func ripple(at: Vector3, power: float) -> void:
	var d := at.normalized(); var flat := (d - _city.center).slide(_city.center); var q := minf(_city.distance(d) / _city.span(), 1)
	var l := basis.inverse() * (flat.normalized() * q if flat.length() > 1e-6 else Vector3.ZERO)
	var m := Vector3(l.x * _city.span(), clampf(at.length() - _city.R - _city.h - _city.sill(d), 0, _city.roof()), l.z * _city.span())
	if _hits.any(func(h): return _now - h[1] < .12 and h[0].distance_to(m) < 20): return   # 同じ所に一度に重ねない
	if _hits.size() >= HITS: _hits.pop_front()
	_hits.append([m, _now, power])

# hilly: 縁の一めもりを細かくし、すそを地面の下まで延ばす
static func _weave(hilly: bool) -> ArrayMesh:
	var A := 768 if hilly else 96; const E := 20
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var rows := []   # [中心からの隔たり, 高さ, 平らな輪か, 起伏に沿うときの、縁からのずれ (LIP 倍) か、すその印]
	if hilly: rows.append([1.0, 0.0, 0.0, -9.0])   # 地面の下まで延ばすすそ
	for j in E + 1: var e := PI / 2 * j / E; rows.append([cos(e), sin(e), 0.0, 0.0])
	for q in ([[1.0, -1.0], [1.0, 0.0], [1.0, 1.0]] if hilly else [[.965, 0.0], [1.035, 0.0]]): rows.append([q[0], 0.0, 1.0, q[1]])   # 起伏に沿う輪は、縁の内・縁・外の三本で地面をなぞる
	for row in rows:
		for i in A + 1:
			var u := float(i) / A - .5; var a := u * TAU   # u は走り出しから測る。両端 (±.5) が向こう側
			st.set_uv(Vector2(u, 0)); st.set_uv2(Vector2(row[2], row[3])); st.set_normal(Vector3.UP); st.add_vertex(Vector3(cos(a) * row[0], row[1], sin(a) * row[0]))
	for j in rows.size() - 1:
		if j == E + int(hilly): continue   # 膜と輪はつながない
		for i in A:
			var q := j * (A + 1) + i
			for v in [q, q + 1, q + A + 1, q + 1, q + A + 2, q + A + 1]: st.add_index(v)
	return st.commit()
