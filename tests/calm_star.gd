extends "res://tests/calm.gd"
# 攻めない種類: 星の獣と、calm.gd で見ない残りの全部。検査の中身は calm.gd
func run() -> void:
	var base := await field(); for k in Monsters.KINDS: if k not in HERE and k not in ["懸層岩", "山嶽", "鉱脈蛇", "泥甲獣"]: await beside(k, base)
