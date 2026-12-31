class_name Hud extends CanvasLayer
var g: Game
var c := Control.new()
var book := Control.new()    # 左上の技の板。毎コマは変わらないので、変わった時だけ描き直す (fresh)
var warp := ColorRect.new()
var map := Control.new()
var panel := VBoxContainer.new()
var font := SystemFont.new()
var msgs: Array = []
var _dt := 0.0
var flash := 0.0             # 魔法の白い光
var touched := false         # ブラウザで一度でもクリックしたか
var fade := 0.0              # 1で暗転
var help := true             # 操作の説明を出すか (H)。しばらくすると、ひとりでに薄れて消える
var help_t := HELP           # 消えるまでの残り秒
var _taught := {}            # 説明を見せた乗り方。初めての乗り方になったら、もう一度見せる
var marks := []              # このコマに出したい名札 [鍵, 場所, 文字, 色, 遠さ 0〜1]
var taken := []              # このコマで、ほかの名札を重ねてはいけない所 (板・ボタン・先に置いた名札)
var drawn := []              # テストだけが使う: ここへ、画面に書いた文をすべて控える
var listening := false
var _seen := {}              # いま見えている名札の鍵 → 濃さ
var credit := Label.new()    # 地図データの表示。使う条件なので、どの画面でも消さない
var map_open := false
var menu := Menu.new()
var map_c := Vector2.ZERO
var zoom := 2.2
var sel := -1
var solar := false           # 星図が、太陽系の図か。引くと銀河の図、寄るとまた太陽系の図
var goal := ""              # 太陽系の図で選んだ星
var _turn := 1.0             # 図が切りかわってからの明るさ
var _flick := 0.0            # パッドで次の星へ移るまでの秒
var jump_btn := Button.new()
var info := Label.new()
const HELP := 25.0
const CLOSE := 3.5           # 銀河の図でここまで寄ると、太陽系の図になる
const FAINT := .8            # いちばん遠い名札の濃さ。これより淡いと、昼の空で読めない
const CY := Color(.55, .88, 1)
const PLATE := Color(.02, .02, .08, .5)   # 文字の下に敷く板。明るい空の上でも読めるように
const SMALL := 15            # これより小さい文字は使わない(1080pで18px相当)
const GOLD := Color(1, .76, .35)

func _ready() -> void:
	font.font_names = ["Hiragino Sans", "Yu Gothic UI", "Noto Sans CJK JP", "sans-serif"]
	font.fallbacks = [load("res://fonts/NotoSansJP.woff2")]   # ブラウザからはOSのフォントが使えない
	var th := Theme.new()
	th.default_font = font; th.default_font_size = 17
	warp.material = ShaderMaterial.new()
	warp.material.shader = load("res://shaders/warp.gdshader")
	for n in [warp, book, c, map]:
		add_child(n)
		n.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		n.mouse_filter = Control.MOUSE_FILTER_IGNORE
		n.theme = th
	warp.visible = false
	c.draw.connect(_draw_hud); book.draw.connect(_draw_magic)
	map.draw.connect(_draw_map)
	map.gui_input.connect(_map_input)
	map.mouse_filter = Control.MOUSE_FILTER_STOP
	map.visible = false
	map.add_child(panel)
	panel.position = Vector2(30, 90)
	panel.custom_minimum_size.x = 330
	panel.add_theme_constant_override("separation", 8)
	info.custom_minimum_size.y = 250
	panel.add_child(info)
	jump_btn.pressed.connect(func():
		var id := sel; var to := _to()
		g.set_map(false)
		g.jump(id, to))
	panel.add_child(jump_btn)
	var home := Button.new()
	home.text = "地球へ帰還する"
	home.pressed.connect(func(): sel = Galaxy.START; goal = "地球"; _refresh(); if not jump_btn.disabled: jump_btn.pressed.emit())
	panel.add_child(home)
	menu.g = self.g; menu.theme = th
	add_child(menu)
	credit.text = "街の道: © OpenStreetMap contributors"; credit.theme = th; credit.add_theme_font_size_override("font_size", SMALL)
	var plate := StyleBoxFlat.new(); plate.bg_color = PLATE; plate.content_margin_left = 8; plate.content_margin_right = 8; credit.add_theme_stylebox_override("normal", plate)
	credit.mouse_filter = Control.MOUSE_FILTER_IGNORE; credit.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(credit); credit.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT); credit.grow_horizontal = Control.GROW_DIRECTION_BEGIN; credit.grow_vertical = Control.GROW_DIRECTION_BEGIN

