extends "res://tests/shot/polish.gd"
# 読み込みの画面とアイコンの元になる絵を、ゲームの岩・景色・草木から撮る。大陸の形を変えたら、もう一度動かす。まとめて動かすのは tests/shot/cover.sh
# KIND=view: 名のある滝のまわりを CAM=x,高さ,z,見る点x,y,z,画角;… (滝の座標。高さは地面から) で撮る。SUN=向き,高さ (度)、AT=滝の名
# KIND=rock: 岩の壁 (wall)、左に残る岩 (edge_黒・白)、草木 (leaf_黒・白)。黒と白の二枚から、tests/shot/cover.py が透ける所を求める。TALL=1 なら縦長、ICON=1 なら葉を大きく少なく
const HIGH := 9.0   # 画面の縦に入る岩の高さ (m)
const AWAY := 15.0   # カメラから岩の面まで
var r := RandomNumberGenerator.new(); var bump := FastNoiseLite.new()
var wide := 16.0; var line := PackedVector2Array(); var cells := []   # cells: {at 種, ring 縁の点, left 残る側か}

func run(stage: ShotStage) -> void:
	t = stage
	if t.arg("KIND", "view") == "rock": await rocks(); t.check(true, "岩を撮った"); return
	await super(stage)

func earth() -> void:
	var p := t.planet("地球"); var who := t.arg("AT", "エンジェルフォール"); var sun := t.arg("SUN", "40,50").split_floats(",")
	var n: Node3D = p.wonders.filter(func(q): return q.get_meta("name") == who)[0]; var up := n.basis.y; var k := 0
	if t.arg("PLAIN") == "": dress(p, n)
	for c in t.arg("CAM").split(";"):
		var v := c.split_floats(","); var az := deg_to_rad(v[7] if v.size() > 8 else sun[0]); var high := deg_to_rad(v[8] if v.size() > 8 else sun[1]); k += 1
		g.star.position = p.position + (n.basis.z.rotated(up, az) * cos(high) + up * sin(high)) * 60000
		var d: Vector3 = (n.transform * Vector3(v[0], 0, v[2])).normalized(); var eye: Vector3 = d * (p.R + p.ground(d) + v[1])
		await frame("view%d" % k, p, eye, (n.position + n.basis * Vector3(v[3], v[4], v[5]) - eye).normalized(), up, v[1], v[6])

