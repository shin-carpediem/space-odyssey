class_name Game extends Node3D
# 司令塔。場面(Mode)の切り替えと、鳥・歩行者・生き物・部屋の橋渡しをする。
enum Mode { FLY, TWEEN, WALK }

# 目の前でできること。run がなければ案内だけ
class Action:
	var text: String
	var run: Callable
	func _init(t: String, r := Callable()) -> void: text = t; run = r

var progress := Progress.new()
var resume := Resume.new()
var mode := Mode.FLY
var world := Node3D.new()    # 浮動原点: 直下の子をまとめてずらす
var planets: Array[Planet] = []
var star: Node3D
var ahead: Ahead             # 遠くの物の描き方の支度
var cam := Camera3D.new()
var lamp := SpotLight3D.new()
var heavens := Heavens.new()
var hud: Hud
var sound: Sound
var bird := Bird.new()
var walker := Walker.new()
var fauna := Fauna.new()
var monsters := Monsters.new(self)
var magic := Magic.new(self)
var prewarm := Prewarm.new([Volley.steps] + Monsters.first())
var clock := 0.0             # 世界の時計
var hush := 0.0              # 風が止む残り秒。敵の裂け目が開くと、草も塵もしばらく止まり、また動きだす
var shake := 0.0             # 画面の揺れ
var near: Planet             # いちばん近い天体
var alt := 1e9               # その地表からの高さ
var mouse := Vector2.ZERO    # このフレームの視点の動き。マウスと右スティックの合計
var held := false            # ブラウザ: マウスを捕まえていたか


func _ready() -> void:
	Controls.setup(); Settings.restore()
	if not get_tree().node_added.is_connected(Shape.unlit): get_tree().node_added.connect(Shape.unlit)   # いちばん先に。この後に置く物すべてを見る
	get_tree().paused = false
	progress.restore(); var was := resume.open(self)
	get_viewport().size_changed.connect(_fit_scale)
	_fit_scale()
	hud = Hud.new()
	hud.g = self
	for n in [world, heavens, hud]: add_child(n)
	var pads := Touch.new(); pads.g = self; pads.font = hud.font; hud.add_child(pads); hud.move_child(pads, hud.menu.get_index())   # 設定画面より奥に置く
	sound = Sound.new(self); add_child(sound)
	world.add_child(bird)
	bird.flapped.connect(func(force: float): sound.spells.hit("wing", Vector3.ZERO, bird, .5 * force))
	world.add_child(cam)
	cam.near = .15; cam.far = 600000; cam.fov = 70
	cam.make_current()
	lamp.spot_range = 70; lamp.spot_angle = 38; lamp.light_energy = 4; lamp.light_cull_mask &= ~Shape.UNLIT
	cam.add_child(lamp)
	var warm := OmniLight3D.new(); warm.omni_range = 220; warm.light_energy = .0001; cam.add_child(warm)   # 見えない灯り。技の灯りが初めて点く瞬間に、見えている物すべての描き方を作り直して画面が止まるのを防ぐ
	Gate.warm(cam); Crash.warm(cam); Assault.warm(cam); Pelt.warm(cam); Rebirth.warm(cam); Town.warm(cam); Crash.warm_first(cam); heavens.warm(cam)
	prewarm.also(Volley.steps())   # 始まりの画面で済まないうちに触れても、歩きだしてから裏で済ませる
	_make_world()
	if was.is_empty() or not Resume.return_to(self, was): _start_by_city()   # 途中で読み込み直されたら、いた所から
	if not OS.has_feature("web"): Input.mouse_mode = Input.MOUSE_MODE_CAPTURED   # ブラウザは、クリックされる前にマウスを捕まえようとすると断ってエラーを出す。クリックは _input が受ける


