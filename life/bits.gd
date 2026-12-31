class_name Bits
# 土地の姿 (haunts.gd) の、体に付くもの。小さな形の雛形を、体の表面の決まった点 (creatures/perch.json) に並べて一枚の網にし、体と同じ骨で動かす。毎コマの仕事は増えない
# 雛形はどれも、付け根が原点、外へ向かって +Y。ぶら下がるものだけ -Y へ伸びる
const NAPE := .2   # 寝る物は、これより前 (頭の近く) には付けない。前へ傾いた所にも付けない。先が上がって、ツノに見える
static var _perch := {}; static var _shapes := {}; static var _made := {}

# 姿 form の付くものを体 f に付ける。bits の一行: [形, 数, 大きさ, 付く所 (up / low / any), 向き (out / hang / up / back / lay: 肌に沿って後ろへ寝る。頭の近くには付かない), 付け根の色, 先の色, {つや、金気、光、揺れ}]
static func dress(f: Monsters.Foe, form: String, bits: Array) -> void:
	var body: MeshInstance3D = f.find_children("*", "MeshInstance3D", true, false)[0]; var n := MeshInstance3D.new()
	n.name = "bits"; n.mesh = mesh(form, f.row[1], bits); n.skin = body.skin; body.get_parent().add_child(n); n.skeleton = body.skeleton; n.custom_aabb = body.get_aabb().grow(.4)

static func mesh(form: String, body: String, bits: Array) -> ArrayMesh:
	if _made.has(form): return _made[form]
	if _perch.is_empty(): _perch = JSON.parse_string(FileAccess.get_file_as_string("res://creatures/perch.json"))
	var out := ArrayMesh.new(); var rng := RandomNumberGenerator.new(); rng.seed = form.hash()
	for row: Array in bits:
		var shape: Array = _shape(row[0]); var sv: PackedVector3Array = shape[0]; var sn: PackedVector3Array = shape[1]; var many := sv.size()
		var v := PackedVector3Array(); var nn := PackedVector3Array(); var uv := PackedVector2Array(); var tan := PackedFloat32Array(); var col := PackedColorArray(); var bones := PackedInt32Array(); var weights := PackedFloat32Array(); var left: int = row[1]
		for q: Array in _perch[body]:
			if left <= 0: break
			var normal := Vector3(q[3], q[4], q[5]); if row[3] == "up" and normal.y < .35 or row[3] == "low" and normal.y > .15 or row[4] == "lay" and (q[2] < NAPE or normal.z < 0) or rng.randf() < .15: continue
			left -= 1; var y := normal.normalized()
			match row[4]:
				"hang": y = Vector3.UP
				"up": y = (normal * .5 + Vector3.UP).normalized()
				"back": y = (normal * .6 + Vector3.BACK).normalized()
			var x := Vector3.BACK.slide(y).normalized() if row[4] == "lay" else y.cross(normal if absf(y.dot(normal)) < .95 else Vector3.BACK).normalized(); if x.length() < .5: x = Vector3.RIGHT
			var b := Basis(x, y, x.cross(y)); if row[4] not in ["hang", "lay"]: b = b * Basis(Vector3.UP, rng.randf() * TAU)
			var size: float = row[2] * rng.randf_range(.65, 1.35); var one := PackedColorArray(); one.resize(many); one.fill(Color(maxf(q[7], 0), 1.0 if q[7] >= 0 else 0.0, rng.randf())); var on := PackedInt32Array(); on.resize(many * 4); var bone: int = q[6]
			if bone > 0: for i in many: on[i * 4] = bone
			v.append_array(Transform3D(b.scaled_local(Vector3.ONE * size), Vector3(q[0], q[1], q[2]) - normal * size * .06) * sv); nn.append_array(Transform3D(b, Vector3.ZERO) * sn); 
			for i in many: uv.append(Vector2(maxf(0, -sv[i].y) * size if row[4] == "hang" else 0.0, shape[2][i].y)); tan.append_array([0.0, -1.0, 0.0, 1.0])
			col.append_array(one); bones.append_array(on); weights.append_array(shape[3])
		var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_NORMAL] = nn; a[Mesh.ARRAY_TEX_UV] = uv; a[Mesh.ARRAY_TANGENT] = tan; a[Mesh.ARRAY_COLOR] = col; a[Mesh.ARRAY_BONES] = bones; a[Mesh.ARRAY_WEIGHTS] = weights
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); var look := {"base": Color(row[5]), "tip": Color(row[6])}; look.merge(row[7]); out.surface_set_material(out.get_surface_count() - 1, Shape.shader("bits", look))
	_made[form] = out; return out