# 絵のために、手前へ川と森を、奥へ形の違う断崖を足す。どれもゲームの水・木・岩。場所は滝の座標 (x, z)
const RIVER := [Vector2(4, 48), Vector2(-35, 80), Vector2(-75, 105), Vector2(-86, 130), Vector2(-70, 160), Vector2(-62, 178), Vector2(-85, 190), Vector2(-125, 212)]
func dress(p: Planet, n: Node3D) -> void:
	var on := func(q: Vector2, over: float) -> Vector3: var d: Vector3 = (n.transform * Vector3(q.x, 0, q.y)).normalized(); return d * (p.R + p.ground(d) + over)
	var curve := Curve2D.new()
	for i in RIVER.size(): var side: Vector2 = (RIVER[mini(i + 1, RIVER.size() - 1)] - RIVER[maxi(i - 1, 0)]) / 6; curve.add_point(RIVER[i], -side, side)
	var path := curve.tessellate_even_length(5, 3); var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var rows := []
	for i in path.size():
		var side := (path[mini(i + 1, path.size() - 1)] - path[maxi(i - 1, 0)]).normalized().orthogonal(); var w := lerpf(7, 8, i / float(path.size())) * (1 + .25 * sin(i * .7)); var mid: Vector3 = on.call(path[i], 0)
		rows.append([-1, -.5, 0, .5, 1].map(func(u): var q: Vector3 = on.call(path[i] + side * w * u, 0); return q.normalized() * (lerpf(q.length(), mid.length(), .6) + .9)))
	for i in rows.size() - 1: for j in 4:
		for v in [rows[i][j], rows[i + 1][j], rows[i + 1][j + 1], rows[i][j], rows[i + 1][j + 1], rows[i][j + 1]]: st.set_normal(v.normalized()); st.add_vertex(v)
	var river := MeshInstance3D.new(); river.mesh = st.commit(); var wet := ShaderMaterial.new(); wet.shader = Shader.new(); wet.shader.code = RUN; river.material_override = wet; p.add_child(river)
	# 滝の筋。もとの滝は細く、上半分が岩に紛れるので、断崖の面に沿う水の帯を重ねる
	var form := Falls.of(n.get_meta("name")); var a: float = form.chutes[0].x; var big := float(t.arg("FALL", "1")); st = SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); rows = []
	for i in 41:
		var y := lerpf(form.lip - 9, 4, i / 40.0); var q := form.heart + form._to(a) * (form.face(a, y) + 2.5); var w := lerpf(3.5, 7.5, i / 40.0) * big
		rows.append([Vector3(q.x - w, y, q.y), Vector3(q.x + w, y, q.y)])
	for i in 40: for v in [[i, 0], [i, 1], [i + 1, 1], [i, 0], [i + 1, 1], [i + 1, 0]]: st.set_uv(Vector2(v[1], v[0] / 40.0)); st.set_normal(Vector3.BACK); st.add_vertex(rows[v[0]][v[1]])
	var drop := MeshInstance3D.new(); drop.mesh = st.commit(); wet = ShaderMaterial.new(); wet.shader = Shader.new(); wet.shader.code = DROP; drop.material_override = wet; n.add_child(drop)
	r.seed = 3; var eye := t.arg("CAM").split_floats(",")
	var put := func(mesh: Mesh, q: Vector2, big: float) -> void:
		var at: Vector3 = on.call(q, -.15); var up := at.normalized(); var m := MeshInstance3D.new(); m.mesh = mesh; m.transform = Transform3D(Basis(Quaternion(Vector3.UP, up)) * Basis(Vector3.UP, r.randf() * TAU) * Basis.from_scale(Vector3.ONE * big), at); p.add_child(m)
	for i in 4200:
		var q := Vector2(r.randf_range(-210, 90), r.randf_range(12, 250)); var far := q.distance_to(curve.get_closest_point(q)); if far < 10 or q.distance_to(Vector2(4, 40)) < 24 or q.distance_to(Vector2(eye[0], eye[2])) < 34: continue
		if i % 3 == 0: put.call(p.tree_forms[0][i / 3 % p.tree_forms[0].size()], q, r.randf_range(.75, 1.25))
		elif far < 40: put.call(p.grass_mesh, q, r.randf_range(2.5, 5))
	for f in [[Vector3(790, -60, -330), Vector3(.42, 1.1, .5), .6], [Vector3(1180, -70, -560), Vector3(.9, 1.0, .7), .2], [Vector3(1240, -60, -1050), Vector3(.5, 1.75, .5), -.3]]:
		var m := MeshInstance3D.new(); m.mesh = n.mesh; m.transform = Transform3D(Basis(Vector3.UP, f[2]) * Basis.from_scale(f[1]), f[0]); n.add_child(m)
		for i in n.mesh.get_surface_count(): m.set_surface_override_material(i, n.get_surface_override_material(i))
const DROP := "shader_type spatial; render_mode cull_disabled,unshaded; float h(vec2 q){ return fract(sin(dot(q,vec2(12.9,78.2)))*43758.5); } float v(vec2 q){ vec2 i=floor(q),f=fract(q); f=f*f*(3.0-2.0*f); return mix(mix(h(i),h(i+vec2(1,0)),f.x),mix(h(i+vec2(0,1)),h(i+1.0),f.x),f.y); }
void fragment(){ float k=v(vec2(UV.x*9.0,UV.y*7.0))*0.6+v(vec2(UV.x*23.0,UV.y*19.0))*0.4; float e=min(UV.x,1.0-UV.x)*2.0; ALBEDO=mix(vec3(0.66,0.78,0.88),vec3(0.97,0.99,1.0),smoothstep(0.25,0.65,k)); ALPHA=smoothstep(0.0,0.55,e+(k-0.5)*0.7)*0.96; }"
const RUN := "shader_type spatial; render_mode cull_disabled; varying vec3 p; void vertex(){ p=VERTEX; } float h(vec2 q){ return fract(sin(dot(q,vec2(12.9,78.2)))*43758.5); } float v(vec2 q){ vec2 i=floor(q),f=fract(q); f=f*f*(3.0-2.0*f); return mix(mix(h(i),h(i+vec2(1,0)),f.x),mix(h(i+vec2(0,1)),h(i+1.0),f.x),f.y); }
void fragment(){ vec2 q=p.xz*0.35; float w=v(q)*0.6+v(q*3.1)*0.4; float f=pow(1.0-clamp(dot(NORMAL,VIEW),0.0,1.0),2.0); ALBEDO=mix(vec3(0.08,0.19,0.17),vec3(0.38,0.50,0.52),clamp(f*0.9+(w-0.5)*0.5,0.0,1.0))+smoothstep(0.58,0.8,w)*0.4; ROUGHNESS=0.25; SPECULAR=0.6; }"