# 案内や通知は記録するだけで、画面には出さない。show を立てた文(せりふ・伝承・観察)だけ出す
func say(t: String, sec: float, show := false) -> void:
	msgs.append([t, sec, show])
	if msgs.size() > 5: msgs.pop_front()

func set_warp(k: float, white: float) -> void:
	warp.visible = k > 0 or white > 0
	warp.material.set_shader_parameter("k", k)
	warp.material.set_shader_parameter("white", white)
	warp.material.set_shader_parameter("size", c.size)

# H: 消えていれば出し、出ていれば消す
func toggle_help() -> void:
	help = not help or help_t <= 0
	help_t = HELP

func _waiting() -> bool:   # ブラウザはクリックするまでマウスを使わせてくれない
	return OS.has_feature("web") and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and not map_open and not (Controls.pad and touched) and not Controls.touch

func tick(dt: float) -> void:
	var way := int(g.on_foot())
	if not _waiting():
		if not _taught.has(way): _taught[way] = true; help_t = HELP
		help_t = maxf(0, help_t - dt)
	_dt = dt; flash = maxf(0, flash - dt * 2)
	for m in msgs: m[1] -= dt
	msgs = msgs.filter(func(m): return m[1] > 0)
	c.queue_redraw(); book.visible = g.mode != Game.Mode.WARP and not map_open
	if listening or fresh(book, [g.magic.current, g.magic.hush, Controls.pad, get_tree().root.size, get_tree().root.content_scale_factor]):   # 画面の大きさと文字の大きさが変わっても、古い字を残さない
		book.queue_redraw()
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED: touched = true
	if map_open: _turn = minf(1, _turn + dt * 4); _pad_map(dt); map.queue_redraw()

# 前に描いた時から、見た目を決める値が変わったか。
# ブラウザ版のエンジンは、丸や多角形を描き直すたびに新しい番号を使い、番号の表は二度と縮まない。板とボタンを毎コマ描き直すと、遊ぶほどページのメモリが増え、スマホではページごと止められる
static func fresh(ci: Control, now: Array) -> bool:
	if ci.get_meta("shown", []) == now: return false
	ci.set_meta("shown", now); return true

# 毎コマ動く丸と輪は、形を一度だけ作って置く。draw_circle などと違い、番号を使わない (わけは fresh)。輪の縁は、外と内へ薄める
static var _shapes := {}
static func disc(ci: Control, p: Vector2, r: float, col: Color) -> void: ci.draw_mesh(_shape(0, 1, 64), null, Transform2D(0, Vector2(r, r), 0, p), col)
static func ring(ci: Control, p: Vector2, r: float, col: Color, w: float, n := 48) -> void: ci.draw_mesh(_shape(r, w, n), null, Transform2D(0, p), col)
static func _shape(r: float, w: float, n: int) -> ArrayMesh:   # r が 0 なら、半径 w の丸
	if _shapes.has([r, w, n]): return _shapes[[r, w, n]]
	var at := PackedVector2Array(); var col := PackedColorArray(); var ix := PackedInt32Array(); var rows := [[0.0, 1], [w, 1]] if r == 0 else [[r - w / 2 - 1.25, 0], [r - w / 2, 1], [r + w / 2, 1], [r + w / 2 + 1.25, 0]]
	for row in rows: for i in n: at.append(Vector2.UP.rotated(i * TAU / n) * row[0]); col.append(Color(1, 1, 1, row[1]))
	for k in rows.size() - 1:
		for i in n: var a := k * n + i; var b := k * n + (i + 1) % n; ix.append_array([a, b, a + n, b, b + n, a + n])
	var all := []; all.resize(Mesh.ARRAY_MAX); all[Mesh.ARRAY_VERTEX] = at; all[Mesh.ARRAY_COLOR] = col; all[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, all); _shapes[[r, w, n]] = m; return m

