class_name Cockpit extends Node3D
# 操縦席。原点がパイロットの目、正面が -Z。計器は SubViewport に描く。動く物だけを毎コマ、動かない線は一度だけ (わけは hud.gd の fresh)。
const EYE := Vector3(0, 1.0, -1.4)   # 船体座標での目の位置
const CY := Color(.45, .9, 1)
var g: Game
var vp := SubViewport.new()
var ui := Control.new()
var under := Control.new()   # 計器の、動かない物。下に敷く分と、上に重ねる分
var over := Control.new()
var stick := Node3D.new()
var throttle := Node3D.new()

func _ready() -> void:
	position = EYE
	vp.size = Vector2i(1500, 340); vp.disable_3d = true
	ui.draw.connect(_draw_ui); under.draw.connect(_draw_under); over.draw.connect(_draw_over)
	for n in [under, ui, over]: n.size = vp.size; vp.add_child(n)
	add_child(vp)
	var T := Themes
	var dark := T.mat(Color(.07, .075, .085), 0, 0, .7, 9)
	var edge := T.mat(Color(.5, .5, .52), 0, .9, .28, 8)
	var hullm := T.mat(Color(.3, .31, .34), 0, .1, .6, 9)   # 外から見た機体と同じ色。白いと日なたで飛ぶ
	var suit := T.mat(Color(.78, .78, .76), 0, 0, .9, 5); var glove := T.mat(Color(.09, .09, .1), 0, 0, .7, 5); var rub := T.mat(Color(.03, .03, .035), 0, 0, .6, 9)
	var V := func(x: float, y: float, z: float) -> Vector3: return Vector3(x, y, z)
	var B := func(w: float, h: float, d: float, pos: Vector3, m: Material, rot := Vector3.ZERO) -> Array:
		var bm := BoxMesh.new(); bm.size = Vector3(w, h, d)
		return [bm, Transform3D(Basis.from_euler(rot), pos), m]
	var tube := func(pts: Array, r: float, m: Material) -> Array:
		var o := []
		for i in pts.size() - 1: o.append_array([Shape.bone(pts[i], pts[i + 1], r, r, m), Shape.blob(r, r, r, pts[i + 1].x, pts[i + 1].y, pts[i + 1].z, m)])
		return o
	var o := []
	# 計器盤: 縁も鋲もボタンもない、画面だけの黒い板
	for s in [-1, 0, 1]:
		var q: Array = B.call(.62, .36, .04, V.call(0, 0, -.03), dark); o.append([q[0], _panel(s) * q[1], q[2]])
	var lamps := [T.mat(Color(1, .55, .1), 1.4, 0, .5, 9), T.mat(Color(.3, 1, .45), 1.1, 0, .5, 9), T.mat(Color(1, .2, .15), 1.2, 0, .5, 9), T.mat(Color(.85, .9, 1), .7, 0, .5, 9)]
	# 左右は何も載せない低い台と壁、足元の床だけ。風防に柱はない
	for s in [-1, 1]: o.append_array([B.call(.36, .3, .94, V.call(s * .96, -.66, -.25), dark), B.call(.05, .36, 1.9, V.call(s * 1.18, -.69, -.4), dark)])
	o.append(B.call(2.4, .06, 2.2, V.call(0, -.84, -.4), dark))
	o.append(B.call(2.3, .5, .06, V.call(0, -.66, -1.24), dark))   # 画面のすき間から機首が見えないよう、奥をふさぐ
	# 機首: 外から見た形と同じ、白くなめらかな卵形
	o.append([Shape.ball(1, 2, 48), Transform3D(Basis().scaled(Vector3(1.2, .9, 3.0)), Vector3(0, -1.55, -3.0)), hullm])
	_add(self, o)
	# 操縦桿とスロットル。手袋の手ごと動かす
	stick.position = Vector3(.83, -.5, -.67); add_child(stick)
	throttle.position = Vector3(-.83, -.49, -.66); add_child(throttle)
	_add(stick, [Shape.bone(Vector3(0, -.1, 0), Vector3(0, .1, 0), .02, .017, edge), Shape.blob(.05, .035, .05, 0, -.03, 0, rub), Shape.bone(Vector3(0, .07, 0), Vector3(0, .24, -.02), .024, .027, rub), Shape.blob(.032, .022, .034, 0, .25, -.022, rub), [Shape.box(.014, .012, .012), Transform3D(Basis(), Vector3(0, .275, -.02)), lamps[2]]] + _hand(1, glove, suit, edge))
	_add(throttle, [Shape.bone(Vector3(0, -.12, 0), Vector3(0, .12, 0), .016, .016, edge), Shape.bone(Vector3(-.05, .15, 0), Vector3(.06, .15, 0), .03, .03, rub), [Shape.box(.018, .012, .014), Transform3D(Basis(), Vector3(.03, .182, -.01)), lamps[0]]] + _hand(-1, glove, suit, edge))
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

