class_name Sheet extends Denizen
# 折り板。パムッカレの丘の奥の広間 (world/works.gd) の壁ぎわに立つ、継ぎ目のない磨いた真鍮の一枚板。気づくと、音もなく自分を折って、二つ折りの脚で返り歩く。
# 攻めは一つだけ: まっすぐ立ち上がり、倒れる所の床に影が落ちて、ふちが焼けて光り、その上へ倒れ込む。影の外へ出れば当たらない。倒れたあとは、伸びたまましばらく動けない
# 当たった技は、しわになって残り、そのたびに小さく折り込む。倒すと、自分を何度も折りたたんで手のひらほどになり、落ちて一度だけ鳴る
# 座標は空洞の節 (cave.node)。板の中では、x が幅、y が長さ (0 が床に着いた縁)。折り目は [縁からの距離, 傾き, 折る角] で、一つずつ、その先を全部回す。shaders/sheet.gdshader の vertex と同じ式
const FLOOR := -20.0; const MID := Vector3(2, FLOOR, -39); const HOME := Vector3(2, FLOOR, -50.6); const FREE := 9.0   # 床の高さ / 広間のまん中 / 立っている所 / 縁がまん中から離れてよい距離
const WIDE := 4.0; const LONG: Array[float] = [9.0, 7.8, 6.6, 6.6]   # 幅と、傷の段ごとの長さ
const LEAN := deg_to_rad(35); const FOLD := deg_to_rad(110)   # 二つ折りの脚の開き
const STEP := 1.8; const RISE := .9; const FALL := .3         # 一歩、起き上がり、倒れ込みの秒

var edge := HOME; var fwd2 := Vector3.BACK   # 床に着いた縁のまん中と、倒れる向き
var long := LONG[0]; var pitch := PI / 2; var creases: Array[Vector3] = []   # 床からの角 (0 で前に倒れ、直角で立つ) / 折り目
var _bend := [0.0, 0.0]; var _was := [0.0, 0.0]; var _turn := Vector3.BACK; var _minor: Array[Vector3] = []; var _walked := -1; var _hit := false
var _m: ShaderMaterial; var _shade: ShaderMaterial; var _mark: MeshInstance3D; var _jolt := 0.0; var _palm: Transform3D; var _size := Vector2(WIDE, LONG[0]); var _rang := 0; var _folds := 0

func _init(game: Game, planet: Planet, c: Cave, key: String) -> void:
	super(game, planet, c, key); wake_sec = 3.8; warn_sec = 1.8; strike_sec = .5; open_sec = 3.0; rest_sec = RISE + STEP * 2; near = 11; gone = 6.5; transform = c.node.transform
	var plane := PlaneMesh.new(); plane.size = Vector2.ONE; plane.subdivide_width = 15; plane.subdivide_depth = 35; plane.orientation = PlaneMesh.FACE_Z; plane.custom_aabb = AABB(Vector3(-20, -22, -58), Vector3(44, 26, 40))
	var skin := MeshInstance3D.new(); skin.mesh = plane; _m = Shape.shader("sheet"); skin.material_override = _m; _shade = Shape.shader("sheet_shade"); _m.next_pass = _shade; skin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(skin)
	var quad := PlaneMesh.new(); quad.size = Vector2.ONE; _mark = MeshInstance3D.new(); _mark.mesh = quad; _mark.material_override = Shape.shader("sheet_mark"); _mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; _mark.visible = false; add_child(_mark); _stand()

func _stand() -> void: edge = HOME; fwd2 = Vector3.BACK; pitch = PI / 2; creases = _even(0); _bend = [pitch, 0.0]; _walked = -1; _mark.visible = false
func _even(a: float) -> Array[Vector3]:
	var o: Array[Vector3] = []; for i in 5: o.append(Vector3(long * (i + 1) / 6, 0, a * (1 if i % 2 else -1)))
	return o   # 屏風折り
