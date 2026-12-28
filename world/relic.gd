class_name Relic
# 地球の古代遺構に、長い時を重ねる。組み方は planet.gd の _make_ruin のまま、石の角を欠けさせ、参道の敷石を地面に沿って沈め、草木を根づかせる。
# どれも見た目だけで、壁の当たりや床の高さは変えない。石室の中には何も足さない (苔も草も、壁の外だけ。relic.gdshader)
static var _n := FastNoiseLite.new()

static func _bite(at: Vector3, freq: float) -> float:   # 0〜1。ほとんどの所は 0 で、所々だけ深い
	return clampf((_n.get_noise_3dv(at * freq * 100) + .02) * 2.6, 0, 1)

# 輪切りの輪 [半径, 高さ, 欠けやすさ] を下から上へつないだ、角の欠けた円柱。jag は折れ口の荒れ
static func drum(rings: Array, seg: int, wear: float, at: Vector3, jag := 0.0) -> Mesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var v := []
	for g in rings:
		var row := []
		for k in seg:
			var a := k * TAU / seg; var q := Vector3(cos(a) * g[0], g[1], sin(a) * g[0]); var b := _bite(q + at, .5) * .65 + _bite(q + at, 1.7) * .35
			row.append(q - Vector3(cos(a), 0, sin(a)) * minf(b * wear * g[2], g[0]) - Vector3(0, b * wear * g[2] * .6 + (jag * g[3] * (.5 + .5 * sin(a + at.x) + _bite(q + at, 1.1)) if jag > 0 else 0.0), 0))
		v.append(row)
	for i in v.size() - 1:
		st.set_smooth_group(0 if absf(rings[i + 1][1] - rings[i][1]) > absf(rings[i + 1][0] - rings[i][0]) else i + 1)
		for k in seg: var q := (k + 1) % seg; for p in [v[i][k], v[i + 1][q], v[i + 1][k], v[i][k], v[i][q], v[i + 1][q]]: st.add_vertex(p)
	st.generate_normals(); st.index(); return st.commit()   # 番号付きの壁と一つにまとめるので、こちらも番号付きにする

# 角の欠けた切り石。面を細かく割り、縁に近いほど内へ削る
static func block(size: Vector3, cell: float, wear: float, at: Vector3) -> Mesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var hs := size / 2
	var worn := func(q: Vector3) -> Vector3:
		var d := hs - q.abs(); var s := [d.x, d.y, d.z]; s.sort()
		return q * (Vector3.ONE - Vector3.ONE * minf(1, wear * (_bite(q + at, .9) * .6 + _bite(q + at, 2.3) * .5 + .08)) * smoothstep(cell * 1.1, 0, s[1]) / hs.max(Vector3.ONE * .3))
	for f in 6:
		var ax := f / 2; var sg := 1.0 if f % 2 else -1.0; var u := (ax + 1) % 3; var w := (ax + 2) % 3; var nu := clampi(roundi(size[u] / cell), 1, 40); var nw := clampi(roundi(size[w] / cell), 1, 40); st.set_smooth_group(f)
		for i in nu:
			for j in nw:
				var c := []
				for e in [[0, 0], [1, 0], [1, 1], [0, 1]]: var q := Vector3.ZERO; q[ax] = hs[ax] * sg; q[u] = lerpf(-hs[u], hs[u], (i + e[0]) / float(nu)); q[w] = lerpf(-hs[w], hs[w], (j + e[1]) / float(nw)); c.append(worn.call(q))
				for e in ([0, 2, 1, 0, 3, 2] if sg > 0 else [0, 1, 2, 0, 2, 3]): st.add_vertex(c[e])
	st.generate_normals(); st.index(); return st.commit()   # 番号付きの壁と一つにまとめるので、こちらも番号付きにする

