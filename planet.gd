class_name Planet extends Node3D
# キューブ球の四分木LOD地形。高さは height() が唯一の正で、当たり判定も同じ関数を使う。
const RES := 24
const W := RES + 3
const MAX_PENDING := 20
const AXES := [Vector3.RIGHT, Vector3.LEFT, Vector3.UP, Vector3.DOWN, Vector3.BACK, Vector3.FORWARD]
static var indices := PackedInt32Array()
static var detail_tex: ImageTexture

var d: Dictionary
var R: float
var amp: float
var sea: float
var landable: bool
var max_depth := 0
var sys_id := 0
var collected: Dictionary
var crystals := {}      # id -> Node3D
var chunks := {}        # Vector4i(face, depth, x, y) -> Dictionary
var pending := {}       # key -> task id
var done := []
var mutex := Mutex.new()
var shown := {}
var next_shown := {}
var frame := 0
var n_cont := FastNoiseLite.new()
var n_mtn := FastNoiseLite.new()
var n_det := FastNoiseLite.new()
var n_crater := FastNoiseLite.new()
var mat: ShaderMaterial
var atmo_mat: ShaderMaterial
var ruin: Node3D
var tree_mesh: Mesh
var rock_mesh: Mesh
var grass_mesh: Mesh
var crystal_mesh: Mesh

static func shader(n: String, params := {}) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/%s.gdshader" % n)
	for k in params:
		m.set_shader_parameter(k, params[k])
	return m

static func v3(c: Color) -> Vector3:
	return Vector3(c.r, c.g, c.b)

func sphere(radius: float, m: Material, seg := 128) -> MeshInstance3D:
	var s := SphereMesh.new()
	s.radius = radius; s.height = radius * 2; s.radial_segments = seg; s.rings = seg / 2
	var mi := MeshInstance3D.new()
	mi.mesh = s; mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi

func setup(body: Dictionary, sys: int, taken: Dictionary) -> void:
	d = body; R = d.R; sys_id = sys; collected = taken
	position = d.pos
	landable = d.type in Galaxy.LANDABLE
	sea = d.get("sea", -1e9)
	amp = R * .085
	var sun: Vector3 = -d.pos.normalized()
	if d.type == "hole":
		sphere(R, _flat(Color.BLACK))
		var disk := MeshInstance3D.new()
		disk.mesh = PlaneMesh.new(); disk.mesh.size = Vector2.ONE
		disk.material_override = shader("disk"); disk.scale = Vector3.ONE * R * 9
		disk.rotation = Vector3(.25, 0, .15)
		add_child(disk)
		var halo := MeshInstance3D.new()
		halo.mesh = QuadMesh.new(); halo.scale = Vector3.ONE * R * 6
		halo.material_override = shader("glow", {"col": Vector3(1, .5, .2), "inner": .34})
		add_child(halo)
		return
	if d.type == "gas":
		sphere(R, shader("gas", {"ca": v3(d.cols[0]), "cb": v3(d.cols[1]), "cc": v3(d.cols[2]), "seed": float(d.seed % 100)}))
		if d.ring:
			var ring := MeshInstance3D.new()
			ring.mesh = PlaneMesh.new(); ring.mesh.size = Vector2.ONE
			ring.scale = Vector3.ONE * R * 5
			ring.rotation = Vector3(.35, 0, .2)
			ring.material_override = shader("ring", {"col": v3(d.cols[2].lerp(d.cols[0], .4)), "seed": float(d.seed % 77), "sun": sun})
			add_child(ring)
		_atmosphere(sun)
		return
	_noise(n_cont, 1.3 / R, 4, d.seed)
	_noise(n_mtn, 5.0 / R, 5, d.seed + 1)
	n_mtn.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	_noise(n_det, .02, 3, d.seed + 2)
	n_crater.noise_type = FastNoiseLite.TYPE_CELLULAR
	n_crater.seed = d.seed; n_crater.frequency = 7.0 / R
	n_crater.fractal_type = FastNoiseLite.FRACTAL_NONE
	n_crater.cellular_return_type = FastNoiseLite.RETURN_DISTANCE
	max_depth = int(ceil(log(R * 1.57 / 36.0) / log(2.0)))
	if indices.is_empty():
		for j in W - 1:
			for i in W - 1:
				var a := j * W + i
				indices.append_array([a, a + W, a + 1, a + 1, a + W, a + W + 1])
		var tn := FastNoiseLite.new()
		tn.frequency = .02; tn.fractal_octaves = 5
		var img := tn.get_seamless_image(512, 512)
		img.generate_mipmaps()
		detail_tex = ImageTexture.create_from_image(img)
	mat = shader("terrain", {"c_low": v3(d.cols[0]), "c_mid": v3(d.cols[1]), "c_high": v3(d.cols[2]), "c_rock": v3(d.cols[3]),
		"R": R, "amp": amp, "sea": sea, "lava": 1.0 if d.type == "lava" else 0.0, "tex": detail_tex})
	if sea > -1e8:
		sphere(R + sea, shader("water", {"col": v3(d.water), "lava": 1.0 if d.type == "lava" else 0.0}), 256)
	if d.clouds > 0:
		var cl := sphere(R + amp * 1.9, shader("clouds", {"sun": sun, "cover": d.clouds, "seed": float(d.seed % 50), "tint": v3(d.atmo.lerp(Color.WHITE, .75))}), 96)
		cl.material_override.render_priority = 1  # 海(同じ中心の半透明)より後に描く
	if d.atmo != Color.BLACK:
		_atmosphere(sun)
	_make_props()
	for f in 6:
		var k := Vector4i(f, 0, 0, 0)
		_install(k, _build(k))
	if d.ruin:
		_make_ruin()

