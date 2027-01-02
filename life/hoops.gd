class_name Hoops extends Denizen
# 無数の輪。氷河の奥の水晶の大空洞 (world/grotto.gd) にだけいる。体は、宙に止まった大小の金属の輪の群れで、目も手足もない
# 近づくと、近い輪から順にこちらを向く。攻めは、輪が一列に並んだ筒から放つ光の輪と、入れ子の球から床の印へ降る輪。どちらも、橙の光と床の円で前もって分かる
# どれだけ弱ったかは、割れて無くなった輪の数で分かる。最期は、残りの輪がみな床へ降り、大空洞の水晶が一度大きく鳴る
const MANY := 150; const BIG := 34        # 輪の数と、そのうち見上げる大きさのもの (形が細かい)
const FACE := 1.0        # 筒の向きが決まってから放つまでの秒。このあいだに横へよければ当たらない
const FLY := 42.0        # 光の輪の速さ (m/s)
const WIDE := 3.0        # 光の輪が床に当たる広さ (m)
const SECOND := .9       # 二本目の筒が、一本目から遅れる秒
const DROPS := 6; const FALL := .32; const STEP := .14   # 床の印の数 / 輪が落ちきるまでの秒 / 次が落ちるまでの間
const PUSH := 12.0
const SIGHT := 100.0     # 通路のここまで来てから描く。手前からは、壁に隠れて見えない
var into: Transform3D; var back: Transform3D   # 星の座標から氷河の座標へ、その逆
var heart_ := Vector3.ZERO; var room_: Glade
var rest := PackedVector3Array(); var size := PackedFloat32Array(); var own := PackedVector3Array()   # もとの所、半径、もとの向き
var at := PackedVector3Array(); var face := PackedVector3Array(); var heat := PackedFloat32Array(); var tone := PackedFloat32Array(); var lost := PackedByteArray()
var move := ""; var turn := 0            # いまの攻め "barrel" "twin" "drop" と、何回目か
var guns: Array[Array] = []              # 筒 [根もと, 狙う床, 並ぶ輪の番号, 放つ秒]
var drops: Array[Array] = []             # 降る輪 [床の印, 輪の番号]
var _me := Vector3.ZERO; var _gave := Vector3.ZERO; var _near := PackedInt32Array(); var _clock := 0.0; var _skip := 0; var _said := {}; var _need: Array = []   # 中の面の支度
var _sets: Array[MultiMeshInstance3D] = []; var _bolts: Array[MeshInstance3D] = []; var _skins: Array[ShaderMaterial] = []

# 部屋の側のこと: 床と水晶 (grotto.gd の Glitter)
class Glade:
	var gems: Grotto.Glitter; var floor_: ShaderMaterial
	func _init(node: Node3D) -> void:
		for c in node.get_children(): if c is Grotto.Glitter: gems = c
		floor_ = Grotto.mesh().surface_get_material(2)

func _init(game: Game, planet: Planet, c: Cave, key: String) -> void:
	super(game, planet, c, key); near = 5; wake_sec = 3.2; warn_sec = 3.4; quiet = .35; strike_sec = 2.4; open_sec = 3.6; rest_sec = 3.0; gone = 9.0
	back = c.node.transform; into = back.affine_inverse(); room_ = Glade.new(c.node); var spots: Dictionary = c.node.mesh.get_meta("spots"); heart_ = spots.heart; _scatter(spots.pillars); _build()
	_need = Prewarm.steps(Grotto.kit)
# 初めて描く時に止まる物の見本。中へ入る前に、離れた所で一つずつ支度しておく (prewarm.gd)
static func kit() -> Node3D:
	var ring: Mesh = Fx._keep("hoops1", _hoop.bind(24, 1.5)); var top := Grotto.flock(ring, Shape.shader("hoops", {})); var b := MeshInstance3D.new(); b.mesh = ring; b.material_override = Shape.shader("hoops", {"light": true})
	b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; top.add_child(b); return top

