extends RefCounted
# 敵を一体ずつ、背丈に合わせた距離から撮る
func run(t: ShotStage) -> void:
	await t.start()
	var i := 0
	for k in Monsters.KINDS:
		await t.pose(k, 6 + Monsters.KINDS[k][4] * 4.5); await t.shot("%02d" % i); i += 1
