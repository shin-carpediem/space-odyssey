class_name Settings
# 遊ぶ人ごとの好み。旅の記録(Progress)とは別のファイルに置く。
const PATH := "user://settings.cfg"
static var music := 1.0
static var sfx := 1.0
static var look := 1.0       # 視点の速さ
static var invert := false   # 視点の上下を逆に
static var shake := 1.0
static var flash := 1.0      # 閃光の強さ
static var text := 1.0       # 文字の大きさ
static var movie := true     # 会心の映像を流すか
const KEYS := ["music", "sfx", "look", "invert", "shake", "flash", "text", "movie"]

static func restore() -> void:
	for n in ["Music", "SFX"]:
		if AudioServer.get_bus_index(n) < 0:
			AudioServer.add_bus(); AudioServer.set_bus_name(AudioServer.bus_count - 1, n)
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
	for q in [["Music", music], ["SFX", sfx]]:
		var i := AudioServer.get_bus_index(q[0])
		AudioServer.set_bus_mute(i, q[1] <= 0)
		AudioServer.set_bus_volume_linear(i, q[1] * q[1])   # 2乗すると耳にはなめらかに変わる
	(Engine.get_main_loop() as SceneTree).root.content_scale_factor = clampf(text, 1, 1.25)