# --- 姿 ---
func _scatter(posts: Array) -> void:
	var r := RandomNumberGenerator.new(); r.seed = 6; var tries := 0
	while rest.size() < MANY and tries < 9000:
		tries += 1; var i := rest.size(); var s: float = [6.8, 5.6, 4.8, 4.2, 3.7, 3.4][i] if i < 6 else r.randf_range(1.7, 2.9) if i < BIG else r.randf_range(.45, 1.35)
		var a := r.randf() * TAU; var d := sqrt(r.randf()) * (6.5 if s > 3 else 14.5); var o := heart_ + Vector3(cos(a) * d, r.randf_range(4.4 + s, 25 - s), sin(a) * d * 1.25)
		if range(i).any(func(j: int) -> bool: return rest[j].distance_to(o) < (size[j] + s) * (.62 if s > 3 else .9)) or posts.any(func(q: Array) -> bool: return Geometry3D.get_closest_point_to_segment(o, q[0], q[1]).distance_to(o) < s + float(q[3]) + 1): continue
		rest.append(o); size.append(s); own.append(Vector3(sin(a * 7), r.randf_range(-.35, .35), cos(a * 7)).normalized())
	at = rest.duplicate(); face = own.duplicate(); heat.resize(rest.size()); tone.resize(rest.size()); lost.resize(rest.size())
# 半径1の輪。まわりを seg、断面を八つに刻む
static func _hoop(seg: int, thin: float) -> ArrayMesh:
	var cut := [[1.0, -.035], [1.0, .035], [.955, .055], [.915, .028], [.90, .009], [.90, -.009], [.915, -.028], [.955, -.055]]; var lip := [0.0, 0.0, 0.0, .45, 1.0, 1.0, .45, 0.0]; var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in cut.size():
		var m := (k + 1) % cut.size(); var p := Vector2(1 - (1 - cut[k][0]) * thin, cut[k][1] * thin); var q := Vector2(1 - (1 - cut[m][0]) * thin, cut[m][1] * thin); var nor := Vector2(q.y - p.y, p.x - q.x).normalized()
		for i in seg: for v in [[i, 0], [i, 1], [i + 1, 0], [i, 1], [i + 1, 1], [i + 1, 0]]:
			var a: float = v[0] * TAU / seg; var d := Vector3(cos(a), 0, sin(a)); var o := q if v[1] else p
			st.set_normal(d * nor.x + Vector3.UP * nor.y); st.set_color(Color(lip[m] if v[1] else lip[k], float(v[0]) / seg, 0)); st.add_vertex(d * o.x + Vector3.UP * o.y)
	st.index(); return st.commit()
func _build() -> void:
	for k in 2:
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.use_custom_data = true; mm.mesh = Fx._keep("hoops%d" % k, _hoop.bind([64, 24][k], [.8, 1.5][k])); mm.instance_count = BIG if k == 0 else rest.size() - BIG
		var m := MultiMeshInstance3D.new(); m.multimesh = mm; m.material_override = _skin({}); m.custom_aabb = AABB(heart_ - Vector3(40, 6, 45), Vector3(80, 50, 90)); m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; cave.node.add_child(m); _sets.append(m)
	for k in 2: var b := MeshInstance3D.new(); b.mesh = Fx._keep("hoops_light", _hoop.bind(48, 2.2)); b.material_override = _skin({"light": true}); b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; b.hide(); cave.node.add_child(b); _bolts.append(b)
func _skin(q: Dictionary) -> ShaderMaterial: var m := Shape.shader("hoops", q); _skins.append(m); return m
func _exit_tree() -> void:
	_still(); for n: Node in _sets + _bolts: if is_instance_valid(n): n.queue_free()

func _quake(v: float) -> void: if g: g.shake = maxf(g.shake, v)
func _alive() -> Array: return range(rest.size()).filter(func(i: int) -> bool: return lost[i] == 0)
func bodies() -> Array[Vector4]:
	var out: Array[Vector4] = []; for i: int in _alive(): var q := back * at[i]; out.append(Vector4(q.x, q.y, q.z, size[i]))
	return out
