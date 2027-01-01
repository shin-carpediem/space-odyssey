class_name Fx
# 魔法の見た目の部品。親のローカル座標に置き、役目を終えると自分で消える。
static var _kept := {}       # 使い回すメッシュと絵

static func _keep(k: String, make: Callable) -> Resource:
	if not _kept.has(k): _kept[k] = make.call()
	return _kept[k]

# 画面の色を、シェーダーが計算に使う光の量へ。これを忘れると色が白っぽくなる
static func tone(c: Color) -> Vector3: return Shape.v3(c.srgb_to_linear())

static func part(to: Node3D, mesh: Mesh, shader: String, col: Color, params := {}) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = mesh; n.material_override = Shape.shader(shader, params)
	n.material_override.set_shader_parameter("col", tone(col))
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	to.add_child(n)
	return n

# 初めて使う瞬間に描き方の支度で止まらないよう、見えない大きさの物を入れておく置き場 (目の前にある)。始めの少しの間だけ描いて隠す。描き続けると、使わない時も毎コマ 1ms ほどかかる。
# 消さずに隠すのは、材質を抱えておくため。捨てると、支度した描き方も捨てられる
static func glimpse(cam: Node3D, touch := false) -> Node3D:   # touch: スマホで初めて触れた時にも、もう一度描く (glimpse_again)
	var root := Node3D.new(); root.position = Vector3(0, 0, -2); cam.add_child(root); _hide_soon(root)
	if touch: root.add_to_group("glimpse")
	for l in cam.get_children(): if l is SpotLight3D: l.visibility_changed.connect(func(): _hide_soon(root))   # bind では、二つ目からの置き場が同じつなぎ先とみなされて、つながらない。手もとの灯りが当たる時と当たらない時では、描き方が別に作られる。灯りが切りかわるたびに、もう一度少しだけ描く
	return root
static func _hide_soon(n: Node3D) -> void:
	var turn: int = n.get_meta("turn", 0) + 1; n.set_meta("turn", turn); n.show(); var tree := n.get_tree()
	for i in 60: await tree.process_frame
	if is_instance_valid(n) and n.get_meta("turn") == turn: n.hide()   # 途中でもう一度頼まれていたら、隠すのは後のほうにまかせる
# 影の描き方が切りかわった時も、描き方が別に作られるので、もう一度少しだけ描く。景色の分が作り直される一コマに重ねず、一つずつ間をあける。支度が長い端末では一つで 1 秒近く止まるので、頼まれた物だけ (glimpse の touch)
static func glimpse_again(tree: SceneTree) -> void:
	var pace := Pace.new()
	for n in tree.get_nodes_in_group("glimpse"):
		await tree.process_frame
		while not pace.ready(tree.root.get_process_delta_time()): await tree.process_frame
		if is_instance_valid(n): _hide_soon(n)
# 支度を一つずつ済ませる間合い。毎コマ尋ねると、前の支度か、ほかの長い一コマから 10 コマたつごとに、次へ進んでよいと答える
# 間は、すべての支度で一つを分け合う。別々に数えると、同じ一コマに重なって、長く止まる。次へ進んでよいと答えるのは一人だけなので、することがある時だけ尋ねる
class Pace:
	static var calm := 0; static var _seen := -1
	func ready(dt: float, need := 10) -> bool:
		if _seen != Engine.get_process_frames(): _seen = Engine.get_process_frames(); calm = 0 if dt > .1 else calm + 1
		if calm < need: return false
		calm = 0; return true

static func put(n: GeometryInstance3D, k: String, v: Variant) -> void: n.material_override.set_shader_parameter(k, v)

# 向き。y がその方向を向く
static func toward(y: Vector3) -> Basis:
	y = y.normalized()
	var x := y.cross(Vector3.RIGHT if absf(y.x) < .8 else Vector3.UP).normalized()
	return Basis(x, y, x.cross(y))

const PACE := .8   # 技の進む速さ。ゆっくり見せるぶん、威力を上げてある (Arcana.HIT)
# 技の舞台("spell" の組)の下なら、ゆっくり進む。敵のしぐさなどはそのまま
static func tw(n: Node) -> Tween:
	var t := n.create_tween(); var a := n
	while a:
		if a.is_in_group("spell"): t.set_speed_scale(PACE); break
		a = a.get_parent()
	return t

