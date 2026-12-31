class_name Shattered
# 砕けた月 (Body.broken_moon)。大きく割れた月と、そこから星を巻いて伸びる、かけらの帯。どれも動かず、押し返さない
const DIST := 4.6        # 星の中心からの隔たり (星の半径の倍数)
const SIZE := .52
const FAR := 16000.0     # ここより遠くからは、かけらは点にもならないので描かない
const WIDE := 30000.0    # 月の塊と、水晶の柱も、ほかの星からは描かない

const FINE := 128        # 月の塊の網の細かさ
const SIDES := 5         # 割れ口の盛り上がり一つの面の数
static func _aside(rng: RandomNumberGenerator, n: Vector3) -> Vector3: return Vector3(rng.randfn(), rng.randfn(), rng.randfn()).slide(n).normalized()
# 割れた球。cuts は [外向きの面の向き, 中心からの割合]。面の外側を、割れ口まで削る。割れ口は、大小の平らな面が、ばらばらの傾きと高さで並ぶ
static func _chunk(cuts: Array, sd: int, seg: int, humps := 9) -> ArrayMesh: return _mesh(_chisel(_ball(seg), cuts, sd, seg, humps))
static func _ball(seg: int) -> Array:
	var src := SphereMesh.new(); src.radius = 1; src.height = 2; src.radial_segments = seg; src.rings = seg / 2; return src.get_mesh_arrays()
static func _mesh(a: Array) -> ArrayMesh: var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); return m
# 裏の糸も通る
static func _chisel(raw: Array, cuts: Array, sd: int, seg: int, humps: int) -> Array:
	var no := FastNoiseLite.new(); no.seed = sd; no.frequency = 1.7; no.fractal_octaves = 4; var rng := RandomNumberGenerator.new(); rng.seed = sd
	var v: PackedVector3Array = raw[Mesh.ARRAY_VERTEX]; var ix: PackedInt32Array = raw[Mesh.ARRAY_INDEX]
	var inner := PackedFloat32Array(); inner.resize(v.size())
	for i in v.size(): var d := v[i].normalized(); v[i] = d * (1.0 + no.get_noise_3dv(d * 1.5) * .03)
	var eye := Vector3.ZERO; for c: Array in cuts: var out_: Vector3 = c[0]; eye -= out_
	eye = eye.normalized() * .65   # 残る側の奥。ここから外へ延ばした線で削ると、割れ口の網目が片寄らず、筋が並ばない
	for c: Array in cuts:
		var n: Vector3 = c[0]; var hold: float = c[1]; var face := PackedVector3Array(); var deep := PackedFloat32Array()   # 面 face・P = deep
		for g in humps:   # 盛り上がり一つは、外へ下がる平らな面の重なり。いちばん内の面が効く
			var mid := _aside(rng, n) * sqrt(rng.randf()) * .95; var top := hold + rng.randf_range(-.04, .30)
			for k in SIDES:
				var off := _aside(rng, n) * rng.randf_range(.10, .34); var tilt := -off.normalized() * rng.randf_range(.25, 1.3) + _aside(rng, n) * .15
				face.append(n - tilt); deep.append(top - tilt.dot(mid + off * .5))
		var flat := n - _aside(rng, n) * .12; var low := hold - .14
		for i in v.size():
			var w := v[i] - eye; if w.dot(n) <= .001: continue
			var t := (low - flat.dot(eye)) / maxf(flat.dot(w), .001)
			for g in humps:   # いちばん外の盛り上がりが残る。どこもつながるので、裂け目や細い歯はできない
				var to := INF
				for k in range(g * SIDES, g * SIDES + SIDES): var lean := face[k].dot(w); if lean > .001: to = minf(to, (deep[k] - face[k].dot(eye)) / lean)
				if to < INF: t = maxf(t, to)
			if t < 1: v[i] = eye + w * maxf(t, .02); inner[i] = 1
	for turn in 2:   # 網目の刻みが、面の境に細かいひだを作る。割れ口の内だけ、隣とならす
		var was := v.duplicate()
		for i in range(seg + 1, v.size() - seg - 1):
			if inner[i - 1] + inner[i] + inner[i + 1] + inner[i - seg - 1] + inner[i + seg + 1] == 5: v[i] = (was[i] * 2 + was[i - 1] + was[i + 1] + was[i - seg - 1] + was[i + seg + 1]) / 6
	var at := PackedVector3Array(); var way := PackedVector3Array(); var tone := PackedColorArray(); at.resize(ix.size()); way.resize(ix.size()); tone.resize(ix.size())   # 面ごとに平らな陰影
	for i in range(0, ix.size(), 3):
		var a := v[ix[i]]; var b := v[ix[i + 1]]; var c := v[ix[i + 2]]; var n := (a - c).cross(a - b).normalized()
		for k in 3: var q := ix[i + k]; at[i + k] = v[q]; way[i + k] = n; tone[i + k] = Color(inner[q], 0, 0)
	var made := []; made.resize(Mesh.ARRAY_MAX); made[Mesh.ARRAY_VERTEX] = at; made[Mesh.ARRAY_NORMAL] = way; made[Mesh.ARRAY_COLOR] = tone; return made