# --- 雛形 --- [頂点, 法線, UV, 骨の重み]
static func _shape(k: String) -> Array:
	if _shapes.has(k): return _shapes[k]
	var t := PackedVector3Array(); var h := PackedFloat32Array()   # 三角形の頂点と、付け根からの隔たり
	match k:
		"strand":   # 垂れる苔や根: 細く長い帯が五本、少しずつ違う長さで下がる
			for i in 5: var a := (i - 2) * .16; _strip(t, h, [Vector3(a, .02, .05), Vector3(a * 1.2, -.3, .14 + .03 * sin(i * 2.1)), Vector3(a * 1.1 + .04 * sin(i * 3.0), -.62 - .1 * sin(i * 1.7), .08), Vector3(a * 1.3, -1.0 - .25 * sin(i * 2.6), .10)], .10, .015)
		"moss":   # 垂れる苔: 細い筋が、たくさん重なって薄い幕になる
			for i in 9: var a := (i - 4) * .11; var far := .45 + .55 * absf(sin(i * 2.3)); _strip(t, h, [Vector3(a, .02, .05), Vector3(a + .02 * sin(i * 2.1), -far * .5, .10 + .03 * sin(i * 4.1)), Vector3(a + .03 * sin(i * 3.3), -far, .08)], .085, .02)
		"tuft":   # 根の付いた草の株
			_lump(t, h, Vector3(0, .0, 0), Vector3(.26, .09, .26), .25); for i in h.size(): h[i] *= .12
			for i in 9: var a := i * 2.4; var d := Vector3(cos(a), 0, sin(a)); var far := .25 + .3 * absf(sin(i * 1.9)); _strip(t, h, [d * .08, d * (.12 + far * .3) + Vector3.UP * .45, d * (.14 + far) + Vector3.UP * (.72 + .28 * sin(i * 3.1))], .07, .008)
		"reed":   # 葦: 高い茎と、先の穂
			for i in 5: var a := i * 2.4; var d := Vector3(cos(a), 0, sin(a)); var top := .8 + .3 * sin(i * 2.7); _strip(t, h, [d * .06, d * .12 + Vector3.UP * top * .5, d * .22 + Vector3.UP * top], .035, .018); _tube(t, h, d * .19 + Vector3.UP * top * .78, d * .23 + Vector3.UP * top * 1.05, .035, .028, 5, .9, 1.0)
			for i in 4: var a := i * 1.7 + .6; var d := Vector3(cos(a), 0, sin(a)); _strip(t, h, [d * .05, d * .2 + Vector3.UP * .4, d * .55 + Vector3.UP * .5], .05, .008)
		"lump": _lump(t, h, Vector3(0, .1, 0), Vector3(.5, .34, .5), .2)
		"icicle":
			for i in 4: _tube(t, h, Vector3((i - 1.5) * .2, .05, .06 * sin(i * 2.0)), Vector3((i - 1.5) * .21, -.55 - .45 * absf(sin(i * 1.9 + .8)), .05), .13, .006, 6, 0.0, 1.0)
		"slab":   # 風と水に削られた、薄い岩の板が三枚重なる
			for i in 3: _slab(t, h, Vector3(.10 * sin(i * 2.2), -.03 + i * .12, .08 * cos(i * 2.9)), .55 - .10 * i, .065, i * .7)
		"shard":   # 結晶の束。太く短い
			for i in 4: var a := i * 2.4; var d := Vector3(cos(a), 0, sin(a)) * (.0 if i == 0 else .22); var top := d * 1.9 + Vector3.UP * (.85 if i == 0 else .5); var r := .16 if i == 0 else .11; _tube(t, h, d, d.lerp(top, .72), r, r * .9, 6, 0.0, .7); _tube(t, h, d.lerp(top, .72), top, r * .9, .01, 6, .7, 1.0)
		"gear":
			for i in 10: var a := TAU * i / 10; var d := Vector3(cos(a), 0, sin(a)); var e := Vector3(cos(a + TAU / 20), 0, sin(a + TAU / 20)); _box(t, h, d * .42 + Vector3.UP * .1, d, Vector3.UP, Vector3(.10, .09, .07)); _box(t, h, e * .32 + Vector3.UP * .1, e, Vector3.UP, Vector3(.06, .07, .12))
			_tube(t, h, Vector3.ZERO, Vector3.UP * .24, .11, .11, 8, .4, 1.0); _slab(t, h, Vector3.UP * .1, .30, .03, 0)
		"pipe":   # 肌から少しだけ出て、すぐ後ろへ寝て、また肌へ潜る管と、継ぎ目の輪。先を浮かせると、ツノに見える
			var path := [Vector3.ZERO, Vector3(.05, .10, 0), Vector3(.20, .13, 0), Vector3(.62, -.10, 0)]
			for i in 3: _tube(t, h, path[i], path[i + 1], .08, .08, 7, i * .3, i * .3 + .3)
			_tube(t, h, path[2], path[2].lerp(path[3], .18), .11, .11, 7, .9, 1.0); _tube(t, h, Vector3.ZERO, Vector3(0, .05, 0), .13, .13, 7, .1, .2)
		"leaf":   # 肉厚の葉の輪
			for i in 7: var a := i * 2.4; var d := Vector3(cos(a), 0, sin(a)); var s := .55 + .45 * absf(sin(i * 1.3)); _strip(t, h, [d * .04, d * .22 * s + Vector3.UP * .3 * s, d * .55 * s + Vector3.UP * .42 * s, d * .9 * s + Vector3.UP * .26 * s], .20, .01, .30)
		"knob":   # 赤鉄鉱の瘤: 大小の丸みがくっつき合って、半ば埋もれる
			for i in 4: var a := i * 2.1; var r: float = [.34, .27, .22, .17][i]; _lump(t, h, Vector3(cos(a), 0, sin(a)) * (.0 if i == 0 else .30) + Vector3.UP * .02, Vector3(r, r * .62, r), .06)
		"bead": _lump(t, h, Vector3(0, .22, 0), Vector3(.30, .30, .30), 0.0)
	var n := PackedVector3Array(); var uv := PackedVector2Array(); var w := PackedFloat32Array(); w.resize(t.size() * 4)
	for i in range(0, t.size(), 3): var m := (t[i + 2] - t[i]).cross(t[i + 1] - t[i]).normalized(); for j in 3: n.append(m); uv.append(Vector2(0, h[i + j])); w[(i + j) * 4] = 1.0
	_shapes[k] = [t, n, uv, w]; return _shapes[k]

