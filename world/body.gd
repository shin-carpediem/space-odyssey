class_name Body
# 天体1つの性質。見た目や当たり判定は Planet がこれを読んで作る。
const LANDABLE := ["terra", "desert", "barren", "exotic"]
const TYPE_JP := {"gas": "巨大ガス惑星", "hole": "超大質量ブラックホール"}
const NO_SEA := -1e9

var name := ""
var index := 0               # 星系内の番号
var type := ""
var theme := ""              # 文明。降りられる星には必ずある
var odd := "":               # 野に転がる物と、立つ異物の種類 (Oddity、Marvels)。決めなければ、文明と同じ
	get: return odd if odd else theme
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
var tree := -1               # 木の種類(Flora.tree)。-1 なら生えない
var leaf := Color.WHITE
var gem := false             # 星ぜんたいが水晶 (world/gem.gd)
var ruin_dir := Vector3.UP   # 一つめの遺構を探し始める向き

func _init(kind: String, radius: float, at: Vector3) -> void:
	type = kind; R = radius; pos = at; amp = radius * .085

func with(over: Dictionary) -> Body:
	for k in over: set(k, over[k])
	return self

func landable() -> bool: return type in LANDABLE
func has_sea() -> bool: return sea > NO_SEA
func label() -> String: return Themes.INFO[theme].jp if theme != "" else TYPE_JP[type]
