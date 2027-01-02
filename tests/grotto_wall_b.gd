extends "res://tests/grotto.gd"
# 水晶の大空洞の壁へぶつかる検査の、後半。技で壁を欠いても、外へ抜けない
func run() -> void: _made(); _walls(1); await _blast(); _gone()
