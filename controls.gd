class_name Controls
# 操作の割り当て。ゲームは動作の名前だけを読み、キーボード・マウスとゲームパッドの違いはここに閉じ込める。
# 動作: [キー, マウスのボタン, パッドのボタン, パッドの軸(正負で向き)]
const NONE := -1
const MAP := {
	"forward": [KEY_W, 0, NONE, -(JOY_AXIS_LEFT_Y + 1)], "back": [KEY_S, 0, NONE, JOY_AXIS_LEFT_Y + 1],
	"left": [KEY_A, 0, NONE, -(JOY_AXIS_LEFT_X + 1)], "right": [KEY_D, 0, NONE, JOY_AXIS_LEFT_X + 1],
	"look_up": [0, 0, NONE, -(JOY_AXIS_RIGHT_Y + 1)], "look_down": [0, 0, NONE, JOY_AXIS_RIGHT_Y + 1],
	"look_left": [0, 0, NONE, -(JOY_AXIS_RIGHT_X + 1)], "look_right": [0, 0, NONE, JOY_AXIS_RIGHT_X + 1],
	"boost": [KEY_SHIFT, 0, NONE, JOY_AXIS_TRIGGER_LEFT + 1], "fire": [0, MOUSE_BUTTON_LEFT, NONE, JOY_AXIS_TRIGGER_RIGHT + 1],
	"jump": [KEY_SPACE, 0, JOY_BUTTON_A, 0], "interact": [KEY_F, 0, JOY_BUTTON_X, 0],
	"dodge": [KEY_E, 0, JOY_BUTTON_B, 0], "release": [KEY_R, 0, JOY_BUTTON_LEFT_STICK, 0], "cast": [KEY_Q, MOUSE_BUTTON_RIGHT, JOY_BUTTON_RIGHT_SHOULDER, 0], "view": [KEY_V, 0, JOY_BUTTON_Y, 0],
	"map": [KEY_M, 0, JOY_BUTTON_BACK, 0], "pause": [KEY_ESCAPE, 0, JOY_BUTTON_START, 0],
	"school_prev": [0, 0, JOY_BUTTON_DPAD_LEFT, 0], "school_next": [0, 0, JOY_BUTTON_DPAD_RIGHT, 0],
	"spell_prev": [0, 0, JOY_BUTTON_DPAD_UP, 0], "spell_next": [0, 0, JOY_BUTTON_DPAD_DOWN, 0],
	"school_1": [KEY_1, 0, NONE, 0], "school_2": [KEY_2, 0, NONE, 0], "school_3": [KEY_3, 0, NONE, 0], "school_4": [KEY_4, 0, NONE, 0], "school_5": [KEY_5, 0, NONE, 0], "school_6": [KEY_6, 0, NONE, 0], "school_7": [KEY_7, 0, NONE, 0], "school_8": [KEY_8, 0, NONE, 0], "school_9": [KEY_9, 0, NONE, 0], "school_10": [KEY_0, 0, NONE, 0],
	"confirm": [KEY_ENTER, 0, JOY_BUTTON_A, 0], "help": [KEY_H, 0, JOY_BUTTON_LEFT_SHOULDER, 0], "fullscreen": [KEY_F11, 0, NONE, 0]}
# 文中の [F] などを、手元のパッドのボタン名に読み替える。[Xbox系, PlayStation系]
# ponytail: 任天堂系の配置(AとBが逆)は Xbox 名のまま。要望が出たら列を足す
const GLYPH := {"[F]": ["[X]", "[□]"], "[M]": ["[VIEW]", "[CREATE]"], "[Enter]": ["[A]", "[×]"]}
const MOUSE := .6            # マウスの動き(画面の画素)から視点の動きへ
const STICK := 1000.0        # スティックを倒しきったときの、1秒あたりの視点の動き

static var pad := false      # 最後に触ったのがゲームパッドか
static var touch := false    # 画面に触れて操作しているか (touch.gd)
static func grab() -> void:  # マウスを視点操作に使う。触る操作では要らない
	if not touch: Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
static var sony := false

static func setup() -> void:
	if InputMap.has_action("forward"): return
	for a in MAP:
		InputMap.add_action(a, .2)
		var m: Array = MAP[a]
		if m[0]: var k := InputEventKey.new(); k.physical_keycode = m[0]; InputMap.action_add_event(a, k)
		if m[1]: var b := InputEventMouseButton.new(); b.button_index = m[1]; b.device = -1; InputMap.action_add_event(a, b)
		if m[2] != NONE: var j := InputEventJoypadButton.new(); j.button_index = m[2]; j.device = -1; InputMap.action_add_event(a, j)
		if m[3]: var x := InputEventJoypadMotion.new(); x.axis = absi(m[3]) - 1; x.axis_value = signf(m[3]); x.device = -1; InputMap.action_add_event(a, x)
	for q in [["ui_accept", JOY_BUTTON_A], ["ui_cancel", JOY_BUTTON_B]]:   # 標準のメニュー操作には決定と戻るのパッドボタンがない
		var e := InputEventJoypadButton.new(); e.button_index = q[1]; e.device = -1; InputMap.action_add_event(q[0], e)
	for q in [["map", KEY_TAB], ["forward", KEY_UP], ["back", KEY_DOWN], ["left", KEY_LEFT], ["right", KEY_RIGHT]]:   # 2つめのキー。移動は矢印キーでも
		var k := InputEventKey.new(); k.physical_keycode = q[1]; InputMap.action_add_event(q[0], k)

