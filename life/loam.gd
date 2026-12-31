class_name Loam extends Monsters.Foe
# 泥甲獣。干上がった湖の底が、ひび割れたまま起き上がった重い獣。歩き、横に転がって泥を付け、鋤の頭を地面に入れて突き進む。止まる時と、技を受けた時に、泥の板が割れて落ちる。ふだんは、人と船の手前でそれる。攻める時は、鋤を地面に入れ、足を踏み鳴らして板を震わせ (予兆)、光の帯の上をまっすぐ突き進む。横へ歩けばかわせる。止まると殻が割れ、しばらく動きが鈍る
const LEG := .72; const SWING := .34; const HALF := .80; const TALL := .52; const MID := .80   # 脚の長さと振れ (beasts.py と同じ) / 胴の半分の幅と高さ、芯の高さ
const RUSH := 5.0; const TURN := 8.0; const BREAK := .34   # 突き進む秒と、一回転の秒 / 突進の終わりに落ちる板の割合
const WARN := 3.6; const LOCK := .9; const LANE := 21.0; const FORCE := .55; const DAZE := 7.0; const TIGHT := 55.0   # 予兆の長さ / 狙いを固めてから出るまで / 当たる半幅 / 吹き飛ばす強さ / 動きの鈍る秒 / これより近い人は襲わない。気づくのが遅れると、歩いてよけきれない
var _aim := {}; var _dull := 0.0; var _struck := true; var _groove: Planet.Crater   # 攻めの狙い {line, show, stage} / 鈍っている残り / もう当たったか / 鋤いた溝
var act := ""; var _t := 0.0; var _tired := 5.0; var _side := 1.0; var _speed := 0.0; var _dip := 0.0; var _from: Vector3; var _to: Vector3
var shed := .0; var _goal := 0.0; var _wet := 0.0; var _dirt: ShaderMaterial; var _mud: ShaderMaterial; var _mark := 0; var _damp := 0.0; var _coats: Array[ShaderMaterial] = []; var _mat: ShaderMaterial; var _eyes: ShaderMaterial; var _p: Planet; var _plow: Clods; var _dust: CPUParticles3D; var _legs := PackedInt32Array(); var _shins := PackedInt32Array(); var _head := -1; var _was_shed := 0.0; var _step := 0.0

func _init(k: String, at: Vector3, face: Vector3) -> void:
	super(k, at, face); girth = 1.35; _head = _skel.find_bone("head"); timer = 3
	for i in 3: for s in ["L", "R"]: _legs.append(_skel.find_bone("leg_%s%d" % [s, i])); _shins.append(_skel.find_bone("shin_%s%d" % [s, i]))
func _enter_tree() -> void:
	_p = get_parent() as Planet
	if not _p: return
	var mi: MeshInstance3D = find_children("*", "MeshInstance3D", true, false)[0]; _mat = mi.get_surface_override_material(0).duplicate(); mi.set_surface_override_material(0, _mat); skin = _mat; _eyes = mi.get_active_material(1); Beasts.dye(_mat, _p, pos.normalized(), form); _dirt = Clods.dirt(_p, pos.normalized(), form); _mud = Clods.goo(_p, pos.normalized(), form, Haunts.FORMS.get(form, {}).get("look", {}).get("muck", 1.0)); _damp = Haunts.FORMS.get(form, {}).get("look", {}).get("wet", 0.0)
	var bits := find_child("bits", true, false) as MeshInstance3D
	if bits: for i in bits.mesh.get_surface_count(): _coats.append(bits.mesh.surface_get_material(i).duplicate()); bits.set_surface_override_material(i, _coats[-1])
	_dust = Clods.plume(big() * .55, Beasts.soils(_p, pos.normalized())[0].lerp(Color(.5, .46, .4), .3)); _dust.emitting = false; _p.add_child(_dust)
func _exit_tree() -> void:
	if is_instance_valid(_dust): _dust.queue_free()
	if is_instance_valid(_plow): _plow.queue_free()

