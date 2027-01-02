class_name Flora
# 木・草・岩の形。葉は葉柄ごとの小さな板を球状の法線で照らす。
static func _cards(list: Array, ma: Material) -> Array:
	# list: [中心, 右ベクトル, 上ベクトル, 法線, 色 (なくてもよい)]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in list.size():   # UV の整数部は、葉むらの絵の四通りのどれか (leaf.gdshader)
		var c: Array = list[k]
		if c.size() > 4: st.set_color(c[4])
		for q in [[-1, -1], [1, 1], [1, -1], [-1, -1], [-1, 1], [1, 1]]:
			st.set_normal(c[3]); st.set_uv(Vector2(q[0] * .498 + .5 + k % 2, q[1] * .498 + .5 + k / 2 % 2))
			st.add_vertex(c[0] + c[1] * q[0] + c[2] * q[1])
	return [st.commit(), Transform3D(), ma]

# 同じ頂点を一つにまとめる。板は6点が4点、管はおよそ6点が1点になり、見た目は変わらない
static func tight(m: Mesh) -> ArrayMesh:
	var out := ArrayMesh.new()
	for i in m.get_surface_count(): var st := SurfaceTool.new(); st.create_from(m, i); st.index(); st.optimize_indices_for_cache(); st.set_material(m.surface_get_material(i)); st.commit(out)
	return out

# 遠くでは far の面で描く形。頂点は一つの入れ物に続けて入れ、面の表だけを替えるので、描く回数も材質も増えない。
# slip: 二つの形のずれ (m)。画面で 1 画素より小さくなる遠さで替わる (PC でおよそ 35m 先、スマホでは 20m 先)
static func with_far(near: ArrayMesh, far: ArrayMesh, slip := .05) -> ArrayMesh:
	var a := near.surface_get_arrays(0); var b := far.surface_get_arrays(0); var n: int = a[Mesh.ARRAY_VERTEX].size()
	for i in Mesh.ARRAY_INDEX: if a[i] != null: a[i].append_array(b[i])
	var out := ArrayMesh.new(); out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {slip: PackedInt32Array(Array(b[Mesh.ARRAY_INDEX]).map(func(q: int) -> int: return q + n))})
	out.surface_set_material(0, near.surface_get_material(0)); return out

static func leaf(c: Color, mode := 0) -> ShaderMaterial:
	return Shape.shader("leaf", {"col": c, "mode": mode, "twig": load("res://world/leaf.png")})

static func broad(c: Color, sd: int, far := false) -> Array:
	var r := RandomNumberGenerator.new()
	r.seed = sd
	var bark := Themes.mat(Color(.36, .3, .25), 0, 0, .9, 6)
	var parts := []; var cards := []
	var p := Vector3(0, -.6, 0); var w := .3
	for i in 4:  # 少しずつ曲がる幹
		var q := p + Vector3(r.randfn() * .16, 1.25, r.randfn() * .16)
		parts.append(Shape.bone(p, q, w, w * .84, bark)); p = q; w *= .84
	for i in 5: parts.append(Shape.bone(Vector3(0, .25, 0), Vector3(cos(i * 1.26) * .7, -.35, sin(i * 1.26) * .7), .16, .04, bark))
	var mid := p + Vector3(0, 1.1, 0)
	for i in 9:
		var a := i * 2.4 + r.randf() * .5
		var tip := p + Vector3(cos(a) * r.randf_range(1.2, 2.5), r.randf_range(.2, 2.6), sin(a) * r.randf_range(1.2, 2.5))
		var from := p - Vector3(0, r.randf_range(0, 1.3), 0)
		var bend := from.lerp(tip, .5) + Vector3(0, .35, 0)
		if not far: parts.append_array([Shape.bone(from, bend, .13, .08, bark), Shape.bone(bend, tip, .08, .025, bark)])
		for j in 8 if far else 34:
			var o := Vector3(r.randfn(), r.randfn() * .75, r.randfn()) * .62
			var ce := tip + o
			var x := Vector3(r.randfn(), r.randfn(), r.randfn()).normalized()
			var y := x.cross(Vector3(r.randfn(), r.randfn(), r.randfn())).normalized()
			var s := r.randf_range(.5, .74) * (2.0 if far else 1.0)
			cards.append([ce, x * s, y * s, ((ce - mid).normalized() + Vector3(0, .35, 0)).normalized()])
	parts.append(_cards(cards, leaf(c)))
	return parts

static func conifer(c: Color, sd: int, far := false) -> Array:
	var r := RandomNumberGenerator.new()
	r.seed = sd
	var parts := [Shape.bone(Vector3(0, -.6, 0), Vector3(0, 9.6, 0), .3, .03, Themes.mat(Color(.26, .18, .13), 0, 0, .9, 6))]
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
	var skin := leaf(c, 2); return with_far(_grass(skin, false), _grass(skin, true))