func _root() -> Transform3D: var x := fwd2.cross(Vector3.UP); var y := fwd2 * cos(pitch) + Vector3.UP * sin(pitch); return Transform3D(Basis(x, y, x.cross(y)), edge)
func spot(root: Transform3D, x: float, y: float) -> Vector3:   # 板の上の点が、いまある所
	var q := Vector3(x, y, 0)
	for i in range(creases.size() - 1, -1, -1): var c := creases[i]; if y > c.x + c.y * x: var o := Vector3(0, c.x, 0); q = o + (q - o).rotated(Vector3(1, c.y, 0).normalized(), c.z)
	return root * q
func bodies() -> Array[Vector4]:
	var o: Array[Vector4] = []; var root := _root(); for i in 6: var q := transform * spot(root, 0, long * (i + .5) / 6); o.append(Vector4(q.x, q.y, q.z, 1.5))
	return o
func _skin_at(c: Vector3, _r: float, eye: Vector3) -> Array[Vector3]: return [c, (eye - c).normalized()]   # 薄い板
func soft() -> float: return 1.0 if act == "open" or asleep else .4   # 伸びて倒れている間が、いちばんよく効く
func _sound(what: String, force: float, tone: float) -> void: g.sound.spells.hit(what, transform * (edge + Vector3.UP), p, force, tone)

func enter(what: String) -> void:
	_was = [pitch, creases[2].z if creases else 0.0]; _hit = false; _mark.visible = what == "warn" or what == "strike"
	match what:
		"wake": _sound("swing", .3, .6); rest_sec = RISE + STEP
		"warn": _settle(); _was = [pitch, creases[2].z]; g.sound.spells.warn("squeeze", transform * (edge + Vector3.UP), p, 6.0, 1.5)
		"": _walked = -1; rest_sec = RISE + STEP * (1 + randi() % 2)
	if asleep and what == "": _stand()

# 二つ折りの一歩が終わったら、先の縁を新しい足にして、板を上下さかさに読み直す。見た目は動かない
func _settle() -> void:
	if pitch > PI / 2 + .01: return
	if absf(pitch - (PI / 2 - LEAN)) > .02: return
	edge += fwd2 * long * sin(LEAN); pitch = PI / 2 + LEAN; creases = _main(FOLD)
func _main(a: float, small := 0.0) -> Array[Vector3]:   # まん中の折り目と、歩くたびに違う、細かな折り目
	var o: Array[Vector3] = []; for i in 5: o.append(Vector3(long / 2, 0, a) if i == 2 else Vector3(_minor[i].x * long, _minor[i].y * small, _minor[i].z * small) if _minor else Vector3(long * (i + 1) / 6, 0, 0))
	return o
func _shuffle() -> void: _minor = []; for i in 5: _minor.append(Vector3((i + 1) / 6.0 + randf_range(-.03, .03), randf_range(-.22, .22), randf_range(.5, 1.15) * (1 if randf() < .5 else -1)))
# 次の一歩の向き。人から板の半分ほどの所へ、人を踏まずに寄る
func _choose(me: Vector3) -> Vector3:
	var best := fwd2; var least := INF; var far := long * sin(LEAN)
	for i in 16:
		var d := Vector3.BACK.rotated(Vector3.UP, i * TAU / 16); var to := edge + d * far; var bad := absf(to.distance_to(me) - long * .55) + maxf(to.distance_to(MID) - FREE, 0) * 4 + (6.0 if Geometry3D.get_closest_point_to_segment(me, edge, to).distance_to(me) < 2.2 else 0.0) + .5 * d.angle_to(fwd2) + maxf(d.angle_to(fwd2) - 1.9, 0) * 9
		if bad < least: least = bad; best = d
	return best

