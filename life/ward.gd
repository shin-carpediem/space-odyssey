class_name Ward extends Monsters.Foe
# 遺構の番人。ふつうの巨体とは戦い方が違う: 外殻は三段階で砕け、一度の技では一段しか進まない。
# 目を覚ますと立ち上がり、奥への道をふさぐように向き合うが、追わない。ときどき、床の裂け目で前ぶれを見せてから大技を放つ。
# 砕けるたびにのけぞり、大技を必ず一度放ち、そのあと膝をついて隙を見せ、わきへ退いて道をあける。どれだけ弱ったかは、抜け落ちた殻と、割れ目からもれる光の強さと速さで分かる。
# 体・床・壁は石室の明かり (shaders/crypt.gdshaderinc) だけで照らし、番人の芯の光もそこへ足す
const LIFE := 2600.0; const PART := LIFE / 3   # 三段に分ける
const RECOIL := 2.5; const WARN := 1.9; const OPEN := 3.4; const REACH := 2.5   # のけぞり / 大技の前ぶれ / 隙 の秒数。大技が当たる半径
const FALL := 4.2; const LINES := .75   # 崩れ落ちるまでの秒 / 番人がいるあいだの、壁の光の筋の明るさ
const TELL := {"sentinel": "scrape", "prism": "rime", "orb": "creak"}; const QUIET := .35   # 前ぶれの音 / その間の、曲の大きさ
const KIND := {"sentinel": 0, "prism": 1, "orb": 2}; const CHIP := {"sentinel": Color(.44, .39, .33), "prism": Color(.36, .55, .64), "orb": Color(.34, .35, .38)}   # 姿と、砕けて飛ぶかけらの色

var g: Game; var p: Planet; var ruin: Node3D
var stage := 0; var act := ""; var left := 0.0   # 砕けた段階 / いまの動き "" "recoil" "warn" "open" と、その残り秒
var _felt := {}          # 当たった技 (何回目に唱えたか) -> もう殻を砕いたか。砕いた技の続きの当たりは通らない
var _up := 0.0           # 目を覚まして立ち上がった度合い 0〜1。眠るあいだは膝をついている
var _watch := 0.0        # 起きて向き合っている秒。ときどき身を乗り出し、またゆっくり戻る
var _raise := 0.0        # 腕の振り上げ
var moves := 0           # 放った大技の数
var _spots := []; var _sign: MeshInstance3D; var _wound := false   # 大技の当たる所 / 床の前ぶれ / もう当たったか
var fell := 0.0          # 床に倒れ込む音と土ぼこりを、一度だけ出すため
var _own := []          # 石室に置いた、柱や殻のかけら。動かす手順が番人を参照するので、番人と一緒に消す
var _mats: Array[ShaderMaterial] = []; var _arms := []; var _glow := 0.0; var _beat := 0.0; var _lean := -.30

func _init(game: Game, planet: Planet, n: Node3D, k: String, key: String) -> void:
	super(k, n.position, n.basis.z); g = game; p = planet; ruin = n
	base = 6; row[4] = base * Monsters.GROW[k]; row[5] = LIFE; hp = LIFE; ward = key; home = n.position; asleep = true; born = 9; slam = 7; gone = FALL
	var body: MeshInstance3D = find_children("*", "MeshInstance3D", true, false)[0]; _body = body; var hull: MeshInstance3D = body.duplicate(); body.get_parent().add_child(hull)
	var eyes := _mat({"mark": true, "shell": true})
	body.set_surface_override_material(0, _mat({})); body.set_surface_override_material(1, eyes); hull.set_surface_override_material(0, _mat({"shell": true})); hull.set_surface_override_material(1, eyes)
	if row[1] == "sentinel": _moves.clear()   # 一枚岩から彫った体。腕を振ると石が餅のように伸びるので、体ごと揺する
	for b in ["arm_L", "arm_R"]: _arms.append(_skel.find_bone(b))

func _mat(q: Dictionary) -> ShaderMaterial:
	var m := Shape.shader("ward", {"kind": KIND[row[1]], "vein": Color(row[3]), "grow": Monsters.GROW[kind]}.merged(q)); _mats.append(m); return m

