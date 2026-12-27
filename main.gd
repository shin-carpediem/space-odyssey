class_name Game extends Node3D
# 司令塔。場面(Mode)の切り替えと、船・歩行者・生き物・部屋の橋渡しをする。
enum Mode { FLY, TWEEN, WALK, WARP, ENDED, ROOM, RIDE }

# 目の前でできること。run がなければ案内だけ
class Action:
	var text: String
	var run: Callable
	func _init(t: String, r := Callable()) -> void: text = t; run = r

var progress := Progress.new()
var mode := Mode.FLY
var world := Node3D.new()    # 浮動原点: 直下の子をまとめてずらす
var planets: Array[Planet] = []
var wormholes := []          # {node, from, to}
var _hole_wait := 0.0
var star: Node3D
var cam := Camera3D.new()
var lamp := SpotLight3D.new()
var heavens := Heavens.new()
var hud: Hud
var ship := Ship.new()
var walker := Walker.new()
var fauna := Fauna.new()
var monsters := Monsters.new(self)
var combat := Combat.new(self)
var magic := Magic.new(self)
var clock := 0.0             # 世界の時計。時間停止の魔法で止まる
var shake := 0.0             # 画面の揺れ
var mount: Creature          # 乗っている生き物
var room: Room               # 入っている部屋
var near: Planet             # いちばん近い天体
var alt := 1e9               # その地表からの高さ
var hull := 100.0            # 船体・スーツの耐久。船でも徒歩でも共通
var since_hit := 99.0
var overheat := false
var home: Planet             # 全損したとき戻る場所
var home_at: Transform3D     # home から見た船の姿勢
var mouse := Vector2.ZERO    # このフレームの視点の動き。マウスと右スティックの合計
var held := false            # ブラウザ: マウスを捕まえていたか


func _ready() -> void:
	Controls.setup(); Settings.restore()
	get_tree().paused = false
	progress.restore()
	hull = progress.max_hull()
	if not Heavens.WEB: get_viewport().scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR
	get_viewport().size_changed.connect(_fit_scale)
	_fit_scale()
	hud = Hud.new()
	hud.g = self
	ship.pit.g = self
	for n in [world, heavens, hud]: add_child(n)
	var pads := Touch.new(); pads.g = self; pads.font = hud.font; hud.add_child(pads); hud.move_child(pads, hud.menu.get_index())   # 設定画面より奥に置く
	world.add_child(ship)
	world.add_child(cam)
	cam.near = .15; cam.far = 600000; cam.fov = 70
	if not Heavens.WEB: cam.attributes = CameraAttributesPractical.new(); cam.attributes.dof_blur_far_distance = 700; cam.attributes.dof_blur_far_transition = 1500; cam.attributes.dof_blur_amount = .05   # 地上では、遠景がわずかにかすむ
	cam.make_current()
	lamp.spot_range = 70; lamp.spot_angle = 38; lamp.light_energy = 4
	cam.add_child(lamp)
	load_system(progress.sys_id)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if progress.visited.size() > 1: hud.say(progress.here().name + " に帰還", 6)
	if not progress.core_open():
		hud.say("橙色の光を放つ【古代遺構】を %d か所見つけ、銀河の中心を目指せ" % Galaxy.RELICS, 9)

# --- 星系 ---
func load_system(id: int) -> void:
	progress.arrive(id)
	var s := progress.here()
	fauna.clear(); monsters.clear()
	combat.enter_system()
	magic.forget()
	for p in planets:
		world.remove_child(p)
		p.free()
	planets.clear()
	if star:
		star.free()
		star = null
	if id != 0: _make_star(s.col)
	for b in Galaxy.bodies(id, s.name):
		var p := Planet.new()
		world.add_child(p)
		p.setup(b, id, progress.collected, progress.scars)
		planets.append(p)
	_make_wormholes()
	# 目的の天体を正面に見る位置に出現
	var landables := planets.filter(func(p): return p.landable)
	var tgt: Planet = planets[2] if id == Galaxy.START else (planets[0] if landables.is_empty() else landables[0])
	var to_sun := -tgt.position.normalized() if tgt.position.length() > 1 else Vector3(.3, .25, 1).normalized()
	var side := to_sun.cross(Vector3.UP).normalized()
	var dist := tgt.R * (3.0 if id != 0 else 9.0)
	ship.position = tgt.position + (to_sun * .75 + side * .75 + Vector3.UP * .25).normalized() * dist
	ship.look_at_from_position(ship.position, tgt.position + side * tgt.R * .5)
	ship.cam_rot = ship.quaternion
	ship.speed = 60; ship.vel = Vector3.ZERO
	mode = Mode.FLY
	heavens.enter_system(progress.systems, s)
	_set_home(planets[0])
	shift_origin(ship.position)
	near = null
	progress.save()

