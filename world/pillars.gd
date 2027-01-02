class_name Pillars
# 武陵源の石柱。水平に積もった砂岩が、縦の割れ目に沿って崩れ残った、ほぼまっすぐな柱。頂と段に木が生える。柱どうしは離れて立ち、あいだを歩いて抜けられる
# まん中の柱は中が空いていて、根もとの裂け目から、浮いた街の別世界 (aloft.gd) へ昇れる
# 形は pillars.res に作り置く (pillars_bake.gd)。ここは、それに材質を付け、木を植える
const FILE := "res://world/pillars.res"
const FLOOR := .35           # 昇る穴の床の高さ。まわりの地面より少し高い
static var _mesh: Mesh
static func mesh() -> Mesh:
	if _mesh == null:
		_mesh = load(FILE); var m := Themes.mat(Color(.46, .41, .35), 0, 0, .95, 7); m.set_shader_parameter("vivid", true); m.set_shader_parameter("crag", .95); m.set_shader_parameter("strata", .7); m.set_shader_parameter("ground", load("res://world/ground.png")); _mesh.surface_set_material(0, m); _mesh.surface_set_material(1, Aloft.skin("aloft", {"kind": 2}))
	return _mesh

static func dress(p: Planet, n: MeshInstance3D) -> void:
	if p.tree_forms: n.add_child(Pines.new(p, n))
	if n.mesh.has_meta("path"): p.add_child(Aloft.new(p, n))
# 木。地球の木の形を借りる。足もとの岩が欠けて無くなった木は消え、岩が戻れば現れる
class Pines extends Node3D:
	const FAR := 60.0        # 柱のまん中からの遠さ。これより遠くは粗い木。頂の木は、ふもとからは粗い形で足り、登れば細かい形になる
	var rock: MeshInstance3D; var _was: Mesh; var _sets: Array[Array] = []   # [MultiMesh, 姿勢]
	func _init(p: Planet, n: MeshInstance3D) -> void:
		rock = n; _was = n.mesh; var by := {}
		for q: Array in n.mesh.get_meta("trees", []): by.get_or_add(Vector2i(q[0], q[2]), []).append(q[1])
		for b: Vector2i in by: for far in 2:
			var own: Array = by[b]; var k := b.x; var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = p.tree_forms[far][k]; mm.instance_count = own.size(); mm.custom_aabb = Planet.same_box(own, p.tree_forms[0][k], p.tree_forms[1][k])
			for i in own.size(): mm.set_instance_transform(i, own[i])
			var m := MultiMeshInstance3D.new(); m.multimesh = mm; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(m); _sets.append([mm, own])
			if far: m.visibility_range_begin = FAR
			else: m.visibility_range_end = FAR
	func _process(_dt: float) -> void:
		if rock.mesh == _was: return
		_was = rock.mesh; var tri := _was.generate_triangle_mesh()
		for q in _sets: for i in q[1].size():
			var t: Transform3D = q[1][i]; var hit := tri.intersect_ray(t.origin + Vector3.UP * .8, Vector3.DOWN); var on := not hit.is_empty() and (hit.position as Vector3).distance_to(t.origin) < 1.2
			(q[0] as MultiMesh).set_instance_transform(i, t if on else Transform3D(Basis.from_scale(Vector3.ONE * 1e-4), t.origin))
