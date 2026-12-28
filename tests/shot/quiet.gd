extends RefCounted
# 数字のない画面。 ARGS='PART=巨神' tests/shot/run.sh quiet   PART は 敵の名 (弱っていく段と、ふつうの一撃・弱点の一撃) / town (街の中の名札) / walk (名札と説明の消え方) / ship (船・宇宙の名札・星図・設定)。スマホは PHONE=1 と TOUCH=1
func run(t: ShotStage) -> void:
	var part := t.arg("PART", "walk")
	if part == "town": await t.boot(false, false); t.m = t.g.magic; t.earth = t.planet("地球")
	else: await t.start()
	var g := t.g
	if t.arg("TOUCH") != "":
		Controls.touch = true
		for n in g.hud.get_children(): if n is Touch: n.visible = true
		g._fit_scale(); await t.secs(.3)
	match part:
		"walk": await walk(t)
		"town": await town(t)
		"ship": await ship(t)
		_: await fight(t, part)

func fight(t: ShotStage, k: String) -> void:
	var g := t.g
	if k != "石番兵": await t.secs(4); g.magic._break(t.earth, t.earth.things_near(t.here(), 260).filter(func(q): return q.kind != Fragile.BUILDING), false); await t.secs(4)   # 木で隠れないように
	var f: Monsters.Foe = await t.pose(k, {"巨神": 95.0, "懸層岩": 75.0, "石番兵": 9.0, "山嶽": 800.0}.get(k, 45.0)); f.born = maxf(f.born, f.rise); await t.secs(1); await t.look(f.pos + f.pos.normalized() * f.big() * f.tall * .5); await t.shot("0")
	for n in [6, 3, 1]:
		f.hp = f.row[5] * n * .1 + 5; f.poise = -1e9; g.monsters._hit(f, 5); await t.frames(5); await t.shot("%d砕ける" % (10 - n)); await t.secs(2); await t.shot("%d弱る" % (10 - n))
	for weak in [false, true]:
		f.hp = f.row[5] * .5; f.poise = -1e9; Settings.flash = float(t.arg("FLASH", "1")); g.magic.imbue = 5 if weak else 0; g.magic._tint = Monsters.WEAK[f.row[1]]; g.monsters._hit(f, f.row[5] * .02); await t.frames(8); await t.shot("w弱点" if weak else "wふつう"); await t.secs(2)

func town(t: ShotStage) -> void:
	var g := t.g; g.hud.help = false; var up: Vector3 = t.here().normalized(); var f0: Vector3 = g.walker.facing
	await t.stand(t.here() + f0 * 40 + up); await t.secs(3)
	for i in 8: g.walker.facing = f0.rotated(up, i * PI / 4); g.walker.pitch = .06; await t.secs(.6); await t.shot("m%d" % i)

func walk(t: ShotStage) -> void:
	var g := t.g; var up: Vector3 = t.here().normalized(); var f0: Vector3 = g.walker.facing
	g.monsters.clear(); await t.secs(1)
	for i in 4: g.walker.facing = f0.rotated(up, i * PI / 2); g.walker.pitch = 0; await t.secs(.6); await t.shot("m%d" % i)
	await t.look(g.ship.position - t.earth.position); await t.secs(.6); await t.shot("m船")
	g.hud.help = true; g.hud.set("help_t", 25.0); await t.secs(.3); await t.shot("n0説明"); g.hud.set("help_t", .55); await t.frames(2); await t.shot("n1薄れる"); await t.secs(1); await t.shot("n2消えた")
	await t.tap(KEY_H); await t.secs(.3); await t.shot("n3Hで戻る")

func ship(t: ShotStage) -> void:
	var g := t.g; await t.boarded(); g.ship.speed = 120; await t.secs(.5); await t.shot("s1操縦席")
	g.ship.cockpit = false; await t.secs(1); await t.shot("s2外から")
	var sun: Vector3 = (g.star.global_position - t.earth.global_position).normalized()
	await t.ship_at(t.earth, sun, 9000); g.ship.basis = Basis.looking_at(sun, sun.cross(Vector3.RIGHT)); await t.secs(1.5); await t.shot("s3太陽へ")
	g.ship.cockpit = true; await t.secs(1); await t.shot("s4太陽へ操縦席")
	var mo: Vector3 = (t.planet("月").global_position - g.ship.global_position).normalized(); g.ship.basis = Basis.looking_at(mo, sun); await t.secs(1); await t.shot("s5月へ")
	g.set_map(true); await t.secs(.4); await t.shot("t0星図"); g.hud.sel = 3; g.hud._refresh(); await t.secs(.3); await t.shot("t1星図"); g.set_map(false)
	print("SHOT:u設定"); for i in 90: g.hud.menu.open(); await t.process_frame   # shot() は一時停止を閉じてしまうので、開いたまま待つ
	g.hud.menu.close()
