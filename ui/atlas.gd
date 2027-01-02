class_name Atlas extends Control
# 行き先を選ぶ世界地図。指した所へ、すぐに移る (core/travel.gd)。開いている間は世界が止まる
# 絵は、地面を作る同じ高さ (Planet) から、始まったあとに裏の糸で少しずつ作る。陸や場所が変われば、ひとりでに変わる
enum Kind { CITY, RUIN, CAVE, SITE }
const WIDE := 384                      # 絵の一辺の画素
const ROUGH := 8                       # はじめは、この幅ごとの粗い絵。すぐ開いても、白紙にはならない
const DEEP := Color(.03, .035, .045)   # 名の下の板と、印の縁
const MOST := 1600   # 絵の長い辺の画素の上限
const ME := Color(1, .76, .30)   # 自分の印
var g: Game
var marks: Array = []        # [種類, 名, 向き, 街・遺構・空洞・遺産]
var at := Vector2.ZERO       # 指している所
var pick := -1               # 吸い付いた印。-1 なら、印のない所
var aimed := false           # 開いてから、行き先を指したか
var _ink := ShaderMaterial.new(); var _sheet := SubViewport.new()   # 絵は、開いた時と、形が変わった時に一枚だけ描く。閉じている間は、場所を返す
var _map := TextureRect.new(); var _dots := Control.new(); var _hand := Control.new()
var _held := false           # マウスを捕まえたまま開いたか
var _land := []; var _hunt := {}; var _rest := 0.0; var _ring := Vector2.ZERO   # 実際に立つ所と向き / それを探す途中 / 指が止まってからの秒 / 選ぶ輪のいまの場所
var _spots := []; var _dot := 0.0   # 印の画面の場所と、点の半径。大きさが変わった時だけ決め直す

func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS; visible = false; mouse_filter = MOUSE_FILTER_IGNORE; set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_ink.shader = load("res://shaders/atlas.gdshader"); var o := Whorl.heart(); var n_ := (Vector3.UP - o * o.y).normalized()
	for q: Array in [["size", float(WIDE)], ["hub", o], ["nord", n_], ["east", n_.cross(o)], ["north", Whorl.NORTH], ["pitch", Whorl.PITCH], ["turns", Whorl.TURNS]]: _ink.set_shader_parameter(q[0], q[1])
	_sheet.disable_3d = true; _sheet.size = Vector2i(2, 2); _sheet.render_target_update_mode = SubViewport.UPDATE_DISABLED; var page := ColorRect.new(); page.material = _ink; page.set_anchors_and_offsets_preset(PRESET_FULL_RECT); _sheet.add_child(page); add_child(_sheet)
	_map.texture = _sheet.get_texture(); _map.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	for n: Control in [_map, _dots, _hand]: add_child(n); n.mouse_filter = MOUSE_FILTER_IGNORE; n.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_dots.draw.connect(_draw_dots); _hand.draw.connect(_draw_hand)

# --- 絵 ---
var _high := PackedFloat32Array(); var _reach := 0.0; var _far := 1.0   # 塗りながら見つけた、いちばん遠い陸 / 地図に出す所。裏側の一点が 1。遠い陸より先の外海は、入れない
var _row := 0; var _step := ROUGH; var _job := -1
func _exit_tree() -> void:
	_rest_world(false); if _job >= 0: WorkerThreadPool.wait_for_task_completion(_job); _job = -1
# 地面 (planet.gd) と同じ表を、絵に渡す
func _dye() -> void:
	for k: String in ["trod", "ground"]: _ink.set_shader_parameter(k, g.near.mat.get_shader_parameter(k))
# 一コマに一段だけ頼む。地面を作っている間は待つ。裏の糸は少ないので、ふさがない
func _process(_dt: float) -> void:
	if visible: _steer(_dt)
	_rest_world(visible and not Ahead.asking())
	if _step == 0 or g.near == null: return
	if _job >= 0:
		if not WorkerThreadPool.is_task_completed(_job): return
		WorkerThreadPool.wait_for_task_completion(_job); _job = -1; _row += _step
		if _row >= WIDE: _row = 0; _step = 1 if _step > 1 else 0; _show_land(); _ask(); _warm(); return
	if not g.near.settled() and not visible: return
	if _high.is_empty(): _high.resize(WIDE * WIDE)
	_job = WorkerThreadPool.add_task(_paint.bind(g.near, _row, _step))