func meets(me: Vector3) -> bool: return super(me) and (not asleep or p.works._fit > 2)   # 広間の壁と歯車を描く支度が済むまで、出会わない。灰色の岩の中で、場面が始まらないように
func pose(star: Vector3, dt: float) -> void:   # 大空間の床に下りるまでは、岩に隠れて見えない。描き始めるのも、それから
	transform = cave.node.transform; var me := transform.affine_inverse() * star; me.y = FLOOR; visible = not asleep or cave.into(star) > 170; _jolt = move_toward(_jolt, 0, dt * 3)
	if dying < 0:
		long = move_toward(long, LONG[stage], dt * 1.2)
		if asleep: creases = _even(0)
		else: match act:
			"wake":   # 屏風のように自分を折りたたみ、伸び上がって、二つ折りの脚になる
				var a := deg_to_rad(74) * (smoothstep(.3, 1.6, t) - smoothstep(1.8, 2.7, t)); var k := smoothstep(2.8, wake_sec - .05, t)
				if t < 2.8: creases = _even(2 * a); pitch = PI / 2 + a
				else: pitch = PI / 2 - LEAN * k; creases = _main(-FOLD * k)
			"warn": var k := smoothstep(0, .7, t); pitch = lerpf(_was[0], PI / 2, k) + .05 * smoothstep(.9, warn_sec, t); creases = _main(_was[1] * (1 - k)); if t < .9: _face(me, dt * 3)
			"strike":
				var k := clampf(t / FALL, 0, 1); pitch = lerpf(PI / 2 + .05, .012, k * k); creases = _main(0)
				if k >= 1 and not _hit: _hit = true; _slam()
			"open": pitch = .012 + .03 * absf(sin(t * 9)) * exp(-t * 3); creases = _main(0)
			"": _walk_on(me)
	else: _crush(dt)
	var root := _root() if dying < 0 else _palm; var low := 0.0
	if dying < 0:
		for x: float in [-WIDE / 2, 0.0, WIDE / 2]: for i in 7: low = maxf(low, FLOOR + .03 - spot(root, x, long * i / 6).y)
		root.origin.y += low
	for m: ShaderMaterial in [_m, _shade]: m.set_shader_parameter("root", Projection(root)); m.set_shader_parameter("size", Vector2(WIDE, long) if dying < 0 else _size); m.set_shader_parameter("folds", PackedVector3Array(creases)); m.set_shader_parameter("worn", float(stage)); m.set_shader_parameter("jolt", _jolt)
	var ready := clampf(t / warn_sec, 0, 1) if act == "warn" else 1.0 if act == "strike" else 0.0; _m.set_shader_parameter("heat", ready)
	if _mark.visible: _mark.transform = Transform3D(Basis(fwd2.cross(Vector3.UP) * (WIDE + 1.6), Vector3.UP, -fwd2 * (long + 1.6)), edge + fwd2 * long / 2 + Vector3.UP * .05); _mark.material_override.set_shader_parameter("ready", ready); _mark.material_override.set_shader_parameter("size", Vector2(WIDE, long))
	pos = heart()
	if g.on_foot() and act != "strike" and dying < 0 and gap(star + star.normalized()) < -.3: drift((star - pos).slide(star.normalized()).normalized() * 3, dt)   # 板の中には立てない

func _face(me: Vector3, most: float) -> void: var d := (me - edge) * Vector3(1, 0, 1); var a := fwd2.signed_angle_to(d, Vector3.UP); if d.length() > .5: fwd2 = fwd2.rotated(Vector3.UP, clampf(a, -most, most)).normalized()
func _walk_on(me: Vector3) -> void:
	if t < RISE: var k := smoothstep(0, RISE - .05, t); pitch = lerpf(_was[0], PI / 2 - LEAN, k); creases = _main(lerpf(_was[1], -FOLD, k)); return
	var n := int((t - RISE) / STEP)
	if n != _walked: pitch = PI / 2 - LEAN if _walked >= 0 or pitch < PI / 2 else pitch; _settle(); _walked = n; _shuffle(); _turn = _choose(me); _was = [fwd2, 0]; _sound("swing", .25, .75)
	var u := fposmod(t - RISE, STEP) / STEP; var k := smoothstep(0, .92, u); var side := cos(PI * k); var from: Vector3 = _was[0]; var spin := from.signed_angle_to(_turn, Vector3.UP)
	fwd2 = from.rotated(Vector3.UP, spin * smoothstep(.1, .9, k)); pitch = PI / 2 + LEAN * side; creases = _main(FOLD * side, sin(PI * k))

