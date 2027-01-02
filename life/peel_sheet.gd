class_name PeelSheet extends Node3D
# めくれた大地の一枚。巨体そのもの (BEAST) と、攻めの波 (WAVE) が、同じ形を大きさだけ変えて使う。網は動かさず、形はシェーダーで決める (shaders/peel.gdshaderinc)。
# ここには、技の当たりや木の置き場所に使う同じ式と、束ねて描く物の並びがある。式の片方だけを変えると、見える所と当たる所が食い違う
# 座標は x=横 s、y=地面からの高さ、z=進む向き。地面も木も壊さず、面の下では本物の地面がそのまま残っている
const BEAST := {"size": Vector4(200, 34, 1, .17), "bow": Vector4(70, 9, 60, 4.6)}
const WAVE := {"size": Vector4(21, 3.7, .11, 0), "bow": Vector4(9, 1.5, 8, 7)}

# 面を載せる土地。星の上の向きと、8 m おき (波は細かく) の高さ。高さは数が多いので、何コマかに分けて調べる (fill)
class Land:
	var p: Planet; var up: Vector3; var fwd: Vector3; var side: Vector3; var base: float; var from: Vector2; var n: Vector2i; var step: float; var map := PackedFloat32Array(); var damp := PackedFloat32Array(); var done := 0; var pits := 0; var reach := INF   # reach: ここまで進める (m)
	func _init(planet: Planet, at: Vector3, face: Vector3, low: Vector2, high: Vector2, gap: float) -> void:
		p = planet; up = at.normalized(); fwd = face.slide(up).normalized(); side = up.cross(fwd); base = p.R + p.height(up); from = low; step = gap; n = Vector2i(((high - low) / gap).ceil()) + Vector2i.ONE; map.resize(n.x * n.y); damp.resize(n.x * n.y); pits = p.craters.size()
	func dir(s: float, z: float) -> Vector3: return (up * base + side * s + fwd * z).normalized()
	func fill(most: int) -> bool:   # 済んだら true
		for i in most:
			if done >= map.size(): return true
			var d := dir(from.x + done % n.x * step, from.y + floori(done / float(n.x)) * step); var h := p.height(d); map[done] = h + p.R - base; damp[done] = p.moisture(d, clampf(p.lowness(h), 0, 1)); done += 1
		return done >= map.size()
	func ground(s: float, z: float) -> float:
		var a := clampf((s - from.x) / step, 0, n.x - 1.01); var b := clampf((z - from.y) / step, 0, n.y - 1.01); var i := int(b) * n.x + int(a); a = fmod(a, 1); b = fmod(b, 1)
		return lerpf(lerpf(map[i], map[i + 1], a), lerpf(map[i + n.x], map[i + n.x + 1], a), b)
	func at(s: float, z: float, y: float) -> Vector3: return dir(s, z) * (base + ground(s, z) + y)   # 星の座標へ
	func local(pos: Vector3) -> Vector3:   # 星の座標から [横, 地面からの高さ, 前]。星の裏側なら、はるか遠く
		var d := pos.normalized(); var k := d.dot(up); if k < .3: return Vector3.ONE * 1e5
		var s := d.dot(side) / k * base; var z := d.dot(fwd) / k * base; return Vector3(s, pos.length() - base - ground(s, z), z)
	func tex() -> ImageTexture:   # [高さ, 湿り気]
		var all := PackedFloat32Array(); all.resize(map.size() * 2)
		for i in map.size(): all[i * 2] = map[i]; all[i * 2 + 1] = damp[i]
		return ImageTexture.create_from_image(Image.create_from_data(n.x, n.y, false, Image.FORMAT_RGF, all.to_byte_array()))

var land: Land; var size: Vector4; var bow: Vector4; var huge: bool
var run := 0.0; var tm := 0.0; var low := 1.0   # 進んだ道のり / うねりの時計 / 0 立っている 〜 1 草原
var tears: Array[Vector4] = []; var mats: Array[ShaderMaterial] = []; var wood: Array[ShaderMaterial] = []; var _said := {}   # 自分の材質 / 乗せている木の材質 / 渡した値

