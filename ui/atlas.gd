class_name Atlas extends Control
# 行き先を選ぶ世界地図。指した所へ、すぐに移る (core/travel.gd)。開いている間は世界が止まる
# 絵は、地面を作る同じ資料 (Planet の高さと、湿り気と、地面の色) から、始まったあとに裏の糸で少しずつ作る。陸や場所が変われば、ひとりでに変わる
enum Kind { CITY, RUIN, CAVE, SITE }
const WIDE := 512; const TALL := 256   # 絵の大きさ
const ROUGH := 8                       # はじめは、この幅ごとの粗い絵。すぐ開いても、白紙にはならない
const DEEP := Color(.045, .075, .15)  # 海と、地図の下
const INK: Array[Color] = [Color(1, .9, .96), Color(.97, .99, 1), Color(.97, .99, 1), Color(.9, 1, .93)]
var g: Game
var marks: Array = []        # [種類, 名, 向き, 街・遺構・空洞・遺産]
var at := Vector2.ZERO       # 指している所
var pick := -1               # 吸い付いた印。-1 なら、印のない所
var aimed := false           # 開いてから、行き先を指したか
var _map := TextureRect.new(); var _names := Control.new(); var _hand := Control.new()
var _held := false           # マウスを捕まえたまま開いたか
var _land := []; var _rest := 0.0; var _ring := Vector2.ZERO   # 実際に立つ所と向き / 指が止まってからの秒 / 選ぶ輪のいまの場所
var _spots := []; var _tags := []   # 印の画面の場所 / 名の場所 (入らなければ INF)。大きさが変わった時だけ決め直す

func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS; visible = false; mouse_filter = MOUSE_FILTER_IGNORE; set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var under := ColorRect.new(); under.color = DEEP
	var mat := ShaderMaterial.new(); mat.shader = load("res://shaders/atlas.gdshader"); mat.set_shader_parameter("size", Vector2(WIDE, TALL)); mat.set_shader_parameter("deep", Vector3(DEEP.r, DEEP.g, DEEP.b))
	_map.material = mat; _map.texture = PlaceholderTexture2D.new(); _map.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	for n: Control in [under, _map, _names, _hand]: add_child(n); n.mouse_filter = MOUSE_FILTER_IGNORE; n.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_names.draw.connect(_draw_names); _hand.draw.connect(_draw_hand)

# --- 絵 ---
var _tone := PackedByteArray(); var _high := PackedFloat32Array()
var _row := 0; var _step := ROUGH; var _job := -1
func _exit_tree() -> void: if _job >= 0: WorkerThreadPool.wait_for_task_completion(_job); _job = -1
# 一コマに一段だけ頼む。地面を作っている間は待つ。裏の糸は少ないので、ふさがない
func _process(_dt: float) -> void:
	if visible: _steer(_dt)
	if _step == 0 or g.near == null: return
	if _job >= 0:
		if not WorkerThreadPool.is_task_completed(_job): return
		WorkerThreadPool.wait_for_task_completion(_job); _job = -1; _row += _step
		if _row >= TALL: _row = 0; _step = 1 if _step > 1 else 0; _show_land(); _ask(); return
	if not g.near.settled() and not visible: return
	if _tone.is_empty(): _tone.resize(WIDE * TALL * 3); _high.resize(WIDE * TALL)
	_job = WorkerThreadPool.add_task(_paint.bind(g.near, _row, _step))

# 地図の描き方を、開く前に、ブラウザの裏で組み立てさせておく (core/prewarm.gd と同じ印)。頼まないと、初めて開く時に 0.5 秒止まる
func _ask() -> void:
	if _step == 0 or not Prewarm.able(): return
	var dot := ColorRect.new(); dot.size = Vector2.ONE; var sh := Shader.new(); var mat: ShaderMaterial = _map.material.duplicate(); sh.code = mat.shader.code.replace("shader_type canvas_item;", "shader_type canvas_item;\nconst int AHEAD=0;"); mat.shader = sh; dot.material = mat
	g.hud.add_child(dot); for i in 2: await get_tree().process_frame
	dot.queue_free()

func _show_land() -> void:
	var tall := Image.create_from_data(WIDE, TALL, false, Image.FORMAT_RF, _high.to_byte_array()); tall.convert(Image.FORMAT_RH); var mat: ShaderMaterial = _map.material
	mat.set_shader_parameter("land", ImageTexture.create_from_image(Image.create_from_data(WIDE, TALL, false, Image.FORMAT_RGB8, _tone))); mat.set_shader_parameter("tall", ImageTexture.create_from_image(tall))
	if _step == 0: _tone = PackedByteArray(); _high = PackedFloat32Array()

