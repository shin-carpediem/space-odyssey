extends "res://tests/shot/base.gd"
# 敵を一体ずつ、背丈に合わせた距離から撮る
func run() -> void:
	await start()
	var i := 0
	for k in Monsters.KINDS:
		await pose(k, 6 + Monsters.KINDS[k][4] * 4.5); await shot("%02d" % i); i += 1
	quit()
