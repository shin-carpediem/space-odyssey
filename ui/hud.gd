class_name Hud extends CanvasLayer
var g: Game
var c := Control.new()
var book := Control.new()    # 左上の技の絵。毎コマは変わらないので、変わった時だけ描き直す (fresh)
var font := SystemFont.new()
var msgs: Array = []
var _dt := 0.0
var flash := 0.0             # 魔法の白い光
var touched := false         # ブラウザで一度でもクリックしたか
var veil := 0.0              # 移る時に隠す空の色。1 で何も見えない (core/travel.gd)
var bound := ""              # その間に出す、行き先の名
var help := true             # 操作の説明を出すか (H)。しばらくすると、ひとりでに薄れて消える
var help_t := HELP           # 消えるまでの残り秒
var _taught := {}            # 説明を見せた乗り方。初めての乗り方になったら、もう一度見せる
var _held: Magic.Spell       # 前のコマで選んでいた技
var name_t := 0.0            # 技を替えた時に出す、その名が消えるまでの残り秒
var marks := []              # このコマに出したい名札 [鍵, 場所, 文字, 色, 遠さ 0〜1]
var taken := []              # このコマで、ほかの名札を重ねてはいけない所 (板・ボタン・先に置いた名札)
var drawn := []              # テストだけが使う: ここへ、画面に書いた文をすべて控える
var listening := false
var _seen := {}              # いま見えている名札の鍵 → 濃さ
var credit := Label.new()    # 地図データの表示。使う条件なので、どの画面でも消さない
var atlas := Atlas.new()     # 行き先を選ぶ世界地図
var menu := Menu.new()
var pointer := Pointer.new()   # 閉じた場所の敵か、いちばん近い遺構の方角
const HELP := 25.0
const NAMED := 2.4           # 技の名を出しておく秒。終わりの 0.5 秒で薄れる
const FAINT := .8            # いちばん遠い名札の濃さ。これより淡いと、昼の空で読めない
const CY := Color(.55, .88, 1)
const PLATE := Color(.02, .02, .08, .5)   # 文字の下に敷く板。明るい空の上でも読めるように
const SKY := Color(.60, .70, .80)
const SMALL := 15            # これより小さい文字は使わない(1080pで18px相当)

func _ready() -> void:
	font.font_names = ["Hiragino Sans", "Yu Gothic UI", "Noto Sans CJK JP", "sans-serif"]
	font.fallbacks = [load("res://fonts/NotoSansJP.woff2")]   # ブラウザからはOSのフォントが使えない
	var th := Theme.new()
	th.default_font = font; th.default_font_size = 17
	for n in [book, c]:
		add_child(n)
		n.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		n.mouse_filter = Control.MOUSE_FILTER_IGNORE
		n.theme = th
	c.draw.connect(_draw_hud); book.draw.connect(_draw_magic)
	atlas.g = self.g; atlas.theme = th; add_child(atlas)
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

# H: 消えていれば出し、出ていれば消す
func toggle_help() -> void:
	help = not help or help_t <= 0
	help_t = HELP

func covered() -> bool: return menu.visible or atlas.visible   # 設定か地図が、画面をおおっているか

func _waiting() -> bool:   # ブラウザはクリックするまでマウスを使わせてくれない
	return OS.has_feature("web") and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and not (Controls.pad and touched) and not Controls.touch

func tick(dt: float) -> void:
	var way := int(g.on_foot())
	if not _waiting():
		if not _taught.has(way): _taught[way] = true; help_t = HELP
		help_t = maxf(0, help_t - dt)
	_dt = dt; flash = maxf(0, flash - dt * 2)
	for m in msgs: m[1] -= dt
	msgs = msgs.filter(func(m): return m[1] > 0)
	name_t = maxf(0, name_t - dt)
	if g.magic.current != _held: name_t = NAMED if _held else 0.0; _held = g.magic.current
	c.queue_redraw(); book.visible = not g.intro.on
	if listening or fresh(book, [g.magic.current, g.magic.hush, g.magic.turn, _keys(), get_tree().root.size, get_tree().root.content_scale_factor]):   # 画面の大きさと文字の大きさが変わっても、古い字を残さない
		book.queue_redraw()
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED: touched = true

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