# 砕けたり、よみがえったりした惑星を作り直す
func replace_planet(p: Planet) -> Planet:
	var q := Planet.new()
	world.add_child(q)
	q.setup(p.body, p.sys_id, progress.collected, progress.scars)
	q.position = p.position
	planets[planets.find(p)] = q
	if fauna.planet == p: fauna.clear(); monsters.clear()
	if home == p: home = q
	if near == p: near = q
	magic.forget()
	world.remove_child(p)
	p.queue_free()
	return q

func _make_star(col: Color) -> void:
	star = Node3D.new()
	world.add_child(star)
	var m := MeshInstance3D.new()
	m.mesh = Shape.ball(5000, 10000, 96)
	m.material_override = Shape.shader("star", {"col": Shape.v3(col)})
	var gl := MeshInstance3D.new()
	gl.mesh = QuadMesh.new()
	gl.scale = Vector3.ONE * 60000
	gl.material_override = Shape.shader("glow", {"col": Shape.v3(col) * 1.5, "inner": .16})
	for n in [m, gl]:
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF  # 恒星は光源なので影を落とさない
		star.add_child(n)

func _set_home(p: Planet) -> void:
	home = p; home_at = Transform3D(ship.basis, ship.position - p.position)

func shift_origin(by: Vector3) -> void:
	for c in world.get_children():
		c.position -= by
	walker.pos -= by

func jump_error(id: int) -> String:
	return progress.jump_error(id) if mode == Mode.FLY else "宇宙船に乗っている時だけワープできる"