# 旅は、いつも東京のすぐ外から始まる。街の全体を見渡して立つ。街の外なので、すぐ技を使える
const FROM := Vector2(195.3, 108.5)   # 東京のどちら側か (度) と、縁からの隔たり (m)。森のとぎれた草の野で、足もとの道が街の塔へ続く。日を背にして、木にも丘にもさえぎられず、富士山の影も届かない所
func _start_by_city() -> void:
	var p: Planet = planets[0]; var dir := Vector3.ZERO; var c: City
	for q in p.cities:   # まわりが技でえぐれて、立てないか街が見えないときは、東京の別の側から。それもなければ次の街
		for i in 72:   # 二巡目は、街のすぐそばで
			var turn := deg_to_rad(FROM.x + 10 * ((i % 36 + 1) / 2) * (1 if i % 2 else -1))
			dir = q.beside(turn, FROM.y if i < 36 else 40.0)
			if p.overlooks(dir, q): c = q; break
		if c: break
	if c == null: c = p.cities[0]; dir = c.beside(deg_to_rad(FROM.x), FROM.y)
	var face := (c.center - dir).slide(dir).normalized()
	walker.place(p.position + dir * (p.R + p.ground(dir)), face); walker.pitch = .08
	cam.fov = 75; near = p; mode = Mode.WALK
	p.prepare_ground(walker.eye(p).origin - p.position)
	shift_origin(walker.pos)
	hud.say(p.body.label(), 5)

# 旅の舞台は地球だけ。月と惑星は、空の絵 (heavens.gd)
func _make_world() -> void:
	_make_star(Galaxy.SUN)
	var p := Planet.new(); p.rang.connect(func(what: String, at: Vector3, force: float, pitch: float) -> void: sound.spells.hit(what, at, p, force, pitch))
	world.add_child(p); p.setup(Galaxy.earth(), 1, progress.scars); planets.append(p)
	progress.save()

func _make_star(col: Color) -> void:
	star = Node3D.new()
	world.add_child(star)
	var m := MeshInstance3D.new()
	m.mesh = Shape.ball(5000, 10000, 96)
	m.material_override = Shape.shader("star", {"col": Shape.v3(col)})
	var gl := MeshInstance3D.new()
	gl.mesh = QuadMesh.new()
	gl.scale = Vector3.ONE * 60000
	gl.material_override = Shape.shader("glow", {"col": Shape.v3(col) * 1.5, "inner": .16, "sky": 1.0})
	for n in [m, gl]:
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF  # 恒星は光源なので影を落とさない
		star.add_child(n)

# 吹雪の雲の向こうでは、日輪は隠れ、弱いにじみだけが残る (にじみは shaders/drift.gdshader)
func _dim_star(by: float) -> void:
	var disc: Node3D = star.get_child(0); var hide := smoothstep(.1, .6, by); disc.visible = hide < 1; disc.scale = Vector3.ONE * maxf(1 - hide, .01)
	Fx.put(star.get_child(1), "fade", 1 - .9 * hide)

func shift_origin(by: Vector3) -> void:
	for c in world.get_children():
		c.position -= by
	walker.pos -= by