func _add(to: Node3D, parts: Array) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = Shape.merge(parts)
	to.add_child(mi)

static func _panel(s: int) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, -s * .42) * Basis(Vector3.RIGHT, -.42), Vector3(s * .615, -.475, -1.03 + absf(s) * .135))

# 握った手と前腕(手首は手前の外側へ)
static func _hand(s: int, glove: Material, suit: Material, ring: Material) -> Array:
	var w := Vector3(s * .06, .10, .10)
	var o := [Shape.blob(.045, .055, .05, s * .025, .15, .025, glove), Shape.bone(Vector3(s * .03, .15, .04), w, .038, .036, glove), Shape.bone(w, w + Vector3(s * .02, -.014, .035), .047, .047, ring), Shape.bone(w + Vector3(s * .02, -.014, .035), w + Vector3(s * .2, -.2, .5), .05, .075, suit)]
	for i in 4:
		var y := .195 - i * .027
		o.append_array([Shape.bone(Vector3(s * .04, y, 0), Vector3(s * .012, y - .004, -.043), .015, .014, glove), Shape.bone(Vector3(s * .012, y - .004, -.043), Vector3(-s * .03, y - .006, -.03), .014, .012, glove)])
	o.append(Shape.bone(Vector3(-s * .01, .17, .04), Vector3(-s * .035, .215, .0), .015, .013, glove))
	return o

func tick(dt: float) -> void:
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if visible else SubViewport.UPDATE_DISABLED
	if not visible: return
	var k := 1 - exp(-10 * dt)
	var roll := -Controls.move().x
	stick.rotation = stick.rotation.lerp(Vector3(g.ship.turn.y * -.16, 0, g.ship.turn.x * -.14 + roll * .22), k)
	throttle.rotation.x = lerpf(throttle.rotation.x, .3 - clampf(g.ship.speed / 260, -.2, 1) * .45 - float(Controls.on("boost")) * .2, k)
	ui.queue_redraw()

# --- 計器の描画(1500x340 を3面に分けて使う) ---
func _t(p: Vector2, s: String, size: int, col := CY) -> void:
	if g.hud.listening: g.hud.drawn.append(s)
	ui.draw_string(g.hud.font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)
func _tc(p: Vector2, s: String, size: int, col := CY) -> void:
	_t(p - Vector2(g.hud.font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x / 2, 0), s, size, col)

const LEVEL := Vector2(250, 172)   # 水平儀の真ん中と半径
const RR := 112.0
const RADAR := Vector2(750, 176)
func _draw_under() -> void:
	under.draw_rect(Rect2(0, 0, 1500, 340), Color(.008, .02, .03))
	for i in 3: under.draw_rect(Rect2(i * 500 + 8, 8, 484, 324), Color(CY, .25), false, 2)
	under.draw_circle(LEVEL, RR, Color(.03, .2, .36))
	for i in 3: under.draw_arc(RADAR, 45.0 * (i + 1), 0, TAU, 48, Color(CY, .3), 1.5, true)
	for i in 4: under.draw_line(RADAR, RADAR + Vector2.from_angle(i * PI / 2) * 135, Color(CY, .2), 1)