func text(ci: Control, p: Vector2, t: String, size := 17, col := Color.WHITE, center := false, wrap := -1.0, edge := true) -> void:
	t = Controls.glyphs(t); size = maxi(size, SMALL)
	if listening: drawn.append(t)
	if wrap > 0:   # 幅に収まらなければ折り返す(二行まで)。日本語は空白がないので、どの字の間でも折る
		for outline in [true, false]:
			if outline: ci.draw_multiline_string_outline(font, p, t, HORIZONTAL_ALIGNMENT_LEFT, wrap, size, 2, 4, Color(0, 0, 0, .85 * col.a), TextServer.BREAK_MANDATORY | TextServer.BREAK_GRAPHEME_BOUND)
			else: ci.draw_multiline_string(font, p, t, HORIZONTAL_ALIGNMENT_LEFT, wrap, size, 2, col, TextServer.BREAK_MANDATORY | TextServer.BREAK_GRAPHEME_BOUND)
		return
	if center: p.x -= font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x / 2
	if edge: ci.draw_string_outline(font, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 4, Color(0, 0, 0, .85 * col.a))
	ci.draw_string(font, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)

func width(t: String, size: int) -> float: return font.get_string_size(Controls.glyphs(t), HORIZONTAL_ALIGNMENT_LEFT, -1, size).x

# 板を敷いた中央寄せの文字
func caption(p: Vector2, t: String, size: int, col := Color.WHITE) -> void:
	var w := width(t, size)
	c.draw_rect(Rect2(p.x - w / 2 - 12, p.y - size - 1, w + 24, size * 1.45), Color(PLATE, PLATE.a * col.a))
	text(c, p, t, size, col, true)

# 名札をひとつ頼む。far はこれより遠いといちばん淡くなる距離。出すかどうかは _draw_marks がまとめて決める
func mark(key: Object, pos: Vector3, label: String, col: Color, far: float) -> void:
	if g.near and g.near.landable and g.near.walled(g.cam.position - g.near.position, pos - g.near.position): return
	marks.append([key.get_instance_id(), pos, label, col, clampf(g.cam.position.distance_to(pos) / far, 0, 1)])

# 印と名は、視線の近くにあるものだけ。近いほど濃く、遠いほど淡い。板やボタンや、先に置いた名札には重ねない
func _draw_marks() -> void:
	var o := []; var mid := c.size / 2; var was := _seen; _seen = {}
	if g.mode == Game.Mode.FLY: mid = _aim()
	for m in marks:
		if g.cam.is_position_behind(m[1]): continue
		var s := g.cam.unproject_position(m[1]); var off := s.distance_to(mid) / (c.size.y * .5)
		var a := lerpf(1, FAINT, m[4])   # 遠くても、昼の空で字が読める濃さまで
		var held := was.has(m[0]); var way := 1 if off < (.62 if held else .55) else -1   # 視線に入れば現れ、外れれば消えていく
		if (held or way > 0) and Rect2(Vector2.ZERO, c.size).has_point(s): o.append([off + m[4] * .3 - (.15 if held else 0.0) + (0.0 if way > 0 else 9.0), m, s, a, way])   # 見えている名札を優先し、入れ替わりでちらつかせない
	o.sort_custom(func(x, y): return x[0] < y[0])
	for q in o:
		var m: Array = q[1]; var s: Vector2 = q[2]; var w := width(m[2], SMALL) + 24
		var box := Rect2(s.x - w / 2, s.y - 38, w, 46)
		if taken.any(func(t): return t.intersects(box)): continue
		var now := minf(was.get(m[0], 0.0) + _dt * 5 * q[4], 1)
		if now <= 0: continue
		taken.append(box); _seen[m[0]] = now
		var col := Color(m[3], q[3] * _seen[m[0]])   # 薄めるのは、現れるときと消えるときの短い間だけ
		_diamond(s, 7, col)
		c.draw_rect(Rect2(box.position, Vector2(w, 23)), Color(PLATE, .7 * col.a)); text(c, s + Vector2(0, -21), m[2], SMALL, col.lerp(Color(1, 1, 1, col.a), .35), true, -1, false)   # 淡いとき、縁取りは字をつぶすので付けない

func _diamond(s: Vector2, r: float, col: Color) -> void:
	c.draw_polyline(PackedVector2Array([s + Vector2(0, -r), s + Vector2(r, 0), s + Vector2(0, r), s + Vector2(-r, 0), s + Vector2(0, -r)]), col, 1.5, true)

# 画面の外の敵は、来る向きだけを小さな三角で示す
func _threat(pos: Vector3, col: Color) -> void:
	if not g.cam.is_position_behind(pos) and Rect2(Vector2.ZERO, c.size).has_point(g.cam.unproject_position(pos)): return
	var local: Vector3 = g.cam.global_transform.affine_inverse() * pos
	var v := Vector2(local.x, -local.y).normalized()
	if v == Vector2.ZERO: v = Vector2.DOWN
	var s := c.size / 2 + v * c.size.y * .34
	c.draw_colored_polygon(PackedVector2Array([s + v * 14, s + v.orthogonal() * 7, s - v.orthogonal() * 7]), col)

