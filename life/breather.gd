class_name Breather extends Denizen
# グランドキャニオンの洞窟の奥で、息をする岩壁。静かな時は、場所ごとに遅れてゆっくりうねる。天井の裂け目から落ちる光が面をかすめるので、ふくらむと影が伸び、縮むと消える。近づくと吐ききってくぼみ、深く吸い込み、いっぱいにふくらんで一瞬止まってから、
# いちばん高い所の正面へ、帯になった熱い息を吐く。横へ動けば当たらない。吐ききると割れ目が閉じず、奥が見えて技が深く効く。傷つくと岩の皮がはがれ、最後は長い息を吐いて、ただの壁に戻る
const W := 84; const H := 52; const D := 26   # 岩肌の網の升と、足もとの砂の奥行きの升 (canyon.py)
const MID := Vector3(-21, 8.4, -64); const HALF := Vector2(9.6, 6)
const BREATH := 10.0; const HOLD := .8   # 一息の秒 / ふくらみきって止まる秒。この止まりが、来る合図
const BAND := 2.8                        # 吐く息の帯の半幅
const PULL := 2.0; const BLOW := 2.5; const SHOVE := 8.0   # 吸い寄せ、吐く息、まともに当たった時の速さ (m/s)。歩けば (7) 逆らえる

var hide := MeshInstance3D.new(); var _m: ShaderMaterial; var _rock: ShaderMaterial; var _air: ShaderMaterial; var _lamp: MeshInstance3D
var _face := PackedFloat32Array()        # 縮んだ時の、面の z
var _phase := 0.0; var _tide := 0.0; var _full := 0.0; var _gape := 0.0; var _raw := 0.0; var _heat := 0.0; var _calm := 1.0; var _crest := MID.x   # うねりの進み、ふくらみ、割れ目、はがれ、赤み、うねりの大きさ、いちばん高い所の x
var rake := 0.0   # 登場の場面 (intro_canyon.gd) で、横から当てる光。終わると、ひとりでに消える
var _sand: CPUParticles3D; var _wind: CPUParticles3D; var _mist: CPUParticles3D   # 床を流れる砂 / 吐く息 / 入口の白い靄
var _in: Transform3D                     # 星の座標 → 遺産の節の座標

func _init(game: Game, planet: Planet, c: Cave, key: String) -> void:
	super(game, planet, c, key); warn_sec = 3 + HOLD; gone = 6; near = 10
	var n: MeshInstance3D = c.node; _in = n.transform.affine_inverse(); add_child(hide); hide.transform = transform.affine_inverse() * n.transform
	hide.mesh = _weave(n.mesh.get_meta("skin")); _lamp = MeshInstance3D.new(); _lamp.mesh = _light(); _air = Shape.shader("shaft", {"way": Wonders.CAVE}); _lamp.material_override = _air; _lamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; hide.add_child(_lamp)
	hide.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; hide.custom_aabb = AABB(MID - Vector3(12, 8, 4), Vector3(24, 16, 14))
	_rock = n.mesh.surface_get_material(0); _m = Shape.shader("breath", {"way": Wonders.CAVE, "mid": Vector4(MID.x, MID.y, MID.z, 0), "half_": HALF}); _m.set_shader_parameter("sheet", _sheet()); _m.render_priority = -1; hide.material_override = _m   # 先に描いて、裏に隠れる岩を塗らずに済ませる
	_sand = _stream(70, 2.2, Vector3(8, .15, 8), Vector3(-21, 3.1, -48), Vector3(0, .02, -1), Color(.5, .36, .25), .28)
	_wind = _stream(140, 1.5, Vector3(1.5, 1.8, .6), Vector3(-21, 5.6, -61), Vector3(0, -.03, 1), Color(.42, .30, .24, .75), 3.6); _wind.initial_velocity_min = 11; _wind.initial_velocity_max = 19
	_mist = _stream(30, 9, Vector3(2, .5, 2), Vector3(-13, 3.6, -9), Vector3(0, .06, 1), Color(.82, .84, .86, .4), 4.5); _mist.initial_velocity_min = .5; _mist.initial_velocity_max = 1.4; _mist.emitting = true
	ready_by(kit)