func _exit_tree() -> void:
	for n in _own: if is_instance_valid(n): n.free()
	if _sign: _sign.free()

const ROAM := 14.0   # 中心からこれより離れない。壁ぎわは天井が低く、大きな体がつかえる
const POSTS := [Vector3(0, 0, 3), Vector3(-10, 0, -2), Vector3(-13, 0, -4)]   # 段階ごとの立つ所 (石室の座標)。はじめは入口と奥のあいだ、砕けるたびに、わきへ
func _will(to: Vector3, me: Vector3, _u: Vector3, _dt: float) -> Vector3:
	want = to if me.distance_to(home) < 60 else ruin.basis.z; peer = false
	if act != "" or _up < 1: return Vector3.ZERO
	var b := ruin.basis.inverse(); var l := b * (pos - home); var m := b * (me - home); var post: Vector3 = POSTS[mini(stage, 2)]
	if stage == 0 and m.length() < 60: post.x = clampf(m.x * .4, -6, 6); if m.z < 2: return Vector3.ZERO   # 前に立つ人に合わせて、少しだけ横へ動く。わきを抜けた人は追わず、目で追うだけ
	var go := (post - l) * Vector3(1, 0, 1); return ruin.basis * go.limit_length(1) * row[6] if go.length() > .5 else Vector3.ZERO

func lead(me: Vector3) -> Vector3: return heart() if me.distance_to(home) < 60 and p.gloom_at(me) > 0 else Vector3.ZERO   # 石室の中にいる人へ
const NOTICE := 24.0   # これより近づくと目を覚ます
func meets(me: Vector3) -> bool: return p.gloom_at(me) > 0 and me.distance_to(home) < Planet.HALL and (not asleep or me.distance_to(pos) < NOTICE + Monsters.EARLY and open_to(me + me.normalized() * 1.7))
func faces(me: Vector3) -> bool: return p.gloom_at(me) > 0 and me.distance_to(home) < Planet.HALL + 3
# 見ている先の、体の面の上の点。体の網へ光線を当てる。網は同じ姿で一つを使い回す
static var _nets := {}; var _body: MeshInstance3D
func face_at(eye: Vector3, look: Vector3) -> Array[Vector3]:
	if not _nets.has(kind): _nets[kind] = _body.mesh.generate_triangle_mesh()
	var xf := p.global_transform.affine_inverse() * _body.global_transform; var inv := xf.affine_inverse(); var from := inv * eye
	for to: Vector3 in [look, heart() - eye]:
		var hit: Dictionary = (_nets[kind] as TriangleMesh).intersect_ray(from, (inv.basis * to).normalized()); if hit.is_empty(): continue
		var at: Vector3 = xf * (hit.position as Vector3); return [at, ((eye - at).normalized() * .6 + (xf.basis * (hit.normal as Vector3)).normalized() * .4).normalized()]
	return super(eye, look)
func open_to(from: Vector3) -> bool: var b := ruin.basis.inverse(); var at := b * (heart() - home); var to := b * (from - home) - at; return Crypt.reach(at, to.normalized(), to.length()) >= to.length()
func sealed() -> bool: return act == "recoil" or act == "warn" or act == "open" and left > OPEN - .9   # 殻を閉じ、床が突き上がりきるまでは、何も通さない