func _aim() -> Vector2:   # 船の鼻先が向いている、画面の点
	var at: Vector3 = g.ship.position - g.ship.basis.z * 700
	return c.size / 2 if g.cam.is_position_behind(at) else g.cam.unproject_position(at)

# 速さと高さは、数字ではなく目盛りの伸び (0〜1) で見せる。遅い所・低い所ほど細かく伸びる
static func speed_k(v: float) -> float: return pow(clampf(absf(v) / 9000, 0, 1), .45)
static func alt_k(v: float) -> float: return pow(clampf(v / 20000, 0, 1), .45)

func bar(p: Vector2, w: float, k: float, col: Color, label: String) -> void:
	c.draw_rect(Rect2(p - Vector2(8, 8), Vector2(w + 60, 24)), PLATE); text(c, p + Vector2(0, 9), label, SMALL)
	c.draw_rect(Rect2(p + Vector2(44, 0), Vector2(w, 8)), PLATE)
	c.draw_rect(Rect2(p + Vector2(44, 0), Vector2(w * clampf(k, 0, 1), 8)), col)

# 触る操作のボタンが占める所
func _pads() -> Array:
	if not Controls.touch: return []
	var t: Touch = get_children().filter(func(n): return n is Touch)[0]
	return t._buttons().map(func(b): return Rect2(b[2] - Vector2.ONE * b[3], Vector2.ONE * b[3] * 2))