# ---- 岩 ----
const S := 6.0   # 岩だけ大きく作って、離れて撮る。峰の岩の模様は、遠くから見るための細かさなので
func rocks() -> void:
	r.seed = int(t.arg("SEED", "4")); bump.seed = 9; bump.frequency = .5; bump.fractal_octaves = 4
	var size := t.root.get_visible_rect().size; wide = HIGH * size.x / size.y; var tall := t.arg("TALL") != ""; var icon := t.arg("ICON") != ""
	line = PackedVector2Array([Vector2(-.16, -.5), Vector2(.1, .5)] if not tall and not icon else [Vector2(-.24, -.5), Vector2(.14, .5)] if icon else [Vector2(-.42, -.5), Vector2(.24, .5)])   # 裂け目の下と上 (画面の幅と高さを1とした場所)
	var world := Node3D.new(); t.root.add_child(world); _split(1.5 if icon else (.95 if tall else 1.35))
	var env := Environment.new(); env.background_mode = Environment.BG_COLOR; env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color = Color(.55, .68, .9); env.ambient_light_energy = .8
	var we := WorldEnvironment.new(); we.environment = env; world.add_child(we)
	var sun := DirectionalLight3D.new(); sun.light_color = Color(1, .9, .74); sun.light_energy = 1.9; sun.shadow_enabled = true; sun.directional_shadow_max_distance = 40 * S; world.add_child(sun); sun.look_at_from_position(Vector3(9, 7, 6), Vector3.ZERO)   # 景色の側の、斜め上から
	RenderingServer.global_shader_parameter_set("air_sun", sun.basis.z); RenderingServer.global_shader_parameter_set("sky_up", Vector3.UP); RenderingServer.global_shader_parameter_set("haze_density", 0.0)
	var cam := Camera3D.new(); world.add_child(cam); cam.make_current()
	var all := _stone(world, func(_c): return true); var left := _stone(world, func(c): return c.left); var green := _green(world, 3.0 if icon else 1.0)
	# 壁は正面から。縁の形が、そのまま画面の場所になる
	left.visible = false; green.visible = false; cam.projection = Camera3D.PROJECTION_ORTHOGONAL; cam.size = HIGH * S; cam.position = Vector3(0, 0, AWAY * S)
	await t.frames(30); await t.shot("wall")
	# 残る岩は、右寄りから。割れた面の厚みが見える
	cam.position.x = wide * .42 * S; cam.projection = Camera3D.PROJECTION_FRUSTUM; cam.near = 1; cam.size = HIGH / AWAY; cam.frustum_offset = Vector2(-cam.position.x / AWAY / S, 0)
	for part in [["edge", left], ["leaf", green]]:
		for n in [all, left, green]: n.visible = n == part[1]
		for b in [["黒", Color.BLACK], ["白", Color.WHITE]]: env.background_color = b[1]; await t.frames(4); await t.shot(part[0] + "_" + b[0])
	var out := cells.filter(func(c): return not c.left).map(func(c): return Array(c.ring).map(func(q): return [snappedf(q.x / wide + .5, .001), snappedf(.5 - q.y / HIGH, .001)]))
	var crack := range(41).map(func(i): var q := warp((line[0] * 1.3).lerp(line[1] * 1.3, i / 40.0) * Vector2(wide, HIGH)); return [snappedf(q.x / wide + .5, .001), snappedf(.5 - q.y / HIGH, .001)])
	JavaScriptBridge.eval("console.log(%s)" % JSON.stringify("SHARDS " + JSON.stringify({"crack": crack, "stones": out})))