func jump(id: int) -> void:
	if jump_error(id) != "": return
	progress.crystals -= progress.jump_cost(id)
	mode = Mode.WARP
	var t := create_tween()
	t.tween_method(hud.set_warp.bind(0.0), 0.0, 1.0, .9)
	t.tween_interval(1.0)
	t.tween_method(func(w): hud.set_warp(1.0, w), 0.0, 1.0, .35)
	t.tween_callback(func():
		load_system(id)
		mode = Mode.WARP)
	t.tween_interval(.15)
	t.tween_callback(func():
		mode = Mode.FLY
		hud.say(progress.here().name + (" ── 銀河の中心" if id == 0 else " に到着"), 5)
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
		match mode:
			Mode.FLY: _fly(dt)
			Mode.WALK: _walk(dt)
			Mode.ROOM: _room(dt)
			Mode.RIDE: _ride(dt)
		if mode == Mode.FLY: combat.tick(dt, magic.frozen > 0)
		magic.tick(dt)
		if magic.frozen <= 0: clock += dt
		since_hit += dt
		if since_hit > 6 and not overheat: hull = minf(progress.max_hull(), hull + 6 * dt)
		if magic.frozen <= 0: _wildlife(dt)
		shake = maxf(0, shake - shake * 2.5 * dt - .05 * dt)
		var k := Time.get_ticks_msec() * .001   # 描画の速さが違っても同じ揺れになる
		cam.h_offset = (sin(k * 71) + sin(k * 113)) * .09 * shake * Settings.shake; cam.v_offset = (sin(k * 83) + sin(k * 97)) * .09 * shake * Settings.shake
	RenderingServer.global_shader_parameter_set("game_time", fmod(clock, 3600))
	mouse = Vector2.ZERO
	var me := walker.pos if on_foot() or room else ship.position
	if me.length() > 800: shift_origin(me)
	var dark := heavens.update(cam.position, near, alt, star.position if star else planets[0].position, progress.here().col, planets, room != null and not room.view)
	if cam.attributes: cam.attributes.dof_blur_far_enabled = near != null and near.landable and alt < 300
	lamp.visible = on_foot() and dark
	for p in planets: p.update_lod(cam.position - p.position, clock)
	ship.pit.tick(dt)
	hud.tick(dt)

func _wildlife(dt: float) -> void:
	if room or not mode in [Mode.FLY, Mode.WALK, Mode.TWEEN, Mode.RIDE]: return
	var me := walker.pos if on_foot() else ship.position
	if near and near.landable and (alt < 260 or mode == Mode.RIDE): fauna.tick(near, me - near.position, dt, not on_foot() or Controls.on("boost")); monsters.tick(near, me - near.position, dt)
	elif fauna.planet and alt > 400: fauna.clear(); monsters.clear()

# 高解像度の画面では3Dだけ縦1200px相当で描いて拡大する(文字は等倍のまま)
func _fit_scale() -> void:
	Settings.apply()
	if Controls.touch:   # スマホでは影を近くだけ・1枚で描いて軽くする
		heavens.sun.directional_shadow_max_distance = 120; heavens.sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	# 画素の細かいスマホは、3Dだけ粗く描いて軽くする
	get_viewport().scaling_3d_scale = clampf((720.0 if Controls.touch else 1200.0) / DisplayServer.window_get_size().y, .4 if Controls.touch else .5, 1.0) if DisplayServer.get_name() != "headless" else 1.0

func on_foot() -> bool: return mode in [Mode.WALK, Mode.RIDE]
var _tramp := 0.0
func speed() -> float: return absf(mount.spd) if mount else ship.speed

# --- 飛行 ---
func _find_near(pos: Vector3) -> void:
	near = null; alt = 1e9
	for p in planets:
		var a := pos.distance_to(p.position) - p.R
		if p.shattered: a = maxf(a, 2000)   # かけらの間は飛び抜けられる
		if a < alt: near = p; alt = a
	if near.landable and alt < near.R:
		alt -= near.ground((pos - near.position).normalized())

func _fly(dt: float) -> void:
	_find_near(ship.position)
	var to_star := ship.position.distance_to(star.position) if star else INF
	ship.steer(mouse, minf(alt, to_star - 5000), near, alt, dt)
	var up := (ship.position - near.position).normalized()
	if near.body.type == "hole":
		var hd := ship.position.distance_to(near.position)
		ship.vel -= up * minf(900, 6e10 / (hd * hd)) * dt
		if hd < near.R * 1.15: _ending(); return
	var was := ship.position
	ship.position += ship.vel * dt
	_wormhole(dt, was)
	if near.landable:
		if _bump(): return
	elif near.body.type == "gas" and alt < 0:
		ship.position = near.position + up * near.R
		if damage(25 * dt, "ガスの超高圧に押し潰された"): return
	overheat = to_star < 8500
	if overheat and damage(22 * dt, "恒星の熱で焼失した"): return
	ship.burn()
	ship.aim_camera(cam, near, alt, false, dt)

# 建物・地表との衝突。全損したら true
func _bump() -> bool:
	var lp := ship.position - near.position
	var safe := near.push_out(lp, 5)
	if safe != lp:
		if ship.speed > 60 and damage(minf(ship.speed * .1, 30), "建物に衝突"): return true
		ship.position = near.position + safe; ship.speed *= .5
	var up := (ship.position - near.position).normalized()
	var floor_r := near.R + near.ground(up) + 2.5
	if ship.position.distance_to(near.position) < floor_r:
		ship.position = near.position + up * floor_r
		var impact := -ship.vel.dot(up)
		if impact > 70 and damage(minf(impact * .25, 45), "地表に激突"): return true
		ship.vel = ship.vel.slide(up); ship.speed *= .6
	return false

func _land() -> void:
	mode = Mode.TWEEN
	var up := (ship.position - near.position).normalized()
	var fwd := (-ship.basis.z).slide(up)
	if fwd.length() < .05: fwd = ship.basis.y.slide(up)
	var p := near
	var goal := up * (p.R + p.height(up) + 1.5)
	var from := ship.position - p.position
	var q0 := ship.quaternion
	var q1 := Basis.looking_at(fwd.normalized(), up).get_rotation_quaternion()
	ship.idle()
	var t := create_tween()
	t.tween_method(func(k):
		ship.position = p.position + from.lerp(goal, k)
		ship.quaternion = q0.slerp(q1, minf(k * 1.5, 1))
		ship.aim_camera(cam, near, alt, true, get_process_delta_time()), 0.0, 1.0, 1.8).set_trans(Tween.TRANS_SINE)
	t.tween_callback(func():
		mode = Mode.WALK
		ship.show_outside()
		var out := p.push_out(goal + ship.basis.x * 7, 1).normalized()
		walker.place(p.position + out * (p.R + p.ground(out)), -ship.basis.z)
		walker.jet = 1; walker.floating = 0
		cam.fov = 75
		_set_home(p)
		hud.say("%s ── %s" % [p.body.name, p.body.label()], 5)
		if progress.discover_world(p.body.theme):
			reward("世界図鑑に登録: %s  (%d / %d)" % [p.body.label(), progress.worlds.size(), Themes.INFO.size()], "world", 8)
		progress.save())

# 足元の地形が変わったとき、停めてある船を地面に合わせる
func settle_ship() -> void:
	var up := (ship.position - near.position).normalized()
	ship.position = near.position + up * (near.R + near.ground(up) + 1.5)
	_set_home(near)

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

# どこにいても船に乗れる: 船が足もとへ来て、そのまま飛び立つ。建物の中や生き物の背からでもよい
func call_ship() -> void:
	if mode == Mode.ROOM: room.free(); room = null; mode = Mode.WALK
	if mode == Mode.RIDE: dismount()
	if mode != Mode.WALK: return
	var up := (walker.pos - near.position).normalized(); var face := walker.facing.slide(up)
	ship.stop(); ship.position = near.position + up * (near.R + near.ground(up) + 1.5)
	ship.basis = Basis.looking_at(face.normalized() if face.length() > .05 else up.cross(Vector3(.3, .8, .5)).normalized(), up)
	_set_home(near); hud.flash = maxf(hud.flash, .3); _board()

# --- 徒歩 ---
func _walk(dt: float) -> void:
	alt = 0
	var fall := walker.step(near, mouse, Controls.move(), Controls.on("boost"), Controls.on("jump"), progress.jet_seconds(), dt)
	if fall > 22 and damage((fall - 22) * 3, "墜落した"): return
	if near.body.type == "lava" and walker.in_sea(near) and damage(30 * dt, "溶岩に呑まれた"): return
	cam.transform = walker.eye(near)
	cam.fov = lerpf(cam.fov, 75 + 16 * clampf((walker.vel.length() - 12) / 40, 0, 1), 1 - exp(-8 * dt))   # 駆け抜けるとき、視界が広がって速さが出る

# --- 騎乗 ---
func _mount(c: Creature) -> void:
	mount = c
	c.mount()
	walker.facing = c.fwd; walker.pitch = -.12
	mode = Mode.RIDE
	hud.say("%sの背に乗った" % c.species.name, 3)

func dismount() -> void:
	var c := mount
	c.dismount(); c.follow = 60.0
	mount = null
	var up := c.pos.normalized()
	var out := near.push_out(c.pos + c.fwd.cross(up) * (1 + c.sc), .6).normalized()
	walker.place(near.position + out * (near.R + near.ground(out)), walker.facing)
	mode = Mode.WALK; cam.fov = 75

func _ride(dt: float) -> void:
	var up := mount.pos.normalized()
	walker.facing = walker.facing.slide(up).normalized().rotated(up, -mouse.x * .0025 + -Controls.move().x * 1.7 * dt)
	walker.pitch = clampf(walker.pitch - mouse.y * .0025, -1.2, 1.1)
	mount.ride(near, walker.facing, walker.pitch, Controls.move().y, Controls.on("boost"), Controls.on("jump"), dt)
	walker.pos = near.position + mount.pos
	_tramp -= dt   # 駆ける生き物は、行く手の敵をはね飛ばす。大きいほど強い
	if speed() > 9 and _tramp <= 0 and monsters.hit_near(mount.pos, 3 + mount.sc * 2, 25 * mount.sc * progress.blade()) > 0: _tramp = .6; shake = maxf(shake, .6)
	up = mount.pos.normalized()
	alt = mount.pos.length() - near.R - near.ground(up)
	cam.basis = Basis.looking_at(walker.facing.slide(up).normalized(), up) * Basis(Vector3.RIGHT, walker.pitch)
	var head := walker.pos + up * (mount.species.seat() * mount.sc + 1.1)
	cam.position = near.lift_above(head + cam.basis.z * (3.6 + mount.sc * 1.8) + up * (.4 + (mount.sc - 1) * .6), .6)
	cam.fov = lerpf(cam.fov, 70 + 14 * clampf(speed() / 40, 0, 1), 1 - exp(-3 * dt))

# --- 屋内 ---
func _room(dt: float) -> void:
	room.yaw -= mouse.x * .0025
	walker.look(mouse)
	room.walk(Vector3(Controls.move().x, 0, -Controls.move().y), 6.5 if Controls.on("boost") else 3.8, Controls.on("jump"), dt)
	cam.transform = room.eye(walker.pitch)
	cam.fov = 75

# 画面を暗くして場面を切り替える
func _through_door(change: Callable) -> void:
	mode = Mode.TWEEN
	var t := create_tween()
	t.tween_property(hud, "fade", 1.0, .25)
	t.tween_callback(func():
		if room: room.free()
		room = null
		change.call())
	t.tween_property(hud, "fade", 0.0, .3)

func _enter_room(b: City.Building, view := false, from_lift := false) -> void:
	_through_door(func():
		var loot: bool = hash(b.id) % 100 < 40 and not progress.collected.has(b.id)
		room = Interiors.build(near.body.theme, b.big(), b.tall(), view, hash(b.id), loot)
		room.building = b
		# 展望室は建物の真上、それ以外は街の上空に隠して置く(閉じた部屋なので外は見えない)
		room.transform = b.city.at(b.x, b.z, b.top + 1.5 if view else 700.0).translated(near.position)
		world.add_child(room)
		room.enter(from_lift)
		walker.halt()
		mode = Mode.ROOM
		_room(0))

func _leave_room() -> void:
	var b := room.building
	_through_door(func():
		walker.place(walker.pos, (walker.pos - near.position - b.city.at(b.x, b.z).origin).normalized())  # 建物を背にして出る
		mode = Mode.WALK)

# --- 目の前でできること ---
func action() -> Action:
	match mode:
		Mode.FLY: return _flying_action()
		Mode.WALK: return _walking_action()
		Mode.RIDE: return _riding_action()
		Mode.ROOM: return _room_action()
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
	fauna.clear(); monsters.clear(); hud.flash = 1.0; hud.say("扉を抜けた ── %s" % (gate[0].title if gate[0] else "遠い地"), 4)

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

func _wormhole(dt: float, was: Vector3) -> void:
	_hole_wait -= dt
	wormholes = wormholes.filter(func(w): return is_instance_valid(w.node) and is_instance_valid(w.to))   # 星が砕かれたら、その口も消える
	for w in wormholes:
		var at: Vector3 = w.node.global_position
		if _hole_wait > 0 or Geometry3D.get_closest_point_to_segment(at, was, ship.position).distance_to(at) > 150: continue   # 速くても通りぬけない
		var back: Array = wormholes.filter(func(o): return o.from == w.to and o.to == w.from)   # 向こう側の、こちらへ戻る口から出る
		var out: Vector3 = back[0].node.global_position if not back.is_empty() else w.to.position + Vector3.UP * (w.to.R * 2.6 + 700)
		ship.position = out - ship.basis.z * 320; _hole_wait = 4.0
		hud.flash = 1.0; shake = maxf(shake, 1.0); hud.say("ワームホールを抜けた ── %sのそば" % w.to.body.name, 5)
		return

func _flying_action() -> Action:
	if not near or not near.landable or alt >= 80: return null
	if near.height((ship.position - near.position).normalized()) <= near.sea + 1: return Action.new("水面・溶岩には着陸できない")
	return Action.new("[F] 着陸する", _land)

func _crystal_action() -> Action:
	var id := near.crystal_near(walker.pos - near.position)
	return Action.new("[F] クリスタルを採取", _pick.bind(id)) if id != "" else null

func _riding_action() -> Action:
	var a := _crystal_action()
	if a: return a
	return Action.new("[F] 降りる", dismount) if mount.landed or not mount.species.flies() else Action.new("地面に近づくと降りられる")

func _walking_action() -> Action:
	var a := _crystal_action()
	if a: return a
	var me := walker.pos - near.position
	var eye := cam.position - near.position
	var gate := near.gate_near(me)
	if not gate.is_empty(): return Action.new("[F] 扉をくぐる ── %sへ" % (gate[0].title if gate[0] else "遠い地"), _pass_gate.bind(gate))
	var who := near.person_near(me)
	if who: return Action.new("[F] 話しかける", _talk.bind(who, Themes.INFO[near.body.theme].lines))
	if near.ruin and not progress.has_relic(near.body) and me.distance_to(near.ruin.position) < 16: return Action.new("[F] 古代遺構を調べる", _read_ruin)
	if walker.pos.distance_to(ship.position) < 12: return Action.new("[F] 宇宙船に乗る", _board)
	var c := fauna.unknown_in_sight(eye, -cam.basis.z, progress.book)
	if c: return Action.new("[F] 生き物を観察する", _observe.bind(c))
	var b := near.building_near(me)
	if b: return Action.new("[F] 建物に入る", _enter_room.bind(b))
	c = fauna.in_reach(me)
	if c and c.follow > 0: return Action.new("[F] %sに乗る" % c.species.name, _mount.bind(c))
	if c: return Action.new("[F] なでる", _befriend.bind(c, "%sは うれしそう。もう一度[F]で背中に乗れる"))
	c = fauna.callable_in_sight(eye, -cam.basis.z, progress.book)
	if c: return Action.new("[F] %sを呼び寄せる" % c.species.name, _befriend.bind(c, "%sが こちらへ向かってくる"))
	return null

func _room_action() -> Action:
	if room.chest and room.pos.distance_to(room.chest.position) < Room.REACH: return Action.new("[F] 宝箱を開ける", _open_chest)
	var who := room.person_near()
	if who: return Action.new("[F] 話しかける", _talk.bind(who, room.lines))
	if room.has_lift and room.pos.distance_to(room.lift) < 2: return Action.new("[F] 1階へ降りる" if room.view else "[F] 展望室へ上がる", _enter_room.bind(room.building, not room.view, true))
	if room.pos.distance_to(room.door) < 2: return Action.new("[F] 外に出る", _leave_room)
	return null

func reward(what: String, kind: String, sec: float) -> void:
	hud.say((what + " ・ " if what != "" else "") + "クリスタル +%d" % Progress.REWARD[kind], sec)

func _pick(id: String) -> void:
	near.remove_crystal(id)
	progress.pick_crystal(id)
	reward("", "crystal", 2)

func _talk(who: Person, lines: Array) -> void:
	hud.msgs.clear()
	hud.say("「%s」" % who.speak(lines), 6, true)

func _read_ruin() -> void:
	progress.read_relic(near.body)
	var n := progress.relics.size()
	hud.say(Galaxy.LORE[mini(n, Galaxy.LORE.size()) - 1], 14, true)
	reward("古代の刻印 %d / %d" % [mini(n, Galaxy.RELICS), Galaxy.RELICS], "relic", 7)
	if n == Galaxy.RELICS: hud.say("星図[M]に【銀河中心核】への航路が開かれた", 12)

func _observe(c: Creature) -> void:
	progress.observe(c.species.id)
	hud.msgs.clear()
	hud.say("%s\n%s" % [c.species.name, c.species.note], 8, true)
	reward("生物図鑑 %d / %d" % [progress.book.size(), Species.total()], "species", 5)

func _befriend(c: Creature, msg: String) -> void:
	c.follow = 60.0
	hud.say(msg % c.species.name, 4)

func _open_chest() -> void:
	progress.open_chest(room.building.id)
	room.chest.queue_free(); room.chest = null
	reward("宝箱を開けた", "chest", 3)

# --- 損傷と結末 ---
# 全損して復帰地点に戻ったら true。呼び出し側はそのフレームの動きを打ち切ること
func damage(v: float, why: String) -> bool:
	if mode == Mode.WALK and walker.dodging > 0:   # 回避の最中は当たらない。ぎりぎりでかわすと「見切り」: 時がゆるみ、解放がたまる
		if magic._dive == 0 and Engine.time_scale == 1 and v >= 1:
			Engine.time_scale = .3; get_tree().create_timer(.45, true, false, true).timeout.connect(func(): Engine.time_scale = 1)
			magic.surge = minf(1, magic.surge + .2); hud.flash = maxf(hud.flash, .25); hud.say("見切り", 1.5); magic.counter = 2.0
		return false
	hull -= v; since_hit = 0; hud.hurt = minf(1, hud.hurt + v * .04)
	if hull > 0: return false
	combat.explode(walker.pos if on_foot() else ship.position)
	if mount: mount.dismount()
	mount = null
	combat.clear()
	hull = progress.max_hull(); overheat = false
	ship.stop()
	ship.transform = Transform3D(home_at.basis, home.position + home_at.origin)
	# 着陸地点なら少し浮かせて再開
	if home.landable and home_at.origin.length() < home.R * 1.3: ship.position += home_at.origin.normalized() * 25
	ship.cam_rot = ship.quaternion
	mode = Mode.FLY
	hud.say("%s ── 救難ビーコンにより復帰(クリスタル半減)" % why, 7)
	progress.lose_half()
	return true

func _ending() -> void:
	mode = Mode.ENDED
	var t := create_tween()
	t.tween_method(func(w): hud.set_warp(1.0, w), 0.0, 1.0, 3.0)
	t.tween_callback(func(): hud.ending = true)

func after_ending() -> void:
	hud.ending = false
	load_system(Galaxy.START)
	hud.set_warp(0, 0)
	hud.say("旅は続く。銀河にはまだ %d の未踏の星系がある" % (progress.systems.size() - progress.visited.size()), 8)

# --- 入力 --- 割り当ては controls.gd
func _input(ev: InputEvent) -> void:
	Controls.watch(ev)
	if ev is InputEventMouseMotion:
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED: mouse += Controls.turn(ev)
		return
	if ev.is_action_pressed("fullscreen"): toggle_fullscreen()
	elif ev.is_action_pressed("pause") and not hud.map_open: hud.menu.open()
	elif hud.ending:
		if ["interact", "jump", "confirm"].any(func(a): return ev.is_action_pressed(a)): after_ending()
	elif ev.is_action_pressed("map"):
		if mode in [Mode.FLY, Mode.WALK, Mode.ROOM, Mode.RIDE]: set_map(not hud.map_open)
	elif hud.map_open:
		if ev.is_action_pressed("ui_cancel") or ev.is_action_pressed("pause"): set_map(false)
	elif ev is InputEventMouseButton and ev.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and not Controls.touch and ev.device != InputEvent.DEVICE_ID_EMULATION: Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif ev.is_action_pressed("interact"): interact()
	elif ev.is_action_pressed("cast"): magic.cast()
	elif ev.is_action_pressed("release"): magic.release()
	elif ev.is_action_pressed("dodge") and mode == Mode.WALK and walker.dash(Controls.move(), (walker.pos - near.position).normalized()):
		Fx.motes(near, walker.pos - near.position, Color(.8, .9, 1), 30, 3, .5)
	elif ev.is_action_pressed("view"):
		if mode == Mode.FLY: ship.cockpit = not ship.cockpit
		else: call_ship()
	elif ev.is_action_pressed("help"): hud.help = not hud.help
	elif ev.is_action_pressed("spell_next"): magic.choose(magic.current.school)
	elif ev.is_action_pressed("spell_prev"): magic.choose(magic.current.school, -1)
	elif ev.is_action_pressed("school_next"): magic.choose((magic.current.school + 1) % Magic.SCHOOLS.size())
	elif ev.is_action_pressed("school_prev"): magic.choose(posmod(magic.current.school - 1, Magic.SCHOOLS.size()))
	else:
		for i in Magic.SCHOOLS.size(): if ev.is_action_pressed("school_%d" % (i + 1)): magic.choose(i)

static func toggle_fullscreen() -> void:
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN else DisplayServer.WINDOW_MODE_FULLSCREEN)

func set_map(on: bool) -> void:
	hud.set_map(on)
	if on: Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else: Controls.grab()

func buy(k: String) -> void:
	if not progress.buy(k): return
	if k == "hull": hull = progress.max_hull()

func _notification(w: int) -> void:
	if w == NOTIFICATION_WM_CLOSE_REQUEST: progress.save()
	elif w == NOTIFICATION_APPLICATION_FOCUS_OUT and is_node_ready() and not hud.map_open and not hud.menu.visible: hud.menu.open()   # よそ見の間に墜落しない
