extends "res://tests/haven.gd"
# 守りの円: 街の中では、どの技も出ない
func parts() -> void: await within(); await giants(); await everywhere()