func take(dmg: float) -> void: super(dmg); _drop(.07 + dmg / row[5] * .8)
func _drop(k: float) -> void: _goal = minf(1, maxf(_goal, shed) + k); _mat.set_shader_parameter("regrow", 0.0)

func tick(p: Planet, me: Vector3, dt: float, ship := me) -> void:
	if dying >= 0: _dust.emitting = false; _goal = 1; _shell(dt); super(p, me, dt, ship); return
	var was := phase; var at := pos
	if act == "" or held > 0 or down > 0:
		if act == "rush": _halt()
		elif act == "roll": act = ""; _unroll()
		if act == "aim": _drop_aim()
		_dull -= dt; super(p, me, dt * (.45 if _dull > 0 else 1.0), ship); _tired -= dt
		if act == "" and _tired < 0 and held <= 0 and down <= 0 and not leaving: _begin(p, me, ship)
	elif act == "roll": _roll(p, dt)
	elif act == "aim": _brace(p, me, dt)
	elif not _aim.is_empty(): _charge(p, dt)
	else: _rush(p, me, ship, dt)
	# 地に着いた足が滑らないように、進んだ道のりから脚の振りを決める
	if act != "roll": phase = was + pos.distance_to(at) / (LEG * SWING * big()) * 1.57; sway()
	_lie(p, dt)
	_dip = move_toward(_dip, 1.0 if act in ["rush", "aim"] else 0.0, dt * 1.6)
	if act != "roll": _skel.set_bone_pose_rotation(_head, Quaternion(Vector3.RIGHT, -.30 * _dip + .03 * sin(born * .8)))
	_shell(dt)

# 坂では、足もとの地面に沿って体を傾け、丸い丘の上では少し沈む。下り側の足が浮かないように。転がる間は _roll が自分で傾ける
var _slope := Vector3.ZERO; var _lean := Vector3.ZERO; var _hump := 0.0; var _sink := 0.0; var _look := 0.0   # 測った坂 / いまの傾き / 測った丸み / いま沈む深さ / 次に測るまで
func _lie(p: Planet, dt: float) -> void:
	var d := pos.normalized(); var sz := big(); _look -= dt
	if _look <= 0:
		_look = .2; var f := fwd.slide(d).normalized(); var s := f.cross(d); var h := func(o: Vector3) -> float: return maxf(p.height((pos + o * sz).normalized()), p.sea)
		var a: float = h.call(f * .9); var b: float = h.call(-f * .9); var l: float = h.call(-s * .6); var r: float = h.call(s * .6)
		_slope = (f * (a - b) / (1.8 * sz) + s * (r - l) / (1.2 * sz)).limit_length(.45); _hump = clampf(maxf(p.height(d), p.sea) - (a + b + l + r) / 4, 0, sz * .12)
	var rolls := act == "roll"; var k := 1 - exp(-4 * dt)
	_lean = _lean.lerp(Vector3.ZERO if rolls else _slope, k); _sink = lerpf(_sink, 0.0 if rolls else _hump, k); transform = Transform3D(Basis(Quaternion(d, (d - _lean).normalized())) * transform.basis, transform.origin - d * _sink)

# 板は一枚ずつ順に落ちる。泥を付ける間は、逆に一枚ずつ付く
func _shell(dt: float) -> void:
	_was_shed = shed; shed = move_toward(shed, _goal, dt * (.45 if _goal > shed else .22)); _wet = maxf(0, _wet - dt / 28); _mat.set_shader_parameter("shed", shed); _mat.set_shader_parameter("wet", maxf(_wet, _damp))
	for m in _coats: m.set_shader_parameter("shed", shed)

