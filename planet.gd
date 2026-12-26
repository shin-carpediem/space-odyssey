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
var tree_far: Mesh           # 遠くの木(板の少ない版)
var flower_mesh: Mesh
var crystal_mesh: Mesh
static var earth_mask := PackedByteArray()   # 360x180 の陸地マスク(Natural Earth, パブリックドメイン)
const CITY_R := 250.0
const EARTH_CITIES := [["東京", 35.7, 139.7], ["ニューヨーク", 41.0, -75.0], ["カイロ", 29.5, 31.0], ["パリ", 48.0, 2.5], ["リオデジャネイロ", -21.5, -44.5], ["シドニー", -33.0, 149.5]]
var cities: Array = []       # {c,t,b: 直交基底, h: 地面の高さ, name, root, solids, people, movers}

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
	amp = d.get("amp", R * .085)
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
	if d.get("map", false) and earth_mask.is_empty():
		earth_mask = FileAccess.get_file_as_bytes("res://earth.bin")
	if d.theme != "":
		_plan_cities()
	mat = shader("terrain", {"c_low": v3(d.cols[0]), "c_mid": v3(d.cols[1]), "c_high": v3(d.cols[2]), "c_rock": v3(d.cols[3]),
		"R": R, "amp": amp, "sea": sea, "lava": 1.0 if d.type == "lava" else 0.0, "tex": detail_tex})
	if not cities.is_empty():
		var th: Dictionary = Themes.INFO[d.theme]
		mat.set_shader_parameter("earth", 1.0 if d.get("map", false) else 0.0)
		mat.set_shader_parameter("city_n", cities.size())
		mat.set_shader_parameter("city_c", PackedVector3Array(cities.map(func(c): return c.c)))
		mat.set_shader_parameter("city_t", PackedVector3Array(cities.map(func(c): return c.t)))
		mat.set_shader_parameter("road", v3(th.road))
		mat.set_shader_parameter("road_line", v3(th.get("line", Color.BLACK)))
		mat.set_shader_parameter("road_glow", th.glow)
		mat.set_shader_parameter("lanes", 1.0 if d.theme in ["earth", "cyber", "future"] else 0.0)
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
	var h := _raw_height(dir)
	for c in cities:  # 都市の敷地は平らにならす
		var q: float = dir.distance_squared_to(c.c) * R * R
		if q < 184900.0:
			h = lerpf(c.h, h, smoothstep(CITY_R + 10, 430.0, sqrt(q)))
	return h

func _raw_height(dir: Vector3) -> float:
	var p := dir * R
	if d.get("map", false):
		var m := _land(dir) + n_mtn.get_noise_3dv(p * 1.6) * .06
		var inland := smoothstep(.5, 1.0, m)
		return ((m - .47) * .22 + inland * maxf(0, n_cont.get_noise_3dv(p * 2.0) + .05) * maxf(0, n_mtn.get_noise_3dv(p) + .35) * 1.5) * amp + n_det.get_noise_3dv(p) * 3.0
	var c := n_cont.get_noise_3dv(p) + .06
	var h := c * 1.1 + maxf(0, c + .1) * maxf(0, n_mtn.get_noise_3dv(p) + .25) * 1.3
	if d.type == "barren":
		var q := n_crater.get_noise_3dv(p) + 1.0   # 中心で0
		h = h * .6 + .16 * smoothstep(.1, .38, q) - .1 * smoothstep(.38, .6, q)
	return h * amp + n_det.get_noise_3dv(p) * 4.0

static func latlon(lat: float, lon: float) -> Vector3:
	var a := deg_to_rad(lat); var o := deg_to_rad(lon)
	return Vector3(cos(a) * cos(o), sin(a), -cos(a) * sin(o))

func _land(dir: Vector3) -> float:
	var u := fposmod(rad_to_deg(atan2(-dir.z, dir.x)) + 179.5, 360.0)
	var v := clampf(89.5 - rad_to_deg(asin(clampf(dir.y, -1, 1))), 0, 179)
	var x := int(u); var y := int(v)
	var x1 := (x + 1) % 360; var y1 := mini(y + 1, 179)
	return lerpf(lerpf(earth_mask[y * 360 + x], earth_mask[y * 360 + x1], u - x), lerpf(earth_mask[y1 * 360 + x], earth_mask[y1 * 360 + x1], u - x), v - y) / 255.0

