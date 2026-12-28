class_name Hud extends CanvasLayer
var g: Game
var c := Control.new()
var warp := ColorRect.new()
var map := Control.new()
var panel := VBoxContainer.new()
var font := SystemFont.new()
var msgs: Array = []
var flash := 0.0             # 魔法の白い光
var touched := false         # ブラウザで一度でもクリックしたか
var fade := 0.0              # 1で暗転
var help := true
var map_open := false
var menu := Menu.new()
var map_c := Vector2.ZERO
var zoom := 2.2
var sel := -1
var jump_btn := Button.new()
var info := Label.new()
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
	for n in [warp, c, map]:
		add_child(n)
		n.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		n.mouse_filter = Control.MOUSE_FILTER_IGNORE
		n.theme = th
	warp.visible = false
	c.draw.connect(_draw_hud)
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
		var id := sel
		g.set_map(false)
		g.jump(id))
	panel.add_child(jump_btn)
	var home := Button.new()
	home.text = "地球へ帰還する"
	home.pressed.connect(func(): sel = Galaxy.START; _refresh(); if not jump_btn.disabled: jump_btn.pressed.emit())
	panel.add_child(home)
	menu.g = self.g; menu.theme = th
	add_child(menu)

# 案内や通知は記録するだけで、画面には出さない。show を立てた文(せりふ・伝承・観察)だけ出す
func say(t: String, sec: float, show := false) -> void:
	msgs.append([t, sec, show])
	if msgs.size() > 5: msgs.pop_front()

func set_warp(k: float, white: float) -> void:
	warp.visible = k > 0 or white > 0
	warp.material.set_shader_parameter("k", k)
	warp.material.set_shader_parameter("white", white)
	warp.material.set_shader_parameter("size", c.size)

func tick(dt: float) -> void:
	flash = maxf(0, flash - dt * 2)
	for m in msgs: m[1] -= dt
	msgs = msgs.filter(func(m): return m[1] > 0)
	c.queue_redraw()
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED: touched = true
	if map_open: _pad_map(dt); map.queue_redraw()

func text(ci: Control, p: Vector2, t: String, size := 17, col := Color.WHITE, center := false, wrap := -1.0) -> void:
	t = Controls.glyphs(t); size = maxi(size, SMALL)
	if wrap > 0:   # 幅に収まらなければ折り返す(二行まで)。日本語は空白がないので、どの字の間でも折る
		for outline in [true, false]:
			if outline: ci.draw_multiline_string_outline(font, p, t, HORIZONTAL_ALIGNMENT_LEFT, wrap, size, 2, 4, Color(0, 0, 0, .85 * col.a), TextServer.BREAK_MANDATORY | TextServer.BREAK_GRAPHEME_BOUND)
			else: ci.draw_multiline_string(font, p, t, HORIZONTAL_ALIGNMENT_LEFT, wrap, size, 2, col, TextServer.BREAK_MANDATORY | TextServer.BREAK_GRAPHEME_BOUND)
		return
	if center: p.x -= font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x / 2
	ci.draw_string_outline(font, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 4, Color(0, 0, 0, .85 * col.a))
	ci.draw_string(font, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)

func width(t: String, size: int) -> float: return font.get_string_size(Controls.glyphs(t), HORIZONTAL_ALIGNMENT_LEFT, -1, size).x

# 板を敷いた中央寄せの文字
func caption(p: Vector2, t: String, size: int, col := Color.WHITE) -> void:
	var w := width(t, size)
	c.draw_rect(Rect2(p.x - w / 2 - 12, p.y - size - 1, w + 24, size * 1.45), Color(PLATE, PLATE.a * col.a))
	text(c, p, t, size, col, true)

func dist_str(d: float) -> String:
	return "%.0f m" % d if d < 1000 else "%.1f km" % (d / 1000)