func core() -> Vector3: return home   # 輪は部屋いっぱいに散っているので、群れの真ん中
func in_sight(eye: Vector3, to: Vector3) -> bool: return to.distance_to(home) < 1 and _inside(eye) or super(eye, to)   # 部屋の中なら、柱のかげでも、ほかの輪が見えている
# 輪は部屋じゅうに散っているので、見ている先にある、近い輪を選ぶ。金属は縁にしかないので、見ている所にいちばん近い縁を返し、輪のまん中と向きも添える
func face_at(eye: Vector3, look: Vector3) -> Array[Vector3]:
	var best := Vector4(); var score := INF
	for b: Vector4 in bodies(): var d := Vector3(b.x, b.y, b.z) - eye; var k := look.angle_to(d) + d.length() * .018; if k < score: score = k; best = b
	if score == INF: return [home, -look]
	var c := Vector3(best.x, best.y, best.z); var r := best.w; var l := into * c; var i: int = _alive().reduce(func(a: int, b: int) -> int: return a if at[a].distance_to(l) <= at[b].distance_to(l) else b); var f := (back.basis * face[i]).normalized(); var d := (eye + look * maxf((c - eye).dot(look), 0) - c).slide(f); if d.length() < .3: d = c.slide(f)   # まん中を見ていれば、上の縁。下は床の結晶にふさがれやすい
	d = d.normalized(); var rim := c + d * r * .96; return [rim + (eye - rim).normalized() * r * .05, (eye - rim).normalized(), c, f]
func stagger(where: Vector3) -> void:
	super(where); var l := into * where
	for i: int in _alive(): var far := at[i].distance_to(l); if far < 9: at[i] += (Vector3.UP * 1.6 + (at[i] - l).normalized() * .8) * (1 - far / 9)   # 下から突き上げられて、輪が跳ねる
func sheer() -> bool: return true
func soft() -> float: return 1.6 if act == "open" else 1.0

# --- 毎コマ ---
func pose(me: Vector3, dt: float) -> void:
	var l := into * me; _me = l; _clock += dt; _skip += 1
	var here := cave.into(me) >= SIGHT; for m in _sets: m.visible = here
	if room_.gems and room_.gems.bare and g and g.prewarm.ready(_need): room_.gems.clad()
	if asleep and act == "" and dying < 0 and (not here or l.distance_to(heart_) > 60 and _skip % 6): return   # 洞窟の外からは見えない。遠い窓から見える間は、たまに動かせば足りる
	if dying < 0: _shed()
	if act == "strike" and dying < 0: _fly(l)
	var fast := 1.6; var i := 0; var order := _near; var turned := 0.0 if asleep else clampf(t / wake_sec, 0, 1) if act == "wake" else 1.0
	var goal := rest.duplicate(); var way := own.duplicate(); var hot := PackedFloat32Array(); hot.resize(rest.size()); hot.fill(.10); var hue := PackedFloat32Array(); hue.resize(rest.size())
	for k in order.size():   # 近い輪から順に、こちらを向く
		i = order[k]; goal[i] = rest[i] + Vector3(0, .28 * sin(_clock * .45 + i * 1.7), 0); var on := clampf((turned * (order.size() + 14) - k) / 14.0, 0, 1)
		way[i] = own[i].rotated(Vector3.UP, .22 * sin(_clock * .2 + i)).lerp((l + Vector3.UP * 1.2 - at[i]).normalized() * (1.0 if own[i].dot(l - at[i]) >= 0 else -1.0), on); hot[i] = lerpf(.10, .62, on)
	if act in ["warn", "strike", "open"] and dying < 0:
		fast = 4.5; if act == "warn": _aim(l)
		for q in guns: _line(q, goal, way, hot, hue)
		if move == "drop": _ball(goal, way, hot, hue); fast = 14.0 if act == "strike" else 4.5
	if dying >= 0: fast = 1.5; _sink(goal, way, hot)
	var by := 1 - exp(-fast * dt)
	for j in rest.size():
		at[j] = at[j].lerp(goal[j], by); face[j] = (face[j] + (way[j] - face[j]) * by).normalized(); heat[j] += (hot[j] - heat[j]) * minf(by * 1.6, 1); tone[j] += (hue[j] - tone[j]) * minf(by * 1.6, 1)
	_draw()

