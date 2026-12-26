extends Node3D
enum { FLY, TWEEN, WALK, WARP, ENDED, ROOM, RIDE }
const SAVE := "user://save.json"
const UPG := {
	"range": ["ワープ航続距離", "+30光年"], "hull": ["船体強度", "+40"],
	"laser": ["レーザー威力", "+60%"], "jet": ["ジェットパック", "噴射時間 +60%"]}

var systems := Galaxy.systems()
# --- セーブ対象 ---
var sys_id := Galaxy.START
var crystals := 20
var upg := {"range": 0, "hull": 0, "laser": 0, "jet": 0}
var relics: Array = []       # 発見した遺構の "sys:planet"
var visited := {}
var collected := {}
var book := {}               # 生物図鑑: 観察した種
var worlds := {}             # 世界図鑑: 降り立った文明
var save_enabled := true
# --- 実行時 ---
var mode := FLY
var world := Node3D.new()    # 浮動原点: 直下の子をまとめてずらす
var planets: Array[Planet] = []
var star: Node3D
var cam := Camera3D.new()
var ship := Node3D.new()
var ext := Node3D.new()      # 外から見た船体(操縦席視点では隠す)
var gear := Node3D.new()     # 着陸脚
var pit := Cockpit.new()
var cockpit := true          # V で外からの視点と切り替え
var flames: Array = []
var sun := DirectionalLight3D.new()
var lamp := SpotLight3D.new()
var env := Environment.new()
var sky_mat: ShaderMaterial
var stars_mat: ShaderMaterial
var stars_mi := MeshInstance3D.new()
var hud: Hud
var sfx := Sfx.new()
var music := Music.new()
var speed := 0.0
var vel := Vector3.ZERO
var hull := 100.0
var since_hit := 99.0
var mouse := Vector2.ZERO
var turn := Vector2.ZERO
var cam_rot := Quaternion.IDENTITY
var near: Planet
var alt := 1e9
var fire_cd := 0.0
var enemies: Array = []
var bolts: Array = []
var fauna := Fauna.new()
var pirate_t := 60.0
var overheat := false
# 徒歩
var walker := Vector3.ZERO   # world座標(原点シフト対象)
var facing := Vector3.FORWARD
var pitch := 0.0
var wvel := Vector3.ZERO     # 接平面方向
var vr := 0.0
var jet := 1.0
var grounded := true
var checkpoint := {}
# 騎乗
var mount := {}              # 乗っている生き物(Fauna.list の要素)
var rider: Node3D
# 屋内
var room := {}               # Interiors.build() の結果
var house := {}              # 入っている建物
var rpos := Vector3.ZERO     # 部屋ローカル座標
var ryaw := 0.0
var rvy := 0.0

func max_hull() -> float: return 100.0 + 40 * upg.hull
func jump_range() -> float: return 110.0 + 30 * upg.range
# 一度訪れた星系へは距離も燃料も問わず戻れる
func jump_cost(id: int) -> int: return 0 if visited.has(str(id)) else maxi(2, int(ceil(systems[sys_id].pos.distance_to(systems[id].pos) / 12.0)))
func upg_cost(k: String) -> int: return 15 + 20 * upg[k]

func _ready() -> void:
	load_game()
	get_viewport().scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR
	get_viewport().size_changed.connect(_fit_scale)
	_fit_scale()
	add_child(world)
	world.add_child(ship)
	world.add_child(cam)
	cam.near = .15; cam.far = 600000; cam.fov = 70
	cam.make_current()
	lamp.spot_range = 70; lamp.spot_angle = 38; lamp.light_energy = 4
	cam.add_child(lamp)
	ship.add_child(ext)
	build_ship(ext, Color(.82, .85, .9), Color(.95, .45, .12), Color(.35, .75, 1))
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 350
	add_child(sun)
	sky_mat = Planet.shader("sky")
	var sky := Sky.new()
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_32
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.glow_enabled = true
	env.glow_intensity = .5; env.glow_bloom = .04; env.glow_hdr_threshold = 1.1
	env.ssao_enabled = true
	env.ssao_radius = 1.6; env.ssao_intensity = 2.2
	env.fog_enabled = true
	env.fog_sky_affect = 0
	env.fog_density = 0
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	stars_mat = Planet.shader("stars")
	stars_mi.material_override = stars_mat
	stars_mi.custom_aabb = AABB(Vector3.ONE * -1e6, Vector3.ONE * 2e6)
	add_child(stars_mi)
	add_child(sfx)
	add_child(music)
	hud = Hud.new()
	hud.g = self
	add_child(hud)
	pit.g = self
	ship.add_child(pit)
	load_system()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	hud.say("地球軌道へようこそ、探査士。" if visited.size() <= 1 else systems[sys_id].name + " に帰還", 6)
	if relics.size() < Galaxy.RELICS:
		hud.say("橙色の光を放つ【古代遺構】を %d か所見つけ、銀河の中心を目指せ" % Galaxy.RELICS, 9)

# --- 星系 ---
func load_system() -> void:
	fauna.clear()
	for p in planets:
		world.remove_child(p)
		p.free()
	planets.clear()
	if star:
		star.free()
		star = null
	for e in enemies: e.n.free()
	for b in bolts: b.n.free()
	enemies.clear(); bolts.clear()
	visited[str(sys_id)] = true
	var s: Dictionary = systems[sys_id]
	var bodies := Galaxy.bodies(sys_id, s.name)
	if sys_id != 0:
		star = Node3D.new()
		world.add_child(star)
		var m := MeshInstance3D.new()
		m.mesh = Planet.ball(5000, 10000, 96)
		m.material_override = Planet.shader("star", {"col": Planet.v3(s.col)})
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF  # 恒星は光源なので影を落とさない
		star.add_child(m)
		var gl := MeshInstance3D.new()
		gl.mesh = QuadMesh.new()
		gl.scale = Vector3.ONE * 60000
		gl.material_override = Planet.shader("glow", {"col": Planet.v3(s.col) * 1.5, "inner": .16})
		gl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		star.add_child(gl)
	for b in bodies:
		var p := Planet.new()
		world.add_child(p)
		p.setup(b, sys_id, collected)
		planets.append(p)
	sun.light_color = s.col.lerp(Color.WHITE, .5)
	sun.light_energy = 1.15
	# 目的の天体を正面に見る位置に出現
	var tgt: Planet = planets[0]
	for p in planets:
		if p.landable:
			tgt = p
			break
	if sys_id == Galaxy.START:
		tgt = planets[2]
	var to_sun := -tgt.position.normalized() if tgt.position.length() > 1 else Vector3(.3, .25, 1).normalized()
	var side := to_sun.cross(Vector3.UP).normalized()
	var dist := tgt.R * (3.0 if sys_id != 0 else 9.0)
	ship.position = tgt.position + (to_sun * .75 + side * .75 + Vector3.UP * .25).normalized() * dist
	ship.look_at_from_position(ship.position, tgt.position + side * tgt.R * .5)
	cam_rot = ship.quaternion
	mode = FLY; speed = 60; vel = Vector3.ZERO; ship.visible = true
	pirate_t = randf_range(45, 90)
	_sky_for_system(s)
	_save_checkpoint()
	shift_origin(ship.position)
	near = null
	save_game()