func warp(q: Vector2) -> Vector2: return q + Vector2(bump.get_noise_2d(q.x * 2.2, q.y * 2.2), bump.get_noise_2d(q.y * 2.2 + 70, q.x * 2.2)) * .42

# 岩を、割れる形に分ける。裂け目は、残る側と落ちる側の境
func _split(step: float) -> void:
	var half := Vector2(wide * .5 + 1.2, HIGH * .5 + 1.2); var sites := PackedVector2Array(); var y := -half.y; var odd := 0.0
	while y < half.y + step:
		var x := -half.x + odd * step * .6
		while x < half.x + step: sites.append(Vector2(x, y) + Vector2(r.randf_range(-.42, .42), r.randf_range(-.42, .42)) * step); x += step * r.randf_range(.75, 1.9)
		y += step * .95; odd = 1.0 - odd
	var a := line[0] * Vector2(wide, HIGH); var b := line[1] * Vector2(wide, HIGH)
	for s in sites:
		for left in [true, false]:   # 裂け目をまたぐ石は、そこで二つに割る
			var n := (b - a).normalized().orthogonal() * (1.0 if left else -1.0); var ring := _cut(PackedVector2Array([-half, Vector2(half.x, -half.y), half, Vector2(-half.x, half.y)]), a, n)
			for o in sites: if o != s: ring = _cut(ring, (s + o) * .5, (o - s).normalized())
			if ring.size() < 3: continue
			var fine := PackedVector2Array(); var at := Vector2.ZERO   # 縁を細かくして、ゆがめる。隣の石の縁も同じ点を通る
			for i in ring.size():
				var p := ring[i]; var q := ring[(i + 1) % ring.size()]; var m := maxi(1, int(p.distance_to(q) / .16)); at += p / ring.size()
				for j in m: fine.append(warp(p.lerp(q, j / float(m))))
			cells.append({"at": warp(at), "ring": fine, "left": left})

func _cut(ring: PackedVector2Array, mid: Vector2, n: Vector2) -> PackedVector2Array:   # mid を通り n を向く線の、手前だけを残す
	var out := PackedVector2Array()
	for i in ring.size():
		var p := ring[i]; var q := ring[(i + 1) % ring.size()]; var dp := (p - mid).dot(n); var dq := (q - mid).dot(n)
		if dp <= 0: out.append(p)
		if dp * dq < 0: out.append(p.lerp(q, dp / (dp - dq)))
	return out

# 石ごとに、傾いた割れ面をいくつか重ねて削り、縁を欠く。奥へ厚みを付ける
func _stone(to: Node3D, ok: Callable) -> MeshInstance3D:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var k := 0
	for c in cells:
		r.seed = 100 + k; k += 1
		var o: Vector2 = c.at; var faces := []; var deep := r.randf_range(0, .8)
		for i in 5: var a := r.randf() * TAU; faces.append([Vector2(cos(a), sin(a)) * r.randf_range(.05, .6), r.randf_range(.0, .26)])
		if not ok.call(c): continue
		var high := func(q: Vector2, e: float) -> float:
			var z := .55
			for f in faces: z = minf(z, .25 + f[1] + (q - o).dot(f[0]))
			z += bump.get_noise_2d(q.x * 3, q.y * 3) * .14 + absf(bump.get_noise_2d(q.x * 9 + 40, q.y * 9)) * .08
			return z - deep - .16 * pow(1.0 - e, 3.0)
		var ring: PackedVector2Array = c.ring; var m := ring.size(); const ROWS := 16; var at := []
		for i in ROWS + 1:
			var row := []
			for j in m: var s := i / float(ROWS); var q := o.lerp(ring[j], s); row.append(Vector3(q.x, q.y, high.call(q, minf(1, (1 - s) * 11))))
			at.append(row)
		st.set_smooth_group(0)
		for i in ROWS: for j in m:
			var l := (j + 1) % m
			for v in [at[i][j], at[i + 1][l], at[i + 1][j]] + ([at[i][j], at[i][l], at[i + 1][l]] if i else []): st.add_vertex(v)
		st.set_smooth_group(-1)
		for d in 8: for j in m:   # 割れた厚み
			var l := (j + 1) % m; var side := func(u: int, w: int) -> Vector3:
				var q: Vector3 = at[ROWS][u]; if w == 0: return q
				var z := q.z - w * .4; var n := Vector2(bump.get_noise_3d(q.x * 2, q.y * 2, z * 3), bump.get_noise_3d(q.y * 2, z * 3, q.x * 2)) * .28; return Vector3(q.x + n.x, q.y + n.y, z)
			for v in [side.call(j, d), side.call(l, d), side.call(l, d + 1), side.call(j, d), side.call(l, d + 1), side.call(j, d + 1)]: st.add_vertex(v)
	st.generate_normals(); var out := MeshInstance3D.new(); out.mesh = st.commit()
	var ma := Themes.mat(Color(.27, .255, .25), 0, 0, .95, 7)
	var skin := {"moss": 0.0, "crag": 1.0, "strata": 1.0, "ground": load("res://world/ground.png")}   # 名のある高い峰と同じ、割れた岩の肌
	for w in skin: ma.set_shader_parameter(w, skin[w])
	out.material_override = ma; out.scale = Vector3.ONE * S; to.add_child(out); return out

