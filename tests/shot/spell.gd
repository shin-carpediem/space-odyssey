extends RefCounted
# 技を一つ、敵に向けて撃ち、進み具合を撮る。 ARGS='SPELL=万雷天墜&STEP=.7&FAR=30' tests/shot/run.sh spell
func run(t: ShotStage) -> void:
	await t.start()
	var f := await t.foe("石番兵", float(t.arg("FAR", "30"))); f.held = 1e9
	var t0 := Time.get_ticks_msec(); await t.cast(t.arg("SPELL", "万雷天墜"))
	for i in int(t.arg("N", "5")): await t.secs(float(t.arg("STEP", ".7"))); await t.shot("%d" % i)
	await t.until(func(): return t.earth.get_children().filter(func(c): return c is Arcana.Stage).is_empty(), 20)
	print("技が終わるまで %.1f 秒" % ((Time.get_ticks_msec() - t0) / 1000.0))
