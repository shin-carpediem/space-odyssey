extends RefCounted
# 星図の見た目。開いたところと、星を選んだところを撮る。 tests/shot/run.sh map
func run(t: ShotStage) -> void:
	await t.start()
	t.g.set_map(true); await t.secs(.5); await t.shot("開く")
	t.g.hud.sel = 3; t.g.hud._refresh(); await t.secs(.3); await t.shot("選ぶ")