func _begin(p: Planet, me: Vector3, ship: Vector3) -> void:
	var up := pos.normalized(); var roll := shed > .3 or randf() < .4; _tired = randf_range(9, 15)
	for i in 10:
		var out := (pos - me).slide(up); out = out.normalized() if out.length() > 1 else fwd
		if roll:   # 人から遠いほうへ転がる
			_side = signf(fwd.cross(up).dot(out)) if i < 5 else -signf(fwd.cross(up).dot(out)); var far := TAU * (HALF + TALL) / 2 * big()
			if clear(p, fwd.cross(up) * _side, far, me, ship): act = "roll"; _t = 0; _from = up; _to = (pos + fwd.cross(up) * _side * far).normalized(); _goal = 0; _mat.set_shader_parameter("regrow", 1.0); return
		else:
			var to := out.rotated(up, randf_range(-1.7, 1.7))
			if clear(p, to, row[6] * 7 * RUSH, me, ship): act = "rush"; _t = 0; _speed = 0; want = to; _from = up; _to = (pos + to * row[6] * 7 * RUSH).normalized(); return

# --- 攻め ---
func striking() -> bool: return not _aim.is_empty()   # 前ぶれから、放ち終わるまで
func hunt(g: Game, p: Planet, me: Vector3) -> bool:
	if act != "" or pos.distance_to(me) < TIGHT: return false
	var line := _lane(p, me); var ship := g.ship.position - p.position
	if line.is_empty() or Assault._aside(p, line, ship.normalized()) < LANE * 1.6 or Assault._aside(p, line, me.normalized()) > LANE or p.in_city(me.normalized(), 60): return false
	var n := Assault._stage(p, self); _aim = {"line": line, "stage": n, "show": Omen.lane(n, p, line, LANE, Color(row[3])), "at": me.normalized(), "last": 0.0}; Beasts.dim(n); act = "aim"; _t = 0; _toll = "gather"; return true

func _lane(p: Planet, at: Vector3) -> Array[Vector3]:   # 自分の前から、人のいる所の先まで。街や遺構の手前で終わる
	var up := pos.normalized(); var to := (at.normalized() * pos.length() - pos).slide(up); return Trench.fit(p, up, (pos + to.normalized() * (to.length() + 95)).normalized(), LANE)

# 足を踏み鳴らし、板を震わせる。狙いは人をゆっくり追い、出る少し前に止まる
func _brace(p: Planet, me: Vector3, dt: float) -> void:
	_t += dt; born += dt; stride = 0; var up := pos.normalized(); var sz := big()
	if _t < WARN - LOCK:
		_aim.at = _aim.at.move_toward(me.normalized(), Assault.CREEP * dt / p.R).normalized()
		if _t - _aim.last > .5:
			_aim.last = _t; var next := _lane(p, _aim.at * pos.length())
			if not next.is_empty(): _aim.line = next; _aim.show.queue_free(); _aim.show = Omen.lane(_aim.stage, p, next, LANE, Color(row[3])); Beasts.dim(_aim.stage)
	want = (_aim.line[1] - _aim.line[0]).slide(up).normalized(); fwd = fwd.slide(up).normalized().rotated(up, clampf(fwd.signed_angle_to(want, up), -1, 1) * dt * 2.4)
	var k := _t / WARN; Fx.put(_aim.show, "heat", k); Fx.put(_aim.show, "spread", clampf(_t / 1.2, 0, 1.05)); var beat := pow(absf(sin(_t * 4.2)), 6)
	_mat.set_shader_parameter("quake", k); transform = Transform3D((Basis.looking_at(fwd, up) * Basis(Vector3.RIGHT, -.07 * k + .03 * beat)).scaled_local(Vector3.ONE * sz), pos + up * sz * .05 * beat)
	for i in 2: _skel.set_bone_pose_rotation(_legs[i], Quaternion(Vector3.RIGHT, .35 * pow(absf(sin(_t * 2.1 + i * PI / 2)), 3)))   # 前足で、代わる代わる地を打つ
	if _t < WARN: return
	_mat.set_shader_parameter("quake", 0.0); _aim.show.queue_free(); act = "rush"; _t = 0; _speed = 0; _struck = false; _from = _aim.line[0]; _to = _aim.line[1]; _toll = "crush"; _groove = null
	Trench.carve(p, _aim.line, sz * .62, 4.0); for c in p.craters: if c is Trench and c.a.is_equal_approx(_from) and c.b.is_equal_approx(_to): _groove = c