static func _grass(skin: Material, far: bool) -> ArrayMesh:   # far: 葉の途中の曲がりを省いて、一枚を三角一つで
	var r := RandomNumberGenerator.new()
	r.seed = 5
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 36:
		var a := r.randf() * TAU
		var o := Vector3(r.randfn(), 0, r.randfn()) * .3
		var h := r.randf_range(.25, .72); var w := Vector3(cos(a), 0, sin(a)) * r.randf_range(.007, .014)
		var lean := Vector3(-sin(a), 0, cos(a)) * r.randf_range(.05, .3)
		var m := o + Vector3(0, h * .55, 0) + lean * .35; var t := o + Vector3(0, h, 0) + lean
		st.set_normal((Vector3.UP + lean * .8).normalized())
		for v in [o - w * 1.4, t, o + w * 1.4] if far else [o - w, m - w * .8, o + w, o + w, m - w * .8, m + w * .8, m - w * .8, t, m + w * .8]: st.add_vertex(v)
	st.set_material(skin)
	return tight(st.commit())

static func flower(c: Color) -> ArrayMesh:
	var pe := Themes.mat(c, 0, 0, .6, 9); var ye := Themes.mat(Color(1, .8, .2), 0, 0, .6, 9); var gr := Themes.mat(Color(.2, .38, .1), 0, 0, .8, 9)
	for ma in [pe, ye, gr]: ma.set_shader_parameter("sway", .45)   # 風に揺れる
	return with_far(_flower([pe, ye, gr], false), _flower([pe, ye, gr], true))
static func _flower(skins: Array, far: bool) -> ArrayMesh:   # far: 花びらを三角の薄い粒で。角ばって減る面の広さは、少し大きくして補う
	var pe: ShaderMaterial = skins[0]; var ye: ShaderMaterial = skins[1]; var gr: ShaderMaterial = skins[2]
	var o := []; var fine := 3 if far else 8; var big := 1.5 if far else 1.0   # 花びらは数 cm。細かく割っても見分けがつかず、花の多い岸では草木でいちばん重くなる
	for f in 3:
		var b := Vector3(cos(f * 2.1) * .22, 0, sin(f * 2.1) * .22); var h := .38 + f * .09
		o.append_array([Shape.bone(b, b + Vector3(.02, h, .02), .009, .006, gr, 3 if far else 9), Shape.blob(.022 * big, .014, .022 * big, b.x + .02, h + .008, b.z + .02, ye, fine)])
		for i in 6: o.append(Shape.blob(.034 * big, .006, .034 * big, b.x + .02 + cos(i * TAU / 6) * .045, h, b.z + .02 + sin(i * TAU / 6) * .045, pe, fine))
	var three := Shape.merge(o); var st := SurfaceTool.new(); pe.set_shader_parameter("vivid", true)   # 花びら・芯・茎を一枚にまとめ、色は頂点に持たせる。花は数が多いので、描く回数が三分の一で済む
	for k in three.get_surface_count():
		var a := three.surface_get_arrays(k); var dye := PackedColorArray(); dye.resize(a[Mesh.ARRAY_VERTEX].size()); dye.fill(three.surface_get_material(k).get_shader_parameter("base")); a[Mesh.ARRAY_COLOR] = dye
		var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); st.append_from(m, 0, Transform3D())
	st.set_material(pe); return st.commit()

# far は遠景用の粗い版
static func rock(c: Color, sd: int, far := false, moss := true) -> ArrayMesh:
	var n := FastNoiseLite.new()
	n.seed = sd; n.frequency = .55; n.fractal_octaves = 3
	var out := []
	for k in 3:
		var s := Shape.ball(1, 2, 8 if far else 20)
		var arr := s.get_mesh_arrays()
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		for i in v.size():
			var q := v[i]
			var o := Vector3.ONE * k * 9
			var d := 1.0 + n.get_noise_3dv(q * 1.1 + o) * .55 - absf(n.get_noise_3dv(q * 2.6 - o)) * .35   # うねりに、割れ目の稜を重ねる
			q = q * d
			v[i] = Vector3(q.x * 1.25, q.y * .72, q.z)
		arr[Mesh.ARRAY_VERTEX] = v
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		var st := SurfaceTool.new()
		st.create_from(m, 0); st.generate_normals()
		out.append([st.commit(), Transform3D(Basis(Vector3.UP, k * 2.0).scaled(Vector3.ONE * [1.15, .55, .32][k]), [Vector3(0, .3, 0), Vector3(1.4, .1, .5), Vector3(-1.1, .05, .9)][k]), null])
	var ma := Themes.mat(c, 0, 0, .95, 7); ma.set_shader_parameter("moss", 1.0 if moss else 0.0)   # 苔は地球の岩にだけ
	for p in out: p[2] = ma
	return Shape.merge(out)