# 技が当たった。殻が通したら true。by は何回目に唱えた技か (技でなければ -1)、crush は一度の当たりで一段砕く重い技
func strike(dmg: float, by := -1, crush := false) -> bool:
	if dying >= 0: return false
	if sealed() or _felt.get(by, false): Shape.spray(p, heart(), Color(row[3]).lightened(.3), 5, 24, .4); return false   # はじかれた火花だけが散る
	if crush or by >= 0 and not _felt.has(by): dmg = maxf(dmg, PART * (1.1 if crush else .55))   # どの技でも、二度当てれば一段砕ける。弱い技の繰り返しにしない。ちょうど一段分だと、端数で砕け残る
	if by >= 0: _felt[by] = false
	var least := PART * (2 - stage); hp = maxf(hp - dmg, least); hurt = .1
	if hp > least: return true
	stage += 1; if by >= 0: _felt[by] = true
	if stage == 3: _die(); return true
	if act == "open": g.monsters.busy = 0   # 自分の技の続きは、待たない
	act = "recoil"; left = RECOIL; g.shake = maxf(g.shake, 2.0); _scatter(9 if stage == 1 else 14, 1.0 if stage == 1 else 1.5)
	if stage == 2 and row[1] != "sentinel": _skel.set_bone_pose_scale(_arms[0], Vector3.ONE * .001)   # 片腕が落ちる
	g.hud.say("外殻が砕けた" if stage == 1 else "片腕が落ち、芯がむき出しになった", 3)
	Engine.time_scale = .15; g.get_tree().create_timer(.22, true, false, true).timeout.connect(func(): Engine.time_scale = 1)
	return true

func _die() -> void:
	hp = 0; dying = 0; act = ""; _clear_sign(); g.shake = maxf(g.shake, 1.5)
	g.hud.say("遺構の番人を倒した", 5)
	Engine.time_scale = .3; g.get_tree().create_timer(.5, true, false, true).timeout.connect(func(): Engine.time_scale = 1)

func tick(q: Planet, me: Vector3, dt: float) -> void:
	if dying >= 0: _falling(dt); return
	var still := act != ""; if still: held = maxf(held, .1)
	super(q, me, dt)
	var l := pos - home   # 石室を出ない
	if l.length() > ROAM: var d := (home + l.limit_length(ROAM)).normalized(); pos = d * (p.R + p.wade(d))
	if not asleep:
		_up = minf(_up + dt / 2.6, 1); left -= dt
		if act == "" and _up == 1 and me.distance_to(home) < 34: slam -= dt   # 攻めるのは、石室の中にいる人だけ
		if act == "recoil" and left < 0 or act == "" and slam < 0:
			if fierce():
				if g.monsters.busy <= 0: g.monsters.busy = WARN + 2.6; _warn(me)   # ほかの巨体が放っている間は、待つ。2.6 は、突き上がったものが引っ込むまで (_burst)
			else: act = "open"; left = OPEN
		elif act == "warn" and left < 0: _burst()
		elif act == "open" and left < 0: act = ""; slam = 8.0
	if act == "warn": g.sound.music.hush(.2, QUIET, .2)
	var k := clampf(1 - left / WARN, 0, 1) if act == "warn" else 0.0
	var tilt := -.30 * (1 - smoothstep(0, 1, _up))   # 構え: のけぞる → 腕を振り上げて伸び上がる → 打ち下ろす → 膝をつく
	if act == "" and _up == 1:
		var was := _watch; _watch += dt
		if int(was / 9) != int(_watch / 9): Shape.spray(ruin, ruin.basis.inverse() * (pos - home) + Vector3.UP * big() * 2, CHIP[row[1]], 14, 5, 2.2, Vector3.UP)   # 動きだすとき、肩から石くずがこぼれる
	reeling -= dt; if reeling > 0: tilt += .20 * sin(reeling * 7.0) * clampf(reeling / 4, 0, 1)   # 足もとを突き上げられて、大きくよろめく
	var lure := pow(maxf(sin(_watch * TAU / 9), 0), 2) if act == "" else 0.0; tilt -= .13 * lure
	match act:
		"recoil": tilt = .30
		"warn": tilt = .14 * k
		"open": tilt = -.34 * smoothstep(0, .8, left)
	_lean = lerpf(_lean, tilt, 1 - exp(-(16.0 if act == "open" else 6.0) * dt)); transform.basis = transform.basis * Basis(Vector3.RIGHT, _lean) * Basis(Vector3.BACK, sin(phase) * (.015 + .045 * stride) + .035 * sin(_watch * TAU / 13)) * Basis(Vector3.UP, .10 * sin(_watch * TAU / 18)); position -= pos.normalized() * .25 * big() * (1 - smoothstep(0, 1, _up))   # 重い体を左右に揺すって歩く
	_raise = lerpf(_raise, smoothstep(0, .6, k) if act == "warn" else -.5 if act == "open" and left > OPEN - .5 else 0.0, 1 - exp(-14 * dt))
	if row[1] != "sentinel": for b in _arms: _skel.set_bone_pose_rotation(b, _skel.get_bone_pose_rotation(b) * Quaternion(Vector3.RIGHT, _raise))
	# 芯の光: 眠りの間はほとんど消えていて、弱るほど強く、速く脈打つ
	_beat += dt * (1.6 + stage * 2.4 + (4 if act == "warn" else 0)); var pulse := .72 + .28 * sin(_beat)
	var aim: float = .10 if asleep else (.7 + stage * .45) * pulse + .7 * lure + 1.6 * k + (1.6 if act == "recoil" else 0.0)
	_glow = aim if asleep else lerpf(_glow, aim, 1 - exp(-7 * dt)); _shine(_glow, LINES * (.6 if asleep else .30 if sealed() else 1.0), 0)
	if _sign: _sign.material_override.set_shader_parameter("grow", clampf(k * 1.5, 0, 1)); _sign.material_override.set_shader_parameter("heat", k * k)