func _save_checkpoint() -> void:
	checkpoint = {"planet": near if mode == WALK else planets[0], "t": Transform3D(ship.basis, ship.position - (near if mode == WALK else planets[0]).position)}

func _sky_for_system(s: Dictionary) -> void:
	var h := fposmod(s.id * .6180339, 1.0)
	sky_mat.set_shader_parameter("neb_a", Planet.v3(Color.from_hsv(h, .75, .55)))
	sky_mat.set_shader_parameter("neb_b", Planet.v3(Color.from_hsv(fposmod(h + .33, 1), .7, .5)))
	sky_mat.set_shader_parameter("seed", float(s.id % 97) * 3.7)
	# 夜空の明るい星 = 実在する他の星系
	var v := PackedVector3Array()
	var c := PackedColorArray()
	for o in systems:
		if o.id == s.id: continue
		var rel: Vector3 = o.pos - s.pos
		var col: Color = o.col
		col.a = clampf(45.0 / rel.length(), .06, 1.0) if o.id != 0 else 1.0
		v.append(rel.normalized() * 1000); c.append(col)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v; arr[Mesh.ARRAY_COLOR] = c
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_POINTS, arr)
	stars_mi.mesh = mesh

func shift_origin(by: Vector3) -> void:
	for c in world.get_children():
		c.position -= by
	walker -= by

func jump_error(id: int) -> String:
	if mode != FLY: return "宇宙船に乗っている時だけワープできる"
	if id == sys_id: return "現在地"
	if id == 0 and relics.size() < Galaxy.RELICS: return "座標が不明(遺構 %d/%d)" % [relics.size(), Galaxy.RELICS]
	if not visited.has(str(id)) and systems[sys_id].pos.distance_to(systems[id].pos) > jump_range(): return "航続距離外"
	if crystals < jump_cost(id): return "クリスタル不足"
	return ""

func jump(id: int) -> void:
	if jump_error(id) != "": return
	crystals -= jump_cost(id)
	mode = WARP
	sfx.play("warp")
	var t := create_tween()
	t.tween_method(hud.set_warp.bind(0.0), 0.0, 1.0, .9)
	t.tween_interval(1.0)
	t.tween_method(func(w): hud.set_warp(1.0, w), 0.0, 1.0, .35)
	t.tween_callback(func():
		sys_id = id
		load_system()
		mode = WARP)
	t.tween_interval(.15)
	t.tween_callback(func():
		mode = FLY
		hud.say(systems[id].name + (" ── 銀河の中心" if id == 0 else " に到着"), 5)
		if id == 0: hud.say("恐れるな。光の輪の中心へ飛び込め", 10))
	t.tween_method(func(w): hud.set_warp(w, w), 1.0, 0.0, .8)

# --- 毎フレーム ---
func _process(dt: float) -> void:
	dt = minf(dt, .05)
	if not hud.map_open:
		match mode:
			FLY: _fly(dt)
			WALK: _walk(dt)
			ROOM: _room(dt)
			RIDE: _ride(dt)
		if mode == FLY: _combat(dt)
		since_hit += dt
		if since_hit > 6 and not overheat: hull = minf(max_hull(), hull + 6 * dt)
	if not hud.map_open and mode in [FLY, WALK, TWEEN, RIDE] and room.is_empty():
		var eye := walker if on_foot() else ship.position
		if near and near.landable and (alt < 260 or mode == RIDE): fauna.tick(near, eye - near.position, dt, mode in [FLY, TWEEN] or key(KEY_SHIFT))
		elif fauna.planet and alt > 400: fauna.clear()
	mouse = Vector2.ZERO
	var focus := walker if on_foot() or not room.is_empty() else ship.position
	if focus.length() > 800: shift_origin(focus)
	_environment()
	for p in planets: p.update_lod(cam.position - p.position)
	pit.tick(dt)
	if music.tick(_bgm(), dt, not enemies.is_empty()): hud.now = [Music.TITLE[music.cur], 7.0]
	hud.tick(dt)

# 高解像度の画面では3Dだけ縦1200px相当で描いて拡大する(文字は等倍のまま)
func _fit_scale() -> void:
	get_viewport().scaling_3d_scale = clampf(1200.0 / DisplayServer.window_get_size().y, .5, 1.0) if DisplayServer.get_name() != "headless" else 1.0

func _bgm() -> String:
	if mode == ENDED: return "joy" if hud.ending else "zarathustra"
	if mode == WARP and music.cur != "": return music.cur
	if sys_id == 0: return "zarathustra"
	if not enemies.is_empty(): return "mountain"
	if not room.is_empty() and near.d.theme in ["earth", "future", "cyber", "steam", "colony"]: return "cafe"
	if mode == RIDE: return "tell" if mount.move in ["walk", "hop"] else "danube"
	if near and near.landable and alt < near.R * (.35 if music.cur in Music.PLACE.values() + ["citylights"] else .25):
		var at := (cam.position - near.position).normalized()
		if near.d.theme == "earth" and near.in_city(at, 700): return "citylights"
		return Music.PLACE[near.d.theme if near.d.theme != "" else near.d.type]
	return "jupiter" if sys_id % 2 else "newworld"

func on_foot() -> bool: return mode in [WALK, RIDE]

func _find_near(pos: Vector3) -> void:
	near = null; alt = 1e9
	for p in planets:
		var a := pos.distance_to(p.position) - p.R
		if a < alt: near = p; alt = a
	if near.landable and alt < near.R:
		alt -= near.ground((pos - near.position).normalized())

func key(k: Key) -> bool: return Input.is_physical_key_pressed(k)