func marker(pos: Vector3, label: String, col: Color, size := 6.0, edge := false) -> void:
	var cam: Camera3D = g.cam
	var behind := cam.is_position_behind(pos)
	var s: Vector2 = cam.unproject_position(pos)
	var mid := c.size / 2
	var on := not behind and Rect2(0, 0, c.size.x, c.size.y * (.64 if g.ship.pit.visible else 1.0)).has_point(s)  # 計器盤には重ねない
	if not on:
		if not edge: return
		var local: Vector3 = cam.global_transform.affine_inverse() * pos
		var v := Vector2(local.x, -local.y).normalized()
		if v == Vector2.ZERO: v = Vector2.DOWN
		s = mid + v * mid.y * .82
		if g.ship.pit.visible: s.y = minf(s.y, c.size.y * .58)
		c.draw_colored_polygon(PackedVector2Array([s + v * 14, s + v.orthogonal() * 7, s - v.orthogonal() * 7]), col)
		text(c, s - v * 22 + Vector2(0, 5), label, 13, col, true)
		return
	c.draw_polyline(PackedVector2Array([s + Vector2(0, -size), s + Vector2(size, 0), s + Vector2(0, size), s + Vector2(-size, 0), s + Vector2(0, -size)]), col, 1.5, true)
	if label != "": text(c, s + Vector2(0, -size - 8), label, 14, col, true)

func bar(p: Vector2, w: float, k: float, col: Color, label: String) -> void:
	text(c, p + Vector2(0, -6), label, 14, Color(1, 1, 1, .8))
	c.draw_rect(Rect2(p, Vector2(w, 7)), Color(0, 0, 0, .5))
	c.draw_rect(Rect2(p, Vector2(w * clampf(k, 0, 1), 7)), col)