func _draw_hud() -> void:
	var sz := c.size
	if _waiting():
		c.draw_rect(Rect2(0, sz.y / 2 - 50, sz.x, 84), Color(.02, .02, .08, .7))
		text(c, Vector2(sz.x / 2, sz.y / 2), "画面に触れて操作を始める" if DisplayServer.is_touchscreen_available() else "画面をクリックして操作を始める", 28, Color.WHITE, true)
	if g.mode == Game.Mode.WARP or map_open: return
	var me: Vector3 = g.cam.position
	var walking: bool = g.on_foot()
	var pit: bool = g.ship.pit.visible
	marks.clear()
	for p in g.planets:
		var here: bool = p == g.near and p.landable and me.distance_to(p.position) < p.R * 2.2
		if here:
			var best: City
			for ct in p.cities:
				if best == null or me.distance_to(p.position + ct.origin()) < me.distance_to(p.position + best.origin()): best = ct
			for ct in p.cities:
				var cp: Vector3 = p.position + ct.center * (p.R + ct.h + 60)
				if me.distance_to(cp) > 280 and (ct == best or p.body.theme == "earth" and g.alt > 1500): mark(ct, cp, ct.title, Color(1, .85, .95), 5000)
			var sight: Node3D   # いちばん近い自然遺産の名前
			for n in p.wonders:
				if sight == null or me.distance_to(p.position + n.position) < me.distance_to(p.position + sight.position): sight = n
			if sight and me.distance_to(p.position + sight.position) < 2500: mark(sight, p.position + sight.position + sight.basis.y * (sight.get_meta("top") + 15.0), sight.get_meta("name"), Color(.8, 1, .85), 2500)
			var lair: Node3D   # 番人がまだ眠っている遺構のうち、いちばん近いものだけ
			for i in p.ruins.size():
				if not p.scars.wards.has("%d:%d:%d" % [p.sys_id, p.body.index, i]) and (lair == null or me.distance_to(p.position + p.ruins[i].position) < me.distance_to(p.position + lair.position)): lair = p.ruins[i]
			if lair and me.distance_to(p.position + lair.position) > 60: mark(lair, p.position + lair.position * (1 + 50 / p.R), "遺構", Color(.75, .85, .95), 5000)
		elif not walking and not (g.near and g.near.landable and g.alt < 300 and (p.position - me).dot(me - g.near.position) < 0):  # 地平線の下は出さない。歩いているときは景色を優先して出さない
			mark(p, p.position, "%s  %s" % [p.body.name, p.body.label()], CY, 200000)
	for w in g.wormholes if not walking else []:   # 近くのワームホールだけ
		if is_instance_valid(w.node) and is_instance_valid(w.to) and me.distance_to(w.node.global_position) < 40000: mark(w.node, w.node.global_position, "ワームホール ── %sへ" % w.to.body.name, Color(.8, .6, 1), 40000)
	if g.near and g.near.landable and g.alt < 500:
		for d in g.near.doors:
			var dd := me.distance_to(g.near.position + d.position)
			if dd < 800 and dd > 12: mark(d, g.near.position + d.position + d.basis.y * 5, "扉", Color(1, .8, .5), 800)
	if walking and me.distance_to(g.ship.position) > 12: mark(g.ship, g.ship.position, "宇宙船", Color(.7, 1, .7), 5000)
	# 名札より先に決まっている所: 技の板、説明、計器、ボタン、案内、せりふ
	taken = [Rect2(28, 24, 310, _magic_h()), credit.get_rect()] + _pads()
	if pit: taken.append(Rect2(0, sz.y * .6, sz.x, sz.y * .4))
	var pr: String = g.prompt(); var pw := width(pr, 22) / 2 + 12
	var pat := Vector2(sz.x / 2, sz.y * (.55 if pit else .88))
	for b in _pads(): if b.intersects(Rect2(pat.x - pw, pat.y - 24, pw * 2, 34)): pat.x = b.position.x - pw - 10   # 長い案内は、ボタンの左へ寄せる
	if pr != "": taken.append(Rect2(pat.x - pw, pat.y - 24, pw * 2, 34))
	var lines := []; var y := 70.0 if sz.x > 1500 else 190.0   # 文字を大きくすると左右の欄にぶつかるので下げる
	for m in msgs.filter(func(m): return m[2]):
		for l in m[0].split("\n"):
			lines.append([l, y, minf(1, m[1])]); var lw := width(l, 20) + 24; taken.append(Rect2((sz.x - lw) / 2, y - 21, lw, 30)); y += 30
		y += 6
	var help_a := minf(help_t, 1) if help else 0.0; var ls := Controls.guide(walking); var hw := 0.0
	for l in ls: hw = maxf(hw, width(l, 15))
	var hr := Rect2(sz.x - hw - 44, 24, hw + 28, ls.size() * 25 + 16)
	if Controls.touch: hr.position.x += Touch.TOP[-1][2].x - 42   # 触る操作では、右上のボタンの左へ
	if help_a > 0: taken.append(hr)
	_draw_marks()
	if g.near:
		for f in g.monsters.list:
			if f.dying < 0 and not f.asleep: _threat(g.near.position + f.heart(), Color(1, .45, .35))   # どれだけ弱ったかは、体のひびと砕けた殻が見せる
		var aim: Monsters.Foe = g.monsters.ahead(g.magic._eye(), g.magic._look(), Arcana.FAR) if g.on_foot() else null
		if aim and not g.cam.is_position_behind(g.near.position + aim.heart()):   # 技が狙う敵に、四隅の照準の印
			var at := g.cam.unproject_position(g.near.position + aim.heart())
			for i in 4: var d := Vector2(1, 0).rotated(i * PI / 2 + PI / 4); c.draw_line(at + d * 26, at + d * 40, Color(1, .85, .4, .9), 3)
	# 照準
	if walking: disc(c, sz / 2, 2, Color(1, 1, 1, .7))
	elif g.mode == Game.Mode.FLY:
		var s := _aim()
		ring(c, s, 13, Color(CY, .8), 1.5)
		disc(c, s, 1.8, CY)
	# 計器
	if not walking and not pit:
		var at := Vector2(40 if Controls.touch else sz.x - 250, sz.y - 84)
		bar(at, 180, speed_k(g.ship.speed), CY, "速度")
		bar(at + Vector2(0, 24), 180, alt_k(maxf(0, g.alt)), Color(1, .76, .35), "高度")
	if pr != "": caption(pat, pr, 22)
	for l in lines: caption(Vector2(sz.x / 2, l[1]), l[0], 20, Color(1, 1, 1, l[2]))
	if help_a > 0:
		c.draw_rect(hr, Color(PLATE, PLATE.a * help_a))
		for i in ls.size(): text(c, hr.position + Vector2(14, 26 + i * 25), ls[i], 15, Color(1, 1, 1, help_a))
	if flash > 0: c.draw_rect(Rect2(Vector2.ZERO, sz), Color(.85, .8, 1, flash * .7 * Settings.flash))
	if fade > 0: c.draw_rect(Rect2(Vector2.ZERO, sz), Color(0, 0, 0, fade))