# 線の上を、端まで突き進む。溝は、鋤の通った所まで伸びる
func _charge(p: Planet, dt: float) -> void:
	_t += dt; stride = 1; born += dt; var sz := big(); _speed = lerpf(_speed, row[6] * 9, 1 - exp(-3.0 * dt)); var all := _from.angle_to(_to) * p.R; _aim.gone = _aim.get("gone", 0.0) + _speed * dt; var k := clampf(_aim.gone / all, 0, 1); var d := _from.slerp(_to, k)
	fwd = (_to - _from).slide(d).normalized(); pos = d * (p.R + maxf(p.height(d), p.sea)); transform = Transform3D((Basis.looking_at(fwd, d) * Basis(Vector3.RIGHT, -.06 + .014 * sin(born * 21))).scaled_local(Vector3.ONE * sz), pos)
	if not is_instance_valid(_plow): _plow = _furrow(p)
	_plow.open(k + .10); if _groove: _groove.t = clampf((k + sz * 1.6 / all) * Trench.RUN, .01, Trench.RUN)
	if k >= 1: _drop_aim(); _groove = null; _halt(); _dull = DAZE; _toll = "crumble"

func _drop_aim() -> void:
	if not _aim.is_empty() and is_instance_valid(_aim.stage): _aim.stage.queue_free()
	_aim = {}; _mat.set_shader_parameter("quake", 0.0); if act == "aim": act = ""
const LOUD := 1.8; var _loud := 0.0   # 土煙を出しつづける秒 / いま出している秒
var _toll := ""   # 鳴らす音 (音を知っている live が鳴らす)

# その向きに far 進む間、人・船・街・遺構・海に近づかないか
func clear(p: Planet, to: Vector3, far: float, me: Vector3, ship: Vector3) -> bool:
	for i in range(1, 9):
		var d := (pos + to * far * i / 7.0).normalized(); var at := d * (p.R + p.ground(d))
		if p.height(d) < p.sea + 1 or p.in_city(d, 50) or p.ruin_near(at, room() + 60) or p.danger(d) != Vector3.ZERO or absf(at.length() - pos.length()) > far * .35: return false
		if minf(at.distance_to(me), at.distance_to(ship)) < room() + 22: return false
	return true

# 脚を腹へ折りたたみ、頭を丸め込んで、一つのいびつな塊になって転がる。背の板が外に来て、泥をこすりつける。滑らずに転がるので、一回りぶん横へ進む。起き上がると、脚を開いて踏ん張る
func _roll(p: Planet, dt: float) -> void:
	_t += dt / TURN; var turn := smoothstep(.06, .34, _t) * .5 + smoothstep(.62, .88, _t) * .5; var rub := smoothstep(.32, .38, _t) * (1 - smoothstep(.56, .62, _t)); turn += rub * .075 * sin((_t - .32) * TAU * 6)   # 背中で三度ゆする
	var a := TAU * turn; var d := _from.slerp(_to, clampf(turn, 0, 1)); var sz := big(); born += dt; var side := absf(wrapf(a, -PI, PI)); var fold := smoothstep(.0, .12, _t) * (1 - smoothstep(.80, .89, _t)); var brace_ := smoothstep(.82, .90, _t) * (1 - smoothstep(.94, 1.0, _t))   # 丸まる度合い / 起き上がって踏ん張る度合い
	for i in _legs.size():   # 脚は付け根から腹の中へ。一本ずつ深さを変えて、腹の側もいびつにする
		var in_ := 1 if i % 2 == 0 else -1; var deep: float = [1.35, 1.12, 1.05, 1.42, 1.30, 1.18][i]
		_skel.set_bone_pose_rotation(_legs[i], Quaternion(Vector3.BACK, in_ * (deep * fold - .30 * brace_)) * Quaternion(Vector3.RIGHT, fold * (.35 - .3 * (i / 2)))); _skel.set_bone_pose_rotation(_shins[i], Quaternion(Vector3.BACK, in_ * (.75 * fold + .22 * brace_)))
	_skel.set_bone_pose_rotation(_head, Quaternion(Vector3.RIGHT, -2.5 * fold)); _skel.set_bone_pose_scale(_head, Vector3.ONE.lerp(Vector3(.92, .92, .72), fold))
	var up_ := smoothstep(0, .5, side); var h := lerpf(MID, sqrt(pow(HALF * .92 * sin(a), 2) + pow(TALL * cos(a), 2)), maxf(up_, fold)) * sz; pos = d * (p.R + p.ground(d)); fwd = fwd.slide(d).normalized()
	var ends: Array = [1, -1].map(func(q: int) -> float: return p.ground((pos + fwd * q * sz * .95).normalized())); var lean := atan2(ends[0] - ends[1], 1.9 * sz) * up_; h -= maxf(0, p.ground(d) - (ends[0] + ends[1]) / 2) * .5 * up_   # 坂では、前後の地面に沿って傾ける。両端が浮かないように
	var b2 := Basis(fwd.cross(d), lean) * Basis.looking_at(fwd, d).rotated(fwd, a * _side); transform = Transform3D(b2.scaled_local(Vector3.ONE * sz), pos + d * (h - sz * .06 * brace_) - b2.y * MID * sz); _wet = maxf(_wet, minf(1, _t * 1.4))
	if _t >= 1: act = ""; _tired = randf_range(6, 10); _unroll()
