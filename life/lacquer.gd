class_name Lacquer extends Denizen
# 一枚の板。浮いた街の別世界 (world/aloft.gd) の、街の外の足場にだけいる。表は朱に塗られた硬い板、裏は鏡。六つの面に折れて立ち、目も手足もない
# 静かな間は鏡の側を向けているので、空に溶けて見えにくい。近づくか当てるとひるがえって、朱の面を見せる。攻めの前は、いつも朱の面がこちらを向き、折り目が光り、床に届く所が出る
# 攻めは二つ。ひるがえって鏡を見せ、そこから床へ落とした朱の光の帯で、足場を横へ一度なでる。開いて立ち、足場の真ん中を軸に、ぐるりと薙ぐ。なでたあとは、立ったまま鏡が空に溶け、薙いだあとは、鏡を上にして伏せる。どちらも、しばらく動かず、その間は技が深く効く
# 傷つくほど折り目が増えて、形が入り組む。最期は、静かに一枚へ開ききり、朱が端からはがれ落ち、残った鏡が空と見分けられなくなって、いなくなる
const COLS := 12; const ROWS := 4
const LOW: Array[float] = [5.0, 2.4, .6, 2.0, 4.6, 2.2, .5, 1.8, 4.2, 2.8, .7, 2.6, 6.0]      # 下の縁と上の縁の高さ。折り目ごと
const HIGH: Array[float] = [26.0, 29.5, 34.0, 31.0, 28.0, 34.0, 41.0, 37.0, 31.0, 33.5, 36.0, 31.0, 25.0]
const ZONE := 8.0; const LONG := 41.0; const INNER := 3.0; const BEAM := 1.4   # 光の帯がなでる所の半幅、足場の真ん中からの遠さ、近さ / 帯の半幅 (m)
const NEAR_IN := 4.5; const OUT := 18.5    # 薙ぐ輪の内と外 (m)
const WAIT := 1.0; const SWEEP := 2.7; const SPIN := 1.5       # 光が落ちてから帯が動きだすまで、なで終わるまで、一回りするまでの秒。帯は、歩くより遅い
const PUSH := 12.0
const DEEP := [Vector3.ZERO, Vector3(1.3, 0, 0), Vector3(1.5, 1.6, 0), Vector3(1.6, 1.9, 1.8)]   # 傷の段ごとの、増えた折り目の深さ
var _m: ShaderMaterial; var body := MeshInstance3D.new(); var floor_: ShaderMaterial
var into: Transform3D; var back: Transform3D   # 星の座標から足場の座標へ、その逆
var move := ""; var turn := 0              # いまの攻め "sweep" "spin" と、何回目か
var aim := 0.0                             # 表の向いている角 (足場の座標)。攻めの間は動かない
var fold := .75; var tilt := 0.0; var _high := 0.0; var heat := 0.0; var show_ := 0.0; var creases := Vector3.ZERO; var flash := 0.0; var _me := Vector3.ZERO; var _spun := 0.0; var _flip := 0.0; var _melt := 0.0; var _way2 := 1.0; var _light := MeshInstance3D.new(); var _bits: CPUParticles3D   # _flip: ひるがえった角 (PI で鏡がこちら) / _way2: 帯の進む側

func _init(game: Game, planet: Planet, c: Cave, key: String) -> void:
	super(game, planet, c, key); near = 20; wake_sec = 3.4; warn_sec = 3.2; strike_sec = 1.7; open_sec = 4.6; rest_sec = 2.6; gone = 11.0
	var sky: Aloft = c.node; back = sky.transform * Aloft.on(Aloft.FIELD); into = back.affine_inverse(); floor_ = sky.arena_skin()
	body.mesh = Fx._keep("lacquer", _weave); _m = _skin(sky.turn()); body.material_override = _m; body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; body.custom_aabb = AABB(Vector3(-50, -5, -50), Vector3(100, 60, 100))
	add_child(body); body.transform = transform.affine_inverse() * back
	var chip := QuadMesh.new(); chip.size = Vector2(.34, .22); _bits = Prewarm.grain(chip, Shape.shader("aloft_chip", {"turn": sky.turn()})); _bits.amount = 160; _bits.lifetime = 5.0; _bits.emitting = false; _bits.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX; _bits.emission_box_extents = Vector3(16, 14, 1); _bits.position = Vector3(0, 17, 0)
	_bits.direction = Vector3(.8, -.1, .5); _bits.spread = 40; _bits.initial_velocity_min = 1; _bits.initial_velocity_max = 4; _bits.gravity = Vector3(.5, -1.1, .3); _bits.angle_max = 360; _bits.angular_velocity_max = 200; body.add_child(_bits)
	_light.mesh = Fx._keep("lacquer_light", _curtain); _light.material_override = Aloft.skin("aloft_glass", {"kind": 2}); _light.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; _light.custom_aabb = body.custom_aabb; _light.visible = false; body.add_child(_light)