# 天体に生える木。far は遠景用で、板の多い種だけにある
static func tree(b: Body, far := false) -> ArrayMesh:
	if far and not b.tree in [0, 2]: return null
	var skin := func(c: Color, k: int) -> Material: return Themes.mat(c, 0, 0, .8, k)
	var leaf: Material = skin.call(b.leaf, 5); var leaf2: Material = skin.call(b.leaf.lightened(.12), 5)
	var bark: Material = skin.call(Color(.27, .19, .13), 6)
	match b.tree:
		0: return Shape.merge(conifer(b.leaf, b.seed, far))
		1:
			var gill := []
			for i in 28: gill.append([BoxMesh.new(), Transform3D(Basis(Vector3.UP, i * TAU / 28) * Basis.from_scale(Vector3(3, .32, .03)), Vector3(cos(i * TAU / 28) * 1.6, 7.02, -sin(i * TAU / 28) * 1.6)), skin.call(Color(.85, .78, .68), 9)])
			for i in gill: i[2] = gill[0][2]
			var spot: Material = skin.call(b.leaf.lightened(.5), 9)
			for i in 14: gill.append(Shape.blob(.3 + .15 * (i % 3), .1, .3 + .15 * (i % 3), cos(i * 2.4) * (.6 + i * .17), 8.42 - pow(.6 + i * .17, 2) * .085, sin(i * 2.4) * (.6 + i * .17), spot))
			return Shape.merge([Shape.bone(Vector3(0, -.6, 0), Vector3(.15, 3.5, 0), .55, .36, skin.call(Color(.8, .75, .7), 6)), Shape.bone(Vector3(.15, 3.4, 0), Vector3(0, 7.3, 0), .37, .3, skin.call(Color(.8, .75, .7), 6)), [Shape.cyl(.4, .9, .3, 20), Shape.at(4.9), leaf2], Shape.blob(3.4, 1.35, 3.4, 0, 7.1, 0, leaf), Shape.blob(1.4, .6, 1.4, 1.2, 4.2, 0, leaf2), Shape.bone(Vector3(.2, 2.9, 0), Vector3(1.2, 4.2, 0), .14, .1, bark)] + gill)
		2: return Shape.merge(broad(b.leaf, b.seed, far))
		3:
			var ribs := []
			var th: Material = skin.call(Color(.85, .8, .6), 9)
			for c in [[0.0, .3, 4.0, .38], [.95, 1.9, 3.6, .24], [-.85, 1.6, 2.9, .22]]:
				ribs.append(Shape.blob(c[3], c[3], c[3], c[0], c[2], 0, leaf))
				ribs.append(Shape.bone(Vector3(c[0], c[1] - .6, 0), Vector3(c[0], c[2], 0), c[3], c[3], leaf))
				if c[0] != 0: ribs.append(Shape.bone(Vector3(0, c[1] - .2, 0), Vector3(c[0], c[1], 0), .2, .22, leaf2))
				for i in 10:
					var q: Vector3 = Vector3(cos(i * TAU / 10), 0, sin(i * TAU / 10)) * c[3]
					ribs.append(Shape.bone(Vector3(c[0], c[1] - .3, 0) + q, Vector3(c[0], c[2], 0) + q, .05, .04, leaf2))
					for j in 6: ribs.append(Shape.bone(Vector3(c[0], lerpf(c[1], c[2], j / 6.0), 0) + q, Vector3(c[0], lerpf(c[1], c[2], j / 6.0) + .05, 0) + q * 1.4, .008, .001, th))
			return Shape.merge(ribs)
	return null

# --- 地球の森 ---
# 木の齢は大きさで決まる (置き場所と大きさは planet.gd のまま)。若木はひょろりと真っすぐ、盛りの木は三通りの枝ぶり、老木は根が張り、幹がねじれ、枯れ枝が残って苔むす。
# w 幹の太さ / h 幹の高さ / bend 曲がり / lean 傾き / limbs 枝の数 / low 枝の付きはじめ / out 枝張り / rise 枝の上向き / puff 葉むらの広がり / leaf 小枝の大きさ / n 葉むら一つの小枝の数 / flute 根の張り / dead 枯れ枝 / moss 苔
const FORMS := [
	{"w": .1, "h": 6.6, "bend": .1, "lean": 0.0, "limbs": 10, "low": .28, "out": 1.25, "rise": .7, "puff": .34, "leaf": .72, "n": 5, "flute": 0.0, "dead": 0, "moss": .15},
	{"w": .27, "h": 4.2, "bend": .13, "lean": .1, "limbs": 8, "low": .55, "out": 2.5, "rise": .75, "puff": .52, "leaf": .6, "n": 11, "flute": .16, "dead": 1, "moss": .55},
	{"w": .24, "h": 6.6, "bend": .12, "lean": .05, "limbs": 11, "low": .4, "out": 1.9, "rise": .55, "puff": .5, "leaf": .6, "n": 9, "flute": .14, "dead": 1, "moss": .5},
	{"w": .28, "h": 3.9, "bend": .3, "lean": .5, "limbs": 7, "low": .5, "out": 2.9, "rise": .5, "puff": .55, "leaf": .6, "n": 12, "flute": .2, "dead": 2, "moss": .7},
	{"w": .56, "h": 3.5, "bend": .26, "lean": .2, "limbs": 8, "low": .5, "out": 3.6, "rise": .62, "puff": .6, "leaf": .44, "n": 17, "flute": .5, "dead": 4, "moss": .85}]
