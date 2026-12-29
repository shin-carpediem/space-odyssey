class_name Shattered
# 砕けた月 (Body.broken_moon)。大きく割れた月と、そこから星を巻いて伸びる、かけらの帯。どれも動かず、押し返さない
const DIST := 4.6        # 星の中心からの隔たり (星の半径の倍数)
const SIZE := .52

# 割れた球。cuts は [外向きの面の向き, 中心からの割合]。面の外側を、でこぼこの割れ口まで削る
static func _chunk(cuts: Array, sd: int, seg: int) -> ArrayMesh:
	var no := FastNoiseLite.new(); no.seed = sd; no.frequency = 1.7; no.fractal_octaves = 4; var src := SphereMesh.new(); src.radius = 1; src.height = 2; src.radial_segments = seg; src.rings = seg / 2
	var st := SurfaceTool.new(); st.create_from(src, 0); st.deindex(); var raw := st.commit_to_arrays(); var out := SurfaceTool.new(); out.begin(Mesh.PRIMITIVE_TRIANGLES); out.set_smooth_group(-1)
	var v: PackedVector3Array = raw[Mesh.ARRAY_VERTEX]
	for q in v:
		var d := q.normalized(); var r := 1.0 + no.get_noise_3dv(d * 1.5) * .03; var inner := 0.0
		for c in cuts:
			var along: float = d.dot(c[0]); var to: float = (c[1] + no.get_noise_3dv(d * 2.2 + c[0] * 7) * .20 + no.get_noise_3dv(d * 7.0) * .07) / maxf(along, .001)
			if along > 0 and to < r: r = maxf(to, .05); inner = 1.0
		out.set_color(Color(inner, 0, 0)); out.add_vertex(d * r)
	out.generate_normals(); return out.commit()

# 月の向き、帯が伸びていく向き、帯の面に立つ向き。帯は、月から夜の側をまわり、昼の側でまばらに終わる
static func lane(sun: Vector3) -> Array:
	var side := sun.cross(Vector3.UP).normalized(); var at := (-side * .86 - sun * .10 + Vector3.UP * .34).normalized(); var way := (-sun * .82 + Vector3.UP * .30 + side * .2).slide(at).normalized(); return [at, way, at.cross(way)]
static func build(p: Planet, sun: Vector3) -> void:
	var m := Shape.shader("moon", {"sun": sun, "crust": Vector3(.62, .55, .48), "core": Vector3(.60, .27, .13)}); var l := lane(sun); var at: Vector3 = l[0]; var way: Vector3 = l[1]; var flat: Vector3 = l[2]
	var rift := (way * .9 - at * .5 + flat * .25).normalized(); var big := p.R * SIZE
	for q in [[[[rift, .18]], Vector3.ZERO, Vector3.ZERO], [[[-rift, -.34], [(flat - way * .2).normalized(), .30]], rift * .56 - flat * .16, Vector3(.12, .2, -.16)], [[[-rift, -.30], [(-flat + way * .1).normalized(), -.10]], rift * .86 - flat * .46, Vector3(-.2, .1, .3)]]:   # 割れた本体と、離れかけた二つ: [割れ口, ずれ, 傾き]
		var n := MeshInstance3D.new(); n.mesh = _chunk(q[0], p.body.seed + 3, 72); n.material_override = m; n.transform = Transform3D(Basis.from_euler(q[2]).scaled(Vector3.ONE * big), at * p.R * DIST + q[1] * big); n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; p.add_child(n)
	var r := RandomNumberGenerator.new(); r.seed = p.body.seed + 77
	for form in 3:   # かけら。月の近くは大きく混み、離れるほど小さくまばらに散る
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = _chunk([[Vector3(.6, .5, .62).normalized(), .35], [Vector3(-.5, .7, -.5).normalized(), .5]], 40 + form, 10); mm.instance_count = 190
		for i in mm.instance_count:
			var u := pow((i + r.randf()) / mm.instance_count, 1.5); var a := .10 + u * 5.4; var s := p.R * lerpf(.085, .010, pow(u, .45)) * pow(r.randf(), 1.8) + p.R * .0035; var wide := lerpf(.10, .26, u) * p.R
			mm.set_instance_transform(i, Transform3D(Basis.from_euler(Vector3(r.randf(), r.randf(), r.randf()) * TAU).scaled(Vector3(1, r.randf_range(.5, 1), r.randf_range(.6, 1)) * s), (at * cos(a) + way * sin(a)) * (p.R * DIST + r.randfn() * wide) + flat * r.randfn() * wide * .55))
		var n := MultiMeshInstance3D.new(); n.multimesh = mm; n.material_override = m; n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; p.add_child(n)
