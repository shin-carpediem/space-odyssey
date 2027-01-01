class_name Atlas extends Control
# 行き先を選ぶ世界地図。指した所へ、すぐに移る (core/travel.gd)。開いている間は世界が止まる
# 絵は、地面を作る同じ資料 (Planet の高さと、湿り気と、地面の色) から、始まったあとに裏の糸で少しずつ作る。陸や場所が変われば、ひとりでに変わる
enum Kind { CITY, RUIN, CAVE, SITE }
const WIDE := 512; const TALL := 256   # 絵の大きさ
const ROUGH := 8                       # はじめは、この幅ごとの粗い絵。すぐ開いても、白紙にはならない
const DEEP := Color(.022, .034, .075)  # 海と、地図の下
const INK: Array[Color] = [Color(1, .87, .95), Color(.84, .93, 1), Color(.84, .93, 1), Color(.82, 1, .87)]
var g: Game
var marks: Array = []        # [種類, 名, 向き, 街・遺構・空洞・遺産]
var at := Vector2.ZERO       # 指している所
var pick := -1               # 吸い付いた印。-1 なら、印のない所
var aimed := false           # 指で、行き先に触れたか
var _map := TextureRect.new(); var _names := Control.new(); var _hand := Control.new()
var _held := false           # マウスを捕まえたまま開いたか
var _spots := []; var _tags := []   # 印の画面の場所 / 名の [場所, 文字の大きさ]。大きさが変わった時だけ決め直す

func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS; visible = false; mouse_filter = MOUSE_FILTER_IGNORE; set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var under := ColorRect.new(); under.color = Color(DEEP, .96)
	var mat := ShaderMaterial.new(); mat.shader = load("res://shaders/atlas.gdshader"); mat.set_shader_parameter("size", Vector2(WIDE, TALL)); mat.set_shader_parameter("deep", Shape.v3(DEEP))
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
		if _row >= TALL: _row = 0; _step = 1 if _step > 1 else 0; _show_land(); return
	if not g.near.settled() and not visible: return
	if _tone.is_empty(): _tone.resize(WIDE * TALL * 3); _high.resize(WIDE * TALL)
	_job = WorkerThreadPool.add_task(_paint.bind(g.near, _row, _step))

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
	var t := h / p.amp; var low := p.lowness(h); var wet := p.moisture(d, low); var lat := absf(d.y)
	var col := sand.lerp(green.lerp(sand, .34), maxf(smoothstep(.02, .14, t), smoothstep(-.42, -.12, wet) * .9))
	col = col.lerp(green * Color(.72, .95, .8), smoothstep(-.06, .12, wet) * .85)   # 森
	var img := Planet.detail_img; var n := Vector2i(int(fposmod(d.x * p.R * .00021, 1.0) * img.get_width()), int(fposmod(d.z * p.R * .00021, 1.0) * img.get_height()))
	var dry := smoothstep(.2, .3, lat) * smoothstep(.56, .46, lat) * smoothstep(.44, .56, img.get_pixelv(n).r)
	col = col.lerp(sand * Color(1, .86, .68), dry * smoothstep(.7, .4, t))   # 砂漠
	col = col.lerp(stone.lerp(sand, .2), smoothstep(.34, .55, t)).lerp(white, maxf(smoothstep(.55, .8, t), smoothstep(.86, .93, lat)))
	return col.lerp(Color(.5, .5, .5) * col.get_luminance() * 2, .12)

# --- 開く、閉じる、決める ---
func open() -> void:
	if g.near == null or g.hud.menu.visible: return
	var p := g.near; marks.clear(); _held = Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	for c in p.cities: marks.append([Kind.CITY, c.title, c.center, c])
	for c in p.caves: marks.append([Kind.CAVE, c.node.get_meta("name"), c.mouth.normalized(), c])   # 中にいる物は明かさず、外の遺産の名で出す
	for n in p.ruins: marks.append([Kind.RUIN, "古代遺構", n.position.normalized(), n])
	for n in p.wonders: if not p.caves.any(func(c: Cave) -> bool: return c.node == n): marks.append([Kind.SITE, n.get_meta("name"), n.position.normalized(), n])
	visible = true; get_tree().paused = true; aimed = false; _spots.clear(); _lay(); at = _put(_here()); _snap(); _names.queue_redraw()