func text(ci: Control, p: Vector2, t: String, size := 17, col := Color.WHITE, center := false, edge := true, roomy := false) -> void:   # roomy: ふりがなを大きく、少し離す (地図)
	t = Controls.glyphs(t); size = maxi(size, SMALL)
	if listening: drawn.append(t)
	if center: p.x -= font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x / 2
	if edge: ci.draw_string_outline(font, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 4, Color(0, 0, 0, .85 * col.a))
	ci.draw_string(font, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)
	var ruby := Names.ruby(t); if ruby == "": return   # 造語の名には、まん中の上に小さくふりがな
	var z := _ruby(size, roomy); if listening: drawn.append(ruby)
	p += Vector2((_wide(t, size) - _wide(ruby, z)) / 2, -size - (GAP if roomy else 0))
	ci.draw_string_outline(font, p, ruby, HORIZONTAL_ALIGNMENT_LEFT, -1, z, 4, Color(0, 0, 0, .85 * col.a))   # 小さいので、いつも縁取る
	for i in 2: ci.draw_string(font, p, ruby, HORIZONTAL_ALIGNMENT_LEFT, -1, z, col)   # 細い字は、縁の色がにじんで薄く見えるので、重ねる

func _wide(t: String, size: int) -> float: return font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
const GAP := 3   # ふりがなを離す幅
static func _ruby(size: int, roomy := false) -> int: return maxi(roundi(size * .8), 15) if roomy else maxi(roundi(size * .62), 13)   # これより小さいと、PC で読めない
func width(t: String, size: int, roomy := false) -> float: return maxf(_wide(Controls.glyphs(t), size), _wide(Names.ruby(t), _ruby(size, roomy)))
static func lift(t: String, size: int, roomy := false) -> float: return _ruby(size, roomy) + (GAP if roomy else 0) if Names.ruby(t) else 0.0   # ふりがなのぶん、板を上へ伸ばす高さ

# 板を敷いた中央寄せの文字
func caption(p: Vector2, t: String, size: int, col := Color.WHITE) -> void:
	var w := width(t, size); var up := lift(t, size)
	c.draw_rect(Rect2(p.x - w / 2 - 12, p.y - size - 1 - up, w + 24, size * 1.45 + up), Color(PLATE, PLATE.a * col.a))
	text(c, p, t, size, col, true)

# 名札をひとつ頼む。far はこれより遠いといちばん淡くなる距離。出すかどうかは _draw_marks がまとめて決める
func mark(key: Object, pos: Vector3, label: String, col: Color, far: float) -> void:
	if g.near and g.near.landable and g.near.walled(g.cam.position - g.near.position, pos - g.near.position): return
	marks.append([key.get_instance_id(), pos, label, col, clampf(g.cam.position.distance_to(pos) / far, 0, 1)])

# 印と名は、視線の近くにあるものだけ。近いほど濃く、遠いほど淡い。板やボタンや、先に置いた名札には重ねない
func _draw_marks() -> void:
	var o := []; var mid := c.size / 2; var was := _seen; _seen = {}
	for m in marks:
		if g.cam.is_position_behind(m[1]): continue
		var s := g.cam.unproject_position(m[1]); var off := s.distance_to(mid) / (c.size.y * .5)
		var a := lerpf(1, FAINT, m[4])   # 遠くても、昼の空で字が読める濃さまで
		var held := was.has(m[0]); var way := 1 if off < (.62 if held else .55) else -1   # 視線に入れば現れ、外れれば消えていく
		if (held or way > 0) and Rect2(Vector2.ZERO, c.size).has_point(s): o.append([off + m[4] * .3 - (.15 if held else 0.0) + (0.0 if way > 0 else 9.0), m, s, a, way])   # 見えている名札を優先し、入れ替わりでちらつかせない
	o.sort_custom(func(x, y): return x[0] < y[0])
	for q in o:
		var m: Array = q[1]; var s: Vector2 = q[2]; var w := width(m[2], SMALL) + 24; var up := lift(m[2], SMALL)
		var box := Rect2(s.x - w / 2, s.y - 38 - up, w, 46 + up)
		if taken.any(func(t): return t.intersects(box)): continue
		var now := minf(was.get(m[0], 0.0) + _dt * 5 * q[4], 1)
		if now <= 0: continue
		taken.append(box); _seen[m[0]] = now
		var col := Color(m[3], q[3] * _seen[m[0]])   # 薄めるのは、現れるときと消えるときの短い間だけ
		_diamond(s, 7, col)
		c.draw_rect(Rect2(box.position, Vector2(w, 23 + up)), Color(PLATE, .7 * col.a)); text(c, s + Vector2(0, -21), m[2], SMALL, col.lerp(Color(1, 1, 1, col.a), .35), true, false)   # 淡いとき、縁取りは字をつぶすので付けない

