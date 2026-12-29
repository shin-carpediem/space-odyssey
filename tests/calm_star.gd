extends "res://tests/calm.gd"
# だれも攻めない: 星の獣と、小さい番兵。検査の中身は calm.gd
func run() -> void:
	var base := await field(); for k in Monsters.KINDS: if k not in ["懸層岩", "巨神", "山嶽"]: await beside(k, base)
