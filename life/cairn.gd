class_name Cairn extends Monsters.Foe
# 巨神の体。地面から空へ連なって浮く、岩と土と根のかけらで、どれもつながっていない。一つの向きから見た時だけ、かけらが重なって、細く引き伸びた、立っている何かの影になる
# 作り方: 先に、正面から見た影の縁 (STRANDS) を決めて細かく分け、ひとつずつを、見る人の目から出る線に沿って、手前か奥へ大きくずらす。目の所からは重なって見え、よそからは、ただの高い列に見える
# 動きは下から上へ順に遅れて伝わる (_root, _aim)。人に気づくと、重なる向き (_aim) を人へ合わせてくる。合うのは一瞬で、端からほどけかけては、また合う (_slip)
const TALL := 2.849; const WIDE := 1.061   # 大きさ1のときの背丈と、中心から端まで
const DEEP := 19.0       # 手前と奥へずらす幅 (m)。大きいほど、少し動いただけでほどける
const HOLD := 1.5        # 初めに、ぴたりと合っている秒
const TWIST := .62       # ほどけきった時に、かけらが柱のまわりを回っている角
const ALIGN := 1.9       # 倒れてから、並びがそろって立っている秒
const POUR := 1.5        # そのあと、てっぺんから足もとまで、支えを失っていく秒
const PULL := 24.0       # 落ちる速さの増え方 (m/s²)
const STAY := 5.0        # 落ちたかけらが、積もってから沈みはじめるまで
const SHED := .3         # 倒れる寸前までに、こぼれ落ちるかけらの割合
const LAYERS := 12
# 影を作る、たてに長い筋: [影の中の点…], 根もとの太さ, 先の太さ, 先に端へ近い (0 芯 〜 1 端)。大きさ 30.8 のときの m。x は、見る人から見て右
# 首から足先まで、ひと続き。肩も腰も張らず、左右はそろえない。中は空いていて、向こうの空が見える。下は根のようにほどけて、地面に入る
const STRANDS := [
	[[Vector2(.6, 74), Vector2(-2.2, 68), Vector2(-4.0, 57), Vector2(-3.4, 42), Vector2(-4.0, 27), Vector2(-6.0, 12), Vector2(-9.0, -3)], 1.9, 1.3, .3],   # 左の縁
	[[Vector2(2.6, 74), Vector2(4.6, 66), Vector2(5.0, 54), Vector2(4.4, 39), Vector2(3.6, 25), Vector2(5.6, 12), Vector2(8.0, -3)], 1.9, 1.2, .3],   # 右の縁
	[[Vector2(1.4, 72), Vector2(.2, 60), Vector2(1.0, 46), Vector2(.2, 33)], 1.9, 1.5, .1],   # 芯。まばら
	[[Vector2(-.6, 34), Vector2(-1.8, 18), Vector2(-2.4, -3)], 1.4, .7, .5], [[Vector2(1.8, 32), Vector2(2.2, 15), Vector2(1.6, -3)], 1.4, .7, .5], [[Vector2(4.0, 20), Vector2(9.4, 8), Vector2(14, -3)], .9, .5, .9],   # ほどけた根
	[[Vector2(1.4, 72), Vector2(2.0, 79.5)], 1.05, .9, .6], [[Vector2(2.4, 80.2), Vector2(3.4, 82.5), Vector2(4.8, 85)], 1.75, 1.5, .9],   # 細い首と、傾いた、とても小さい頭
	[[Vector2(-2.6, 67), Vector2(-7.6, 60), Vector2(-10.2, 46), Vector2(-12.0, 29), Vector2(-15.0, 13), Vector2(-16.5, -3)], 1.6, .8, .8],   # 地面まで届く腕
	[[Vector2(5.0, 66), Vector2(9.0, 60), Vector2(11.2, 51), Vector2(11.4, 46)], 1.5, .4, 1.0]]   # 途中で消える腕