static func _quad(t: PackedVector3Array, h: PackedFloat32Array, a: Vector3, b: Vector3, c: Vector3, d: Vector3, ha: float, hb: float) -> void: t.append_array([a, b, c, b, d, c]); h.append_array([ha, ha, hb, ha, hb, hb])   # a-b が下、c-d が上
# 点の列に沿う、先細りの帯。belly があれば、真ん中がふくらむ
static func _strip(t: PackedVector3Array, h: PackedFloat32Array, path: Array, wide: float, end: float, belly := 0.0) -> void:
	var side: Vector3 = (path[-1] - path[0]).cross(Vector3.UP if absf((path[-1] - path[0]).normalized().y) < .95 else Vector3.BACK).normalized(); var m := path.size() - 1
	for i in m: var u := float(i) / m; var v := float(i + 1) / m; var p := side * (lerpf(wide, end, u) + belly * sin(PI * u)) / 2; var q := side * (lerpf(wide, end, v) + belly * sin(PI * v)) / 2; _quad(t, h, path[i] - p, path[i] + p, path[i + 1] - q, path[i + 1] + q, u, v)
static func _tube(t: PackedVector3Array, h: PackedFloat32Array, a: Vector3, b: Vector3, ra: float, rb: float, n: int, ha: float, hb: float) -> void:
	var y := (b - a).normalized(); var x := y.cross(Vector3.BACK if absf(y.z) < .9 else Vector3.RIGHT).normalized(); var z := x.cross(y)
	for i in n: var p := x * cos(TAU * i / n) + z * sin(TAU * i / n); var q := x * cos(TAU * (i + 1) / n) + z * sin(TAU * (i + 1) / n); _quad(t, h, a + p * ra, a + q * ra, b + p * rb, b + q * rb, ha, hb); t.append_array([b, b + p * rb, b + q * rb]); h.append_array([hb, hb, hb])
static func _slab(t: PackedVector3Array, h: PackedFloat32Array, at: Vector3, r: float, thick: float, turn: float) -> void:
	for i in 7:
		var a := turn + TAU * i / 7; var b := turn + TAU * (i + 1) / 7; var p := at + Vector3(cos(a), 0, sin(a) * .8) * r * (.8 + .2 * sin(a * 3 + turn)); var q := at + Vector3(cos(b), 0, sin(b) * .8) * r * (.8 + .2 * sin(b * 3 + turn)); var up := Vector3.UP * thick
		_quad(t, h, p - up, q - up, p + up, q + up, .3, .8); t.append_array([at + up, p + up, q + up, at - up, q - up, p - up]); h.append_array([1, .9, .9, .1, .2, .2])
static func _box(t: PackedVector3Array, h: PackedFloat32Array, at: Vector3, x: Vector3, y: Vector3, half: Vector3) -> void:
	var b := Basis(x * half.x, y * half.y, x.cross(y) * half.z)
	for s: float in [-1.0, 1.0]: for k in 3: var o: Vector3 = b[k] * s; var u: Vector3 = b[(k + 1) % 3]; var v: Vector3 = b[(k + 2) % 3]; _quad(t, h, at + o - u - v, at + o + u - v, at + o - u + v, at + o + u + v, .5, 1.0)
static func _lump(t: PackedVector3Array, h: PackedFloat32Array, at: Vector3, r: Vector3, rough: float) -> void:
	var p := func(i: int, j: int) -> Vector3: var a := TAU * (i % 8) / 8; var e := PI * j / 5 - PI / 2; var d := Vector3(cos(a) * cos(e), sin(e), sin(a) * cos(e)); return at + d * r * (1 + rough * sin(d.x * 7 + d.y * 5) * cos(d.z * 6))
	for j in 5: for i in 8: _quad(t, h, p.call(i, j), p.call(i + 1, j), p.call(i, j + 1), p.call(i + 1, j + 1), j / 5.0, (j + 1) / 5.0)