static func form_of(at: Transform3D) -> int:
	var s := pow(absf(at.basis.determinant()), 1 / 3.0)
	return 0 if s < .5 else 4 if s > 1.4 else 1 + posmod(absi(hash(at.origin.snapped(Vector3.ONE * .01))), 3)

static func bark(moss: float) -> ShaderMaterial:
	var m := Themes.mat(Color(.36, .3, .25), 0, 0, .9, 6); m.set_shader_parameter("lush", moss); m.set_shader_parameter("ground", load("res://world/bark.png")); return m

static func woodland(c: Color) -> ShaderMaterial:
	var m := leaf(c, 4); m.set_shader_parameter("clump", load("res://world/clump.png")); return m

# 点の列に沿って伸びる一本の管。継ぎ目がなく、根もとは flute の分だけひだになって張り出す。木肌の筋が太さによらず軸に沿うよう、中心からの向き・表面に沿って測った付け根からの長さ (UV2) と太さの半分 (色の r)、木肌の絵が周に何回並ぶか (色の a。1/16 ずつ) も持たせる。jag は折れ口のぎざぎざ (終わりの三つの輪)。step は輪の傾きを決める点の幅。細かく分けた曲線では広く取り、急な曲がりで輪どうしが重ならないようにする
static func tube(st: SurfaceTool, pts: Array, rad: Array, seg: int, flute := 0.0, jag := 0.0, step := 1) -> void:
	var rings := []; var x := Vector3(.93, .2, .3); var n := pts.size(); var along := []; var tiles := clampf(roundf(TAU * (rad[0] + rad[-1]) / 2 * 1.25), 1, 16) / 16
	for i in n:
		var y: Vector3 = (pts[mini(i + step, n - 1)] - pts[maxi(i - step, 0)]).normalized() if i < n - 1 or jag == 0 else (pts[1] - pts[0]).normalized()
		x = (x - y * x.dot(y)).normalized(); var z := y.cross(x); var ring := []
		for k in seg:
			var a := k * TAU / seg; var d := x * cos(a) + z * sin(a)
			ring.append(pts[i] + d * rad[i] * (1 + flute * pow(1 - i / float(n), 3) * (cos(a * 5 + 1) + .5 * cos(a * 3))) + y * (jag * (sin(k * 2.7) * .5 + sin(k * 4.9) * .5) if i >= n - 3 and i < n - 1 else 0.0))
		rings.append(ring); along.append(range(seg).map(func(k): return along[i - 1][k] + ring[k].distance_to(rings[i - 1][k]) if i > 0 else 0.0))
	for i in n - 1:
		for k in seg:
			for v in [[i, k], [i + 1, k], [i, k + 1], [i, k + 1], [i + 1, k], [i + 1, k + 1]]:
				var at: Vector3 = rings[v[0]][v[1] % seg]; st.set_color(Color(at.distance_to(pts[v[0]]) / 2, .8, 0, tiles)); st.set_uv2(Vector2(v[1] * TAU / seg, along[v[0]][v[1] % seg])); st.add_vertex(at)

# 点の列の間を四つに分け、点のそばを通るなめらかな曲線 (三次の B スプライン) にする。点をちょうど通る曲線だと、点のところで急に曲がり、太い幹の輪郭に角が残る。[点, 太さの半分]
static func smooth(pts: Array, rad: Array) -> Array:
	var way := []; var thick := []; var n := pts.size() - 1
	for i in n * 4 + 1:
		var k := mini(i / 4, n - 1); var t := i / 4.0 - k; var at := Vector3.ZERO; var wide := 0.0; var w := [pow(1 - t, 3), 3 * t * t * t - 6 * t * t + 4, -3 * t * t * t + 3 * t * t + 3 * t + 1, t * t * t]
		for j in 4: var q := clampi(k - 1 + j, 0, n); at += pts[q] * w[j] / 6; wide += rad[q] * w[j] / 6
		way.append(at); thick.append(wide)
	return [way, thick]

