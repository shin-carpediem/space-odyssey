class_name Blizzard extends Node3D
# 地球の凍てつく土地の吹雪: 風に流れる粒と、地をはう雪煙と、空を閉ざす雪雲。吹いている間だけ描く
const SPEED := 17.0   # 風の速さ
const COUNT := 9000
var _flakes := Shape.shader("flakes")
var _drift := Shape.shader("drift")
var _flow := 0.0; var _moved := Vector3.ZERO; var _last := Vector3.ZERO

func _init() -> void:
	visible = false; _drift.render_priority = 1; _flakes.render_priority = 2   # 空の雲や別の星も隠すので、後から重ねる
	var full := QuadMesh.new(); full.size = Vector2.ONE * 2
	for q in [[full, _drift], [_grains(), _flakes]]:
		var n := MeshInstance3D.new(); n.mesh = q[0]; n.material_override = q[1]; n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.custom_aabb = AABB(Vector3.ONE * -1e6, Vector3.ONE * 2e6); add_child(n)

# 粒ごとに四角一枚。頂点の場所は箱の中の居場所、色はその粒のくせ
static func _grains() -> ArrayMesh:
	var v := PackedVector3Array(); var c := PackedColorArray(); var uv := PackedVector2Array(); var ix := PackedInt32Array(); var rng := RandomNumberGenerator.new(); rng.seed = 7
	for i in COUNT:
		var at := Vector3(rng.randf(), rng.randf(), rng.randf()); var k := Color(rng.randf(), rng.randf(), rng.randf(), rng.randf())
		for e in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]: v.append(at); c.append(k); uv.append(e)
		for j in [0, 1, 2, 0, 2, 3]: ix.append(i * 4 + j)
	var arr := []; arr.resize(Mesh.ARRAY_MAX); arr[Mesh.ARRAY_VERTEX] = v; arr[Mesh.ARRAY_COLOR] = c; arr[Mesh.ARRAY_TEX_UV] = uv; arr[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr); return m

# at: 星の中心から見た目の位置、high: 地面からの高さ、light: 空の明るさ 0〜1
func blow(amount: float, at: Vector3, high: float, wind: Vector3, light: float, dt: float) -> void:
	visible = amount > .01
	if not visible: _flow = 0; _moved = Vector3.ZERO; _last = at; return
	var up := at.normalized(); var by := at - _last; _last = at
	if by.length() < 50: _moved += Vector3(by.dot(wind), by.dot(up), by.dot(wind.cross(up)))
	_flow += SPEED * dt; var tone := Vector3(.80, .84, .89) * lerpf(.13, 1, light)
	for m: ShaderMaterial in [_flakes, _drift]:
		for k in [["wind", wind], ["flow", _flow], ["amount", amount], ["tone", tone]]: m.set_shader_parameter(k[0], k[1])
	_flakes.set_shader_parameter("moved", _moved); _drift.set_shader_parameter("eye", at); _drift.set_shader_parameter("eye_h", high)

# 初めて吹いた時に止まらないよう、始めに描き方を支度しておく (Fx.glimpse)
func warm(root: Node3D) -> void:
	for m in [_flakes, _drift]:
		var n := MeshInstance3D.new(); n.mesh = QuadMesh.new(); n.mesh.size = Vector2.ONE * 1e-5; n.material_override = m; root.add_child(n)
