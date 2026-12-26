class_name Cockpit extends Node3D
# 操縦席。原点がパイロットの目、正面が -Z。計器は SubViewport に毎フレーム描く。
const EYE := Vector3(0, 1.0, -1.4)   # 船体座標での目の位置
const CY := Color(.45, .9, 1)
var g: Node
var vp := SubViewport.new()
var ui := Control.new()
var stick := Node3D.new()
var throttle := Node3D.new()

func _ready() -> void:
	position = EYE
	vp.size = Vector2i(1500, 340); vp.disable_3d = true
	ui.size = vp.size
	ui.draw.connect(_draw_ui)
	vp.add_child(ui); add_child(vp)
	var T := Themes
	var dark := T.mat(Color(.11, .115, .125), 0, 0, .8, 5); var pan := T.mat(Color(.27, .29, .31), 0, .2, .55, 4)
	var frame := T.mat(Color(.36, .37, .39), 0, .25, .45, 8); var edge := T.mat(Color(.5, .5, .52), 0, .9, .28, 8)
	var hullm := T.mat(Color(.82, .85, .9), 0, .3, .45, 4); var trim := T.mat(Color(.95, .45, .12), 0, .2, .45, 4)
	var suit := T.mat(Color(.78, .78, .76), 0, 0, .9, 5); var glove := T.mat(Color(.09, .09, .1), 0, 0, .7, 5); var rub := T.mat(Color(.03, .03, .035), 0, 0, .6, 9)
	var V := func(x: float, y: float, z: float) -> Vector3: return Vector3(x, y, z)
	var B := func(w: float, h: float, d: float, pos: Vector3, m: Material, rot := Vector3.ZERO) -> Array:
		var bm := BoxMesh.new(); bm.size = Vector3(w, h, d)
		return [bm, Transform3D(Basis.from_euler(rot), pos), m]
	var tube := func(pts: Array, r: float, m: Material) -> Array:
		var o := []
		for i in pts.size() - 1: o.append_array([Fauna._bone(pts[i], pts[i + 1], r, r, m), Fauna._e(r, r, r, pts[i + 1].x, pts[i + 1].y, pts[i + 1].z, m)])
		return o
	var o := []
	# 計器盤: 3面の画面を収める傾いた箱と、その上のひさし
	for s in [-1, 0, 1]:
		var tr := _panel(s)
		for q in [B.call(.62, .36, .1, V.call(0, 0, -.06), pan), B.call(.60, .018, .03, V.call(0, .165, .0), edge), B.call(.60, .018, .03, V.call(0, -.165, .0), edge), B.call(.018, .33, .03, V.call(-.295, 0, 0), edge), B.call(.018, .33, .03, V.call(.295, 0, 0), edge), B.call(.66, .03, .26, V.call(0, .2, -.02), dark, Vector3(.12, 0, 0)), B.call(.7, .5, .06, V.call(0, -.42, .0), pan, Vector3(-.5, 0, 0))]:
			o.append([q[0], tr * q[1], q[2]])
		for x in [-1, 1]:
			for y in [-1, 1]: o.append([Planet.ball(.007, .014, 8), tr * Transform3D(Basis(), Vector3(x * .295, y * .165, .017)), dark])
		for i in 9:  # 画面の下の押しボタン
			o.append([_box(.035, .018, .02), tr * Transform3D(Basis(), Vector3(-.24 + i * .06, -.2, .03)), rub if i % 3 else T.mat([Color(1, .6, .15), Color(.3, 1, .5), Color(.35, .8, 1)][i / 3], .9, 0, .5, 9)])
	# 左右の操作盤
	var r := RandomNumberGenerator.new(); r.seed = 7
	var lamps := [T.mat(Color(1, .55, .1), 1.4, 0, .5, 9), T.mat(Color(.3, 1, .45), 1.1, 0, .5, 9), T.mat(Color(1, .2, .15), 1.2, 0, .5, 9), T.mat(Color(.85, .9, 1), .7, 0, .5, 9)]
	for s in [-1, 1]:
		o.append_array([B.call(.36, .3, .94, V.call(s * .96, -.66, -.25), pan), B.call(.38, .02, .96, V.call(s * .96, -.505, -.25), dark), B.call(.025, .04, .96, V.call(s * .775, -.495, -.25), edge), B.call(.05, .9, 1.7, V.call(s * 1.18, -.75, -.3), pan, Vector3(0, 0, s * -.1))])
		for i in 9:
			for j in 4:
				if i < 3 and j < 2: continue   # 操縦桿・スロットルの場所
				var pos := Vector3(s * (.83 + j * .075), -.49, -.68 + i * .085)
				if r.randf() < .16: continue
				if r.randf() < .35:  # トグルスイッチ
					o.append_array([[Planet.cyl(.011, .013, .012, 10), Transform3D(Basis(), pos), edge], Fauna._bone(pos, pos + Vector3(0, .038, .016 * (1 if r.randf() < .5 else -1)), .0045, .007, edge)])
				elif r.randf() < .3: o.append([Planet.cyl(.018, .021, .028, 14), Transform3D(Basis(), pos + Vector3(0, .01, 0)), rub])
				else: o.append([_box(.042, .016, .03), Transform3D(Basis(), pos), lamps[r.randi() % 4] if r.randf() < .5 else rub])
		# 風防の柱
		o.append_array(tube.call([V.call(s * 1.08, -.5, -.6), V.call(s * 1.02, -.18, -1.12), V.call(s * .8, .42, -1.02), V.call(s * .52, .74, -.8), V.call(0, .84, -.74)], .032, frame))
		o.append_array(tube.call([V.call(s * 1.1, -.3, .5), V.call(s * 1.12, -.26, -.5), V.call(s * 1.02, -.18, -1.12)], .036, frame))
		o.append_array(tube.call([V.call(s * .52, .74, -.8), V.call(s * .55, .8, .4)], .026, frame))
		for i in 6: o.append(Fauna._e(.01, .01, .01, s * lerpf(1.0, .8, i / 5.0) - s * .027, lerpf(-.14, .4, i / 5.0), lerpf(-1.09, -.99, i / 5.0), edge))
		o.append(Fauna._bone(V.call(s * .9, -.42, -.98), V.call(s * .97, -.2, -1.1), .02, .02, rub))
	o.append_array(tube.call([V.call(-1.02, -.18, -1.12), V.call(-.55, -.23, -1.34), V.call(0, -.245, -1.4), V.call(.55, -.23, -1.34), V.call(1.02, -.18, -1.12)], .028, frame))
	# 機首
	var fwd := Basis(Vector3.RIGHT, -PI / 2)
	o.append_array([[Planet.cyl(.16, .95, 4.6, 32), Transform3D(fwd.scaled(Vector3(1, .6, 1)), Vector3(0, -.95, -3.6)), hullm], [Planet.cyl(.02, .16, .7, 20), Transform3D(fwd.scaled(Vector3(1, .6, 1)), Vector3(0, -.95, -6.2)), trim], Fauna._bone(V.call(0, -.95, -6.4), V.call(0, -.95, -7.3), .02, .006, edge),
		B.call(.16, .03, 2.2, V.call(0, -.45, -3.3), dark, Vector3(-.125, 0, 0))])
	for s in [-1, 1]: o.append(B.call(.05, .02, 2.6, V.call(s * .42, -.6, -3.2), trim, Vector3(-.105, s * .13, 0)))
	_add(self, o)
	# 操縦桿とスロットル。手袋の手ごと動かす
	stick.position = Vector3(.83, -.5, -.67); add_child(stick)
	throttle.position = Vector3(-.83, -.49, -.66); add_child(throttle)
	_add(stick, [Fauna._bone(Vector3(0, -.1, 0), Vector3(0, .1, 0), .02, .017, edge), Fauna._e(.05, .035, .05, 0, -.03, 0, rub), Fauna._bone(Vector3(0, .07, 0), Vector3(0, .24, -.02), .024, .027, rub), Fauna._e(.032, .022, .034, 0, .25, -.022, rub), [_box(.014, .012, .012), Transform3D(Basis(), Vector3(0, .275, -.02)), lamps[2]]] + _hand(1, glove, suit, edge))
	_add(throttle, [Fauna._bone(Vector3(0, -.12, 0), Vector3(0, .12, 0), .016, .016, edge), Fauna._bone(Vector3(-.05, .15, 0), Vector3(.06, .15, 0), .03, .03, rub), [_box(.018, .012, .014), Transform3D(Basis(), Vector3(.03, .182, -.01)), lamps[0]]] + _hand(-1, glove, suit, edge))
	# 画面
	for s in [-1, 0, 1]:
		var q := QuadMesh.new(); q.size = Vector2(.57, .31)
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_texture = vp.get_texture(); m.albedo_color = Color(1.15, 1.15, 1.15)
		m.uv1_scale = Vector3(1 / 3.0, 1, 1); m.uv1_offset = Vector3((s + 1) / 3.0, 0, 0)
		q.material = m
		var mi := MeshInstance3D.new()
		mi.mesh = q; mi.transform = _panel(s) * Transform3D(Basis(), Vector3(0, 0, .002)); mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
	var li := OmniLight3D.new()
	li.position = Vector3(0, .25, -.25); li.omni_range = 2.6; li.light_energy = 1.1; li.light_color = Color(.85, .93, 1); li.light_specular = .2
	add_child(li)

