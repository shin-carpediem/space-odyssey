class_name Clods extends MultiMeshInstance3D
# 下から押し割られ、せり上がった地面の塊の並び。一つずつの順番が来ると起き上がり、役目を終えると沈む (clod.gdshader)
var _m: ShaderMaterial; var _open := 0.0; var _jolt := 0.0; var _when := PackedFloat32Array()   # 起き上がる順番

# spots: [置き方, 起き上がる順番]
func _init(spots: Array) -> void:
	spots.sort_custom(func(a, b): return a[1] < b[1])   # 起き上がった分だけを描けるように、順に並べる
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true; mm.mesh = Fx._keep("clod", _clod); mm.instance_count = spots.size()
	for i in spots.size(): mm.set_instance_transform(i, spots[i][0]); mm.set_instance_custom_data(i, Color(spots[i][1], randf(), 0)); _when.append(spots[i][1])
	mm.visible_instance_count = 0; cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	multimesh = mm; _m = Shape.shader("clod", {"ground": Beasts.ground()}); material_override = _m

func open(k: float) -> void: _open = k; _m.set_shader_parameter("open", k); multimesh.visible_instance_count = _when.bsearch(k)
func jolt() -> void: _jolt = 1.0   # 節が一つ通るたびに、割れた縁が跳ねる
func settle() -> void:   # 沈んで、消える
	_m.set_shader_parameter("last", _open); create_tween().tween_callback(queue_free).set_delay(3.0)
func _process(dt: float) -> void: _jolt = maxf(0, _jolt - dt * 4); _m.set_shader_parameter("jolt", _jolt)

# 割れて起き上がった土のひとかけ。上は地表、その下に土の段と石、縁には草がはみ出し、下へは根が垂れる。一つずつの違いは clod.gdshader が付ける。大きさ 1、上の面が y=.35
# 面は細かく、大小の粒でいびつに崩す。土は岩と違い、大きな平らな面では割れない (技の溝の縁と同じ)
# UV.x: 0 土 1 草の縁 2 根
const ROWS := [[.38, .34], [.36, .70], [.33, .93], [.18, 1.0], [.02, .90], [-.14, .92], [-.36, .72], [-.62, .42], [-.86, .14]]   # [高さ, 半径]
static func _clod() -> ArrayMesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); st.set_smooth_group(0); const N := 18; var ring := []; var lump := FastNoiseLite.new(); lump.seed = 5; lump.noise_type = FastNoiseLite.TYPE_CELLULAR; lump.frequency = 2.6; var grit := FastNoiseLite.new(); grit.seed = 9; grit.frequency = 4.5
	for r in ROWS.size():
		var row := []
		for i in N:
			var a := TAU * i / N + sin(i * 5.1 + r * 1.7) * .07; var far: float = ROWS[r][1] * (.92 + .12 * sin(a * 3 + 1.0) + .06 * sin(a * 7 + r * .4)); var at := Vector3(cos(a) * far, ROWS[r][0], sin(a) * far)
			var side := smoothstep(.36, .25, at.y); at += Vector3(cos(a), .35, sin(a)) * (lump.get_noise_3dv(at) * .30 + .12 + grit.get_noise_3dv(at) * .16) * side; at.y += grit.get_noise_3dv(at * 1.3) * .10 * (1 - side); row.append(at)
		ring.append(row)
	var tri := func(a: Vector3, b: Vector3, c: Vector3, kind: float) -> void: st.set_uv(Vector2(kind, 0)); st.add_vertex(a); st.add_vertex(b); st.add_vertex(c)
	for i in N:
		var j := (i + 1) % N; tri.call(Vector3(.02, .39, .01), ring[0][i], ring[0][j], 0.0); tri.call(ring[-1][j], ring[-1][i], Vector3(0, -.95, 0), 0.0)
		for r in ROWS.size() - 1: tri.call(ring[r][i], ring[r + 1][i], ring[r][j], 0.0); tri.call(ring[r][j], ring[r + 1][i], ring[r + 1][j], 0.0)
	st.set_smooth_group(-1)
	for i in 60:   # 縁からはみ出す草。塊は角ごとにいびつにするので、辺の途中に生やすと宙に浮く
		var a := i * 2.4; var d := Vector3(cos(a), 0, sin(a)); var at: Vector3 = ring[2][i % N] * Vector3(.99, 1, .99); d = (at * Vector3(1, 0, 1)).normalized().rotated(Vector3.UP, sin(i * 2.1) * .9); var w := d.cross(Vector3.UP) * .009; tri.call(at - w, at + w, at + d * (.03 + .06 * absf(sin(i * 2.9))) + Vector3.UP * (.07 * sin(i * 1.3) + .03), 1.0)
	for i in 12:   # 切れた根
		var at: Vector3 = ring[5][(i * 5) % N] * Vector3(.95, 1, .95); var d := (at * Vector3(1, 0, 1)).normalized(); var w := d.cross(Vector3.UP) * .014; tri.call(at - w, at + w, at + d * .12 + Vector3.DOWN * (.22 + .16 * sin(i * 2.7)), 2.0)
	st.generate_normals(); return st.commit()

