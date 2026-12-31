class_name Crash extends Node3D
# 空から落ちた大きな物が、地面や海に当たった瞬間。閃光、外へ走る土煙、噴き上がる煙の柱、弧を描いて飛ぶ土砂。海なら縦に伸びる水の筋と、上でほどけるしぶき、広がる波の輪。
# 煙の一つ一つの道すじはシェーダー (shaders/crash.gdshader) が時計 age から出し、ここは並べて時計を進めるだけ。当たりの強さや範囲には関わらない
const SEC := 9.0     # すべてが薄れて消えるまで
const FRONT := 44; const COLUMN := 32; const SPLASH := 40; const FOAM := 11   # 地を走る煙、柱、飛ぶ土砂の数。海では、走る煙のうち FOAM 個が柱の根元に残って泡の輪になる

# p の上の点 at に、半径 big の物が当たった。reach は土煙が走る先まで
static func make(p: Planet, at: Vector3, big: float, reach: float) -> Crash:
	var up := at.normalized(); var sea := p.water(up) > p.height(up) + 2.0; var n := Crash.new(); n.transform = Transform3D(Fx.toward(up), at); p.add_child(n); n.add_to_group("crash")
	var col := Color(.7, .77, .81) if sea else p.body.cols[0].lerp(Color(.42, .37, .32), .6) as Color
	var smoke := n._smoke(p, big, reach, sea, col); var ring: MeshInstance3D = null
	if sea: ring = Fx.part(n, Fx._keep("swell", _band), "swell", p.body.water, {"rad": at.length(), "big": big, "reach": reach * 1.5}); n._shore.resize(RAYS); n._shore.fill(1e5); n._level = p.water(up); Fx.put(ring, "shore", n._shore); ring.position.y = -at.length(); ring.custom_aabb = AABB(Vector3(-2, .5, -2) * reach + Vector3.UP * at.length(), Vector3.ONE * reach * 4)
	var bright := lerpf(.3, 1, Settings.flash); var warm := Color(1, .86, .66)   # 閃光は一瞬だけ。画面を白く塗りつぶさない
	var star := Fx.halo(n, Vector3.UP * big * .3, warm, big * 3.2); star.material_override.render_priority = 4
	Fx.light(n, Vector3.UP * big * .8, warm, reach * 2.2, 7.0, .9)
	var t := n.create_tween()
	t.tween_method(func(s: float):
		smoke.material_override.set_shader_parameter("age", s)
		if ring:
			if n._feel(p, big * (.78 + .05 * s) + reach * 1.5 * (1 - exp(-s * .55))): Fx.put(ring, "shore", n._shore)   # 波の先 (swell.gdshader の on と同じ)
			Fx.put(ring, "age", s)
		var f := maxf(1 - s / .55, 0); star.visible = f > 0; Fx.put(star, "col", Fx.tone(warm) * f * f * 3.6 * bright); star.scale = Vector3.ONE * big * (4.0 + 5.0 * (1 - f)), 0.0, SEC, SEC)
	t.tween_callback(n.queue_free)
	return n

# 波は岸で消える。向きごとに、当たった所から陸までの距離を、波の先が着く少し前に調べる。一度に調べると画面が止まるので、一コマに ASK 回ほどまで
const RAYS := 48; const STEP := 24.0; const ASK := 24   # RAYS は swell.gdshader の shore の長さと一致させること
var _shore := PackedFloat32Array(); var _felt := 0; var _asked := 0; var _level := 0.0   # _level: 落ちた所の水面の高さ
func _feel(p: Planet, front: float) -> bool:   # 新しく岸が見つかったか
	var found := false; _asked = 0
	for i in RAYS:
		if _asked >= ASK: break
		var ray := _felt % RAYS; var far := (floori(_felt / float(RAYS)) + 1) * STEP
		if far > front + STEP * 2: break
		_felt += 1
		if _shore[ray] < 1e5 or not _dry(p, ray, far): continue
		var wet := far - STEP
		for k in 3:
			var mid := (wet + far) / 2
			if _dry(p, ray, mid): far = mid
			else: wet = mid
		_shore[ray] = wet; found = true
	return found
