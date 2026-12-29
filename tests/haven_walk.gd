extends "res://tests/haven.gd"
# 守りの円: 街の少し外から、残りの技。通り抜けるとき、動物
func parts() -> void: await outside(110.0, attacks().slice(4)); await walking(); await wildlife()