# --- 都市 ---
func _plan_cities() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = d.seed + 77
	var earth: bool = d.get("map", false)
	var plan := []
	for i in (EARTH_CITIES.size() if earth else 4):
		var dir := Vector3.UP
		if earth:
			dir = latlon(EARTH_CITIES[i][1], EARTH_CITIES[i][2])
		else:
			for tries in 300:
				dir = Vector3(rng.randfn(), rng.randfn() * .7, rng.randfn()).normalized()
				var h := _raw_height(dir)
				# 最後の1都市以外は昼側に置く(惑星は自転しない)
				if h > sea + 6 and h < amp * .4 and (i == 3 or dir.dot(-d.pos.normalized()) > .25) and plan.all(func(o): return o.c.distance_to(dir) * R > 950):
					break
		var t := Vector3.UP.cross(dir).normalized()
		plan.append({"c": dir, "t": t, "b": t.cross(dir), "h": maxf(_raw_height(dir), maxf(sea, -amp) + 7), "root": null, "solids": [], "people": [], "movers": [],
			"name": EARTH_CITIES[i][0] if earth else Themes.INFO[d.theme].jp + " 第%d都市" % (i + 1)})
	cities = plan

func in_city(dir: Vector3, r := CITY_R + 15) -> bool:
	for c in cities:
		if dir.distance_to(c.c) * R < r: return true
	return false

# 都市中心の接平面座標(x,z)と高度から、惑星ローカルの姿勢を作る
func _on_city(c: Dictionary, x: float, z: float, alt := 0.0, yaw := 0.0) -> Transform3D:
	var dir: Vector3 = (c.c + (c.t * x + c.b * z) / R).normalized()
	var tx: Vector3 = c.t.slide(dir).normalized()
	return Transform3D(Basis(tx, dir, tx.cross(dir)) * Basis(Vector3.UP, yaw), dir * (R + c.h + alt))

func _build_cities() -> void:
	var plan := Themes.build(d.theme)
	var kinds := []
	for k in plan.kinds: kinds.append(merge(k[0]))
	var movers := []
	for m in plan.movers: movers.append(merge(m[0]))
	var person := Themes.person(d.theme)
	var street := Themes.street(d.theme)
	var rng := RandomNumberGenerator.new()
	for ci in cities.size():
		var c: Dictionary = cities[ci]
		rng.seed = d.seed + ci * 31
		var root := Node3D.new()
		var cen: Array = plan.centers[ci % plan.centers.size()]
		var cm := MeshInstance3D.new()
		cm.mesh = merge(cen[0]); cm.transform = _on_city(c, 0, 0)
		root.add_child(cm)
		if cen[1] > 0: c.solids.append([0.0, 0.0, float(cen[1]), float(cen[2])])
		var place := []
		for k in kinds: place.append([])
		for ix in range(-7, 8):
			for iz in range(-7, 8):
				var x := ix * Themes.CELL; var z := iz * Themes.CELL
				if maxi(absi(ix), absi(iz)) <= 1 or Vector2(x, z).length() > CITY_R - 18 or rng.randf() < .12: continue
				var k := rng.randi() % kinds.size()
				var sc := rng.randf_range(.85, 1.15)
				place[k].append(_on_city(c, x, z, 0, (rng.randi() % 4) * PI / 2).scaled_local(Vector3(1, sc, 1)))
				if plan.kinds[k][1] > 0: c.solids.append([x, z, float(plan.kinds[k][1]), plan.kinds[k][2] * sc])
		for k in kinds.size():
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = kinds[k]; mm.instance_count = place[k].size()
			for i in place[k].size(): mm.set_instance_transform(i, place[k][i])
			var mi := MultiMeshInstance3D.new()
			mi.multimesh = mm; root.add_child(mi)
		# 街灯など: 交差点の角
		var sp := MultiMesh.new()
		sp.transform_format = MultiMesh.TRANSFORM_3D
		sp.mesh = street
		var spots := []
		for ix in range(-7, 7):
			for iz in range(-7, 7):
				var x := (ix + .5) * Themes.CELL + 4.3; var z := (iz + .5) * Themes.CELL + 6.5
				if Vector2(x, z).length() < CITY_R - 14: spots.append(_on_city(c, x, z, 0, -PI / 2 if (ix + iz) % 2 else PI))
		sp.instance_count = spots.size()
		for i in spots.size(): sp.set_instance_transform(i, spots[i])
		var smi := MultiMeshInstance3D.new()
		smi.multimesh = sp; root.add_child(smi)
		for i in 26:
			var n := MeshInstance3D.new()
			n.mesh = person; root.add_child(n)
			c.people.append({"n": n, "x": (rng.randi_range(-4, 3) + .5) * Themes.CELL + rng.randf_range(-3, 3), "z": rng.randf_range(-110, 110), "len": rng.randf_range(8, 40), "ph": rng.randf() * TAU, "swap": rng.randf() < .5, "line": rng.randi()})
		for mk in movers.size():
			var m: Array = plan.movers[mk]
			for i in m[1]:
				var n := MeshInstance3D.new()
				n.mesh = movers[mk]; root.add_child(n)
				c.movers.append({"n": n, "r": rng.randf_range(m[2], m[3]), "alt": m[4] * rng.randf_range(.7, 1.3), "sp": m[5] * rng.randf_range(.7, 1.2) * (1 if rng.randf() < .5 else -1), "a": rng.randf() * TAU})
		add_child(root)
		c.root = root

