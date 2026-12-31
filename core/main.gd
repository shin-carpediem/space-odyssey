class_name Game extends Node3D
# 司令塔。場面(Mode)の切り替えと、船・歩行者・生き物・部屋の橋渡しをする。
enum Mode { FLY, TWEEN, WALK, WARP }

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
var wormholes := []          # {node, from, to}
var _hole_wait := 0.0
var star: Node3D
var ahead: Ahead             # 星系の物の描き方の支度。星系に入るたびに作り直す
var cam := Camera3D.new()
var lamp := SpotLight3D.new()
var heavens := Heavens.new()
var hud: Hud
var sound: Sound
var ship := Ship.new()
var walker := Walker.new()
var fauna := Fauna.new()
var monsters := Monsters.new(self)
var magic := Magic.new(self)
var prewarm := Prewarm.new(Monsters.first())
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
	ship.pit.g = self
	for n in [world, heavens, hud]: add_child(n)
	var pads := Touch.new(); pads.g = self; pads.font = hud.font; hud.add_child(pads); hud.move_child(pads, hud.menu.get_index())   # 設定画面より奥に置く
	sound = Sound.new(self); add_child(sound)
	world.add_child(ship)
	world.add_child(cam)
	cam.near = .15; cam.far = 600000; cam.fov = 70
	cam.make_current()
	lamp.spot_range = 70; lamp.spot_angle = 38; lamp.light_energy = 4; lamp.light_cull_mask &= ~Shape.UNLIT
	cam.add_child(lamp)
	var warm := OmniLight3D.new(); warm.omni_range = 220; warm.light_energy = .0001; cam.add_child(warm)   # 見えない灯り。技の灯りが初めて点く瞬間に、見えている物すべての描き方を作り直して画面が止まるのを防ぐ
	Gate.warm(cam); Crash.warm(cam); Assault.warm(cam); Pelt.warm(cam); Rebirth.warm(cam); Town.warm(cam); Crash.warm_first(cam); heavens.warm(cam)
	if was.get("sys") is float and progress.systems.any(func(q): return q.id == int(was.sys)): progress.sys_id = int(was.sys)
	if resume.home: progress.sys_id = Galaxy.START; progress.wake = Progress.EARTH
	load_system(progress.sys_id, progress.wake)
	var again := not was.is_empty() and Resume.return_to(self, was)   # 途中で読み込み直されたら、いた所から
	if not again and progress.sys_id == Galaxy.START and progress.wake == Progress.EARTH: _start_by_city()
	if not OS.has_feature("web"): Input.mouse_mode = Input.MOUSE_MODE_CAPTURED   # ブラウザは、クリックされる前にマウスを捕まえようとすると断ってエラーを出す。クリックは _input が受ける
	if not again and progress.visited.size() > 1: hud.say(progress.here().name + " に帰還", 6)


# 太陽系での旅は、いつも東京のすぐ外から始まる。街の全体を見渡して立ち、船はすぐ後ろに停めてある。街の外なので、すぐ技を使える
const FROM := Vector2(190, 40)   # 東京のどちら側か (度) と、縁からの隔たり (m)。日を背にして、木にも丘にもさえぎられず、富士山の影も届かない所
func _start_by_city() -> void:
	var p: Planet = planets[2]; var dir := Vector3.ZERO; var c: City
	for q in p.cities:   # まわりが技でえぐれて、立てないか街が見えないときは、東京の別の側から。それもなければ次の街
		for i in 36:
			var turn := deg_to_rad(FROM.x + 10 * ((i + 1) / 2) * (1 if i % 2 else -1))
			dir = q.beside(turn, FROM.y)
			if p.overlooks(dir, q): c = q; break
		if c: break
	if c == null: c = p.cities[0]; dir = c.beside(deg_to_rad(FROM.x), FROM.y)
	var face := (c.center - dir).slide(dir).normalized(); var back := (dir * p.R - face * 11).normalized()   # 船の鼻先に、街を向いて立つ
	ship.idle(); ship.transform = Transform3D(Basis.looking_at(face, dir), p.position + back * p.R); ship.cam_rot = ship.quaternion; ship.show_outside()
	walker.place(p.position + dir * (p.R + p.ground(dir)), face); walker.pitch = .08
	cam.fov = 75; near = p; mode = Mode.WALK
	settle_ship()
	p.prepare_ground(walker.eye(p).origin - p.position)
	shift_origin(walker.pos)
	hud.say(p.body.label(), 5)

