class_name Fall extends MultiMeshInstance3D
# 倒れた体が、塊に割れて崩れ落ちる。体の形に並んだ割れ石が、下から順に崩れ、地面に積もってしばらく残り、土に沈む。裾では土ぼこりが上がる。自分の節ばらけ方を持つ鉱脈蛇、遺構の番人、洞窟の主には使わない
const STAY := 4.0; const SINK := 1.6   # 積もってから沈みはじめるまでと、沈みきるまでの秒
const HIDE := .12                      # 倒れてから、体を割れ石に置きかえるまでの秒
var _p: Planet; var _at: PackedVector3Array = []; var _go: PackedVector3Array = []; var _turn: Array[Basis] = []; var _spin: PackedVector3Array = []; var _wait: PackedFloat32Array = []; var _low: PackedFloat32Array = []; var _size: PackedFloat32Array = []; var _down: PackedByteArray = []
var _t := 0.0; var _pull: float; var _n := 0; var _dust: MultiMeshInstance3D; var _last := 0.0

static func make(p: Planet, f: Monsters.Foe, chip: Color) -> Fall:
	var n := Fall.new(); n._p = p; var vast := f.kind == Monsters.VAST
	if not n._build(f, 130 if f.towering() else 90 if f.giant() else 30): n.free(); return null   # 体が全部、地面の下にある
	n.material_override = Shape.shader("rubble", {"tint": chip, "ember": Color.BLACK if vast else Color(f.row[3]) * .5, "soil": float(vast), "turf": Vector3(.15, .15, .125)})
	p.add_child(n); return n

func _build(f: Monsters.Foe, many: int) -> bool:
	var up := f.pos.normalized(); var mi: MeshInstance3D = f.find_children("*", "MeshInstance3D", true, false)[0]; var v: PackedVector3Array = mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var to := f.transform * (f.global_transform.affine_inverse() * mi.global_transform); var ground := _p.R + _p.ground(up); var spots: Array[Vector3] = []; var high := 0.0; var wide := 0.0
	for i in many * 12:   # 地面より上に出ている所だけ
		var q := to * v[randi() % v.size()]; var h := q.length() - _p.R - _p.ground(q.normalized())
		if h > 0: spots.append(q); high = maxf(high, q.dot(up) - ground); wide = maxf(wide, q.slide(up).distance_to(f.pos.slide(up)))
	if spots.is_empty(): return false
	spots = spots.filter(func(q): return q.slide(up).distance_to(f.pos.slide(up)) < high * 1.3) if f.towering() else spots; wide = minf(wide, high * 1.3)   # 山の巨体の、地面に続く低い裾は、塊にしない
	var mass := pow(wide * wide * maxf(high, 1), 1 / 3.0) * (.7 if f.towering() else 1.0); var sec := clampf(.4 + sqrt(high / 9.8) * .28, .5, 1.9); _pull = 2 * high / (sec * sec)   # どの大きさでも、崩れきるまでの秒はあまり変えない
	multimesh = MultiMesh.new(); multimesh.transform_format = MultiMesh.TRANSFORM_3D; multimesh.use_colors = true; multimesh.use_custom_data = true; multimesh.mesh = Shape.stone(); multimesh.instance_count = many   # 粒と同じ並び。描き方を新しく作らずに済む
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; custom_aabb = AABB(f.pos - Vector3.ONE * (wide + high) * 2, Vector3.ONE * (wide + high) * 4)
	for i in many:
		var q := spots[i % spots.size()]; var h := q.dot(up) - ground; var axis := f.pos + up * (q - f.pos).dot(up); var out := (q - axis).normalized(); q = q.lerp(axis, randf_range(.1, .5))
		var size := mass * (randf_range(.16, .32) if i < many * .5 else randf_range(.04, .13)); var turn := Basis.from_euler(Vector3(randf(), randf(), randf()) * TAU)
		_at.append(q); _go.append((out * randf_range(.1, .4) + up * randf_range(0, .12)) * high / sec); _turn.append(turn * Basis.from_scale(Vector3(randf_range(.8, 1.3), randf_range(.65, 1.1), randf_range(.8, 1.2)) * size)); _size.append(size)
		_spin.append(Vector3(randfn(0, 1), randfn(0, 1), randfn(0, 1)) * 2.2 / sec); _wait.append(HIDE + (h / maxf(high, 1) * .22 + randf() * .08) * sec); _low.append(_p.R + _p.ground(q.normalized())); _down.append(0)
		multimesh.set_instance_color(i, Color.BLACK); multimesh.set_instance_custom_data(i, Color()); multimesh.set_instance_transform(i, Transform3D(_turn[i], q))
	_last = HIDE + sec * 2.2; var soil := _p.body.cols[0].lerp(Color(.42, .37, .32), .6) as Color; var puffs := 26
	_dust = Volley._many(Fx._keep("quad", func(): return QuadMesh.new()), Shape.shader("crash", {"col": Fx.tone(soil), "thin": .7}), puffs); _dust.material_override.render_priority = 3; _dust.custom_aabb = custom_aabb; add_child(_dust)
	var face := Fx.toward(up)
	for i in puffs:   # 塊が落ちてくる頃に、裾から外へ
		var side := face * Vector3.RIGHT.rotated(Vector3.UP, i * 2.39996); var d := (f.pos + side * wide * randf_range(.2, .8)).normalized()
		_dust.multimesh.set_instance_transform(i, Transform3D(Basis(side * mass * randf_range(.3, .8), up * mass * randf_range(.08, .25), face.z * mass * randf_range(.2, .4)), d * (_p.R + _p.ground(d)))); _dust.multimesh.set_instance_custom_data(i, Color(HIDE + sec * randf_range(.35, 1.0), randf(), 0, 0))
	return true

func _process(dt: float) -> void:
	_t += dt; _n += 1; _dust.material_override.set_shader_parameter("age", _t); var sink := clampf((_t - _last - STAY) / SINK, 0, 1)
	if sink >= 1: queue_free(); return
	for i in _at.size():
		if (i + _n) % 6 == 0: _low[i] = _p.R + _p.ground(_at[i].normalized())   # 爆発でえぐれる地面にもついていく
		if _t < _wait[i]: continue
		var up := _at[i].normalized(); var rest := _low[i] + _size[i] * (.2 - sink * .9)   # すこし埋まって止まる
		if not _down[i]:
			_go[i] -= up * _pull * dt; _at[i] += _go[i] * dt; _turn[i] = Basis(_spin[i].normalized(), _spin[i].length() * dt) * _turn[i]
			if _at[i].length() < rest and _go[i].dot(up) < 0: _down[i] = 1
		if _down[i]: _at[i] = up * rest
		multimesh.set_instance_transform(i, Transform3D(_turn[i], _at[i]))