# 地図は画面をすべておおうので、後ろの 3D は描かない。描き続けると、止まった世界のために、歩く時と同じ手間が毎コマかかる。行き先の描き方を頼む板を描く間だけは、その板だけを描く
func _rest_world(off: bool) -> void:
	if get_viewport().disable_3d != off: get_viewport().disable_3d = off
	var only := Ahead.LAYER if visible else 0xFFFFF; if g.cam and g.cam.cull_mask != only: g.cam.cull_mask = only

# 地図の描き方を、開く前に、ブラウザの裏で組み立てさせておく (core/prewarm.gd と同じ印)。頼まないと、初めて開く時に 0.5 秒止まる
func _ask() -> void:
	if _step == 0 or not Prewarm.able(): return
	var dot := ColorRect.new(); dot.size = Vector2.ONE; var sh := Shader.new(); var mat: ShaderMaterial = _ink.duplicate(); sh.code = mat.shader.code.replace("shader_type canvas_item;", "shader_type canvas_item;\nconst int AHEAD=0;"); mat.shader = sh; dot.material = mat
	g.hud.add_child(dot); for i in 2: await get_tree().process_frame
	dot.queue_free()

# 絵ができあがったら、開く前に、小さく一度だけ描いておく。初めて描くコマは、組み立て済みの描き方でも止まる
func _warm() -> void:
	if _step == 0 and not visible: _dye(); _sheet.size = Vector2i(4, 4); _sheet.render_target_update_mode = SubViewport.UPDATE_ONCE

func _show_land() -> void:
	var tall := Image.create_from_data(WIDE, WIDE, false, Image.FORMAT_RF, _high.to_byte_array()); tall.convert(Image.FORMAT_RH)
	_ink.set_shader_parameter("tall", ImageTexture.create_from_image(tall))
	_far = minf(_reach + .03, 1) if _reach > 0 else 1.0; _reach = 0.0; _ink.set_shader_parameter("far", _far); if visible: _spots.clear(); _lay(); _snap()
	if _step == 0: _high = PackedFloat32Array()

# 裏の糸で走る。演算の両側の型を決めておく (tests/typed.gd)
func _paint(p: Planet, row: int, step: int) -> void:
	for x in range(0, WIDE, step):
		var mid := (step - 1) * .5; var v := _off(x + mid, row + mid); var h := -26.0
		if v.length() < 1: h = p.natural_height(_from(v)) - p.sea
		if h > 0: _reach = maxf(_reach, v.length())
		for j in step: for i in step: _high[(row + j) * WIDE + x + i] = h

# --- 丸い地図 ---
# 渦の中心 (Whorl.heart) の真上から見て、北が上。中心からの道のりが、そのまま半径になる。裏側の一点が 1
static func _off(x: float, y: float) -> Vector2: return Vector2(x + .5, y + .5) * 2 / WIDE - Vector2.ONE
static func _from(v: Vector2) -> Vector3: return Whorl.dir(minf(v.length(), 1) * PI * Whorl.R, atan2(v.x, -v.y) / TAU + Whorl.NORTH)
static func _flat(d: Vector3) -> Vector2: var q := Whorl.polar(d); return Vector2.UP.rotated((q.y - Whorl.NORTH) * TAU) * q.x / (PI * Whorl.R)

# --- 開く、閉じる、決める ---
func open() -> void:
	if g.near == null or g.hud.menu.visible: return
	var p := g.near; marks.clear(); _held = Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	for c in p.cities: marks.append([Kind.CITY, c.title, c.center, c])
	for c in p.caves: if c.node.get_meta("name"): marks.append([Kind.CAVE, c.node.get_meta("name"), c.mouth.normalized(), c])   # 中にいる物は明かさず、外の遺産の名で出す。名のない物は、ほかの入口の奥の別世界
	for n in p.ruins: marks.append([Kind.RUIN, "古代遺構", n.position.normalized(), n])
	for n in p.wonders: if not p.caves.any(func(c: Cave) -> bool: return c.node == n): marks.append([Kind.SITE, n.get_meta("name"), n.position.normalized(), n])
	for m: Array in marks: m[1] = Names.of(m[1])   # 画面に出す名
	_dye()
	visible = true; get_tree().paused = true; aimed = false; pick = -1; _land = []; _hunt = {}; _spots.clear(); _lay(); at = _put(_here()); _snap()

func close() -> void:
	visible = false; get_tree().paused = false; _sheet.size = Vector2i(2, 2)
	for a in ["interact", "fire"]: Input.action_release(a)   # 決めた指やボタンで、着いた途端に話したりしないように
	g.held = Input.mouse_mode == Input.MOUSE_MODE_CAPTURED