# --- 星系 ---
func load_system(id: int, at := Progress.EARTH) -> void:
	progress.arrive(id)
	var s := progress.here()
	fauna.clear(); monsters.clear()
	for p in planets:
		world.remove_child(p)
		p.free()
	planets.clear(); ahead = null
	if star:
		star.free()
		star = null
	if id != 0: _make_star(s.col)
	for b in Galaxy.bodies(id):
		var p := Planet.new()
		world.add_child(p)
		p.setup(b, id, progress.scars)
		planets.append(p)
	_make_wormholes()
	heavens.enter_system(progress.systems, s)
	_appear(planets.filter(func(p): return p.body.index == at)[0] if id == Galaxy.START else planets[0])
	progress.save()

# その天体を正面に見る宇宙に、船を出す
func _appear(tgt: Planet) -> void:
	var to_sun := (star.position - tgt.position if star else Vector3(.3, .25, 1)).normalized()
	var side := to_sun.cross(Vector3.UP).normalized()
	var dist := tgt.R * (9.0 if tgt.body.type == "hole" else 3.0)
	ship.position = tgt.position + (Gem.CROWN * tgt.R * 2.2 if tgt.body.gem else (to_sun * .75 + side * .75 + Vector3.UP * .25).normalized() * dist)   # エウロパでは、水晶の峰の土地の真上
	ship.look_at_from_position(ship.position, tgt.position + side * tgt.R * .5)
	ship.cam_rot = ship.quaternion
	ship.speed = 60; ship.vel = Vector3.ZERO
	mode = Mode.FLY
	shift_origin(ship.position)
	near = null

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

# いま、そのそばにいる星の名。いちばん大きく見える星で、どの星からも離れていれば空
func landmark() -> String:
	var far := func(p: Planet) -> float: return cam.position.distance_to(p.position) / p.R
	var p: Planet = planets.reduce(func(a, b): return a if far.call(a) < far.call(b) else b); return p.body.name if far.call(p) < 5 else ""

# to は、太陽系の中の行き先。空なら、星系だけを選んでいる
func jump_error(id: int, to := "") -> String:
	if mode != Mode.FLY: return "宇宙船に乗っている時だけワープできる"
	return progress.jump_error(id) if to == "" or id != progress.sys_id else "現在地" if to == landmark() else ""

func jump(id: int, to := "") -> void:
	if jump_error(id, to) != "": return
	var inside := id == progress.sys_id
	mode = Mode.WARP
	var t := create_tween()
	t.tween_method(hud.set_warp.bind(0.0), 0.0, 1.0, .9)
	t.tween_interval(1.0)
	t.tween_method(func(w): hud.set_warp(1.0, w), 0.0, 1.0, .35)
	t.tween_callback(func():
		if inside: fauna.clear(); monsters.clear(); _appear(planets.filter(func(p): return p.body.name == to)[0])   # 同じ星系の中なら、作り直さずに船だけを移す
		else:
			load_system(id, Galaxy.bodies(id).filter(func(b): return b.name == to)[0].index if to else Progress.EARTH); ahead = Ahead.new(planets, star, null, ship.global_position)
		ahead.hop()
		mode = Mode.WARP)
	t.tween_interval(.15)
	t.tween_callback(func():
		mode = Mode.FLY
		hud.say((to if to else progress.here().name) + (" ── 銀河の中心" if id == 0 else " に到着"), 5)
		if id == 0: hud.say("恐れるな。光の輪の中心へ飛び込め", 10))
	t.tween_method(func(w): hud.set_warp(w, w), 1.0, 0.0, .8)