func _magic_h() -> float: return 18 + Magic.SCHOOLS.size() * 42.0 + 44

const VIOLET := Color(.8, .7, 1)
func _draw_magic() -> void:
	var m := g.magic; var lit := 1 - .65 * m.hush   # 街の中では使えないので、静かに暗くなる
	const ROW := 42.0; const BOX := 36.0
	book.draw_rect(Rect2(28, 24, 310, _magic_h()), PLATE)
	for i in Magic.SCHOOLS.size():   # 系統ごとに一段。技は名前ではなく絵で並べ、選んでいるものを枠と地で示す
		var on := m.current.school == i; var y := 34.0 + i * ROW
		text(book, Vector2(40, y + 24), "%s%d %s" % ["▶ " if on else "    ", i + 1, Magic.SCHOOLS[i]], 15, Color(VIOLET, lit) if on else Color(1, 1, 1, .75 * lit))
		var own := m.spells.filter(func(s): return s.school == i)
		for k in own.size():
			var r := spell_rect(i, k); var pick: bool = own[k] == m.current
			if pick: book.draw_rect(r.grow(3), Color(.8, .7, 1, .4 * lit)); book.draw_rect(r.grow(3), Color(1, 1, 1, lit), false, 2)
			else: book.draw_rect(r, Color(1, 1, 1, .08))
			_icon(own[k].name, r.get_center(), BOX * .36, Color(1, 1, 1, lit if pick else .6 * lit))
	text(book, Vector2(40, 34 + Magic.SCHOOLS.size() * ROW + 16), m.current.note, 13, Color(1, 1, 1, .75 * lit), false, 276)   # 説明は二行ぶん

# 技の一覧の、i 段目 k 番目の絵の枠
func spell_rect(i: int, k: int) -> Rect2: return Rect2(160 + k * 44, 34 + i * 42, 36, 36)

# 画面の p にある技。なければ null (触る操作で、絵をじかに選ぶ)
func spell_at(p: Vector2) -> Magic.Spell:
	for i in Magic.SCHOOLS.size():
		var own := g.magic.spells.filter(func(s): return s.school == i)
		for k in own.size(): if spell_rect(i, k).grow(4).has_point(p): return own[k]
	return null

# 技の絵。p を中心に、半径 r の中へ描く。色ではなく形で見分ける
func _icon(id: String, p: Vector2, r: float, col: Color) -> void:
	var L := func(pts: Array, w := 2.0): book.draw_polyline(PackedVector2Array(pts.map(func(q): return p + q * r)), col, w)
	var F := func(pts: Array): book.draw_colored_polygon(PackedVector2Array(pts.map(func(q): return p + q * r)), col)
	match id:
		"巨星隕墜":   # 尾を引いて落ちる隕石
			book.draw_circle(p + Vector2(-.3, .35) * r, r * .55, col)
			for k in 3: L.call([Vector2(.1 + k * .3, -.05 + k * .12), Vector2(.75 + k * .12, -.95 + k * .3)])
		"暗黒太陽崩壊":   # 輪だけの黒い太陽と、吸いこまれる筋
			book.draw_arc(p, r * .55, 0, TAU, 24, col, 2.5)
			for k in 8: var d := Vector2.RIGHT.rotated(k * TAU / 8); L.call([d * .8, d * 1.1])
		"岩塊崩落":   # 角ばった岩と、こぼれるかけら
			F.call([Vector2(-.8, -.1), Vector2(-.35, -.85), Vector2(.5, -.8), Vector2(.9, -.15), Vector2(.4, .4), Vector2(-.45, .35)])
			F.call([Vector2(-.6, .65), Vector2(-.3, .6), Vector2(-.45, .95)]); F.call([Vector2(.2, .7), Vector2(.55, .65), Vector2(.4, 1)])
		"万象再生":   # 陣の輪と、芽
			book.draw_arc(p, r * .95, 0, TAU, 24, col, 1.5)
			L.call([Vector2(0, .6), Vector2(0, -.1)]); L.call([Vector2(0, .1), Vector2(-.5, -.4)]); L.call([Vector2(0, -.1), Vector2(.5, -.6)])
		"千樹縛鎖":   # 地面から噴き上がる根
			L.call([Vector2(-1, .9), Vector2(1, .9)], 1.5)
			for k in 3: var x := (k - 1) * .6; L.call([Vector2(x, .9), Vector2(x + .25, .3), Vector2(x - .2, -.3), Vector2(x + .1, -.9 + absf(x) * .6)], 2.5)
		"次元断裂":   # 斜めに断たれてずれた面
			F.call([Vector2(-.9, -.75), Vector2(.35, -.75), Vector2(-.9, .5)]); F.call([Vector2(.9, .75), Vector2(-.35, .75), Vector2(.9, -.5)])
		"天断大刃":   # 横一文字の弧
			book.draw_arc(p + Vector2(0, .9) * r, r * 1.3, PI * 1.2, PI * 1.8, 16, col, 4)
			L.call([Vector2(-.9, .55), Vector2(.9, .55)], 1.5)
		"蒼穹貫光":   # 手もとの玉から、先へ広がって伸びる光条
			book.draw_circle(p + Vector2(-.7, .55) * r, r * .28, col); F.call([Vector2(-.6, .35), Vector2(.95, -.95), Vector2(.95, -.3), Vector2(-.45, .65)])
		"万剣降臨":   # 切っ先を下に降る三本の剣
			for k in 3: var x := (k - 1) * .65; var y := absf(k - 1) * -.25; L.call([Vector2(x, y - .7), Vector2(x, y + .9)], 2.5); L.call([Vector2(x - .22, y - .35), Vector2(x + .22, y - .35)])