func _init(form: Dictionary) -> void:
	size = form.size; bow = form.bow; huge = size.z > .5; var box := AABB(Vector3(-240, -90, -380), Vector3(480, 260, 900)) if huge else AABB(Vector3(-60, -90, -60), Vector3(120, 180, 600)); var twigs := _rip()
	var own := [_part("peel", _grid(240, 112), {"rows": Vector4(64, 7, 8, 30)}), _shade()] if huge else [_part("peel", _grid(110, 78), {"rows": Vector4(44, 7, 6, 18)}, true)]
	if huge: own += [_part("peel_body", _grid(160, 30)), _part("peel", Fx._keep("peel_roots", _roots), {"what": 4}), _many("peel_tuft", "peel_tufts", _tuft, _sown.bind(3600)), _many("peel_bits", "peel_bits", _clod, _spilt), _many("peel_dust", "peel_dust", _card, _puffs)]
	else: own += [_part("peel", _grid(13, 500), {"what": 5}), _path(), _many("peel_tuft", "peel_tufts_few", _tuft, _sown.bind(1600)), _many("peel_bits", "peel_stones", _clod, _rolled), _many("peel_dust", "peel_plumes", _card, _plumes)]
	for o: GeometryInstance3D in own: o.custom_aabb = box; add_child(o); mats.append(o.material_override)
	for q in [["size", size], ["bow", bow], ["tears", tears], ["twigs", twigs]]: put(q[0], q[1])
func _shade() -> MeshInstance3D:   # 影だけは、粗い網で落とす。支度 (Prewarm) で別の並びと数えられるよう、名の違う板にする
	var m := Fx._keep("peel_shade", func(): var q := QuadMesh.new(); q.orientation = PlaneMesh.FACE_Y; q.size = Vector2.ONE; q.subdivide_width = 79; q.subdivide_depth = 54; return q)
	var o := _part("peel", m, {"rows": Vector4(30, 3, 5, 14)}); o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY; return o
func _part(shader: String, mesh: Mesh, params := {}, shade := false) -> MeshInstance3D:
	var o := MeshInstance3D.new(); o.mesh = mesh; o.material_override = Shape.shader(shader, params); o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shade else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; return o
func _many(shader: String, key: String, mesh: Callable, spots: Callable) -> MultiMeshInstance3D:
	var o := MultiMeshInstance3D.new(); o.material_override = Shape.shader(shader); o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	o.multimesh = Fx._keep(key, func():
		var all: PackedColorArray = spots.call(); var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true; mm.mesh = Fx._keep(shader + "_one", mesh); mm.instance_count = all.size()
		var buf := PackedFloat32Array(); buf.resize(all.size() * 16)
		for i in all.size(): var j := i * 16; var c := all[i]; buf[j] = 1; buf[j + 5] = 1; buf[j + 10] = 1; buf[j + 12] = c.r; buf[j + 13] = c.g; buf[j + 14] = c.b; buf[j + 15] = c.a
		mm.buffer = buf; return mm); return o

func _path() -> MultiMeshInstance3D: var o := _many("peel_dust", "peel_path", func(): return PlaneMesh.new(), func(): return PackedColorArray([Color.WHITE])); o.multimesh.mesh = _grid(16, 90); o.material_override.set_shader_parameter("path", true); return o
func put(k: String, v: Variant) -> void:
	_said[k] = v; for m in mats + wood: m.set_shader_parameter(k, v)
func join(m: ShaderMaterial) -> void: wood.append(m); for k: String in _said: m.set_shader_parameter(k, _said[k])
func lay(on: Land) -> void:   # この土地に載せる
	land = on; transform = Transform3D(Basis(on.side, on.up, on.fwd), on.up * on.base); put("land", on.tex()); put("lay", Vector4(on.from.x, on.from.y, on.step, on.base)); put("frame", transform.basis)
	for k: String in ["c_low", "c_mid", "R", "amp", "sea", "tex", "ground"]: for m in mats: m.set_shader_parameter(k, on.p.mat.get_shader_parameter(k))   # 芝は、まわりの地面と同じ色 (shaders/meadow.gdshaderinc)
	var c := Beasts.soils(on.p, on.up); var l := func(q: Color) -> Vector3: return Vector3(pow(q.r, 2.2), pow(q.g, 2.2), pow(q.b, 2.2))
	put("turf", l.call(c[2]) * .78); put("loam", l.call(c[0]) * .62); put("clay", l.call(c[0].lerp(c[1], .45)) * .9)
func pose() -> void: visible = low < 1 or not huge; for q in [["run", run], ["tm", fposmod(tm, TAU / .8 * 1000)], ["low", low]]: put(q[0], q[1])