func close() -> void:
	visible = false; get_tree().paused = false
	for a in ["jump", "interact", "fire"]: Input.action_release(a)   # 決めた指やボタンで、着いた途端に跳ばないように
	g.held = Input.mouse_mode == Input.MOUSE_MODE_CAPTURED

func go() -> void:
	var p := g.near; var to: Array
	if pick < 0: to = Travel.spot(p, _dir(at))
	else:
		var it: Variant = marks[pick][3]
		match marks[pick][0]:
			Kind.CITY: to = Travel.city(p, it)
			Kind.RUIN: to = Travel.ruin(p, it)
			Kind.CAVE: to = Travel.cave(p, it)
			Kind.SITE: to = Travel.site(p, it, g.star.position - p.position)
	close(); g.travel.go(p, to)

func _here() -> Vector3: return ((g.walker.pos if g.on_foot() else g.bird.position) - g.near.position).normalized()

# --- 指す ---
func _rect() -> Rect2: var w := minf(size.x * .97, (size.y - 96) * 2); return Rect2(Vector2((size.x - w) / 2, (size.y - 60 - w / 2) / 2), Vector2(w, w / 2))
func _put(d: Vector3) -> Vector2: var r := _rect(); return r.position + Vector2(atan2(-d.z, d.x) / TAU + .5, .5 - asin(clampf(d.y, -1, 1)) / PI) * r.size
func _dir(q: Vector2) -> Vector3: var r := _rect(); var u := (q - r.position) / r.size; return Planet.latlon(90 - clampf(u.y, 0, 1) * 180, clampf(u.x, 0, 1) * 360 - 180)
# いちばん近い印に吸い付く。近くに印がなければ、その場所
func _snap() -> void:
	var r := _rect(); at = at.clamp(r.position, r.end); pick = -1; var best := 46.0 if Controls.touch else 20.0
	for i in _spots.size(): var far := at.distance_to(_spots[i]); if far < best: best = far; pick = i
	_hand.queue_redraw()
func _steer(dt: float) -> void:
	if _held and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and OS.has_feature("web"): close(); return   # ブラウザの ESC は、マウスを放すだけ
	if _rect() != Rect2(_map.position, _map.size): _spots.clear(); _lay(); _names.queue_redraw(); _snap()
	var by := Controls.move() * Vector2(1, -1)
	if by: at += by * by.length() * size.y * (.35 if pick >= 0 else .8) * dt; _snap()   # 印の上では、ゆっくり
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
	elif ev is InputEventMouseMotion: at = at + ev.screen_relative / get_tree().root.content_scale_factor if _held else ev.position; _snap()
	elif ev.is_action_pressed("map") or ev.is_action_pressed("pause") or ev.is_action_pressed("ui_cancel"): close()
	elif ev.is_action_pressed("fire") or ev.is_action_pressed("jump") or ev.is_action_pressed("interact") or ev.is_action_pressed("ui_accept"): go()

# --- 描く ---
func _lay() -> void:
	var r := _rect(); _map.position = r.position; _map.size = r.size; _tags.clear()
	for m: Array in marks: _spots.append(_put(m[2]))
	var used := _spots.map(func(q: Vector2) -> Rect2: return Rect2(q - Vector2(9, 9), Vector2(18, 18))); used.append(Rect2(_shut_button() - Vector2(45, 45), Vector2(90, 90)))
	for i in marks.size():   # 先に並ぶ物から、空いた側へ。どこにも入らない名は、指した時だけ出す
		var w: float = g.hud.width(marks[i][1], Hud.SMALL); var q: Vector2 = _spots[i]; var put := Vector2.INF
		for o: Vector2 in [Vector2(12, 5), Vector2(-12 - w, 5), Vector2(-w / 2, 25), Vector2(-w / 2, -13)]:
			var box := Rect2(q + o - Vector2(2, 15), Vector2(w + 4, 20))
			if Rect2(Vector2(4, 0), size - Vector2(8, 0)).encloses(box) and not used.any(func(u: Rect2) -> bool: return u.intersects(box)): used.append(box); put = q + o; break
		_tags.append(put)