func _draw_hud() -> void:
	var sz := c.size
	if OS.has_feature("web") and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and not map_open and not (Controls.pad and touched) and not Controls.touch:   # ブラウザはクリックするまでマウスを使わせてくれない
		c.draw_rect(Rect2(0, sz.y / 2 - 50, sz.x, 84), Color(.02, .02, .08, .7))
		text(c, Vector2(sz.x / 2, sz.y / 2), "画面をクリックして操作を始める", 28, Color.WHITE, true)
	if g.mode == Game.Mode.WARP or map_open: return
	var me: Vector3 = g.cam.position
	var riding: bool = g.mode == Game.Mode.RIDE
	var walking: bool = g.on_foot()
	var pit: bool = g.ship.pit.visible
	for p in g.planets:
		var here: bool = p == g.near and p.landable and me.distance_to(p.position) < p.R * 2.2
		if here:
			var best: City
			for ct in p.cities:
				if best == null or me.distance_to(p.position + ct.origin()) < me.distance_to(p.position + best.origin()): best = ct
			for ct in p.cities:
				var cp: Vector3 = p.position + ct.center * (p.R + ct.h + 60)
				if me.distance_to(cp) > 280 and (ct == best or p.body.theme == "earth" and g.alt > 1500): marker(cp, "%s  %s" % [ct.title, dist_str(me.distance_to(cp))], Color(1, .85, .95), 7, ct == best)
			var sight: Node3D   # いちばん近い自然遺産の名前
			for n in p.wonders:
				if sight == null or me.distance_to(p.position + n.position) < me.distance_to(p.position + sight.position): sight = n
			if sight and me.distance_to(p.position + sight.position) < 2500: marker(p.position + sight.position + sight.basis.y * (sight.get_meta("top") + 15.0), "%s  %s" % [sight.get_meta("name"), dist_str(me.distance_to(p.position + sight.position))], Color(.8, 1, .85), 7, false)
			var lair: Node3D   # 番人がまだ眠っている遺構のうち、いちばん近いものだけ。画面の外なら縁に向きを出す
			for i in p.ruins.size():
				if not p.scars.wards.has("%d:%d:%d" % [p.sys_id, p.body.index, i]) and (lair == null or me.distance_to(p.position + p.ruins[i].position) < me.distance_to(p.position + lair.position)): lair = p.ruins[i]
			if lair and me.distance_to(p.position + lair.position) > 60: marker(p.position + lair.position * (1 + 50 / p.R), "遺構  " + dist_str(me.distance_to(p.position + lair.position)), Color(.75, .85, .95), 7, true)
		elif not walking and not (g.near and g.near.landable and g.alt < 300 and (p.position - me).dot(me - g.near.position) < 0):  # 地平線の下は出さない。歩いているときは景色を優先して出さない
			marker(p.position, "%s  %s  %s" % [p.body.name, p.body.label(), dist_str(me.distance_to(p.position) - p.R)], Color(CY, .75), 6, false)
	for w in g.wormholes if not walking else []:   # 近くのワームホールだけ
		if is_instance_valid(w.node) and is_instance_valid(w.to) and me.distance_to(w.node.global_position) < 40000: marker(w.node.global_position, "ワームホール ── %sへ  %s" % [w.to.body.name, dist_str(me.distance_to(w.node.global_position))], Color(.8, .6, 1), 6)
	if g.near and g.near.landable and g.alt < 500:
		for d in g.near.doors:
			var dd := me.distance_to(g.near.position + d.position)
			if dd < 800 and dd > 12: marker(g.near.position + d.position + d.basis.y * 5, "扉  " + dist_str(dd), Color(1, .8, .5, .9), 5)
	if walking: marker(g.ship.position, "宇宙船  " + dist_str(me.distance_to(g.ship.position)), Color(.7, 1, .7), 7, true)
	if g.near:
		for f in g.monsters.list:
			if f.dying < 0 and not f.asleep: marker(g.near.position + f.crown(), "%s  %d / %d" % ["■".repeat(clampi(ceili(10 * f.hp / f.row[5]), 0, 10)) + "□".repeat(10 - clampi(ceili(10 * f.hp / f.row[5]), 0, 10)), ceil(f.hp), f.row[5]], Color(1, .45, .35), 9, true)
		var aim: Monsters.Foe = g.monsters.ahead(g.magic._eye(), g.magic._look(), Arcana.FAR) if g.on_foot() else null
		if aim and not g.cam.is_position_behind(g.near.position + aim.heart()):   # 技が狙う敵に、四隅の照準の印
			var at := g.cam.unproject_position(g.near.position + aim.heart())
			for i in 4: var d := Vector2(1, 0).rotated(i * PI / 2 + PI / 4); c.draw_line(at + d * 26, at + d * 40, Color(1, .85, .4, .9), 3)
		for q in g.monsters.pops:   # 与えた傷が数字で浮かび上がる
			var wp: Vector3 = g.near.position + q[0] + q[0].normalized() * q[2] * 6
			if not g.cam.is_position_behind(wp): text(c, g.cam.unproject_position(wp), "%d" % q[1], 22 + mini(int(q[1] / 10), 30), Color(1, .92, .45, 1 - q[2] * q[2]), true)
	for e in g.combat.pirates: marker(e.position, "海賊 " + dist_str(me.distance_to(e.position)), Color(1, .35, .3), 13, true)
	# 照準
	if walking and not riding: c.draw_circle(sz / 2, 2, Color(1, 1, 1, .7))
	elif g.mode == Game.Mode.FLY:
		var aim: Vector3 = g.ship.position - g.ship.basis.z * 700
		if not g.cam.is_position_behind(aim):
			var s: Vector2 = g.cam.unproject_position(aim)
			c.draw_arc(s, 13, 0, TAU, 32, Color(CY, .8), 1.5, true)
			c.draw_circle(s, 1.8, CY)
	# 計器
	var b := sz.y - 40
	if riding or not walking and not pit:
		text(c, Vector2(sz.x - 230, b - 22), "速度  %.0f m/s" % g.speed(), 20)
		if g.alt < 20000: text(c, Vector2(sz.x - 230, b + 6), "高度  " + dist_str(maxf(0, g.alt)), 16, Color(1, 1, 1, .8))
	_draw_magic()
	var pr: String = g.prompt()
	if pr != "": caption(Vector2(sz.x / 2, sz.y * (.55 if pit else .88)), pr, 22)
	var y := 70.0 if sz.x > 1500 else 190.0   # 文字を大きくすると左右の欄にぶつかるので下げる
	for m in msgs.filter(func(m): return m[2]):
		for l in m[0].split("\n"):
			caption(Vector2(sz.x / 2, y), l, 20, Color(1, 1, 1, minf(1, m[1])))
			y += 30
		y += 6
	if help:
		var ls := Controls.guide(walking, riding, riding and g.mount.species.flies())
		var w := 0.0; var top := 95.0 if Controls.touch else 0.0   # 触る操作では、右上のボタンの下へ
		for l in ls: w = maxf(w, width(l, 15))
		c.draw_rect(Rect2(sz.x - w - 44, 24 + top, w + 28, ls.size() * 25 + 16), PLATE)
		for i in ls.size(): text(c, Vector2(sz.x - w - 30, 50 + top + i * 25), ls[i], 15)
	if flash > 0: c.draw_rect(Rect2(Vector2.ZERO, sz), Color(.85, .8, 1, flash * .7 * Settings.flash))
	if fade > 0: c.draw_rect(Rect2(Vector2.ZERO, sz), Color(0, 0, 0, fade))