# 近景 (幹は木肌、葉は小枝の絵) と、遠景 (葉むらの絵の大きな板。幹も同じ材質で一枚にまとめる) を、同じ骨組みから作る。small は若木の茂み用に、近くの絵のまま一枚にまとめる
static func grown(c: Color, sd: int, o: Dictionary, far := false, small := false) -> ArrayMesh:
	var r := RandomNumberGenerator.new(); r.seed = sd
	var wood := SurfaceTool.new(); wood.begin(Mesh.PRIMITIVE_TRIANGLES); wood.set_uv(Vector2.ZERO)
	var one := far or small; var seg := 5 if one else (13 if o.flute > .3 else 9 if o.w > .15 else 6)
	var pts := [Vector3(0, -.6, 0), Vector3(0, .1, 0)]; var rad := [o.w * 1.75, o.w * 1.35]; var tilt: Vector3 = Vector3(cos(sd), 0, sin(sd)) * o.lean / 6.0 * o.h * .5
	for i in 6: pts.append(pts[-1] + Vector3(r.randfn() * o.bend, o.h / 6, r.randfn() * o.bend) + tilt * (1.6 - i * .25)); rad.append(o.w * lerpf(1, .42 if o.low > .45 else .2, i / 5.0))
	if one: tube(wood, pts, rad, seg, o.flute)
	else:   # 間近の幹は、節の間を曲線でつないで折れて見えないようにする
		var way := smooth(pts, rad); tube(wood, way[0], way[1], seg, o.flute, 0.0, 4)
	var tips := []; var up := func(t: float) -> Vector3: var q := t * 5 + 2; return pts[int(q)].lerp(pts[mini(int(q) + 1, 7)], fmod(q, 1))
	tips.append(pts[-1] + Vector3(0, .3, 0))
	for i in o.limbs + o.dead:
		var dead: bool = i >= o.limbs; var t: float = lerpf(o.low, 1, (i + r.randf() * .7) / o.limbs) if not dead else r.randf_range(o.low * .5, .8)
		t = minf(t, 1); var from: Vector3 = up.call(t); var a: float = i * 2.4 + r.randf() * .7
		var L: float = o.out * r.randf_range(.72, 1.15) * (lerpf(1.1, .45, (t - o.low) / (1.01 - o.low)) if o.low < .45 else 1.0) * (.55 if dead else 1.0)
		var d := Vector3(cos(a), 0, sin(a)); var lift: float = o.rise * L * r.randf_range(.6, 1.25); var w0: float = o.w * lerpf(.55, .3, t)
		var side := Vector3(-d.z, 0, d.x) * r.randfn() * .14 * L
		var p := [from, from + d * L * .32 + Vector3(0, lift * .2, 0) + side, from + d * L * .68 + Vector3(0, lift * .62, 0) - side * .6, from + d * L + Vector3(0, lift, 0)]
		if dead and far: continue
		tube(wood, p, [w0, w0 * .72, w0 * .45, w0 * .16], 4 if one else 6 if o.w > .15 else 5)
		if dead: tube(wood, [p[2], p[2] + side * 1.5 + Vector3(0, .25 * L, 0) + d * .15 * L, p[2] + side * 2.6 + Vector3(0, .3 * L, 0) + d * .4 * L], [w0 * .4, w0 * .25, w0 * .06], 4); continue
		tips.append(p[3])
		for j in 2 if not small else 1:   # 枝の途中から分かれる小枝
			var e: Vector3 = p[1 + j] + (d.rotated(Vector3.UP, (j * 2 - 1) * r.randf_range(.6, 1.1)) * .5 + Vector3(0, r.randf_range(.1, .55), 0)) * L * .75
			if not far: tube(wood, [p[1 + j], p[1 + j].lerp(e, .5) + Vector3(0, .08 * L, 0), e], [w0 * .4, w0 * .25, w0 * .07], 4)
			tips.append(e)
	var mid := Vector3.ZERO; var ext := .1
	for q in tips: mid += q / tips.size()
	for q in tips: ext = maxf(ext, (q - mid).length())
	mid.y -= ext * .15; ext += o.puff
	var cards := []
	for q in tips:
		if far: r.seed = hash(q)
		for j in (2 if o.n > 6 else 1) if far else o.n + (1 if o.n > 6 else 0):
			var big: bool = far or (j == o.n)   # 葉むらの奥には、込み合った葉の塊を一枚だけ置いて厚みを出す
			var ce: Vector3 = q + Vector3(r.randfn(), r.randfn() * .7, r.randfn()).limit_length(1.5) * o.puff * (.45 if big else 1.0)
			var x := Vector3(r.randfn(), r.randfn() * .6, r.randfn()).normalized(); var y := x.cross(Vector3(r.randfn(), r.randfn(), r.randfn())).normalized()
			if y.y < 0: y = -y   # 絵の上側が明るい
			var s: float = (o.puff * 1.9 + .25 if far else o.puff * 1.25) if big else o.leaf * r.randf_range(.75, 1.15)
			var out := (ce - mid) / ext; cards.append([ce, x * s, y * s, (out.normalized() + Vector3(0, .35, 0)).normalized(), Color(1, clampf(out.length() * .75 + out.y * .35 + .12, .12, 1) * (.7 if big and not far else 1.0), .5 if big else 1.0)])
	wood.generate_normals()
	var leaves := woodland(c); var lv := _cards(cards, leaves)
	if far: leaves.set_shader_parameter("wind", 0.0)   # 遠くの揺れは見えない。その計算を頂点ごとに省く
	if one:
		var all := SurfaceTool.new(); all.append_from(wood.commit(), 0, Transform3D()); all.append_from(lv[0], 0, Transform3D()); all.set_material(leaves); return tight(all.commit())
	return tight(Shape.merge([[wood.commit(), Transform3D(), bark(o.moss)], lv]))