func _draw_names() -> void:
	for i in marks.size():
		var q: Vector2 = _spots[i]; var col: Color = INK[marks[i][0]]
		match marks[i][0]:
			Kind.CITY: Hud.ring(_names, q, 5, col, 1.8, 24); Hud.disc(_names, q, 1.8, col)
			Kind.SITE: Hud.ring(_names, q, 5.5, Color(col, .9), 1.5, 4)
			_: for k: float in [-1.0, 1.0]: _names.draw_set_transform(q + Vector2(k * 3, 0), -k * .6); _names.draw_rect(Rect2(-4.4, -1.2, 8.8, 2.4), col)   # 山形: 入口がある
		_names.draw_set_transform(Vector2.ZERO)
		if _tags[i] != Vector2.INF: g.hud.text(_names, _tags[i], marks[i][1], Hud.SMALL, Color(col, .95 if marks[i][0] == Kind.CITY else .82))
	if not Controls.touch: g.hud.text(_names, Vector2(size.x / 2, size.y - 24), "左スティック 選ぶ ・ %s 移る ・ %s 閉じる" % (["×", "○"] if Controls.sony else ["A", "B"]) if Controls.pad else "クリックした所へ移る ・ M 閉じる", 16, Color(1, 1, 1, .7), true)
	else: var c := _shut_button(); Hud.disc(_names, c, 42, Color(1, 1, 1, .1)); Hud.ring(_names, c, 42, Color(1, 1, 1, .45), 2); g.hud.text(_names, c + Vector2(0, 11), "×", 31, Color(1, 1, 1, .85), true)

func _draw_hand() -> void:
	var d := _here(); var me := _put(d); var face: Vector3 = g.walker.facing if g.on_foot() else -g.bird.basis.z; var on := (_put((d + face.slide(d).normalized() * .02).normalized()) - me).normalized()
	Hud.ring(_hand, me, 13, Color(1, 1, 1, .8), 1.3); _hand.draw_mesh(Hud._shape(0, 1, 3), null, Transform2D(on.orthogonal() * 4.5, on * -4.5, me + on * 17), Color.WHITE)   # 自分: 細い輪と、向き。下の印を隠さない
	if Controls.touch and not aimed: g.hud.text(_hand, Vector2(size.x / 2, size.y - 30), "行きたい所に触れる", 17, Color(1, 1, 1, .75), true); return
	var q: Vector2 = _spots[pick] if pick >= 0 else at; Hud.ring(_hand, q, 18, Color.WHITE, 2.2)
	if pick >= 0:
		var t: String = marks[pick][1]; var w: float = g.hud.width(t, 22) / 2 + 12; var p := Vector2(clampf(q.x, w + 6, size.x - w - 6), q.y - 30 if q.y > 70 else q.y + 48)
		_hand.draw_rect(Rect2(p.x - w, p.y - 23, w * 2, 32), Color(DEEP, .85)); g.hud.text(_hand, p, t, 22, Color.WHITE, true)
	else: Hud.disc(_hand, at, 2.5, Color.WHITE)
	if Controls.touch: var b := _go_button(); _hand.draw_style_box(_pill(), b); g.hud.text(_hand, b.get_center() + Vector2(0, 8), "ここへ", 22, Color.WHITE, true)
	elif not Controls.pad: _hand.draw_mesh(Hud._shape(0, 1, 3), null, Transform2D(Vector2(6, 4), Vector2(-5, 8), at + Vector2(4, 8)), Color.WHITE)
static var _box: StyleBoxFlat
static func _pill() -> StyleBoxFlat:
	if _box == null: _box = StyleBoxFlat.new(); _box.bg_color = Color(1, 1, 1, .16); _box.border_color = Color(1, 1, 1, .8); _box.set_border_width_all(2); _box.set_corner_radius_all(25)
	return _box