static func _box(w: float, h: float, d: float) -> BoxMesh:
	var b := BoxMesh.new(); b.size = Vector3(w, h, d); return b

func _add(to: Node3D, parts: Array) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = Planet.merge(parts)
	to.add_child(mi)

static func _panel(s: int) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, -s * .42) * Basis(Vector3.RIGHT, -.42), Vector3(s * .615, -.475, -1.03 + absf(s) * .135))

# 握った手と前腕(手首は手前の外側へ)
static func _hand(s: int, glove: Material, suit: Material, ring: Material) -> Array:
	var w := Vector3(s * .06, .10, .10)
	var o := [Fauna._e(.045, .055, .05, s * .025, .15, .025, glove), Fauna._bone(Vector3(s * .03, .15, .04), w, .038, .036, glove), Fauna._bone(w, w + Vector3(s * .02, -.014, .035), .047, .047, ring), Fauna._bone(w + Vector3(s * .02, -.014, .035), w + Vector3(s * .2, -.2, .5), .05, .075, suit)]
	for i in 4:
		var y := .195 - i * .027
		o.append_array([Fauna._bone(Vector3(s * .04, y, 0), Vector3(s * .012, y - .004, -.043), .015, .014, glove), Fauna._bone(Vector3(s * .012, y - .004, -.043), Vector3(-s * .03, y - .006, -.03), .014, .012, glove)])
	o.append(Fauna._bone(Vector3(-s * .01, .17, .04), Vector3(-s * .035, .215, .0), .015, .013, glove))
	return o