func _shine(heat: float, lines: float, fall: float) -> void:
	var c := ruin.basis.inverse() * (pos - home + pos.normalized() * 1.25 * big()); var strain := 1 - (hp - PART * (2 - stage)) / PART if stage < 3 else 1.0
	Crypt.tell(ruin, Vector4(c.x, c.y, c.z, heat * (.35 + .3 * stage)), Fx.tone(Color(row[3])), lerpf(Crypt.lines, lines, .08))
	for m in _mats:
		for v in [["heat", heat], ["broken", float(stage)], ["strain", strain], ["fall", fall]]: m.set_shader_parameter(v[0], v[1])

# --- 大技 --- 前ぶれの光る裂け目が床を走り、そのとおりの所から突き上がる (鋼の番人は、天井から刃が降る)。裂け目のあいだに立てばよい。場所はどれも石室の座標
func _warn(me: Vector3) -> void:
	g.sound.spells.hit(TELL[row[1]], heart(), p); act = "warn"; left = WARN; held = 0; moves += 1; _spots = []; _clear_sign(); var to := ruin.basis.inverse()
	var a := to * (pos - home); a.y = Crypt.FLOOR; var b := to * (me - home); b.y = a.y; var d := b - a; var far := d.length(); d = d.normalized() if far > .5 else Vector3.BACK; var lines := []
	match row[1]:
		"sentinel":   # 番人の足もとから、扇に五本
			for i in 5:
				var v := d.rotated(Vector3.UP, (i - 2) * .42); lines.append([a + v * .7 * big(), a + v * 40, 0.0])
				for j in 7: _spots.append([a + v * (1.1 * big() + j * 4.6), j * .05])
		"prism":   # 足もとまで一本走り、そこから六方へ弾ける
			lines.append([a + d * 3, b, 0.0]); _spots.append([b, .0])
			for j in int(far / 5): _spots.append([a + d * (5 + j * 5), 0.0])
			for i in 6:
				var v := d.rotated(Vector3.UP, i * TAU / 6 + .52); lines.append([b, b + v * 15, .5])
				for j in 3: _spots.append([b + v * (4.6 + j * 4.4), .06 + j * .06])
		_:   # 足もとと、まわりを囲む八か所に、天井から細い光が垂れる
			for i in 9:
				var c := b if i == 0 else b + d.rotated(Vector3.UP, i * TAU / 8 + .2) * (7.0 + 5.0 * (i % 2)); _spots.append([c, i * .06]); var v := Vector3(cos(i * 2.1), 0, sin(i * 2.1)) * 2.4
				lines.append([c - v, c + v, i * .04]); lines.append([c + Vector3.UP * 24, c, i * .04])
	_spots = _spots.filter(func(s): return Vector2(s[0].x, s[0].z).length() < 34.5)
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for q in lines:
		var e: Vector3 = q[1] - q[0]; var hang := absf(e.y) > 1; var side: Vector3 = (Vector3.RIGHT * .22 if hang else e.normalized().cross(Vector3.UP) * 1.7)
		for turn in 2 if hang else 1:
			if turn: side = Vector3.BACK * .22
			for v in [[0, -1], [1, -1], [1, 1], [0, -1], [1, 1], [0, 1]]:
				st.set_color(Color(1 if hang else 0, 0, 0)); st.set_uv(Vector2(v[0], v[1])); st.set_uv2(Vector2(q[2], e.length())); st.add_vertex(q[0] + e * v[0] + side * v[1] + Vector3.UP * .05)
	_sign = Fx.part(ruin, st.commit(), "fissure", Color(row[3]))
	if moves == 1: g.hud.say("床が裂ける ・ 光の筋のあいだへ逃げろ", 3)

