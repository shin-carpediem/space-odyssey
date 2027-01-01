class_name Flock
# 自然遺産の上を舞いつづける鳥の大群。丘と木立の向こうにある、低い名所のありかを、遠くの空に見せる。形は動かず、飛ぶ道は描き方の側 (flock.gdshader)。
const OVER := ["パムッカレ", "ジャイアンツ・コーズウェー", "グレートバリアリーフ"]   # 低くて、遠くからは見えない名所だけ。増やすと、見分ける目印にならない
const MANY := 6000
static var _mesh: ArrayMesh   # どの名所でも同じ形

static func dress(n: Node3D) -> void:
	if not _mesh:
		var rng := RandomNumberGenerator.new(); rng.seed = 7; var v := PackedVector3Array(); var uv := PackedVector2Array(); var bird := PackedVector2Array([Vector2(0, .42), Vector2(-1, -.12), Vector2(0, -.38), Vector2(0, .42), Vector2(0, -.38), Vector2(1, -.12)])
		for i in MANY:
			var q := Vector3((i + .5) / MANY, sqrt(rng.randf()), rng.randf() * TAU); uv.append_array(bird)
			for c in 6: v.append(q)
		var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_TEX_UV] = uv
		_mesh = ArrayMesh.new(); _mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); _mesh.surface_set_material(0, Shape.shader("flock", {}))
	var f := MeshInstance3D.new(); f.name = "Flock"; f.mesh = _mesh; f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; f.custom_aabb = AABB(Vector3(-480, 0, -480), Vector3(960, 780, 960)); f.visibility_range_end = 4400; n.add_child(f)