# 裏の糸で走る。演算の両側の型を決めておく (tests/typed.gd)
func _paint(p: Planet, row: int, step: int) -> void:
	for x in range(0, WIDE, step):
		var mid := (step - 1) * .5; var d := Planet.latlon(90 - (row + mid + .5) * 180.0 / TALL, (x + mid + .5) * 360.0 / WIDE - 180); var h := p.natural_height(d); var col := tone(p, d, h)
		for j in step: for i in step:
			var k := (row + j) * WIDE + x + i; _high[k] = h - p.sea; _tone[k * 3] = col.r8; _tone[k * 3 + 1] = col.g8; _tone[k * 3 + 2] = col.b8
# 遠くから見た地面の色。境目は shaders/terrain.gdshader と同じで、色は落ち着かせる
static func tone(p: Planet, d: Vector3, h: float) -> Color:
	var sand: Color = p.body.cols[0]; var green: Color = p.body.cols[1]; var white: Color = p.body.cols[2]; var stone: Color = p.body.cols[3]
	var t := h / p.amp; var low := p.lowness(h); var side := d.cross(Vector3(.3, .8, .5)).normalized(); var wet := 0.0; for i in 7: wet += p.moisture((d + side.rotated(d, i * 2.4) * i * 22 / p.R).normalized(), low) / 7   # 木立のむらは、ならして見る
	var lat := absf(d.y)
	var col := sand.lerp(green.lerp(sand, .34), maxf(smoothstep(.02, .14, t), smoothstep(-.42, -.12, wet) * .9))
	col = col.lerp(green * Color(.78, .98, .82), smoothstep(-.1, .14, wet) * .8)   # 森
	var img := Planet.detail_img; var n := Vector2i(int(fposmod(d.x * p.R * .00021, 1.0) * img.get_width()), int(fposmod(d.z * p.R * .00021, 1.0) * img.get_height()))
	var dry := smoothstep(.2, .3, lat) * smoothstep(.56, .46, lat) * smoothstep(.44, .56, img.get_pixelv(n).r)
	col = col.lerp(sand * Color(1, .86, .68), dry * smoothstep(.7, .4, t))   # 砂漠
	col = col.lerp(sand * Color(1, .86, .68), smoothstep(-.6, -.9, wet))   # 砂丘に近い、草の絶えた地
	col = col.lerp(stone.lerp(sand, .2), smoothstep(.34, .55, t))\
		.lerp(white * .86, maxf(smoothstep(.55, .8, t), smoothstep(.86, .93, lat)))
	return col.lerp(Color(.5, .5, .5) * col.get_luminance() * 2, .12)

# --- 開く、閉じる、決める ---
func open() -> void:
	if g.near == null or g.hud.menu.visible: return
	var p := g.near; marks.clear(); _held = Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	for c in p.cities: marks.append([Kind.CITY, c.title, c.center, c])
	for c in p.caves: if c.node.get_meta("name"): marks.append([Kind.CAVE, c.node.get_meta("name"), c.mouth.normalized(), c])   # 中にいる物は明かさず、外の遺産の名で出す。名のない物は、ほかの入口の奥の別世界
	for n in p.ruins: marks.append([Kind.RUIN, "古代遺構", n.position.normalized(), n])
	for n in p.wonders: if not p.caves.any(func(c: Cave) -> bool: return c.node == n): marks.append([Kind.SITE, n.get_meta("name"), n.position.normalized(), n])
	visible = true; get_tree().paused = true; aimed = false; pick = -1; _land = []; _spots.clear(); _lay(); at = _put(_here()); _snap(); _names.queue_redraw()

func close() -> void:
	visible = false; get_tree().paused = false
	for a in ["jump", "interact", "fire"]: Input.action_release(a)   # 決めた指やボタンで、着いた途端に跳ばないように
	g.held = Input.mouse_mode == Input.MOUSE_MODE_CAPTURED