func _fly(dt: float) -> void:
	_find_near(ship.position)
	var clear := alt
	if star: clear = minf(clear, ship.position.distance_to(star.position) - 5000)
	# 地表までの距離に応じて最高速が変わる → 減速操作なしで惑星に近づける
	var boost := key(KEY_SHIFT)
	var top := clampf(clear * .7, 260, 9000) if boost else clampf(clear * .5, 90, 260)
	var target := top if key(KEY_W) or boost else (-25.0 if key(KEY_S) else 0.0)
	var rate := 1.6 if target > speed or key(KEY_S) or speed > top else .35
	speed = lerpf(speed, target, 1 - exp(-rate * dt * (2.5 if speed > top else 1.0)))
	turn = turn.lerp(mouse * .0022 / maxf(dt, .004), 1 - exp(-9 * dt)).limit_length(2.4)
	var roll := float(key(KEY_A)) - float(key(KEY_D))
	ship.basis = (ship.basis * Basis.from_euler(Vector3(-turn.y * dt, -turn.x * dt, roll * 1.9 * dt))).orthonormalized()
	var up := (ship.position - near.position).normalized()
	if near.landable and alt < 900 and roll == 0:  # 大気圏内は自動で水平に
		var x := ship.basis.x
		var level := x.slide(up)
		if level.length() > .15 and ship.basis.y.dot(up) > -.3:
			var ang := x.signed_angle_to(level.normalized(), ship.basis.z)
			ship.rotate_object_local(Vector3.BACK, ang * minf(1, dt * 1.5))
	vel = vel.lerp(-ship.basis.z * speed, 1 - exp(-4 * dt))
	if near.d.type == "hole":
		var hd := ship.position.distance_to(near.position)
		vel -= up * minf(900, 6e10 / (hd * hd)) * dt
		if hd < near.R * 1.15: _ending(); return
	ship.position += vel * dt
	# 建物・地表との衝突
	if near.landable:
		var lp := ship.position - near.position
		var safe := near.push_out(lp, 5)
		if safe != lp:
			if speed > 60 and damage(minf(speed * .1, 30), "建物に衝突"): return
			ship.position = near.position + safe; speed *= .5
		up = (ship.position - near.position).normalized()
		var floor_r := near.R + near.ground(up) + 2.5
		if ship.position.distance_to(near.position) < floor_r:
			ship.position = near.position + up * floor_r
			var impact := -vel.dot(up)
			if impact > 70 and damage(minf(impact * .25, 45), "地表に激突"): return
			vel = vel.slide(up); speed *= .6
	elif near.d.type == "gas" and alt < 0:
		ship.position = near.position + up * near.R
		if damage(25 * dt, "ガスの超高圧に押し潰された", false): return
	overheat = star != null and ship.position.distance_to(star.position) < 8500
	if overheat and damage(22 * dt, "恒星の熱で焼失した", false): return
	for f in flames:
		f.scale = Vector3(1, .25 + clampf(speed / 260, 0, 1) * 1.2 + float(boost) * 1.3 + randf() * .15, 1)
	sfx.engine.volume_db = lerpf(-34, -14, clampf(speed / 400, 0, 1))
	sfx.engine.pitch_scale = .7 + clampf(speed / 1500, 0, 1.6)
	_ship_cam(dt)

func _outside() -> void:
	pit.visible = false; ext.visible = true; gear.visible = true

func _ship_cam(dt: float) -> void:
	pit.visible = cockpit; ext.visible = not cockpit; gear.visible = mode == TWEEN
	if cockpit:  # 旋回の向きへ少し首を振り、加速で体が揺れる
		var buzz := clampf(speed / 6000, 0, 1) * .0035 + (.0015 if near and near.landable and alt < 900 and speed > 40 else 0.0)
		cam_rot = ship.quaternion
		cam.basis = ship.basis * Basis.from_euler(Vector3(-turn.y * .05, -turn.x * .07, -turn.x * .025))
		cam.position = ship.position + ship.basis * (Cockpit.EYE + Vector3(turn.x * .012, 0, 0) + Vector3(randfn(0, 1), randfn(0, 1), 0) * buzz)
		cam.fov = lerpf(cam.fov, 75 + 12 * clampf(speed / 5000, 0, 1), 1 - exp(-3 * dt))
		return
	cam_rot = cam_rot.slerp(ship.quaternion, 1 - exp(-7 * dt)).normalized()
	cam.quaternion = cam_rot
	cam.position = ship.position + cam_rot * Vector3(0, 3.6, 13)
	cam.fov = lerpf(cam.fov, 70 + 22 * clampf(speed / 4000, 0, 1), 1 - exp(-3 * dt))
	if near and near.landable and alt < 300:
		var d := (cam.position - near.position).normalized()
		var r := near.R + near.ground(d) + 1.2
		if cam.position.distance_to(near.position) < r: cam.position = near.position + d * r

func prompt() -> String:
	if mode == FLY and near and near.landable and alt < 80:
		var up := (ship.position - near.position).normalized()
		return "[F] 着陸する" if near.height(up) > near.sea + 1 else "水面・溶岩には着陸できない"
	if mode in [WALK, RIDE]: return _target()[1]
	if mode == ROOM: return _room_target()[1]
	return ""

# 目の前で操作できるもの [種類, 表示, 対象]
func _target() -> Array:
	var me := walker - near.position
	var c = _near_crystal()
	if c != "": return ["crystal", "[F] クリスタルを採取", c]
	if mode == RIDE: return ["off", "[F] 降りる", 0] if mount.land or mount.move not in Fauna.AIR else ["", "地面に近づくと降りられる", 0]
	c = near.near_person(me)
	if not c.is_empty(): return ["talk", "[F] 話しかける", c]
	if _at_ruin(): return ["ruin", "[F] 古代遺構を調べる", 0]
	if walker.distance_to(ship.position) < 12: return ["ship", "[F] 宇宙船に乗る", 0]
	c = fauna.looked_at(cam.position - near.position, -cam.basis.z, book)
	if not c.is_empty(): return ["see", "[F] 生き物を観察する", c]
	c = near.near_building(me)
	if not c.is_empty(): return ["door", "[F] 建物に入る", c]
	c = fauna.reach(me)
	if not c.is_empty(): return ["ride", "[F] %sに乗る" % c.sp[0], c] if c.follow > 0 else ["pet", "[F] なでる", c]
	c = fauna.looked_at(cam.position - near.position, -cam.basis.z, book, true)
	if not c.is_empty(): return ["call", "[F] %sを呼び寄せる" % c.sp[0], c]
	return ["", "", 0]