# 飛ぶ土くれ。すぐ落ちる小さなものなので、草も根も付けず、面も少ない。面の境はなだらかにつなぐ
static func _crumb() -> Mesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); st.set_smooth_group(0); const N := 9; const ROWS := [Vector2(.80, .35), Vector2(1.0, .12), Vector2(.72, -.42)]
	var at := func(r: int, i: int) -> Vector3: var a := TAU * i / N + sin(i % N * 5.1 + r * 1.7) * .2; var far: float = ROWS[r].x * (.88 + .2 * sin(i % N * 3.7 + r * 2.9)); return Vector3(cos(a) * far, ROWS[r].y + .07 * sin(i % N * 2.3 + r * 4.1), sin(a) * far)
	for i in N:
		for v: Vector3 in [Vector3(.05, .42, .03), at.call(0, i), at.call(0, i + 1), at.call(2, i + 1), at.call(2, i), Vector3(0, -.85, 0)]: st.add_vertex(v)
		for r in 2: for v: Vector3 in [at.call(r, i), at.call(r + 1, i), at.call(r, i + 1), at.call(r, i + 1), at.call(r + 1, i), at.call(r + 1, i + 1)]: st.add_vertex(v)
	st.generate_normals(); return st.commit()

# 大きさのばらけ: 小さいものが多く、大きいものは少し
static func _some(big: float) -> float: return big * lerpf(.38, 1.55, pow(randf(), 1.7))

# 割れ目から弾け飛ぶ土のかたまり。塊と同じ形と肌で、大きさがばらける。m は dirt の材質
static func dirt(p: Planet, dir: Vector3, form := "") -> ShaderMaterial: var m := Shape.shader("clod", {"ground": Beasts.ground(), "fly": true}); Beasts.dye(m, p, dir, form); return m
static func burst(to: Node3D, m: Material, at: Vector3, n: int, speed: float, size: float, sec: float) -> void:
	var up := at.normalized()
	for part in 2:   # 大きな塊を少しと、細かい土をたくさん
		var s := CPUParticles3D.new(); s.mesh = Fx._keep("crumb", _crumb); s.material_override = m; s.amount = maxi(2, n / 4) if part == 0 else n; s.one_shot = true; s.explosiveness = .92; s.lifetime = sec; s.local_coords = true; s.particle_flag_align_y = true; s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		s.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE; s.emission_sphere_radius = size * 1.5; s.direction = up; s.spread = 62; s.gravity = -up * speed * 1.1; s.initial_velocity_min = speed * .35; s.initial_velocity_max = speed * (1.0 if part == 0 else 1.25); s.scale_amount_min = size * (.35 if part == 0 else .05); s.scale_amount_max = size * (1.0 if part == 0 else .28)
		s.position = at; to.add_child(s); s.emitting = true; s.create_tween().tween_callback(s.queue_free).set_delay(sec + .3)

# 濡れた泥のしぶき: 大きなものは尾を引いてちぎれ、細かなものがいびつに散る。m は goo の材質
static func goo(p: Planet, dir: Vector3, form := "", gloss := 1.0) -> ShaderMaterial: var m := Shape.shader("muck", {"ground": Beasts.ground(), "gloss": gloss}); Beasts.dye(m, p, dir, form); return m
static func splat(to: Node3D, m: Material, at: Vector3, n: int, speed: float, size: float, sec := 1.6) -> void:
	var up := at.normalized()
	for part in 2:
		var s := CPUParticles3D.new(); s.mesh = Fx._keep("drop", _drop) if part == 0 else Fx._keep("speck", _speck); s.material_override = m; s.amount = maxi(3, n / 3) if part == 0 else n; s.one_shot = true; s.explosiveness = .8; s.lifetime = sec; s.local_coords = true; s.particle_flag_align_y = true; s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		s.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE; s.emission_sphere_radius = size * 4; s.direction = up; s.spread = 75; s.gravity = -up * speed * 1.2; s.initial_velocity_min = speed * .3; s.initial_velocity_max = speed; s.scale_amount_min = size * (.45 if part == 0 else .06); s.scale_amount_max = size * (1.35 if part == 0 else .5)
		s.position = at; to.add_child(s); s.emitting = true; s.create_tween().tween_callback(s.queue_free).set_delay(sec + .3)
