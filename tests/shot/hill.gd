extends RefCounted
# 斜めの日が当たる丘。影あり・影なしで撮って、地面のまだらが影のせいかを見る
func run(t: ShotStage) -> void:
	await t.boot(false, false); var g := t.g; g.hud.help = false; g.monsters.wait = 1e9
	await t.boarded(); await t.ship_at(t.planet("地球"), Vector3(.3, .5, .8), 900)
	var earth := t.planet("地球")
	var spot := t.meadow(earth, Planet.latlon(50, 60)); await t.land(earth, spot); g.fauna.wait = 1e9
	var sea := (-earth.position).normalized().rotated(Vector3.UP, .5)
	for i in 400:
		if earth.height(sea) < earth.sea - 3: break
		sea = (sea + Vector3(sin(i * 1.7), cos(i * 2.3), sin(i * 3.1)) * .03).normalized()
	await t.stand(sea * earth.R); await t.secs(2); await t.shot("1影あり")
	g.heavens.sun.shadow_enabled = false; await t.secs(1); await t.shot("2影なし")
	g.heavens.sun.shadow_enabled = true; g.heavens.sun.shadow_normal_bias = 6; g.heavens.sun.shadow_bias = .3; await t.secs(1); await t.shot("3影の浮かせを強く")
