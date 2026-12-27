extends RefCounted
# 敵を一体だけ、近くから正面と斜めで撮る。 ARGS='KIND=名前&FAR=距離' tests/shot/run.sh one   (FAR は省ける)
func run(t: ShotStage) -> void:
	await t.start()
	var k := t.arg("KIND"); var f := await t.pose(k, float(t.arg("FAR", str(4 + Monsters.KINDS[k][4] * 3.2)))); await t.shot("a")
	f.fwd = f.fwd.rotated(f.pos.normalized(), .9); await t.secs(.3); await t.shot("b")