enum {ROCK, SOIL, ROOT}

class Bit:
	var at: Vector2; var z: float; var size: float; var turn: Basis; var high: float; var edge: float; var set_: MultiMesh; var i: int; var sway: float; var now: Vector3   # 影の中の所、ずらす奥行き、太さ、向き、足もと 0 〜 てっぺん 1、端の近さ、揺れのずれ、いまの所 (星の座標)
	var wait := INF; var from := Transform3D(); var loose := false; var low: float; var end: float; var spin: Vector3; var out: Vector3   # 落ちる時: 落ちはじめる時刻 (born)、その時の置き方、落ちた所の高さ、落ちきるまでの秒、回り、それる速さ
static var _plan: Array = []   # 並びは、どの一体も同じ
var _bits: Array[Bit] = []; var _order: Array[Bit] = []; var _lost := 0; var _root: PackedVector3Array = []; var _aim: PackedVector3Array = []   # 高さの段ごとの、足もとの所と、重なる向き
var _turn := Vector3.ZERO; var _eye_at := Vector3.ZERO; var _skins: Array[ShaderMaterial] = []
var _slip := 0.0; var _far := 0.0; var _beat := 0.0; var _calm := 0.0; var _met := false; var _turnabout := 0   # ほどけ具合、その行き先、次に変わるまでの秒 / 揺れの止まり具合 / こちらを見ている / 今度のコマに並べる組

func _init(k: String, at: Vector3, face: Vector3) -> void:
	super("", at, face); kind = k; row = Monsters.KINDS[k].duplicate(); base = row[4]; var grow: float = Monsters.GROW[k]; row[4] *= grow; row[6] *= sqrt(grow); hp = row[5]
	fwd = face; want = face; way = face; tall = TALL; girth = WIDE; gone = ALIGN + POUR + 3.0 + STAY + 2.0
	var up := at.normalized(); _turn = face.slide(up).normalized().rotated(up, 1.3)
	for i in LAYERS + 1: _root.append(at); _aim.append(_turn)
	_build()

# --- 姿 ---
static func plan() -> Array:   # [[影の中の所, 奥行き, 太さ, 長さ, 筋の向き, 種類, 端の近さ], …]
	if not _plan.is_empty(): return _plan
	var r := RandomNumberGenerator.new(); r.seed = 11
	for s in STRANDS:
		var line := Curve2D.new(); for q: Vector2 in s[0]: line.add_point(q)
		var all := line.get_baked_length(); var go := 0.0; var core: bool = s[3] < .2
		while go < all:
			var q := go / all; var w := lerpf(s[1], s[2], q); var luck := r.randf(); var kind := ROOT if luck < .26 else SOIL if luck < .58 else ROCK
			var long := w * (r.randf_range(4.5, 8.0) if kind == ROOT else r.randf_range(2.4, 4.6) if kind == SOIL else r.randf_range(1.2, 3.4)); var wide := w * (r.randf_range(.9, 1.3) if kind != ROCK else r.randf_range(.55, 1.5))
			var o := line.sample_baked(go); var way_ := (line.sample_baked(minf(go + 1, all)) - line.sample_baked(maxf(go - 1, 0))).normalized(); var side := way_.orthogonal() * r.randf_range(-.45, .45) * w
			_put(r, o + side, wide, long, way_.rotated(r.randfn(0, .10)), kind, maxf(s[3], smoothstep(.72, 1.0, o.y / 86) * .8 + smoothstep(.3, 0, o.y / 86) * .6))
			if r.randf() < .25: _put(r, o - side * r.randf_range(1.5, 3.0), w * r.randf_range(.2, .4), w * r.randf_range(.3, .9), way_, ROCK, s[3])   # 小石
			go += long * (r.randf_range(.9, 1.5) if core else r.randf_range(.28, .5))   # 次のかけらと、たてに大きく重ねる。横の切れ目を作らない
	return _plan