func go() -> void: var to := _land if _land else _aim(); var who: String = marks[pick][1] if pick >= 0 else ""; close(); g.travel.go(g.near, to, who)
# 指している所の、立つ所と向き。till (us) までに見つからなければ空。次のコマに続きを探す
const SPARE := 6000   # 一コマで探す長さ (us)
func _aim(till := INF) -> Array:
	var p := g.near; if pick < 0: return Travel.spot(p, _dir(at))
	var it: Variant = marks[pick][3]
	match marks[pick][0]:
		Kind.CITY: return Travel.city(p, it, _hunt, till)
		Kind.RUIN: return Travel.ruin(p, it)
		Kind.CAVE: return Travel.cave(p, it)
	return Travel.site(p, it, g.star.position - p.position)

func _here() -> Vector3: return ((g.walker.pos if g.on_foot() else g.bird.position) - g.near.position).normalized()

# --- 指す ---
func _room() -> bool: return size.x > size.y + 400   # 横に空きがあれば、地図を高さいっぱいに広げ、「ここへ」は右へ
func _rect() -> Rect2: var w := size.y - 24 if _room() else minf(size.x * .97, size.y - 96); return Rect2((size.x - w) / 2, 12, w, w)
func _put(d: Vector3) -> Vector2: var r := _rect(); return r.get_center() + _flat(d) / _far * r.size.x / 2
func _dir(q: Vector2) -> Vector3: var r := _rect(); return _from(((q - r.get_center()) * 2 / r.size.x).limit_length(1) * _far)
# いちばん近い印に吸い付く。近くに印がなければ、その場所
func _snap() -> void:
	var r := _rect(); var was := pick; var all := r.expand(_shut_button()); at = at.clamp(all.position, all.end); pick = -1; var best := 46.0 if Controls.touch else 20.0
	for i in _spots.size(): var far := at.distance_to(_spots[i]); if far < best: best = far; pick = i
	if pick < 0 or pick != was: _land = []; _hunt = {}; _rest = 0
	if pick != was or not aimed: _dots.queue_redraw()
	_ring = _spots[pick] if pick >= 0 else _put(_dir(at)); _hand.queue_redraw()
func _steer(dt: float) -> void:
	if _held and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and OS.has_feature("web"): close(); return   # ブラウザの ESC は、マウスを放すだけ
	if _rect() != _was: _spots.clear(); _lay(); _snap()
	var by := Controls.move() * Vector2(1, -1)
	if by: aimed = true; at += by * by.length() * size.y * (.35 if pick >= 0 else .8) * dt; _snap()   # 印の上では、ゆっくり
	_rest += dt; if g.ahead: g.ahead._wane()
	if _rest < .12 or not aimed or _shutting(): return
	if _land.is_empty():
		_land = _aim(Time.get_ticks_usec() + SPARE); if _land.is_empty(): return
		g.travel.ready(g.near, _land)   # 指が止まったら、立つ所を決めて、地面を先に作り始める。海では、いちばん近い岸へ、輪が寄っていく
	if g.ahead: g.ahead.soon(g.cam, g.near, g.near.position + _land[0])   # そこで見える物の描き方も、先に頼んでおく
	if pick >= 0: return
	var to := _put(_land[0].normalized()); if _ring.distance_to(to) > .2: _ring = _ring.lerp(to, 1 - exp(-dt * 9)); _hand.queue_redraw()
# 指で触る小さな画面では、印も大きく
func _z() -> float: return 1.3 if Controls.touch else 1.1
func _go_button() -> Rect2: return Rect2((_rect().end.x + size.x) / 2 - 80, size.y * .7, 160, 50) if _room() else Rect2(size.x / 2 - 80, size.y - 62, 160, 50)
func _shut_button() -> Vector2: var e := 60.0 if Controls.touch else 44.0; return Vector2(size.x - e, e)
func _shutting() -> bool: return aimed and not Controls.pad and at.distance_to(_shut_button()) < _shut_button().y * .8   # 「閉じる」を指しているか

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
	elif ev.is_action_pressed("fire") or ev.is_action_pressed("interact") or ev.is_action_pressed("ui_accept"):
		if _shutting(): close()
		else: go()

# --- 描く ---
var _was := Rect2()          # いまの絵の、地図の場所
func _lay() -> void:
	var r := _rect(); _was = r; var fine := Vector2(get_window().size); _sheet.size = Vector2i((fine * minf(1, MOST / maxf(fine.x, fine.y))).max(Vector2(2, 2)))
	for q: Array in [["res", size], ["mid", r.get_center()], ["half_", r.size / 2]]: _ink.set_shader_parameter(q[0], q[1])
	_sheet.render_target_update_mode = SubViewport.UPDATE_ONCE
	for m: Array in marks: _spots.append(_put(m[2]))
	_dot = 6.2   # いちばん近い二つも、くっつかない大きさまで
	for i in _spots.size(): for j in i: _dot = minf(_dot, (_spots[i].distance_to(_spots[j]) - 2) / (_wide(i) + _wide(j)))
	_dots.queue_redraw()

