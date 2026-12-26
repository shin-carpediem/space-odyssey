class_name Menu extends Control
# 一時停止と設定。開いている間は世界が止まる。
var g: Game
var box := VBoxContainer.new()
var first: Button
var full: CheckButton

func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	visible = false
	var shade := ColorRect.new(); shade.color = Color(.01, .015, .04, .82)
	add_child(shade); shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var mid := CenterContainer.new()
	add_child(mid); mid.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mid.add_child(box)
	box.custom_minimum_size.x = 560
	box.add_theme_constant_override("separation", 10)
	var t := Label.new(); t.text = "一時停止"; t.add_theme_font_size_override("font_size", 30)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(t)
	first = _button("ゲームに戻る", close)
	_slider("音楽", "music", 0, 1.5); _slider("効果音", "sfx", 0, 1)
	_slider("視点の速さ", "look", .2, 3)
	_slider("画面の揺れ", "shake", 0, 1); _slider("閃光の強さ", "flash", 0, 1)
	_slider("文字の大きさ", "text", 1, 1.25, .05)
	_check("視点の上下を逆にする", Settings.invert, func(v): Settings.invert = v)
	_check("会心の映像を流す", Settings.movie, func(v): Settings.movie = v)
	if not OS.has_feature("web"):   # ブラウザは全画面も終了もブラウザの操作で足りる
		full = _check("全画面", DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN, func(_v): Game.toggle_fullscreen())
		_button("セーブして終了", func(): Settings.save(); g.progress.save(); get_tree().quit())

func open() -> void:
	visible = true
	if full: full.set_pressed_no_signal(DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN)   # F11 で変わっていることがある
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	first.grab_focus()

func close() -> void:
	visible = false
	get_tree().paused = false
	Input.action_release("jump")   # 決定ボタンはジャンプと同じ。戻った途端に跳ばないように
	g.held = false   # ブラウザはパッドの操作ではマウスを渡さない。それを ESC と取り違えて開き直さないように
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if g.progress.save_enabled: Settings.save()

func _input(ev: InputEvent) -> void:
	if not visible: return
	Controls.watch(ev)
	if ev.is_action_pressed("pause") or ev.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()

func _button(t: String, run: Callable) -> Button:
	var b := Button.new()
	b.text = t; b.pressed.connect(run)
	box.add_child(b)
	return b

func _check(t: String, v: bool, run: Callable) -> CheckButton:
	var b := CheckButton.new()
	b.text = t; b.button_pressed = v; b.toggled.connect(run)
	box.add_child(b)
	return b

func _slider(t: String, key: String, lo: float, hi: float, step := .1) -> void:
	var row := HBoxContainer.new(); var name_l := Label.new(); var s := HSlider.new(); var val := Label.new()
	var me := Settings.new()
	name_l.custom_minimum_size.x = 190; val.custom_minimum_size.x = 70
	val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	s.min_value = lo; s.max_value = hi; s.step = step; s.value = me.get(key)
	s.size_flags_horizontal = SIZE_EXPAND_FILL; s.size_flags_vertical = SIZE_SHRINK_CENTER
	var show_it := func(): name_l.text = ("▶ " if s.has_focus() else "    ") + t; val.text = "%d%%" % roundi(s.value * 100)
	show_it.call()
	s.focus_entered.connect(show_it); s.focus_exited.connect(show_it)
	s.value_changed.connect(func(v):
		me.set(key, v); Settings.apply(); show_it.call()
		if key == "sfx": g.sfx.play("pick"))
	for n in [name_l, s, val]: row.add_child(n)
	box.add_child(row)