func tick(dt: float) -> void:
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if visible else SubViewport.UPDATE_DISABLED
	if not visible: return
	var k := 1 - exp(-10 * dt)
	var roll := float(g.key(KEY_A)) - float(g.key(KEY_D))
	stick.rotation = stick.rotation.lerp(Vector3(g.turn.y * -.16, 0, g.turn.x * -.14 + roll * .22), k)
	throttle.rotation.x = lerpf(throttle.rotation.x, .3 - clampf(g.speed / 260, -.2, 1) * .45 - float(g.key(KEY_SHIFT)) * .2, k)
	ui.queue_redraw()

# --- 計器の描画(1500x340 を3面に分けて使う) ---
func _t(p: Vector2, s: String, size: int, col := CY) -> void:
	ui.draw_string(g.hud.font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)
func _tc(p: Vector2, s: String, size: int, col := CY) -> void:
	_t(p - Vector2(g.hud.font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x / 2, 0), s, size, col)

func _draw_ui() -> void:
	ui.draw_rect(Rect2(0, 0, 1500, 340), Color(.008, .02, .03))
	for i in 3: ui.draw_rect(Rect2(i * 500 + 8, 8, 484, 324), Color(CY, .25), false, 2)
	var dim := Color(CY, .5)
	var ship: Node3D = g.ship
	var up := Vector3.UP
	var land: bool = g.near != null and g.near.landable and g.alt < 2500
	if land: up = (ship.position - g.near.position).normalized()
	# 左: 水平儀と速度・高度
	var c := Vector2(250, 172)
	var pit := asin(clampf(-ship.basis.z.dot(up), -1, 1)); var rol := atan2(ship.basis.x.dot(up), ship.basis.y.dot(up))
	var across := Vector2(cos(rol), sin(rol)); var down := Vector2(-across.y, across.x)
	const RR := 112.0
	var off := clampf(pit * 170, -RR + 2, RR - 2)
	var ground := PackedVector2Array(); var half := acos(clampf(off / RR, -1, 1))
	for i in 25:
		var a := lerpf(-half, half, i / 24.0)
		ground.append(c + down * cos(a) * RR + across * sin(a) * RR)
	ui.draw_circle(c, RR, Color(.03, .2, .36)); ui.draw_colored_polygon(ground, Color(.27, .17, .07))
	for i in range(-3, 4):
		var y := pit * 170 + i * 34
		var w := 60.0 if i == 0 else 26.0
		if absf(y) < 92: ui.draw_line(c + down * y - across * w, c + down * y + across * w, Color(1, 1, 1, .8), 2, true)
	ui.draw_arc(c, RR, 0, TAU, 64, CY, 3, true)
	ui.draw_polyline(PackedVector2Array([c + Vector2(-48, 0), c + Vector2(-16, 0), c + Vector2(0, 13), c + Vector2(16, 0), c + Vector2(48, 0)]), Color(1, .75, .2), 5, true)
	_t(Vector2(24, 44), "速度", 20, dim); _t(Vector2(24, 84), "%d" % g.speed, 38, Color.WHITE); _t(Vector2(24, 108), "m/s", 18, dim)
	_t(Vector2(390, 44), "高度", 20, dim); _t(Vector2(390, 84), "%d" % g.alt if g.alt < 1000 else ("%.1f" % (g.alt / 1000) if g.alt < 1e6 else "---"), 34, Color.WHITE); _t(Vector2(390, 108), "m" if g.alt < 1000 else "km", 18, dim)
	for i in 14: ui.draw_rect(Rect2(28, 305 - i * 13, 46, 9), (Color(1, .5, .15) if i > 10 else CY) if g.speed / 9000.0 > pow(i / 14.0, 2.2) and g.speed > 2 else Color(CY, .12))
	# 中央: レーダー(上が前方)
	c = Vector2(750, 176)
	for i in 3: ui.draw_arc(c, 45.0 * (i + 1), 0, TAU, 48, Color(CY, .3), 1.5, true)
	for i in 4: ui.draw_line(c, c + Vector2.from_angle(i * PI / 2) * 135, Color(CY, .2), 1)
	var sw := Time.get_ticks_msec() * .0022
	for i in 14: ui.draw_line(c, c + Vector2.from_angle(sw - i * .035) * 135, Color(.3, 1, .7, .3 - i * .02), 3)
	ui.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -11), c + Vector2(8, 8), c + Vector2(-8, 8)]), Color.WHITE)
	var blip := func(pos: Vector3, col: Color, size: float) -> Vector2:
		var l: Vector3 = ship.basis.inverse() * (pos - ship.position)
		var q := c + Vector2(l.x, l.z).normalized() * 135 * clampf(log(1 + l.length() / 60) / log(1 + 2e5 / 60), .1, 1)
		ui.draw_circle(q, size, col)
		return q
	for p in g.planets:
		var relic: bool = p.d.get("ruin", false) and not g.relic_id(p) in g.relics
		blip.call(p.position, Color(1, .76, .35) if relic else Color(.45, .7, 1), 7.0)
	for e in g.enemies: blip.call(e.n.position, Color(1, .25, .2), 8.0)
	_t(Vector2(524, 44), "航法", 20, dim)
	if g.near: _tc(Vector2(750, 36), g.near.d.name, 24, Color.WHITE)
	if not g.enemies.is_empty() and fmod(Time.get_ticks_msec() * .001, .6) < .35: _tc(Vector2(750, 326), "敵機接近", 26, Color(1, .3, .2))
	# 右: 船体と積み荷
	var hk: float = g.hull / g.max_hull()
	var hc := Color(.4, 1, .6) if hk > .35 else Color(1, .3, .2)
	_t(Vector2(1024, 44), "船体", 20, dim); _t(Vector2(1370, 48), "%d%%" % ceil(hk * 100), 32, hc)
	for i in 20: ui.draw_rect(Rect2(1024 + i * 22.5, 62, 17, 24), hc if hk * 20 > i else Color(CY, .12))
	_t(Vector2(1024, 134), "クリスタル", 20, dim); _t(Vector2(1024, 176), "◆ %d" % g.crystals, 38, Color.WHITE)
	_t(Vector2(1250, 134), "航続距離", 20, dim); _t(Vector2(1250, 176), "%d 光年" % g.jump_range(), 32, Color.WHITE)
	_t(Vector2(1024, 226), "現在地", 20, dim); _t(Vector2(1024, 262), g.systems[g.sys_id].name, 28, Color.WHITE)
	_t(Vector2(1250, 226), "刻印", 20, dim); _t(Vector2(1250, 262), "%d / %d" % [mini(g.relics.size(), Galaxy.RELICS), Galaxy.RELICS], 28, Color(1, .76, .35))
	var st := "船体温度 上昇" if g.overheat else ("着陸可能" if g.prompt().begins_with("[F]") else ("大気圏内" if land and g.alt < 900 else "巡航中"))
	ui.draw_rect(Rect2(1024, 282, 450, 36), Color(1, .3, .15, .35) if g.overheat else Color(CY, .14)); _tc(Vector2(1249, 309), st, 24, Color.WHITE)
