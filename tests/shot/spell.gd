extends RefCounted
# 技を一つ、敵に向けて撃ち、進み具合を撮る。 ARGS='SPELL=万雷天墜&STEP=.7&FAR=30' tests/shot/run.sh spell
func run(t: ShotStage) -> void:
	await t.start()
	var f := await t.foe("石番兵", float(t.arg("FAR", "30"))); f.held = 1e9
	if t.arg("PRE", "") != "": await t.cast(t.arg("PRE", "")); await t.secs(7)   # 先に壊しておく。再生の技を撮るとき
	var t0 := Time.get_ticks_msec(); Engine.time_scale = float(t.arg("SLOW", "1")); await t.cast(t.arg("SPELL", "万雷天墜"))   # 短い技は SLOW=.2 でゆっくり進めて撮る
	for i in int(t.arg("N", "5")): await t.secs(float(t.arg("STEP", ".7"))); await t.shot("%d" % i)
	Engine.time_scale = 1
	await t.until(func(): return t.earth.get_children().filter(func(c): return c is Arcana.Stage).is_empty(), 20)
	print("技が終わるまで %.1f 秒" % ((Time.get_ticks_msec() - t0) / 1000.0))