func _near_crystal() -> String:
	var best := ""; var bd := 4.5
	for id in near.crystals:
		var q: float = near.crystals[id].position.distance_to(walker - near.position)
		if q < bd and near.crystals[id].is_visible_in_tree(): bd = q; best = id
	return best

func relic_id(p: Planet) -> String: return "%d:%d" % [sys_id, p.d.index]
func _at_ruin() -> bool:
	return near.ruin != null and not relic_id(near) in relics and walker.distance_to(near.position + near.ruin.position) < 16

func interact() -> void:
	if mode == FLY and prompt().begins_with("[F]"): _land()
	elif mode == ROOM: _room_interact(_room_target()[0])
	elif mode in [WALK, RIDE]:
		var t := _target()
		var a = t[2]
		match t[0]:
			"crystal":
				near.collect(a)
				crystals += 4
				sfx.play("pick"); hud.say("クリスタル +4", 2); save_game()
			"talk":
				var ls: Array = Themes.INFO[near.d.theme].lines
				hud.msgs.clear()
				hud.say("「%s」" % ls[a.line % ls.size()], 6)
				a.line += 1
				sfx.play("talk")
			"ruin":
				relics.append(relic_id(near))
				crystals += 15
				sfx.play("relic")
				hud.say(Galaxy.LORE[mini(relics.size(), Galaxy.LORE.size()) - 1], 14)
				hud.say("古代の刻印 %d / %d ・ クリスタル +15" % [mini(relics.size(), Galaxy.RELICS), Galaxy.RELICS], 7)
				if relics.size() == Galaxy.RELICS: hud.say("星図[M]に【銀河中心核】への航路が開かれた", 12)
				save_game()
			"ship": _board()
			"see":
				book[a.id] = true
				crystals += 3
				sfx.play("pick"); hud.msgs.clear()
				hud.say("%s\n%s" % [a.sp[0], a.sp[6]], 8)
				hud.say("生物図鑑 %d / %d ・ クリスタル +3" % [book.size(), Fauna.total()], 5)
				save_game()
			"pet":
				a.follow = 60.0
				sfx.play("cry"); hud.say("%sは うれしそう。もう一度[F]で背中に乗れる" % a.sp[0], 4)
			"call":
				a.follow = 60.0
				sfx.play("cry"); hud.say("%sが こちらへ向かってくる" % a.sp[0], 4)
			"ride":
				mount = a; rider = fauna.mount(a)
				facing = a.fwd; pitch = -.12; mode = RIDE
				sfx.play("cry"); hud.say("%sの背に乗った" % a.sp[0], 3)
			"off":
				var c := mount
				_unmount()
				c.follow = 60.0
				var up: Vector3 = c.pos.normalized()
				var out := near.push_out(c.pos + c.fwd.cross(up) * (1 + c.sc), .6).normalized()
				walker = near.position + out * (near.R + maxf(near.ground(out), near.sea - .7))
				mode = WALK; pitch = 0; wvel = Vector3.ZERO; vr = 0; cam.fov = 75
			"door":
				house = a
				_enter_room(false, false)

# --- 騎乗 ---
func _unmount() -> void:
	if mount.is_empty(): return
	mount.erase("ridden"); mount.tilt = 0.0
	rider.queue_free()
	mount = {}

func _ride(dt: float) -> void:
	var up: Vector3 = mount.pos.normalized()
	facing = facing.slide(up).normalized().rotated(up, -mouse.x * .0025 + (float(key(KEY_A)) - float(key(KEY_D))) * 1.7 * dt)
	pitch = clampf(pitch - mouse.y * .0025, -1.2, 1.1)
	fauna.ride(near, mount, facing, pitch, float(key(KEY_W)) - float(key(KEY_S)), key(KEY_SHIFT), key(KEY_SPACE), dt)
	walker = near.position + mount.pos
	up = mount.pos.normalized()
	alt = mount.pos.length() - near.R - near.ground(up)
	speed = absf(mount.spd)
	cam.basis = Basis.looking_at(facing.slide(up).normalized(), up) * Basis(Vector3.RIGHT, pitch)
	var head: Vector3 = walker + up * (Fauna.SEAT[mount.sp[1]] * mount.sc + 1.1)
	cam.position = head + cam.basis.z * (3.6 + mount.sc * 1.8) + up * (.4 + (mount.sc - 1) * .6)
	var d := cam.position - near.position
	var r := near.R + near.ground(d.normalized()) + .6
	if d.length() < r: cam.position = near.position + d.normalized() * r
	cam.fov = lerpf(cam.fov, 70 + 14 * clampf(speed / 40, 0, 1), 1 - exp(-3 * dt))

# --- 屋内 ---
func _enter_room(view: bool, from_lift: bool) -> void:
	mode = TWEEN
	sfx.play("door")
	var t := create_tween()
	t.tween_property(hud, "fade", 1.0, .25)
	t.tween_callback(func():
		_free_room()
		var loot: bool = hash(house.id) % 100 < 40 and not collected.has(house.id)
		room = Interiors.build(near.d.theme, house.big, house.tall, view, hash(house.id), loot)
		# 展望室は建物の真上、それ以外は街の上空に隠して置く(閉じた部屋なので外は見えない)
		var tr := near._on_city(house.city, house.x, house.z, house.top + 1.5 if view else 700.0)
		tr.origin += near.position
		room.root.transform = tr
		world.add_child(room.root)
		rpos = room.lift + Vector3(0, 0, 1) if from_lift else room.door - Vector3(0, 0, 1)
		ryaw = PI if from_lift else 0.0
		pitch = 0; rvy = 0; mode = ROOM
		_room(0))
	t.tween_property(hud, "fade", 0.0, .3)

func _free_room() -> void:
	if room.is_empty(): return
	room.root.free()
	room = {}

func _leave_room() -> void:
	mode = TWEEN
	sfx.play("door")
	var t := create_tween()
	t.tween_property(hud, "fade", 1.0, .25)
	t.tween_callback(func():
		_free_room()
		facing = (walker - near.position - near._on_city(house.city, house.x, house.z).origin).normalized()  # 建物を背にして出る
		pitch = 0; wvel = Vector3.ZERO; vr = 0
		mode = WALK)
	t.tween_property(hud, "fade", 0.0, .3)

