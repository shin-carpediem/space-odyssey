class_name Volley
# 光の矢の大群: 両わきと頭の上の広い幅から次々に生まれ、正面の奥へ飛ぶ。矢は一回、はじける土は一回でまとめて描き、道すじはシェーダーが時計から出す。一本ごとの明かりと当たり判定は持たない
const MANY := 170; const FIRST := 6; const LAST := 12   # 矢の数。うち、初めの数本と、締めの大きな数本
const SPAN := 1.65; const FLY := .55                     # 生まれ続ける秒と、一本が届くまでの秒 (技の時計)
const WAVES := 8                                         # 当たりをまとめる波の数
const SCAR := 4.0                                        # 敵の体の当たり跡が冷めて消えるまでの秒
const MIGHT := 220.0                                     # 一波の威力。合計は、黒い太陽の次に大きい (tests/power.gd)

static func fire(a: Arcana) -> void:
	var s := a._stage(SPAN + FLY + SCAR + .5); s.burn = 0; var g := a.g; var k := s.k; var eye := s.to_local(g.cam.global_position); var fly := g.mode == Game.Mode.FLY
	var foe: Monsters.Foe = null if not s.p else g.monsters.list.filter(func(f): return f.dying < 0).reduce(func(x, y): return x if x and x.pos.distance_to(s.position) < y.pos.distance_to(s.position) else y, null)
	if foe and foe.pos.distance_to(s.position) > foe.big() + 20: foe = null
	var wide := clampf(s.dist * .3, 12, 60) / Arcana.BIG * minf(k / 5.6, 1.3)   # 当たる所の広がり
	var skin := body(foe, s, eye) if foe else []
	var hits := []   # [技の時計の秒, 当たる所, 外向き, 体か]
	var arrows := _many(Fx._keep("dart", dart), Shape.shader("volley", {"lit": Settings.flash})); var mm := arrows.multimesh; s.add_child(arrows)
	var right := (s.basis.inverse() * g.cam.global_basis.x).normalized(); var ahead := (s.basis.inverse() * -g.cam.global_basis.z).normalized(); var top := right.cross(ahead)
	for i in MANY:
		var last := i >= MANY - LAST; var t0: float = i * .055 if i < FIRST else SPAN + (i - MANY + LAST) * .022 if last else lerpf(FIRST * .055, SPAN, pow((i - FIRST) / float(MANY - FIRST - LAST), .85)); var far := FLY * randf_range(.88, 1.12)
		# 生まれる所: 画面の中ほどを空けた、両わきと頭の上。奥行きも高さもばらばらで、列にならない
		var turn := lerpf(-.12, PI + .12, fmod(i * .618034 + randf() * .12, 1.0)); var deep := randf_range(2.0, 7.5) * (2.0 if fly else 1.0); var out := deep * randf_range(.75, 1.5) + 1.5
		var from := eye + ahead * deep + right * cos(turn) * out * 1.5 + top * sin(turn) * out; from.y = minf(from.y, s.cap)
		var at: Vector3; var n := Vector3.UP; var on := not skin.is_empty() and (last or i % 5 > 0)
		if on: var q: Array = skin.pick_random(); at = q[0]; n = q[1]
		else:
			at = Arcana._disk(wide) * Vector3(1.25, 0, 1); if s.p: at = a._floor(s, at)
			else: at += Arcana._disk(wide * .8).rotated(Vector3.RIGHT, PI / 2)
		var size := clampf(s.dist * .034, 2.6, 20) / Arcana.BIG * randf_range(.8, 1.2) * (1.9 if last else 1.0); var near := minf(2.4 * (1.6 if fly else 1.0) * (1.5 if last else 1.0) / Arcana.BIG / size, 1)
		var arc := (right * cos(turn) * 1.3 + top * absf(sin(turn))) * from.distance_to(at) * randf_range(.03, .1)
		mm.set_instance_transform(i, Transform3D(Basis(at - from, arc, n * size), from)); mm.set_instance_custom_data(i, Color(t0, far, near, SCAR if on else 0.0)); hits.append([t0 + far, at, n, on, size])
	var bits := _bits(s, hits, foe); var was := eye; var home := foe.pos if foe else Vector3.ZERO
	Fx.flow(s, func(q):
		var age: float = q * (SPAN + FLY + SCAR); var m: ShaderMaterial = arrows.material_override; m.set_shader_parameter("age", age); m.set_shader_parameter("shift", g.cam.global_position - s.to_global(was))
		if is_instance_valid(foe) and foe.dying < 0: m.set_shader_parameter("drift", s.p.global_basis * (foe.pos - home))
		elif foe: arrows.visible = age < SPAN + FLY   # 倒れた体には、跡を残さない
		if bits: bits.material_override.set_shader_parameter("age", age), SPAN + FLY + SCAR).tween_callback(arrows.queue_free)
	a._launch(s); a._say(s, [[0.0, "flurry", s.grip(), .8], [FLY, "burst", Vector3.ZERO, .6], [SPAN * .6, "crumble", Vector3.ZERO, .6], [SPAN + FLY * .9, "burst", Vector3.ZERO, 1.0, .85]])
	var steps := []; var ground := hits.filter(func(h): return not h[3])
	for i in WAVES: steps.append([FLY + .05 if i == 0 else SPAN / (WAVES - 1), func():
		a._shake(.5 if i < WAVES - 1 else 1.1); if not s.p: return
		a._hit(s, s.position, wide * Arcana.BIG, MIGHT * k)
		var h: Array = ground[i * (ground.size() - 1) / (WAVES - 1)]; a._smite(s, Vector3(h[1].x, 0, h[1].z), wide * .55, false, 0.0)   # 壊すのは、そのあたりに落ちた分だけ
		Shape.spray(s.p, s.position + s.basis * h[1], Color(.36, .32, .27), 12, 16, 1.1, s.position.normalized(), 1.4)])
	steps.append([.1, func(): _peck(a, s, wide * Arcana.BIG); g.progress.save_soon()])
	Fx.script(s, steps)