func _unroll() -> void: _skel.set_bone_pose_scale(_head, Vector3.ONE); for q in _legs + _shins: _skel.set_bone_pose_rotation(q, Quaternion.IDENTITY)

func _rush(p: Planet, me: Vector3, ship: Vector3, dt: float) -> void:
	_t += dt; stride = 1; var up := pos.normalized(); var sz := big(); fwd = fwd.slide(up).normalized().rotated(up, clampf(fwd.signed_angle_to(want.slide(up), up), -1, 1) * dt * 1.6); born += dt
	var ready_ := smoothstep(.6, 1.6, _t); _speed = lerpf(_speed, row[6] * 7 * ready_, 1 - exp(-1.6 * dt)); var d := (pos + fwd * _speed * dt).normalized(); var ahead := (pos + fwd * (room() + _speed * .9)).normalized() * pos.length()
	var stop := p.in_city(ahead.normalized(), 30) or p.height(ahead.normalized()) < p.sea + 1 or p.ruin_near(ahead, room() + 50) or minf(ahead.distance_to(me), ahead.distance_to(ship)) < room() + 14
	if stop or _t > RUSH + 1.6: _halt(); return
	pos = d * (p.R + maxf(p.height(d), p.sea)); var tilt := -.05 * ready_; transform = Transform3D((Basis.looking_at(fwd.slide(d).normalized(), d) * Basis(Vector3.RIGHT, tilt + .012 * sin(born * 19) * ready_)).scaled_local(Vector3.ONE * sz), pos + d * sz * .02 * absf(sin(phase)))
	if _t > .9 and not is_instance_valid(_plow): _plow = _furrow(p)
	if is_instance_valid(_plow): _plow.open(_from.angle_to(d) / maxf(_from.angle_to(_to), .001) + .10)

func _halt() -> void:   # 急に止まると、泥の板が割れて前へ落ちる
	act = ""; _tired = randf_range(8, 14); _drop(BREAK); pause = true; timer = 5; _go = Vector3.ZERO
	if is_instance_valid(_plow): _plow.settle(); _plow = null

# 鋤が左右へ押し分けた土の盛り上がり
func _furrow(p: Planet) -> Clods:
	var spots := []; var far := _from.angle_to(_to) * p.R; var n := int(far / big() / .12); var side := _from.cross(_to).normalized()
	for i in n * 2:
		var k := float(i / 2) / n; var d := (_from.slerp(_to, k * 1.06) + side * (1 if i % 2 else -1) * big() * randf_range(.95, 1.35) / p.R).normalized(); var s := Clods._some(big() * .19)
		spots.append([Transform3D(Fx.toward(d) * Basis(Vector3(randf() - .5, .3, randf() - .5).normalized(), randf_range(.2, 1.1)) * Basis.from_scale(Vector3(s, s * randf_range(.7, 1.1), s * randf_range(.7, 1.1))), d * (p.R + p.ground(d))), k])
	var c := Clods.new(spots); Beasts.dye(c._m, p, _from); p.add_child(c); return c