# [待ち秒, 関数] を順に行う。n が消えれば止まる
static func script(n: Node, steps: Array) -> void:
	var t := tw(n)
	for s in steps:
		if s[0] > 0: t.tween_interval(s[0])
		t.tween_callback(s[1])

static func flow(n: Node, f: Callable, sec: float, wait := 0.0) -> Tween:
	var t := tw(n)
	if wait > 0: t.tween_interval(wait)
	t.tween_method(f, 0.0, 1.0, sec)
	return t

# 魔法陣。描かれ、光り、広がりながら消える。normal が面の向き
static func circle(to: Node3D, at: Vector3, normal: Vector3, r: float, col: Color, draw_sec: float, hold: float, sides := 6) -> MeshInstance3D:
	var n := part(to, _keep("plane", func(): var p := PlaneMesh.new(); p.size = Vector2(2, 2); return p), "halo", col, {"seed": randf_range(1, 400), "sides": sides, "open": 0.0})
	var b := toward(normal)
	n.position = at; n.basis = b.scaled(Vector3.ONE * r)
	var t := tw(n)
	t.tween_method(func(k): put(n, "open", k); put(n, "heat", pow(k, 6)), 0.0, 1.0, draw_sec)
	t.tween_method(func(k): put(n, "heat", 1 - k * .7), 0.0, 1.0, maxf(hold, .01))
	t.tween_method(func(k): put(n, "fade", 1 - k); n.basis = b.scaled(Vector3.ONE * r * (1 + k * .25)), 0.0, 1.0, .4)
	t.tween_callback(n.queue_free)
	return n

static func _tube() -> ArrayMesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const A := 40; const Y := 40
	for j in Y + 1: for i in A + 1:
		var d := Vector3(cos(TAU * i / A), 0, sin(TAU * i / A))
		st.set_normal(d); st.set_uv(Vector2(float(i) / A, float(j) / Y)); st.add_vertex(d + Vector3.UP * j / Y)
	for j in Y: for i in A:
		var q := j * (A + 1) + i
		for v in [q, q + 1, q + A + 1, q + 1, q + A + 2, q + A + 1]: st.add_index(v)
	return st.commit()

# 光の柱。芯と流れの2本を重ねる
static func beam(to: Node3D, col: Color, flare := 0.0) -> Array[MeshInstance3D]:
	var tube: Mesh = _keep("tube", _tube)
	return [part(to, tube, "beam", col, {"core": 1.0, "flare": flare}), part(to, tube, "beam", col, {"flare": flare})]

static func span(b: Array[MeshInstance3D], from: Vector3, to: Vector3, r: float) -> void:
	var basis := toward(to - from); var far := maxf(from.distance_to(to), .1)
	for i in 2:
		var w := maxf(r * (.42 if i == 0 else 1.0), .001)
		b[i].transform = Transform3D(Basis(basis.x * w, basis.y * far, basis.z * w), from)
		put(b[i], "len", far / maxf(r, .3))

static func orb(to: Node3D, at: Vector3, col: Color, hollow := 0.0) -> MeshInstance3D:
	var n := part(to, _keep("ball", func(): return Shape.ball(1, 2, 64)), "orb", col, {"hollow": hollow})
	n.position = at; n.scale = Vector3.ONE * .001
	return n

# にじむ光。どこから見ても丸い
static func halo(to: Node3D, at: Vector3, col: Color, r: float) -> MeshInstance3D:
	var n := part(to, _keep("quad", func(): return QuadMesh.new()), "glow", col)
	n.position = at; n.scale = Vector3.ONE * r * 2
	return n

# まわりの景色も照らす
static func light(to: Node3D, at: Vector3, col: Color, reach: float, power: float, sec: float) -> void:
	var l := OmniLight3D.new()
	l.light_color = col.lerp(Color.WHITE, .2); l.omni_attenuation = .8; l.position = at
	to.add_child(l)
	var big := to.global_basis.get_scale().x; l.omni_range = reach * big; l.scale = Vector3.ONE / big   # 拡大した舞台でも届く広さが合うように
	flow(l, func(k): l.light_energy = power * pow(1 - k, 1.5) * lerpf(.3, 1, Settings.flash), sec).tween_callback(l.queue_free)