# --- 形の式 (shaders/peel.gdshaderinc と同じ) ---
func lag(s: float) -> float: return (minf(low / .75, 1) * 1.5 - (s + 200) / 400) * 2
func sag(s: float) -> float: return smoothstep(0, 1, lag(s)) if huge else 0.0
func calm() -> float: return smoothstep(.7, 1, low) if huge else low
func roll(s: float) -> float: return sin(s * .026 - tm * .8) * (1 - sag(s))
func rad(s: float) -> float: return maxf(.5 * size.z * size.z, size.y * pow(maxf(0, 1 - pow(absf(s) / size.x, 2.4)), .6) * (1 + .11 * _ripple(s / size.z) + size.w * roll(s)))
func lead(s: float) -> float: return run - bow.x * s * s / size.x / size.x + bow.y * _ripple(s / size.z * .7 + 300)
func _ripple(x: float) -> float: return .6 * sin(x * .047 + 1.3) + .4 * sin(x * .021 + 4)
func foot(s: float) -> float: return lead(s) + rad(s)   # 面が地面から立ち上がる所
func prof(s: float, r: float, z: float, a: float, off := 0.0) -> Vector2:   # めくれた面の断面 [前, 高さ]
	var q := r * (1 - .38 * maxf(0, a - PI / 2) / 1.2); var e := sag(s)
	return Vector2(z + r - cos(a) * (q + off) * .92 + e * r * .8 * smoothstep(-.6, 1.4, a), (2 * r - q + sin(a) * (q + off)) * (1 - .88 * e) * (1 - calm()) - 4 * calm())
func fore(s: float, r: float) -> float: return r * (.9 + .8 * sag(s))
func tail(s: float, r: float) -> float: return bow.z + bow.w * r + fore(s, r)
func back(s: float, r: float, z: float, w: float) -> Vector2: return Vector2(z + fore(s, r) - w * tail(s, r), (2 * r + .75 * clampf(r * .2, .5 * size.z, 7 * size.z)) * (1 - .88 * sag(s)) * (1 - calm()) * (1 - smoothstep(0, 1, pow(w, .8))))

# 星の上の点から、めくれた面、巻いた縁、裂け目の奥、背中までの、いちばん近い隔たり。体の中なら 0
func gap(pos: Vector3) -> float:
	var q := land.local(pos); var s := clampf(q.x, -size.x * .95, size.x * .95); var r := rad(s); var z := lead(s); var here := Vector2(q.z, q.y); var best := INF
	var w := (z + fore(s, r) - q.z) / tail(s, r); var top := back(s, r, z, clampf(w, 0, 1)).y; if w > 0 and w < 1: best = absf(q.y - top)
	if w > 0 and w < 1 and q.y < top and q.z < prof(s, r, z, clampf(asin(clampf((q.y - r) / r, -1, 1)), -1.5, 1.5)).x: best = 0
	for a: float in [-1.5, -1.0, -.5, 0.0, .5, 1.0, 1.5, 2.1]: best = minf(best, here.distance_to(prof(s, r, z, a)))
	for k: float in [.15, .5, 1.0]: best = minf(best, here.distance_to(back(s, r, z, k)))
	return Vector2(maxf(best - 5, 0), q.x - s).length()

# --- 網と並び --- 一度だけ作って使い回す
static func _grid(x: int, y: int) -> Mesh: return Fx._keep("peel_grid%d_%d" % [x, y], func(): var m := PlaneMesh.new(); m.size = Vector2.ONE; m.subdivide_width = x - 1; m.subdivide_depth = y - 1; return m)
# 芝の裂け目 tears と、その枝を並べる。所々に大きく裂け、所々はひと続きの広い面が残る
func _rip() -> Array[Vector4]:
	var g := RandomNumberGenerator.new(); g.seed = 21 if huge else 33; var k := size.z; var half := size.x; var x := -half * .93; var out: Array[Vector4] = []; var twigs: Array[Vector4] = []
	while x < half * .93:
		var big := out.size() % 4 == 1; out.append(Vector4(x, g.randf_range(-1.1, -.6) if big else g.randf_range(.1, 1.2), (g.randf_range(11, 17) if big else g.randf_range(1.2, 4.6)) * k, g.randf() * 900)); x += (g.randf_range(9, 24) if g.randf() < .6 else g.randf_range(42, 74)) * k
	if huge:   # まんなかの一つだけを大きく開く。0 番に置く
		var mid: Vector4 = out.reduce(func(a, b): return a if absf(a.x) < absf(b.x) else b); out.assign([Vector4(mid.x, -1.25, 21, mid.w)] + out.filter(func(q): return absf(q.x - mid.x) > 34))
	out.resize(mini(out.size(), 20)); tears = out
	for q in out: twigs.append(Vector4(g.randf_range(.15, 1.15), g.randf_range(12, 34) * k * (1 if g.randf() < .5 else -1), g.randf_range(.7, 1.9) * k, g.randf() * 900) if g.randf() < .55 else Vector4.ZERO)
	while tears.size() < 20: tears.append(Vector4(1e5, 9, 0, 0)); twigs.append(Vector4.ZERO)   # 空き
	return twigs