# parts は新品の部品。stone を着た物だけ、古びた形に替える。ruin は置き場所の決まった節で、草木はその子に加わる
static func weathered(p: Planet, ruin: Node3D, parts: Array, stone: Material) -> ArrayMesh:
	_n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH; _n.frequency = .01; _n.fractal_octaves = 2; _n.seed = 5
	var H := Planet.HALL; var r := RandomNumberGenerator.new(); r.seed = hash([p.body.seed, p.ruins.size(), "relic"])
	var to := ruin.transform.affine_inverse(); var up := ruin.basis.y
	var land := func(x: float, z: float) -> float: var d := (ruin.transform * Vector3(x, 0, z)).normalized(); return (to * (d * (p.R + p.natural_height(d)))).y   # 遺構から見た地面の高さ
	var wet := clampf(p.moisture(up, p.lowness(p.natural_height(up))) + .45, 0, 1)
	var old := Shape.shader("relic", {"base": stone.get_shader_parameter("base"), "hall": H, "roof": Planet.HALL_H, "north": ruin.basis.inverse() * Vector3.UP, "wet": wet, "ground": load("res://world/ground.png")})
	var out := []; var shafts := []; var kept := {}
	for q in parts:
		var m: Mesh = q[0]; var at: Transform3D = q[1]
		if q[2] != stone: out.append(q); continue
		if m is CylinderMesh and m.bottom_radius > H:   # 屋根と基壇
			var R: float = m.bottom_radius; var h: float = m.height / 2; var roof := at.origin.y > 20; var e := R - 1.6
			out.append([drum([[.01, -h, 0], [H + 5, -h, 0], [R - .5, -h, .5], [R, -h + .4, 1], [R, h - .5, 1], [R - .12, h - .06, 1.2], [e, h, .25], [H + 4, h, 0], [.01, h, 0]] if roof else [[R, -h, .2], [R, h - 1.1, .5], [R, h - .3, 1], [R - .12, h, 1.1], [e, h, .1], [H + 3.4, h, 0], [.01, h, 0]], 132, 1.5 if roof else .7, at.origin + Vector3(p.ruins.size() * 30, 0, 0)), at, old])
		elif m is CylinderMesh:
			var b: float = m.bottom_radius; var t: float = m.top_radius; var h: float = m.height / 2; var lying := absf(at.basis.y.y) < .5; var whole := h > 11   # 立ったままの柱か、折れたり倒れたりした柱か
			if lying: at.origin.y = land.call(at.origin.x, at.origin.z) + b * .55   # 転がった胴は、地面に半ば沈む
			else: shafts.append([at.origin, b, t, h])
			var key := [b, h, r.randi() % 4] if whole else [r.randi()]
			if not kept.has(key):
				var rings := [[b if not lying else .01, -h, 0, 0]]; if lying: rings.append([b * .96, -h, 1, 0])
				for i in range(1, maxi(int(h), 4)): var k := i / float(maxi(int(h), 4)); rings.append([lerpf(b, t, k), lerpf(-h, h, k), .22 if i % 3 else .75, k * k * .25])
				rings.append_array([[t, h - .15, 1, 1.0], [t * .85, h, 1, 1.0], [t * .4, h, 1, .7], [.01, h, 0, .8]]); kept[key] = drum(rings, 14, .55, Vector3(r.randf() * 99, 0, 0), 0.0 if whole or lying else 1.5)
			out.append([kept[key], at, old])
		elif m.size.z > 50: _pave(out, r, m.size, at.origin, land, old)
		elif m.size.y > Planet.HALL_H: out.append([m if m.size.y < 40 else block(m.size, 1.0, .5, at.origin), at, old])   # 石室の壁はそのまま。尖塔の角は丸くなる
		elif at.origin.z < 0 and at.origin.y < 12 and m.size.x < 6 and m.size.z == 5: out.append([m, at, stone])   # 奥の石柱は石室の中
		else: out.append([block(m.size, .85, .55, at.origin), at, old])
	_overgrow(p, ruin, r, land, shafts)
	return Shape.merge(out)

# 参道: 一枚の板をやめ、敷石を一枚ずつ地面に沿って置く。沈み、傾き、欠けて、抜けた所からは土がのぞく。人は地面の高さを歩くので、上の面は地面とほぼ同じ高さにそろえる (高いと足が石にめり込む)
static func _pave(out: Array, r: RandomNumberGenerator, size: Vector3, mid: Vector3, land: Callable, old: Material) -> void:
	var kinds := range(5).map(func(i): return block(Vector3(2.36, .6, 1.86), .6, .16, Vector3(i * 17, 0, 0)))
	for j in int(size.z / 1.95):
		for i in range(-1, 6):
			var x := (i - 2.5 + .5 * (j % 2)) * 2.48; var z := mid.z - size.z / 2 + (j + .5) * 1.95; var edge := absf(x) > 5.8
			if absf(x) > 7.3 or r.randf() < (.4 if edge else .09): continue
			x += r.randfn() * .07; z += r.randfn() * .06; var y: float = land.call(x, z); var sx: float = (land.call(x + 1, z) - land.call(x - 1, z)) / 2; var sz: float = (land.call(x, z + 1) - land.call(x, z - 1)) / 2
			var n := (Vector3(-sx, 1, -sz) + Vector3(r.randfn(), 0, r.randfn()) * (.02 if edge else .01)).normalized(); var a := Vector3.RIGHT.slide(n).normalized()
			out.append([kinds[r.randi() % 5], Transform3D(Basis(a, n, a.cross(n)) * Basis(Vector3.UP, r.randfn() * .025 + PI * (r.randi() % 2)), Vector3(x, y - .27 - absf(r.randfn()) * .01, z)), old])

