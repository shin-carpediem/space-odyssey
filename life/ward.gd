class_name Ward extends Monsters.Foe
# 遺構の番人。ふつうの巨体とは戦い方が違う: 外殻は三段階で砕け、一度の技では一段しか進まない。
# 砕けるたびにのけぞり、身を固め、そのあと膝をついて隙を見せる。だれも攻めない。どれだけ弱ったかは、抜け落ちた殻と、割れ目からもれる光の強さと速さで分かる。
# 体・床・壁は石室の明かり (shaders/crypt.gdshaderinc) だけで照らし、番人の芯の光もそこへ足す
const LIFE := 2600.0; const PART := LIFE / 3   # 三段に分ける
const RECOIL := 1.4; const GUARD := 2.8; const OPEN := 2.5   # のけぞり / 身を固める / 隙 の秒数
const FALL := 4.2; const LINES := .75   # 崩れ落ちるまでの秒 / 番人がいるあいだの、壁の光の筋の明るさ
const KIND := {"sentinel": 0, "prism": 1, "orb": 2}; const CHIP := {"sentinel": Color(.44, .39, .33), "prism": Color(.36, .55, .64), "orb": Color(.34, .35, .38)}   # 姿と、砕けて飛ぶかけらの色

var g: Game; var p: Planet; var ruin: Node3D
var stage := 0; var act := ""; var left := 0.0   # 砕けた段階 / いまの動き "" "recoil" "guard" "open" と、その残り秒
var _felt := {}          # 当たった技 (何回目に唱えたか) -> もう殻を砕いたか。砕いた技の続きの当たりは通らない
var fell := 0.0          # 床に倒れ込む音と土ぼこりを、一度だけ出すため
var _own := []          # 石室に置いた、柱や殻のかけら。動かす手順が番人を参照するので、番人と一緒に消す
var _mats: Array[ShaderMaterial] = []; var _arms := []; var _glow := 0.0; var _beat := 0.0; var _lean := 0.0

func _init(game: Game, planet: Planet, n: Node3D, k: String, key: String) -> void:
	super(k, n.position, n.basis.z); g = game; p = planet; ruin = n
	row = row.duplicate(); row[4] = 6.0; row[5] = LIFE; hp = LIFE; ward = key; home = n.position; asleep = true; born = 9; gone = FALL
	var body: MeshInstance3D = find_children("*", "MeshInstance3D", true, false)[0]; var hull: MeshInstance3D = body.duplicate(); body.get_parent().add_child(hull)
	var eyes := _mat({"mark": true, "shell": true})
	body.set_surface_override_material(0, _mat({})); body.set_surface_override_material(1, eyes); hull.set_surface_override_material(0, _mat({"shell": true})); hull.set_surface_override_material(1, eyes)
	if row[1] == "sentinel": _moves.clear()   # 一枚岩から彫った体。腕を振ると石が餅のように伸びるので、体ごと揺する
	for b in ["arm_L", "arm_R"]: _arms.append(_skel.find_bone(b))

func _mat(q: Dictionary) -> ShaderMaterial:
	var m := Shape.shader("ward", {"kind": KIND[row[1]], "vein": Color(row[3])}.merged(q)); _mats.append(m); return m

func _exit_tree() -> void:
	for n in _own: if is_instance_valid(n): n.free()

func sealed() -> bool: return act in ["recoil", "guard"]   # のけぞって、身を固めているあいだは、何も通さない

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
	act = "recoil"; left = RECOIL; g.shake = maxf(g.shake, 2.0); _scatter(9 if stage == 1 else 14, 1.0 if stage == 1 else 1.5)
	if stage == 2 and row[1] != "sentinel": _skel.set_bone_pose_scale(_arms[0], Vector3.ONE * .001)   # 片腕が落ちる
	g.hud.say("外殻が砕けた" if stage == 1 else "片腕が落ち、芯がむき出しになった", 3)
	Engine.time_scale = .15; g.get_tree().create_timer(.22, true, false, true).timeout.connect(func(): Engine.time_scale = 1)
	return true