# --- 毎フレーム ---
func _process(dt: float) -> void:
	dt = minf(dt, .05)
	mouse += Controls.stick(dt)
	if OS.has_feature("web"):   # ESC はブラウザが受け取ってマウスを放すだけなので、それを一時停止とみなす
		var now := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
		if held and not now and not hud.map_open: held = false; hud.menu.open(); return
		held = now
	if progress.notice != "": hud.say(progress.notice, 10); progress.notice = ""
	if not hud.map_open:
		_stir(dt)   # 誰かが動く前に、えぐれていく地面を進める
		match mode:
			Mode.FLY: _fly(dt)
			Mode.WALK: _walk(dt)
		magic.tick(dt); progress.tick(dt); resume.tick()
		hush = maxf(0, hush - dt); var stir := 1 - smoothstep(0, .4, hush); clock += dt * stir; heavens.air.speed_scale = stir
		_wildlife(dt)
		shake = maxf(0, shake - shake * 2.5 * dt - .05 * dt)
		var k := Time.get_ticks_msec() * .001   # 描画の速さが違っても同じ揺れになる
		cam.h_offset = (sin(k * 71) + sin(k * 113)) * .09 * shake * Settings.shake; cam.v_offset = (sin(k * 83) + sin(k * 97)) * .09 * shake * Settings.shake
	RenderingServer.global_shader_parameter_set("game_time", fmod(clock, 3600))
	mouse = Vector2.ZERO
	var me := walker.pos if on_foot() else ship.position
	if me.length() > 800: shift_origin(me)
	heavens.crypt = near.dusk_at(cam.position - near.position) * .4 if near and near.landable else 0.0   # 神殿のまわりは薄暗い
	heavens.shelter = near.gloom_at(cam.position - near.position) if near and near.landable else 0.0
	var dark := heavens.update(cam.position, near, alt, star.position if star else planets[0].position, progress.here().col, planets)
	if star: _dim_star(heavens.snow)
	lamp.visible = on_foot() and dark
	_pale_holes()
	for p in planets: p.update_lod(cam.position - p.position, clock)
	if ahead == null: ahead = Ahead.new(planets, star, ship, cam.global_position); ahead.open(cam)
	if mode != Mode.WARP: ahead.tick(cam, planets, dt)   # 飛んでいる間は、離れる星系の分を作らない
	if mode == Mode.WARP or not near or not near.landable or cam.position.distance_to(near.position) > near.R * 2: Ahead.busy = true   # 氷の支度 (magic/crash.gd) は、地面のそばで
	ship.pit.tick(dt)
	hud.tick(dt); prewarm.tick(cam, hud._waiting(), not Ahead.busy and (hud._waiting() or on_foot()) and not Crash.rush and monsters.busy <= 0 and get_tree().get_nodes_in_group("spell").is_empty(), dt)

func _wildlife(dt: float) -> void:
	if not mode in [Mode.FLY, Mode.WALK, Mode.TWEEN]: return
	var me := walker.pos if on_foot() else ship.position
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
	_find_near(ship.position)
	var to_star := ship.position.distance_to(star.position) if star else INF
	ship.steer(mouse, minf(alt, to_star - 5000), near, alt, dt)
	var up := (ship.position - near.position).normalized()
	if near.body.type == "hole":
		var hd := ship.position.distance_to(near.position)
		ship.vel -= up * minf(900, 6e10 / (hd * hd)) * dt
		if hd < near.R * 1.15: ship.position = near.position + up * near.R * 1.15; ship.vel = ship.vel.slide(up)   # 事象の地平の手前で押し返される。中へは入れない
	var was := ship.position
	ship.position += ship.vel * dt
	_wormhole(dt, was)
	if near.landable:
		_bump(was)
	elif near.body.type == "gas" and alt < 0:
		ship.position = near.position + up * near.R
	ship.burn()
	ship.aim_camera(cam, near, alt, false, dt)