static func _overgrow(p: Planet, ruin: Node3D, r: RandomNumberGenerator, land: Callable, shafts: Array) -> void:
	var H := Planet.HALL; var tufts := []; var ferns := []
	var put := func(list: Array, at: Vector3, s: float) -> void: list.append(Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled_local(Vector3(s, s * r.randf_range(.8, 1.2), s)), at))
	var around := func(a: float, d: float, y := NAN) -> Vector3: var x := sin(a) * d; var z := cos(a) * d; return Vector3(x, land.call(x, z) if is_nan(y) else y, z)
	for i in 120:   # 基壇の根もと。土がたまる所ほどよく茂る
		var a := r.randf() * TAU
		if absf(wrapf(a, -PI, PI)) < .18 or _n.get_noise_2d(a * 300, 7) < -.12: continue
		put.call(tufts, around.call(a, H + 15.9 + r.randf() * .9), r.randf_range(.7, 1.35))
		if i % 2: put.call(ferns, around.call(a + .02, H + 16.2 + r.randf() * 1.2), r.randf_range(.6, 1.3))
	for i in 150:   # 段の隅と、敷石の目地
		var k := i % 3; var a := r.randf() * TAU
		if _n.get_noise_2d(a * 260, k * 50) > -.05: put.call(tufts, around.call(a, [H + 8.6 + r.randf() * 1.8, H + 10.75 + r.randf() * .4, H + 13.35 + r.randf() * .4][k], [1.45, 1.0, .5][k] - .02), r.randf_range(.35, .8))
	for i in 90: var x := (r.randi_range(-3, 3) + .5) * 2.48; var z := H + 15.5 + r.randf() * 60; put.call(tufts, Vector3(x, land.call(x, z) - .02, z), r.randf_range(.4, .9))
	for i in 70: var a := r.randf() * TAU; if _n.get_noise_2d(a * 200, 90) > -.1: put.call(tufts, around.call(a, H + r.randf_range(7, 10.6), Planet.HALL_H + 2.95), r.randf_range(.7, 1.5))   # 軒の上
	var wood := Color(.1, .24, .08); Flora.plant(ruin, p.body.leaf, {"fern": ferns})
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.mesh = p.grass_mesh; mm.instance_count = tufts.size()
	for i in tufts.size(): mm.set_instance_transform(i, tufts[i]); mm.set_instance_color(i, Color(r.randf_range(.55, 1), 1, 1))
	var g := MultiMeshInstance3D.new(); g.multimesh = mm; g.visibility_range_end = 190; g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; ruin.add_child(g)
	# 蔦。柱を這い上がり、軒から垂れる
	var cards := []; var leafy := func(at: Vector3, out: Vector3, s: float, deep: float) -> void:
		var side := out.cross(Vector3.UP).normalized().rotated(out, r.randfn() * .7); cards.append([at + out * r.randf_range(.04, .16), side * s, side.cross(out).normalized() * -s, (out + Vector3(0, .35, 0) + Vector3(r.randfn(), r.randfn(), r.randfn()) * .2).normalized(), Color(1, deep, 1)])
	for q in shafts:
		if r.randf() > .4: continue
		var top: float = q[0].y + q[3] - .3; var face := r.randf() * TAU
		for j in r.randi_range(3, 7):
			var a := face + r.randfn() * .7; var y := -.6 if Vector2(q[0].x, q[0].z).length() > H + 12 else 1.5; if y < 0: y = land.call(q[0].x, q[0].z)
			var end := lerpf(y, top, r.randf_range(.25, 1.0))
			while y < end:
				var w: float = lerpf(q[1], q[2], clampf((y - q[0].y + q[3]) / (q[3] * 2), 0, 1)); var d := Vector3(cos(a), 0, sin(a)); leafy.call(Vector3(q[0].x, y, q[0].z) + d * w, d, r.randf_range(.3, .5), r.randf_range(.45, 1)); y += r.randf_range(.22, .42); a += r.randfn() * .16
	for i in 20:
		var c := r.randf() * TAU
		for j in r.randi_range(9, 22):   # 房の中ほどが長い
			var off := r.randfn() * .032; var a := c + off; var y := Planet.HALL_H + 3.1; var d := Vector3(sin(a), 0, cos(a)); var end := y - r.randf_range(.5, 1.5) - r.randf() * 7.5 * exp(-pow(off / .025, 2))
			while y > end: leafy.call(d * (H + 11.45 + r.randf_range(-.25, .15)) + Vector3(0, y, 0), d, r.randf_range(.32, .6), r.randf_range(.5, 1)); y -= r.randf_range(.3, .45); a += r.randfn() * .003
	var ma := Flora.woodland(wood); ma.set_shader_parameter("wind", .12); var ivy := MeshInstance3D.new(); ivy.mesh = Flora._cards(cards, ma)[0]; ivy.material_override = ma; ivy.visibility_range_end = 700; ruin.add_child(ivy)
	for q in [[r.randf_range(1.0, 2.2), H + 8.5, Planet.HALL_H + 2.9, .62, 1], [r.randf_range(-2.4, -1.0), H + 9.6, Planet.HALL_H + 2.9, .42, 3], [r.randf_range(.5, 1.1), H + 12.0, .9, .55, 2], [r.randf_range(3.4, 4.2), H + 14.6, .4, .8, 3]]:   # 種が落ちて根づいた木。軒の上と、段のすき間に
		for far in 2:
			var n := MeshInstance3D.new(); n.mesh = p.tree_forms[far][q[4]]; n.transform = Transform3D(Basis(Vector3.UP, q[0] * 9).scaled(Vector3.ONE * q[3]), around.call(q[0], q[1], q[2])); ruin.add_child(n)
			if far: n.visibility_range_begin = Planet.NEAR
			else: n.visibility_range_end = Planet.NEAR