# ---- 草木 ----
const LEAF := "shader_type spatial; render_mode cull_disabled; varying vec3 col; void vertex(){ col=COLOR.rgb; }
void fragment(){ vec2 u=UV; float mid=smoothstep(0.045,0.0,abs(u.x)); float v=abs(fract((u.y*6.0-abs(u.x)*2.4))-0.5); float vein=max(mid,smoothstep(0.09,0.0,v)*0.55)*step(0.0,UV2.x);
ALBEDO=col*mix(0.82+0.3*abs(u.x),1.45,vein)*(FRONT_FACING?1.0:1.15); ROUGHNESS=0.48; SPECULAR=0.45; BACKLIGHT=col*0.45; }"
func _green(to: Node3D, big: float) -> MeshInstance3D:
	r.seed = 12; var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rim := []   # 裂け目に沿う縁の点。下から上へ
	for c in cells: if c.left: for q in c.ring: if cells.any(func(d): return not d.left and Array(d.ring).any(func(w): return w.distance_to(q) < .02)): rim.append(q)
	rim.sort_custom(func(a, b): return a.y < b.y)
	var edge := func(y: float) -> float:   # 縁のならした場所
		var sum := 0.0; var all := .0001
		for q in rim: var w := exp(-pow((q.y - y) / .45, 2)); sum += q.x * w; all += w
		return sum / all
	var z_at := func(q: Vector2) -> float: return .32 + bump.get_noise_2d(q.x * 3, q.y * 3) * .2
	var vines := int((44 if wide > HIGH * .9 else 30) / pow(big, 1.7))
	for i in vines:   # 下ほど多く、上へ行くほどまばら。縁から岩の上へ、左上へ広がる
		var k := i / float(vines); var y := lerpf(-HIGH * .56, HIGH * .36, pow(k, 1.3)); var q := Vector2(edge.call(y) + r.randf_range(-.6, .55), y)
		var a := r.randf_range(.9, 2.9); var n := int(r.randf_range(16, 40) * (1.1 - k * .45) / sqrt(big)); var was := Vector3(q.x, q.y, z_at.call(q))
		for j in n:
			a += r.randfn() * .22 + (1.25 - a) * .04; q += Vector2(cos(a), sin(a)) * .12 * sqrt(big); var rim_x: float = edge.call(q.y)
			if q.x > rim_x + .55: a = maxf(a, 1.5); q.x -= (q.x - rim_x - .55) * .5   # 岩の縁から、宙へは出すぎない
			var at := Vector3(q.x, q.y, z_at.call(q)); _stem(st, was, at, .018 * big * (1.15 - j / float(n))); was = at
			for s in 2 if r.randf() < .8 else 1:
				var b := a + (1.1 if s else -1.1) + r.randfn() * .5
				_leaf(st, at, Vector3(cos(b), sin(b), r.randf_range(.2, .9)).normalized(), r.randf_range(.15, .31) * big * (1.15 - .55 * j / n), Color.from_hsv(r.randf_range(.2, .33), r.randf_range(.55, .8), r.randf_range(.17, .42)))
			if r.randf() < (.045 if big < 2 else .06): _bloom(st, at + Vector3(0, 0, .12 * big), r.randf_range(.08, .16) * (big if big < 2 else big * .8), [Color(.93, .9, .84), Color(.88, .4, .3), Color(.93, .72, .25)][r.randi() % 3])
	if big < 2: for i in 420:   # 縁の下に茂る草
		var y := -HIGH * .58 + absf(r.randfn()) * 1.5; var q := Vector2(edge.call(y) + r.randf_range(-1.3, .15) * (1.0 - (y + HIGH * .58) / HIGH), y)
		_blade(st, Vector3(q.x, q.y, z_at.call(q) - .05), Vector3(r.randfn() * .2, r.randf_range(.3, .85), r.randf_range(0, .3)), Color.from_hsv(r.randf_range(.18, .28), r.randf_range(.5, .75), r.randf_range(.16, .36)))
	var out := MeshInstance3D.new(); st.generate_normals(); out.mesh = st.commit(); var ma := ShaderMaterial.new(); ma.shader = Shader.new(); ma.shader.code = LEAF; out.material_override = ma; out.scale = Vector3.ONE * S; to.add_child(out); return out

