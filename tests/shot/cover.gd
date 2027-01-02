extends "res://tests/shot/polish.gd"
# 読み込みの画面とアイコンの元になる絵を、ゲームの岩・木・空から撮る。まとめて動かすのは tests/shot/cover.sh
# 一度に、横 (wide)・縦 (tall)・アイコン (icon) の三組を撮る。ONLY=景色 か ONLY=岩 で片方だけ。重ねて軽い絵にするのは tests/shot/cover.py
# 景色: ゲームの土地には頼らず、海の上に、谷・川・森・断崖を撮る時だけ組む。大陸の形が変わっても同じ絵が撮れる
# 岩: 岩の壁 (wall)、割れ目からもれる光 (glow)、左に残る岩 (edge_黒・白)、草木 (leaf_黒・白)。黒と白の二枚から透ける所を求める。アイコンは、葉を大きく少なく
const HIGH := 9.0   # 画面の縦に入る岩の高さ (m)
const AWAY := 15.0   # カメラから岩の面まで
var r := RandomNumberGenerator.new(); var bump := FastNoiseLite.new()
var wide := 16.0; var line := PackedVector2Array(); var cells := []   # cells: {at 種, ring 縁の点, left 残る側か}

func run(stage: ShotStage) -> void:
	t = stage; var part := t.arg("ONLY", "")
	if part != "景色":
		for k in [["wide", 2400, 1350], ["tall", 1200, 2600], ["icon", 1536, 1536]]: await size(k[1], k[2]); await rocks(k[0])
	if part != "岩":
		await t.boot(false, false); g = t.g; g.hud.visible = false; g.monsters.wait = 1e9; g.fauna.wait = 1e9; g.set_process(false); await earth()
	t.check(true, "撮り終わり")

func size(w: int, h: int) -> void:
	print("SIZE:%dx%d" % [w, h])
	for i in 600:
		if Vector2i(t.root.get_visible_rect().size) == Vector2i(w, h): break
		await t.process_frame

# ---- 景色 ----   舞台の座標: 滝が x=0、断崖の面が z=0 のあたり、カメラは +z の側、高さ 0 が海面
const VIEWS := {"wide": [Vector3(-90, 72, 330), Vector3(-122, 46, 0), 60.0], "tall": [Vector3(-90, 72, 330), Vector3(-64, 46, 0), 82.0], "icon": [Vector3(-90, 72, 330), Vector3(-46, 74, 0), 46.0]}
const BROOK := [Vector2(4, 42), Vector2(38, 84), Vector2(14, 124), Vector2(-46, 146), Vector2(-70, 176), Vector2(-34, 204), Vector2(18, 224), Vector2(70, 262)]
var hills := FastNoiseLite.new(); var brook := Curve2D.new(); var mesa := Bluff.new()

# 硬い角で折れる、幅の不ぞろいな平らな面と、太い割れ目の断崖。高さで三つの段に分かれ、段の境もそろわない
class Bluff extends Cascade:
	var _flat := [[], [], []]; var _gash := []   # 段ごとの面 [始まり, 終わり, 出っぱり, 傾き] / 割れ目 [場所, 幅の半分, 深さ, 倒れ]
	func _init() -> void:
		var r := RandomNumberGenerator.new(); r.seed = 23
		for t in 3:
			var s := -380.0
			while s < 380: var w := r.randf_range(9, 20) if r.randf() < .4 else r.randf_range(26, 62); _flat[t].append([s, s + w, r.randf_range(-7, 7), r.randf_range(-.34, .34)]); s += w
		for s in [-205, -148, -118, -61, -31, 24, 47, 96, 163, 214]: _gash.append([s + r.randf_range(-7, 7), r.randf_range(1.8, 5.5), r.randf_range(9, 24), r.randf_range(-.1, .1)])
	func face(a: float, y: float) -> float:
		a = wrapf(a, -PI, PI); var s := a * span; var step := 20 * sin(floorf(s / 37) * 2.4) + .5 * (fposmod(s, 37) - 18); var t := 0 if y > 118 + step else 1 if y > 58 - step * .8 else 2
		var out: float = t * 6.5 + Cascade._noise(Vector3(s * .035, y * .03, 4)) * 3.0 - .04 * maxf(y, 0)
		for q in _flat[t]: if s >= q[0] and s < q[1]: out += q[2] + (s - (q[0] + q[1]) * .5) * q[3]
		for q in _gash: var far: float = absf(s - q[0] - y * q[3]) / q[1]; if far < 1: out -= q[2] * (1 - far * far)
		return edge(a) * .985 - 8 + out