func _draw_over() -> void:
	var c := LEVEL; over.draw_arc(c, RR, 0, TAU, 64, CY, 3, true)
	over.draw_polyline(PackedVector2Array([c + Vector2(-48, 0), c + Vector2(-16, 0), c + Vector2(0, 13), c + Vector2(16, 0), c + Vector2(48, 0)]), Color(1, .75, .2), 5, true)
	c = RADAR; over.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -11), c + Vector2(8, 8), c + Vector2(-8, 8)]), Color.WHITE)

func _draw_ui() -> void:
	var dim := Color(CY, .5)
	var ship := g.ship
	var up := Vector3.UP
	var land: bool = g.near != null and g.near.landable and g.alt < 2500
	if land: up = (ship.position - g.near.position).normalized()
	# 左: 水平儀と速度・高度
	var c := LEVEL
	var pit := asin(clampf(-ship.basis.z.dot(up), -1, 1)); var rol := atan2(ship.basis.x.dot(up), ship.basis.y.dot(up))
	var across := Vector2(cos(rol), sin(rol)); var down := Vector2(-across.y, across.x)
	var off := clampf(pit * 170, -RR + 2, RR - 2)
	var half := acos(clampf(off / RR, -1, 1)); var mud := Color(.27, .17, .07); var was := PackedVector2Array()
	for i in 13:   # 地面。横に切った帯を並べる
		var a := half * i / 12.0; var y := c + down * cos(a) * RR; var x := across * sin(a) * RR
		if i > 0: ui.draw_primitive(PackedVector2Array([was[0], was[1], y + x, y - x]), [mud, mud, mud, mud], [])
		was = PackedVector2Array([y - x, y + x])
	for i in range(-3, 4):
		var y := pit * 170 + i * 34
		var w := 60.0 if i == 0 else 26.0
		if absf(y) < 92: ui.draw_line(c + down * y - across * w, c + down * y + across * w, Color(1, 1, 1, .8), 2, true)
	# 速さと高さは、数字ではなく目盛りの伸びで見せる
	for q in [["速度", 28.0, Hud.speed_k(ship.speed)], ["高度", 426.0, Hud.alt_k(g.alt)]]:
		_t(Vector2(q[1] - 4, 44), q[0], 20, dim)
		for i in 18: ui.draw_rect(Rect2(q[1], 305 - i * 14, 46, 10), (Color(1, .5, .15) if i > 14 and q[0] == "速度" else CY) if q[2] > i / 18.0 else Color(CY, .12))
	# 中央: レーダー(上が前方)
	c = RADAR
	var sw := Time.get_ticks_msec() * .0022
	for i in 14: ui.draw_line(c, c + Vector2.from_angle(sw - i * .035) * 135, Color(.3, 1, .7, .3 - i * .02), 3)
	var blip := func(pos: Vector3, col: Color, size: float) -> Vector2:
		var l: Vector3 = ship.basis.inverse() * (pos - ship.position)
		var q := c + Vector2(l.x, l.z).normalized() * 135 * clampf(log(1 + l.length() / 60) / log(1 + 2e5 / 60), .1, 1)
		Hud.disc(ui, q, size, col)
		return q
	for p in g.planets:
		blip.call(p.position, Color(.45, .7, 1), 7.0)
	_t(Vector2(524, 44), "航法", 20, dim)
	if g.near: _tc(Vector2(750, 36), g.near.body.name, 24, Color.WHITE)
	# 右: いまいる所
	_t(Vector2(1024, 44), "現在地", 20, dim); _t(Vector2(1024, 90), g.progress.here().name, 36, Color.WHITE)
	var st := "着陸可能" if g.can_act() else ("大気圏内" if land and g.alt < 900 else "巡航中")
	ui.draw_rect(Rect2(1024, 282, 450, 36), Color(CY, .14)); _tc(Vector2(1249, 309), st, 24, Color.WHITE)