static func _skin(turn_: Basis) -> ShaderMaterial: var m := Aloft.skin("aloft_sheet", {}); m.set_shader_parameter("turn", turn_); return m
# 初めて描く時に止まる物の見本 (prewarm.gd)。別世界の景色の分も、ここで頼む
static func stock() -> Array: return Prewarm.steps(Aloft.kit) + Prewarm.steps(kit) + Prewarm.steps(chips)
static func kit() -> Node3D:
	var n := MeshInstance3D.new(); n.mesh = Fx._keep("lacquer", _weave); n.material_override = _skin(Basis()); n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; return n
static func chips() -> Node3D: return Prewarm.grain(QuadMesh.new(), Shape.shader("aloft_chip", {}))   # 粒は、別の見本にする。一緒だと、粒の番でない時に形を外されて、エラーになる

# 面ごとに頂点を分けた網。形は aloft_sheet.gdshader が折る
static func _weave() -> ArrayMesh:
	var v := PackedVector3Array(); var c := PackedColorArray(); var uv := PackedVector2Array()
	var put := func(q: Array, kinds: Color) -> void: for k: Vector2i in q: v.append(Vector3(k.x, lerpf(LOW[k.x], HIGH[k.x], float(k.y) / ROWS), k.y)); uv.append(Vector2(0, v[-1].y)); c.append(kinds)
	var post := func(i: int) -> float: return 1.0 if i in [0, COLS] else .66 if i % 2 == 0 else .33
	var beam := func(j: int) -> float: return 1.0 if j in [0, ROWS] else .33
	for i in COLS: for j in ROWS:   # 斜めの折り目は、升ごとに向きを変える。COLOR の順は、向かいの角の番号
		var a := Vector2i(i, j); var b := Vector2i(i + 1, j); var d := Vector2i(i, j + 1); var e := Vector2i(i + 1, j + 1)
		if (i + j) % 2: put.call([a, d, b], Color(.33, beam.call(j), post.call(i))); put.call([b, d, e], Color(beam.call(j + 1), post.call(i + 1), .33))
		else: put.call([a, d, e], Color(beam.call(j + 1), .33, post.call(i))); put.call([a, e, b], Color(post.call(i + 1), beam.call(j), .33))
	var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_COLOR] = c; a[Mesh.ARRAY_TEX_UV] = uv; var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); return m

# 鏡から床へ落ちる光の幕。四隅は aloft_glass.gdshader が置く。両側から見える
static func _curtain() -> Mesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for q: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1), Vector2(0, 0), Vector2(0, 1), Vector2(1, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 1)]: st.set_normal(Vector3.UP); st.set_color(Color.WHITE); st.set_uv(q); st.add_vertex(Vector3(q.x, q.y, 0))
	st.index(); return st.commit()

# --- 体 ---
func _way() -> Vector3: return Vector3(sin(aim), 0, cos(aim))   # 表の向き
func _along() -> Vector3: return Vector3.UP * cos(tilt) + _way() * sin(tilt)
func bodies() -> Array[Vector4]:
	var out: Array[Vector4] = []
	for h: float in [18, 7, 28, 37]: var q := back * (_along() * h + Vector3.UP * (_high + 1.5 * sin(tilt))); out.append(Vector4(q.x, q.y, q.z, 5.5 if h < 30 else 4.0))
	return out
func _skin_at(c: Vector3, _r: float, eye: Vector3) -> Array[Vector3]: var d := (back.basis * (_way() * cos(tilt) - Vector3.UP * sin(tilt))).normalized(); d *= signf(d.dot(eye - c)) if d.dot(eye - c) else 1.0; return [c + d, d]   # 平らな板の、こちら側の面。1 m は、折り目のふくらみ
func soft() -> float: return 1.0 if act == "open" else .5