static func woods(b: Body, far: bool) -> Array: return range(FORMS.size()).map(func(i): return grown(b.leaf, b.seed + i, FORMS[i], far))

# 弓なりに広がる羊歯の株。裂けた葉の形は leaf.gdshader が抜く
static func fern(c: Color) -> ArrayMesh:
	var r := RandomNumberGenerator.new(); r.seed = 4; var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 11:
		var a := i * 2.4 + r.randf() * .5; var d := Vector3(cos(a), 0, sin(a)); var z := Vector3(-d.z, 0, d.x); var L := r.randf_range(.6, 1.0); var hi := r.randf_range(.5, .85); var w := L * .19; st.set_color(Color(1, r.randf(), 1)); var at := func(t: float) -> Vector3: return d * L * t + Vector3(0, L * hi * (2.3 * t - 1.6 * t * t) - .03, 0)
		for k in 4:
			var p: Vector3 = at.call(k / 4.0); var q: Vector3 = at.call((k + 1) / 4.0); var nor := (q - p).cross(z).normalized(); st.set_normal((nor * signf(nor.y) + Vector3.UP * .4).normalized())
			for v in [[p, -1], [q, -1], [p, 1], [p, 1], [q, -1], [q, 1]]: st.set_uv(Vector2((k if v[0] == p else k + 1) / 4.0 * .996 + .002, v[1] * .498 + .5)); st.add_vertex(v[0] + z * w * v[1])
	st.set_material(leaf(c.lerp(Color(.2, .25, .1), .6), 5)); return tight(st.commit())

# 倒れた幹と、折れて残った幹。どちらも苔に覆われる。根こそぎ倒れた方は、土の付いた根が立ち上がる
static func fallen(kind: int, moss := .8) -> ArrayMesh:
	var r := RandomNumberGenerator.new(); r.seed = 21 + kind; var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	if kind == 0:
		var pts := []; var rad := []
		for i in 9: pts.append(Vector3(i * 1.05 - 4.2, .2 + sin(i * 1.1) * .05, sin(i * .7) * .22)); rad.append(lerpf(.44, .25, i / 8.0))
		pts.append_array([pts[-1] + Vector3(-.12, 0, 0), pts[-1] + Vector3(-.5, 0, 0)]); rad.append_array([.17, .02]); tube(st, pts, rad, 11, .12, .16)
		for i in 9:   # 土を抱いた根。太いまま折れて、短く途切れる
			var a := i * TAU / 9 + r.randf() * .4; var d := Vector3(0, sin(a), cos(a)); var L := r.randf_range(.45, .85); var bend := Vector3(-r.randf_range(.1, .35), r.randfn() * .12, r.randfn() * .12)
			tube(st, [Vector3(-3.9, .2, 0), Vector3(-4.2, .2, 0) + d * .3, Vector3(-4.25, .2, 0) + d * L + bend, Vector3(-4.2, .15, 0) + d * (L + .25) + bend * 2], [.3, .24, .12, .05], 6)
		tube(st, [Vector3(-4.55, .15, 0), Vector3(-4.4, .18, 0), Vector3(-4.15, .2, 0), Vector3(-3.85, .2, 0)], [.05, .5, .62, .4], 9, .25)   # 根に付いた土の塊
		for q in [[2.0, .9, .45], [3.6, 2.2, 1.3], [5.2, .5, .3], [6.4, 2.6, .9]]:
			var at: Vector3 = Vector3(q[0] - 3.4, .22, 0); var d := Vector3(.55, sin(q[1]), cos(q[1])).normalized(); var e: Vector3 = at + d * (q[2] + .25); tube(st, [at, at + d * .3, e, e, e - d * .05], [.16, .12, .08, .06, .01], 6, 0, .05)   # 折れ残った枝
	else:
		tube(st, [Vector3(0, -.5, 0), Vector3(0, .1, 0), Vector3(.02, .6, 0), Vector3(.05, 1.3, .03), Vector3(.1, 2.1, .06), Vector3(.1, 1.95, .06), Vector3(.1, 1.0, .06)], [.75, .56, .44, .4, .37, .24, .03], 12, .5, .42)
	st.generate_normals(); return tight(Shape.merge([[st.commit(), Transform3D(), bark(moss)]]))

