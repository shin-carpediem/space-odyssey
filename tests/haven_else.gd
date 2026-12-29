extends "res://tests/haven.gd"
# 守りの円: 街から遠く、街の上空、回復、記録、ほかの星
func parts() -> void: await far(); await above(); await healing(); await marks(); await elsewhere()
