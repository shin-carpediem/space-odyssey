extends RefCounted
# 技を撃ってからのコマ時間を測る。 ARGS='SPELL=蒼穹貫光' tests/shot/run.sh perf   CITY=1 で東京の街なか、SAVE=5000 で壊したもの5000件の保存の時間も測る
func run(t: ShotStage) -> void:
	var city := t.arg("CITY", "") != ""
	if city: await t.boot(false, false); t.m = t.g.magic; t.earth = t.planet("地球"); t.g.hud.help = false; t.g.monsters.wait = 1e9; await t.secs(2)
	else: await t.start()
	var n := int(t.arg("SAVE", "0"))
	if n > 0:
		for i in n: t.g.progress.scars.broken["tree:1:2:%d:%d:5:%d" % [i % 7, i % 13, i]] = true
		t.g.progress.save_enabled = true; var s0 := Time.get_ticks_usec(); t.g.progress.save(); var one := (Time.get_ticks_usec() - s0) / 1000.0; t.g.progress.save_enabled = false
		print("PERF 保存 %d 件: %.0f ms / 計 1 秒" % [n, one])
	for sp in t.arg("SPELL", "蒼穹貫光").split(","):
		if not city: var f := await t.foe("石番兵", float(t.arg("FAR", "30"))); f.held = 1e9
		await t.secs(1); var b0 := t.g.progress.scars.broken.size(); await t.cast(sp)
		var ms := []; var worst := 0.0; var when := 0.0; var t0 := Time.get_ticks_usec(); var last := t0
		while Time.get_ticks_usec() - t0 < 8e6:
			await t.g.get_tree().process_frame
			var now := Time.get_ticks_usec(); var d := (now - last) / 1000.0; ms.append(d); last = now
			if d > worst: worst = d; when = (now - t0) / 1e6
		ms.sort()
		print("PERF %s: 壊した数 %d / コマ数 %d / 中央 %.1f ms / 33ms超 %d / 遅い上位 %s / 最長は %.2f 秒後 / 計 8 秒" % [sp, t.g.progress.scars.broken.size() - b0, ms.size(), ms[ms.size() / 2], ms.filter(func(x): return x > 33).size(), ms.slice(-5).map(func(x): return int(x)), when])
		await t.secs(3)