func go() -> void: var to := _land if _land else _aim(); var who: String = marks[pick][1] if pick >= 0 else ""; close(); g.travel.go(g.near, to, who)
# 指している所の、立つ所と向き
func _aim() -> Array:
	var p := g.near; if pick < 0: return Travel.spot(p, _dir(at))
	var it: Variant = marks[pick][3]
	match marks[pick][0]:
		Kind.CITY: return Travel.city(p, it)
		Kind.RUIN: return Travel.ruin(p, it)
		Kind.CAVE: return Travel.cave(p, it)
	return Travel.site(p, it, g.star.position - p.position)

func _here() -> Vector3: return ((g.walker.pos if g.on_foot() else g.bird.position) - g.near.position).normalized()

# --- 指す ---
func _rect() -> Rect2: var w := minf(size.x * .97, (size.y - 96) * 2); return Rect2(Vector2((size.x - w) / 2, (size.y - 60 - w / 2) / 2), Vector2(w, w / 2))
func _put(d: Vector3) -> Vector2: var r := _rect(); return r.position + Vector2(atan2(-d.z, d.x) / TAU + .5, .5 - asin(clampf(d.y, -1, 1)) / PI) * r.size
func _dir(q: Vector2) -> Vector3: var r := _rect(); var u := (q - r.position) / r.size; return Planet.latlon(90 - clampf(u.y, 0, 1) * 180, clampf(u.x, 0, 1) * 360 - 180)
# いちばん近い印に吸い付く。近くに印がなければ、その場所
func _snap() -> void:
	var r := _rect(); var was := pick; at = at.clamp(r.position, r.end); pick = -1; var best := 46.0 if Controls.touch else 20.0
	for i in _spots.size(): var far := at.distance_to(_spots[i]); if far < best: best = far; pick = i
	if pick < 0 or pick != was: _land = []; _rest = 0
	_ring = _spots[pick] if pick >= 0 else at; _hand.queue_redraw(); _names.queue_redraw()
func _steer(dt: float) -> void:
	if _held and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and OS.has_feature("web"): close(); return   # ブラウザの ESC は、マウスを放すだけ
	if _rect() != Rect2(_map.position, _map.size): _spots.clear(); _lay(); _names.queue_redraw(); _snap()
	var by := Controls.move() * Vector2(1, -1)
	if by: aimed = true; at += by * by.length() * size.y * (.35 if pick >= 0 else .8) * dt; _snap()   # 印の上では、ゆっくり
	_rest += dt
	if _rest < .12 or not aimed: return
	if _land.is_empty(): _land = _aim(); g.travel.ready(g.near, _land)   # 指が止まったら、立つ所を決めて、地面を先に作り始める。海では、いちばん近い岸へ、輪が寄っていく
	if g.ahead: g.ahead.soon(g.cam, g.near, g.near.position + _land[0])   # そこで見える物の描き方も、先に頼んでおく
	if pick >= 0: return
	var to := _put(_land[0].normalized()); if _ring.distance_to(to) > .2: _ring = _ring.lerp(to, 1 - exp(-dt * 9)); _hand.queue_redraw()
# 指で触る小さな画面では、印も名も大きく
func _z() -> float: return 1.3 if Controls.touch else 1.1
func _fs() -> int: return 20 if Controls.touch else 18
func _go_button() -> Rect2: return Rect2(size.x / 2 - 80, size.y - 62, 160, 50)
func _shut_button() -> Vector2: return Vector2(size.x - 60, 60)

func _input(ev: InputEvent) -> void:
	if not visible: return
	Controls.watch(ev); get_viewport().set_input_as_handled()
	if ev is InputEventScreenTouch or ev is InputEventScreenDrag:
		var down: bool = ev is InputEventScreenTouch and ev.pressed
		if down and ev.position.distance_to(_shut_button()) < 50: close()
		elif down and aimed and _go_button().grow(8).has_point(ev.position): go()
		elif (down or ev is InputEventScreenDrag and aimed) and _rect().grow(30).has_point(ev.position) and not _go_button().has_point(ev.position): aimed = true; at = ev.position; _snap()
	elif ev is InputEventMouse and (ev.device == InputEvent.DEVICE_ID_EMULATION or Controls.touch): return   # 指に続いて届く、まねのマウス
	elif ev is InputEventMouseMotion: aimed = true; at = at + ev.screen_relative / get_tree().root.content_scale_factor if _held else ev.position; _snap()
	elif ev.is_action_pressed("map") or ev.is_action_pressed("pause") or ev.is_action_pressed("ui_cancel"): close()
	elif ev.is_action_pressed("fire") or ev.is_action_pressed("jump") or ev.is_action_pressed("interact") or ev.is_action_pressed("ui_accept"): go()