# 初めて描く時に止まる物の見本。頂点の並びも、描き方の内。遠くで一つずつ支度しておく (prewarm.gd)
static func kit() -> Node3D:
	var top := Node3D.new(); var v := PackedVector3Array([Vector3.ZERO, Vector3.RIGHT, Vector3.UP]); var c := PackedColorArray([Color.WHITE, Color.WHITE, Color.WHITE]); var uv := PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]); var at := PackedInt32Array([0, 1, 2])
	for q: Array in [["breath", {Mesh.ARRAY_VERTEX: v, Mesh.ARRAY_NORMAL: PackedVector3Array([Vector3.BACK, Vector3.BACK, Vector3.BACK]), Mesh.ARRAY_COLOR: c, Mesh.ARRAY_TEX_UV: uv, Mesh.ARRAY_TEX_UV2: uv, Mesh.ARRAY_INDEX: at}], ["shaft", {Mesh.ARRAY_VERTEX: v, Mesh.ARRAY_TEX_UV: uv, Mesh.ARRAY_COLOR: c, Mesh.ARRAY_INDEX: at}]]:
		var n := MeshInstance3D.new(); n.mesh = _mesh(q[1]); n.material_override = Shape.shader(q[0], {"way": Wonders.CAVE}); n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; top.add_child(n)
	return top

# 岩肌の動かない模様を、一度だけ絵に描いておく。初めて描く時は止まるので、ほかの支度が済み、体を作ったコマから 1 秒たってから描く (pose)
var _plate: SubViewport; var _inked := false
func _sheet() -> Texture2D:
	var v := SubViewport.new(); v.size = Vector2i(736, 480); v.disable_3d = true; v.transparent_bg = true; v.render_target_update_mode = SubViewport.UPDATE_DISABLED; _plate = v
	var c := ColorRect.new(); c.size = v.size; c.material = Shape.shader("breath_skin", {"mid": Vector4(MID.x, MID.y, MID.z, 0)}); v.add_child(c); add_child(v); return v.get_texture()

func _weave(b: PackedByteArray) -> ArrayMesh:
	var f := b.slice(8).to_float32_array(); var v := PackedVector3Array(); var c := PackedColorArray(); var nor := PackedVector3Array(); var at := PackedInt32Array(); var kind := PackedVector2Array(); var rest := PackedVector2Array()   # kind: [足もとの z, 砂なら 1] / rest: 縮んだ時の面の z
	for i in W * H: v.append(Vector3(f[i * 6], f[i * 6 + 1], f[i * 6 + 2])); c.append(Color(f[i * 6 + 3], f[i * 6 + 4], f[i * 6 + 5])); _face.append(f[i * 6 + 2]); kind.append(Vector2.ZERO); rest.append(Vector2(f[i * 6 + 2], 0))
	for j in H: for i in W:
		nor.append((v[j * W + mini(i + 1, W - 1)] - v[j * W + maxi(i - 1, 0)]).cross(v[mini(j + 1, H - 1) * W + i] - v[maxi(j - 1, 0) * W + i]).normalized())
		if i < W - 1 and j < H - 1: var q := j * W + i; at.append_array([q, q + W, q + 1, q + 1, q + W, q + W + 1])   # 表は時計回り
	for i in W * D: var o := W * H * 6 + i * 4; v.append(Vector3(f[o], f[o + 1], f[o + 2])); c.append(Color.WHITE); nor.append(Vector3.UP); kind.append(Vector2(f[o + 3], 1)); rest.append(Vector2(f[o + 3], 0))
	for j in D - 1: for i in W - 1: var q := W * H + j * W + i; at.append_array([q, q + 1, q + W, q + 1, q + W + 1, q + W])
	return _mesh({Mesh.ARRAY_VERTEX: v, Mesh.ARRAY_NORMAL: nor, Mesh.ARRAY_COLOR: c, Mesh.ARRAY_TEX_UV: kind, Mesh.ARRAY_TEX_UV2: rest, Mesh.ARRAY_INDEX: at})
static func _mesh(parts: Dictionary) -> ArrayMesh:
	var a := []; a.resize(Mesh.ARRAY_MAX); for k: int in parts: a[k] = parts[k]
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); return m

# 裂け目から落ちる光の帯 (薄い面を五枚重ねる) と、その中を舞う砂ぼこり (shaft.gdshader)
const SUN := Vector3(.6987, .6189, .3593)   # canyon.gdshaderinc と同じ
static func _light() -> ArrayMesh:
	var v := PackedVector3Array(); var uv := PackedVector2Array(); var c := PackedColorArray(); var at := PackedInt32Array(); var rng := RandomNumberGenerator.new(); rng.seed = 5
	for i in 3:
		var top := Vector3(-14, 14.6, -59.7 + i * 2.7) + SUN * 5; var half := 4.6 * sqrt(1 - pow((i - 1) / 1.7, 2))
		for q: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]: v.append(top + Vector3((q.x * 2 - 1) * half, 0, 0) - SUN * q.y * 23); uv.append(q); c.append(Color(i / 3.0, 0, 0, 1))
	for i in 420:
		var p_ := Vector3(rng.randf_range(-32, -9), rng.randf_range(2.8, 14.8), rng.randf_range(-63, -50)); var tone := Color(rng.randf(), rng.randf(), rng.randf(), 0)
		for q: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]: v.append(p_); uv.append(q); c.append(tone)
	for i in range(0, v.size(), 4): at.append_array([i, i + 1, i + 2, i, i + 2, i + 3])
	return _mesh({Mesh.ARRAY_VERTEX: v, Mesh.ARRAY_TEX_UV: uv, Mesh.ARRAY_COLOR: c, Mesh.ARRAY_INDEX: at})