func earth() -> void:
	var p := t.planet("地球")
	var d := find(p, func(q): return absf(q.y) < .6 and range(36).all(func(i): return p.height((q + q.cross(Vector3.UP).normalized().rotated(q, i * .7) * (.06 + .05 * (i % 4))).normalized()) < p.sea - 4))   # まわり 800 m が海の所
	var base := Basis(Quaternion(Vector3.UP, d)); g.star.position = p.position + base * Basis(Vector3.UP, deg_to_rad(100)) * Vector3(0, sin(deg_to_rad(20)), cos(deg_to_rad(20))) * 60000   # 右奥の低い日。崖の縁としぶきが光る
	for set_ in [["wide", 1600, 900], ["tall", 900, 1950], ["icon", 1024, 1024]]:
		if set_[0] != "tall":   # 横と縦は、同じ舞台
			var old := p.get_node_or_null("谷"); if old: old.free()
			var n := Node3D.new(); n.name = "谷"; n.transform = Transform3D(base, d * (p.R + p.sea)); p.add_child(n); dress(p, n, set_[0] == "icon")
		var v: Array = VIEWS[set_[0]]; var at: Node3D = p.get_node("谷"); await size(set_[1], set_[2]); await frame(set_[0] + "_view", p, at.transform * v[0], at.basis * (v[1] - v[0]), d, v[0].y, v[2])

func sag(q: Vector3) -> Vector3: return q - Vector3(0, (q.x * q.x + q.z * q.z) / 8000, 0)   # 星の丸み
func land(x: float, z: float) -> float:   # 谷底は平ら。両脇と断崖の根もとで上がる
	var side := smoothstep(70, 330, absf(x + 20)) * 46; var foot := smoothstep(70, 15, z) * 13 * smoothstep(14, 50, absf(x)); var far := Vector2(x, z).distance_to(brook.get_closest_point(Vector2(x, z)))
	return lerpf(.6, 5 + side * (.7 + .6 * hills.get_noise_2d(x, z)) + foot + 3 * hills.get_noise_2d(x * 3, z * 3), smoothstep(6, 26, far)) - smoothstep(500, 1100, Vector2(x, z).length()) * 60