# --- 描く ---
func _lay() -> void:
	var r := _rect(); _map.position = r.position; _map.size = r.size
	for m: Array in marks: _spots.append(_put(m[2]))
	var boxes := _spots.map(func(q: Vector2) -> Rect2: return Rect2(q - Vector2(9, 9) * _z(), Vector2(18, 18) * _z())); boxes.append(Rect2(_shut_button() - Vector2(45, 45), Vector2(90, 90))); boxes.append(Rect2(_me() - Vector2(10, 10) * _z(), Vector2(20, 20) * _z())); var least := INF
	var order := range(marks.size()); var doors := order.filter(func(i: int) -> bool: return marks[i][0] == Kind.CAVE)   # 入口の名を、いつもいちばん先に置く。ほかは、入らない名があれば先にして、やり直す
	for again in 12:
		order = doors + order.filter(func(i: int) -> bool: return not i in doors); var used := boxes.duplicate(); var tags := marks.map(func(_m: Array) -> Vector2: return Vector2.INF); var lost := order.filter(func(i: int) -> bool: return not _tag(i, used, tags))
		if lost.size() < least: least = lost.size(); _tags = tags
		if lost.is_empty(): break
		order = lost + order.filter(func(i: int) -> bool: return not i in lost)
func _tag(i: int, used: Array, tags: Array) -> bool:
	var z := _z(); var w: float = g.hud.width(marks[i][1], _fs()); var q: Vector2 = _spots[i]
	for o: Vector2 in [Vector2(12 * z, 5 * z), Vector2(-12 * z - w, 5 * z), Vector2(-w / 2, 25 * z), Vector2(-w / 2, -15 * z), Vector2(7, 25 * z), Vector2(7, -15 * z), Vector2(-7 - w, 25 * z), Vector2(-7 - w, -15 * z), Vector2(12 * z, 15 * z), Vector2(12 * z, -5 * z), Vector2(-12 * z - w, 15 * z), Vector2(-12 * z - w, -5 * z)]:
		var box := Rect2(q + o - Vector2(2, 15 * z), Vector2(w + 4, 20 * z))
		if Rect2(Vector2(4, 0), size - Vector2(8, 0)).encloses(box) and not used.any(func(u: Rect2) -> bool: return u.intersects(box)): used.append(box); tags[i] = q + o; return true
	return false

# 自分の印の場所: 下の印を隠さないように、少し脇へ寄せる
func _me() -> Vector2:
	var me := _put(_here())
	for again in 3: for q: Vector2 in _spots: if q.distance_to(me) < 17 * _z(): me = q + ((me - q).normalized() if me.distance_to(q) > .5 else Vector2.DOWN) * 17.5 * _z()
	return me
func _big() -> Rect2:   # 選んだ印の、大きな名の場所。上、下、右、左のうち、ほかの印をいちばん隠さない側
	var q: Vector2 = _spots[pick]; var w: float = g.hud.width(marks[pick][1], 22) + 24; var best := Rect2(); var least := INF; var all := _spots + [_me()]; var room := Rect2(6, 6, size.x - 12, size.y - 76)
	for o: Vector2 in [Vector2(-w / 2, -56), Vector2(-w / 2, 24), Vector2(26, -16), Vector2(-26 - w, -16)]:
		var b := Rect2(q + o, Vector2(w, 32)); b.position.x = clampf(b.position.x, room.position.x, room.end.x - w) if absf(o.y) > 20 else b.position.x
		var hid := float(all.filter(func(m: Vector2) -> bool: return b.grow(4).has_point(m)).size()) + (0 if room.encloses(b) else 100); if hid < least: least = hid; best = b
	return best
# 砂色や雪の上でも同じ濃さで読めるように、暗く縁取る。画素の途中に置くと、字も縁もにじんで薄くなるので、画素に合わせる。細い線が灰色に見えないように、字は二度重ねる
func _tell(q: Vector2, who: String, col: Color) -> void:
	var s := _names.get_viewport_transform().get_scale(); q = (q * s).round() / s
	_names.draw_string_outline(g.hud.font, q, who, HORIZONTAL_ALIGNMENT_LEFT, -1, _fs(), 8, DEEP); _names.draw_string(g.hud.font, q, who, HORIZONTAL_ALIGNMENT_LEFT, -1, _fs(), col); g.hud.text(_names, q, who, _fs(), col, false, -1, false)
