class_name Settings
# 遊ぶ人ごとの好み。旅の記録(Progress)とは別のファイルに置く。
const PATH := "user://settings.cfg"
static var look := 1.0       # 視点の速さ
static var invert := false   # 視点の上下を逆に
static var shake := 1.0
static var flash := 1.0      # 閃光の強さ
static var text := 1.0       # 文字の大きさ
static var volume := .5      # 音の大きさ
static var mute := false
const KEYS := ["look", "invert", "shake", "flash", "text", "volume", "mute"]

static func restore() -> void:
	var f := ConfigFile.new()
	f.load(PATH)   # 無ければ今の値のまま
	var me := Settings.new()
	for k in KEYS:
		var v = f.get_value("settings", k, me.get(k))
		if typeof(v) == typeof(me.get(k)): me.set(k, clampf(v, 0, 3) if v is float else v)
	apply()

static func save() -> void:
	var f := ConfigFile.new(); var me := Settings.new()
	for k in KEYS: f.set_value("settings", k, me.get(k))
	if f.save(PATH) != OK: push_warning("設定を保存できない")

static func apply() -> void:
	# スマホの小さな画面では、文字もボタンも読める大きさまで広げる
	var small: bool = Controls.touch and DisplayServer.window_get_size().y / maxf(DisplayServer.screen_get_scale(), 1) < 620
	(Engine.get_main_loop() as SceneTree).root.content_scale_factor = clampf(text, 1, 1.25) * (1.5 if small else 1.0)