# --- 星図 ---
static var _arms := _spiral()
static func _spiral() -> PackedVector3Array:   # (x, z, 明るさ)。四本の腕が、中心から巻いて開く
	var out := PackedVector3Array(); var r := RandomNumberGenerator.new(); r.seed = 7
	for i in 420:
		var d := Galaxy.RADIUS * (.12 + .95 * sqrt(r.randf())); var a := (i % 4) * PI / 2 + d / Galaxy.RADIUS * 4.8 + r.randfn() * .2; out.append(Vector3(cos(a) * d, sin(a) * d, r.randf() ** 3))
	return out
func set_map(on: bool) -> void:
	map_open = on
	map.visible = on
	if on:
		_show_map(g.progress.sys_id == Galaxy.START)
		panel.get_child(2).grab_focus()   # パッドの十字キーで選べるように

func _show_map(near: bool) -> void:
	solar = near; sel = -1; goal = ""; _turn = 0
	zoom = CLOSE if solar else minf(map.size.x - 400, map.size.y) / (Galaxy.RADIUS * 2.3)   # 銀河がまるごと、左の説明の右に収まるように開く
	map_c = Vector2(-200 / zoom, 0)
	_refresh()
func zoom_by(by: float) -> void:
	zoom = clampf(zoom * by, .35, CLOSE)
	if solar and zoom < CLOSE * .8 or not solar and zoom == CLOSE: _show_map(not solar)
func _to() -> String: return goal if sel == Galaxy.START else ""

# パッド: 右スティックで星図を動かし、中央にいちばん近い星を選ぶ (太陽系の図では、倒した向きの隣の星へ移る)。引き金で拡大縮小
func _pad_map(dt: float) -> void:
	var zoom_in := Input.get_axis("boost", "fire") if Controls.pad else 0.0
	if zoom_in != 0: zoom_by(exp(zoom_in * dt * 1.5))
	var v := Input.get_vector("look_left", "look_right", "look_up", "look_down")
	_flick = maxf(0, _flick - dt) if v.length() > .3 else 0.0
	if solar:
		if v.length() > .5 and _flick == 0: _flick = .35; sel = Galaxy.START; goal = Orrery.beside(goal if goal else g.landmark() if g.landmark() else "地球", v, map.size); _refresh()
		return
	if v == Vector2.ZERO: return
	map_c += v * 500 * dt / zoom
	_select(map.size / 2)

func _select(at: Vector2) -> void:
	if solar:
		var hit := Orrery.pick(at, map.size); if hit: sel = Galaxy.START; goal = hit; _refresh()
		return
	var best := 22.0 if not Controls.pad else 60.0
	for s in g.progress.systems:
		var q: float = _scr(s.pos).distance_to(at)
		if q < best: best = q; sel = s.id
	_refresh()

func _scr(p: Vector3) -> Vector2:
	return (Vector2(p.x, p.z) - map_c) * zoom + map.size / 2