func _draw_names() -> void:
	var big := _big() if pick >= 0 and (aimed or not Controls.touch) else Rect2()   # 大きな名に重なる小さい名は、その間だけ出さない
	var z := _z()
	for i in marks.size():
		var q: Vector2 = _spots[i]; var col: Color = INK[marks[i][0]]
		match marks[i][0]:
			Kind.CITY: Hud.ring(_names, q, 5 * z, col, 1.8, 24); Hud.disc(_names, q, 1.8 * z, col)
			Kind.SITE: Hud.ring(_names, q, 5.5 * z, Color(DEEP, .6), 3.5, 4); Hud.ring(_names, q, 5.5 * z, col, 1.5, 4)
			_:   # 入口: 洞窟の口の形
				var arch := PackedVector2Array([Vector2(-5.5, 6.5)]); for k in 13: arch.append(Vector2(0, -.5) + Vector2.from_angle(PI + k * PI / 12) * 5.5)
				arch.append(Vector2(5.5, 6.5)); arch = Transform2D(0, Vector2(z, z), 0, q) * arch; _names.draw_colored_polygon(arch, Color(DEEP, .75))
				for w: float in [5.0, 2.2]: _names.draw_polyline(arch, Color(DEEP, .6) if w > 3 else Color.WHITE, w * z, true)
		if _tags[i] != Vector2.INF and not (big.has_area() and (i == pick or big.intersects(Rect2(_tags[i] - Vector2(2, 15 * z), Vector2(g.hud.width(marks[i][1], _fs()) + 4, 20 * z))))): _tell(_tags[i], marks[i][1], col)
	if not Controls.touch: g.hud.text(_names, Vector2(size.x / 2, size.y - 24), "左スティック 選ぶ ・ %s 移る ・ %s 閉じる" % (["×", "○"] if Controls.sony else ["A", "B"]) if Controls.pad else "クリックした所へ移る ・ M 閉じる", 16, Color(1, 1, 1, .7), true)
	else: var c := _shut_button(); Hud.disc(_names, c, 42, Color(1, 1, 1, .1)); Hud.ring(_names, c, 42, Color(1, 1, 1, .45), 2); g.hud.text(_names, c + Vector2(0, 11), "×", 31, Color(1, 1, 1, .85), true)

func _draw_hand() -> void:
	var d := _here(); var face: Vector3 = g.walker.facing if g.on_foot() else -g.bird.basis.z; var on := (_put((d + face.slide(d).normalized() * .02).normalized()) - _put(d)).normalized() * 9 * _z(); var side := on.orthogonal() * .72; var me := _me()
	var dart := PackedVector2Array([me + on, me - on * .8 + side, me - on * .35, me - on * .8 - side, me + on]); _hand.draw_polyline(dart, Color(DEEP, .8), 4, true); _hand.draw_colored_polygon(dart.slice(0, 4), Color.WHITE); _hand.draw_polyline(dart, Color.WHITE, 1, true)   # 自分: 向きの分かる矢じり
	if Controls.touch and not aimed: g.hud.text(_hand, Vector2(size.x / 2, size.y - 30), "行きたい所に触れる", 17, Color(1, 1, 1, .75), true); return
	Hud.ring(_hand, _ring, 18 * _z(), Color.WHITE, 2.2)
	if pick >= 0:
		var b := _big(); _hand.draw_rect(b, Color(DEEP, .85)); g.hud.text(_hand, b.position + Vector2(b.size.x / 2, 23), marks[pick][1], 22, Color.WHITE, true)
	else: Hud.disc(_hand, at, 2.5, Color.WHITE)
	if Controls.touch: var b := _go_button(); _hand.draw_style_box(_pill(), b); g.hud.text(_hand, b.get_center() + Vector2(0, 8), "ここへ", 22, Color.WHITE, true)
	elif not Controls.pad: _hand.draw_mesh(Hud._shape(0, 1, 3), null, Transform2D(Vector2(6, 4), Vector2(-5, 8), at + Vector2(4, 8)), Color.WHITE)
static var _box: StyleBoxFlat
static func _pill() -> StyleBoxFlat:
	if _box == null: _box = StyleBoxFlat.new(); _box.bg_color = Color(1, 1, 1, .16); _box.border_color = Color(1, 1, 1, .8); _box.set_border_width_all(2); _box.set_corner_radius_all(25)
	return _box
