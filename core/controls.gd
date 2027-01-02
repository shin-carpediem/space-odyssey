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
	"dodge": [KEY_E, 0, JOY_BUTTON_B, 0], "cast": [KEY_Q, MOUSE_BUTTON_RIGHT, JOY_BUTTON_RIGHT_SHOULDER, 0], "view": [KEY_V, 0, JOY_BUTTON_Y, 0],
	"pause": [KEY_ESCAPE, 0, JOY_BUTTON_START, 0],
	"school_prev": [0, 0, JOY_BUTTON_DPAD_LEFT, 0], "school_next": [0, 0, JOY_BUTTON_DPAD_RIGHT, 0],
	"spell_prev": [0, 0, JOY_BUTTON_DPAD_UP, 0], "spell_next": [0, 0, JOY_BUTTON_DPAD_DOWN, 0],
	"school_1": [KEY_1, 0, NONE, 0], "school_2": [KEY_2, 0, NONE, 0], "school_3": [KEY_3, 0, NONE, 0],
	"map": [KEY_M, 0, JOY_BUTTON_BACK, 0], "help": [KEY_H, 0, JOY_BUTTON_LEFT_SHOULDER, 0]}
# 文中の [F] などを、手元のパッドのボタン名に読み替える。[Xbox系, PlayStation系]
# ponytail: 任天堂系の配置(AとBが逆)は Xbox 名のまま。要望が出たら列を足す
const GLYPH := {"[F]": ["[X]", "[□]"], "[Enter]": ["[A]", "[×]"]}
const MOUSE := .6            # マウスの動き(画面の画素)から視点の動きへ
const STICK := 1000.0        # スティックを倒しきったときの、1秒あたりの視点の動き

static var pad := false      # 最後に触ったのがゲームパッドか
static var touch := false    # 画面に触れて操作しているか (touch.gd)
static var phone := false    # 触れる前から、指で操作する機器だと分かっているか (スマホ、タブレット)。触れる画面が付いていても、おもにマウスで操作する PC は含まない
static var light := false    # 続けて止められたので、軽い設定で始めたか (resume.gd)
static func grab() -> void:  # マウスを視点操作に使う。触る操作では要らない
	if not touch: Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
static var sony := false

static func setup() -> void:
	if InputMap.has_action("forward"): return
	if OS.has_feature("web"): phone = JavaScriptBridge.eval("matchMedia('(pointer: coarse)').matches") == 1   # ブラウザの true は、整数の 1 で届く
	for a in MAP:
		InputMap.add_action(a, .2)
		var m: Array = MAP[a]
		if m[0]: var k := InputEventKey.new(); k.physical_keycode = m[0]; InputMap.action_add_event(a, k)
		if m[1]: var b := InputEventMouseButton.new(); b.button_index = m[1]; b.device = -1; InputMap.action_add_event(a, b)
		if m[2] != NONE: var j := InputEventJoypadButton.new(); j.button_index = m[2]; j.device = -1; InputMap.action_add_event(a, j)
		if m[3]: var x := InputEventJoypadMotion.new(); x.axis = absi(m[3]) - 1; x.axis_value = signf(m[3]); x.device = -1; InputMap.action_add_event(a, x)
	for q in [["ui_accept", JOY_BUTTON_A], ["ui_cancel", JOY_BUTTON_B]]:   # 標準のメニュー操作には決定と戻るのパッドボタンがない
		var e := InputEventJoypadButton.new(); e.button_index = q[1]; e.device = -1; InputMap.action_add_event(q[0], e)
	for q in [["forward", KEY_UP], ["back", KEY_DOWN], ["left", KEY_LEFT], ["right", KEY_RIGHT]]:   # 2つめのキー。移動は矢印キーでも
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
static func guide(walking: bool) -> Array:
	var a := ["×", "△", "L1", "R1", "L2", "R2", "OPTIONS"] if sony else ["A", "Y", "LB", "RB", "LT", "RT", "MENU"]
	var o := []
	if touch or phone: return ["左側をなぞる 移動 / 右側をなぞる 視点 ・ 走 走る・力いっぱい羽ばたく", "技 唱える ・ 跳 ジャンプ/噴射 ・ 避 回避", ("話 そばの住人と話す" if walking else "降 鳥から降りる ・ 飛 また飛ぶ") + " ・ 左上の絵に触れる 魔法を選ぶ", "≡ 設定 ・ 説 説明を出す・隠す ・ 地球の印 行きたい所へ移る" + (" ・ 鳥 大きな鳥に乗る" if walking else "")]
	if walking: o = ["左スティック 移動 / 右スティック 視点", a[4] + " 走る(水の上も) ・ " + a[0] + " ジャンプ/噴射 ・ " + ("○" if sony else "B") + " 回避", "[F] 話す ・ " + a[1] + " 大きな鳥に乗る"] if pad else ["WASD・矢印キー 移動 / マウス 視点", "Shift 走る(水の上も) ・ Space ジャンプ/噴射 ・ E 回避", "F 話す ・ V 大きな鳥に乗る"]
	else: o = ["右スティック 向き / 左スティック 左右 傾いて回る", "左スティック 上 進む ・ 下 その場で羽ばたく", "%s 力いっぱい羽ばたく" % a[4], "[F] 降りる"] if pad else ["マウス 向き / A D・← → 傾いて回る", "W・↑ 進む ・ S・↓ その場で羽ばたく", "Shift 力いっぱい羽ばたく", "F 降りる"]
	o.append_array(["十字キー 魔法を選ぶ ・ %s 唱える" % a[3], "%s 地図 (行きたい所へ移る)" % ("CREATE" if sony else "VIEW"), "%s 設定 ・ %s 説明を出す・隠す" % [a[6], a[2]]] if pad else ["1〜3 / ホイール 魔法を選ぶ ・ Q / 右クリック 唱える", "M 地図 (行きたい所へ移る)", "ESC 設定 ・ H 説明を出す・隠す"])
	return o
