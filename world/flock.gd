class_name Flock
# 自然遺産の上を舞いつづける鳥の大群。丘と木立の向こうにある、低い名所のありかを、遠くの空に見せる。形は動かず、飛ぶ道は描き方の側 (flock.gdshader)。
const OVER := ["パムッカレ", "ジャイアンツ・コーズウェー", "グレートバリアリーフ"]   # 低くて、遠くからは見えない名所だけ。増やすと、見分ける目印にならない
const MANY := 6000
static var _mesh: ArrayMesh   # どの名所でも同じ形
static var _all: Array[MeshInstance3D] = []; static var _step := 0; static var _wait := 0.0; static var _pace := Fx.Pace.new()   # 置いた群れ / 支度がどこまで進んだか / 次までの秒
const ASK := 4.0             # 裏に頼んでから、受け取るまでの秒。組み立ては 1 秒ほどで終わる

static func dress(n: Node3D) -> void:
	if not _mesh:
		var rng := RandomNumberGenerator.new(); rng.seed = 7; var v := PackedVector3Array(); var uv := PackedVector2Array(); var bird := PackedVector2Array([Vector2(0, .42), Vector2(-1, -.12), Vector2(0, -.38), Vector2(0, .42), Vector2(0, -.38), Vector2(1, -.12)])
		for i in MANY:
			var q := Vector3((i + .5) / MANY, sqrt(rng.randf()), rng.randf() * TAU); uv.append_array(bird)
			for c in 6: v.append(q)
		var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_TEX_UV] = uv
		_mesh = ArrayMesh.new(); _mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); _mesh.surface_set_material(0, Shape.shader("flock", {}))
	var f := MeshInstance3D.new(); f.name = "Flock"; f.mesh = _mesh; f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; f.custom_aabb = AABB(Vector3(-480, 0, -480), Vector3(960, 780, 960)); f.visibility_range_end = 4400; f.visible = _step > 2; n.add_child(f); _all.append(f)

# 描き方の支度。組み立てに 1 秒ほどかかり、初めて見えた時に画面が止まる。先に裏で組み立てさせ (prewarm.gd の marked)、見えない大きさで一度描いてから、群れを出す
static func prepare(at: Node) -> void:
	if _step > 2: return
	_wait -= minf(at.get_process_delta_time(), .1)
	if _wait > 0 or not _pace.ready(at.get_process_delta_time()): return
	if _step == 0 and not Prewarm.able(): _step = 1   # 裏で組み立てられないブラウザ
	if _step < 2:
		var n := MeshInstance3D.new(); n.mesh = _mesh; n.scale = Vector3.ONE * 1e-5; n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; n.custom_aabb = AABB(-Vector3.ONE, Vector3.ONE * 2)
		if _step == 0: n.material_override = Prewarm.marked(_mesh.surface_get_material(0)); _wait = ASK
		Fx.glimpse(at.get_viewport().get_camera_3d()).add_child(n)
	else: for f in _all: if is_instance_valid(f): f.show()
	_step += 1