func _diamond(s: Vector2, r: float, col: Color) -> void:
	ring(c, s, r, col, 1.5, 4)

# 画面の外の敵は、来る向きだけを小さな三角で示す
func _threat(pos: Vector3, col: Color) -> void:
	if not g.cam.is_position_behind(pos) and Rect2(Vector2.ZERO, c.size).has_point(g.cam.unproject_position(pos)): return
	var local: Vector3 = g.cam.global_transform.affine_inverse() * pos
	var v := Vector2(local.x, -local.y).normalized()
	if v == Vector2.ZERO: v = Vector2.DOWN
	var s := c.size / 2 + v * c.size.y * .34
	c.draw_mesh(_shape(0, 1, 3), null, Transform2D(v.orthogonal() * 7 / .866, v * -14 / 1.5, s + v * 14 / 3), col)   # 正三角形を、先まで 14、底の幅 14 に伸ばす。draw_primitive と draw_line は、ここでしか使わない描き方で、初めて出るコマが 0.3 秒ほど止まる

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
	if g.intro.on:   # 登場の場面の間は、飛ばし方だけを小さく出す
		if g.intro.skippable(): text(c, Vector2(sz.x / 2, sz.y - 34), Intro.HINT[int(Controls.touch or Controls.phone)], SMALL, Color(1, 1, 1, .9 * smoothstep(Intro.SKIP, Intro.SKIP + .4, g.intro.t)), true)
		return
	var me: Vector3 = g.cam.position
	var walking: bool = g.on_foot()
	marks.clear()
	if g.near:
		var p := g.near
		var best: City
		for ct in p.cities:
			if best == null or me.distance_to(p.position + ct.origin()) < me.distance_to(p.position + best.origin()): best = ct
		for ct in p.cities:
			var cp: Vector3 = p.position + ct.center * (p.R + ct.h + 60)
			if me.distance_to(cp) > 280 and (ct == best or p.body.theme == "earth" and g.alt > 600): mark(ct, cp, Names.of(ct.title), Color(1, .85, .95), 5000)
		var sight: Node3D   # いちばん近い自然遺産の名前
		for n in p.wonders:
			if sight == null or me.distance_to(p.position + n.position) < me.distance_to(p.position + sight.position): sight = n
		if sight and me.distance_to(p.position + sight.position) < 2500: mark(sight, p.position + sight.position + sight.basis.y * (sight.get_meta("top") + 15.0), Names.of(sight.get_meta("name")), Color(.8, 1, .85), 2500)
	# 名札より先に決まっている所: 技の絵、説明、計器、ボタン、案内、せりふ
	var spells := spell_rect(0, 0).merge(spell_rect(Magic.SCHOOLS - 1, 2)).grow(5).expand(Vector2(KEY_X, 40)); taken = [spells, credit.get_rect()] + _pads()
	var pr: String = g.prompt(); var pw := width(pr, 22) / 2 + 12
	var pat := Vector2(sz.x / 2, sz.y * .88)
	for b in _pads(): if b.intersects(Rect2(pat.x - pw, pat.y - 24, pw * 2, 34)): pat.x = b.position.x - pw - 10   # 長い案内は、ボタンの左へ寄せる
	if pr != "": taken.append(Rect2(pat.x - pw, pat.y - 24, pw * 2, 34))
	var lines := []; var y := 70.0 if sz.x > 1500 else 190.0   # 文字を大きくすると左右の欄にぶつかるので下げる
	for m in msgs.filter(func(m): return m[2]):
		for l in m[0].split("\n"):
			lines.append([l, y, minf(1, m[1])]); var lw := width(l, 20) + 24; taken.append(Rect2((sz.x - lw) / 2, y - 21, lw, 30)); y += 30
		y += 6
	var help_a := minf(help_t, 1) if help else 0.0; var hw := 0.0
	var right := sz.x - 16 + (Touch.TOP[-1][2].x - 42 if Controls.touch else 0.0)   # 触る操作では、右上のボタンの左へ
	var ls := _fold(Controls.guide(walking), right - spells.end.x - 36)
	for l in ls: hw = maxf(hw, width(l, 15))
	var hr := Rect2(right - hw - 28, 24, hw + 28, ls.size() * 25 + 16)
	if help_a > 0: taken.append(hr)
	if name_t > 0: _draw_name(hr if help_a > 0 else Rect2())
	if not _waiting(): pointer.draw(self)   # 名札より先に場所を取り、名札のほうがよける
	_draw_marks()
	if g.near:
		for f in g.monsters.threats(g.cam.position - g.near.position): if f.ward == "": _threat(g.near.position + f.heart(), Color(1, .45, .35))   # どれだけ弱ったかは、体のひびと砕けた殻が見せる
		var aim: Monsters.Foe = g.monsters.ahead(g.magic._eye(), g.magic._look(), Arcana.FAR) if g.on_foot() else null
		if aim and not g.cam.is_position_behind(g.near.position + aim.heart()):   # 技が狙う敵に、四隅の照準の印
			var at := g.cam.unproject_position(g.near.position + aim.heart())
			for i in 4: var d := Vector2(1, 0).rotated(i * PI / 2 + PI / 4); var e := d * 7; var n := d.orthogonal() * 1.5; c.draw_mesh(_shape(0, 1, 4), null, Transform2D(n + e, n - e, at + d * 33), Color(1, .85, .4, .9))   # 幅 3、長さ 14 の棒
	# 照準
	if walking or g.mode == Game.Mode.FLY: disc(c, sz / 2, 2, Color(1, 1, 1, .7))
	if pr != "": caption(pat, pr, 22)
	for l in lines: caption(Vector2(sz.x / 2, l[1]), l[0], 20, Color(1, 1, 1, l[2]))
	if help_a > 0:
		c.draw_rect(hr, Color(PLATE, PLATE.a * help_a))
		for i in ls.size(): text(c, hr.position + Vector2(14, 26 + i * 25), ls[i], 15, Color(1, 1, 1, help_a))
	if flash > 0: c.draw_rect(Rect2(Vector2.ZERO, sz), Color(.85, .8, 1, flash * .7 * Settings.flash))
	if veil > 0: _between(sz)