# --- 毎フレーム ---
func _process(dt: float) -> void:
	dt = minf(dt, .05)
	mouse += Controls.stick(dt)
	if OS.has_feature("web"):   # ESC はブラウザが受け取ってマウスを放すだけなので、それを一時停止とみなす
		var now := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
		if held and not now: held = false; hud.menu.open(); return
		held = now
	if progress.notice != "": hud.say(progress.notice, 10); progress.notice = ""
	_stir(dt)   # 誰かが動く前に、えぐれていく地面を進める
	match mode:
		Mode.FLY: _fly(dt)
		Mode.WALK: _walk(dt)
	bird.tick(walker.pos, dt, walker.facing)
	magic.tick(dt); progress.tick(dt); resume.tick()
	hush = maxf(0, hush - dt); var stir := 1 - smoothstep(0, .4, hush); clock += dt * stir; heavens.air.speed_scale = stir
	_wildlife(dt)
	shake = maxf(0, shake - shake * 2.5 * dt - .05 * dt)
	var k := Time.get_ticks_msec() * .001   # 描画の速さが違っても同じ揺れになる
	cam.h_offset = (sin(k * 71) + sin(k * 113)) * .09 * shake * Settings.shake; cam.v_offset = (sin(k * 83) + sin(k * 97)) * .09 * shake * Settings.shake
	RenderingServer.global_shader_parameter_set("game_time", fmod(clock, 3600))
	mouse = Vector2.ZERO
	var me := walker.pos if on_foot() else bird.position
	if me.length() > 800: shift_origin(me)
	heavens.crypt = near.dusk_at(cam.position - near.position) * .4 if near and near.landable else 0.0   # 神殿のまわりは薄暗い
	heavens.shelter = near.gloom_at(cam.position - near.position) if near and near.landable else 0.0
	if near: heavens.lead(star, near, cam.position)
	var dark := heavens.update(cam.position, near, alt, star.position, Galaxy.SUN, planets)
	_dim_star(heavens.snow)
	lamp.visible = on_foot() and dark
	for p in planets: p.update_lod(cam.position - p.position, clock)
	if ahead == null: ahead = Ahead.new(planets, star, cam.global_position); ahead.open(cam)
	ahead.tick(cam, planets, dt)
	hud.tick(dt); prewarm.tick(cam, hud._waiting(), not Ahead.busy and (hud._waiting() or on_foot() or prewarm._side) and not Crash.rush and monsters.busy <= 0 and get_tree().get_nodes_in_group("spell").is_empty(), dt)

func _wildlife(dt: float) -> void:
	var me := walker.pos if on_foot() else bird.position
	if near and near.landable and alt < 260: fauna.tick(near, me - near.position, dt, not on_foot() or Controls.on("boost")); monsters.tick(near, me - near.position, dt)
	elif fauna.planet and alt > 400: fauna.clear(); monsters.clear()

# 高解像度の画面では3Dだけ縦1200px相当で描いて拡大する(文字は等倍のまま)
func _fit_scale() -> void:
	Settings.apply()
	if Controls.touch or Controls.phone:   # スマホでは影を近くだけ・1枚で描いて軽くする。後から切りかえると、見えている物すべての描き方が作り直され、初めて開いた時は 5 秒止まる。スマホだと分かっていれば、始めからこの影にする
		var one := DirectionalLight3D.SHADOW_ORTHOGONAL; heavens.sun.directional_shadow_max_distance = 120; RenderingServer.directional_shadow_atlas_set_size(2048, true)
		if heavens.sun.directional_shadow_mode != one: heavens.sun.directional_shadow_mode = one; Fx.glimpse_again(get_tree()); prewarm._done.clear()   # 敵の支度も、次に出る分からやり直す
	# 画素の細かいスマホは、3Dだけ粗く描いて軽くする
	get_viewport().scaling_3d_scale = clampf((720.0 if Controls.touch else 1200.0) / DisplayServer.window_get_size().y, .4 if Controls.touch else .5, 1.0) if DisplayServer.get_name() != "headless" else 1.0
	if Controls.light: get_viewport().scaling_3d_scale *= .7; heavens.sun.directional_shadow_max_distance = 60   # 続けて止められた後は、3D をさらに粗く、影は近くだけ

func on_foot() -> bool: return mode == Mode.WALK

# --- 飛行 ---
func _find_near(pos: Vector3) -> void:
	near = null; alt = 1e9
	for p in planets:
		var a := pos.distance_to(p.position) - p.R
		if a < alt: near = p; alt = a
	if near.landable and alt < near.R:
		alt -= near.ground((pos - near.position).normalized(), pos.distance_to(near.position))   # 宙に浮くものの下では、下の地面から測る

func _fly(dt: float) -> void:
	_find_near(bird.position)
	bird.steer(mouse, near, alt, dt)
	var was := bird.position
	bird.position += bird.vel * dt
	_bump(was)
	bird.aim_camera(cam, dt)

