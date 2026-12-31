extends RefCounted
# 空の旅: 始まりの説明、操縦席、昇りつめた高さの眺め、そこから見下ろす雲と大地、月。 tests/shot/run.sh loft (スマホは PHONE=1 と TOUCH=1)
func run(t: ShotStage) -> void:
	await t.boot(false, false); var g := t.g; g.monsters.wait = 1e9; g.fauna.wait = 1e9; if t.arg("TOUCH"): Controls.touch = true; g.hud.get_children().filter(func(n): return n is Touch)[0].visible = true; g.hud.toggle_help()
	await t.secs(2); await t.shot("1始まり"); await t.boarded(); g.hud.help = false
	var p := t.planet("地球"); var up := Planet.latlon(36, 137); await t.ship_at(p, up, 250); await t.secs(3); await t.shot("2低い空")
	g.ship.basis = Basis.looking_at((up + g.ship.basis.z * -.6).normalized(), up); await t.hold([KEY_W, KEY_SHIFT], 1.2); await t.shot("3昇るところ"); await t.hold([KEY_W, KEY_SHIFT], 9)
	print("高さ %.0f m 秒" % (g.ship.position.distance_to(p.position) - p.R)); await t.shot("4昇りつめた所"); g.ship.cockpit = false; await t.secs(1.5); await t.shot("5外から")
	up = (g.ship.position - p.position).normalized(); g.ship.stop(); g.ship.basis = Basis.looking_at((g.ship.basis.z * -1 - up * .8).normalized(), up); g.ship.cam_rot = g.ship.quaternion; await t.secs(1); await t.shot("6見下ろす")
	g.ship.visible = false; for n in ["月", "土星"]: g.ship.stop(); var to: Vector3 = (g.planets.filter(func(q): return q.body.name == n)[0].position - p.position).normalized(); await t.ship_at(p, to.rotated(to.cross(Vector3.UP).normalized(), .9), 900); g.ship.basis = Basis.looking_at(to, g.ship.basis.y); g.ship.cam_rot = g.ship.quaternion; await t.secs(1); await t.shot("7空の" + n)