func update_cities(cam: Vector3) -> void:
	if cities.is_empty() or cam.length() > R * 5: return
	if cities[0].root == null: _build_cities()
	var t := Time.get_ticks_msec() * .001
	for c in cities:
		var dist: float = cam.distance_to(c.c * (R + c.h))
		c.root.visible = dist < 9000
		if dist > 2200: continue
		for m in c.movers:
			var a: float = m.a + t * m.sp / m.r
			var x: float = cos(a) * m.r; var z: float = sin(a) * m.r
			var tr := _on_city(c, x, z, m.alt, -a + (PI if m.sp > 0 else 0.0))
			if m.alt == 0.0:  # 地上を行くものは起伏に沿わせる
				var dir := tr.origin.normalized()
				tr.origin = dir * (R + ground(dir))
			m.n.transform = tr
		if dist > 500: continue
		for p in c.people:
			var ph: float = t * 1.3 / p.len + p.ph
			var s: float = p.z + sin(ph) * p.len
			var fw := cos(ph) > 0
			var tr := _on_city(c, s if p.swap else p.x, p.x if p.swap else s, absf(sin(t * 6 + p.ph)) * .06, (-PI / 2 if fw else PI / 2) if p.swap else (PI if fw else 0.0))
			if tr.origin.distance_to(cam) < 4.5:  # 話せる距離ではこちらを向いて止まる
				var up := tr.origin.normalized()
				var to: Vector3 = (cam - p.n.position).slide(p.n.position.normalized())
				if p.has("stop") and to.length() > .3: p.n.basis = Basis.looking_at(to.normalized(), up)
				elif not p.has("stop"): p.n.transform = tr; p.stop = true
			else:
				p.erase("stop"); p.n.transform = tr

func near_person(pos: Vector3) -> Dictionary:
	for c in cities:
		if c.root == null or pos.distance_to(c.c * (R + c.h)) > 400: continue
		for p in c.people:
			if p.n.position.distance_to(pos) < 4: return p
	return {}

# 壁ぎわにいるとき、その建物を返す(像や塔など細いものは除く)
func near_building(pos: Vector3) -> Dictionary:
	for ci in cities.size():
		var c: Dictionary = cities[ci]
		var up := pos.normalized()
		if up.distance_to(c.c) * R > 300 or pos.length() - R - c.h > 3: continue
		var k: float = R / up.dot(c.c)
		var q := Vector2(up.dot(c.t) * k, up.dot(c.b) * k)
		for i in c.solids.size():
			var s: Array = c.solids[i]
			if s[2] > 4 and q.distance_to(Vector2(s[0], s[1])) < s[2] + 2.2:
				return {"city": c, "x": s[0], "z": s[1], "top": s[3], "big": s[2] > 12, "tall": s[3] > 25, "id": "b:%d:%d:%d:%d" % [sys_id, d.index, ci, i]}
	return {}