# 地面に残る、細長い浅いくぼみの群れ。飛んできた向きにそろう
static func _peck(a: Arcana, s: Arcana.Stage, r: float) -> void:
	if not s.p: return
	var at := s.position.normalized(); var x := at.cross(Vector3(.31, .8, .52)).normalized(); var way := -s.basis.z   # x は terrain.gdshader の gx と同じ
	a._mark(s, r / Arcana.BIG / Arcana.AREA, Scars.Mark.PECKS + 16 * int(fposmod(atan2(way.dot(at.cross(x)), way.dot(x)), TAU) / TAU * 255))

# 当たった所ごとにはじける、土と岩。大きな物が当たった時の土くれ (crash.gdshader) を、小さく使う
static func _bits(s: Arcana.Stage, hits: Array, foe: Monsters.Foe) -> MultiMeshInstance3D:
	if not s.p: return null
	var soil: Color = s.p.body.cols[0].lerp(Color(.42, .37, .32), .6); var n := _many(Fx._keep("quad", func(): return QuadMesh.new()), Shape.shader("crash", {"col": soil})); var mm := n.multimesh
	for i in MANY:
		var h: Array = hits[i]; var side := Vector3.RIGHT.rotated(Vector3.UP, randf() * TAU); var size: float = h[4] * randf_range(.3, .55)
		mm.set_instance_transform(i, Transform3D(Basis((side + h[2]) * size * 2.5, (Vector3.UP * .4 + h[2]) * size * 1.8, Vector3.BACK * size), h[1])); mm.set_instance_custom_data(i, Color(h[0], randf() * .5, 2.0, 0.0))
	s.add_child(n); return n

static func _many(mesh: Mesh, m: Material) -> MultiMeshInstance3D:
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true; mm.mesh = mesh; mm.instance_count = MANY
	var n := MultiMeshInstance3D.new(); n.multimesh = mm; n.material_override = m; n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; n.custom_aabb = AABB(Vector3.ONE * -2000, Vector3.ONE * 4000); return n

# 敵の体の、こちらを向いた面の点 [所, 外向き] (舞台の座標)
const SAMPLES := 400
static var _points := {}   # 形 -> [頂点, 向き] の抜き書き
static func body(f: Monsters.Foe, s: Node3D, eye: Vector3) -> Array:
	var out := []; var inv := s.global_transform.affine_inverse()
	for n: MeshInstance3D in f.find_children("*", "MeshInstance3D", true, false):
		if not n.visible or not n.mesh is ArrayMesh: continue
		if not _points.has(n.mesh):
			var arr := n.mesh.surface_get_arrays(0); var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]; var q: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]; var step := maxi(v.size() / SAMPLES, 1); var kept := []
			for i in range(0, v.size(), step): kept.append([v[i], q[i]])
			_points[n.mesh] = kept
		var xf := inv * n.global_transform; var turn := xf.basis.inverse().transposed()
		for q in _points[n.mesh]:
			var at: Vector3 = xf * q[0]; var up: Vector3 = (turn * q[1]).normalized()
			if up.dot((eye - at).normalized()) > .15 and at.y > 0: out.append([at, up])
	return out

# 矢の形: 長さ 1、まん中がふくらみ、両端がとがる
static func dart() -> ArrayMesh:
	const A := 10; const Y := 10; const R := .19
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in Y + 1: for i in A + 1:
		var y := j * 2.0 / Y - 1; var d := Vector3(cos(TAU * i / A), 0, sin(TAU * i / A)); st.set_normal((d + Vector3.UP * 4 * R * y).normalized()); st.add_vertex(d * R * (1 - y * y) + Vector3.UP * y * .5)
	for j in Y: for i in A:
		var q := j * (A + 1) + i
		for v in [q, q + A + 1, q + 1, q + 1, q + A + 1, q + A + 2]: st.add_index(v)
	return st.commit()

# 描き方の支度 (core/prewarm.gd) のための、見えない写し: 矢と、はじける土
static func kit() -> Node3D:
	var n := Node3D.new()
	for q: Array in [[Fx._keep("dart", dart), "volley"], [Fx._keep("quad", func(): return QuadMesh.new()), "crash"]]: var o := _many(q[0], Shape.shader(q[1])); o.multimesh.instance_count = 1; n.add_child(o)
	return n
static func steps() -> Array: return Prewarm.steps(kit)