func _clear_sign() -> void:
	if _sign: _sign.queue_free(); _sign = null

func _burst() -> void:
	g.sound.music.hush(0, 1, .2, .05)   # 攻めが出た瞬間に、曲が戻る
	act = "open"; left = OPEN; _wound = false; var drop: bool = row[1] == "orb"; var spots := _spots; var glow := _sign; _sign = null; var col := Fx.tone(Color(row[3]))
	Fx.flow(glow, func(q): Fx.put(glow, "heat", 1 - q); Fx.put(glow, "col", col * (1 - q)), .7).tween_callback(glow.queue_free)   # 床の光は、番人が消えても残って薄れる。番人の持ち物 (row など) を中で読むと、消えた番人を読んで、ゲームごと落ちる
	var mesh: Mesh = {"sentinel": Fx._keep("ward_pillar", func(): return Relic.drum([[1.0, -.5, 0, 0], [.95, -.2, .5, 0], [.8, .1, .6, 0], [.72, .32, .8, .2], [.45, .44, 1, .6], [.01, .5, 0, .6]], 8, .35, Vector3.ONE * 7)), "prism": Fx._keep("ward_spike", func(): return Shape.cyl(0, 1, 1, 6))}.get(row[1], Fx._keep("ward_blade", func(): return Relic.drum([[.01, -.5, 0, 0], [.8, -.34, .1, 0], [1.0, .12, .1, 0], [.55, .3, .2, 0], [.01, .5, 0, 0]], 4, .1, Vector3.ONE)))
	var size: Vector3 = {"sentinel": Vector3(1.25, 9, 1.25), "prism": Vector3(1.1, 9, 1.1)}.get(row[1], Vector3(.9, 10, .22))
	var set_ := _many(mesh, spots.size(), {"blade": drop}); var mm: MultiMesh = set_.multimesh; var hit := {}; var turn := spots.map(func(_s): return Basis(Vector3(randf() - .5, 0, randf() - .5).normalized(), randf() * .16) * Basis(Vector3.UP, randf() * TAU))
	g.shake = maxf(g.shake, 1.8); var dusty := spots.size() / 5 + 1; var sec := 2.6
	Fx.flow(set_, func(t: float):
		for i in spots.size():
			var s: float = t * sec - spots[i][1]; var at: Vector3 = spots[i][0]; var k := clampf(s / .13, 0, 1); k = 1 - (1 - k) * (1 - k); var back := smoothstep(1.5, 2.2, s); var big := size * (.75 + .45 * fposmod(i * .618, 1))
			if drop: mm.set_instance_transform(i, Transform3D(turn[i] * Basis.from_scale(size * (1 - back * .99)), at + Vector3.UP * (size.y * .4 + 22 * (1 - k) + (200 if s < 0 else 0))))
			else: mm.set_instance_transform(i, Transform3D(turn[i] * Basis.from_scale(big), at + Vector3.UP * (big.y * (k * (1 - back) - .5) - .3)))
			if s > 0 and not hit.has(i):
				hit[i] = true; if i % dusty == 0: Shape.spray(ruin, at, Color(.42, .38, .33), 12, 13, 1.1, Vector3.UP)
				_hurt(at), sec).tween_callback(set_.queue_free)