# 建物を円柱とみなして押し戻す。pos は惑星ローカル
func push_out(pos: Vector3, margin: float) -> Vector3:
	for c in cities:
		var up := pos.normalized()
		if up.distance_to(c.c) * R > 300: continue
		var k: float = R / up.dot(c.c)
		var x: float = up.dot(c.t) * k; var z: float = up.dot(c.b) * k
		var alt: float = pos.length() - R - c.h
		for s in c.solids:
			var dx: float = x - s[0]; var dz: float = z - s[1]
			var q := dx * dx + dz * dz
			var r: float = s[2] + margin
			if alt < s[3] and q < r * r:
				var l := maxf(sqrt(q), .01)
				var dir: Vector3 = (c.c + (c.t * (s[0] + dx / l * r) + c.b * (s[1] + dz / l * r)) / R).normalized()
				return dir * pos.length()
	return pos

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
	var kinds := ["grass", "flower"] if fine else ["tree", "rock", "crystal"]
	for kind in kinds:
		var list := []
		var n: int = {"grass": 230, "flower": 16, "tree": 60, "rock": 20, "crystal": 2}[kind]
		if (kind == "tree" and d.tree < 0) or (kind in ["grass", "flower"] and not d.type in ["terra", "exotic"]):
			n = 0
		if n > 0 and kind == "tree" and d.type in ["desert", "ice"]:
			n = 8
		for i in n:
			var dir := face_dir(k.x, a0 + rng.randf() * step, b0 + rng.randf() * step)
			var yaw := rng.randf() * TAU
			var s := rng.randf_range(.6, 1.5)
			if in_city(dir):
				continue
			var h := height(dir)
			if h < sea + 2.5 or (kind in ["tree", "grass", "flower"] and h > amp * .55):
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
		for kind in ["tree", "rock", "grass", "flower"]:
			if r.has(kind) and not r[kind].is_empty():
				var mm := MultiMesh.new()
				mm.transform_format = MultiMesh.TRANSFORM_3D
				mm.mesh = {"tree": tree_mesh, "rock": rock_mesh, "grass": grass_mesh, "flower": flower_mesh}[kind]
				mm.instance_count = r[kind].size()
				for i in r[kind].size():
					mm.set_instance_transform(i, r[kind][i])
				var mmi := MultiMeshInstance3D.new()
				mmi.multimesh = mm
				if kind in ["grass", "flower"]:
					mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				if kind == "tree" and tree_far:
					mmi.visibility_range_end = 190
					var fm := mm.duplicate()
					fm.mesh = tree_far
					var fi := MultiMeshInstance3D.new()
					fi.multimesh = fm; fi.visibility_range_begin = 190
					fi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					root.add_child(fi)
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
	update_cities(cam)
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
	# 同じマテリアルは1サーフェスにまとめる
	var by := {}
	for p in parts:
		if not by.has(p[2]):
			by[p[2]] = SurfaceTool.new()
			by[p[2]].set_material(p[2])
		by[p[2]].append_from(p[0], 0, p[1])
	var out := ArrayMesh.new()
	for st in by.values():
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
	var skin := func(c: Color, k: int) -> Material: return Themes.mat(c, 0, 0, .8, k)
	var leaf: Material = skin.call(d.leaf, 5); var leaf2: Material = skin.call(d.leaf.lightened(.12), 5)
	var bark: Material = skin.call(Color(.27, .19, .13), 6)
	match d.tree:
		0: tree_mesh = merge(Flora.conifer(d.leaf, d.seed)); tree_far = merge(Flora.conifer(d.leaf, d.seed, true))
		1:
			var gill := []
			for i in 28: gill.append([BoxMesh.new(), Transform3D(Basis(Vector3.UP, i * TAU / 28) * Basis.from_scale(Vector3(3, .32, .03)), Vector3(cos(i * TAU / 28) * 1.6, 7.02, -sin(i * TAU / 28) * 1.6)), skin.call(Color(.85, .78, .68), 9)])
			for i in gill: i[2] = gill[0][2]
			var spot: Material = skin.call(d.leaf.lightened(.5), 9)
			for i in 14: gill.append(Fauna._e(.3 + .15 * (i % 3), .1, .3 + .15 * (i % 3), cos(i * 2.4) * (.6 + i * .17), 8.42 - pow(.6 + i * .17, 2) * .085, sin(i * 2.4) * (.6 + i * .17), spot))
			tree_mesh = merge([Fauna._bone(Vector3(0, -.6, 0), Vector3(.15, 3.5, 0), .55, .36, skin.call(Color(.8, .75, .7), 6)), Fauna._bone(Vector3(.15, 3.4, 0), Vector3(0, 7.3, 0), .37, .3, skin.call(Color(.8, .75, .7), 6)), [cyl(.4, .9, .3, 20), at(4.9), leaf2], Fauna._e(3.4, 1.35, 3.4, 0, 7.1, 0, leaf), Fauna._e(1.4, .6, 1.4, 1.2, 4.2, 0, leaf2), Fauna._bone(Vector3(.2, 2.9, 0), Vector3(1.2, 4.2, 0), .14, .1, bark)] + gill)
		2: tree_mesh = merge(Flora.broad(d.leaf, d.seed)); tree_far = merge(Flora.broad(d.leaf, d.seed, true))
		4: tree_mesh = merge([[cyl(.2, .2, 5, 16), at(2.5), Themes.mat(Color(1, .95, .9), 0, 0, .25)], [ball(2, 4, 28), at(6), Themes.mat(d.leaf, 0, 0, .2)], [ball(1.3, 2.6, 22), at(4.6, 1.3), Themes.mat(Color(.45, .85, 1), 0, 0, .2)], [ball(1.1, 2.2, 22), at(4.8, -1.3, .4), Themes.mat(Color(1, .85, .3), 0, 0, .2)]])
		3:
			var ribs := []
			var th: Material = skin.call(Color(.85, .8, .6), 9)
			for c in [[0.0, .3, 4.0, .38], [.95, 1.9, 3.6, .24], [-.85, 1.6, 2.9, .22]]:
				ribs.append(Fauna._e(c[3], c[3], c[3], c[0], c[2], 0, leaf))
				ribs.append(Fauna._bone(Vector3(c[0], c[1] - .6, 0), Vector3(c[0], c[2], 0), c[3], c[3], leaf))
				if c[0] != 0: ribs.append(Fauna._bone(Vector3(0, c[1] - .2, 0), Vector3(c[0], c[1], 0), .2, .22, leaf2))
				for i in 10:
					var q: Vector3 = Vector3(cos(i * TAU / 10), 0, sin(i * TAU / 10)) * c[3]
					ribs.append(Fauna._bone(Vector3(c[0], c[1] - .3, 0) + q, Vector3(c[0], c[2], 0) + q, .05, .04, leaf2))
					for j in 6: ribs.append(Fauna._bone(Vector3(c[0], lerpf(c[1], c[2], j / 6.0), 0) + q, Vector3(c[0], lerpf(c[1], c[2], j / 6.0) + .05, 0) + q * 1.4, .008, .001, th))
			tree_mesh = merge(ribs)
	rock_mesh = Flora.rock(d.cols[3].lightened(.12), d.seed)
	grass_mesh = Flora.grass(d.cols[1].lerp(d.leaf, .35))
	flower_mesh = Flora.flower(Color.from_hsv(fposmod(d.seed * .37, 1), .55, .95))
	var g := Themes.glass(Color(.25, .8, 1, .62)); g.emission_energy_multiplier = .7
	var core := Themes.mat(Color(.5, .92, 1), 1.6)
	var parts := []
	for i in 7:
		var a := i * 1.9; var h := 1.9 - i * .2; var l := .1 + i * .1
		var dir := Vector3(sin(a) * sin(l), cos(l), cos(a) * sin(l))
		var o := Vector3(sin(a), 0, cos(a)) * .13 * minf(i, 2)
		parts.append_array([Fauna._bone(o - dir * .3, o + dir * h * .72, .2 - i * .015, .16 - i * .012, g), Fauna._bone(o + dir * h * .72, o + dir * h, .16 - i * .012, .005, g), Fauna._bone(o, o + dir * h * .65, .05, .03, core)])
	for p in parts: p[0].radial_segments = 6
	parts.append([ball(.5, .35, 9), at(-.02), Themes.mat(d.cols[3], 0, 0, .9, 7)])
	crystal_mesh = merge(parts)

func _make_ruin() -> void:
	# 水没しない場所まで決定的にずらす
	var dir: Vector3 = d.ruin_dir
	for i in 400:
		if height(dir) > sea + 5 and normal_at(dir).dot(dir) > .95 and not in_city(dir, 450):
			break
		dir = (dir + Vector3(sin(i * 1.7), cos(i * 2.3), sin(i * 3.1)) * .08).normalized()
	d.ruin_dir = dir
	var stone := Themes.mat(Color(.17, .17, .2), 0, .5, .4, 3)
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