# 爆発: 光、膜、輪、火の粉、煙、照り返し
static func burst(to: Node3D, at: Vector3, col: Color, r: float, sec := 1.0, dim := 1.0) -> void:   # dim: 狭い所での明るさの倍率
	var ball := orb(to, at, col); var film := orb(to, at, col, 1.0); var h := halo(to, at, col, r * 2.2); var star := halo(to, at, col.lerp(Color.WHITE, .5), r * 4.5)
	var bright := lerpf(.35, 1, Settings.flash) * dim
	for n in [ball, film]: put(n, "boil", 1.0); put(n, "seed", randf() * 40)
	put(ball, "grain", 2.2); put(star, "rays", 1.0)
	flow(ball, func(k): ball.scale = Vector3.ONE * r * .8 * (1 - pow(1 - k, 4)); put(ball, "fade", pow(1 - k, 1.3) * bright), sec * .9).tween_callback(ball.queue_free)
	flow(film, func(k): film.scale = Vector3.ONE * r * 1.7 * (1 - pow(1 - k, 3)); put(film, "fade", pow(1 - k, 2.2) * .5 * bright), sec * .7).tween_callback(film.queue_free)
	flow(h, func(k): put(h, "col", tone(col) * pow(1 - k, 2) * bright * 1.6), sec * .6).tween_callback(h.queue_free)
	flow(star, func(k): put(star, "col", tone(col.lerp(Color.WHITE, .5)) * pow(1 - k, 3) * bright); star.scale = Vector3.ONE * r * 4.5 * (k + .6), sec * .45).tween_callback(star.queue_free)
	motes(to, at, col, int(clampf(r * 5, 24, 110) * bright), r * 2.0, sec * 1.6)
	motes(to, at, col.lerp(Color.WHITE, .6), int(clampf(r * 3, 16, 60) * bright), r * 3.2, sec * .8, 0, maxf(r * .02, .04))   # 速く細かい火花
	if r >= 6: motes(to, at, col, 40, r * .5, sec * 2.6, r * 2.5, r * .03)   # 余韻。燃え残りが立ちのぼる
	light(to, at + Vector3.UP * r * .3, col, r * 6, 9 * dim, sec)

# 煙のひとかたまり。縁までしっかり濃い
static func _puff() -> GradientTexture2D:
	var g := Gradient.new(); g.colors = [Color(1, 1, 1, .9), Color(1, 1, 1, .6), Color(1, 1, 1, 0)]; g.offsets = [0.0, .55, 1.0]
	var t := GradientTexture2D.new(); t.gradient = g; t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(.5, .5); t.fill_to = Vector2(.5, 0); t.width = 64; t.height = 64
	return t

static func _spark() -> GradientTexture2D:
	var g := Gradient.new(); g.colors = [Color.WHITE, Color(1, 1, 1, .35), Color(1, 1, 1, 0)]; g.offsets = [0.0, .25, 1.0]
	var t := GradientTexture2D.new(); t.gradient = g; t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(.5, .5); t.fill_to = Vector2(.5, 0); t.width = 64; t.height = 64
	return t

# 炎 (add) と煙の材質。どの火も同じ物を使い、残しておく。毎回作ると、火が付くたびに描き方の支度で画面が止まる
static func _blaze(add: bool) -> StandardMaterial3D: return _keep("flame" if add else "smoke", func():
		var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.vertex_color_use_as_albedo = true
		if add: m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES; m.billboard_keep_scale = true; m.albedo_texture = _keep("spark", _spark) if add else _keep("puff", _puff); m.albedo_color = Color(1.5, .8, .28) if add else Color(.2, .185, .17, .55); m.disable_fog = true; m.render_priority = 3   # 雲と大気(1, 2)より後に描く。でないと煙が空に塗りつぶされる
		return m)