# 下草・若木・低木・倒木。飾りだけで、当たりも壊れもせず、記録にも番号にも関わらない。木や岩の並びを決める乱数とは別の乱数を使う
const WILD := {"fern": 30, "shrub": 8, "sprout": 6, "log": 9, "snag": 5}
static func wild(p: Planet, k: Vector4i, a0: float, b0: float, step: float, trees: Array) -> Dictionary:
	var out := {}
	if not p.body.map: return out
	var r := RandomNumberGenerator.new(); r.seed = hash([p.body.seed, k, "wild"])
	for kind: String in (["fern", "shrub", "sprout"] if k.y == p.max_depth else ["log", "snag"]):
		var list := []; var husks := []   # 苔のある物 / 枯れて乾いた物
		for i in WILD[kind]:
			var d := Planet.face_dir(k.x, a0 + r.randf() * step, b0 + r.randf() * step); var yaw := r.randf() * TAU; var s := r.randf(); var luck := r.randf()
			var h := p.natural_height(d); var e := p.ecotope(d, h - Falls.raised(p, d)); var shade := p.n_det.get_noise_3dv(d * p.R * 4.1 + Vector3.ONE * 9)   # 下草は、所々に寄り集まる
			var keep := (1.0 if e == Planet.Eco.FOREST else .55 if e == Planet.Eco.EDGE else 0.0) * (clampf(.45 + shade * 2.6, .05, 1) if kind in ["fern", "shrub"] else .8)
			var dead := Planet.strewn(d) if kind in ["log", "snag"] else 0.0   # くぼ地の手前の道の脇には、倒れて枯れた大木
			var dry := dead > .1 and dead < .5; if dry: keep = 1.0; s = 1 + s * 1.2
			if luck > keep or h < p.sea + 3 or p.built(d) or Planet.trodden(d) > .5 or kind in ["log", "snag"] and Planet.lane(d) < 8: continue
			var nor := p.normal_at(d)
			if nor.dot(d) < .88: continue
			var up := d if kind in ["sprout", "snag"] else nor; var x := up.cross(Vector3(.31, .8, .52)).normalized()
			var z: float = {"fern": lerpf(.6, 1.35, s), "shrub": lerpf(.5, 1.2, s), "sprout": lerpf(.12, .3, s * s), "log": lerpf(.55, 1.25, s), "snag": lerpf(.5, 1.2, s)}[kind]
			(husks if dry else list).append(Transform3D((Basis(x, up, x.cross(up)) * Basis(Vector3.UP, yaw)).scaled_local(Vector3.ONE * z), d * (p.R + h - .04)))
		if not list.is_empty(): out[kind] = list
		if not husks.is_empty(): out["dry_" + kind] = husks
	for t: Transform3D in trees:   # 落ち葉と下草は、木の根もとに寄り集まる
		var at := t.origin.normalized(); var h := p.natural_height(at); var s := t.basis.y.length(); var e := p.ecotope(at, h - Falls.raised(p, at))
		if s < .5 or not e in [Planet.Eco.FOREST, Planet.Eco.EDGE]: continue
		for i in 1 + roundi(s * 2):
			var kind := "litter" if i == 0 else "shrub" if r.randf() < .2 and s < 1.4 else "fern"; var side := at.cross(Vector3(.31, .8, .52)).normalized().rotated(at, r.randf() * TAU)
			var d := at if i == 0 else (at * p.R + side * s * r.randf_range(.9, 2.2)).normalized(); var up := p.normal_at(d); var x := up.cross(side).normalized(); var z := s * .95 if i == 0 else r.randf_range(.55, 1.1)
			if up.dot(d) < .8: continue
			if not out.has(kind): out[kind] = []
			out[kind].append(Transform3D(Basis(x, up, x.cross(up)).scaled_local(Vector3.ONE * z), d * (p.R + p.natural_height(d) - .04)))
	_bare_roots(out, trees); return out

# 大きな老木のすぐそばは、羊歯と落ち葉だけ。ほかの木も、低木や若木が幹に重ならないように空ける (折れると、切り株から生えて見える)
static func _bare_roots(wilds: Dictionary, trees: Array) -> void:
	for kind in ["shrub", "sprout"]: if wilds.has(kind): wilds[kind] = wilds[kind].filter(func(x: Transform3D): return trees.all(func(t: Transform3D): return x.origin.distance_to(t.origin) > (2.6 if form_of(t) == 4 else .7) * t.basis.y.length()))

# 根もとに積もった落ち葉。幹に近いほど厚く、外へ行くほどまばらな、小さな板の重なり
static func litter() -> ArrayMesh:
	var r := RandomNumberGenerator.new(); r.seed = 8; var cards := []
	for i in 46:
		var a := i * 2.4; var d := .5 + 2.3 * pow(i / 46.0, .8); var n := Vector3(r.randfn() * .1, 1, r.randfn() * .1).normalized(); var x := n.cross(Vector3(cos(a * 3), 0, sin(a * 3))).normalized() * r.randf_range(.3, .46)
		cards.append([Vector3(cos(a) * d, lerpf(.2, .06, d / 2.8) + r.randf() * .03, sin(a) * d), x, x.cross(n), n, Color(1, r.randf(), r.randf())])
	var m: ArrayMesh = _cards(cards, null)[0]; m.surface_set_material(0, Shape.shader("leaf", {"mode": 6, "twig": load("res://world/ground.png")})); return tight(m)