# 奥行きは、近くのかけらから最も離れる所を選ぶ。かけら同士が触れず、よそから見ると影がほどける
static func _put(r: RandomNumberGenerator, o: Vector2, wide: float, long: float, way_: Vector2, k: int, edge: float) -> void:
	var best := 0.0; var far := -1e9
	for i in 14:
		var z := r.randf_range(-DEEP, DEEP); var near := 1e9
		for q in _plan: near = minf(near, Vector3(o.x - q[0].x, maxf(absf(o.y - q[0].y) - (long + q[3]) * .5, 0), z - q[1]).length() - wide - q[2])
		if near > far: far = near; best = z
	_plan.append([o, best, wide, long, way_ if way_.y > 0 else -way_, k, edge])

func _build() -> void:
	var all := plan(); var r := RandomNumberGenerator.new(); r.seed = 3; var n := [0, 0, 0]; var sets := shapes(self); _skins = [sets[0].material_override, sets[1].material_override]
	for k in 3: sets[k].multimesh.instance_count = all.filter(func(q): return q[5] == k).size()
	for q in all:
		var b := Bit.new(); var k: int = q[5]; b.at = q[0]; b.z = q[1]; b.size = q[2]; b.high = clampf(q[0].y / 86, 0, 1); b.edge = q[6]; b.set_ = sets[k].multimesh; b.i = n[k]; n[k] += 1; b.sway = r.randf() * TAU
		var w: float = q[2]; var long: float = q[3]; var y := Vector3(-q[4].x, q[4].y, 0); var lie := Basis(y.cross(Vector3.BACK).normalized(), y, Vector3.BACK).orthonormalized()   # たての筋に沿って立てる
		b.turn = lie * Basis(Vector3.UP, r.randf() * TAU) * Basis.from_scale([Vector3(w * 1.9, long * .95, w * 1.9), Vector3.ONE, Vector3(w * 1.8, long * .5, w * 1.8)][k])
		if k == SOIL: b.turn = lie * Basis(Vector3.BACK, PI * (r.randi() % 2)) * Basis(Vector3.UP, r.randfn(0, .5)) * Basis.from_scale(Vector3(w * 1.25, long * .68, w * .5))   # 薄い板は、広い面をこちらへ
		b.spin = Vector3(r.randfn(), r.randfn(), r.randfn()).normalized() * r.randf_range(.4, 1.5); b.out = Vector3(r.randfn(), 0, r.randfn()) * 2.2
		b.set_.set_instance_custom_data(b.i, Color(0, r.randf(), 0)); _bits.append(b)
	_order = _bits.duplicate(); for i in _order.size(): var j := r.randi_range(0, i); var b := _order[i]; _order[i] = _order[j]; _order[j] = b

# 岩、土、根の、形と肌。まとめて三度で描く
static func shapes(to: Node3D) -> Array[MultiMeshInstance3D]:
	var skins := [Shape.shader("cairn", {"ground": Beasts.ground(), "rocky": 1.0}), Shape.shader("cairn", {"ground": Beasts.ground()})]; var out: Array[MultiMeshInstance3D] = []
	for k in 3:
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true; mm.mesh = Shape.stone() if k == ROCK else Fx._keep("crumb", Clods._crumb) if k == SOIL else Fx._keep("cairn_root", _roots)
		var m := MultiMeshInstance3D.new(); m.multimesh = mm; m.material_override = skins[mini(k, 1)]; m.custom_aabb = AABB(Vector3.ONE * -130, Vector3.ONE * 260); to.add_child(m); out.append(m)
	return out
static func sample() -> Node3D:   # 描き方の支度に使う見本 (prewarm.gd)
	var n := Node3D.new(); for m in shapes(n): m.multimesh.instance_count = 1; m.multimesh.set_instance_transform(0, Transform3D())
	return n