# 火事。炎が立ち、黒い煙が昇り、あたりを赤く照らして、sec 秒ほど燃えつづけてから消える。wait 秒おいて燃え移る
static var fires := 0
const FIRES := 48   # 同時に燃える数の上限
static func fire(to: Node3D, at: Vector3, size: float, sec: float, wait := 0.0) -> void:
	if fires >= FIRES: return
	fires += 1
	var n := Node3D.new(); n.transform = Transform3D(toward(at), at); to.add_child(n); n.add_to_group("fire"); n.tree_exited.connect(func(): fires -= 1)
	var mk := func(add: bool) -> CPUParticles3D:
		var p := CPUParticles3D.new(); var q := QuadMesh.new(); q.material = _blaze(add); p.mesh = q; p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		p.direction = Vector3.UP; p.gravity = Vector3.ZERO; p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE; p.emitting = false; p.local_coords = true   # 星は動いている。世界座標だと粒が置き去りになる
		n.add_child(p); return p
	var flame: CPUParticles3D = mk.call(true); var smoke: CPUParticles3D = mk.call(false)
	flame.amount = 48; flame.lifetime = 1.1; flame.emission_sphere_radius = size * .4; flame.spread = 14; flame.initial_velocity_min = size * 1.2; flame.initial_velocity_max = size * 2.6
	flame.scale_amount_min = size * .7; flame.scale_amount_max = size * 1.5; flame.position.y = size * .2
	var shrink := Curve.new(); shrink.add_point(Vector2(0, .5)); shrink.add_point(Vector2(.25, 1)); shrink.add_point(Vector2(1, 0)); flame.scale_amount_curve = shrink
	var heat := Gradient.new(); heat.colors = [Color(1, 1, .7), Color(1, .55, .1), Color(.8, .15, .02, 0)]; heat.offsets = [0.0, .4, 1.0]; flame.color_ramp = heat
	smoke.amount = 22; smoke.lifetime = 4.5; smoke.emission_sphere_radius = size * .4; smoke.spread = 10; smoke.initial_velocity_min = size * 1.4; smoke.initial_velocity_max = size * 2.4
	smoke.scale_amount_min = size * 2.2; smoke.scale_amount_max = size * 4.0; smoke.position.y = size * 1.5; smoke.direction = Vector3(.25, 1, .1)   # 風に流される
	var swell := Curve.new(); swell.add_point(Vector2(0, .35)); swell.add_point(Vector2(1, 1)); smoke.scale_amount_curve = swell
	var thin := Gradient.new(); thin.colors = [Color(1, 1, 1, 0), Color(1, 1, 1, 1), Color(1, 1, 1, 0)]; thin.offsets = [0.0, .2, 1.0]; smoke.color_ramp = thin
	var lamp: OmniLight3D
	if fires <= 3:   # 照り返しは近いものだけ。灯りは重い
		lamp = OmniLight3D.new(); lamp.light_color = Color(1, .5, .2); lamp.omni_range = size * 9; lamp.light_energy = 0; lamp.position.y = size; n.add_child(lamp)
	var t := n.create_tween(); n.set_meta("burn", t)
	t.tween_interval(wait + .01)
	t.tween_callback(func(): flame.emitting = true; smoke.emitting = true)
	if lamp: t.tween_method(func(k): lamp.light_energy = (2.2 + sin(k * 9) * .5 + sin(k * 23) * .3) * minf(k * 2, 1) * minf((sec - k) * .5, 1), 0.0, sec, sec)
	else: t.tween_interval(sec)
	t.tween_callback(func(): flame.emitting = false; smoke.emitting = false)
	t.tween_interval(4.0)
	t.tween_callback(n.queue_free)

