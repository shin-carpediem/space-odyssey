extends "res://tests/haven.gd"
# 守りの円: 縁ぎりぎりから、残りの技
func parts() -> void: await outside(2.0, attacks().slice(4))