func live(g: Game, me: Vector3, dt: float) -> void:
	if dying >= 0: return
	var near := clampf(1 - pos.distance_to(me) / 420, 0, 1); var up := pos.normalized()
	_eyes.set_shader_parameter("emit", lerpf(.5, 1.7, smoothstep(.08, -.12, up.dot((g.star.position - _p.position).normalized()))))   # 夜は、目の光を少し強める
	if _toll != "": g.sound.spells.hit(_toll, pos, _p, 1.2, .8, true); if _toll == "crush": g.settle_ship(); g.progress.save_soon()
	_toll = ""
	if act == "aim": g.shake = maxf(g.shake, (.25 + .6 * _t / WARN) * near); _step -= dt; if _step < 0: _step = .37; Clods.burst(_p, _dirt, pos + fwd * big() * 1.2, 8, big() * 1.0, big() * .10, 1.2); Clods.splat(_p, _mud, heart(), 14, big() * .8, big() * .05)
	if act == "rush" and not _struck and g.on_foot():   # 鋤の前と、胴のわきに触れたら、横へ飛ばす
		var to := g.walker.pos - _p.position - pos; var side := to.slide(up).slide(fwd); var far := to.dot(fwd)
		if far < big() * 2.5 and far > -big() and side.length() < LANE * .85 and to.dot(up) < 26: _struck = true; Assault.toss(g, (side.normalized() if side.length() > .5 else fwd.cross(up)) + fwd * .5, FORCE)
	var busy := act == "roll" and _t < .95 or act == "rush" and _speed > 6
	# 土煙と、たくさんの土くれは、見せ場だけ: 転がりは背をこすりつける間、突進は人のそばを通る間。煙が消えるまで入れて3秒に収める
	var heavy := busy and _loud < LOUD and (_t > .32 and _t < .62 if act == "roll" else pos.distance_to(me) < 70); _loud = _loud + dt if heavy else _loud if busy else 0.0
	_dust.emitting = heavy; _dust.transform = Transform3D(Fx.toward(up), pos + (fwd * big() * 1.6 if act == "rush" else Vector3.ZERO)); _step -= dt
	_dust.color.a = .75 if act == "roll" else 1.0   # 転がる間は、背の板が見えるように、少し薄く
	if busy: g.shake = maxf(g.shake, .55 * near)
	if busy and _step < 0:
		_step = .3; if heavy: Clods.burst(_p, _dirt, pos + fwd * big() * (2.0 if act == "rush" else 0.0), 10 if _aim.is_empty() else 26, big() * (1.4 if _aim.is_empty() else 2.0), big() * (.12 if _aim.is_empty() else .22), 1.6 if _aim.is_empty() else 2.2); Clods.splat(_p, _mud, pos + up * big() * (.25 if act == "roll" else .5), 34, big() * (1.5 if act == "roll" else 1.9), big() * .085)
		g.magic._break(_p, Force.new(_p, _p.cities).targets(pos + fwd * big(), big() * 1.4).filter(func(t): return t.kind in [Fragile.TREE, Fragile.ROCK] and not _p.in_city(t.at.origin.normalized())), false)
	if heavy and act == "roll" and int(_t * 14) != _mark: _mark = int(_t * 14); Clods.smear(_p, _mud, pos, Vector2(1.5, .75) * big(), fwd, 30, big() * .13, .05); Clods.burst(_p, _dirt, pos - fwd.cross(up) * _side * big() * .7, 8, big() * .7, big() * .14, 1.2)   # 押しつぶされた草の上に、泥が残る
	if shed > _was_shed and int(shed * 20) != int(_was_shed * 20): Clods.burst(_p, _dirt, heart(), 10, big() * 1.0, big() * .16, 1.6); Clods.splat(_p, _mud, heart(), 20, big() * 1.0, big() * .06)

func footing() -> float: return signf(sin(phase * 3))   # 三つの対が、順に着く
