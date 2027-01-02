class_name Touch extends Control
# スマホ・タブレットの操作。画面に触れると現れ、左側をなぞると移動、右側をなぞると視点、丸いボタンで各動作。
# ゲームへは controls.gd の動作名で伝えるので、キーボードやパッドと同じ道を通る。
# ponytail: 一度触れたら触る操作のまま(マウスへは戻らない)。両方を使う機器で困ったら、本物のマウス入力で戻す
const STICK := 95.0          # スティックを倒しきる距離
# [動作, ラベル, 右下からの位置, 半径, 押している間ずっと効くか]。上段は右上からの位置
const PADS := [
	["jump", "跳", Vector2(-330, -105), 60.0], ["cast", "技", Vector2(-150, -150), 82.0],
	["dodge", "避", Vector2(-300, -265), 50.0], ["interact", "", Vector2(-275, -410), 48.0], ["boost", "走", Vector2(-490, -85), 44.0]]
const LOW := Vector2(-420, -230)   # 縦が短い時の interact の場所。「避」の左
const SETTLE := .35          # interact の文字が変わってから、押せるまで (秒)。変わる瞬間の指で、違うことをさせない
const TOP := [["pause", "≡", Vector2(-60, 60)], ["view", "鳥", Vector2(-155, 60)], ["help", "説", Vector2(-250, 60)], ["map", "", Vector2(-345, 60)]]
var g: Game
var font: Font
var _roles := {}             # 指の番号 → "stick" / "look" / ボタンの動作名
var _from := Vector2.ZERO    # スティックの中心
var _tilt := Vector2.ZERO
var _run := false            # 「走」は押すたびに切り替わる
var _word := ""              # interact のボタンに出している、いまできること (main.gd の Action)。空なら出さない
var _age := 0.0              # それが変わってからの秒

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS; visible = false

func _buttons() -> Array:    # [動作, ラベル, 中心, 半径]
	var o := []
	var fly: bool = g.mode == Game.Mode.FLY
	for b in PADS:   # 飛んでいる間は使わないものを出さない
		var act: bool = b[0] == "interact"; if act and _word == "": continue
		if not (fly and b[0] in ["jump", "dodge"]): o.append([b[0], _word if act else b[1], size + (LOW if act and size.y < 570 else b[2]), b[3]])   # 文字を大きくすると画面の縦が短くなり、上段の「鳥」に重なる
	for b in TOP: if not (fly and b[0] == "view"): o.append([b[0], b[1], Vector2(size.x + b[2].x, b[2].y), 42.0])
	return o

func _send(a: String, on: bool) -> void:
	var e := InputEventAction.new(); e.action = a; e.pressed = on; Input.parse_input_event(e)

func _drop() -> void:        # 指をすべて離したことにする
	for r in _roles.values(): if not r in ["stick", "look", "boost"]: _send(r, false)
	_roles.clear(); _move(Vector2.ZERO)

func _move(v: Vector2) -> void:
	_tilt = v
	for q in [["right", v.x], ["left", -v.x], ["back", v.y], ["forward", -v.y]]:
		if q[1] > .15: Input.action_press(q[0], q[1])
		else: Input.action_release(q[0])

func _input(ev: InputEvent) -> void:
	if ev is InputEventScreenTouch and not Controls.touch:
		Controls.touch = true; visible = true
		g._fit_scale(); g.hud.help = false   # 説明は「説」で出す。小さな画面をふさがない
	if not Controls.touch: return
	if g.hud.covered():
		if not _roles.is_empty(): _drop()
		return
	if ev is InputEventScreenTouch and ev.pressed:
		var hit := _buttons().filter(func(b): return ev.position.distance_to(b[2]) < b[3] * 1.15 and (b[0] != "interact" or _age >= SETTLE and _now() == _word))
		var spell := g.hud.spell_at(ev.position)   # 魔法は、左上の一覧の絵をじかに触って選ぶ
		if spell: g.magic.current = spell
		elif not hit.is_empty():
			var a: String = hit[0][0]
			if a == "boost": _run = not _run; _send(a, _run)
			else: _send(a, true)
			_roles[ev.index] = a
		elif ev.position.x < size.x * .4 and ev.position.y > size.y * .3 and not "stick" in _roles.values(): _roles[ev.index] = "stick"; _from = ev.position
		else: _roles[ev.index] = "look"
	elif ev is InputEventScreenTouch and _roles.has(ev.index):
		var r: String = _roles[ev.index]; _roles.erase(ev.index)
		if r == "stick": _move(Vector2.ZERO)
		elif not r in ["look", "boost"]: _send(r, false)
	elif ev is InputEventScreenDrag and _roles.get(ev.index) == "stick": _move(((ev.position - _from) / STICK).limit_length(1))
	elif ev is InputEventScreenDrag and _roles.get(ev.index) == "look": g.mouse += Controls._tune(ev.relative * 1.3)

# 地球の印: 輪と、経線と、赤道
func _globe(p: Vector2, r: float, col: Color) -> void:
	Hud.ring(self, p, r, col, 2)
	draw_mesh(Hud._shape(r, 2, 48), null, Transform2D(Vector2(.42, 0), Vector2(0, 1), p), col); draw_rect(Rect2(p - Vector2(r, 1), Vector2(r * 2, 2)), col)

func _now() -> String: var a := g.action(); return a.word if a else ""

func _process(dt: float) -> void:
	if not visible: return
	var now := _now(); _age = _age + dt if now == _word else 0.0; _word = now
	if Hud.fresh(self, [size, get_tree().root.content_scale_factor, g.mode == Game.Mode.FLY, g.hud.covered(), g.magic.hush, _run, _word, _roles.values(), _from, _tilt]): queue_redraw()   # 毎コマは描き直さない (わけは hud.gd)

func _draw() -> void:
	if g.hud.covered(): return
	for b in _buttons():
		var on: bool = b[0] in _roles.values() or (b[0] == "boost" and _run)
		var lit: float = 1 - .65 * g.magic.hush if b[0] == "cast" else 1.0   # 技を使えない街の中では、静かに暗くなる
		Hud.disc(self, b[2], b[3], Color(1, 1, 1, (.3 if on else .1) * lit)); Hud.ring(self, b[2], b[3], Color(1, 1, 1, (.9 if on else .45) * lit), 3 if on else 2)
		if b[0] == "map": _globe(b[2], 17, Color(1, 1, 1, .85)); continue
		var fs := int(b[3] * (.75 if b[1].length() == 1 else .42)); var w := font.get_string_size(b[1], HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(font, b[2] + Vector2(-w / 2, fs * .36), b[1], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 1, 1, .85 * lit))
	if "stick" in _roles.values():
		Hud.ring(self, _from, STICK, Color(1, 1, 1, .4), 2); Hud.disc(self, _from + _tilt * STICK, 42, Color(1, 1, 1, .3))
	if size.y > size.x:
		var t := "横向きにすると遊びやすくなります"; var w := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
		draw_string(font, Vector2((size.x - w) / 2, size.y * .42), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 22)