# 月の塊。作るのに 60 ms ほどかかるので、形は裏の糸で作り、済んだら見せる。見えるのはエウロパの近くだけなので、始まりには間に合わなくてよい
class Chunk extends MeshInstance3D:
	var _job := -1; var _cuts: Array; var _raw: Array; var _seed := 0; var _shape: Array
	func begin_lump(cuts: Array, sd: int) -> void: _cuts = cuts; _seed = sd; _raw = Shattered._ball(FINE); _job = WorkerThreadPool.add_task(_shape_lump)
	func _shape_lump() -> void: _shape = Shattered._chisel(_raw, _cuts, _seed, FINE, 9)
	func _process(_dt: float) -> void: if WorkerThreadPool.is_task_completed(_job): _join_lump(); mesh = Shattered._mesh(_shape); _shape = []; _raw = []; set_process(false)
	func _join_lump() -> void: if _job >= 0: WorkerThreadPool.wait_for_task_completion(_job); _job = -1
	func _notification(what: int) -> void: if what == NOTIFICATION_PREDELETE: _join_lump()   # 置かれる前に消える時も、作り終わりを待つ

# 月の向き、帯が伸びていく向き、帯の面に立つ向き。月は、水晶の峰の土地 (Gem.CROWN) から見て、日と反対の空の中ほど。木星とは星をはさんで反対側。帯はそこから頭の上を越えていく
static func lane(sun: Vector3) -> Array:
	var up := Gem.CROWN; var away := -sun.slide(up).normalized(); var at := (up * .72 + away * .69).normalized(); var way := (up * .5 + up.cross(away) * .85).slide(at).normalized(); return [at, way, at.cross(way)]
static func build(p: Planet, sun: Vector3) -> void:
	var m := Shape.shader("moon", {"sun": sun, "crust": Vector3(.20, .25, .33), "core": Vector3(.50, .17, .05)}); var l := lane(sun); var at: Vector3 = l[0]; var way: Vector3 = l[1]; var flat: Vector3 = l[2]
	var rift := (way * .9 - at * .5 + flat * .25).normalized(); var big := p.R * SIZE
	for q in [[[[rift, .18]], Vector3.ZERO, Vector3.ZERO], [[[-rift, -.06], [(flat - way * .2).normalized(), .30]], rift * .74 - flat * .16, Vector3(.25, .32, -.16)], [[[-rift, -.06], [(-flat + way * .1).normalized(), .0]], rift * 1.02 - flat * .62, Vector3(-.45, .3, .3)]]:   # 割れた本体と、離れかけた二つ: [割れ口, ずれ, 傾き]
		var n := Chunk.new(); n.begin_lump(q[0], p.body.seed + 3); n.material_override = m; n.transform = Transform3D(Basis.from_euler(q[2]).scaled(Vector3.ONE * big), at * p.R * DIST + q[1] * big); n.visibility_range_end = WIDE; n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; p.add_child(n)
	var r := RandomNumberGenerator.new(); r.seed = p.body.seed + 77
	var spill := MultiMesh.new(); spill.transform_format = MultiMesh.TRANSFORM_3D; spill.mesh = _chunk([[Vector3(.6, .5, .62).normalized(), .25], [Vector3(-.5, .7, -.5).normalized(), .4]], 50, 14, 2); spill.instance_count = 46
	for i in spill.instance_count:   # 割れ目からこぼれ出たばかりの、大きなかけら。月のすぐそばに散り、帯へ続く
		var u := (i + r.randf()) / spill.instance_count; var s := big * lerpf(.20, .05, sqrt(u)) * r.randf_range(.6, 1.1); var off := rift * lerpf(.25, 2.3, u) + flat * r.randfn() * lerpf(.5, .42, u) - at * r.randf_range(-.1, .8)
		spill.set_instance_transform(i, Transform3D(Basis.from_euler(Vector3(r.randf(), r.randf(), r.randf()) * TAU).scaled(Vector3(1, r.randf_range(.5, .9), r.randf_range(.6, 1)) * s), at * p.R * DIST + off * big))
	var near := MultiMeshInstance3D.new(); near.multimesh = spill; near.material_override = m; near.visibility_range_end = FAR; near.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; p.add_child(near); r.seed = p.body.seed + 77
	for form in 3:   # かけら。月の近くは大きく混み、離れるほど小さくまばらに散る
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = _chunk([[Vector3(.6, .5, .62).normalized(), .35], [Vector3(-.5, .7, -.5).normalized(), .5]], 40 + form, 10, 2); mm.instance_count = 190
		for i in mm.instance_count:
			var u := pow((i + r.randf()) / mm.instance_count, 1.5); var a := .10 + u * 5.4; var s := p.R * lerpf(.085, .010, pow(u, .45)) * pow(r.randf(), 1.8) + p.R * .0035; var wide := lerpf(.10, .26, u) * p.R
			mm.set_instance_transform(i, Transform3D(Basis.from_euler(Vector3(r.randf(), r.randf(), r.randf()) * TAU).scaled(Vector3(1, r.randf_range(.5, 1), r.randf_range(.6, 1)) * s), (at * cos(a) + way * sin(a)) * (p.R * DIST + r.randfn() * wide) + flat * r.randfn() * wide * .55))
		var n := MultiMeshInstance3D.new(); n.multimesh = mm; n.material_override = m; n.visibility_range_end = FAR; n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; p.add_child(n)
