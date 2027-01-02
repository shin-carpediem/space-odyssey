extends "res://tests/evade.gd"
func run() -> void:
	await boot(); m = g.magic; earth = planet("地球"); spot = meadow(earth, Planet.latlon(50, 60)); await land(earth, spot); g.fauna.wait = 1e9; g.monsters.wait = 1e9; await secs(1); base = here()
	for i in [0, 1, 2, 3]:
		var f := await put("懸層岩", 130.0); seed(i); var me := here(); attack("連弾", f, me); var c := omens().map(center); print("== ", i, " 中心 ", c.map(func(q): return snappedf(apart(q, me), .1)))
		var way := g.walker.facing; var up := me.normalized(); var ks := range(16).map(func(a): var d := way.rotated(up, a * TAU / 16); return range(60).find_custom(func(k): return c.all(func(q): return apart(me + d * k, q) > 14))); print("  向きごとの出る隔たり ", ks)
		var best := ks.find(ks.min()); way = way.rotated(up, best * TAU / 16); var t := 0.0
		for n in 170:
			if n == 36: g.walker.facing = way; press(KEY_W, true); press(KEY_SHIFT, true)
			if apart(here(), me) > ks[best] + .5: press(KEY_W, false)
			await frames(1); t += 1 / 60.0
			if n % 12 == 0 or g.walker.rise > 3: print("  %.2f 秒 %.1f m 中心から %s 速さ %.1f 上 %.1f" % [t, apart(here(), me), c.map(func(q): return snappedf(apart(q, here()), .1)), g.walker.vel.length(), g.walker.rise]); if g.walker.rise > 3: break
		press(KEY_W, false); press(KEY_SHIFT, false); await secs(1.5)