# 泥の跡: at のまわり r に、つぶれた泥が残り、しばらくして乾いて消える。草は下に押される
static func smear(p: Planet, m: ShaderMaterial, at: Vector3, r: Vector2, side: Vector3, n: int, size: float, wait := .7) -> void:
	var up := at.normalized(); var x := side.slide(up).normalized(); var z := x.cross(up); var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = Fx._keep("speck", _speck); mm.instance_count = n
	for i in n:
		var d := (at + x * randf_range(-r.x, r.x) + z * randf_range(-r.y, r.y)).normalized(); var s := minf(_some(size), size * 1.3); mm.set_instance_transform(i, Transform3D(Fx.toward(p.normal_at(d)) * Basis(Vector3.UP, randf() * TAU) * Basis.from_scale(Vector3(s, s * .14, s * randf_range(.6, 1.2))), d * (p.R + p.ground(d))))
	var q := MultiMeshInstance3D.new(); var own: ShaderMaterial = m.duplicate(); q.multimesh = mm; q.material_override = own; own.set_shader_parameter("flat_", true); own.set_shader_parameter("show", 0.0); p.add_child(q); var grow := func(k: float) -> void: own.set_shader_parameter("show", k)
	var t := q.create_tween(); t.tween_interval(wait); t.tween_method(grow, 0.0, 1.0, .18); t.tween_interval(12); t.tween_method(grow, 1.0, 0.0, 2.5); t.tween_callback(q.queue_free)
static func _drop() -> Mesh: return _lathe([[Vector2(0, .6), Vector2(.36, .42), Vector2(.48, .12), Vector2(.30, -.25), Vector2(.13, -.6), Vector2(.05, -.95), Vector2(0, -1.15)], [Vector2(0, -1.28), Vector2(.10, -1.42), Vector2(0, -1.58)], [Vector2(0, -1.78), Vector2(.06, -1.86), Vector2(0, -1.95)]])
static func _speck() -> Mesh: return _lathe([[Vector2(0, .48), Vector2(.34, .33), Vector2(.52, .02), Vector2(.36, -.30), Vector2(0, -.45)]])
static func _lathe(parts: Array) -> Mesh:   # 断面 (半径, 高さ) を、y 軸のまわりに回す
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); st.set_smooth_group(0); const N := 12
	for row: Array in parts:
		for k in row.size() - 1:
			for i in N:
				var f := func(q: Vector2, a: int) -> Vector3: return Vector3(q.x * cos(TAU * a / N), q.y, q.x * sin(TAU * a / N))
				var a: Vector3 = f.call(row[k], i); var b: Vector3 = f.call(row[k], i + 1); var c: Vector3 = f.call(row[k + 1], i); var d: Vector3 = f.call(row[k + 1], i + 1)
				for v: Vector3 in ([b, d, c] if row[k].x < .001 else [a, b, c, b, d, c] if row[k + 1].x > .001 else [a, b, c]): st.add_vertex(v)
	st.generate_normals(); st.index(); return st.commit()

# 地面 (dir) が割れて、まわりの板が外へ倒れる口。hole は中を通る体の半径
static func mouth(p: Planet, dir: Vector3, hole: float) -> Clods:
	var spots := []; var up := dir.normalized(); var x := Fx.toward(up).x
	for tier in 3:   # 内側ほど高く立ち上がり、外側は低く浮く
		var n: int = [12, 18, 24][tier]; var r: float = hole * [1.12, 1.75, 2.5][tier]; var tilt: float = [.95, .5, .2][tier]; var big: float = hole * [.62, .60, .55][tier]
		for i in n:
			var out := x.rotated(up, TAU * (i + randf() * .6) / n); var q := r * randf_range(.92, 1.1); var d := (up * p.R + out * q).normalized(); var s := _some(big)
			var b := (Basis(out.cross(up), tilt * randf_range(.7, 1.25)) * Basis(up.cross(-out), up, -out)).rotated(up, 0) * Basis(Vector3.UP, randf() * TAU)
			spots.append([Transform3D(b * Basis.from_scale(Vector3(s, s * randf_range(.7, 1.15), s * randf_range(.7, 1.1))), d * (p.R + p.ground(d)) + up * hole * [.30, .08, -.06][tier]), tier * .16 + randf() * .10])
	var c := Clods.new(spots); Beasts.dye(c._m, p, up); p.add_child(c); return c

