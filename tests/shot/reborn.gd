extends RefCounted
# 壊れた森や岩場と穴が戻る流れを、同じ場所から時を止めながら撮る。 ARGS の AT で星、NIGHT=1 で夜、ROCK=1 で岩場、BACK で離れて立つ長さ、FAR で穴までの距離、LAT・LON で場所
func run(t: ShotStage) -> void:
	await t.start(); var g := t.g; var p := t.planet(t.arg("AT", "地球")); var spot := t.meadow(p, Planet.latlon(float(t.arg("LAT", "20")), float(t.arg("LON", "60"))))
	if p != t.earth: await t.boarded(); await t.land(p, (spot + spot.cross(Vector3.UP).normalized() * 60 / p.R).normalized())
	await t.stand(spot * p.R); await t.secs(5); await t.until(func(): return p.pending.is_empty() and p.done.is_empty(), 20); g.fauna.wait = 1e9; g.monsters.wait = 1e9
	var near := p.things_near(t.here(), 500).filter(func(f): return f.kind == (Fragile.ROCK if t.arg("ROCK") != "" else Fragile.TREE)); var best := t.here(); var most := -1
	for f in near.slice(0, 80): var n: int = near.filter(func(q): return q.pos().distance_to(f.pos()) < 70).size(); if n > most: most = n; best = f.pos()   # 木 (ROCK=1 なら岩) がいちばん込んだ所の縁に立つ
	var out := (best - t.here()).normalized(); await t.stand(best - out * float(t.arg("BACK", "45"))); await t.secs(2)
	var up := t.here().normalized(); var side := up.cross(Vector3.UP).normalized(); var dist := g.star.position.distance_to(p.position); g.star.position = p.position + (-up if t.arg("NIGHT") != "" else (up + side * .9).normalized()) * dist
	var way := out.slide(up).normalized()
	var d := (t.here() + way * float(t.arg("FAR", "40"))).normalized(); var hole := d * (p.R + p.ground(d)); await t.look(hole + up * 6); g.hud.help = false; await t.secs(1); await t.shot("a元の姿")
	for f in p.things_near(t.here(), 400): p.set_broken(f, true)
	p.dig(hole, 22, 8); p.wreck(hole, 60); await t.secs(4); await t.shot("b壊れた後"); await t.cast("万象再生")
	if p.reborn == null: print("SHOT:NG"); return
	await film(t, p.reborn)

func film(t: ShotStage, born: Rebirth) -> void:
	for at in [1.2, 2.6, 4.0, 5.2, 6.4, 7.6, 8.8, 10.2, 11.6, 13.2, 14.6]:
		while is_instance_valid(born) and born.now < at: await t.process_frame
		Engine.time_scale = 0; await t.shot("c%04.1f" % at); await t.frames(6); Engine.time_scale = 1
	await t.secs(3); await t.shot("d戻った後")