# --- 動き ---
func _sound(what: String, force: float, pitch: float, h := 15.0) -> void: g.sound.spells.hit(what, back * (_along() * h), p, force, pitch)
func enter(what: String) -> void:
	match what:
		"wake": aim -= PI; _flip = PI; _sound("push", .8, 1.5)
		"warn":
			turn += 1; var far := Vector2(_me.x, _me.z).length(); move = "spin" if turn % 2 == 0 and far < OUT + 4 else "sweep"; strike_sec = WAIT + SWEEP + .3 if move == "sweep" else 1.7; aim = atan2(_me.x, _me.z); _spun = 0; _flip = 0; g.sound.spells.warn("gather", back * (_along() * 15), p, 5.0, 1.3)
			if move == "sweep": _way2 = -_way2; for q in [["band", Vector4(sin(aim), cos(aim), ZONE, LONG)], ["ring", Vector4.ZERO]]: floor_.set_shader_parameter(q[0], q[1])
			else: floor_.set_shader_parameter("band", Vector4.ZERO); floor_.set_shader_parameter("ring", Vector4(NEAR_IN, OUT, 0, 0))
		"strike": _sound("push" if move == "sweep" else "swing", 1.0, 1.9 if move == "sweep" else .7)
func wounded() -> void:
	flash = 1; _sound("shatter", 1.2, 1.25); g.shake = maxf(g.shake, .6); var side := _way().cross(Vector3.UP)
	for i in 3: Shape.spray(p, back * (_along() * (10 + i * 9) + side * (i - 1) * 5), Color(.8, .12, .05), 22, 7, 1.6, back.basis * _way())
func ending(k: float) -> void:
	_bits.emitting = k > .30 and k < .68; _m.set_shader_parameter("peel", smoothstep(.28, .74, k)); _m.set_shader_parameter("melt", smoothstep(.76, 1.0, k))
	if k > .28 and not _said: _said = true; _sound("chorus", .9, .75, 20)
var _said := false

# 光の帯。なでる所の横の向きと、いまの帯の位置 (始まりの縁から、終わりの縁まで。印の外へは出ない)
func _side() -> Vector3: return Vector3(cos(aim), 0, -sin(aim))
func _beam() -> float: return lerpf(BEAM - ZONE, ZONE - BEAM, clampf((t - WAIT) / SWEEP, 0, 1)) if act == "strike" else BEAM - ZONE
func _mark(full: float, dark: float) -> void: floor_.set_shader_parameter("ring", Vector4(_beam(), _way2, full, dark) if move == "sweep" else Vector4(NEAR_IN, OUT, full, dark))
# 人が、床のこの印の中にいるか
func _struck(l: Vector3) -> bool:
	if absf(l.y) > 4: return false
	var flat := Vector2(l.x, l.z)
	if move == "sweep": var far := flat.dot(Vector2(sin(aim), cos(aim))); return far > INNER and far < LONG and absf(l.dot(_side()) * _way2 - _beam()) < BEAM and t > WAIT - .3 and t < WAIT + SWEEP
	var r := flat.length(); if r < NEAR_IN or r > OUT or t > SPIN: return false
	var off := fposmod(atan2(l.x, l.z) - aim - _spun - PI / 2, PI); return minf(off, PI - off) * r < 2.2   # 左右の羽のどちらか
func reach(me: Vector3) -> Vector3:
	var l := into * me; if not _struck(l): return Vector3.ZERO
	var v := (_side() * _way2 - Vector3(l.x, 0, l.z).normalized() * .6).normalized() if move == "sweep" else Vector3(l.z, 0, -l.x).normalized(); return back.basis * v * PUSH   # 帯は進む側へ、足場の内寄りに払う。回る板は回る向きへ払う

# いまの姿を、描き方へ渡す
func _lay() -> void:
	var a := aim + _spun + _flip; var f := Vector3(sin(a), 0, cos(a)); var side := Vector3.UP.cross(f); var rise := Vector3.UP * cos(tilt) + f * sin(tilt); var deep := 3.2 * sin(fold) * sin(tilt)   # 伏せた時、山折りの深さの分だけ浮く
	for q: Array in [["base", Vector3.UP * (_high + deep)], ["side", side], ["rise", rise], ["face", f * cos(tilt) - Vector3.UP * sin(tilt)], ["fold", fold], ["creases", creases], ["warn", heat], ["flash", flash]]: _m.set_shader_parameter(q[0], q[1])

