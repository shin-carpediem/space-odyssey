extends RefCounted
# 横に薙ぐ大刃を、左からと右から、プレイヤーの目線で、時を止めながら撮る。 ARGS の FAR で的までの距離、CITY=1 で街なか、NIGHT=1 で夜
func run(t: ShotStage) -> void:
	await t.start(); var g := t.g
	if t.arg("NIGHT") != "": var up := t.here().normalized(); g.star.position = t.earth.position - up * g.star.position.distance_to(t.earth.position); await t.secs(1)
	g.magic.arcana.sweep(true); await t.secs(5)   # 初めての一振りは絵の支度で時が跳ぶので、先に済ませる
	for side in ["左", "右"]:
		if t.arg("CITY") != "": var c := t.earth.cities[0]; await t.stand(c.at(100, 17).origin); await t.secs(4); var b: City.Building = c.buildings.filter(func(q): return q.radius > 4 and not q.broken and Vector2(q.x - 100, q.z - 17).length() < 60)[0]; await t.stand(c.at(b.x + b.radius + 24, b.z).origin); await t.look(c.at(b.x, b.z, 6).origin)
		else: var f := await t.pose("石番兵", float(t.arg("FAR", "30"))); f.hp = 1e6; await t.look(f.heart())
		g.magic.arcana.sweep(side == "右"); var from := g.clock
		for at in [.35, .7, .95, 1.2, 1.5, 1.8]:
			while g.clock - from < at: await t.process_frame
			Engine.time_scale = 0; await t.shot("%s%.2f" % [side, at]); await t.frames(8); Engine.time_scale = 1   # 撮った直後の長い一コマを、時に数えない
		await t.secs(3)