# 大技が当たった。倒れはしないが、突き飛ばされる
func _hurt(at: Vector3) -> void:
	if _wound or not g.on_foot(): return
	var w := g.walker; var up := pos.normalized(); var d := (w.pos - p.position - ruin.position - ruin.basis * at)
	if d.slide(up).length() > REACH or d.dot(up) > 7: return
	_wound = true
	w.vel = (w.pos - p.position - pos).slide(up).normalized() * 11; w.rise = 5; w.grounded = false; g.shake = maxf(g.shake, 2.6)

func _many(mesh: Mesh, n: int, q := {}) -> MultiMeshInstance3D:
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = mesh; mm.instance_count = n; var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.custom_aabb = AABB(Vector3(-40, -10, -40), Vector3(80, 60, 80))
	var m := _mat({"raw": true}.merged(q)); mi.material_override = m; ruin.add_child(mi); _own.append(mi); return mi

# 殻が剝がれて飛び、床に落ちて残る
func _scatter(n: int, big: float) -> void:
	var from := ruin.basis.inverse() * (heart() - home); var mi := _many(Fx._keep("ward_shard", func(): return Relic.block(Vector3(1.6, .5, 1.2), .4, .5, Vector3.ONE * 3)), n); var mm := mi.multimesh; var paths := []
	for i in n:
		var a := randf() * TAU; var to := from + Vector3(cos(a), 0, sin(a)) * randf_range(4, 11); to.y = Crypt.FLOOR + .1; paths.append([from + Vector3(cos(a) * 2, randf_range(-2, 4), sin(a) * 2), to, Vector3(randf() - .5, randf(), randf() - .5).normalized(), randf_range(6, 14), randf_range(.5, 1.3) * big, Basis(Vector3.UP, randf() * TAU) * Basis(Vector3.RIGHT, randf_range(-.15, .15))])
	Fx.flow(mi, func(t):
		for i in n: var q: Array = paths[i]; mm.set_instance_transform(i, Transform3D((q[5] * Basis(q[2], (1 - t) * q[3])).scaled_local(Vector3.ONE * q[4]), q[0].lerp(q[1], t) + Vector3.UP * 5 * 4 * t * (1 - t))), .9)
	Shape.spray(ruin, from, CHIP[row[1]], 40, 22, 1.4, Vector3.UP)

# --- 最期 --- 光があふれ、ふっと消える。壁の筋が戻りはじめる薄明かりの中で、残り火を明滅させて膝をつき、上から崩れる。静まると、壁の光の筋が前より明るくともる (Monsters._wards)
func _falling(dt: float) -> void:
	dying += dt; var up := pos.normalized(); var t := dying
	var flare := t < .9; var sink := pow(smoothstep(.95, 1.75, t), 2.0); _glow = lerpf(2.5, 7.0, t / .9) if flare else 0.0 if t < 1.5 else .55 * smoothstep(1.5, 1.8, t) * smoothstep(FALL, 2.4, t) * (.7 + .3 * sin(t * 23))
	basis = (Basis.looking_at(fwd.slide(up).normalized(), up) * Basis(Vector3.RIGHT, _lean * (1 - sink) - sink * .55 + (randf_range(-.02, .02) if flare else 0.0))).scaled_local(Vector3.ONE * big()); position = pos - up * sink * .22 * big()
	_shine(_glow, .25 if flare else 0.0 if t < 1.5 else 1.0, smoothstep(2.0, FALL - .3, t))
	if not flare and fell == 0: fell = 1; g.shake = maxf(g.shake, 2.0); _scatter(12, 1.3)
	if t > 1.7 and fell == 1: fell = 2; g.shake = maxf(g.shake, 3.0); Shape.spray(ruin, ruin.basis.inverse() * (pos - home) + Vector3.UP, Color(.42, .38, .33), 70, 24, 2.0, Vector3.UP)
	if t > 2 and fell < 2 + int((t - 2) / .35): fell += 1; Shape.spray(ruin, ruin.basis.inverse() * (pos - home) + Vector3.UP * lerpf(10, 1, (t - 2) / (FALL - 2)), CHIP[row[1]], 26, 10, 1.6, Vector3.UP)