# 土から抜けた根のひとかたまり。太い根が二本よじれ、細い根が一本、下へ抜ける。大きさ 1 で、上下におよそ 2。数が多いので、面は少なく
static func _roots() -> ArrayMesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); st.set_smooth_group(0); st.set_uv(Vector2(2, 0))
	for k in 3:
		var thick := .21 if k < 2 else .10; var n := 4; var a := k * 2.4; var rings := []
		for i in n + 1:
			var q := float(i) / n; var y := lerpf(1.0 - .15 * k, -1.0 - .2 * k, q); var c := Vector3(cos(a + q * 3.1), 0, sin(a + q * 2.3)) * (.16 + .30 * sin(q * PI * (1.0 + .3 * k)) * (1 if k % 2 else -1)) + Vector3.UP * y
			var w := thick * (1 - q * .8) * (1 + .35 * sin(i * 2.7 + k)); rings.append([0, 1, 2].map(func(j): return c + Vector3(cos(j * TAU / 3), .3 * sin(j * 2.0), sin(j * TAU / 3)) * w))
		for i in n: for j in 3: for v in [[0, 0], [0, 1], [1, 0], [0, 1], [1, 1], [1, 0]]: st.add_vertex(rings[i + v[0]][(j + v[1]) % 3])
	st.generate_normals(); return st.commit()

func dye(p: Planet) -> void:   # いる所の土と岩の色。苔むした姿 (haunts.gd) は、苔も
	for m in _skins:
		Beasts.dye(m, p, pos.normalized(), form)
		for q in Haunts.FORMS.get(form, {}).get("look", {}): m.set_shader_parameter(q, Haunts.FORMS[form].look[q])

# --- 動き ---
func footing() -> float: return 0.0   # 足はない。地も踏まない
func sway() -> void: pass
func within(at: Vector3, r: float) -> bool:   # すき間も体のうち。かけらの列をまるごと囲む筒で受ける
	return super(at, r) or Geometry3D.get_closest_point_to_segment(at, pos, crown()).distance_to(at) < r + big() * .85

func tick(p: Planet, me: Vector3, dt: float) -> void:
	if born == 0: dye(p)
	if dying >= 0: _die(p, me, dt); return
	super(p, me, dt); var up := pos.normalized(); transform = Transform3D(Basis(), pos)
	if peer and not _met: _slip = 0; _far = 0; _beat = HOLD
	_met = peer
	if peer and (_far > 0 or _calm >= 1): _beat -= dt   # 合っている秒は、ぴたりと合ってから数える
	if peer and _beat < 0:   # ほどけかけては、また合う。間はそろえない
		_far = randf_range(.4, 1) if _far == 0 else 0.0; _beat = randf_range(1.2, 2.8) if _far > 0 else randf_range(.4, HOLD)
	_slip = move_toward(_slip, maxf(_far, minf(hurt * 2, .7)) if peer else 0.0, dt * (.55 if _far > 0 else .9))
	var goal := (me - pos).slide(up).normalized() if peer else fwd.slide(up).normalized().rotated(up, 1.3 + .5 * sin(born * .11)); _turn = _turn.slide(up).normalized()
	var off := _turn.signed_angle_to(goal, up); _turn = _turn.rotated(up, signf(off) * minf(absf(off), clampf(absf(off) * 2, .12, 2) * dt)); _eye_at = me
	if _root[0].distance_to(pos) > 60: _root.fill(pos)   # 遠くへ置き直された
	_root[0] = pos; _aim[0] = _turn
	for i in range(1, LAYERS + 1): _root[i] = _root[i].lerp(_root[i - 1], 1 - exp(-7 * dt)); _aim[i] = _aim[i].lerp(_aim[i - 1], 1 - exp(-9 * dt)).normalized()
	_calm = move_toward(_calm, 1.0 if peer and _slip < .02 and _aim[LAYERS].dot(goal) > .99999 else 0.0, dt * 3)   # ぴたりと合った時だけ、揺れがみな止まる
	var few := int(_bits.size() * SHED * clampf(1 - hp / row[5], 0, 1))   # 弱るほど、かけらがこぼれ落ちて、影に穴があく
	while _lost < few: _order[_lost].wait = born + randf() * .4; _lost += 1
	_lay(p, smoothstep(.25, Monsters.EMERGE, born), 1 - _calm)