# 遺構と自然遺産の中には植えない。節の場所を読むので、地形を計算する裏の糸ではなく、載せる時に確かめる
static func clear_of(p: Planet, wilds: Dictionary, mid: Vector3, size: float, k: Vector4i) -> Dictionary:
	if k.y == p.max_depth: _bare_roots(wilds, p.chunks.get(Vector4i(k.x, k.y - 2, k.z >> 2, k.w >> 2), {}).get("things", []).filter(func(q): return q.kind == Fragile.TREE).map(func(q): return q.xf))   # 木は二つ上の大きな区画に載る
	var keep_out := p.ruins.map(func(n): return [n.position, Planet.HALL + 20]) + p.wonders.map(func(n): return [n.position, n.get_meta("r")])
	keep_out = keep_out.filter(func(q): return mid.distance_to(q[0]) < size + q[1] + 15)
	if keep_out.is_empty(): return wilds
	var out := {}
	for kind in wilds: out[kind] = wilds[kind].filter(func(x): return keep_out.all(func(q): return x.origin.distance_to(q[0]) > q[1]) and not p.sunken(x.origin))
	return out

const REACH := {"litter": 45.0, "fern": 42.0, "shrub": 52.0, "sprout": 60.0, "log": 130.0, "snag": 130.0, "dry_log": 130.0, "dry_snag": 130.0}   # 描く距離
static var _wild := {}
static func plant(p: Planet, root: Node3D, c: Color, wilds: Dictionary) -> void:
	for kind in wilds:
		if wilds[kind].is_empty(): continue
		if not _wild.has(kind):
			match kind:
				"litter": _wild[kind] = litter()
				"fern": _wild[kind] = fern(c)
				"shrub": _wild[kind] = grown(c.lerp(Color(.16, .2, .1), .5).darkened(.1), 31, {"w": .05, "h": .6, "bend": .09, "lean": .2, "limbs": 8, "low": .02, "out": 1.0, "rise": .42, "puff": .24, "leaf": .27, "n": 3, "flute": 0.0, "dead": 0, "moss": 0.0}, false, true)
				"sprout": _wild[kind] = grown(c, 32, {"w": .1, "h": 6.2, "bend": .22, "lean": .15, "limbs": 11, "low": .22, "out": 2.3, "rise": .62, "puff": .5, "leaf": 1.15, "n": 1, "flute": 0.0, "dead": 0, "moss": 0.0}, false, true)
				_: _wild[kind] = fallen(0 if kind.ends_with("log") else 1, 0.0 if kind.begins_with("dry") else .8)
			_wild[kind].surface_get_material(0).set_shader_parameter("reach", REACH[kind])
		p.adopt(_wild[kind]); var plots := {}   # 広い区画に散る根もとのものは、近い所だけ描けるよう小分けにする
		for x: Transform3D in wilds[kind]: plots.get_or_add((x.origin / 32).floor() if wilds.has("litter") and REACH[kind] < 100 else Vector3.ZERO, []).append(x)
		for list: Array in plots.values():
			var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.use_custom_data = true; mm.mesh = _wild[kind]; mm.instance_count = list.size()
			for i in mm.instance_count: mm.set_instance_transform(i, list[i])
			var mid := mm.get_aabb().get_center()   # 描くかどうかを決める中心。ここから測って、小さな芽から育てる (emerge.gdshaderinc)
			for i in mm.instance_count: var to: Vector3 = mid - list[i].origin; mm.set_instance_custom_data(i, Color(to.x, to.y, to.z, fposmod(i * .618, 1))); mm.set_instance_color(i, Color.WHITE)   # Web版では、色を省くと黒が掛かる
			var n := MultiMeshInstance3D.new(); n.name = kind; n.multimesh = mm; n.visibility_range_end = REACH[kind]; root.add_child(n)
			if REACH[kind] < 100: n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

# 木は齢と枝ぶりごとに形が違うので、形ごとに分けて描く。場所も大きさも番号も、分けない時と同じ
static func plant_trees(p: Planet, root: Node3D, list: Array, k: Vector4i, things: Array, kind := "tree", forms := p.tree_forms) -> void:
	for v in forms[0].size():
		var own := range(list.size()).filter(func(i): return (form_of(list[i]) if kind == "tree" else Gem.form_of(list[i].origin, hash([k, i]))) == v); var slots := []
		if own.is_empty(): continue
		var box := Planet.same_box(own.map(func(i): return list[i]), forms[0][v], forms[1][v])
		for far in 2:
			var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = forms[far][v]; mm.instance_count = own.size(); mm.custom_aabb = box
			for j in own.size(): mm.set_instance_transform(j, list[own[j]])
			var n := MultiMeshInstance3D.new(); n.multimesh = mm; root.add_child(n); slots.append(mm)
			n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if not far: n.visibility_range_end = Planet.NEAR; continue
			n.visibility_range_begin = Planet.NEAR
			var dark := n.duplicate(); dark.visibility_range_begin = 0; dark.visibility_range_end = Planet.NEAR; dark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY; root.add_child(dark)   # 近くの木の影は、面の少ない遠景の形で落とす
		for j in own.size(): p._add_thing(things, kind, k, own[j], list[own[j]], slots, j)
