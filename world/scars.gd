class_name Scars
# 魔法が世界に残した傷跡。セーブされ、復活の魔法で消える。
const MAX_CRATERS := 16      # terrain.gdshader の wreck_c の長さと一致させること
var broken := {}             # 壊れたものの id -> true
var wards := {}              # 倒した遺構の番人 "星系:惑星:番号" -> true
var wrecks := {}             # 壊した跡 "星系:惑星" -> [[向きx, y, z, 半径], ...]。道や地面が砕けて汚れる
var craters := {}            # "星系:惑星" -> [[向きx, y, z, 半径, 深さ], ...]

func has(id: String) -> bool: return broken.has(id)
func mark(id: String, on: bool) -> void:
	if on: broken[id] = true
	else: broken.erase(id)