# 移る間の眺め: 雲の中を、行き先へ飛んでいく。初めての所では数秒かかるので、止まって見えないように、動きはコマ数でなく時計で進める
static var _puff: ImageTexture
func _between(sz: Vector2) -> void:
	if _puff == null: _puff = _cloud()
	c.draw_rect(Rect2(Vector2.ZERO, sz), Color(SKY, veil)); var mid := sz * Vector2(.5, .46)
	for q: Array in wisps(Time.get_ticks_msec() / 1000.0):
		c.draw_set_transform(mid + q[0] * sz.y, q[1], Vector2.ONE * q[2] * sz.y); c.draw_texture_rect(_puff, Rect2(-1, -1, 2, 2), false, Color(q[4], q[3] * veil))
	c.draw_set_transform(Vector2.ZERO)
	if bound: caption(sz * Vector2(.5, .5), bound, 26, Color(1, 1, 1, veil))
# sec 秒の時の雲: [まん中からの隔たり (画面の高さが 1)、傾き、大きさ、濃さ、色] の列。遠くで生まれ、大きくなりながら外へ流れる。手前ほど後に描く
static func wisps(sec: float) -> Array:
	var out := range(44).map(func(i: int) -> Array:
		var any := func(k: int) -> float: return fposmod(sin(i * 12.9898 + k * 78.233) * 43758.5453, 1.0)
		var k := fposmod(sec * .4 + any.call(1), 1.0); var near := 1 / lerpf(1, .08, k)
		return [Vector2.from_angle((i + any.call(2)) * 2.4) * (.1 + .34 * any.call(3)) * near, any.call(6) * TAU, (.07 + .08 * any.call(4)) * near, smoothstep(0, .35, k) * (1 - smoothstep(.75, 1, k)) * (.4 + .4 * any.call(5)), Color(.47, .58, .71) if i % 4 == 0 else Color(.96, .98, 1)])
	out.sort_custom(func(a: Array, b: Array) -> bool: return a[2] < b[2]); return out
