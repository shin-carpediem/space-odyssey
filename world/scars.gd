class_name Scars
# 魔法が世界に残した傷跡。セーブされ、復活の魔法で消える。
const MAX_CRATERS := 16      # terrain.gdshader の wreck_c の長さと一致させること
var broken := {}             # 壊れたものの id -> true
var wards := {}              # 倒した遺構の番人 "星系:惑星:番号" -> true
var wrecks := {}             # 壊した跡 "星系:惑星" -> [[向きx, y, z, 半径], ...]。道や地面が砕けて汚れる
const MAX_TRENCHES := 4      # 一つの星に残る溝の数
var trenches := {}           # 一直線にえぐれた溝 "星系:惑星" -> [[始点の向きx, y, z, 終点の向きx, y, z, 半幅, 深さ], ...] (trench.gd)
var craters := {}            # "星系:惑星" -> [[向きx, y, z, 半径, 深さ], ...]

func has(id: String) -> bool: return broken.has(id)
func mark(id: String, on: bool) -> void:
	if on: broken[id] = true
	else: broken.erase(id)