func _put(st: SurfaceTool, v: Vector3, c: Color, uv := Vector2.ZERO, vein := false) -> void:
	st.set_color(c); st.set_uv(uv); st.set_uv2(Vector2(1 if vein else -1, 0)); st.add_vertex(v)
func _stem(st: SurfaceTool, a: Vector3, b: Vector3, w: float) -> void:
	var s := (b - a).cross(Vector3.BACK).normalized() * w; var c := Color(.27, .25, .12)
	for v in [a - s, b - s, b + s, a - s, b + s, a + s]: _put(st, v, c)
func _blade(st: SurfaceTool, a: Vector3, tip: Vector3, c: Color) -> void:
	var s := Vector3(.018, 0, 0); var m := a + tip * .6 + Vector3(0, .05, 0)
	for v in [a - s, m - s * .7, m + s * .7, a - s, m + s * .7, a + s, m - s * .7, a + tip, m + s * .7]: _put(st, v, c)
# 一枚の葉。中の筋で折れ、先が垂れる
func _leaf(st: SurfaceTool, at: Vector3, d: Vector3, l: float, c: Color) -> void:
	var s := d.cross(Vector3(r.randfn() * .35, r.randfn() * .35, 1)).normalized(); var n := s.cross(d).normalized(); const N := 8
	var p := func(i: int, x: float) -> Vector3: var k := i / float(N); var w := .42 * pow(sin(PI * pow(k, .62)), .8) if i < N else 0.0; return at + d * l * k + s * l * w * x + n * l * (absf(x) * w * .45 - k * k * .28)
	for i in N: for x in [-1.0, 0.0]:
		for v in [[i, x], [i + 1, x], [i + 1, x + 1], [i, x], [i + 1, x + 1], [i, x + 1]]: _put(st, p.call(v[0], v[1]), c, Vector2(v[1], v[0] / float(N)), true)
func _bloom(st: SurfaceTool, at: Vector3, l: float, c: Color) -> void:
	var f := Basis.looking_at(-Vector3(r.randfn() * .35, r.randfn() * .35 + .2, 1).normalized()); var spin := r.randf()
	for i in 5:
		var a := (i + spin) * TAU / 5; var d := f * Vector3(cos(a), sin(a), .25); var s := f * Vector3(-sin(a), cos(a), 0)
		var q := [at, at + d * l * .55 - s * l * .42, at + d * l * 1.05 - s * l * .22, at + d * l * 1.05 + s * l * .22, at + d * l * .55 + s * l * .42]
		for j in 3: _put(st, q[0], c * .8); _put(st, q[j + 1], c); _put(st, q[j + 2], c)
	for i in 8: var a := i * TAU / 8; for v in [Vector3(0, 0, .09), Vector3(cos(a), sin(a), 0) * .2, Vector3(cos(a + TAU / 8), sin(a + TAU / 8), 0) * .2]: _put(st, at + f * (v * l + Vector3(0, 0, .04 * l)), Color(.9, .62, .12))
