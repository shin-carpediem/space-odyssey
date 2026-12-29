class_name Body
# 天体1つの性質。見た目や当たり判定は Planet がこれを読んで作る。
const LANDABLE := ["terra", "desert", "ice", "lava", "barren", "exotic"]
const TYPE_JP := {"terra": "海洋惑星", "desert": "砂漠惑星", "ice": "氷雪惑星", "lava": "溶岩惑星", "barren": "岩石衛星", "exotic": "幻想惑星", "gas": "巨大ガス惑星", "hole": "超大質量ブラックホール"}
const NO_SEA := -1e9

var name := ""
var index := 0               # 星系内の番号
var type := ""
var theme := ""              # 文明。なければ空
var pos := Vector3.ZERO
var R := 0.0
var seed := 0
var amp := 0.0               # 起伏の大きさ
var sea := NO_SEA            # 海面の高さ
var map := false             # 実際の地球の海岸線を使う
var cols := []               # [低地, 中間, 高地, 岩]
var water := Color.BLACK
var atmo := Color.BLACK      # 大気の色。黒なら大気なし
var clouds := 0.0
var ring := false
var broken_moon := false   # 空に砕けた月が浮かぶ (world/shattered.gd)
var tree := -1               # 木の種類(Flora.tree)。-1 なら生えない
var leaf := Color.WHITE
var gem := 0                 # 星ぜんたいが水晶なら、その育ち方 (Gem.HABITS の番号+1)。0 はふつうの星
var ruin := false
var ruin_dir := Vector3.UP

func _init(kind: String, radius: float, at: Vector3) -> void:
	type = kind; R = radius; pos = at; amp = radius * .085

func with(over: Dictionary) -> Body:
	for k in over: set(k, over[k])
	return self

func landable() -> bool: return type in LANDABLE
func has_sea() -> bool: return sea > NO_SEA
# 生き物の表を引く鍵。文明があればその名、なければ地形タイプ
func habitat() -> String: return theme if theme != "" else type
func label() -> String: return Themes.INFO[theme].jp if theme != "" else TYPE_JP[type]