# 目の前で操作できるもの [種類, 表示]
func _room_target() -> Array:
	if room.chest_node and rpos.distance_to(room.chest) < 2.3: return ["chest", "[F] 宝箱を開ける"]
	if not _room_person().is_empty(): return ["talk", "[F] 話しかける"]
	if room.lift != null and rpos.distance_to(room.lift) < 2: return ["lift", "[F] 1階へ降りる" if room.view else "[F] 展望室へ上がる"]
	if rpos.distance_to(room.door) < 2: return ["door", "[F] 外に出る"]
	return ["", ""]

func _room_person() -> Dictionary:
	for p in room.people:
		if p.n.position.distance_to(rpos) < 2.3: return p
	return {}

func _room_interact(what: String) -> void:
	match what:
		"door": _leave_room()
		"lift": _enter_room(not room.view, true)
		"chest":
			collected[house.id] = true
			room.chest_node.queue_free(); room.chest_node = null
			crystals += 5
			sfx.play("pick"); hud.say("宝箱を開けた ・ クリスタル +5", 3); save_game()
		"talk":
			var p := _room_person()
			hud.msgs.clear()
			hud.say("「%s」" % room.lines[p.line % room.lines.size()], 6)
			p.line += 1
			sfx.play("talk")

func _room(dt: float) -> void:
	ryaw -= mouse.x * .0025
	pitch = clampf(pitch - mouse.y * .0025, -1.45, 1.45)
	var b := Basis(Vector3.UP, ryaw)
	var inp := Vector3(float(key(KEY_D)) - float(key(KEY_A)), 0, float(key(KEY_S)) - float(key(KEY_W))).limit_length(1)
	rpos += b * inp * (6.5 if key(KEY_SHIFT) else 3.8) * dt
	rvy = 4.0 if key(KEY_SPACE) and rpos.y <= 0 else rvy - 11 * dt
	var y := maxf(0, rpos.y + rvy * dt)
	if y == 0: rvy = 0
	rpos = Interiors.clamp_pos(room, Vector3(rpos.x, 0, rpos.z), .35)
	rpos.y = y
	for p in room.people:
		var to: Vector3 = rpos - p.n.position
		to.y = 0
		if to.length() < 4 and to.length() > .2: p.n.rotation.y = lerp_angle(p.n.rotation.y, atan2(-to.x, -to.z), 1 - exp(-6 * dt))
	cam.transform = room.root.transform * Transform3D(b * Basis(Vector3.RIGHT, pitch), rpos + Vector3(0, 1.65, 0))
	cam.fov = 75

func _land() -> void:
	mode = TWEEN
	var up := (ship.position - near.position).normalized()
	var fwd := (-ship.basis.z).slide(up)
	if fwd.length() < .05: fwd = ship.basis.y.slide(up)
	var b := Basis.looking_at(fwd.normalized(), up)
	var p := near
	var goal := up * (p.R + p.height(up) + 1.5)
	var from := ship.position - p.position
	var q0 := ship.quaternion
	var q1 := b.get_rotation_quaternion()
	speed = 0; vel = Vector3.ZERO; turn = Vector2.ZERO
	for f in flames: f.scale.y = .2
	sfx.engine.volume_db = -60
	var t := create_tween()
	t.tween_method(func(k):
		ship.position = p.position + from.lerp(goal, k)
		ship.quaternion = q0.slerp(q1, minf(k * 1.5, 1))
		_ship_cam(get_process_delta_time()), 0.0, 1.0, 1.8).set_trans(Tween.TRANS_SINE)
	t.tween_callback(func():
		mode = WALK
		_outside()
		var out := p.push_out(goal + ship.basis.x * 7, 1).normalized()
		walker = p.position + out * (p.R + p.ground(out))
		facing = -ship.basis.z; pitch = 0; wvel = Vector3.ZERO; vr = 0; jet = 1
		cam.fov = 75
		_save_checkpoint()
		hud.say("%s ── %s" % [p.d.name, Galaxy.label(p.d)], 5)
		if p.d.theme != "" and not worlds.has(p.d.theme):
			worlds[p.d.theme] = true
			crystals += 10
			sfx.play("relic")
			hud.say("世界図鑑に登録: %s  (%d / %d) ・ クリスタル +10" % [Galaxy.label(p.d), worlds.size(), Themes.INFO.size()], 8)
		save_game())

func _board() -> void:
	mode = TWEEN
	cam_rot = ship.quaternion
	var p := near
	var from := ship.position - p.position
	var t := create_tween()
	t.tween_method(func(k):
		ship.position = p.position + from + from.normalized() * k
		_ship_cam(get_process_delta_time()), 0.0, 22.0, 1.3).set_trans(Tween.TRANS_SINE)
	t.tween_callback(func(): mode = FLY; speed = 15)

func _walk(dt: float) -> void:
	alt = 0
	var lp := walker - near.position
	var up := lp.normalized()
	var rad := lp.length()
	facing = facing.slide(up).normalized().rotated(up, -mouse.x * .0025)
	pitch = clampf(pitch - mouse.y * .0025, -1.45, 1.45)
	var right := facing.cross(up)
	var inp := facing * (float(key(KEY_W)) - float(key(KEY_S))) + right * (float(key(KEY_D)) - float(key(KEY_A)))
	var g := 5.0 if near.d.type == "barren" else 11.0
	wvel = wvel.slide(up).lerp(inp.limit_length(1) * (15.0 if key(KEY_SHIFT) else 7.0), 1 - exp(-(10.0 if grounded else 2.5) * dt))
	if key(KEY_SPACE) and grounded:
		vr = 5; grounded = false
	elif key(KEY_SPACE) and jet > 0:
		vr = minf(vr + 26 * dt, 14); jet -= dt / (2.0 + 1.2 * upg.jet)
	vr -= g * dt
	if grounded: jet = minf(1, jet + dt * .7)
	up = (lp + wvel * dt).normalized()
	rad += vr * dt
	var h := near.height(up)
	var floor_r := near.R + maxf(h, near.sea - .7)
	if rad <= floor_r or (grounded and rad - floor_r < .6):
		if vr < -22 and damage((-vr - 22) * 3, "墜落した"): return
		rad = floor_r; vr = 0; grounded = true
	else: grounded = false
	if near.d.type == "lava" and h < near.sea and rad < near.R + near.sea + .5 and damage(30 * dt, "溶岩に呑まれた", false): return
	walker = near.position + near.push_out(up * rad, .6)
	up = (walker - near.position).normalized()
	var bob := sin(Time.get_ticks_msec() * .011) * .05 * clampf(wvel.length() / 7, 0, 1.5) * float(grounded)
	cam.position = walker + up * (1.75 + bob)
	cam.basis = Basis.looking_at(facing.slide(up).normalized(), up) * Basis(Vector3.RIGHT, pitch)