func _stream(many: int, sec: float, box: Vector3, at: Vector3, way: Vector3, c: Color, big: float) -> CPUParticles3D:
	var q := CPUParticles3D.new(); var quad := QuadMesh.new(); quad.material = Monsters._dust(); quad.material.albedo_color = Color.WHITE; quad.material.vertex_color_use_as_albedo = true; quad.material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	q.mesh = quad; q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; q.emitting = false; q.amount = many; q.lifetime = sec; q.local_coords = true; q.position = at
	q.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX; q.emission_box_extents = box; q.direction = way; q.spread = 7; q.gravity = Vector3.ZERO; q.initial_velocity_min = 3; q.initial_velocity_max = 7
	q.scale_amount_min = big * .5; q.scale_amount_max = big; q.color = c; var fade := Gradient.new(); fade.colors = [Color(1, 1, 1, 0), Color(1, 1, 1, .2), Color(1, 1, 1, 0)]; fade.offsets = [0, .25, 1]; q.color_ramp = fade
	hide.add_child(q); return q

# --- 体 ---
func _swollen(x: float, y: float) -> float:   # 面が、いちばん手前へ出る所の z
	var u := Vector2(absf(x - MID.x) / HALF.x, absf(y - MID.y) / HALF.y); if u.x >= 1 or u.y >= 1.05: return -INF
	var rim := smoothstep(1, .45, u.x) * smoothstep(1.02, .5, u.y); var i := int((x - MID.x + HALF.x) / (HALF.x * 2) * (W - 1)); var j := clampi(int((y - 2.4) / 12 * (H - 1)), 0, H - 1)
	return _face[j * W + i] + rim * ((.4 + 1.6 * sin((_phase - (x - MID.x) / HALF.x * .16 - (y - MID.y) / HALF.y * .08) * TAU)) * _calm * (.45 + .65 * exp(-pow((x - MID.x) / 5, 2))) + _full * (.9 + 2.8 * exp(-pow((x - _crest) / 3.6, 2) - pow((y - 7.6) / 4.6, 2))))
func bodies() -> Array[Vector4]:
	var out: Array[Vector4] = []
	for x: float in [0, -3.5, 3.5, -7, 7]: var q := cave.node.transform * Vector3(MID.x + x, 6.5, MID.z); out.append(Vector4(q.x, q.y, q.z, 3.4))
	return out
func core() -> Vector3: return home if asleep else heart()   # 壁が相手だと気づくまでは、部屋の奥を指すだけ
func _skin_at(c: Vector3, _r: float, eye: Vector3) -> Array[Vector3]:   # 体は壁なので、面はいつも部屋の側を向く
	var xf := cave.node.transform; var l := xf.affine_inverse() * c; var z := maxf(_swollen(l.x, l.y), MID.z); return [xf * Vector3(l.x, l.y, z), (xf.basis.z * .8 + (eye - c).normalized() * .2).normalized()]
func soft() -> float: return 1.0 if act == "open" else .4

# --- 動き ---
func _sound(what: String, force: float, pitch: float) -> void: g.sound.spells.hit(what, cave.node.transform * Vector3(_crest, 7, MID.z), p, force, pitch)
func enter(what: String) -> void:
	_sand.emitting = what == "warn"; _wind.emitting = what == "strike"
	if what == "warn": _crest = clampf((_in * _me).x, MID.x - 5.5, MID.x + 5.5); g.sound.spells.warn("pull", cave.node.transform * Vector3(_crest, 7, MID.z), p, 6.0, .93)   # 立っている人の正面が、いちばん高くふくらむ。あとからは追わない
	if what == "strike": _wind.position.x = _crest; _sound("push", 1.1, .55)
func wounded() -> void:
	_sound("crumble", 1.3, .7); g.shake = maxf(g.shake, .8)
	for i in 3: Shape.spray(p, cave.node.transform * Vector3(MID.x + (i - 1) * 4, 7, MID.z + 2), Color(.42, .24, .15), 26, 6, 1.6, cave.node.basis.z)