func _draw() -> void:
	var home_ := cave.node.global_transform.affine_inverse() if cave.node.is_inside_tree() else Transform3D.IDENTITY; for m in _skins: m.set_shader_parameter("home", home_)
	for k in 2:
		var n := _sets[k].multimesh.instance_count; var b := PackedFloat32Array(); b.resize(n * 20)
		for j in n:
			var i := j + k * BIG; var y := face[i]; var x := y.cross(Vector3(.21, .32, .93)).normalized(); var z := x.cross(y); var s := size[i] * (0.0001 if lost[i] else 1.0); var o := j * 20; var c := at[i]
			b[o] = x.x * s; b[o + 1] = y.x * s; b[o + 2] = z.x * s; b[o + 3] = c.x; b[o + 4] = x.y * s; b[o + 5] = y.y * s; b[o + 6] = z.y * s; b[o + 7] = c.y; b[o + 8] = x.z * s; b[o + 9] = y.z * s; b[o + 10] = z.z * s; b[o + 11] = c.z
			b[o + 12] = 1; b[o + 13] = 1; b[o + 14] = 1; b[o + 15] = 1; b[o + 16] = heat[i]; b[o + 17] = tone[i]; b[o + 18] = fposmod(i * .618, 1)
		_sets[k].multimesh.buffer = b

# --- 攻め ---
func enter(what: String) -> void:
	_said = {}; _gave = Vector3.ZERO
	match what:
		"wake": _sort(); _ring(heart_ + Vector3.UP * 12, .5, .5)
		"warn":
			_still(); turn += 1; move = ["barrel", ["drop", "barrel"][turn % 2], ["twin", "drop"][turn % 2], "barrel"][stage]; guns.clear(); drops.clear(); warn_sec = 3.4 if move != "drop" else 3.8; strike_sec = 1.7 if move == "barrel" else 1.7 + SECOND if move == "twin" else FALL + STEP * DROPS + .5
			_sort(); if g: g.sound.spells.hit("strain", back * (heart_ + Vector3.UP * 12), p, 1.0, 3.4 / warn_sec)   # 長い前ぶれでは、低く長く
		"open": _still()
		"": _still(); guns.clear(); drops.clear(); move = ""
func _still() -> void:
	_mark([]); for b in _bolts: b.hide()
	room_.floor_.set_shader_parameter("bolts", PackedVector4Array([Vector4.ZERO, Vector4.ZERO]))
func _sort() -> void: var l := _me; var a := range(rest.size()); a.sort_custom(func(i: int, j: int) -> bool: return rest[i].distance_squared_to(l) < rest[j].distance_squared_to(l)); _near = PackedInt32Array(a)
func _ring(where: Vector3, force: float, pitch: float) -> void: p.rang.emit("chime", back * where, force, pitch)

# 予兆の間: 筒は人を追い、放つ FACE 秒前に向きが決まる。床の印も、そこで止まる
func _aim(l: Vector3) -> void:
	var foot := Vector3(l.x, heart_.y + .3, l.z); var off := (foot - heart_) * Vector3(1, 0, 1); foot = heart_ + off.limit_length(26) + Vector3.UP * .3
	if move == "drop":
		if drops.is_empty() and t > warn_sec - 1.9:   # 一つは足もと、あとは間を 7 m 以上あけて。すき間へ出ればよい
			var ids := _alive(); ids.sort_custom(func(i: int, j: int) -> bool: return absf(size[i] - 2.6) < absf(size[j] - 2.6)); var spots: Array[Vector3] = [foot]
			for k in 200: if spots.size() < mini(DROPS, ids.size()): var a := randf() * TAU; var o := foot + Vector3(cos(a), 0, sin(a)) * randf_range(7, 17); if ((o - heart_) * Vector3(1, 0, .8)).length() < 17 and spots.all(func(s: Vector3) -> bool: return s.distance_to(o) > 7): spots.append(o)
			for k in spots.size(): drops.append([spots[k], ids[k]])
		_mark(drops.map(func(q: Array) -> Vector4: return Vector4(q[0].x, q[0].z, size[q[1]] + .3, clampf(1 - (warn_sec - t) / 1.9, 0, 1)))); return
	if guns.is_empty():
		var ids := Array(_near).filter(func(i: int) -> bool: return lost[i] == 0 and size[i] < 3.6 and size[i] > .8); var each := mini(22, ids.size()) if move == "barrel" else mini(13, ids.size() / 2)
		for k in 1 if move == "barrel" else 2: var set_ := ids.slice(k * each, (k + 1) * each); set_.sort_custom(func(i: int, j: int) -> bool: return size[i] > size[j]); guns.append([Vector3.ZERO, foot, set_, warn_sec + k * SECOND])
	for k in guns.size():
		var q := guns[k]; if t < float(q[3]) - FACE: q[1] = foot
		var side := (foot - heart_).cross(Vector3.UP).normalized() * (0.0 if move == "barrel" else 9.0 if k else -9.0); q[0] = heart_ + Vector3.UP * 14 - off.normalized() * 6 + side
	_mark(guns.map(func(q: Array) -> Vector4: return Vector4(q[1].x, q[1].z, WIDE, clampf(t / float(q[3]), .02, 1))))