# --- 戦闘 ---
func _combat(dt: float) -> void:
	fire_cd -= dt
	if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and fire_cd <= 0:
		fire_cd = .13
		sfx.play("laser")
		for x in [-3.2, 3.2]:
			var from: Vector3 = ship.position + ship.basis * Vector3(x, -.2, -3)
			_bolt(from, (ship.position - ship.basis.z * 700 - from).normalized() * 1400 + vel, true)
	if alt > 900 and sys_id != Galaxy.START and sys_id != 0 and enemies.is_empty():
		pirate_t -= dt
		if pirate_t < 0:
			pirate_t = randf_range(70, 130)
			for i in randi_range(1, 3): _spawn_pirate()
			hud.say("警告: 宇宙海賊が接近中!", 5)
	for e in enemies.duplicate():
		var n: Node3D = e.n
		var to: Vector3 = ship.position + e.off - n.position
		var dist := ship.position.distance_to(n.position)
		e.t -= dt
		if e.t < 0:
			e.t = randf_range(1.5, 4)
			e.off = Vector3(randfn(0, 1), randfn(0, 1), randfn(0, 1)) * 90
		if dist < 70: to = -to
		var q := Basis.looking_at(to.normalized(), n.basis.y if absf(to.normalized().dot(n.basis.y)) < .98 else n.basis.x).get_rotation_quaternion()
		n.quaternion = n.quaternion.slerp(q, 1 - exp(-1.7 * dt)).normalized()
		n.position += -n.basis.z * (260 if dist > 900 else 130) * dt
		e.cd -= dt
		var aim := (ship.position - n.position).normalized()
		if dist < 800 and e.cd < 0 and -n.basis.z.dot(aim) > .93:
			e.cd = randf_range(.35, .8)
			var lead := ship.position + vel * dist / 600
			_bolt(n.position - n.basis.z * 5, (lead - n.position + Vector3(randfn(0, 1), randfn(0, 1), randfn(0, 1)) * dist * .02).normalized() * 600, false)
		if dist > 7000: n.queue_free(); enemies.erase(e)
	for b in bolts.duplicate():
		var a: Vector3 = b.n.position
		var c: Vector3 = a + b.v * dt
		b.n.position = c
		b.life -= dt
		if b.mine:
			for e in enemies.duplicate():
				if Geometry3D.get_closest_point_to_segment(e.n.position, a, c).distance_to(e.n.position) < 8:
					e.hp -= 10 * (1 + .6 * upg.laser); b.life = 0; sfx.play("hit")
					if e.hp <= 0:
						_explode(e.n.position); e.n.queue_free(); enemies.erase(e)
						crystals += 6; hud.say("海賊を撃破 ・ クリスタル +6", 3)
					break
		elif Geometry3D.get_closest_point_to_segment(ship.position, a, c).distance_to(ship.position) < 4:
			b.life = 0
			if damage(8, "海賊に撃墜された"): return
		if b.life <= 0: b.n.queue_free(); bolts.erase(b)

func _spawn_pirate() -> void:
	var n := Node3D.new()
	build_ship(n, Color(.2, .18, .2), Color(.75, .06, .06), Color(1, .3, .1))
	n.position = ship.position - ship.basis.z * 1500 + Vector3(randfn(0, 1), randfn(0, 1), randfn(0, 1)) * 200
	world.add_child(n)
	var danger: float = 1.0 - systems[sys_id].pos.length() / Galaxy.RADIUS
	enemies.append({"n": n, "hp": 40 + 60 * danger, "cd": 2.0, "t": 0.0, "off": Vector3.ZERO})

var bolt_mesh := {}
func _bolt(from: Vector3, v: Vector3, mine: bool) -> void:
	if not bolt_mesh.has(mine):
		var bm := BoxMesh.new(); bm.size = Vector3(.18, .18, 9)
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = Color(.8, 3, 5) if mine else Color(5, .8, .4)
		bm.material = m; bolt_mesh[mine] = bm
	var n := MeshInstance3D.new()
	n.mesh = bolt_mesh[mine]
	world.add_child(n)
	n.look_at_from_position(from, from + v, ship.basis.y if absf(v.normalized().dot(ship.basis.y)) < .98 else ship.basis.x)
	bolts.append({"n": n, "v": v, "life": 1.6, "mine": mine})

func _explode(pos: Vector3) -> void:
	sfx.play("boom")
	var p := CPUParticles3D.new()
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.albedo_color = Color(5, 1.8, .4)
	p.mesh = Planet.ball(.8, 1.6, 6); p.mesh.material = m
	p.one_shot = true; p.amount = 60; p.explosiveness = 1; p.lifetime = 1.4; p.local_coords = true
	p.spread = 180; p.gravity = Vector3.ZERO
	p.initial_velocity_min = 10; p.initial_velocity_max = 60
	var c := Curve.new(); c.add_point(Vector2(0, 1)); c.add_point(Vector2(1, 0))
	p.scale_amount_curve = c
	p.position = pos
	world.add_child(p)
	p.emitting = true
	get_tree().create_timer(2).timeout.connect(p.queue_free)

# 全損して復帰地点に戻ったら true。呼び出し側はそのフレームの動きを打ち切ること
func damage(v: float, why: String, sound := true) -> bool:
	hull -= v; since_hit = 0; hud.hurt = minf(1, hud.hurt + v * .04)
	if sound: sfx.play("hit")
	if hull > 0: return false
	var walking := on_foot()
	_unmount()
	_explode(walker if walking else ship.position)
	crystals = maxi(crystals / 2, mini(crystals, 10))
	hull = max_hull(); overheat = false; speed = 0; vel = Vector3.ZERO
	for e in enemies: e.n.queue_free()
	for b in bolts: b.n.queue_free()
	enemies.clear(); bolts.clear()
	var p: Planet = checkpoint.planet
	ship.transform = Transform3D(checkpoint.t.basis, p.position + checkpoint.t.origin)
	# 着陸地点なら少し浮かせて再開
	if p.landable and (checkpoint.t.origin.length() < p.R * 1.3): ship.position += checkpoint.t.origin.normalized() * 25
	cam_rot = ship.quaternion
	mode = FLY
	hud.say("%s ── 救難ビーコンにより復帰(クリスタル半減)" % why, 7)
	save_game()
	return true

