extends RefCounted
# 星図の見た目と、星図で飛んだ先の眺め。 tests/shot/run.sh map (ONLY=図 で星図だけ、ONLY=土星,月 でその星だけ)
func run(t: ShotStage) -> void:
	await t.boot(false, true); await t.boarded(); var g := t.g; g.hud.help = false; await t.secs(1); var only := t.arg("ONLY").split(",", false)
	if not only or "図" in only:
		g.set_map(true); await t.secs(.5); await t.shot("開く")
		g.hud.sel = Galaxy.START; g.hud.goal = "エウロパ"; g.hud._refresh(); await t.secs(.3); await t.shot("選ぶ")
		g.hud.zoom_by(.5); await t.secs(.5); await t.shot("銀河"); g.set_map(false)
	for n: String in Orrery.AT:
		if only and n not in only: continue
		g.jump(Galaxy.START, n); await t.until(func(): return g.mode == g.Mode.FLY, 8); await t.secs(2.5); await t.shot(n)