# えぐれていく地面を一コマ分進め、立っている人を一緒に運ぶ。落ちるのに任せると、コマの遅い機械で宙に浮く
func _stir(dt: float) -> void:
	for p in planets:
		if p.works: p.works.tick(cam.position - p.position, dt, walker if p == near and on_foot() else null, prewarm)
		if not p.body.map: Marvels.turn(p, dt, [[walker.pos - p.position, Footing.HEAD, 0.0]] if p == near and on_foot() else [])
		var up := (walker.pos - p.position).normalized(); var was := p.wade(up) if p == near and on_foot() and not p.still() else 0.0
		if not p.stir(dt) or p != near or not on_foot(): continue
		var by := up * (p.wade(up) - was)
		if walker.grounded: walker.pos += by

# 建物・地表にぶつかったら、面に沿って滑り、勢いを失う。落ちて終わることはない
func _bump(was: Vector3) -> void:
	var lp := bird.position - near.position
	var safe := near.push_out(near.crags(lp).glide(was - near.position, lp, 4), 5)
	if safe != lp: bird.position = near.position + safe; bird.graze((safe - lp).normalized())
	var up := (bird.position - near.position).normalized()
	var floor_r := near.R + near.deck(up, bird.position.distance_to(near.position)) + 4
	if bird.position.distance_to(near.position) < floor_r: bird.position = near.position + up * floor_r; bird.graze(up)

const LANDING := 2.2         # 舞い降りる秒数
const HOP := 1.1             # 背から降りる、背に乗る秒数
func _land() -> void:
	var up := (bird.position - near.position).normalized()
	var lp := bird.position - near.position; var crags := near.crags(lp, 200)
	if near.rocks and near.rocks.close(lp):   # 自然遺産の上では、いちばん近い平らな所へ
		up = crags.flat(near, lp)
		if up == Vector3.ZERO: hud.say("足もとが急で、降りられる平らな所がない", 3); return
	elif crags.beside(lp, 5): up = crags.aside(near, lp)   # 野の岩の上には降りず、すぐ脇へ
	mode = Mode.TWEEN
	var fwd := (-bird.basis.z).slide(up)
	if fwd.length() < .05: fwd = bird.basis.y.slide(up)
	var p := near; var from := lp
	var foot := func() -> Vector3: return up * (p.R + p.deck(up, from.length()))   # 降りるあいだに地面が変わっても、地面に立つ
	var q0 := bird.quaternion; var q1 := Basis.looking_at(fwd.normalized(), up).get_rotation_quaternion()
	bird.stop()
	var t := create_tween()
	t.tween_method(func(k: float):
		var dt := get_process_delta_time(); bird.position = p.position + from.lerp(foot.call() + up * Bird.TALL, k)
		bird.quaternion = q0.slerp(q1, minf(k * 1.5, 1)); bird.pose_between(1 - k, .9, dt); bird.aim_camera(cam, dt), 0.0, 1.0, LANDING).set_trans(Tween.TRANS_SINE)
	t.tween_callback(func(): _alight(p, foot.call(), fwd.normalized()))

# 背から降りて、振り返る。全身が見える所まで離れると、鳥は飛び去る
func _alight(p: Planet, foot: Vector3, fwd: Vector3) -> void:
	bird.settle(p, foot, fwd); var up := foot.normalized(); var side := fwd.cross(up)
	var outs := [side, -side, fwd, -fwd].map(func(s: Vector3) -> Vector3: return p.push_out(foot + s * 13 + up, 1).normalized())
	var fall := func(d: Vector3) -> float: return absf(p.R + p.deck(d, foot.length() + 2) - foot.length())
	var out: Vector3 = outs[0] if not p.crags(foot).close(foot) and not p.crags(foot).beside(foot, 14) else outs.reduce(func(a, b): return b if fall.call(b) < fall.call(a) - .5 else a)   # 岩の上では、段差のない側へ降りる
	var at := out * (p.R + p.deck(out, foot.length() + 2)); walker.place(p.position + at, (foot - at).slide(out).normalized()); walker.pitch = .16
	_step_over(p, bird.seat(), func() -> Transform3D: return walker.eye(p), func():
		mode = Mode.WALK; bird.leave(at)
		hud.say("%s ── %s" % [p.body.name, p.body.label()], 5); progress.save())