func _ending() -> void:
	mode = ENDED
	sfx.play("relic")
	sfx.engine.volume_db = -60
	var t := create_tween()
	t.tween_method(func(w): hud.set_warp(1.0, w), 0.0, 1.0, 3.0)
	t.tween_callback(func(): hud.ending = true)

func after_ending() -> void:
	hud.ending = false
	sys_id = Galaxy.START
	load_system()
	hud.set_warp(0, 0)
	hud.say("旅は続く。銀河にはまだ %d の未踏の星系がある" % (systems.size() - visited.size()), 8)

# --- 空・光 ---
func _environment() -> void:
	var a := 0.0
	var col := Color.BLACK
	var up := Vector3.UP
	var c := cam.position
	var np := near
	if np and np.landable and np.d.atmo != Color.BLACK:
		up = (c - np.position).normalized()
		a = clampf(1 - (c.distance_to(np.position) - np.R) / (np.R * .3), 0, 1)
		a = a * a * (3 - 2 * a)
		col = np.d.atmo
	var spos := star.position if star else planets[0].position
	var sdir := (spos - c).normalized()
	sun.look_at_from_position(Vector3.ZERO, -sdir, Vector3.UP if absf(sdir.y) < .95 else Vector3.RIGHT)
	var e := up.dot(sdir)
	var day := smoothstep(-.2, .25, e)
	# 夜側では惑星自身が太陽を遮る
	var block := 1.0
	if np and np.landable and alt < np.R * .5:
		block = smoothstep(-.12, .05, (c - np.position).normalized().dot(sdir))
	sun.light_energy = 1.15 * block
	sun.light_color = systems[sys_id].col.lerp(Color.WHITE, .5).lerp(Color(1, .5, .25), a * smoothstep(.35, 0, e) * .7)
	for k in [["atmo", a], ["atmo_col", Planet.v3(col)], ["up", up], ["sun", sdir]]:
		sky_mat.set_shader_parameter(k[0], k[1])
	stars_mat.set_shader_parameter("fade", 1 - a * day)
	var haze := (col * .75).lerp(Color(.9, .5, .3), .35 * smoothstep(.35, 0, e)) * day
	haze.a = 1
	var dens := a * (.00045 if np and np.d.get("clouds", 0) > .1 else .0003)
	env.fog_light_color = haze; env.fog_density = dens
	env.ambient_light_color = Color(.35, .4, .55).lerp(col.lerp(Color.WHITE, .7), a * day)
	env.ambient_light_energy = lerpf(lerpf(.12, .5, a), .55, a * day)  # 大気のある星の夜は星明かりで見える
	RenderingServer.global_shader_parameter_set("haze_col", Planet.v3(haze))
	RenderingServer.global_shader_parameter_set("haze_density", dens)
	RenderingServer.global_shader_parameter_set("atmo_amount", a)
	for p in planets:
		if p.atmo_mat: p.atmo_mat.set_shader_parameter("fade", 1.0 - (a if p == np else a * .6))
	if not room.is_empty() and not room.view:  # 閉じた部屋には外の光も霧も入れない
		sun.light_energy = 0
		env.fog_density = 0
		RenderingServer.global_shader_parameter_set("haze_density", 0.0)
		env.ambient_light_color = Color(1, .95, .9); env.ambient_light_energy = .35
	lamp.visible = on_foot() and block * maxf(day, 1 - a) < .4

# --- 入力 ---
func _input(ev: InputEvent) -> void:
	if ev is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		mouse += ev.relative
	elif ev is InputEventKey and ev.pressed and not ev.echo:
		if hud.ending:
			if ev.physical_keycode in [KEY_ENTER, KEY_SPACE, KEY_F]: after_ending()
			return
		match ev.physical_keycode:
			KEY_F: if not hud.map_open: interact()
			KEY_M, KEY_TAB: if mode in [FLY, WALK, ROOM, RIDE]: set_map(not hud.map_open)
			KEY_ESCAPE:
				if hud.map_open: set_map(false)
				else: Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			KEY_N:
				music.toggle(); save_game()
				hud.now = ["音楽 " + ("オン" if music.on else "オフ"), 3.0]
			KEY_V: cockpit = not cockpit
			KEY_H: hud.help = not hud.help
			KEY_F11: DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN else DisplayServer.WINDOW_MODE_FULLSCREEN)
	elif ev is InputEventMouseButton and ev.pressed and not hud.map_open:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func set_map(on: bool) -> void:
	hud.set_map(on)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if on else Input.MOUSE_MODE_CAPTURED

func buy(k: String) -> void:
	if crystals < upg_cost(k): return
	crystals -= upg_cost(k); upg[k] += 1
	if k == "hull": hull = max_hull()
	sfx.play("pick"); save_game()

func _notification(w: int) -> void:
	if w == NOTIFICATION_WM_CLOSE_REQUEST: save_game()

# --- セーブ ---
func save_game() -> void:
	if not save_enabled: return
	var f := FileAccess.open(SAVE + ".tmp", FileAccess.WRITE)
	if f == null:
		push_warning("セーブ失敗: %s" % error_string(FileAccess.get_open_error()))
		return
	f.store_string(JSON.stringify({"sys": sys_id, "crystals": crystals, "upg": upg, "relics": relics, "visited": visited, "collected": collected, "worlds": worlds, "fauna": book, "music": music.on}))
	f.close()
	DirAccess.rename_absolute(SAVE + ".tmp", SAVE)

func load_game() -> void:
	if not save_enabled or not FileAccess.file_exists(SAVE): return
	var j = JSON.parse_string(FileAccess.get_file_as_string(SAVE))
	if not j is Dictionary:  # 壊れたセーブは上書きせず退避
		DirAccess.rename_absolute(SAVE, SAVE + ".broken")
		return
	sys_id = clampi(int(j.get("sys", sys_id)), 0, systems.size() - 1)
	crystals = int(j.get("crystals", crystals))
	for k in upg: upg[k] = int(j.get("upg", {}).get(k, 0))
	relics = j.get("relics", [])
	visited = j.get("visited", {})
	collected = j.get("collected", {})
	worlds = j.get("worlds", {})
	book = j.get("fauna", {})
	music.on = bool(j.get("music", true))
	hull = max_hull()