func _line(q: Array, goal: PackedVector3Array, way: PackedVector3Array, hot: PackedFloat32Array, hue: PackedFloat32Array) -> void:
	var from: Vector3 = q[0]; var to: Vector3 = q[1]; var d := from.direction_to(to); var ids: Array = q[2]; var long := maxf(from.distance_to(to) - 7, 6); var k := clampf(t / float(q[3]), 0, 1) if act == "warn" else 1.0
	for j in ids.size():
		var i: int = ids[j]; var s := float(j) / maxi(ids.size() - 1, 1); goal[i] = from + d * long * s; way[i] = d if face[i].dot(d) >= 0 else -d
		var lit := smoothstep(s - .15, s + .05, k * 1.1); hot[i] = .35 + lit * .75 if act != "open" else .16; hue[i] = 1.0 if act != "open" else 0.0
		if act == "strike":   # 光の輪が通る所だけ、筒の輪が白く光る。来る速さと、次の間が、正面からも分かる
			var by := exp(-absf((t - float(q[3]) + warn_sec) * FLY - long * s) / 2.0); hot[i] = .22 + 1.3 * by; hue[i] = 1 - by; heat[i] = hot[i]; tone[i] = hue[i]
func _ball(goal: PackedVector3Array, way: PackedVector3Array, hot: PackedFloat32Array, hue: PackedFloat32Array) -> void:
	var c := heart_ + Vector3.UP * 14; var flat := smoothstep(warn_sec - 1.9, warn_sec - 1.0, t) if act == "warn" else 1.0; var used := {}
	for q in drops: used[q[1]] = q[0]
	for i in rest.size():
		if act == "open" and not used.has(i): continue
		var spin := Vector3.UP.rotated(Vector3.RIGHT.rotated(Vector3.UP, i * 2.4), _clock * (.9 + .4 * sin(i)) + i); goal[i] = c + Vector3.UP * (size[i] * .2 * sin(i * 5.0)); way[i] = spin.lerp(Vector3.UP, flat).normalized(); hot[i] = .55; hue[i] = flat * .4
	for k in drops.size():
		var q := drops[k]; var i: int = q[1]; var s := (t - k * STEP) / FALL if act == "strike" else 0.0 if act == "warn" else 1.0
		goal[i] = (q[0] as Vector3) + Vector3.UP * lerpf(12, .15, clampf(s, 0, 1)); way[i] = Vector3.UP; hot[i] = 1.1 if act != "open" else .16; hue[i] = 1.0 if act != "open" else 0.0

# 床に描く円 (grotto.gdshader の marks) [x, z, 半径, 満ちた割合]
func _mark(all: Array) -> void:
	var a := PackedVector4Array(all.slice(0, 7)); while a.size() < 7: a.append(Vector4.ZERO)
	room_.floor_.set_shader_parameter("marks", a); room_.floor_.set_shader_parameter("marked", all.size())

