class_name Names
# 地球の街と自然遺産の、画面に出す名とふりがな。現実にない、スペイン語風の造語。かっこの中は意味。
# コード、テスト、セーブの傷の鍵は、実在の名のまま使う。ここにない名 (別世界の街など) は、そのまま出す
const SHOWN := {
	"東京": ["Faroalba", "ファロアルバ"],                # 夜明けの灯台
	"ニューヨーク": ["Milventanas", "ミルベンタナス"],   # 千の窓
	"パリ": ["Rondaclara", "ロンダクララ"],              # 明るい輪
	"カイロ": ["Arenadoro", "アレナドロ"],               # 金の砂
	"リオデジャネイロ": ["Olabrava", "オラブラバ"],      # 荒い波
	"シドニー": ["Velaserena", "ベラセレナ"],            # 静かな帆
	"富士山": ["Brasanieve", "ブラサニエベ"],            # 雪の下の熾火
	"キリマンジャロ": ["Fuegohondo", "フエゴオンド"],    # 深い火
	"サガルマータ": ["Cimamuda", "シマムダ"],            # 黙った頂
	"グランドキャニオン": ["Tierrabierta", "ティエラビエルタ"],   # 開いた大地
	"武陵源": ["Milagujas", "ミラグハス"],               # 千の針
	"ハロン湾": ["Dienteverde", "ディエンテベルデ"],     # 緑の歯
	"パムッカレ": ["Escalablanca", "エスカラブランカ"],  # 白い階段
	"ロス・グラシアレス": ["Azulquieto", "アスルキエト"],   # 静かな青
	"レッドウッド": ["Troncoviejo", "トロンコビエホ"],   # 古い幹
	"イグアスの滝": ["Aguarrota", "アグアロタ"],         # 割れた水
	"ナミブ砂海": ["Dunalenta", "ドゥナレンタ"],         # ゆっくり動く砂丘
	"グレートバリアリーフ": ["Coralsueño", "コラルスエニョ"]}   # 珊瑚の夢
static var _ruby := {}   # 画面に出す名 → ふりがな

static func of(key: String) -> String: return SHOWN[key][0] if SHOWN.has(key) else key
static func ruby(name: String) -> String:
	if _ruby.is_empty(): for s: Array in SHOWN.values(): _ruby[s[0]] = s[1]
	return _ruby.get(name, "")
