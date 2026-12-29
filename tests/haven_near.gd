extends "res://tests/haven.gd"
# 守りの円: 街の少し外から。続けて使ったとき
func parts() -> void: await outside(110.0, attacks().slice(0, 4)); await settling()