static var day := 1.0   # 今いる所の昼の明るさ (0 = 夜)。Heavens が毎コマ書く。日を受けない描き方の物を、夜に光らせないため
# 水に着いた火を消す。炎はすぐ縮み、昇っていた煙はそのまま薄れ、短い湯気が立つ。まだ燃え移る前なら、湯気は出ない
static func quench(n: Node3D) -> void:
	n.remove_from_group("fire"); (n.get_meta("burn") as Tween).kill(); var lit := false
	for c in n.get_children():
		if c is CPUParticles3D:
			lit = lit or c.emitting; c.emitting = false
			if c.mesh.material == _blaze(true): c.speed_scale = 3.0
		elif c is OmniLight3D: c.queue_free()
	if not lit: n.queue_free(); return
	var size: float = n.get_child(0).emission_sphere_radius * 2.5; var p := CPUParticles3D.new(); var q := QuadMesh.new(); p.mesh = q; p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; p.local_coords = true
	q.material = _keep("steam", func(): var m: StandardMaterial3D = _blaze(false).duplicate(); m.albedo_color = Color(.55, .58, .6, .16); return m)   # 煙の色ちがい。描き方は同じなので、支度は要らない。大きく薄い粒を重ねて、一つずつは見えないようにする
	p.one_shot = true; p.explosiveness = .8; p.amount = 18; p.lifetime = 1.6; p.direction = Vector3.UP; p.spread = 25; p.gravity = Vector3.ZERO; p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE; p.emission_sphere_radius = size * .8
	p.initial_velocity_min = size * .4; p.initial_velocity_max = size * 2.4; p.scale_amount_min = size * 1.8; p.scale_amount_max = size * 3.4; var thin := Gradient.new(); thin.colors = [Color(1, 1, 1, 0), Color.WHITE, Color(1, 1, 1, 0)]; thin.offsets = [0.0, .25, 1.0]; p.color_ramp = thin; p.color = Color(.24, .29, .38).lerp(Color.WHITE, day)
	n.add_child(p); var t := n.create_tween(); t.tween_interval(4.5); t.tween_callback(n.queue_free)

static func _mote(col: Color) -> Material:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES; m.albedo_texture = _keep("spark", _spark); m.albedo_color = Color(col * 1.7 + Color(.12, .12, .12), 1); m.disable_fog = true
	return m

# 光の粒。r だけ広がる。負なら周りから集まる。lift があれば立ちのぼる
static func motes(to: Node3D, at: Vector3, col: Color, n: int, r: float, sec: float, lift := 0.0, size := 0.0) -> void:
	var p := CPUParticles3D.new(); var q := QuadMesh.new()
	q.material = _mote(col); p.mesh = q; p.one_shot = true; p.amount = n; p.lifetime = sec; p.local_coords = true; p.gravity = Vector3.ZERO; p.spread = 180
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var d := absf(r); var s := size if size > 0 else maxf(d * .045, .05)
	if lift > 0:
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING; p.emission_ring_axis = Vector3.UP; p.emission_ring_radius = d; p.emission_ring_inner_radius = d * .2; p.emission_ring_height = .2
		p.direction = Vector3.UP; p.spread = 4; p.explosiveness = .2; p.initial_velocity_min = lift * .4 / sec; p.initial_velocity_max = lift * 1.3 / sec
	elif r < 0:
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE_SURFACE; p.emission_sphere_radius = d; p.explosiveness = .3
		p.radial_accel_min = -1.9 * d / (sec * sec); p.radial_accel_max = -1.7 * d / (sec * sec)
	else:
		p.explosiveness = .95; p.initial_velocity_min = d * .3 / sec; p.initial_velocity_max = d * 2.4 / sec; p.damping_min = d / sec / sec; p.damping_max = d * 1.6 / sec / sec
	p.scale_amount_min = s * .5; p.scale_amount_max = s * 1.6
	var c := Curve.new(); c.add_point(Vector2(0, .3)); c.add_point(Vector2(.2, 1)); c.add_point(Vector2(1, 0)); p.scale_amount_curve = c
	p.position = at; to.add_child(p); p.emitting = true
	script(p, [[sec * 1.4 + .3, p.queue_free]])

# 点をつないだ光の帯。2枚を十字に組むので、どこから見ても線に見える
static func ribbon(to: Node3D, pts: PackedVector3Array, wide: float, col: Color, tail := 9.0) -> MeshInstance3D:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var base := 0; var last := pts.size() - 1
	for turn in 2:
		for i in pts.size():
			var b := toward(pts[mini(i + 1, last)] - pts[maxi(i - 1, 0)]); var side := (b.x if turn == 0 else b.z) * wide
			for e in [-1, 1]: st.set_uv(Vector2(float(i) / last, .5 + e * .5)); st.add_vertex(pts[i] + side * e)
		for i in last:
			var q := base + i * 2
			for v in [q, q + 1, q + 2, q + 1, q + 3, q + 2]: st.add_index(v)
		base += pts.size() * 2
	return part(to, st.commit(), "ribbon", col, {"tail": tail})