# 自分の印の場所: 下の印を隠さないように、少し脇へ寄せる
func _me() -> Vector2:
	var all := get_rect().grow(-16); var me := _put(_here()).clamp(all.position, all.end)   # 外海の鳥の背では、地図のふちに
	for again in 3: for q: Vector2 in _spots: if q.distance_to(me) < 17 * _z(): me = q + ((me - q).normalized() if me.distance_to(q) > .5 else Vector2.DOWN) * 17.5 * _z()
	return me
func _big() -> Rect2:   # 選んだ印の、大きな名の場所。上、下、右、左のうち、ほかの印をいちばん隠さず、ボタンにかからない側
	var shut := Rect2(_shut_button(), Vector2.ZERO).grow(_shut_button().y * .7)
	var q: Vector2 = _spots[pick]; var w: float = g.hud.width(marks[pick][1], 22, true) + 24; var best := Rect2(); var least := INF; var all := _spots + [_me()]; var room := Rect2(6, 6, size.x - 12, size.y - (12 if _room() else 76))
	for o: Vector2 in [Vector2(-w / 2, -56), Vector2(-w / 2, 24), Vector2(26, -16), Vector2(-26 - w, -16)]:
		var up := Hud.lift(marks[pick][1], 22, true); var b := Rect2(q + o - Vector2(0, up if o.y < 0 else 0.0), Vector2(w, 32 + up)); b.position.x = clampf(b.position.x, room.position.x, room.end.x - w) if absf(o.y) > 20 else b.position.x
		var hid := float(all.filter(func(m: Vector2) -> bool: return b.grow(4).has_point(m)).size()) + (0 if room.encloses(b) else 100) + (100 if Controls.touch and b.intersects(_go_button()) or b.intersects(shut) else 0); if hid < least: least = hid; best = b
	return best
func _wide(i: int) -> float: return 1.3 if marks[i][0] == Kind.CITY else 1.15   # 街の印は、少し大きい
# 印の形。街は屋根、自然遺産は山、遺構は欠けた二本の柱。大きさ 1 の中に収まる
const ROOF := [Vector2(0, -1), Vector2(1, -.1), Vector2(.72, -.1), Vector2(.72, .8), Vector2(-.72, .8), Vector2(-.72, -.1), Vector2(-1, -.1)]
const PEAK := [Vector2(-.25, -.95), Vector2(.22, -.12), Vector2(.48, -.45), Vector2(1.05, .75), Vector2(-1.05, .75)]
const SLAB := [Vector2(-.95, .9), Vector2(-.95, .55), Vector2(-.75, .55), Vector2(-.75, -1), Vector2(-.15, -.85), Vector2(-.15, .55), Vector2(.2, .55), Vector2(.2, -.25), Vector2(.75, -.45), Vector2(.75, .55), Vector2(.95, .55), Vector2(.95, .9)]
func _mark(q: Vector2, r: float, kind: Kind) -> void:
	var at_ := PackedVector2Array((ROOF if kind == Kind.CITY else SLAB if kind == Kind.RUIN else PEAK).map(func(v: Vector2) -> Vector2: return q + v * r * 1.12)); var loop := at_.duplicate(); loop.append(at_[0]); loop.append(at_[1])
	_dots.draw_polyline(loop, Color(DEEP, .85), 4.5, true); _dots.draw_colored_polygon(at_, Color(.97, .97, .95)); _dots.draw_polyline(loop, Color(.97, .97, .95), .8, true)
var _tags := {}              # いま出している街の名の場所
func _draw_dots() -> void:
	_tags.clear(); for i in _spots.size(): _mark(_spots[i], _dot * _wide(i), marks[i][0])
	var chosen := pick >= 0 and aimed; var big := _big() if chosen else Rect2(); var ring := Rect2(_spots[pick], Vector2.ZERO).grow(19 * _z()) if chosen else Rect2()   # 選んだ所の名か輪に重なる間は、出さない
	for i in marks.size():
		if marks[i][0] != Kind.CITY or chosen and i == pick: continue
		var box := _tag(i); if not (box.intersects(big) or box.intersects(ring)): _tags[i] = box
	_dodge([big, ring])
	for i: int in _tags: g.hud.text(_dots, _tags[i].position + Vector2(2, _small() * .95 + Hud.lift(marks[i][1], _small(), true)), marks[i][1], _small(), Color(1, 1, 1, .95), false, true, true)