# --- 船体モデル(機首は -Z) ---
func build_ship(root: Node3D, body: Color, trim: Color, glow: Color) -> void:
	var hullm := Themes.mat(body, 0, .3, .45, 4); var dark := Themes.mat(Color(.12, .13, .16), 0, .5, .5, 4)
	var trimm := Themes.mat(trim, 0, .2, .45, 4); var steel := Themes.mat(Color(.5, .5, .53), 0, .9, .3, 8)
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(.03, .07, .12); glass.metallic = .8; glass.roughness = .08
	var fl := StandardMaterial3D.new()
	fl.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fl.albedo_color = Color(glow.r * 1.7, glow.g * 1.7, glow.b * 1.7)
	var fwd := Basis(Vector3.RIGHT, -PI / 2)   # 円柱の上(+Y)を機首(-Z)へ
	var box := Cockpit._box
	var parts := [
		[Planet.cyl(.28, 1.15, 5, 32), Transform3D(fwd.scaled(Vector3(1, .62, 1)), Vector3(0, 0, -3.3)), hullm],
		[Planet.cyl(.03, .28, .8, 24), Transform3D(fwd.scaled(Vector3(1, .62, 1)), Vector3(0, 0, -6.2)), trimm],
		Fauna._bone(Vector3(0, 0, -6.5), Vector3(0, 0, -7.4), .025, .008, steel),
		[Planet.cyl(1.15, .95, 4.4, 32), Transform3D(fwd.scaled(Vector3(1, .62, 1)), Vector3(0, 0, 1.4)), hullm],
		[Planet.cyl(.8, .7, .3, 28), Transform3D(fwd.scaled(Vector3(1, .62, 1)), Vector3(0, 0, 3.7)), dark],
		[Planet.ball(.62, 1.24, 32), Transform3D(Basis().scaled(Vector3(1, .8, 2.3)), Vector3(0, .5, -1.5)), glass],
		[box.call(.5, .4, 4.0), Transform3D(Basis(), Vector3(0, .75, 1.6)), dark]]
	for i in 3:  # 風防の枠
		var z := -2.3 + i * .8
		var k := sqrt(1 - pow((z + 1.5) / 1.43, 2))
		for j in 8:
			var a0 := j * PI / 8; var a1 := (j + 1) * PI / 8
			parts.append(Fauna._bone(Vector3(cos(a0) * .63 * k, .5 + sin(a0) * .505 * k, z), Vector3(cos(a1) * .63 * k, .5 + sin(a1) * .505 * k, z), .03, .03, dark))
	for i in 7: parts.append([box.call(.34, .07, .1), Transform3D(Basis(), Vector3(0, .97, .2 + i * .42)), steel])  # 背の放熱板
	for s in [-1.0, 1.0]:
		var wing := Basis(Vector3.BACK, s * -.1) * Basis(Vector3.UP, s * -.38)
		parts.append_array([
			[box.call(4.4, .14, 1.9), Transform3D(wing, Vector3(s * 2.8, -.1, 1.5)), hullm],
			[box.call(4.4, .16, .3), Transform3D(wing, Vector3(s * 2.45, -.1, .62)), trimm],
			[box.call(3.2, .06, .35), Transform3D(wing, Vector3(s * 3.0, -.1, 2.55)), dark],
			[box.call(.9, .2, .7), Transform3D(wing, Vector3(s * 2.6, -.02, 1.6)), dark],
			[Planet.cyl(.1, .14, 3.4, 16), Transform3D(fwd, Vector3(s * 4.6, -.3, .9)), dark],
			[Planet.cyl(.15, .15, .9, 16), Transform3D(fwd, Vector3(s * 4.6, -.3, 1.6)), steel],
			[Planet.cyl(.06, .06, .5, 12), Transform3D(fwd, Vector3(s * 4.6, -.3, -.95)), steel],
			Fauna._e(.07, .07, .12, s * 4.85, -.3, 2.2, Themes.mat(Color(1, .15, .1) if s < 0 else Color(.15, 1, .3), 3)),
			[Planet.cyl(.5, .62, 3.2, 32), Transform3D(fwd, Vector3(s * 1.35, .1, 2.8)), dark],
			[Planet.cyl(.4, .56, .7, 32), Transform3D(fwd, Vector3(s * 1.35, .1, .95)), hullm],
			[Planet.cyl(.64, .64, .35, 32), Transform3D(fwd, Vector3(s * 1.35, .1, 3.2)), trimm],
			[Planet.cyl(.6, .5, .5, 32), Transform3D(fwd, Vector3(s * 1.35, .1, 4.25)), steel],
			[box.call(.12, 1.5, 1.3), Transform3D(Basis(Vector3.BACK, s * -.35) * Basis(Vector3.RIGHT, -.35), Vector3(s * 1.5, 1.05, 3.1)), trimm],
			[Planet.cyl(.44, .44, .1, 24), Transform3D(fwd, Vector3(s * 1.35, .1, 4.5)), fl]])
		for i in 12: parts.append([box.call(.05, .05, 1.5), Transform3D(Basis(), Vector3(s * 1.35 + cos(i * TAU / 12) * .57, .1 + sin(i * TAU / 12) * .57, 2.2)), steel])
		var f := Node3D.new()
		f.position = Vector3(s * 1.35, .1, 4.55)
		f.basis = Basis(Vector3.RIGHT, PI / 2)
		var fm := MeshInstance3D.new()
		var cone := Planet.cyl(.02, .36, 3, 20); cone.material = fl
		fm.mesh = cone; fm.position.y = 1.5
		var pivot := Node3D.new()
		pivot.add_child(fm); f.add_child(pivot); root.add_child(f)
		if root == ext: flames.append(pivot)
	var mi := MeshInstance3D.new()
	mi.mesh = Planet.merge(parts)
	root.add_child(mi)
	if root != ext: return
	var legs := []
	for q in [Vector3(0, -.3, -3.2), Vector3(-1.4, -.3, 2.2), Vector3(1.4, -.3, 2.2)]:
		var foot := Vector3(q.x * 1.25, -1.45, q.z)
		legs.append_array([Fauna._bone(q, foot, .1, .06, steel), Fauna._bone(q + Vector3(0, 0, .7), foot + Vector3(0, .4, 0), .045, .045, dark), [Planet.cyl(.22, .32, .1, 20), Transform3D(Basis(), foot), dark]])
	var gm := MeshInstance3D.new()
	gm.mesh = Planet.merge(legs)
	gear.add_child(gm); root.add_child(gear)