# えぐれていく地面を一コマ分進め、立っている人と、停めた船を一緒に運ぶ。落ちるのに任せると、コマの遅い機械で宙に浮く
func _stir(dt: float) -> void:
	for p in planets:
		if not p.body.map: Marvels.turn(p, dt, [] if p != near else [[ship.position - p.position, 0.0, 4.0]] + ([[walker.pos - p.position, Footing.HEAD, 0.0]] if on_foot() else []))
		var up := (walker.pos - p.position).normalized(); var was := p.wade(up) if p == near and on_foot() and not p.still() else 0.0
		if not p.stir(dt) or p != near or not on_foot(): continue
		var by := up * (p.wade(up) - was)
		if walker.grounded: walker.pos += by
		settle_ship()

# 建物・地表にぶつかったら、押し戻して速さを落とす
func _bump(was: Vector3) -> void:
	var lp := ship.position - near.position
	var safe := near.push_out(near.crags(lp).glide(was - near.position, lp, 4), 5)
	if safe != lp:
		ship.position = near.position + safe; ship.speed *= .5
	var up := (ship.position - near.position).normalized()
	var floor_r := near.R + near.deck(up, ship.position.distance_to(near.position)) + 2.5
	if ship.position.distance_to(near.position) < floor_r:
		ship.position = near.position + up * floor_r
		ship.vel = ship.vel.slide(up); ship.speed *= .6

func _land() -> void:
	var up := (ship.position - near.position).normalized()
	var lp := ship.position - near.position; var crags := near.crags(lp, 200)
	if near.rocks and near.rocks.close(lp):   # 自然遺産の上では、いちばん近い平らな所へ
		up = crags.flat(near, lp)
		if up == Vector3.ZERO: hud.say("足もとが急で、降りられる平らな所がない", 3); return
	elif crags.beside(lp, 5): up = crags.aside(near, lp)   # 野の岩の上には降りず、すぐ脇へ
	mode = Mode.TWEEN
	var fwd := (-ship.basis.z).slide(up)
	if fwd.length() < .05: fwd = ship.basis.y.slide(up)
	var p := near
	var from := ship.position - p.position
	var goal := up * (p.R + p.deck(up, from.length()) + 1.5)
	var q0 := ship.quaternion
	var q1 := Basis.looking_at(fwd.normalized(), up).get_rotation_quaternion()
	ship.idle()
	var t := create_tween()
	t.tween_method(func(k):
		ship.position = p.position + from.lerp(goal, k)
		ship.quaternion = q0.slerp(q1, minf(k * 1.5, 1))
		ship.aim_camera(cam, near, alt, true, get_process_delta_time()), 0.0, 1.0, 1.8).set_trans(Tween.TRANS_SINE)
	t.tween_callback(func():
		mode = Mode.WALK; settle_ship()   # 降りるあいだに地面が変わっていても、船は地面に立つ
		ship.show_outside()
		var outs := [ship.basis.x, -ship.basis.x, -ship.basis.z, ship.basis.z].map(func(s): return p.push_out(goal + s * 7, 1).normalized())
		var fall := func(d: Vector3) -> float: return absf(p.R + p.deck(d, goal.length()) + 1.5 - goal.length())
		var out: Vector3 = outs[0] if not p.crags(goal).close(goal) and not p.crags(goal).beside(goal, 9) else outs.reduce(func(a, b): return b if fall.call(b) < fall.call(a) - .5 else a)   # 岩の上では、船と段差のない側へ降りる
		walker.place(p.position + out * (p.R + p.deck(out, goal.length())), -ship.basis.z)
		cam.fov = 75
		hud.say("%s ── %s" % [p.body.name, p.body.label()], 5)
		progress.save())

# 足元の地形が変わったとき、停めてある船を地面に合わせる
func settle_ship() -> void:
	var up := (ship.position - near.position).normalized()
	ship.position = near.position + up * (near.R + near.deck(up, ship.position.distance_to(near.position)) + 1.5)