# 自分の印に隠れる名だけ、点の反対側へ。そこが、ほかの名、点、画面の端、ボタンにかかるなら、そのまま
func _under(b: Rect2) -> bool: var me := _me(); return me.distance_to(me.clamp(b.position, b.end)) < 10 * _z()
func _dodge(taken: Array) -> void:
	taken = taken + [Rect2(_shut_button(), Vector2.ZERO).grow(_shut_button().y * .7)] + ([_go_button()] if Controls.touch else [])
	for i: int in _tags:
		var b: Rect2 = _tags[i]; if not _under(b): continue
		b.position = _spots[i] * 2 - b.end
		if _under(b) or not get_rect().encloses(b) or (taken + _tags.keys().filter(func(j: int) -> bool: return j != i).map(func(j: int) -> Rect2: return _tags[j])).any(func(u: Rect2) -> bool: return b.intersects(u)) or _spots.any(func(m: Vector2) -> bool: return b.grow(_dot).has_point(m)): continue
		_tags[i] = b
# 街の名だけは、どこなのかの手がかりに、いつも小さく薄く出す。右、左、下、上のうち、先に置いた名と点に、いちばん重ならない側
func _small() -> int: return 20 if Controls.touch else 16
func _tag(i: int) -> Rect2:
	var q: Vector2 = _spots[i]; var w: float = g.hud.width(marks[i][1], _small(), true) + 4; var tall := _small() * 1.3 + Hud.lift(marks[i][1], _small(), true); var best := Rect2(); var least := INF; var off := _dot * 1.3 + 4
	for o: Vector2 in [Vector2(off, -tall / 2), Vector2(-off - w, -tall / 2), Vector2(-w / 2, off), Vector2(-w / 2, -off - tall)]:
		var b := Rect2(q + o, Vector2(w, tall)); var hid := float(_spots.filter(func(m: Vector2) -> bool: return b.grow(_dot).has_point(m)).size()) + 10 * _tags.values().filter(func(u: Rect2) -> bool: return b.intersects(u)).size() + (0 if get_rect().encloses(b) else 100)
		if hid < least: least = hid; best = b
	return best

func _draw_hand() -> void:
	var d := _here(); var face: Vector3 = g.walker.facing if g.on_foot() else -g.bird.basis.z; var on := (_put((d + face.slide(d).normalized() * .02).normalized()) - _put(d)).normalized() * 11.5 * _z(); var side := on.orthogonal() * .74; var me := _me()
	var dart := PackedVector2Array([me + on, me - on * .8 + side, me - on * .35, me - on * .8 - side, me + on]); _hand.draw_polyline(dart, Color(DEEP, .95), 7, true); _hand.draw_polyline(dart, Color.WHITE, 3, true); _hand.draw_colored_polygon(dart.slice(0, 4), ME)   # 自分: 向きの分かる矢じり
	if not Controls.pad: var c := _shut_button(); var big := c.y * .7; Hud.disc(_hand, c, big, Color(1, 1, 1, .3 if _shutting() else .1)); Hud.ring(_hand, c, big, Color(1, 1, 1, .45), 2); g.hud.text(_hand, c + Vector2(0, c.y * .18), "×", int(c.y * .52), Color(1, 1, 1, .85), true)
	if not aimed: return
	if not _shutting(): Hud.ring(_hand, _ring, 18 * _z(), Color.WHITE, 2.2)
	if pick >= 0:
		var b := _big(); _hand.draw_rect(b, Color(DEEP, .85)); g.hud.text(_hand, b.position + Vector2(b.size.x / 2, b.size.y - 9), marks[pick][1], 22, Color.WHITE, true, true, true)
	else: Hud.disc(_hand, at, 2.5, Color.WHITE)
	if Controls.touch: var b := _go_button(); _hand.draw_style_box(_pill(), b); g.hud.text(_hand, b.get_center() + Vector2(0, 8), "ここへ", 22, Color.WHITE, true)
	elif not Controls.pad: _hand.draw_mesh(Hud._shape(0, 1, 3), null, Transform2D(Vector2(6, 4), Vector2(-5, 8), at + Vector2(4, 8)), Color.WHITE)
static var _box: StyleBoxFlat
static func _pill() -> StyleBoxFlat:
	if _box == null: _box = StyleBoxFlat.new(); _box.bg_color = Color(1, 1, 1, .16); _box.border_color = Color(1, 1, 1, .8); _box.set_border_width_all(2); _box.set_corner_radius_all(25)
	return _box