func ending(k: float) -> void: _wind.emitting = k < .75; _wind.speed_scale = lerpf(.7, .2, k)

var _me := Vector3.ZERO
func _band(l: Vector3) -> bool: return absf(l.x - _crest) < BAND and l.z < -38
func reach(me: Vector3) -> Vector3: return cave.node.basis.z * SHOVE if t > .2 and _band(_in * me) else Vector3.ZERO

# いまの姿を、岩肌の描き方へ渡す
func _lay() -> void:
	for m: ShaderMaterial in [_rock, _m]: m.set_shader_parameter("rake", Vector4(-9.5, 4.6, MID.z + 7, rake))
	_air.set_shader_parameter("tide", _tide)
	for q in [["phase", _phase], ["calm", _calm], ["full", _full], ["crest", _crest], ["gape", _gape], ["raw", _raw], ["heat", _heat]]: _m.set_shader_parameter(q[0], q[1])
	for m: ShaderMaterial in [_rock, _m]: m.set_shader_parameter("ember", Vector4(_crest, 7, MID.z + 5, _gape * _heat * .4))

func pose(me: Vector3, dt: float) -> void:
	rake = move_toward(rake, 0, dt * 1.5)
	_me = me; var l := _in * me; var dead := dying >= 0; var ease := func(from: float, to: float, sec: float) -> float: return lerpf(from, to, 1 - exp(-dt / sec))
	var hold := act == "warn" or act == "strike"   # 吸いはじめると、うねりが止まる
	_calm = ease.call(_calm, 0.0 if hold or dead else 1.0, .7)
	_phase += dt / BREATH * (1.0 if stage < 2 else 1.25 + .6 * sin(born * 1.9))   # 深く傷つくと、息が乱れる
	if act == "warn":
		_full = lerpf(-.3, 1, smoothstep(0, warn_sec - HOLD, t))
	else: _full = ease.call(_full, 0.0 if dead or act == "" or act == "wake" else -.3, .5 if act == "strike" else 1.0)   # 気づいた時と、吐ききった時は、くぼむ
	_tide = ease.call(_tide, -4.5 if act == "strike" else 3.5 * _full + _calm * sin(_phase * TAU) * 1.2, .5 if act == "strike" else .9)
	_gape = ease.call(_gape, 0.0 if dead else 1.0 if act == "strike" else .75 if act == "open" else maxf(.35 * _full, 0.0 if asleep else .3), .15 if act == "strike" else .6)
	_raw = ease.call(_raw, 1 - dying / gone if dead else [0.0, .45, .8, 1.0][stage], .5)
	_heat = ease.call(_heat, 0.0 if dead else 1.0 if act == "open" else .7 if act == "strike" else .3 + .15 * stage, .4)
	_lay()
	var lit := lerpf(.12, 1, Fx.day); _mist.color = Color(.82 * lit, .84 * lit, .86 * lit, .4); lit = lerpf(.65, 1, Fx.day); _wind.color = Color(.42 * lit, .30 * lit, .24 * lit, .75)   # 自分では光らない。夜は、まわりと一緒に沈む
	_mist.speed_scale = maxf(.3, 1 + .7 * sin(_phase * TAU + PI))
	if not _inked and prepared() and (born > 1 or not asleep): _inked = true; _plate.render_target_update_mode = SubViewport.UPDATE_ONCE
	_rock.set_shader_parameter("sink", 6.0 if _inked else 0.0)
	_lamp.visible = (cave.into(me) >= 0 or me.distance_to(cave.mouth) < 40) and _inked; hide.layers = int(_lamp.visible)   # 遠くからは描かない。入口の靄だけが見える。支度が済むまでは、裏の動かない岩が見えている
	if cave.into(me) < 0 or not g.on_foot(): return
	if act == "warn" and l.z > MID.z + 5: drift(-cave.node.basis.z * PULL * smoothstep(0, 1.2, t) * float(t < warn_sec - HOLD), dt)
	if act == "strike" and _band(l): drift(cave.node.basis.z * BLOW, dt)
	var wall := maxf(_swollen(l.x, l.y + .6), _swollen(l.x, l.y - .5)) + .8   # 動く岩肌には、足もとの当たりがない。前に立つ人を、ふくらんだ分だけそっと押す
	if l.z < wall and l.z > MID.z - 4: g.walker.pos += cave.node.basis.z * (wall - l.z)
func _exit_tree() -> void: _rock.set_shader_parameter("sink", 0.0); _rock.set_shader_parameter("rake", Vector4.ZERO); _rock.set_shader_parameter("ember", Vector4.ZERO)