static func _dice() -> RandomNumberGenerator: var g := RandomNumberGenerator.new(); g.seed = 7; return g
static func _tuft() -> Mesh:
	var g := _dice(); var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 7:
		var a := g.randf() * TAU; var o := Vector3(g.randfn(), 0, g.randfn()) * .32; var w := Vector3(cos(a), 0, sin(a)) * .03
		for v: Vector3 in [o - w, o + Vector3(g.randfn() * .12, g.randf_range(.3, .8), g.randfn() * .12), o + w]: st.add_vertex(v)
	st.generate_normals(); return st.commit()
static func _clod() -> Mesh: return Fx._keep("peel_clod", func(): var s := Shape.ball(1, 2, 5); s.rings = 2; return s)
static func _card() -> Mesh: return QuadMesh.new()
# 並びの一つは [横 0〜1, 場所か種, 散らばり, 大きさと動き] (それぞれのシェーダーの頭にある)
static func _sown(n: int) -> PackedColorArray:
	var g := _dice(); var out := PackedColorArray(); for i in n: out.append(Color(g.randf(), g.randf(), g.randf_range(1.0, 1.9) if n > 3000 else g.randf_range(.5, 1.1), g.randf_range(.02, 1) * (1 if i % 5 < 3 else -1)))
	return out
static func _spilt() -> PackedColorArray:   # こぼれる土は、いくつかの所に固まって落ちる。暗い体の前には降らせない
	var g := _dice(); var out := PackedColorArray(); var spouts: Array[float] = []
	while spouts.size() < 22: var s := g.randf_range(.1, .9); if absf(s - .5) > .11: spouts.append(s)
	for i in 2600: out.append(Color(spouts[g.randi() % 22 * g.randi_range(1, 2) % 22] + g.randfn() * .006, g.randf(), g.randf_range(-1, 1), pow(g.randf(), 14) * .9 + .1 + .16 * g.randf()))
	for i in 700: out.append(Color(g.randf_range(.04, .96), g.randf(), g.randf_range(-1, 1), 10 + pow(g.randf(), 4) * .9 + .18))
	return out
static func _rolled() -> PackedColorArray:
	var g := _dice(); var out := PackedColorArray(); for i in 220: out.append(Color(clampf(.5 + g.randfn() * .24, 0, 1), g.randf(), 0, 20 + g.randf_range(.09, .42)))
	return out
static func _puffs() -> PackedColorArray:
	var g := _dice(); var out := PackedColorArray()
	for i in 110: out.append(Color(g.randf_range(.08, .36) if i % 2 else g.randf_range(.64, .92), g.randf(), g.randf_range(-1, 1), g.randf_range(5, 13)))
	for i in 170: out.append(Color(g.randf_range(.03, .97), g.randf(), g.randf_range(-1, 1), 100 + g.randf_range(12, 24)))
	return out
static func _plumes() -> PackedColorArray:
	var g := _dice(); var out := PackedColorArray()
	for i in 340: out.append(Color(0, g.randf(), 1 if i % 2 else -1, 200 + g.randf_range(5, 10)))
	for i in 60: out.append(Color(g.randf(), g.randf(), 0, 300 + g.randf_range(9, 17)))
	return out
# 縁から垂れる根。曲がりながら細る、三角の管
static func _roots() -> Mesh:
	var g := _dice(); var v := PackedVector3Array(); var nor := PackedVector3Array()
	for i in 240:
		var s := g.randf_range(-185, 185); var long := pow(g.randf(), 1.8) * 9 + 1.5; var fat := g.randf_range(.07, .26); var go := Vector3(g.randfn() * .5, -.5, g.randf_range(-.2, .7)).normalized(); var at := Vector3.ZERO; var was: Array[Vector3] = []
		for j in 6:
			var x := go.cross(Vector3(1, 0, .3)).normalized(); var y := go.cross(x); var ring: Array[Vector3] = []
			for q in 3: ring.append(at + (x * cos(q * TAU / 3) + y * sin(q * TAU / 3)) * fat * (1 - j / 5.5))
			if j: for q in 3: var e := (q + 1) % 3; for c: Vector3 in [was[q], was[e], ring[q], was[e], ring[e], ring[q]]: v.append(Vector3(s, j / 5.0, 0)); nor.append(c)
			was = ring; at += go * long / 5; go = (go - Vector3.UP * .35 + Vector3(g.randfn(), 0, g.randfn()) * .28).normalized()
	var arr := []; arr.resize(Mesh.ARRAY_MAX); arr[Mesh.ARRAY_VERTEX] = v; arr[Mesh.ARRAY_CUSTOM0] = null; arr[Mesh.ARRAY_NORMAL] = nor; var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr); return m
