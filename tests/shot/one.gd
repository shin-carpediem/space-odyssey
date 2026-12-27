extends "res://tests/shot/base.gd"
# 敵を一体だけ、近くから正面と斜めで撮る。 KIND=名前 [FAR=距離] tests/shot/run.sh one
func run() -> void:
	await start()
	var k := OS.get_environment("KIND"); var f := await pose(k, float(OS.get_environment("FAR")) if OS.has_environment("FAR") else 4 + Monsters.KINDS[k][4] * 3.2); await shot(OS.get_environment("TAG") + "a")
	f.fwd = f.fwd.rotated(f.pos.normalized(), .9); await secs(.3); await shot(OS.get_environment("TAG") + "b")
	quit()