func _board() -> void:
	mode = Mode.TWEEN
	ship.cam_rot = ship.quaternion
	var p := near
	var from := ship.position - p.position
	var t := create_tween()
	t.tween_method(func(k):
		ship.position = p.position + from + from.normalized() * k
		ship.aim_camera(cam, near, alt, true, get_process_delta_time()), 0.0, 22.0, 1.3).set_trans(Tween.TRANS_SINE)
	t.tween_callback(func(): mode = Mode.FLY; ship.speed = 15)

# どこにいても船に乗れる: 船が足もとへ来て、そのまま飛び立つ
func call_ship() -> void:
	if mode != Mode.WALK: return
	var up := (walker.pos - near.position).normalized(); var face := walker.facing.slide(up)
	ship.stop(); ship.position = near.position + up * (near.R + near.deck(up, walker.pos.distance_to(near.position)) + 1.5)
	ship.basis = Basis.looking_at(face.normalized() if face.length() > .05 else up.cross(Vector3(.3, .8, .5)).normalized(), up)
	hud.flash = maxf(hud.flash, .3); _board()

# --- 徒歩 ---
func _walk(dt: float) -> void:
	alt = 0
	walker.step(near, mouse, Controls.move(), Controls.on("boost"), Controls.on("jump"), dt)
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
	ahead.hop(); fauna.clear(); monsters.clear(); hud.flash = 1.0; hud.say("扉を抜けた ── %s" % (gate[0].title if gate[0] else "遠い地"), 4)

# 宇宙のワームホール: 天体ごとに二つ。くぐると隣の天体のそばへ出る
func _make_wormholes() -> void:
	wormholes.clear()
	var ps := planets.filter(func(p): return p.body.type != "hole")
	for i in ps.size() if ps.size() > 1 else 0:
		for way in [1, -1] if ps.size() > 2 else [1]:
			var p: Planet = ps[i]; var q: Planet = ps[posmod(i + way, ps.size())]
			var d := (q.position - p.position).normalized(); var n := Node3D.new()
			n.position = (d + d.cross(Vector3.UP).normalized() * .5 * way + Vector3.UP * .35 * way).normalized() * (p.R * 2.6 + 700)
			var ring := TorusMesh.new(); ring.inner_radius = 150; ring.outer_radius = 172; ring.rings = 48
			var o := Magic._glow(ring, Arcana.VOID, 1); o.basis = Fx.toward(n.position.normalized()); n.add_child(o)
			Fx.orb(n, Vector3.ZERO, Arcana.MOON, 1.0).scale = Vector3.ONE * 150; Fx.halo(n, Vector3.ZERO, Arcana.VOID, 260)
			p.add_child(n); wormholes.append({"node": n, "from": p, "to": q})

# 昼の空では、ワームホールは淡く透ける。近づくか、画面の真ん中にとらえると、はっきり見える。夜と宇宙ではいつもはっきり
func _pale_holes() -> void:
	for w in wormholes:
		if not is_instance_valid(w.node): continue
		var to: Vector3 = w.node.global_position - cam.global_position
		var k := lerpf(1, maxf(smoothstep(.988, .998, (-cam.global_basis.z).dot(to.normalized())), smoothstep(6000, 2500, to.length())), heavens.bright)
		if absf(k - w.get("k", 1.0)) < .004: continue
		w.k = k; var c: Array = w.node.get_children(); c[0].material_override.albedo_color.a = lerpf(.12, 1, k)
		for i in [1, 2]: Fx.put(c[i], "fade", lerpf(.16, 1, k))

func _wormhole(dt: float, was: Vector3) -> void:
	_hole_wait -= dt
	wormholes = wormholes.filter(func(w): return is_instance_valid(w.node) and is_instance_valid(w.to))
	for w in wormholes:
		var at: Vector3 = w.node.global_position
		if _hole_wait > 0 or Geometry3D.get_closest_point_to_segment(at, was, ship.position).distance_to(at) > 150: continue   # 速くても通りぬけない
		var back: Array = wormholes.filter(func(o): return o.from == w.to and o.to == w.from)   # 向こう側の、こちらへ戻る口から出る
		var out: Vector3 = back[0].node.global_position if not back.is_empty() else w.to.position + Vector3.UP * (w.to.R * 2.6 + 700)
		ship.position = out - ship.basis.z * 320; _hole_wait = 4.0; ahead.hop()
		hud.flash = 1.0; shake = maxf(shake, 1.0); hud.say("ワームホールを抜けた ── %sのそば" % w.to.body.name, 5)
		return