# 根や幹。道すじに沿った管で、根元 r0 から先 r1 へ細る。樹皮の質感で、影も落とす
static func root(to: Node3D, pts: PackedVector3Array, r0: float, r1: float) -> MeshInstance3D:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); const N := 16
	var last := pts.size() - 1; var far := 0.0; var x := toward(pts[1] - pts[0]).x
	for i in pts.size():
		var t := (pts[mini(i + 1, last)] - pts[maxi(i - 1, 0)]).normalized(); x = (x - t * x.dot(t)).normalized(); var z := t.cross(x)   # 向きを前の輪から引き継ぐ。でないと樹皮がねじれて切れる
		if i > 0: far += pts[i].distance_to(pts[i - 1])
		var r := lerpf(r0, r1, pow(float(i) / last, .7)) * (1 + .16 * sin(i * .9 + r0 * 40))   # 節くれ立つ
		for j in N + 1:
			var a := TAU * j / N; var n := x * cos(a) + z * sin(a)
			st.set_normal(n); st.set_uv(Vector2(float(j) / N, far)); st.set_uv2(Vector2(r, float(i) / last)); st.add_vertex(pts[i] + n * r)
	for i in last:
		for j in N:
			var q := i * (N + 1) + j
			for v in [q, q + N + 1, q + 1, q + 1, q + N + 1, q + N + 2]: st.add_index(v)
	var n := MeshInstance3D.new(); n.mesh = st.commit(); n.material_override = Shape.shader("root"); to.add_child(n)
	return n

# 稲妻。枝分かれしながら a から b へ
static func bolt(to: Node3D, a: Vector3, b: Vector3, wide: float, col: Color, sec: float, branches := 4) -> void:
	var far := a.distance_to(b); var n := clampi(int(far / 4), 18, 48); var j := sqrt(18.0 / n); var pts := PackedVector3Array([a]); var side := toward(b - a)   # 長い稲妻ほど細かく折る。一区切りが長いと、近くでは直線に見える
	var drift := Vector3.ZERO   # 一区切りごとの折れに加えて、道すじ全体もふらつく。でないと遠目に直線に見える
	for i in range(1, n):
		drift += (side.x * randf_range(-1, 1) + side.z * randf_range(-1, 1)) * far * .04 * j
		pts.append(a.lerp(b, float(i) / n) + drift * sin(PI * i / n) + (side.x * randf_range(-1, 1) + side.z * randf_range(-1, 1)) * far * .045 * j)
	pts.append(b)
	var r := ribbon(to, pts, wide, col)
	flow(r, func(k): put(r, "fade", (1 - k) * (.55 + .45 * cos(k * 34)) if Settings.flash > .5 else 1 - k), sec).tween_callback(r.queue_free)
	for i in branches:
		var from := pts[randi_range(3, n - 3)]
		bolt(to, from, from + (b - a).normalized() * far * randf_range(.12, .3) + (side.x * randf_range(-1, 1) + side.z * randf_range(-1, 1)) * far * .2, wide * .4, col, sec * .7, 0)

static func _crescent() -> ArrayMesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const N := 64
	for i in N + 1:
		var u := float(i) / N; var a := lerpf(-1.25, 1.25, u); var thick := pow(sin(PI * u), .8) * .62
		for v in 5:
			var w := 1.0 - thick * v / 4.0
			st.set_uv(Vector2(u, v / 4.0)); st.add_vertex(Vector3(sin(a) * w, .07 * sin(PI * v / 4.0) * thick, -cos(a) * w))
	for i in N: for v in 4:
		var q := i * 5 + v
		for x in [q, q + 1, q + 5, q + 1, q + 6, q + 5]: st.add_index(x)
	return st.commit()

# 斬光。b の -Z が斬り込む向き。keep=1 なら飛ぶ間ずっと見え続ける
static func slash(to: Node3D, at: Vector3, b: Basis, r: float, col: Color, sec: float, keep := 0.0) -> MeshInstance3D:
	var n := part(to, _keep("crescent", _crescent), "slash", col, {"seed": randf() * 50, "keep": keep})
	n.position = at; n.basis = b.scaled(Vector3.ONE * r)
	flow(n, func(k): put(n, "k", k), sec).tween_callback(n.queue_free)
	return n