func _refresh() -> void:
	jump_btn.disabled = true
	jump_btn.text = "行き先の星を選択"
	var how := ["右スティックで星を選択", "LT", "LT/RT: 拡大縮小\n十字キーと決定で実行"] if Controls.pad else ["星に触れて選択", "二本の指を狭める", "二本の指を広げる・狭める: 拡大縮小\n指でなぞる: 移動"] if Controls.touch else ["星をクリックして選択", "ホイールを手前に回す", "ホイール: 拡大縮小\nドラッグ: 移動"]
	info.text = how[0] + "\n" + (how[1] + ": 銀河の図" + ("\n十字キーと決定で実行" if Controls.pad else "") if solar else how[2])
	if sel >= 0:
		var s: Galaxy.System = g.progress.system(sel)
		var err: String = g.jump_error(sel, _to())
		info.text = "%s\n%s" % [s.name, ("訪問済み" if g.progress.has_visited(sel) else "未踏の星系")]
		var ws := []; var all := Galaxy.bodies(sel)
		if _to(): var b: Body = all.filter(func(q): return q.name == goal)[0]; info.text = "%s\n%s\n%s" % [b.name, b.label(), "降りられる星" if b.landable() else "降りられない、ガスの星"]
		else:
			for b in all: if b.landable(): ws.append("・" + b.label())
			info.text += "\n" + "\n".join(ws.slice(0, 6)) + ("\n  ほか" if ws.size() > 6 else "")
		jump_btn.disabled = err != ""
		jump_btn.text = err if err != "" else "ワープする"

func _map_input(ev: InputEvent) -> void:
	if ev is InputEventMouseMotion and ev.button_mask & MOUSE_BUTTON_MASK_LEFT:
		if not solar: map_c -= ev.relative / zoom
	elif ev is InputEventPanGesture:
		zoom_by(1 - ev.delta.y * .05)
	elif ev is InputEventMagnifyGesture:
		zoom_by(ev.factor)
	elif ev is InputEventMouseButton and ev.pressed:
		if ev.button_index == MOUSE_BUTTON_WHEEL_UP: zoom_by(1.1)
		elif ev.button_index == MOUSE_BUTTON_WHEEL_DOWN: zoom_by(1 / 1.1)
		elif ev.button_index == MOUSE_BUTTON_LEFT:
			_select(ev.position)

func _draw_map() -> void:
	var night := Color(.01, .015, .04, .94); map.draw_rect(Rect2(Vector2.ZERO, map.size), night)
	if solar: Orrery.draw(self, goal, g.landmark())
	else: _draw_galaxy()
	if _turn < 1: map.draw_rect(Rect2(Vector2.ZERO, map.size), Color(night, 1 - _turn))   # 図が切りかわる時は、暗い所から浮かび上がる
	map.draw_rect(Rect2(15, 15, 370, 440), Color(.03, .06, .12, .85))
	text(map, Vector2(30, 55), "星図", 24, CY)
func _draw_galaxy() -> void:
	var core := _scr(Vector3.ZERO)
	for i in 12: map.draw_circle(core, (12 - i) * 16 * zoom, Color(1, .6, .3, .018))
	for q in _arms:   # 銀河の腕のかすかな星々。選べない
		var p := _scr(Vector3(q.x, 0, q.y)); map.draw_rect(Rect2(p, Vector2.ONE * (1 + 1.5 * q.z)), Color(.62, .7, .95, .10 + .28 * q.z))
	var here: Galaxy.System = g.progress.here()
	var hp := _scr(here.pos)
	for s in g.progress.systems:
		var p := _scr(s.pos)
		if not Rect2(Vector2.ZERO, map.size).has_point(p): continue
		map.draw_circle(p, 3.2 * clampf(zoom, .8, 2), s.col)
		if g.progress.has_visited(s.id): map.draw_arc(p, 6 * clampf(zoom, .8, 1.6), 0, TAU, 20, Color(.5, 1, .6, .7), 1, true)
	map.draw_arc(core, 14 + sin(Time.get_ticks_msec() * .004) * 3, 0, TAU, 32, GOLD, 2, true)
	text(map, core + Vector2(0, -24), "銀河中心核", 15, GOLD, true)
	text(map, hp + Vector2(0, -14), here.name + "(現在地)", 14, CY, true)
	if sel >= 0:
		var p := _scr(g.progress.system(sel).pos)
		map.draw_arc(p, 12, 0, TAU, 32, Color.WHITE, 2, true)
		map.draw_line(hp, p, Color(1, 1, 1, .4), 1, true)
