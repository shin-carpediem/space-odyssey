class_name Flora
# 木・草・岩の形。葉は葉柄ごとの小さな板を球状の法線で照らす。
static func _cards(list: Array, ma: Material) -> Array:
	# list: [中心, 右ベクトル, 上ベクトル, 法線]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for c in list:
		for q in [[-1, -1], [1, 1], [1, -1], [-1, -1], [-1, 1], [1, 1]]:
			st.set_normal(c[3]); st.set_uv(Vector2(q[0] * .5 + .5, q[1] * .5 + .5))
			st.add_vertex(c[0] + c[1] * q[0] + c[2] * q[1])
	return [st.commit(), Transform3D(), ma]

static func leaf(c: Color, mode := 0) -> ShaderMaterial:
	return Planet.shader("leaf", {"col": c, "mode": mode})

static func broad(c: Color, sd: int, far := false) -> Array:
	var r := RandomNumberGenerator.new()
	r.seed = sd
	var bark := Themes.mat(Color(.3, .22, .16), 0, 0, .9, 6)
	var parts := []; var cards := []
	var p := Vector3(0, -.6, 0); var w := .42
	for i in 4:  # 少しずつ曲がる幹
		var q := p + Vector3(r.randfn() * .16, 1.25, r.randfn() * .16)
		parts.append(Fauna._bone(p, q, w, w * .84, bark)); p = q; w *= .84
	for i in 5: parts.append(Fauna._bone(Vector3(0, .25, 0), Vector3(cos(i * 1.26) * .75, -.35, sin(i * 1.26) * .75), .2, .05, bark))
	var mid := p + Vector3(0, 1.1, 0)
	for i in 9:
		var a := i * 2.4 + r.randf() * .5
		var tip := p + Vector3(cos(a) * r.randf_range(1.2, 2.5), r.randf_range(.2, 2.6), sin(a) * r.randf_range(1.2, 2.5))
		var from := p - Vector3(0, r.randf_range(0, 1.3), 0)
		var bend := from.lerp(tip, .5) + Vector3(0, .35, 0)
		if not far: parts.append_array([Fauna._bone(from, bend, .13, .08, bark), Fauna._bone(bend, tip, .08, .025, bark)])
		for j in 8 if far else 34:
			var o := Vector3(r.randfn(), r.randfn() * .75, r.randfn()) * .62
			var ce := tip + o
			var x := Vector3(r.randfn(), r.randfn(), r.randfn()).normalized()
			var y := x.cross(Vector3(r.randfn(), r.randfn(), r.randfn())).normalized()
			var s := r.randf_range(.4, .62) * (2.0 if far else 1.0)
			cards.append([ce, x * s, y * s, ((ce - mid).normalized() + Vector3(0, .35, 0)).normalized()])
	parts.append(_cards(cards, leaf(c)))
	return parts

static func conifer(c: Color, sd: int, far := false) -> Array:
	var r := RandomNumberGenerator.new()
	r.seed = sd
	var parts := [Fauna._bone(Vector3(0, -.6, 0), Vector3(0, 9.6, 0), .3, .03, Themes.mat(Color(.26, .18, .13), 0, 0, .9, 6))]
	var cards := []
	var rows := 9 if far else 20
	for i in rows:
		var k := i / float(rows)
		var l := lerpf(2.5, .35, k) * .5
		for j in 6 if far else 8:
			var a := j * TAU / (6 if far else 8) + i * 1.3 + r.randf() * .3
			var out := Vector3(cos(a), -.32 + k * .5, sin(a)).normalized()
			var side := out.cross(Vector3.UP).normalized().rotated(out, r.randfn() * .35)
			cards.append([Vector3(0, 1.3 + k * 8.2, 0) + out * l, out * l, side * l * (.95 if far else .6), (out + Vector3(0, .8, 0)).normalized()])
	parts.append(_cards(cards, leaf(c, 1)))
	return parts

static func at(parts: Array, x: float, z: float) -> Array:
	return parts.map(func(p): return [p[0], Transform3D(Basis(), Vector3(x, 0, z)) * p[1], p[2]])

static func grass(c: Color) -> ArrayMesh:
	var r := RandomNumberGenerator.new()
	r.seed = 5
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 26:
		var a := r.randf() * TAU
		var o := Vector3(r.randfn(), 0, r.randfn()) * .3
		var h := r.randf_range(.25, .72); var w := Vector3(cos(a), 0, sin(a)) * r.randf_range(.012, .022)
		var lean := Vector3(-sin(a), 0, cos(a)) * r.randf_range(.05, .3)
		var m := o + Vector3(0, h * .55, 0) + lean * .35; var t := o + Vector3(0, h, 0) + lean
		st.set_normal((Vector3.UP + lean * .8).normalized())
		for v in [o - w, m - w * .8, o + w, o + w, m - w * .8, m + w * .8, m - w * .8, t, m + w * .8]: st.add_vertex(v)
	st.set_material(leaf(c, 2))
	return st.commit()

static func flower(c: Color) -> ArrayMesh:
	var pe := Themes.mat(c, 0, 0, .6, 9); var ye := Themes.mat(Color(1, .8, .2), 0, 0, .6, 9); var gr := Themes.mat(Color(.2, .38, .1), 0, 0, .8, 9)
	var o := []
	for f in 3:
		var b := Vector3(cos(f * 2.1) * .22, 0, sin(f * 2.1) * .22); var h := .38 + f * .09
		o.append_array([Fauna._bone(b, b + Vector3(.02, h, .02), .009, .006, gr), Fauna._e(.022, .014, .022, b.x + .02, h + .008, b.z + .02, ye)])
		for i in 6: o.append(Fauna._e(.034, .006, .034, b.x + .02 + cos(i * TAU / 6) * .045, h, b.z + .02 + sin(i * TAU / 6) * .045, pe))
	return Planet.merge(o)

static func rock(c: Color, sd: int) -> ArrayMesh:
	var n := FastNoiseLite.new()
	n.seed = sd; n.frequency = .55; n.fractal_octaves = 3
	var out := []
	for k in 3:
		var s := Planet.ball(1, 2, 20)
		var arr := s.get_mesh_arrays()
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		for i in v.size():
			var q := v[i]
			var d := 1.0 + n.get_noise_3dv(q * 1.5 + Vector3.ONE * k * 9) * .75
			q = q * d
			v[i] = Vector3(q.x * 1.25, clampf(q.y, -.7, .75), q.z)  # 上面を割れたように平らに
		arr[Mesh.ARRAY_VERTEX] = v
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		var st := SurfaceTool.new()
		st.create_from(m, 0); st.generate_normals()
		out.append([st.commit(), Transform3D(Basis(Vector3.UP, k * 2.0).scaled(Vector3.ONE * [1.15, .55, .32][k]), [Vector3(0, .3, 0), Vector3(1.4, .1, .5), Vector3(-1.1, .05, .9)][k]), null])
	var ma := Themes.mat(c, 0, 0, .95, 7)
	for p in out: p[2] = ma
	return Planet.merge(out)