# 目を、いまの所から次の所へ、弧を描いて移す。from は世界の座標
func _step_over(p: Planet, from: Transform3D, to: Callable, done: Callable) -> void:
	var a := Transform3D(from.basis, from.origin - p.position); var fov := cam.fov; var t := create_tween()
	t.tween_method(func(k: float):
		var b: Transform3D = to.call(); var end := b.origin - p.position; var up := end.normalized()
		cam.transform = Transform3D(Basis(a.basis.get_rotation_quaternion().slerp(b.basis.get_rotation_quaternion(), k)), p.position + a.origin.lerp(end, k) + up * sin(k * PI) * 1.2); cam.fov = lerpf(fov, 75, k), 0.0, 1.0, HOP).set_trans(Tween.TRANS_SINE)
	t.tween_callback(done)

# 背に乗り、飛び立つ
func _mount() -> void:
	mode = Mode.TWEEN; var p := near
	_step_over(p, cam.transform, bird.seat, func():
		bird.ride(); var from := bird.position - p.position; var rise := clampf(p.crags(from, 60).reach(from, from.normalized(), 32) - 9, 2, 22); var t := create_tween()   # 張り出しの下では、つかえない高さまで
		t.tween_method(func(k: float):
			var dt := get_process_delta_time(); bird.position = p.position + from + from.normalized() * rise * maxf(0, k - .12) / .88
			bird.pose_between(k, 1.0 if k > .12 else 0.0, dt); bird.aim_camera(cam, dt), 0.0, 1.0, 1.7).set_trans(Tween.TRANS_SINE)
		t.tween_callback(func(): mode = Mode.FLY; bird.speed = 22))

# 大きな鳥を呼ぶ。来れば、そのまま背に乗る。来る途中でもう一度呼ぶと、帰す。もうそばにいれば、すぐ乗る
func call_bird() -> void:
	if mode != Mode.WALK or not near.landable: return
	var me := walker.pos - near.position
	if bird.can_mount(near, me): _mount()
	elif bird.called: bird.leave(me); hud.say("鳥を帰した", 2)
	elif not bird.come(near, me, walker.facing): hud.say("鳥は、空の開けた所で呼べる", 3)

# 呼んだ鳥が着いたら、背に乗る。空の見えない所へ入っていたら、鳥は外で待ち、出てくれば迎えに来る
func _meet() -> void:
	var me := walker.pos - near.position; var out := Bird.open(near, me)
	if bird._t == 0 and not out: hud.say("鳥は、外で待っている", 3)
	if not out or walker.dodging > 0: return
	if bird.can_mount(near, me): _mount()
	elif Engine.get_process_frames() % 20 == 0: bird.come(near, me, walker.facing)

# --- 徒歩 ---
func _walk(dt: float) -> void:
	alt = 0
	walker.step(near, mouse, Controls.move(), Controls.on("boost"), Controls.on("jump"), dt)
	if near.lumen: near.lumen.carry(self, dt)
	if bird.called and bird.way == Bird.Way.WAIT: _meet(); if mode != Mode.WALK: return
	cam.transform = walker.eye(near)
	cam.fov = lerpf(cam.fov, 75 + 16 * clampf((walker.vel.length() - 12) / 40, 0, 1), 1 - exp(-8 * dt))   # 駆け抜けるとき、視界が広がって速さが出る

# --- 目の前でできること ---
func action() -> Action:
	match mode:
		Mode.FLY: return _flying_action()
		Mode.WALK: return _walking_action()
	return null

func prompt() -> String:
	var a := action()
	return a.text if a else ""

func can_act() -> bool:
	var a := action()
	return a != null and a.run.is_valid()

func interact() -> void:
	var a := action()
	if a and a.run: a.run.call()