func _slam() -> void:
	_sound("impact", .55, 1.9); _sound("stab", .9, .45); g.shake = maxf(g.shake, .9 * smoothstep(30, 6, (transform * edge).distance_to(g.cam.position - p.position)))
	for i in 3: Shape.spray(p, transform * (edge + fwd2 * long * (i + .5) / 3 + Vector3.UP * .1), Color(.55, .5, .42), 8, 4, .8, p.position.direction_to(p.position + pos))
func reach(star: Vector3) -> Vector3:   # 倒れきる時に、線の中にいたか。近い側の外へ押し出す
	if t < FALL * .75: return Vector3.ZERO
	var l := transform.affine_inverse() * star - edge; var side := fwd2.cross(Vector3.UP); var x := l.dot(side); var y := l.dot(fwd2)
	return transform.basis * (side * (8.0 if x >= 0 else -8.0) + fwd2 * 2) if absf(x) < WIDE / 2 and y > -.2 and y < long and l.y < 3 else Vector3.ZERO
func strike(dmg: float, by := -1) -> bool:
	var ok := super(dmg, by); if ok: _jolt = 1; _sound("stab", .5, 1.5); Shape.spray(p, pos, Color(.8, .6, .25), 8, 6, .5)
	return ok
func wounded() -> void:
	if stage == 3: g.sound.music.hush(6, 0, 1.5, 3)   # 曲を引いて、折りたたむ音と、落ちて鳴る一度を聞かせる
	_sound("crush", .6, 1.6)
	if stage == 3: _mark.visible = false; _palm = _root(); _size = Vector2(WIDE, long); _folds = 0

# 終わり: 半分に、また半分にと自分を折りたたむ。手のひらほどになると、床に落ちて、一度だけ鳴る
const TURNS := 10
func _crush(_dt: float) -> void:
	var s := .25; var began := 0.0; var n := 0
	while n < TURNS and dying > began + _sec(n): began += _sec(n); n += 1
	while _folds < n:   # 折り終えた分だけ、小さな板に置き換える。次は、板を横に寝かせて、長いほうを折る
		_size.y /= 2; _folds += 1; _sound("swing", .3, 1.0 + _folds * .12)
		if _size.x > _size.y: _palm = _palm * Transform3D(Basis(Vector3.UP, Vector3.LEFT, Vector3.BACK), Vector3(_size.x / 2, _size.y / 2, 0)); _size = Vector2(_size.y, _size.x)
	var a := smoothstep(0, .9, (dying - began) / _sec(n)) * PI if n < TURNS else 0.0; creases = _even(0); for i in 5: creases[i] = Vector3(_size.y / 2, 0, a) if i == 2 else Vector3(_size.y * (0.0 if i < 2 else 2.0), 0, 0)
	if n < TURNS: var mid := _palm * Vector3(0, _size.y / 2, 0); _palm.origin.y += (FLOOR + maxf(1.3, _size.y / 2 + .1) - mid.y) * minf(_dt * 3, 1); return
	var f := dying - began; var h := maxf(1.3 - 4.9 * f * f, 0) if f < .515 else .22 * absf(sin((f - .515) * 9)) * exp(-(f - .515) * 5); _palm.origin.y = FLOOR + .05 + h; _palm.basis = _palm.basis.orthonormalized().slerp(Basis(Vector3.RIGHT, PI / 2), minf(_dt * 8, 1))
	if f > .515 and _rang == 0: _rang = 1; _sound("toll", .5, 1); _sound("stab", .3, 2.2)
static func _sec(n: int) -> float: return maxf(.62 - n * .05, .2)