func pose(me: Vector3, dt: float) -> void:
	_me = into * me; var l := _me; var dead := dying >= 0; var ease_ := func(from: float, to: float, sec: float) -> float: return lerpf(from, to, 1 - exp(-dt / sec))
	body.visible = cave.into(me) >= 0; if not body.visible: return
	var want := .75 + .08 * sin(born * .5); var bow := 0.0; var up := .8 + .6 * sin(born * .7); var hot := 0.0; var mark := 0.0; var quick := .7; var lit := 0.0; var thin := 0.0   # lit: 鏡から落ちる光の濃さ / thin: 鏡が空に溶ける割合
	var at := atan2(l.x, l.z); var eye := Vector2(l.x, l.z).length()
	if dead: want = 0.0; quick = 1.6; up = 2.0
	elif asleep: aim = lerp_angle(aim, at + PI + .25 * sin(born * .23), 1 - exp(-dt / 2.5))   # 鏡の側を向けている
	elif act == "wake": aim = lerp_angle(aim, at, 1 - exp(-dt / .7)); _flip = PI + PI * smoothstep(.5, 2.2, t); want = lerpf(.3, .6, smoothstep(.5, 2.6, t)); quick = .4   # 開いて、朱の面へひるがえる
	elif act == "warn":
		var k := smoothstep(0, warn_sec * .8, t); hot = k; mark = smoothstep(0, .5, t); quick = .45
		if move == "sweep": want = 1.0; up = 1.5 * k   # 朱の面を見せたまま、畳まれて伸びあがる
		else: want = .05; up = -.3
		_mark(t / warn_sec, mark)
	elif act == "strike":
		mark = 1 - smoothstep(.0, .35, t - (WAIT + SWEEP if move == "sweep" else SPIN)); hot = 1; quick = .2
		if move == "sweep": want = .22; up = 1.5; quick = .35; _flip = PI * smoothstep(0, WAIT * .65, t); lit = smoothstep(WAIT * .55, WAIT * .8, t) * mark; _spun = lerp_angle(_spun, atan2(_beam() * _way2, 24), 1 - exp(-dt / .25)); _mark(1 + lit, mark)   # ひるがえって開き、鏡が光を落とす。帯を追って、少し回る
		else: want = .05; up = -.3; _spun = TAU * smoothstep(0, 1, t / SPIN); _mark(1, mark)
	elif act == "open" and move == "sweep": var k := smoothstep(open_sec - 1.4, open_sec, t); want = .22; up = .6; _flip = PI + PI * k; thin = .8 * smoothstep(0, .9, t) * (1 - smoothstep(open_sec - 1.9, open_sec - 1.2, t)); quick = .5   # 立ったまま、鏡が空に溶ける。終わりに、朱の面がひるがえる
	elif act == "open": want = .95; bow = PI / 2 if t < open_sec - 1.2 else PI / 2 * (1 - smoothstep(open_sec - 1.2, open_sec, t)); up = .2; quick = .5   # 鏡を上にして伏せる
	else: aim = lerp_angle(aim, at, 1 - exp(-dt / 1.2))
	if act != "strike" and act != "warn": floor_.set_shader_parameter("ring", Vector4.ZERO)
	fold = ease_.call(fold, want, quick); tilt = ease_.call(tilt, bow, .35 if act == "open" else .5); _high = ease_.call(_high, up, .4); heat = ease_.call(heat, hot, .25); flash = maxf(0, flash - dt * 1.6)
	if act != "strike" and act != "warn": _spun = ease_.call(_spun, 0.0, .4) if move == "sweep" else 0.0
	if act == "" and not asleep: _flip = lerp_angle(_flip, 0, 1 - exp(-dt / .4))
	elif asleep: _flip = lerp_angle(_flip, 0, 1 - exp(-dt / 2.5))
	_light.visible = lit > 0; if lit > 0: for q: Array in [["foot", _side() * _way2 * _beam()], ["way", _way()], ["beam", Vector4(INNER, LONG, _high + 3, lit)]]: (_light.material_override as ShaderMaterial).set_shader_parameter(q[0], q[1])
	if not dead: _melt = ease_.call(_melt, thin, .15); _m.set_shader_parameter("melt", _melt)
	creases = creases.lerp(Vector3.ZERO if dead else DEEP[mini(stage, 3)] * (1.0 + .12 * sin(born * 1.3)), 1 - exp(-dt / (1.4 if dead else .25)))
	_lay()
	if g.on_foot() and not dead and act != "strike" and tilt < .4 and eye < 2.6 and l.y < 6: drift(back.basis * Vector3(l.x, 0, l.z).normalized() * 4, dt)   # 体の芯には入らせない
func _exit_tree() -> void: floor_.set_shader_parameter("ring", Vector4.ZERO)