# a から b まで、地中を進むものの上で盛り上がる土の筋。進む割合 (0〜1) を open に渡す
static func ridge(p: Planet, a: Vector3, b: Vector3, wide: float) -> Clods:
	var spots := []; var far := a.angle_to(b) * p.R; var n := clampi(int(far / wide * 3.4), 6, 120); var side := a.cross(b).normalized()
	for i in n:
		var k := (i + .5) / n; var d := a.slerp(b, k); d = (d + side * randf_range(-.55, .55) * wide / p.R).normalized(); var s := _some(wide * .42)
		spots.append([Transform3D(Fx.toward(d) * Basis(Vector3(randf() - .5, 0, randf() - .5).normalized(), randf_range(.1, .5)) * Basis(Vector3.UP, randf() * TAU) * Basis.from_scale(Vector3(s, s * randf_range(.7, 1.1), s * randf_range(.7, 1.1))), d * (p.R + p.ground(d))), k])
	var c := Clods.new(spots); Beasts.dye(c._m, p, a); c._m.set_shader_parameter("last", .9); p.add_child(c); return c

# m のまわりを、from から一回りする土の筋
static func ring(p: Planet, m: Vector3, from: Vector3, wide: float) -> Clods:
	var spots := []; var n := clampi(int(TAU * from.angle_to(m) * p.R / wide * 3.2), 12, 120)
	for i in n:
		var k := (i + .5) / n; var d := m.slerp(from, randf_range(.88, 1.12)).rotated(m, TAU * k).normalized(); var s := _some(wide * .46)
		spots.append([Transform3D(Fx.toward(d) * Basis(Vector3(randf() - .5, 0, randf() - .5).normalized(), randf_range(.1, .6)) * Basis(Vector3.UP, randf() * TAU) * Basis.from_scale(Vector3(s, s * randf_range(.7, 1.1), s * randf_range(.7, 1.1))), d * (p.R + p.ground(d))), k * .86])
	var c := Clods.new(spots); Beasts.dye(c._m, p, m); p.add_child(c); return c

# 描き方の支度に置く、割れて起き上がる塊と飛ぶ土くれ、muddy なら飛ぶ泥と残る泥の跡 (monsters.gd の steps)。使う時と同じ形で一つずつ。土煙は、一撃の支度 (Assault.warm) が描く
static func sample(muddy: bool) -> Node3D:
	var out := Node3D.new(); var c := Clods.new([[Transform3D(), 0.0]]); c.open(1); out.add_child(c); out.add_child(Prewarm.grain(Fx._keep("crumb", _crumb), Shape.shader("clod", {"ground": Beasts.ground(), "fly": true})))
	if not muddy: return out
	var m := Shape.shader("muck", {"ground": Beasts.ground()}); var mark := Heap.new(Fx._keep("speck", _speck), 1); mark.put(mark.take(AABB()), Transform3D()); mark.material_override = m; mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; out.add_child(mark)
	for q in [["speck", _speck], ["drop", _drop]]: out.add_child(Prewarm.grain(Fx._keep(q[0], q[1]), m))
	return out

# 立ちのぼる土煙。emitting で出し入れする。山の一撃と同じ、焼いた絵の板を少しだけ (Assault._haze)。目の前に来た板は描かない。日を背にすると黒い煙に見えるので、明るい土の色へ寄せる
static func plume(r: float, col := Color(.46, .38, .29)) -> CPUParticles3D:
	var s := CPUParticles3D.new(); var q := QuadMesh.new(); q.size = Vector2(1.7, 1.0); q.center_offset.y = .2; q.material = Assault._haze(col.lerp(Color(.66, .50, .33), .6)); s.mesh = q; s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; s.amount = 16; s.lifetime = 2.2; s.local_coords = true
	s.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING; s.emission_ring_axis = Vector3.UP; s.emission_ring_radius = r * 1.7; s.emission_ring_inner_radius = r * .8; s.emission_ring_height = r * .2; s.direction = Vector3.UP; s.spread = 55; s.gravity = Vector3.ZERO
	s.initial_velocity_min = r * .35; s.initial_velocity_max = r * 1.5; s.damping_min = r * .25; s.damping_max = r * .5; s.scale_amount_min = r * 1.3; s.scale_amount_max = r * 2.6; s.angle_min = -24; s.angle_max = 24; s.anim_offset_max = 1
	var c := Gradient.new(); c.colors = [Color(1, 1, 1, 0), Color(1, 1, 1, .85), Color(1, 1, 1, 0)]; c.offsets = [0.0, .15, 1.0]; s.color_ramp = c; return s
