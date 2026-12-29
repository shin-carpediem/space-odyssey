extends RefCounted
# 空中の陣から落ちる隕石を、プレイヤーの目線で、時を止めながら撮る。 ARGS の FAR で狙う所までの距離、AT=星の名 で地球以外、CITY=1 で街を遠くから、NIGHT=1 で夜、HIT=1 で当たる前後を細かく
func run(t: ShotStage) -> void:
	await t.start(); var g := t.g; var p := t.earth; var far := float(t.arg("FAR", "800"))
	if t.arg("AT") != "": p = t.planet(t.arg("AT")); await t.boarded(); await t.land(p, t.meadow(p, Planet.latlon(20, 60))); await t.secs(2)
	if t.arg("CITY") != "": var c := p.cities[0]; var hour := deg_to_rad(float(t.arg("SUN", "40"))); await t.stand(c.at(c.radius + far, 0).origin); var up3 := t.here().normalized(); g.star.position = p.position + (up3 * sin(hour) + c.south * cos(hour)) * g.star.position.distance_to(p.position); await t.secs(4); await t.look(c.at(0, 0).origin)
	elif t.arg("HIGH") != "": var up2 := t.here().normalized(); g.walker.place(g.walker.pos + up2 * float(t.arg("HIGH")), g.walker.facing); g.walker.soft = true; var d := (t.here() + g.walker.facing * far).normalized(); await t.look(d * (p.R + p.ground(d)))   # 高い所から遠くを狙う
	else: var d := (t.here() + g.walker.facing * far).normalized(); await t.look(d * (p.R + p.ground(d)))
	if t.arg("NIGHT") != "": var up := t.here().normalized(); g.star.position = p.position - up * g.star.position.distance_to(p.position); await t.secs(1)
	var from := 0.0; var hold := g.walker.pos - p.position; await t.cast("巨星隕墜"); from = g.clock; Engine.time_scale = .3
	var times: Array = [.3, .75, 1.4, 2.0, 2.7, 3.4, 3.9, 4.25, 4.8]
	if t.arg("HIT") != "": times = [4.05, 4.32, 4.4, 4.5, 4.65, 4.85, 5.1, 5.4, 5.8, 6.6, 8.0, 10.0]   # 当たる前後だけを細かく
	for at: float in times:
		while g.clock - from < at:
			if t.arg("HIGH") != "": g.walker.pos = p.position + hold; g.walker.vel = Vector3.ZERO
			await t.process_frame
		Engine.time_scale = 0; await t.shot("%.2f" % at); await t.frames(8); Engine.time_scale = .3   # 混んだ機械の長い一コマで、時が跳ばないように