# 鋼の剣。柄頭が原点、切っ先が +Y、長さ 1
static func sword() -> ArrayMesh:
	return _keep("sword", func():
		var steel := Shape.shader("steel"); var grip := Themes.mat(Color(.2, .17, .14), 0, 0, .8); var brass := Themes.mat(Color(.62, .5, .26), 0, .35, .4)
		var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); st.set_smooth_group(-1)   # 刃は菱形の断面で、切っ先へすぼまる。面ごとに光を返す
		var rows := [[.2, .055, .013], [.8, .045, .011], [1.0, 0.0, 0.0]]
		for j in 2:
			var a: Array = rows[j]; var b: Array = rows[j + 1]
			for i in 4:
				var u := func(row: Array, n: int) -> Vector3: var t := n * PI / 2; return Vector3(cos(t) * row[1], row[0], sin(t) * row[2])
				for v in [[a, i], [b, i], [a, i + 1], [a, i + 1], [b, i], [b, i + 1]]: st.set_uv(Vector2(1 - v[1] % 2, 0)); st.add_vertex(u.call(v[0], v[1]))   # 偶数番が刃先、奇数番が鎬
		st.generate_normals()
		return Shape.merge([[st.commit(), Transform3D.IDENTITY, steel], Themes.B(.22, .028, .05, 0, .18, 0, brass), Themes.C(.017, .02, .15, 0, .04, 0, grip, 8), Themes.S(.03, .06, 0, 0, 0, brass, 8)]))

# 薙ぎ払う大刃: 片刃で、峰はまっすぐ厚く、鎬から刃先へ薄く研ぎ下ろしてある。ゆるく反り、切っ先は峰へ向かってすぼまる。
# 峰は黒ずんだ鋼、平地は鈍い鋼、研いだ刃だけが明るい。長さ 1
static func greatblade() -> ArrayMesh:
	return _keep("greatblade", func():
		var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); st.set_smooth_group(-1)
		const U := [0, 0, .5, .5, 1]   # 断面の各点が、峰(0)から刃先(1)のどこか
		var ring := func(q: float) -> Array:   # 断面の五点: 峰の表裏、鎬の表裏、刃先
			var y := q * q * (3 - 2 * q) if q > .86 else q; var w := .11 * (1 - .2 * q) * smoothstep(-.05, .1, q) * (1.0 if q < .86 else sqrt(maxf(1 - pow((q - .86) / .14, 2), 0))); var t := .013 * (1 - .4 * q) * (w / .11 + .1); var sx := -.05 - .07 * q * q
			return [Vector3(sx, q, t), Vector3(sx, q, -t), Vector3(sx + w * .38, q, t), Vector3(sx + w * .38, q, -t), Vector3(sx + w, q, 0)]
		for j in 14:
			var a: Array = ring.call(j / 14.0); var b: Array = ring.call((j + 1) / 14.0)
			for f in [[0, 1], [0, 2], [1, 3], [2, 4], [3, 4]]:   # 断面の辺
				for t in [[[a, f[0]], [b, f[0]], [a, f[1]]], [[a, f[1]], [b, f[0]], [b, f[1]]]]:   # 面は外向きに (表は時計回り)
					var q: Array = t.map(func(v): return v[0][v[1]])
					var mid: Vector3 = (q[0] + q[1] + q[2]) / 3; var out := mid - Vector3((a[0].x + a[4].x) / 2, mid.y, 0)
					if (q[1] - q[0]).cross(q[2] - q[0]).dot(out) > 0: t = [t[0], t[2], t[1]]
					for v in t: st.set_uv(Vector2(U[v[1]], 0)); st.add_vertex(v[0][v[1]])
		var e: Array = ring.call(0.0)
		for i in [0, 1, 2, 1, 3, 2, 2, 3, 4]: st.set_uv(Vector2.ZERO); st.add_vertex(e[i])   # 根もとの切り口をふさぐ
		st.generate_normals(); st.set_material(Shape.shader("steel", {"dark": 1.0}))
		return st.commit())

# 柄のない、刃だけの鋼
static func blade() -> ArrayMesh:
	return _keep("blade", func(): var m := ArrayMesh.new(); var sw := sword(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, sw.surface_get_arrays(0)); m.surface_set_material(0, sw.surface_get_material(0)); return m)