# どの機器を使っているか。スティックの微かな揺れでは切り替えない
static func watch(ev: InputEvent) -> void:
	if ev is InputEventJoypadButton or ev is InputEventJoypadMotion and absf(ev.axis_value) > .5:
		pad = true
		var n := Input.get_joy_name(ev.device).to_lower()
		sony = ["ps3", "ps4", "ps5", "dualshock", "dualsense", "playstation", "sony"].any(func(s): return n.contains(s))
	elif ev is InputEventKey or ev is InputEventMouseButton or ev is InputEventMouseMotion and ev.screen_relative.length() > 3: pad = false

static func glyphs(t: String) -> String:
	if pad: for k in GLYPH: t = t.replace(k, GLYPH[k][int(sony)])
	return t

static func on(a: String) -> bool: return Input.is_action_pressed(a)
static func move() -> Vector2: return Input.get_vector("left", "right", "back", "forward")   # x=右 y=前
static func turn(ev: InputEventMouseMotion) -> Vector2: return _tune(ev.screen_relative * MOUSE)   # 窓の大きさに左右されない
static func stick(dt: float) -> Vector2:
	var v := Input.get_vector("look_left", "look_right", "look_up", "look_down")
	return _tune(v * v.length() * STICK * dt)   # 2乗: 中央ほど細かく狙える
static func _tune(v: Vector2) -> Vector2: return v * Settings.look * Vector2(1, -1 if Settings.invert else 1)

# 説明の行。mode ごとの操作
static func guide(walking: bool, riding: bool, flier: bool) -> Array:
	var a := ["×", "△", "L1", "R1", "L2", "R2", "OPTIONS"] if sony else ["A", "Y", "LB", "RB", "LT", "RT", "MENU"]
	var o := []
	if touch: return ["左側をなぞる 移動 / 右側をなぞる 視点 ・ 走 走る・ブースト", "攻 光の刃・レーザー ・ 技 唱える ・ 跳 ジャンプ/噴射 ・ 避 回避 ・ 放 解放", "F 話す・採取・乗る・着陸 ・ 系▲ 系▼ 技▲ 技▼ 魔法を選ぶ", "図 星図・改造 ・ ≡ 設定 ・ 説 説明を隠す" + (" ・ 船 どこからでも船に乗る" if walking or riding else " ・ 視 視点")]
	if riding: o = ["左スティック 進む・向き / 右スティック 視点", a[4] + " 全速力 ・ " + a[0] + (" 上昇(視線の向きに飛ぶ)" if flier else " ジャンプ"), "[F] 降りる・採取 ・ " + a[1] + " どこからでも船に乗る"] if pad else ["W S・↑ ↓ 進む・下がる / A D・← →・マウス 向き", "Shift 全速力 ・ " + ("Space 上昇(視線の向きに飛ぶ)" if flier else "Space ジャンプ"), "F 降りる・採取 ・ V どこからでも船に乗る"]
	elif walking: o = ["左スティック 移動 / 右スティック 視点", a[4] + " 走る(水の上も) ・ " + a[0] + " ジャンプ/噴射 ・ " + ("○" if sony else "B") + " 回避", "[F] 話す・採取・観察・乗る・建物に入る ・ " + a[1] + " どこからでも船に乗る", "刃を振りながら跳ぶと斬り上げ ・ 回避で駆け抜け斬り"] if pad else ["WASD・矢印キー 移動 / マウス 視点", "Shift 走る(水の上も) ・ Space ジャンプ/噴射 ・ E 回避", "F 話す・採取・観察・乗る・建物に入る ・ V どこからでも船に乗る", "刃を振りながら Space 斬り上げ ・ E 駆け抜け斬り"]
	else: o = ["右スティック 旋回 / 左スティック 左右 ロール", "左スティック 上 前進 ・ 下 減速 ・ %s ブースト" % a[4], a[5] + " レーザー ・ [F] 着陸", a[1] + " 操縦席 / 外からの視点"] if pad else ["マウス 旋回 / A D・← → ロール", "W・↑ 前進 ・ S・↓ 減速 ・ Shift ブースト", "左クリック レーザー ・ F 着陸", "V 操縦席 / 外からの視点"]
	o.append_array(["十字キー 魔法を選ぶ ・ %s 唱える ・ 左スティック押し込み 解放" % a[3], "[M] 星図・改造 ・ %s 設定 ・ %s 説明を隠す" % [a[6], a[2]]] if pad else ["左クリック 光の刃 ・ 1〜9・0 魔法を選ぶ ・ Q / 右クリック 唱える ・ R 解放", "M 星図・改造 ・ ESC 設定 ・ H 説明を隠す"])
	return o