func _die() -> void:
	hp = 0; dying = 0; act = ""; g.shake = maxf(g.shake, 1.5)
	p.scars.wards[ward] = true; g.progress.save_soon(); g.hud.say("遺構の番人を倒した", 5)
	Engine.time_scale = .3; g.get_tree().create_timer(.5, true, false, true).timeout.connect(func(): Engine.time_scale = 1)

func tick(q: Planet, me: Vector3, dt: float) -> void:
	if dying >= 0: _falling(dt); return
	var still := act != ""; if still: held = maxf(held, .1)
	super(q, me, dt)
	var l := pos - home   # 石室を出ない
	if l.length() > 24: var d := (home + l.limit_length(24)).normalized(); pos = d * (p.R + p.wade(d))
	if not asleep:
		left -= dt
		if act == "recoil" and left < 0: act = "guard"; left = GUARD
		elif act == "guard" and left < 0: act = "open"; left = OPEN
		elif act == "open" and left < 0: act = ""
	var want := 0.0   # 構え: のけぞる → 身を固める → 膝をつく
	match act:
		"recoil": want = .30
		"open": want = -.34 * smoothstep(0, .8, left)
	_lean = lerpf(_lean, want, 1 - exp(-6.0 * dt)); transform.basis = transform.basis * Basis(Vector3.RIGHT, _lean) * Basis(Vector3.BACK, sin(phase) * .05)   # 重い体を左右に揺すって歩く
	# 芯の光: 眠りの間はほとんど消えていて、弱るほど強く、速く脈打つ
	_beat += dt * (1.6 + stage * 2.4); var pulse := .72 + .28 * sin(_beat)
	var aim: float = .10 if asleep else (.7 + stage * .45) * pulse + (1.6 if act == "recoil" else 0.0)
	_glow = aim if asleep else lerpf(_glow, aim, 1 - exp(-7 * dt)); _shine(_glow, LINES * (.6 if asleep else .30 if sealed() else 1.0), 0)

func _shine(heat: float, lines: float, fall: float) -> void:
	var c := ruin.basis.inverse() * (pos - home + pos.normalized() * 7.5); var strain := 1 - (hp - PART * (2 - stage)) / PART if stage < 3 else 1.0
	Crypt.tell(ruin, Vector4(c.x, c.y, c.z, heat * (.35 + .3 * stage)), Fx.tone(Color(row[3])), lerpf(Crypt.lines, lines, .08))
	for m in _mats:
		for v in [["heat", heat], ["broken", float(stage)], ["strain", strain], ["fall", fall]]: m.set_shader_parameter(v[0], v[1])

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
	basis = (Basis.looking_at(fwd.slide(up).normalized(), up) * Basis(Vector3.RIGHT, _lean * (1 - sink) - sink * .55 + (randf_range(-.02, .02) if flare else 0.0))).scaled_local(Vector3.ONE * big()); position = pos - up * sink * 1.3
	_shine(_glow, .25 if flare else 0.0 if t < 1.5 else 1.0, smoothstep(2.0, FALL - .3, t))
	if not flare and fell == 0: fell = 1; g.shake = maxf(g.shake, 2.0); _scatter(12, 1.3)
	if t > 1.7 and fell == 1: fell = 2; g.shake = maxf(g.shake, 3.0); Shape.spray(ruin, ruin.basis.inverse() * (pos - home) + Vector3.UP, Color(.42, .38, .33), 70, 24, 2.0, Vector3.UP)
	if t > 2 and fell < 2 + int((t - 2) / .35): fell += 1; Shape.spray(ruin, ruin.basis.inverse() * (pos - home) + Vector3.UP * lerpf(10, 1, (t - 2) / (FALL - 2)), CHIP[row[1]], 26, 10, 1.6, Vector3.UP)