func _dry(p: Planet, ray: int, far: float) -> bool:
	_asked += 1; var a := ray * TAU / RAYS; var q := far / position.length(); var d := (basis * Vector3(cos(a) * sin(q), cos(q), sin(a) * sin(q))).normalized(); var w := p.water(d); return p.height(d) > w or w < _level - 2   # 滝の上の川に落ちた時、崖の縁の先に見える下の水へは渡らない

# 行列: x 列 = 外へ走りきる所まで、y 列 = 昇りきる高さ、z 列の長さ = 大きさ。INSTANCE_CUSTOM = (出る時刻, 種, 0 地を走る 1 柱 2 飛ぶ土砂, 焼けの強さ)
func _smoke(p: Planet, big: float, reach: float, sea: bool, col: Color) -> MultiMeshInstance3D:
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true; mm.mesh = Fx._keep("quad", func(): return QuadMesh.new()); mm.instance_count = FRONT + COLUMN + SPLASH
	for i in mm.instance_count:
		var kind := 0 if i < FRONT else 1 if i < FRONT + COLUMN else 2; var side := Vector3.RIGHT.rotated(Vector3.UP, i * 2.39996 + randf() * .3); var out: Vector3; var rise: float; var size: float; var wait := 0.0; var hot := 0.0
		match kind:
			0 when sea and i < FOAM: out = Vector3.RIGHT.rotated(Vector3.UP, (i + randf() * .5) * TAU / FOAM) * big * randf_range(.85, 1.1); rise = big * .08; size = big * randf_range(.4, .6)
			0:
				var d := (transform * (side * reach * randf_range(.8, 1.05))).normalized(); out = transform.affine_inverse() * (d * (p.R + p.ground(d)))   # 走りきる先の地面の高さに合わせる
				rise = big * randf_range(.12, .5) * (.4 if sea else 1.0); size = big * randf_range(.65, 1.15) * (.5 if sea else 1.0); hot = .4
			1:
				var h := (i - FRONT + randf()) / COLUMN; out = side * big * (randf_range(.05, .85) * (1.3 - h) if sea else randf_range(.1, .6) * (.5 + h)); rise = big * (.4 + h * (3.4 if sea else 3.1)); size = big * (randf_range(.2, .42) if sea else randf_range(.7, 1.05) * (.75 + h * .6)); wait = .05 + h * .12; hot = 1.0
			2 when sea: out = side * big * randf_range(.3, 1.5); rise = big * randf_range(1.6, 4.0); size = big * randf_range(.35, .75); wait = randf_range(.25, .8)   # 筋の上でほどける、細かいしぶき
			2: out = side * big * randf_range(1.0, 2.6); rise = big * randf_range(1.2, 2.8); size = big * randf_range(.12, .3); hot = .8
		mm.set_instance_transform(i, Transform3D(Basis(out, Vector3.UP * rise, Vector3.BACK * size), Vector3.ZERO)); mm.set_instance_custom_data(i, Color(wait, randf(), kind, 0.0 if sea else hot))
	var o := MultiMeshInstance3D.new(); o.multimesh = mm; o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; o.custom_aabb = AABB(Vector3(-1, -.5, -1) * reach * 1.5, Vector3(3, 2, 3) * reach)
	o.material_override = Shape.shader("crash", {"col": Fx.tone(col), "sea": float(sea)}); o.material_override.render_priority = 3   # 雲と大気より後に描く
	add_child(o); return o

# 波の輪のもと。x = 向き (0..1)、y = 波の断面 (-1..1)。形はシェーダーが決める
static func _band() -> ArrayMesh:
	const A := 128; const Y := 8; var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in Y + 1: for i in A + 1: st.set_uv(Vector2(float(i) / A, float(j) / Y * 2 - 1)); st.set_normal(Vector3.UP); st.add_vertex(Vector3(i, j, 0))
	for j in Y: for i in A: var a := j * (A + 1) + i; for q in [a, a + 1, a + A + 1, a + 1, a + A + 2, a + A + 1]: st.add_index(q)
	return st.commit()