# 街の扉をくぐって、別の街の扉の前へ出る
func _pass_gate(gate: Array) -> void:
	var dir: Vector3 = gate[1].normalized()
	walker.place(near.position + dir * (near.R + near.ground(dir)), walker.facing)
	if bird.called: bird._go(Bird.Way.AWAY); bird.come(near, walker.pos - near.position, walker.facing)   # 呼んだ鳥は、出た先の空から来る
	ahead.hop(); fauna.clear(); monsters.clear(); hud.flash = 1.0; hud.say("扉を抜けた ── %s" % (gate[0].title if gate[0] else "遠い地"), 4)

func _flying_action() -> Action:
	if not near or not near.landable or alt >= 80: return null
	if not near.body.gem and near.ground((bird.position - near.position).normalized()) <= near.sea + 1: return Action.new("水の上には降りられない")
	return Action.new("[F] 降りる", _land)

func _walking_action() -> Action:
	var me := walker.pos - near.position
	var gate := near.gate_near(me)
	if not gate.is_empty(): return Action.new("[F] 扉をくぐる ── %sへ" % (gate[0].title if gate[0] else "遠い地"), _pass_gate.bind(gate))
	var who := near.person_near(me)
	if who: return Action.new("[F] 話しかける", _talk.bind(who, Themes.INFO[near.body.theme].lines))
	return Action.new("[F] 鳥の背に乗る", _mount) if bird.can_mount(near, me) else null

func _talk(who: Person, lines: Array) -> void:
	hud.msgs.clear()
	hud.say("「%s」" % who.speak(lines), 6, true)

# --- 敵の攻撃 ---
# 敵の攻撃が届いた。体力はないので倒れない。回避でぎりぎりかわすと「見切り」: 一瞬、時がゆるむ
func struck() -> void:
	if mode != Mode.WALK or walker.dodging <= 0 or Engine.time_scale != 1: return
	Engine.time_scale = .3; get_tree().create_timer(.45, true, false, true).timeout.connect(func(): Engine.time_scale = 1)
	hud.flash = maxf(hud.flash, .25); hud.say("見切り", 1.5)

# --- 入力 --- 割り当ては controls.gd
func _input(ev: InputEvent) -> void:
	Controls.watch(ev)
	if ev is InputEventMouseMotion:
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED: mouse += Controls.turn(ev)
		return
	if ev.is_action_pressed("pause"): hud.menu.open()
	elif ev is InputEventMouseButton and ev.pressed and ev.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]: magic.step(-1 if ev.button_index == MOUSE_BUTTON_WHEEL_UP else 1)   # ホイールで技を前後へ
	elif ev is InputEventMouseButton and ev.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and not Controls.touch and ev.device != InputEvent.DEVICE_ID_EMULATION: Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif ev.is_action_pressed("interact"): interact()
	elif ev.is_action_pressed("cast"): magic.cast()
	elif ev.is_action_pressed("dodge") and mode == Mode.WALK and walker.dash(Controls.move(), (walker.pos - near.position).normalized()):
		Fx.motes(near, walker.pos - near.position, Color(.8, .9, 1), 30, 3, .5)
	elif ev.is_action_pressed("view"):
		call_bird()
	elif ev.is_action_pressed("help"): hud.toggle_help()
	elif ev.is_action_pressed("spell_next"): magic.choose(magic.current.school)
	elif ev.is_action_pressed("spell_prev"): magic.choose(magic.current.school, -1)
	elif ev.is_action_pressed("school_next"): magic.choose((magic.current.school + 1) % Magic.SCHOOLS.size())
	elif ev.is_action_pressed("school_prev"): magic.choose(posmod(magic.current.school - 1, Magic.SCHOOLS.size()))
	else:
		for i in Magic.SCHOOLS.size(): if ev.is_action_pressed("school_%d" % (i + 1)): magic.choose(i)


func _exit_tree() -> void: resume.close()
func _notification(w: int) -> void:
	if w == NOTIFICATION_WM_CLOSE_REQUEST: progress.save()
	elif w == NOTIFICATION_APPLICATION_FOCUS_OUT and is_node_ready() and not hud.menu.visible: hud.menu.open()   # よそ見の間に進まない