# かけらを並べる。grow は現れる時の伸び、shake は揺れの大きさ (0 なら、ぴたりと止まる)
func _lay(p: Planet, grow: float, shake: float) -> void:
	var up := pos.normalized(); var k := big() / 30.8; var to := _eye_at - pos; var high := to.dot(up) + 1.7; var far := maxf(to.slide(up).length(), 75); high = clampf(high, -far * .2, far * .3); var eye_up := up * high
	_turnabout = 1 - _turnabout; var step := 2 if grow >= 1 else 1   # 計算を軽くするため、一コマに半分ずつ並べる。ゆっくり動く大きな体なので、見分けはつかない
	for j in range(_turnabout if step == 2 else 0, _bits.size(), step):
		var b := _bits[j]
		if b.loose: _drop(b, up); continue
		var l := b.high * LAYERS; var i := mini(int(l), LAYERS - 1); var q := l - i; var a := _aim[i].lerp(_aim[i + 1], q).normalized(); var foot := _root[i].lerp(_root[i + 1], q) - pos
		if _slip > 0: var late := .5 * (1 - b.edge); a = a.rotated(up, TWIST * smoothstep(late, late + .5, _slip))   # 端から少しずつ、ほどける
		var wave := sin(phase * 1.6 - b.high * 7.0) * shake; var deep := 1 + b.z * k / far   # 下から上へ昇る波
		var side := up.cross(a); var eye := a * far + eye_up; var o := side * b.at.x * k + up * b.at.y * k
		o = eye + (o - eye) * deep + up * (wave * (.5 + .9 * stride) + sin(born * .7 + b.sway) * .25 * shake) + a * wave * 1.2 * stride
		var t := Transform3D((Basis(side, up, a) * b.turn).scaled(Vector3.ONE * k * deep * grow), foot + o * grow); b.set_.set_instance_transform(b.i, t); b.now = pos + t.origin
		if born >= b.wait:
			b.loose = true; b.from = Transform3D(t.basis, b.now); b.wait = born; b.low = p.R + p.ground(b.from.origin.normalized()) + b.size * .25; b.end = sqrt(2 * maxf(b.from.origin.length() - b.low, 0) / PULL)

# 支えを失ったかけら。落ちて積もり、やがて土に沈む
func _drop(b: Bit, up: Vector3) -> void:
	var s := born - b.wait; var f := minf(s, b.end); var sink := maxf(s - b.end - STAY, 0) * (b.size + 1) * 1.3
	b.now = b.from.origin + b.out.slide(up) * f - up * (.5 * PULL * f * f + sink); b.set_.set_instance_transform(b.i, Transform3D(Basis(b.spin.normalized(), b.spin.length() * f) * b.from.basis, b.now - pos))

# 倒れる: 並びが一度だけ、ぴたりとそろう。そのあと支えを失い、上から順に落ちて積もり、土に沈む
func _die(p: Planet, me: Vector3, dt: float) -> void:
	var up := pos.normalized()
	if dying == 0: for b in _bits: if not b.loose: b.wait = born + ALIGN + (1 - b.high) * POUR + randf() * .25
	dying += dt; born += dt
	if dying < ALIGN:
		_eye_at = me; _slip = move_toward(_slip, 0, dt * 1.5); _calm = move_toward(_calm, 1, dt * 1.2); var a := (me - pos).slide(up).normalized()
		for i in LAYERS + 1: _aim[i] = _aim[i].slerp(a, 1 - exp(-4.5 * dt)).normalized(); _root[i] = _root[i].lerp(pos, 1 - exp(-4 * dt))
	_lay(p, 1, 1 - _calm)
