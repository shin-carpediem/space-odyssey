extends "res://tests/grotto.gd"
# 水晶の大空洞の壁へぶつかる検査の、前半。くぼみの先の床も見る
func run() -> void: _made(); _walls(0); _notch(); _gone()
