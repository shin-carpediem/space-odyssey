class_name Music extends Node
# 場所に応じたBGM。曲は music/make.py で作った OGG。
const TITLE := {"jupiter": "木星 ─ ホルスト", "newworld": "新世界より ─ ドヴォルザーク", "morning": "朝 ─ グリーグ", "gymnopedie": "ジムノペディ 第1番 ─ サティ", "moonlight": "月光 ─ ベートーヴェン", "mountain": "山の魔王の宮殿にて ─ グリーグ",
	"tell": "ウィリアム・テル序曲 ─ ロッシーニ", "danube": "美しく青きドナウ ─ J.シュトラウス2世", "zarathustra": "ツァラトゥストラはかく語りき ─ R.シュトラウス", "joy": "歓喜の歌 ─ ベートーヴェン", "sakura": "さくらさくら ─ 日本古謡", "greensleeves": "グリーンスリーブス ─ イングランド民謡",
	"sugarplum": "金平糖の精の踊り ─ チャイコフスキー", "mars": "火星 ─ ホルスト", "canon": "カノン ─ パッヘルベル", "spring": "「四季」より 春 ─ ヴィヴァルディ", "swan": "「白鳥の湖」より 情景 ─ チャイコフスキー",
	"temple": "大理石の神殿", "bazaar": "砂漠の隊商", "dawn": "未来都市の夜明け", "steamwaltz": "真鍮と蒸気のワルツ", "passacaglia": "機械仕掛けのパッサカリア", "prism": "プリズムの歌", "mushroom": "きのこの行進", "primeval": "太古の鼓動"}
# 文明(なければ地形タイプ)ごとの曲
const PLACE := {"earth": "morning", "future": "dawn", "cyber": "swan", "ancient": "temple", "egypt": "bazaar", "wafu": "sakura", "medieval": "greensleeves", "steam": "steamwaltz", "ruins": "moonlight", "candy": "sugarplum",
	"machine": "passacaglia", "crystal": "prism", "fungus": "mushroom", "primeval": "primeval", "colony": "gymnopedie", "terra": "morning", "desert": "bazaar", "ice": "prism", "lava": "mars", "barren": "gymnopedie", "exotic": "mushroom"}
const VOL := -17.0   # 背景に回る大きさ。大きくしたい人は設定で上げられる
var cur := ""
var on := true
var streams := {}
var pos := {}                # 戻ってきたとき続きから鳴らす
var player: AudioStreamPlayer
var next := ""
var wait := 0.0

func _init() -> void: process_mode = PROCESS_MODE_ALWAYS   # 一時停止中も鳴らし、音量を確かめられるように

static func path(n: String) -> String: return "res://music/%s.ogg" % n

# 毎フレーム、今の場所に合う曲名を渡す。境目を行き来しても曲が暴れないよう少し待って切り替える
func tick(want: String, dt: float, now := false) -> bool:
	if want != next: next = want; wait = 0.0 if now else 1.2
	wait -= dt
	if want == cur or wait > 0: return false
	cur = want
	if player:
		var old := player
		pos[old.get_meta("n")] = old.get_playback_position()
		var t := create_tween()
		t.tween_property(old, "volume_db", -50.0, .5 if now else 2.0)
		t.tween_callback(old.queue_free)
	if not streams.has(want):
		streams[want] = load(path(want))
		streams[want].loop = true
	player = AudioStreamPlayer.new()
	player.bus = &"Music"; player.stream = streams[want]; player.set_meta("n", want)
	player.volume_db = -40.0; player.stream_paused = not on
	add_child(player)
	player.play(pos.get(want, 0.0))
	create_tween().tween_property(player, "volume_db", VOL, .3 if now else 1.5)
	return on

func toggle() -> void:
	on = not on
	for p in get_children(): p.stream_paused = not on