func _flying_action() -> Action:
	if not near or not near.landable or alt >= 80: return null
	if not near.body.gem and near.ground((ship.position - near.position).normalized()) <= near.sea + 1: return Action.new("水面には着陸できない")
	return Action.new("[F] 着陸する", _land)

func _walking_action() -> Action:
	var me := walker.pos - near.position
	var gate := near.gate_near(me)
	if not gate.is_empty(): return Action.new("[F] 扉をくぐる ── %sへ" % (gate[0].title if gate[0] else "遠い地"), _pass_gate.bind(gate))
	var who := near.person_near(me)
	if who: return Action.new("[F] 話しかける", _talk.bind(who, Themes.INFO[near.body.theme].lines))
	if walker.pos.distance_to(ship.position) < 12: return Action.new("[F] 宇宙船に乗る", _board)
	var c := fauna.in_reach(me)
	return Action.new("[F] なでる", _befriend.bind(c)) if c else null

func _talk(who: Person, lines: Array) -> void:
	hud.msgs.clear()
	hud.say("「%s」" % who.speak(lines), 6, true)

func _befriend(c: Creature) -> void:
	c.follow = 60.0
	hud.say("%sは うれしそう" % c.species.name, 4)
	hud.say("%s\n%s" % [c.species.name, c.species.note], 6, true)   # なついた生き物の、ひとこと紹介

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
	if ev.is_action_pressed("pause") and not hud.map_open: hud.menu.open()
	elif ev.is_action_pressed("map"):
		if mode in [Mode.FLY, Mode.WALK]: set_map(not hud.map_open)
	elif hud.map_open:
		if ev.is_action_pressed("ui_cancel") or ev.is_action_pressed("pause"): set_map(false)
	elif ev is InputEventMouseButton and ev.pressed and ev.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]: magic.step(-1 if ev.button_index == MOUSE_BUTTON_WHEEL_UP else 1)   # ホイールで技を前後へ
	elif ev is InputEventMouseButton and ev.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and not Controls.touch and ev.device != InputEvent.DEVICE_ID_EMULATION: Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif ev.is_action_pressed("interact"): interact()
	elif ev.is_action_pressed("cast"): magic.cast()
	elif ev.is_action_pressed("dodge") and mode == Mode.WALK and walker.dash(Controls.move(), (walker.pos - near.position).normalized()):
		Fx.motes(near, walker.pos - near.position, Color(.8, .9, 1), 30, 3, .5)
	elif ev.is_action_pressed("view"):
		if mode == Mode.FLY: ship.cockpit = not ship.cockpit
		else: call_ship()
	elif ev.is_action_pressed("help"): hud.toggle_help()
	elif ev.is_action_pressed("spell_next"): magic.choose(magic.current.school)
	elif ev.is_action_pressed("spell_prev"): magic.choose(magic.current.school, -1)
	elif ev.is_action_pressed("school_next"): magic.choose((magic.current.school + 1) % Magic.SCHOOLS.size())
	elif ev.is_action_pressed("school_prev"): magic.choose(posmod(magic.current.school - 1, Magic.SCHOOLS.size()))
	else:
		for i in Magic.SCHOOLS.size(): if ev.is_action_pressed("school_%d" % (i + 1)): magic.choose(i)


func set_map(on: bool) -> void:
	hud.set_map(on)
	if on: Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else: Controls.grab()

func _exit_tree() -> void: resume.close()
func _notification(w: int) -> void:
	if w == NOTIFICATION_WM_CLOSE_REQUEST: progress.save()
	elif w == NOTIFICATION_APPLICATION_FOCUS_OUT and is_node_ready() and not hud.map_open and not hud.menu.visible: hud.menu.open()   # よそ見の間に墜落しない