const VIOLET := Color(.8, .7, 1)
func _draw_magic() -> void:
	var m := g.magic
	const ROW := 42.0; const BOX := 36.0
	c.draw_rect(Rect2(28, 24, 310, 18 + Magic.SCHOOLS.size() * ROW + 44), PLATE)
	for i in Magic.SCHOOLS.size():   # 系統ごとに一段。技は名前ではなく絵で並べ、選んでいるものを枠と地で示す
		var on := m.current.school == i; var y := 34.0 + i * ROW
		text(c, Vector2(40, y + 24), "%s%d %s" % ["▶ " if on else "    ", i + 1, Magic.SCHOOLS[i]], 15, VIOLET if on else Color(1, 1, 1, .75))
		var own := m.spells.filter(func(s): return s.school == i)
		for k in own.size():
			var r := spell_rect(i, k); var pick: bool = own[k] == m.current
			if pick: c.draw_rect(r.grow(3), Color(.8, .7, 1, .4)); c.draw_rect(r.grow(3), Color.WHITE, false, 2)
			else: c.draw_rect(r, Color(1, 1, 1, .08))
			_icon(own[k].name, r.get_center(), BOX * .36, Color.WHITE if pick else Color(1, 1, 1, .6))
	text(c, Vector2(40, 34 + Magic.SCHOOLS.size() * ROW + 16), m.current.note, 13, Color(1, 1, 1, .75), false, 276)   # 説明は二行ぶん
	for f in g.monsters.list:   # 巨神がいる間は、画面の下に大きな体力の帯
		if f.big() > 15 and f.dying < 0:
			var w := minf(c.size.x * .5, 760.0); var k := clampf(f.hp / f.row[5], 0, 1); var at := Vector2((c.size.x - w) / 2, c.size.y - 70)
			c.draw_rect(Rect2(at - Vector2(3, 3), Vector2(w + 6, 20)), Color(0, 0, 0, .6)); c.draw_rect(Rect2(at, Vector2(w * k, 14)), Color(1, .25, .1) if f.rage else Color(1, .5, .2))
			text(c, at + Vector2(w / 2, -10), "%d / %d" % [ceil(f.hp), f.row[5]], 14, Color(1, .85, .7), true)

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
	var L := func(pts: Array, w := 2.0): c.draw_polyline(PackedVector2Array(pts.map(func(q): return p + q * r)), col, w)
	var F := func(pts: Array): c.draw_colored_polygon(PackedVector2Array(pts.map(func(q): return p + q * r)), col)
	match id:
		"巨星隕墜":   # 尾を引いて落ちる隕石
			c.draw_circle(p + Vector2(-.3, .35) * r, r * .55, col)
			for k in 3: L.call([Vector2(.1 + k * .3, -.05 + k * .12), Vector2(.75 + k * .12, -.95 + k * .3)])
		"暗黒太陽崩壊":   # 輪だけの黒い太陽と、吸いこまれる筋
			c.draw_arc(p, r * .55, 0, TAU, 24, col, 2.5)
			for k in 8: var d := Vector2.RIGHT.rotated(k * TAU / 8); L.call([d * .8, d * 1.1])
		"岩塊崩落":   # 角ばった岩と、こぼれるかけら
			F.call([Vector2(-.8, -.1), Vector2(-.35, -.85), Vector2(.5, -.8), Vector2(.9, -.15), Vector2(.4, .4), Vector2(-.45, .35)])
			F.call([Vector2(-.6, .65), Vector2(-.3, .6), Vector2(-.45, .95)]); F.call([Vector2(.2, .7), Vector2(.55, .65), Vector2(.4, 1)])
		"万象再生":   # 陣の輪と、芽
			c.draw_arc(p, r * .95, 0, TAU, 24, col, 1.5)
			L.call([Vector2(0, .6), Vector2(0, -.1)]); L.call([Vector2(0, .1), Vector2(-.5, -.4)]); L.call([Vector2(0, -.1), Vector2(.5, -.6)])
		"千樹縛鎖":   # 地面から噴き上がる根
			L.call([Vector2(-1, .9), Vector2(1, .9)], 1.5)
			for k in 3: var x := (k - 1) * .6; L.call([Vector2(x, .9), Vector2(x + .25, .3), Vector2(x - .2, -.3), Vector2(x + .1, -.9 + absf(x) * .6)], 2.5)
		"次元断裂":   # 斜めに断たれてずれた面
			F.call([Vector2(-.9, -.75), Vector2(.35, -.75), Vector2(-.9, .5)]); F.call([Vector2(.9, .75), Vector2(-.35, .75), Vector2(.9, -.5)])
		"天断大刃":   # 横一文字の弧
			c.draw_arc(p + Vector2(0, .9) * r, r * 1.3, PI * 1.2, PI * 1.8, 16, col, 4)
			L.call([Vector2(-.9, .55), Vector2(.9, .55)], 1.5)
		"蒼穹貫光":   # 手もとの玉から、先へ広がって伸びる光条
			c.draw_circle(p + Vector2(-.7, .55) * r, r * .28, col); F.call([Vector2(-.6, .35), Vector2(.95, -.95), Vector2(.95, -.3), Vector2(-.45, .65)])
		"万剣降臨":   # 切っ先を下に降る三本の剣
			for k in 3: var x := (k - 1) * .65; var y := absf(k - 1) * -.25; L.call([Vector2(x, y - .7), Vector2(x, y + .9)], 2.5); L.call([Vector2(x - .22, y - .35), Vector2(x + .22, y - .35)])

