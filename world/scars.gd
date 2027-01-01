class_name Scars
# 魔法が世界に残した傷跡。セーブされ、復活の魔法で消える。
const MAX_CRATERS := 16      # terrain.gdshader の wreck_c の長さと一致させること
var broken := {}             # 壊れたものの id -> true
enum Mark {NONE, HOLLOW, ROOTS, STABS, PECKS}   # 穴を開けない技の浅い跡: くぼみ、割れた土、刺し跡、細長いくぼみの群れ (飛んできた向きの 256 分の一を 16 倍して足す)。番号は shaders/gash.gdshaderinc と一致させること
var wrecks := {}             # 壊した跡 "星系:惑星" -> [[向きx, y, z, 半径, 避けた街, 浅い跡の種類], ...]。道や地面が砕けて汚れる。後ろの二つは、あるときだけ
const MAX_TRENCHES := 4      # 一つの星に残る溝の数
var trenches := {}           # 一直線にえぐれた溝 "星系:惑星" -> [[始点の向きx, y, z, 終点の向きx, y, z, 半幅, 深さ], ...] (trench.gd)
var craters := {}            # "星系:惑星" -> [[向きx, y, z, 半径, 深さ], ...]

func has(id: String) -> bool: return broken.has(id)
func mark(id: String, on: bool) -> void:
	if on: broken[id] = true
	else: broken.erase(id)

# 大きな物の欠け (breakage.gd の log): "星系:惑星:何" -> [[物の座標の中心 x, y, z, 半径, 種, 向き x, y, z, 平たさ], ...]
const MOST_BITES := 400      # 全部の星を合わせた数。超えたら、古いものから風化する
signal touched               # 欠けの記録が変わった。セーブを頼む
var bites := {}
func chip(id: String, list: Array) -> void:
	bites.erase(id); bites[id] = list   # いま欠けた物を、いちばん新しい所へ
	var many := 0
	for a: Array in bites.values(): many += a.size()
	for old: String in bites.keys():
		if many <= MOST_BITES: break
		var over := mini(many - MOST_BITES, bites[old].size()); many -= over; bites[old] = bites[old].slice(over)
		if bites[old].is_empty(): bites.erase(old)
	touched.emit()
# 読んだ記録から、形の違うものを捨てる
static func sound(from: Dictionary) -> Dictionary:
	var out := {}
	for id in from:
		if not from[id] is Array or str(id).contains(":door:"): continue   # door: 前にあった野の扉の欠け
		var good: Array = from[id].filter(func(b): return b is Array and b.size() == 9 and b.all(func(x): return (x is float or x is int) and is_finite(x)) and b[3] > 0)
		if not good.is_empty(): out[id] = good
	return out