# 雲ひとつ: まん中ほど濃い丸を、むらで崩す
static func _cloud() -> ImageTexture:
	const N := 96; var im := Image.create(N, N, false, Image.FORMAT_RGBA8); var rough := FastNoiseLite.new(); rough.seed = 4; rough.frequency = .045
	for y in N: for x in N:
		var far := Vector2(x + .5 - N / 2.0, y + .5 - N / 2.0).length() / (N / 2.0)
		im.set_pixel(x, y, Color(1, 1, 1, smoothstep(.08, .85, (1 - far) * 1.15 + rough.get_noise_2d(x, y) * .75) * smoothstep(1, .7, far)))
	return ImageTexture.create_from_image(im)

# 説明の行を、幅 room に入るように「・」で折る。文字を大きくした小さな画面では、左上の技の絵に重なるため
func _fold(ls: Array, room: float) -> Array:
	var out := []
	for l: String in ls:
		var now := ""
		for q in l.split(" ・ "):
			var more := q if now == "" else now + " ・ " + q
			if now != "" and width(more, 15) > room: out.append(now); now = q
			else: now = more
		out.append(now)
	return out

# 技を替えた時だけ、その名を、絵の段の右に短く出す。説明とぶつかるなら、絵の下に
func _draw_name(help_at: Rect2) -> void:
	var m := g.magic; var t := m.current.title; var i := m.current.school; var n := m.shelf().filter(func(s: Magic.Spell) -> bool: return s.school == i).size()
	var last := spell_rect(i, n - 1); var at := Vector2(last.end.x + 14, last.get_center().y + 6); var box := Rect2(at - Vector2(4, 19), Vector2(width(t, 18) + 8, 26))
	if box.intersects(help_at): at = Vector2(spell_rect(0, 0).position.x, spell_rect(Magic.SCHOOLS - 1, 0).end.y + 28); box.position = at - Vector2(4, 19)
	taken.append(box); for edge in [true, false]: text(c, at, t, 18, Color(1, 1, 1, minf(name_t / .5, 1) * (1 - .65 * m.hush)), false, edge)   # 細い字は縁の色がにじんで灰色に見えるので、白を重ねる

# 1〜3 のキーで選ぶ操作か。パッドと触る操作では、数字を出さない
static func _keys() -> bool: return not (Controls.pad or Controls.touch or Controls.phone)
const KEY_X := 14.0          # その数字の左端
func _draw_magic() -> void:
	var m := g.magic; var lit := (1 - .65 * m.hush) * absf(1 - 2 * m.turn)   # 街の中では使えないので、静かに暗くなる
	var all := m.shelf(); var now := m.current   # 閉じた場所を出入りすると、前の絵が薄れてから、次の絵が浮かぶ
	if m.turn < .5: all = m.spells if m.nook else m.inner; now = m.outer if m.nook else m.inner[m.current.school]
	for i in Magic.SCHOOLS:   # 系統ごとに一段。絵だけを並べ、選んでいるものを枠で示す
		if _keys(): text(book, Vector2(KEY_X, spell_rect(i, 0).get_center().y + 5), str(i + 1), 15, Color(1, 1, 1, .8 * lit))
		var own := all.filter(func(s): return s.school == i)
		for k in own.size():
			var r := spell_rect(i, k); var pick: bool = own[k] == now
			if pick: for q: Array in [[4, Color(0, 0, 0, .45 * lit)], [2, Color(1, 1, 1, lit)]]: book.draw_rect(r.grow(2), q[1], false, q[0])
			book.draw_mesh(_icon(own[k].name), null, Transform2D(0, r.get_center()), Color(1, 1, 1, lit if pick else .75 * lit))