func _flat(c: Color, emit := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c; m.roughness = .9
	if emit > 0:
		m.emission_enabled = true; m.emission = c; m.emission_energy_multiplier = emit
	elif c == Color.BLACK:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.disable_fog = true
	return m

func _noise(n: FastNoiseLite, freq: float, oct: int, s: int) -> void:
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = freq; n.fractal_octaves = oct; n.seed = s

func _atmosphere(sun: Vector3) -> void:
	atmo_mat = shader("atmosphere", {"col": v3(d.atmo), "sun": sun})
	atmo_mat.render_priority = 2
	sphere(R * 1.08, atmo_mat)

# --- 地形 ---
func height(dir: Vector3) -> float:
	var p := dir * R
	var c := n_cont.get_noise_3dv(p) + .06
	var h := c * 1.1 + maxf(0, c + .1) * maxf(0, n_mtn.get_noise_3dv(p) + .25) * 1.3
	if d.type == "barren":
		var q := n_crater.get_noise_3dv(p) + 1.0   # 中心で0
		h = h * .6 + .16 * smoothstep(.1, .38, q) - .1 * smoothstep(.38, .6, q)
	return h * amp + n_det.get_noise_3dv(p) * 4.0

func ground(dir: Vector3) -> float:
	return maxf(height(dir), sea)

func normal_at(dir: Vector3) -> Vector3:
	var t := dir.cross(Vector3.UP if absf(dir.y) < .9 else Vector3.RIGHT).normalized()
	var b := dir.cross(t)
	var e := 2.0 / R
	var p0 := dir * (R + height(dir))
	var d1 := (dir + t * e).normalized()
	var d2 := (dir + b * e).normalized()
	var n := (d1 * (R + height(d1)) - p0).cross(d2 * (R + height(d2)) - p0).normalized()
	return n if n.dot(dir) > 0 else -n

static func face_dir(face: int, a: float, b: float) -> Vector3:
	var n: Vector3 = AXES[face]
	var u := Vector3(n.y, n.z, n.x)
	return (n + u * tan(a * PI / 4) + n.cross(u) * tan(b * PI / 4)).normalized()

func _build(k: Vector4i) -> Dictionary:
	var step := 2.0 / (1 << k.y)
	var a0 := -1.0 + k.z * step
	var b0 := -1.0 + k.w * step
	var pts := PackedVector3Array(); pts.resize(W * W)
	for j in W:
		for i in W:
			var dir := face_dir(k.x, a0 + (i - 1) * step / RES, b0 + (j - 1) * step / RES)
			pts[j * W + i] = dir * (R + height(dir))
	var verts := PackedVector3Array(); verts.resize(W * W)
	var norms := PackedVector3Array(); norms.resize(W * W)
	var skirt := 1.0 - step * .03
	for j in W:
		for i in W:
			# 外周は端の頂点を下げたスカート(LOD境界の隙間隠し)
			var ci := clampi(i, 1, W - 2)
			var cj := clampi(j, 1, W - 2)
			var c := cj * W + ci
			verts[j * W + i] = pts[c] if ci == i and cj == j else pts[c] * skirt
			norms[j * W + i] = (pts[c + 1] - pts[c - 1]).cross(pts[c + W] - pts[c - W]).normalized()
	var out := {"center": pts[(W * W) / 2], "size": R * 1.57 / (1 << k.y), "v": verts, "n": norms}
	if k.y == max_depth - 2 or k.y == max_depth:
		_scatter(k, a0, b0, step, out)
	return out

func _scatter(k: Vector4i, a0: float, b0: float, step: float, out: Dictionary) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([d.seed, k])
	var fine := k.y == max_depth
	var kinds := ["grass"] if fine else ["tree", "rock", "crystal"]
	for kind in kinds:
		var list := []
		var n: int = {"grass": 70, "tree": 45, "rock": 14, "crystal": 2}[kind]
		if (kind == "tree" and d.tree < 0) or (kind == "grass" and not d.type in ["terra", "exotic"]):
			n = 0
		if kind == "tree" and d.type in ["desert", "ice"]:
			n = 8
		for i in n:
			var dir := face_dir(k.x, a0 + rng.randf() * step, b0 + rng.randf() * step)
			var yaw := rng.randf() * TAU
			var s := rng.randf_range(.6, 1.5)
			var h := height(dir)
			if h < sea + 2.5 or (kind in ["tree", "grass"] and h > amp * .55):
				continue
			if kind == "tree" and n_det.get_noise_3dv(dir * R * .25) < -.05:
				continue  # 森と草原の濃淡
			var nor := normal_at(dir)
			if nor.dot(dir) < .86:
				continue
			var up := nor if kind != "tree" else dir
			var x := up.cross(Vector3(.31, .8, .52)).normalized()
			var b := Basis(x, up, x.cross(up)) * Basis(Vector3.UP, yaw)
			list.append(Transform3D(b.scaled_local(Vector3.ONE * s), dir * (R + h - .15)))
		out[kind] = list

func _install(k: Vector4i, r: Dictionary) -> void:
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = r.v
	arr[Mesh.ARRAY_NORMAL] = r.n
	arr[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh; mi.material_override = mat; mi.visible = false
	if k.y < max_depth - 3:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	var c := {"mi": mi, "center": r.center, "size": r.size, "seen": frame, "props": null, "ids": []}
	if r.has("rock") or r.has("grass"):
		var root := Node3D.new()
		root.visible = false
		for kind in ["tree", "rock", "grass"]:
			if r.has(kind) and not r[kind].is_empty():
				var mm := MultiMesh.new()
				mm.transform_format = MultiMesh.TRANSFORM_3D
				mm.mesh = {"tree": tree_mesh, "rock": rock_mesh, "grass": grass_mesh}[kind]
				mm.instance_count = r[kind].size()
				for i in r[kind].size():
					mm.set_instance_transform(i, r[kind][i])
				var mmi := MultiMeshInstance3D.new()
				mmi.multimesh = mm
				if kind == "grass":
					mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				root.add_child(mmi)
		for i in r.get("crystal", []).size():
			var id := "%d:%d:%d:%d:%d:%d" % [sys_id, d.index, k.x, k.z, k.w, i]
			if collected.has(id):
				continue
			var cm := MeshInstance3D.new()
			cm.mesh = crystal_mesh; cm.transform = r.crystal[i]
			root.add_child(cm)
			crystals[id] = cm
			c.ids.append(id)
		add_child(root)
		c.props = root
	chunks[k] = c

func update_lod(cam: Vector3) -> void:
	if not landable:
		return
	frame += 1
	mutex.lock()
	var ready := done.slice(0, 5)
	done = done.slice(5)
	mutex.unlock()
	for r in ready:
		WorkerThreadPool.wait_for_task_completion(pending[r[0]])
		pending.erase(r[0])
		_install(r[0], r[1])
	next_shown = {}
	for f in 6:
		_visit(Vector4i(f, 0, 0, 0), cam)
	for n in shown:
		if not next_shown.has(n):
			n.visible = false
	for n in next_shown:
		n.visible = true
	shown = next_shown
	if frame % 60 == 0:
		for k in chunks.keys():
			var c: Dictionary = chunks[k]
			if k.y > 0 and frame - c.seen > 300:
				shown.erase(c.mi)
				c.mi.queue_free()
				if c.props:
					shown.erase(c.props)
					c.props.queue_free()
				for id in c.ids:
					crystals.erase(id)
				chunks.erase(k)

func _visit(k: Vector4i, cam: Vector3) -> void:
	var c: Dictionary = chunks[k]
	c.seen = frame
	if c.props:
		next_shown[c.props] = true
	if k.y < max_depth and cam.distance_to(c.center) < c.size * 1.9:
		var all := true
		var kids := []
		for i in 4:
			var q := Vector4i(k.x, k.y + 1, k.z * 2 + (i & 1), k.w * 2 + (i >> 1))
			kids.append(q)
			if chunks.has(q):
				chunks[q].seen = frame
			else:
				all = false
				if not pending.has(q) and pending.size() < MAX_PENDING:
					pending[q] = WorkerThreadPool.add_task(_job.bind(q))
		if all:
			for q in kids:
				_visit(q, cam)
			return
	next_shown[c.mi] = true

func _job(k: Vector4i) -> void:
	var r := _build(k)
	mutex.lock()
	done.append([k, r])
	mutex.unlock()

func _exit_tree() -> void:
	for k in pending:
		WorkerThreadPool.wait_for_task_completion(pending[k])
	pending.clear()

func collect(id: String) -> void:
	collected[id] = true
	crystals[id].queue_free()
	crystals.erase(id)
	for c in chunks.values():
		c.ids.erase(id)

# --- 小物メッシュ ---
static func merge(parts: Array) -> ArrayMesh:
	# parts: [[Mesh, Transform3D, Material], ...]
	var out := ArrayMesh.new()
	for p in parts:
		var st := SurfaceTool.new()
		st.append_from(p[0], 0, p[1])
		st.set_material(p[2])
		st.commit(out)
	return out

static func cyl(top: float, bottom: float, h: float, seg := 7) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = top; c.bottom_radius = bottom; c.height = h; c.radial_segments = seg; c.rings = 1
	return c

static func ball(r: float, h: float, seg := 9) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r; s.height = h; s.radial_segments = seg; s.rings = seg / 2
	return s

static func at(y: float, x := 0.0, z := 0.0) -> Transform3D:
	return Transform3D(Basis(), Vector3(x, y, z))

func _make_props() -> void:
	var leaf := _flat(d.leaf)
	var leaf2 := _flat(d.leaf.lightened(.12))
	var bark := _flat(Color(.27, .19, .13))
	match d.tree:
		0: tree_mesh = merge([[cyl(.15, .35, 3), at(1.5), bark], [cyl(.0, 2.4, 4), at(4), leaf], [cyl(.0, 1.9, 3.5), at(6.2), leaf2], [cyl(.0, 1.2, 3), at(8.2), leaf]])
		1: tree_mesh = merge([[cyl(.25, .5, 7), at(3.5), _flat(Color(.8, .75, .7))], [ball(3.4, 2.6, 14), at(7.2), leaf], [ball(1.4, 1.2), at(4.2, 1.2), leaf2], [cyl(.1, .15, 2), at(3.4, .8), bark]])
		2: tree_mesh = merge([[cyl(.22, .45, 5), at(2.5), bark], [ball(2.2, 3.6), at(6), leaf], [ball(1.6, 2.6), at(5.2, 1.6, .6), leaf2], [ball(1.5, 2.4), at(5.4, -1.3, -.9), leaf2]])
		3: tree_mesh = merge([[cyl(.35, .42, 4), at(2), leaf], [ball(.36, .7), at(4), leaf], [cyl(.24, .26, 1.6), at(2.7, .95), leaf2], [cyl(.22, .24, 1.1), at(2.2, -.85), leaf2]])
	rock_mesh = merge([[ball(1.4, 1.7, 7), at(.3), _flat(d.cols[3].lightened(.08))], [ball(.8, 1.1, 6), at(.1, 1.3, .5), _flat(d.cols[3])]])
	var g := _flat(d.cols[1].lerp(d.leaf, .4).lightened(.05))
	var blades := []
	for i in 7:
		var a := i * 2.4
		blades.append([cyl(0, .07, .8 + .1 * (i % 3), 3), Transform3D(Basis(Vector3(cos(a), 0, sin(a)), .35), Vector3(sin(a) * .3, .35, cos(a) * .3)), g])
	# 1マテリアルなので1サーフェスにまとめる
	var st := SurfaceTool.new()
	for b in blades:
		st.append_from(b[0], 0, b[1])
	st.set_material(g)
	grass_mesh = st.commit()
	var cr := _flat(Color(.15, .7, 1), 1.1)
	var parts := []
	for i in 4:
		var a := i * 1.9
		parts.append([cyl(0, .28, 1.9 - i * .3, 5), Transform3D(Basis(Vector3(cos(a), 0, sin(a)), .15 + i * .14), Vector3(sin(a) * .3 * i * .5, .7, cos(a) * .3 * i * .5)), cr])
	crystal_mesh = merge(parts)

func _make_ruin() -> void:
	# 水没しない場所まで決定的にずらす
	var dir: Vector3 = d.ruin_dir
	for i in 400:
		if height(dir) > sea + 5 and normal_at(dir).dot(dir) > .95:
			break
		dir = (dir + Vector3(sin(i * 1.7), cos(i * 2.3), sin(i * 3.1)) * .08).normalized()
	d.ruin_dir = dir
	var stone := _flat(Color(.1, .1, .13)); stone.metallic = .6; stone.roughness = .35
	var glow := _flat(Color(1, .72, .25), 4)
	var parts := []
	var slab := BoxMesh.new(); slab.size = Vector3(5, 50, 5)
	parts.append([slab, at(13), stone])
	var line := BoxMesh.new(); line.size = Vector3(.5, 34, 5.2)
	parts.append([line, at(19), glow])
	for i in 8:
		var a := i * TAU / 8
		var p := BoxMesh.new(); p.size = Vector3(2, 10 + 3 * (i % 3), 2)
		parts.append([p, at(3, cos(a) * 17, sin(a) * 17), stone])
		var q := BoxMesh.new(); q.size = Vector3(2.1, .4, 2.1)
		parts.append([q, at(5, cos(a) * 17, sin(a) * 17), glow])
	ruin = Node3D.new()
	var mi := MeshInstance3D.new()
	mi.mesh = merge(parts)
	ruin.add_child(mi)
	var beam := MeshInstance3D.new()
	beam.mesh = cyl(1.5, 1.5, 900, 12)
	beam.position.y = 480
	var bm := StandardMaterial3D.new()
	bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	bm.albedo_color = Color(1, .7, .3, .35); bm.disable_fog = true
	beam.material_override = bm
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ruin.add_child(beam)
	var x := dir.cross(Vector3(.3, .8, .5)).normalized()
	ruin.transform = Transform3D(Basis(x, dir, x.cross(dir)), dir * (R + height(dir)))
	add_child(ruin)