# --- 星図 ---
func set_map(on: bool) -> void:
	map_open = on
	map.visible = on
	if on:
		zoom = minf(map.size.x - 400, map.size.y) / (Galaxy.RADIUS * 2.3)   # 星系は16。銀河がまるごと、左の説明の右に収まるように開く
		map_c = Vector2(-200 / zoom, 0)
		sel = -1
		_refresh()
		panel.get_child(2).grab_focus()   # パッドの十字キーで選べるように

# パッド: 右スティックで星図を動かし、中央にいちばん近い星を選ぶ。引き金で拡大縮小
func _pad_map(dt: float) -> void:
	var zoom_in := Input.get_axis("boost", "fire") if Controls.pad else 0.0
	if zoom_in != 0: zoom = clampf(zoom * exp(zoom_in * dt * 1.5), .35, 8)
	var v := Input.get_vector("look_left", "look_right", "look_up", "look_down")
	if v == Vector2.ZERO: return
	map_c += v * 500 * dt / zoom
	_select(map.size / 2)

func _select(at: Vector2) -> void:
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
	info.text = "右スティックで星を選択\nLT/RT: 拡大縮小\n十字キーと決定で実行" if Controls.pad else "星をクリックして選択\nホイール: 拡大縮小\nドラッグ: 移動"
	if sel >= 0:
		var s: Galaxy.System = g.progress.systems[sel]
		var err: String = g.jump_error(sel)
		info.text = "%s\n距離 %.0f 光年\n%s" % [s.name, g.progress.distance(sel), ("訪問済み" if g.progress.has_visited(sel) else "未踏の星系")]
		var ws := []
		for b in Galaxy.bodies(sel, ""): if b.theme != "": ws.append("・" + Themes.INFO[b.theme].jp)
		info.text += "\n" + "\n".join(ws.slice(0, 6)) + ("\n  ほか%d" % (ws.size() - 6) if ws.size() > 6 else "")
		jump_btn.disabled = err != ""
		jump_btn.text = err if err != "" else "ワープする"

func _map_input(ev: InputEvent) -> void:
	if ev is InputEventMouseMotion and ev.button_mask & MOUSE_BUTTON_MASK_LEFT:
		map_c -= ev.relative / zoom
	elif ev is InputEventPanGesture:
		zoom = clampf(zoom * (1 - ev.delta.y * .05), .35, 8)
	elif ev is InputEventMagnifyGesture:
		zoom = clampf(zoom * ev.factor, .35, 8)
	elif ev is InputEventMouseButton and ev.pressed:
		if ev.button_index == MOUSE_BUTTON_WHEEL_UP: zoom = minf(8, zoom * 1.1)
		elif ev.button_index == MOUSE_BUTTON_WHEEL_DOWN: zoom = maxf(.35, zoom / 1.1)
		elif ev.button_index == MOUSE_BUTTON_LEFT:
			_select(ev.position)

func _draw_map() -> void:
	map.draw_rect(Rect2(Vector2.ZERO, map.size), Color(.01, .015, .04, .94))
	var core := _scr(Vector3.ZERO)
	for i in 12: map.draw_circle(core, (12 - i) * 16 * zoom, Color(1, .6, .3, .018))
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
		var p := _scr(g.progress.systems[sel].pos)
		map.draw_arc(p, 12, 0, TAU, 32, Color.WHITE, 2, true)
		map.draw_line(hp, p, Color(1, 1, 1, .4), 1, true)
	map.draw_rect(Rect2(15, 15, 370, 440), Color(.03, .06, .12, .85))
	text(map, Vector2(30, 55), "星図", 24, CY)