# 描き方の支度 (Fx.glimpse)
static func warm(cam: Node3D) -> void:
	var root := Fx.glimpse(cam)
	for sh in ["crash", "swell"]: var n := Fx.part(root, Fx._keep("quad", func(): return QuadMesh.new()), sh, Color.WHITE, {"age": 1.0}); n.scale = Vector3.ONE * 1e-5
	var chips := Shape.shader("rubble")
	for m: Material in [Shape.shader("crash", {"age": 1.0}), chips, Fx._blaze(true), Fx._blaze(false)]:   # 土煙、土くれ、炎、煙
		var o: MultiMeshInstance3D = Shape.speck(Fx._keep("quad", func(): return QuadMesh.new())); o.material_override = m; root.add_child(o)
		if m != chips: o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

# 初めての隕石と一緒に現れる物の支度。守りの幕、にじむ光、岩、尾、なぎ倒される木の葉、光る火の粉、灯りの届かない炎と煙。唱えた時や当たった時にまとめて作ると、画面が止まる。
# 始めの読み込みは延ばさず、始まってから一つずつ間をあけて作る。灯りが当たる時と当たらない時の描き方は、書き出しの JavaScript が一つにまとめる (export_presets.cfg) ので、片方だけでよい。
# 置く奥行きは、手もとの灯り (70 m) の外で、スマホの影 (120 m) の内
const NEAR := Vector3(0, 0, -100)
# 進めるのは、空と船の支度 (world/ahead.gd) が済んで、地上に立っている時だけ。空から近づく間のなめらかさを先にする。まだ残っているうちに唱えたら (rush)、陣が開いて岩が落ちてくるまでの間に、短い間で一つずつ済ませる
static var rush := false     # 唱えてから、当たり終わるまで (magic.gd)。隕石に要らない支度は、そのあいだ止める
static func warm_first(cam: Node3D, on_foot: Callable) -> void:
	var quad: Mesh = Fx._keep("quad", func(): return QuadMesh.new())
	var one := func(m: Material, shade := GeometryInstance3D.SHADOW_CASTING_SETTING_OFF) -> GeometryInstance3D:
		var n := MeshInstance3D.new(); n.mesh = quad; n.material_override = m; n.cast_shadow = shade; n.position = NEAR; n.scale = Vector3.ONE * 1e-5; return n
	var many := func(m: Material) -> GeometryInstance3D:   # 粒は束で描かれる
		var n: MultiMeshInstance3D = Shape.speck(quad); n.material_override = m; n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; n.position = NEAR; return n
	var dome := Shape.shader("haven", {"r": 1.0, "R": 1.0, "base": 1.0, "high": 1.0}); var glow := Shape.shader("glow", {"col": Vector3.ZERO}); var leaf := Flora.leaf(Color.GREEN)
	_one_by_one(cam, [one.bind(dome), one.bind(glow), one.bind(Shape.shader("meteor")), one.bind(Shape.shader("beam")),
			one.bind(leaf, GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY), one.bind(leaf), many.bind(Shape.spark(Color.WHITE)), many.bind(Fx._blaze(true)), many.bind(Fx._blaze(false))], func() -> bool: return rush or on_foot.call() and not Ahead.busy)
	_one_by_one(cam, [one.bind(Shape.shader("ice")), one.bind(Shape.shader("ice"), GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY),
			one.bind(Shape.shader("smoke")), one.bind(Shape.shader("lava")), one.bind(Shape.shader("lava"), GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY)], func() -> bool: return not Ahead.busy and not rush)   # 初めて近づく氷河の氷 (world/icefield.gd) と、火山の煙と溶岩 (world/lava.gd)。空から近づく間に要るので、地上を待たない
static func _one_by_one(cam: Node3D, makes: Array, may: Callable) -> void:
	var root := Node3D.new(); cam.add_child(root); root.hide(); var tree := root.get_tree(); var pace := Fx.Pace.new()
	for make: Callable in makes:
		while is_instance_valid(root) and not (may.call() and pace.ready(tree.root.get_process_delta_time(), 2 if rush else 10)): await tree.process_frame
		if not is_instance_valid(root): return
		root.add_child(make.call()); Fx._hide_soon(root)