# 飛ぶ輪と降る輪を進め、人に当たっていれば、押す向きを _gave に残す。人に当たった後も、輪は最後まで飛ぶ
func reach(_m: Vector3) -> Vector3: return back.basis * _gave * PUSH
static func _off(gap: Vector3, other: Vector3) -> Vector3: return gap.normalized() if gap.length() > .3 else other   # 真ん中に立つ人は、離れる向きが決まらないので other へ
func _fly(l: Vector3) -> void:
	var chest := l + Vector3.UP * .9; var gave := Vector3.ZERO
	if move == "drop":
		for k in drops.size():
			var land := k * STEP + FALL; if t < land or t > land + .16: continue
			var o: Vector3 = drops[k][0]; if not _said.has(k): _said[k] = true; _ring(o, .8, [1.0, 1.122, 1.335, 1.498, 1.782, 2.0][k % 6]); Shape.spray(cave.node, o, Color(.2, .4, .5), 10, 9, .7, Vector3.UP, .5, Color(.3, .75, 1)); _quake(.7)
			var gap := (l - o) * Vector3(1, 0, 1); if gap.length() < size[drops[k][1]] + .3 and l.y - o.y < 3: gave = _off(gap, Vector3.BACK)
	for k in guns.size():
		var q := guns[k]; var from: Vector3 = q[0]; var to: Vector3 = q[1]; var s := t - (float(q[3]) - warn_sec); var far := from.distance_to(to); var b := _bolts[k]; if s < 0: continue
		var gone_ := s * FLY; var d := from.direction_to(to); var along := (d * Vector3(1, 0, 1)).normalized(); var over := gone_ - far; b.visible = over < 14
		if over < 0:
			b.transform = Transform3D(Basis(Quaternion(Vector3.UP, d)).scaled(Vector3.ONE * 2.2), from + d * gone_)
			if chest.distance_to(b.position) < 2.4: gave = along
		else:
			b.transform = Transform3D(Basis.from_scale(Vector3(1, .4, 1) * lerpf(2.2, WIDE + 1.5, minf(over / 14, 1))), to + Vector3.UP * .25)
			if not _said.has(k): _said[k] = true; _ring(to, 1.0, .75); p.rang.emit("shatter", back * to, .5, 1.3); _quake(1.4); Shape.spray(cave.node, to, Color(.2, .4, .5), 26, 13, 1.0, Vector3.UP, .6, Color(.3, .75, 1))
			var gap := (l - to) * Vector3(1, 0, 1); if over < 8 and gap.length() < WIDE and l.y - to.y < 2.5: gave = _off(gap, along)
	_gave = gave; room_.floor_.set_shader_parameter("bolts", PackedVector4Array(_bolts.map(func(b: MeshInstance3D) -> Vector4: return Vector4(b.position.x, b.position.y, b.position.z, 1.0 if b.visible else 0.0))))

# --- 傷 --- 残りの力に合わせて、近い輪から割れて落ちる。いちばん大きい六つは最期まで残る
func _shed() -> void:
	var want := int((1 - clampf(hp / row[5], 0, 1)) * (rest.size() - 6)); var have := 0; for v in lost: have += v
	if want <= have: return
	if _near.is_empty(): _sort()
	var n := 0
	for i in _near:
		if have >= want: break
		if lost[i] or i < 6: continue
		lost[i] = 1; have += 1; n += 1
		if n <= 8: Shape.spray(cave.node, at[i], Color(.16, .13, .22), 6 + int(size[i] * 5), 5, .5 + size[i] * .25, Vector3.UP, 1, Color(.6, .85, 1))
		if n <= 3: _ring(at[i], .7, [.75, .891, 1.122][n - 1])
func wounded() -> void:
	if stage == 3: enter(""); g.sound.music.hush(6, 0, 1.5, 3)   # 曲を引いて、大空洞が一度鳴るのを聞かせる
	_quake(1.6); p.rang.emit("chorus", back * (heart_ + Vector3.UP * 12), .7, 1.0)

# 最期: みな水平になって床へ降り、大空洞が一度大きく鳴って、静かに光を失う
func ending(k: float) -> void:
	if k > .38 and not _said.has("end"): _said["end"] = true; room_.gems.toll(1.5)
func _sink(goal: PackedVector3Array, way: PackedVector3Array, hot: PackedFloat32Array) -> void:
	var k := clampf(dying / gone, 0, 1)
	for i in rest.size(): goal[i] = Vector3(rest[i].x, heart_.y + .45 + .05 * (i % 5) - 3.0 * smoothstep(.75, 1.0, k), rest[i].z); way[i] = Vector3.UP; hot[i] = .3 + 1.0 * smoothstep(.3, .42, k) * smoothstep(.85, .5, k)
