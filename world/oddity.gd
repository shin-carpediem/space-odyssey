class_name Oddity
# 地球でない星に転がる「岩」。文明ごとに、石ではない何かが地面から出ている。大きさは岩 (半径およそ1.5) に合わせ、当たりや壊れ方は岩のまま
static func facet(m: Mesh) -> Mesh:   # 面ごとに平らに光を返す、角の立った形にする
	var st := SurfaceTool.new(); st.create_from(m, 0); st.deindex(); st.set_smooth_group(-1); st.generate_normals(); return st.commit()

static func rock(b: Body, far: bool) -> ArrayMesh:
	var r := RandomNumberGenerator.new(); r.seed = b.seed
	var base: Color = b.cols[3].lightened(.12); var o := []
	match b.theme:
		"crystal":   # 地を割って生えた、六角の結晶の束
			var ma := [Themes.mat(Color(.45, .4, .95), .07, .1, .12, 9), Themes.mat(Color(.3, .7, .9), .1, .1, .1, 9), Themes.mat(Color(.75, .4, .85), .07, .1, .14, 9)]
			for i in 5 if far else 9:
				var a := i * 2.4; var out := .18 + i * .12; var h := lerpf(2.7, .7, i / 9.0) * r.randf_range(.8, 1.2); var w := lerpf(.36, .16, i / 9.0)
				var y := Vector3(cos(a) * out * .8, 1, sin(a) * out * .8).normalized(); var x := y.cross(Vector3(.2, .3, .93)).normalized(); var bs := Basis(x, y, x.cross(y)); var at := Vector3(cos(a) * out, -.3, sin(a) * out)
				o.append([facet(Shape.cyl(w, w * .8, h, 6)), Transform3D(bs, at + y * h / 2), ma[i % 3]]); o.append([facet(Shape.cyl(0, w, w * 2.1, 6)), Transform3D(bs, at + y * (h + w * 1.05)), ma[i % 3]])
		"machine":   # 半ば埋もれた機械の残骸: 筐体、突き出た軸、灯の残る継ぎ目
			var hull := Themes.mat(Color(.3, .31, .34), 0, .12, .5, 4); var dark := Themes.mat(Color(.1, .1, .12), 0, .12, .4, 8); var lamp := Themes.mat(Color(1, .42, .08), 1.6, 0, .4, 9)
			for i in 4:
				var bs := Basis.from_euler(Vector3(r.randf_range(-.35, .35), r.randf() * TAU, r.randf_range(-.35, .35))); var s := lerpf(1.5, .6, i / 3.0); var at := Vector3(cos(i * 2.2), 0, sin(i * 2.2)) * i * .42 + Vector3.UP * .15
				o.append([Shape.box(s, s * .75, s * 1.2), Transform3D(bs, at), hull]); o.append([Shape.box(s * 1.02, s * .05, s * 1.22), Transform3D(bs, at + bs.y * s * .16), lamp if i < 2 else dark])
				o.append([Shape.cyl(s * .1, s * .1, s * 1.5, 8), Transform3D(bs, at + bs.y * s * .5 + bs.x * s * .25), dark])
		"steam":   # 地に刺さった歯車と、折れた管
			var brass := Themes.mat(Color(.52, .34, .14), 0, .12, .45, 8); var verd := Themes.mat(Color(.2, .42, .35), 0, .12, .8, 4)
			for g in [[1.15, Vector3(0, .35, 0), Vector3(1.25, .3, .1), brass], [.7, Vector3(1.0, .1, .5), Vector3(.5, 1.2, .3), verd]]:
				var bs := Basis.from_euler(g[2]); var n := 10 if far else 14
				var tor := TorusMesh.new(); tor.inner_radius = g[0] * .72; tor.outer_radius = g[0]; tor.rings = 16 if far else 28; tor.ring_segments = 6
				o.append([tor, Transform3D(bs, g[1]), g[3]]); o.append([Shape.cyl(g[0] * .22, g[0] * .22, .34, 12), Transform3D(bs, g[1]), g[3]])
				for i in n: o.append([Shape.box(g[0] * .22, .24, g[0] * .2), Transform3D(bs * Basis(Vector3.UP, i * TAU / n), g[1]).translated_local(Vector3(g[0] * 1.04, 0, 0)), g[3]])
				for i in 3: o.append([Shape.box(g[0] * 1.6, .12, g[0] * .14), Transform3D(bs * Basis(Vector3.UP, i * PI / 3), g[1]), g[3]])
			o.append(Shape.bone(Vector3(-1.2, -.3, -.4), Vector3(-.7, 1.1, .1), .2, .2, verd)); o.append(Shape.bone(Vector3(-.7, 1.1, .1), Vector3(-.1, 1.35, .5), .2, .2, verd))
		"candy":   # 砂糖をまぶした飴玉と、刺さった渦巻き飴
			var cols := [Color(.85, .12, .2), Color(.12, .62, .48), Color(.95, .55, .1), Color(.75, .3, .7)]
			for i in 5: var s: float = [1.0, .7, .55, .42, .5][i]; o.append([Shape.ball(s, s * 1.64, 16 if far else 36), Shape.at(s * .45, cos(i * 2.1) * i * .33, sin(i * 2.1) * i * .33), Themes.mat(cols[i % 4], 0, 0, .12, 9)])
			var white := Themes.mat(Color(.95, .92, .88), 0, 0, .2, 9); o.append(Shape.bone(Vector3(-.9, -.4, .6), Vector3(-1.15, 1.7, .75), .07, .07, white))
			for i in 4: var tor := TorusMesh.new(); tor.inner_radius = i * .17; tor.outer_radius = .17 + i * .17; tor.rings = 12 if far else 24; tor.ring_segments = 6; o.append([tor, Transform3D(Basis.from_euler(Vector3(PI / 2, .5, 0)), Vector3(-1.2, 2.2, .78)), white if i % 2 else Themes.mat(cols[0], 0, 0, .15, 9)])
		"cyber":   # 傾いて突き出た黒い板。縁に光が走る
			var obs := Themes.mat(Color(.05, .04, .08), 0, .12, .1, 9)
			for i in 4:
				var bs := Basis.from_euler(Vector3(r.randf_range(-.3, .3), i * 1.7, r.randf_range(-.4, .4))); var h: float = [2.6, 1.7, 1.2, .8][i]; var w: float = [.8, .7, .9, .5][i]; var at := Vector3(cos(i * 2.0), 0, sin(i * 2.0)) * i * .4 + bs.y * h * .35
				o.append([Shape.box(w, h, w * .45), Transform3D(bs, at), obs])
				for q in [-1, 1]: o.append([Shape.box(.035, h * .98, .035), Transform3D(bs, at + bs.x * w * .5 * q + bs.z * w * .225), Themes.mat(Color(1, .1, .65) if i % 2 == 0 else Color(.1, .8, 1), 1.8, 0, .4, 9)])
		"ancient":   # 崩れた巨柱の胴と、金の輪
			var mar := Themes.mat(Color(.7, .67, .6), 0, 0, .7, 3); mar.set_shader_parameter("kind", 9); var gold := Themes.mat(Color(.8, .55, .18), .05, .12, .3, 8)
			for q in [[Vector3(0, .35, 0), Vector3(.18, 0, .12), .95, 1.5], [Vector3(1.35, .3, .5), Vector3(1.45, .6, 0), .62, 1.3], [Vector3(-1.1, .1, .8), Vector3(1.3, 2.2, .2), .5, .7]]:
				var bs := Basis.from_euler(q[1]); o.append([Shape.cyl(q[2] * .94, q[2], q[3], 20), Transform3D(bs, q[0]), mar]); o.append([Shape.cyl(q[2] * 1.03, q[2] * 1.03, .12, 20), Transform3D(bs, q[0] + bs.y * q[3] * .36), gold])
				for i in 0 if far else 16: o.append([Shape.cyl(.05, .06, q[3] * .98, 5), Transform3D(bs, q[0] + bs * Vector3(cos(i * TAU / 16) * q[2] * .97, 0, sin(i * TAU / 16) * q[2] * .97)), mar])
		"future":   # つり合って積み重なる、白い磨かれた玉石。あいだに光の輪
			var white := Themes.mat(Color(.8, .78, .75), 0, 0, .18, 9); var ring := Themes.mat(Color(.1, .85, 1), 1.5, 0, .4, 9); var y := -.1
			for i in 4: var s: float = [1.25, .85, .6, .32][i]; y += s * .42; o.append([Shape.ball(s, s * .9, 16 if far else 36), Shape.at(y, sin(i * 2.0) * .12, cos(i * 2.0) * .1), white]); y += s * .42; o.append([Shape.cyl(s * .3, s * .3, .05, 18), Shape.at(y), ring])
		_: return Flora.rock(base, b.seed, far, b.map)
	return Shape.merge(o)