func dress(p: Planet, n: Node3D, icon: bool) -> void:
	hills.seed = 5; hills.frequency = .008; r.seed = 3; brook.clear_points()
	for i in BROOK.size(): var turn: Vector2 = (BROOK[mini(i + 1, BROOK.size() - 1)] - BROOK[maxi(i - 1, 0)]) / 5; brook.add_point(BROOK[i], -turn, turn)
	# 断崖。上が平らで、細い滝が一筋落ちる形
	mesa.lip = 172; mesa.skirt = Vector2(64, 30); mesa.rim = [172, 177, 190, 203, 204, 196, 188, 182, 180, 180, 180, 180, 180]; mesa.heart.y = -150; mesa.span = 170; mesa.chutes = [Vector2(.01, .027)]; mesa.flank = Vector2(.6, 1.95); mesa.river = Vector2(10, 5)
	mesa.land = {"top": 5.0, "swell": 9.0, "back": 0.0, "side": 0.0, "stair": 7.0}; mesa.pool.y = 52; mesa.girth = Vector2(23, 1); mesa.rocks = []
	var wall := mesa.cliff(); var rock := _code(MESA, {"tex": Planet.detail_tex, "ground": load("res://world/ground.png")})
	for f in [[Vector3.ZERO, Vector3.ONE, 0.0], [Vector3(640, 20, -420), Vector3(.5, .95, .5), .6], [Vector3(1010, 30, -640), Vector3(.9, 1.0, .7), .2], [Vector3(930, 40, -1150), Vector3(.5, 1.7, .5), -.3]]:   # 奥へ、形の違う断崖を重ねる
		_show(n, wall, rock, Transform3D(Basis(Vector3.UP, f[2]) * Basis.from_scale(f[1]), sag(f[0])))
	# 地面。手前は細かく、奥は粗く
	for q in [[Rect2(-330, -40, 600, 380), 5.0, 0.0], [Rect2(-1200, -1500, 2600, 1840), 40.0, -3.0]]:
		var at := func(i: int, j: int) -> Array:
			var x: float = q[0].position.x + j * q[1]; var z: float = q[0].position.y + i * q[1]; var far := Vector2(x, z).distance_to(brook.get_closest_point(Vector2(x, z)))
			return [sag(Vector3(x, land(x, z) + q[2], z)), Color(0.0 if icon else smoothstep(15, 8, far), 0, 0), Vector2.ZERO, Vector2.ZERO]
		_show(n, Cascade.grid(int(q[0].size.x / q[1]), int(q[0].size.y / q[1]), at, false), _code(SOIL, {"tex": Planet.detail_tex}))
	if not icon:
		var path := brook.tessellate_even_length(5, 3); var rows := []
		for i in path.size():
			var side := (path[mini(i + 1, path.size() - 1)] - path[maxi(i - 1, 0)]).normalized().orthogonal() * (7.5 + 2 * sin(i * .55)); rows.append([path[i] - side, path[i] + side].map(func(q): return sag(Vector3(q.x, 1.7, q.y))))
		_show(n, _ribbon(rows), _code(RUN)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# 滝の筋と、根もとのしぶき
	var a: float = mesa.chutes[0].x; var rows := []; var big := 2.2 if icon else 1.3
	var out := 0.0
	for i in 41:   # 下ほど前へ。岩の出っぱりに、途中で隠れない
		var y := lerpf(mesa.lip - 2, 3, i / 40.0); var w := lerpf(3.5, 7.0, i / 40.0) * big; for k in 7: out = maxf(out, mesa.face(a + (k - 3) * w / 500, y) + 2.5)
		var q := mesa.heart + mesa._to(a) * out; rows.append([Vector3(q.x - w, y, q.y), Vector3(q.x + w, y, q.y)])
	_show(n, _ribbon(rows), _code(DROP)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(Lava.plume([Vector3(-9, 2, 30), Vector3(3, 2, 34), Vector3(14, 2, 30)], 4, [46.0, .6], .8))
	# 森。谷と、断崖の上の縁
	var wood := {}   # 網 -> 置き場所。同じ形の木を、まとめて描く
	var grow := func(mesh: Mesh, at: Vector3, big: float) -> void: wood.get_or_add(mesh, []).append(Transform3D(Basis(Vector3.UP, r.randf() * TAU) * Basis.from_scale(Vector3.ONE * big), at))
	var forms: Array = p.tree_forms[0]; var eye: Vector3 = VIEWS.wide[0]
	for i in 24000:
		var q := Vector2(r.randf_range(-300, 250), r.randf_range(6, 310)); var far := q.distance_to(brook.get_closest_point(q))
		if (far < 11 and not icon) or q.distance_to(Vector2(eye.x, eye.z)) < 40 or q.distance_to(Vector2(2, 28)) < 18 or hills.get_noise_2d(q.x * 2 + 500, q.y * 2) > .5: continue
		var at := sag(Vector3(q.x, land(q.x, q.y) - .2, q.y)); var form := i % forms.size()
		if i % 3: grow.call(p.tree_forms[0 if at.distance_to(eye) < 170 else 1][form], at, r.randf_range(.32, .62))
		elif far < 40: grow.call(p.grass_mesh, at, r.randf_range(1.5, 3))
	for i in 130:
		var b := r.randf_range(-1.0, 1.1); if absf(b - a) < .05: continue
		var q := mesa.heart + mesa._to(b) * (mesa.face(b, mesa.lip) - r.randf_range(5, 26)); grow.call(p.tree_forms[1][i % forms.size()], Vector3(q.x, mesa.summit(q) - .3, q.y), r.randf_range(.3, .55))
	for mesh in wood:
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = mesh == p.grass_mesh; mm.mesh = mesh; mm.instance_count = wood[mesh].size()
		for i in mm.instance_count: mm.set_instance_transform(i, wood[mesh][i]); if mm.use_colors: mm.set_instance_color(i, Color.WHITE)
		var m := MultiMeshInstance3D.new(); m.multimesh = mm; n.add_child(m)

func _code(text: String, more := {}) -> ShaderMaterial:
	var m := ShaderMaterial.new(); m.shader = Shader.new(); m.shader.code = text
	for k in more: m.set_shader_parameter(k, more[k])
	return m
func _show(to: Node3D, mesh: Mesh, skin: Material, at := Transform3D()) -> MeshInstance3D: var m := MeshInstance3D.new(); m.mesh = mesh; m.material_override = skin; m.transform = at; to.add_child(m); return m
func _ribbon(rows: Array) -> ArrayMesh:   # 左右の縁の点の列から帯を作る。UV.x は横、UV.y は流れに沿う
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var l := rows.size() - 1
	for i in l: for v in [[i, 0], [i, 1], [i + 1, 1], [i, 0], [i + 1, 1], [i + 1, 0]]: st.set_uv(Vector2(v[1], v[0] / float(l))); st.set_normal(Vector3.UP); st.add_vertex(rows[v[0]][v[1]])
	return st.commit()

# 計算は光の量で行い、最後に画面の色へ直す (shaders/screen.gdshaderinc)。遠いほど空の色に近づく
const AIR := "\nvec3 far_(vec3 c,float d,out vec3 glow){ float f=1.0-exp(-max(d-120.0,0.0)*0.0008); glow=vec3(0.74,0.77,0.80)*f; return pow(c,vec3(0.4545))*(1.0-f); }"
const MESA := "shader_type spatial; uniform sampler2D tex:repeat_enable,filter_linear_mipmap; uniform sampler2D ground:repeat_enable,filter_linear_mipmap_anisotropic; varying vec3 p; varying vec3 n; void vertex(){ p=VERTEX; n=NORMAL; }
float T(vec2 u){ return texture(tex,u).r; }" + AIR + "
void fragment(){ float s=atan(p.x,p.z+150.0)*172.0, y=p.y; float g=T(vec2(s,y)*0.006), f=T(vec2(s,y)*0.045+0.3);
float stain=T(vec2(s*0.011+g*0.3,y*0.006+f*0.05)), rust=T(vec2(s*0.009+0.6,y*0.0031+0.2)), bed=T(vec2(s*0.0008,y*0.021+g*0.25)); float joint=smoothstep(0.02,0.0,abs(T(vec2(s*0.013+y*0.002,y*0.005+0.4))-0.5)); float crack=texture(ground,vec2(s*0.9,y*0.35)*0.021).b*0.6+texture(ground,vec2(s,y*0.5)*0.09).b*0.4;
vec3 c=mix(vec3(0.20,0.135,0.085),vec3(0.42,0.30,0.20),smoothstep(0.3,0.7,g*0.5+f*0.5)); c=mix(c,vec3(0.40,0.17,0.07),0.55*smoothstep(0.5,0.68,rust)); c=mix(c,vec3(0.055,0.045,0.04),0.5*smoothstep(0.53,0.66,stain)); c=mix(c,vec3(0.52,0.43,0.32),0.45*smoothstep(0.46,0.34,stain));
c*=(0.86+0.28*smoothstep(0.35,0.65,bed))*(0.45+1.1*crack)*(1.0-0.6*joint); float top=smoothstep(0.5,0.75,n.y+(f-0.5)*0.5); c=mix(c,vec3(0.05,0.085,0.02)*(0.6+0.9*f),top);
vec3 flat_=normalize(cross(dFdx(p),dFdy(p))); if(dot(flat_,n)<0.0) flat_=-flat_; flat_=normalize(mix(n,flat_,0.5*(1.0-top))); NORMAL=normalize((VIEW_MATRIX*MODEL_MATRIX*vec4(flat_,0.0)).xyz);
vec3 glow; ALBEDO=far_(c,length(VERTEX),glow); EMISSION=glow+ALBEDO*vec3(1.0,0.66,0.36)*2.2*pow(clamp(dot(flat_,vec3(0.93,0.34,-0.16)),0.0,1.0),1.5); ROUGHNESS=0.95; SPECULAR=0.1; }"
const SOIL := "shader_type spatial; uniform sampler2D tex:repeat_enable,filter_linear_mipmap; varying vec3 p; varying float bank; void vertex(){ p=VERTEX; bank=COLOR.r; }" + AIR + "
void fragment(){ float g=texture(tex,p.xz*0.007).r, f=texture(tex,p.xz*0.06).r, k=texture(tex,p.xz*0.5).r; vec3 c=mix(vec3(0.020,0.040,0.009),vec3(0.062,0.084,0.022),f*0.6+k*0.4)*(0.6+0.8*g); c=mix(c,vec3(0.24,0.19,0.12)*(0.6+0.8*k),smoothstep(0.35,0.75,bank+(f-0.5)*0.6)); vec3 glow; ALBEDO=far_(c,length(VERTEX),glow); EMISSION=glow; ROUGHNESS=1.0; SPECULAR=0.0; }"
const WAVE := "float h(vec2 q){ return fract(sin(dot(q,vec2(12.9,78.2)))*43758.5); } float v(vec2 q){ vec2 i=floor(q),f=fract(q); f=f*f*(3.0-2.0*f); return mix(mix(h(i),h(i+vec2(1,0)),f.x),mix(h(i+vec2(0,1)),h(i+1.0),f.x),f.y); }"
const DROP := "shader_type spatial; render_mode cull_disabled,unshaded; " + WAVE + "
void fragment(){ float k=v(vec2(UV.x*9.0,UV.y*7.0))*0.6+v(vec2(UV.x*23.0,UV.y*19.0))*0.4; float e=min(UV.x,1.0-UV.x)*2.0; ALBEDO=mix(vec3(0.72,0.83,0.92),vec3(0.98,0.99,1.0),smoothstep(0.2,0.6,k)); ALPHA=smoothstep(0.0,0.55,e+(k-0.5)*0.7)*0.97; }"
const RUN := "shader_type spatial; render_mode cull_disabled; varying vec3 p; void vertex(){ p=VERTEX; } " + WAVE + "
void fragment(){ vec3 d=normalize((INV_VIEW_MATRIX*vec4(VIEW,0.0)).xyz), u=normalize(MODEL_NORMAL_MATRIX*vec3(0,1,0)); float f=pow(1.0-clamp(dot(d,u),0.0,1.0),3.0); float w=v(p.xz*vec2(0.9,0.25))*0.6+v(p.xz*vec2(2.6,0.9))*0.4, e=min(UV.x,1.0-UV.x)*2.0; vec3 c=mix(vec3(0.07,0.18,0.18),vec3(0.74,0.80,0.82),clamp(f*1.25+(w-0.5)*0.18,0.0,1.0)); ALBEDO=vec3(0.0); EMISSION=mix(c*1.15,c,smoothstep(0.0,0.3,e)); ROUGHNESS=1.0; SPECULAR=0.0; ALPHA=smoothstep(0.0,0.25,e); }"

# ---- 岩 ----
const S := 6.0   # 岩だけ大きく作って、離れて撮る。峰の岩の模様は、遠くから見るための細かさなので
func rocks(kind: String) -> void:
	r.seed = 4; cells = []; bump.seed = 9; bump.frequency = .5; bump.fractal_octaves = 4
	var size := t.root.get_visible_rect().size; wide = HIGH * size.x / size.y; var tall := kind == "tall"; var icon := kind == "icon"
	line = PackedVector2Array([Vector2(-.16, -.5), Vector2(.1, .5)] if not tall and not icon else [Vector2(-.34, -.5), Vector2(.24, .5)] if icon else [Vector2(-.42, -.5), Vector2(.24, .5)])   # 裂け目の下と上 (画面の幅と高さを1とした場所)
	var world := Node3D.new(); t.root.add_child(world); _split(1.5 if icon else (.95 if tall else 1.35))
	var env := Environment.new(); env.background_mode = Environment.BG_COLOR; env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color = Color(.62, .68, .8); env.ambient_light_energy = .22
	var we := WorldEnvironment.new(); we.environment = env; world.add_child(we)
	var sun := DirectionalLight3D.new(); sun.light_color = Color(1, .74, .46); sun.light_energy = 1.0; sun.shadow_enabled = true; sun.directional_shadow_max_distance = 40 * S; world.add_child(sun); sun.look_at_from_position(Vector3(9, 4, 1.3), Vector3.ZERO)   # 右奥の低い日。岩の面はほとんど照らさず、縁だけをかすめる
	var fill := DirectionalLight3D.new(); fill.light_color = Color(.72, .8, 1); fill.light_energy = .62; world.add_child(fill); fill.look_at_from_position(Vector3(-5, 7, 5), Vector3.ZERO)   # 空の明るさ。陰になった面にも、岩の肌が見える
	RenderingServer.global_shader_parameter_set("air_sun", sun.basis.z); RenderingServer.global_shader_parameter_set("sky_up", Vector3.UP); RenderingServer.global_shader_parameter_set("haze_density", 0.0)
	var cam := Camera3D.new(); world.add_child(cam); cam.make_current()
	var all := _stone(world, func(_c): return true); var left := _stone(world, func(c): return c.left); var green := _green(world, 2.8 if icon else 1.0)
	# 壁は正面から。縁の形が、そのまま画面の場所になる
	left.visible = false; green.visible = false; cam.projection = Camera3D.PROJECTION_ORTHOGONAL; cam.size = HIGH * S; cam.position = Vector3(0, 0, AWAY * S)
	await t.frames(30); await t.shot(kind + "_wall")
	# 割れ目の光。岩を暗くし、割れ目の中の灯りだけで照らす
	env.ambient_light_energy = 0; sun.visible = false; fill.visible = false; env.background_color = Color.BLACK; var light := _leak(world); await t.frames(20); await t.shot(kind + "_glow"); light.queue_free(); env.ambient_light_energy = .22; sun.visible = true; sun.light_energy = 2.4; fill.visible = true; sun.look_at_from_position(Vector3(9, 4, -1.2), Vector3.ZERO)
	# 残る岩は、右寄りから。割れた面の厚みが見える
	cam.position.x = wide * .42 * S; cam.projection = Camera3D.PROJECTION_FRUSTUM; cam.near = 1; cam.size = HIGH / AWAY; cam.frustum_offset = Vector2(-cam.position.x / AWAY / S, 0)
	for part in [["edge", left], ["leaf", green]]:
		for n in [all, left, green]: n.visible = n == part[1]
		if part[0] == "leaf": sun.look_at_from_position(Vector3(9, 6, 3), Vector3.ZERO); fill.light_energy = 1.0
		for b in [["黒", Color.BLACK], ["白", Color.WHITE]]: env.background_color = b[1]; await t.frames(4); await t.shot(kind + "_" + part[0] + "_" + b[0])
	var out := cells.filter(func(c): return not c.left).map(func(c): return Array(c.ring).map(func(q): return [snappedf(q.x / wide + .5, .001), snappedf(.5 - q.y / HIGH, .001)]))
	var crack := range(41).map(func(i): var q := warp((line[0] * 1.3).lerp(line[1] * 1.3, i / 40.0) * Vector2(wide, HIGH)); return [snappedf(q.x / wide + .5, .001), snappedf(.5 - q.y / HIGH, .001)])
	JavaScriptBridge.eval("console.log(%s)" % JSON.stringify("SHARDS " + kind + " " + JSON.stringify({"crack": crack, "stones": out})))
	world.free()

# 割れ目からもれる光。太い所と糸のような所があり、中ほどが明るい。右の細い割れ目は、遠いほど暗く、明るさもばらつく
func _leak(to: Node3D) -> Node3D:
	var all := Node3D.new(); to.add_child(all); r.seed = 21; var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var wave := FastNoiseLite.new(); wave.seed = 2; wave.frequency = 1.0
	var strip := func(pts: Array, width: Callable) -> void:   # width(i) -> (幅の半分, 明るさ)
		for i in pts.size() - 1:
			var u: Vector2 = width.call(i); var w: Vector2 = width.call(i + 1); var sa: Vector2 = (pts[i + 1] - pts[maxi(i - 1, 0)]).normalized().orthogonal() * u.x; var sb: Vector2 = (pts[mini(i + 2, pts.size() - 1)] - pts[i]).normalized().orthogonal() * w.x
			for q in [[pts[i] - sa, -1, u.y], [pts[i] + sa, 1, u.y], [pts[i + 1] + sb, 1, w.y], [pts[i] - sa, -1, u.y], [pts[i + 1] + sb, 1, w.y], [pts[i + 1] - sb, -1, w.y]]: st.set_uv(Vector2(q[1], q[2])); st.set_normal(Vector3.BACK); st.add_vertex(Vector3(q[0].x, q[0].y, .9) * S)
	var main := range(161).map(func(i): return warp((line[0] * 1.15).lerp(line[1] * 1.15, i / 160.0) * Vector2(wide, HIGH)))
	var thick := func(i: int) -> Vector2: var mid := pow(maxf(sin(PI * i / 160.0), 0), .8); var k := clampf(wave.get_noise_1d(i * .055) * 1.3 + .45, 0, 1); return Vector2(.010 + .085 * k * k * (.3 + .7 * mid), .25 + .75 * mid)
	strip.call(main, thick)
	for i in range(4, 160, 6):
		var w: Vector2 = thick.call(i); var l := OmniLight3D.new(); l.position = Vector3(main[i].x, main[i].y, .62) * S; l.light_color = Color(1, .72, .38); l.omni_range = 2.1 * S; l.omni_attenuation = 1.6; l.light_energy = 2.4 * w.y * (.55 + w.x * 8); all.add_child(l)   # 灯りは、場面で32個まで
	var near := cells.filter(func(c): return absf(c.at.x - main[clampi(int((c.at.y / HIGH / 1.15 + .5) * 160), 0, 160)].x) < (4.6 if not c.left else 1.5))
	for k in 30:
		var c: Dictionary = near[r.randi() % near.size()]; var n: int = c.ring.size(); var from := r.randi() % n; var m := r.randi_range(6, 20); var far := absf(c.at.x - main[clampi(int((c.at.y / HIGH / 1.15 + .5) * 160), 0, 160)].x)
		var lit := r.randf_range(.15, 1.0) * exp(-far * .42); var w := r.randf_range(.004, .018) * (1.5 - minf(far * .25, 1)); strip.call(range(m + 1).map(func(i): return c.ring[(from + i) % n]), func(i): var e := sin(PI * i / float(m)); return Vector2(w * e + .002, lit * e))
	_show(all, st.commit(), _code("shader_type spatial; render_mode unshaded,cull_disabled; void fragment(){ float e=1.0-abs(UV.x); ALBEDO=mix(vec3(0.95,0.48,0.14),vec3(1.0,0.97,0.84),smoothstep(0.15,0.8,e*UV.y*1.25))*(0.35+0.65*UV.y); ALPHA=smoothstep(0.0,0.35,e)*smoothstep(0.0,0.3,UV.y); }")); return all

func warp(q: Vector2) -> Vector2: return q + Vector2(bump.get_noise_2d(q.x * 2.2, q.y * 2.2), bump.get_noise_2d(q.y * 2.2 + 70, q.x * 2.2)) * .42

# 岩を、割れる形に分ける。裂け目は、残る側と落ちる側の境
func _split(step: float) -> void:
	var half := Vector2(wide * .5 + 1.2, HIGH * .5 + 1.2); var sites := PackedVector2Array(); var y := -half.y; var odd := 0.0
	while y < half.y + step:
		var x := -half.x + odd * step * .6
		while x < half.x + step: sites.append(Vector2(x, y) + Vector2(r.randf_range(-.42, .42), r.randf_range(-.42, .42)) * step); x += step * r.randf_range(.75, 1.9)
		y += step * .95; odd = 1.0 - odd
	for s in sites.duplicate():   # ところどころ、大きな石を抜き、小さな石を固める
		var k := r.randf()
		if k < .16: sites.remove_at(sites.find(s))
		elif k < .36: for i in 3: sites.append(s + Vector2(r.randf_range(-.5, .5), r.randf_range(-.5, .5)) * step)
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
func _stone(to: Node3D, ok: Callable) -> Node3D:
	var k := 0; var out := Node3D.new(); out.scale = Vector3.ONE * S; to.add_child(out); var ma := Themes.mat(Color(.27, .255, .25), 0, 0, .95, 7)
	var skin := {"moss": 0.0, "crag": 1.0, "strata": 1.0, "ground": load("res://world/ground.png")}   # 名のある高い峰と同じ、割れた岩の肌
	for w in skin: ma.set_shader_parameter(w, skin[w])
	for c in cells:
		r.seed = 100 + k; k += 1
		var o: Vector2 = c.at; var faces := []; var deep := r.randf_range(0, .8)
		for i in 5: var a := r.randf() * TAU; faces.append([Vector2(cos(a), sin(a)) * r.randf_range(.05, .6), r.randf_range(.0, .26)])
		if not ok.call(c): continue
		var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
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
		st.generate_normals(); _show(out, st.commit(), ma)   # 一つの網に当たる灯りは8つまでなので、石ごとに分ける
	return out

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
	var vines := 1 if big > 2 else 20 if wide > HIGH else 13
	for i in vines:   # 下ほど多く、上へ行くほどまばら。縁から岩の上へ、左上へ広がる
		var k := i / float(vines); var y := lerpf(-HIGH * .56, HIGH * .36, pow(k, 1.3)); var q := Vector2(edge.call(y) + r.randf_range(-.1, .6), y)
		var a := r.randf_range(.8, 1.9); var n := int(r.randf_range(16, 40) * (1.1 - k * .45) / sqrt(big)) if big < 2 else 21; var was := Vector3(q.x, q.y, z_at.call(q))
		for j in n:
			a += r.randfn() * .22 + (1.25 - a) * .04; q += Vector2(cos(a), sin(a)) * .12 * sqrt(big); var rim_x: float = edge.call(q.y)
			if q.x > rim_x + .55: a = maxf(a, 1.5); q.x -= (q.x - rim_x - .55) * .5   # 岩の縁から、宙へは出すぎない
			var at := Vector3(q.x, q.y, z_at.call(q)); _stem(st, was, at, .018 * big * (1.15 - j / float(n))); was = at
			for s in 2 if r.randf() < .8 else 1:
				var b := a + (1.1 if s else -1.1) + r.randfn() * .5
				_leaf(st, at, Vector3(cos(b), sin(b), r.randf_range(.2, .9)).normalized(), r.randf_range(.15, .31) * big * (1.15 - .55 * j / n), Color.from_hsv(r.randf_range(.2, .33), r.randf_range(.55, .8), r.randf_range(.17, .42)))
			if big > 2 and j == 12: _bloom(st, at + Vector3(.1, 0, .7), .36, Color(.97, .95, .9))   # アイコンの花は一つだけ
			if big < 2 and r.randf() < .016:   # 花は、ところどころに固まって咲く
				var hue: Color = Color(.95, .94, .9) if r.randf() < .72 else Color(.93, .55, .42)
				for c in r.randi_range(4, 8): _bloom(st, at + Vector3(r.randfn() * .13, r.randfn() * .13, r.randf_range(.08, .16)), .034 + .05 * pow(r.randf(), 1.5), hue.lightened(r.randf() * .2))
	if big < 2: for i in 200:   # 縁の下に茂る草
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
# 五枚の丸い花びら。中ほどがへこみ、先が反り、根もとほど濃い
func _bloom(st: SurfaceTool, at: Vector3, l: float, c: Color) -> void:
	var f := Basis.looking_at(-Vector3(r.randfn() * .55, r.randfn() * .45 + .2, 1).normalized()); var spin := r.randf(); var cup := r.randf_range(.15, .6); const N := 6; const W := 4
	for i in 5:
		var a := (i + spin) * TAU / 5 + r.randfn() * .07; var long := l * r.randf_range(.88, 1.1); var tone := r.randf_range(.86, 1.0)
		var p := func(u: int, w: int) -> Vector3: var k := u / float(N); var x := w / float(W) * 2 - 1; var b := .5 * pow(maxf(sin(PI * pow(k, .75) * .93), 0), .6) + .04; return at + f * (Basis(Vector3.BACK, a) * Vector3(long * k * (1 - .09 * x * x), long * b * x, long * (cup * k - .5 * cup * k * k * k + .16 * x * x * k)))
		for u in N: for w in W: for v in [[u, w], [u + 1, w], [u + 1, w + 1], [u, w], [u + 1, w + 1], [u, w + 1]]: var k: float = v[0] / float(N); _put(st, p.call(v[0], v[1]), (c * lerpf(.5, 1.0, smoothstep(0, .7, k)) * tone).clamp())
	for i in 9: var a := i * 2.4; var q := at + f * (Vector3(cos(a), sin(a), 0) * l * .035 * sqrt(i) + Vector3(0, 0, l * .16)); for v in [Vector3(-1, -.6, 0), Vector3(1, -.6, 0), Vector3(0, 1, .5)]: _put(st, q + f * v * l * .05, Color(.93, .66, .14))