# 技の一覧の、i 段目 k 番目の絵の枠
func spell_rect(i: int, k: int) -> Rect2: return Rect2(36 + k * 44, 30 + i * 42, 36, 36)

# 画面の p にある技。なければ null (触る操作で、絵をじかに選ぶ)
func spell_at(p: Vector2) -> Magic.Spell:
	for i in Magic.SCHOOLS:
		var own := g.magic.shelf().filter(func(s): return s.school == i)
		for k in own.size(): if spell_rect(i, k).grow(4).has_point(p): return own[k]
	return null

# 技の絵。色ではなく形で見分ける。一度だけ作って置く (わけは fresh)。板を敷かないので、明るい空や雪でも見えるように、暗い縁を外へ薄めて重ねる
static var _icons := {}
static func _icon(id: String) -> ArrayMesh:
	if _icons.has(id): return _icons[id]
	const R := 14.0; var parts := []   # [点の列, 線の太さ (面なら 0)]
	var L := func(pts: Array, w := 2.0) -> void: parts.append([PackedVector2Array(pts.map(func(q: Vector2) -> Vector2: return q * R)), w])   # 線
	var F := func(pts: Array) -> void: parts.append([PackedVector2Array(pts.map(func(q: Vector2) -> Vector2: return q * R)), 0.0])   # 面
	var A := func(p: Vector2, r: float, from: float, to: float, w: float) -> void:   # 弧。輪は、半分ずつ
		var n := ceili((to - from) / PI - .01)
		for h in n: L.call(range(17).map(func(k: int) -> Vector2: return p + Vector2.from_angle(lerpf(from, to, (h + k / 16.0) / n)) * r), w)
	var D := func(p: Vector2, r: float) -> void: F.call(range(20).map(func(k: int) -> Vector2: return p + Vector2.from_angle(k * TAU / 20) * r))   # 丸
	match id:
		"巨星隕墜":   # 尾を引いて落ちる隕石
			D.call(Vector2(-.3, .35), .55)
			for k in 3: L.call([Vector2(.1 + k * .3, -.05 + k * .12), Vector2(.75 + k * .12, -.95 + k * .3)])
		"暗黒太陽崩壊":   # 輪だけの黒い太陽と、吸いこまれる筋
			A.call(Vector2.ZERO, .55, 0, TAU, 2.5)
			for k in 8: var d := Vector2.RIGHT.rotated(k * TAU / 8); L.call([d * .8, d * 1.1])
		"岩塊崩落":   # 角ばった岩と、こぼれるかけら
			F.call([Vector2(-.8, -.1), Vector2(-.35, -.85), Vector2(.5, -.8), Vector2(.9, -.15), Vector2(.4, .4), Vector2(-.45, .35)])
			F.call([Vector2(-.6, .65), Vector2(-.3, .6), Vector2(-.45, .95)]); F.call([Vector2(.2, .7), Vector2(.55, .65), Vector2(.4, 1)])
		"万象再生":   # 陣の輪と、芽
			A.call(Vector2.ZERO, .95, 0, TAU, 1.5)
			L.call([Vector2(0, .6), Vector2(0, -.1)]); L.call([Vector2(0, .1), Vector2(-.5, -.4)]); L.call([Vector2(0, -.1), Vector2(.5, -.6)])
		"千樹縛鎖":   # 地面から噴き上がる根
			L.call([Vector2(-1, .9), Vector2(1, .9)], 1.5)
			for k in 3: var x := (k - 1) * .6; L.call([Vector2(x, .9), Vector2(x + .25, .3), Vector2(x - .2, -.3), Vector2(x + .1, -.9 + absf(x) * .6)], 2.5)
		"次元断裂":   # 斜めに断たれてずれた面
			F.call([Vector2(-.9, -.75), Vector2(.35, -.75), Vector2(-.9, .5)]); F.call([Vector2(.9, .75), Vector2(-.35, .75), Vector2(.9, -.5)])
		"天断大刃":   # 横一文字の弧
			A.call(Vector2(0, .9), 1.3, PI * 1.2, PI * 1.8, 4)
			L.call([Vector2(-.9, .55), Vector2(.9, .55)], 1.5)
		"光矢奔流":   # 両わきから奥の一点へ向かう、両端のとがった楕円の群れ。奥ほど小さい
			for q in [[Vector2(-.72, .5), .5], [Vector2(.72, .5), .5], [Vector2(-.62, -.42), .36], [Vector2(.62, -.42), .36], [Vector2(0, .82), .3], [Vector2(0, -.02), .16]]:
				var to: Vector2 = (Vector2(0, -.12) - q[0]).normalized() * q[1]; var side := to.orthogonal() * .38
				F.call([q[0] - to, q[0] - to * .45 + side * .8, q[0] + side, q[0] + to * .45 + side * .8, q[0] + to, q[0] + to * .45 - side * .8, q[0] - side, q[0] - to * .45 - side * .8])
		"こだま":   # 床の線と、跳ねた敷石、走る輪
			L.call([Vector2(-1, .85), Vector2(1, .85)], 1.5); F.call([Vector2(-.3, .1), Vector2(.25, -.1), Vector2(.38, .25), Vector2(-.18, .45)])
			for k in 2: A.call(Vector2(0, .85), 1.05 + k * .5, PI * 1.22, PI * 1.78, 2)
		"水の糸":   # 柱を回り込む一筋と、先のひび
			L.call([Vector2(.05, -.95), Vector2(.05, .95)], 5)
			L.call(range(13).map(func(k: int) -> Vector2: var u := k / 12.0; return Vector2(lerpf(-1, .75, u), .75 - 1.1 * u + sin(u * PI) * .55)))
			for k in 3: L.call([Vector2(.75, -.35), Vector2(.75, -.35) + Vector2.from_angle(-1.5 + k * .75) * .42], 1.5)
		"かけらの刃":   # 低く走る三枚の薄い石
			for k in 3: var y := (k - 1) * .6; var x := -.25 * k + .2; F.call([Vector2(x - .75, y + .1), Vector2(x - .2, y - .17), Vector2(x + .75, y - .12), Vector2(x + .05, y + .16)])
		"万剣降臨":   # 切っ先を下に降る三本の剣
			for k in 3: var x := (k - 1) * .65; var y := absf(k - 1) * -.25; L.call([Vector2(x, y - .7), Vector2(x, y + .9)], 2.5); L.call([Vector2(x - .22, y - .35), Vector2(x + .22, y - .35)])
	var v := PackedVector2Array(); var col := PackedColorArray(); var ix := PackedInt32Array()
	for q: Array in [[3.0, Color(0, 0, 0, .14)], [2.2, Color(0, 0, 0, .3)], [1.4, Color(0, 0, 0, .55)], [.4, Color(1, 1, 1, .5)], [0.0, Color.WHITE]]:
		for part: Array in parts:
			var pts: PackedVector2Array = part[0]; if part[1] == 0 and Geometry2D.is_polygon_clockwise(pts): pts.reverse()
			for poly: PackedVector2Array in Geometry2D.offset_polygon(pts, q[0], Geometry2D.JOIN_ROUND) if part[1] == 0 else Geometry2D.offset_polyline(pts, part[1] / 2 + q[0], Geometry2D.JOIN_ROUND, Geometry2D.END_BUTT if q[0] == 0 else Geometry2D.END_ROUND):
				for i in Geometry2D.triangulate_polygon(poly): ix.append(v.size() + i)
				for p in poly: v.append(p); col.append(q[1])
	var all := []; all.resize(Mesh.ARRAY_MAX); all[Mesh.ARRAY_VERTEX] = v; all[Mesh.ARRAY_COLOR] = col; all[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, all); _icons[id] = m; return m
