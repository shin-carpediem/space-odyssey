extends RefCounted
# 六つの街の縁を、空からと地上から一枚ずつ。東京だけ、真上と始まりの所も。 ONLY=街の名
func run(t: ShotStage) -> void:
	await t.boot(false, false); var g := t.g; g.hud.visible = false; g.hud.help = false; g.monsters.wait = 1e9; g.fauna.wait = 1e9
	var p: Planet = t.planet("地球"); var len := (g.star.position - p.position).length()
	if t.arg("ONLY", "東京") == "東京": await t.settled(p); await t.secs(4); await t.shot("0始まり"); if t.arg("ONLY"): return
	await t.boarded()
	var land := {"東京": 165, "ニューヨーク": 190, "カイロ": 130, "パリ": 350, "リオデジャネイロ": 200, "シドニー": 205}
	for c: City in p.cities:
		if not land.has(c.title) or not t.arg("ONLY", c.title) == c.title: continue
		var up := c.center; var side := up.cross(Vector3.UP).normalized(); g.star.position = p.position + (up * .65 + side * .75) * len
		var way := c.east.rotated(up, -deg_to_rad(land[c.title])); g.mode = g.Mode.FLY; g.bird.visible = false
		for q in [[1.75, 1.15, "空"]] + ([[.1, 2.6, "真上"]] if c.title == "東京" else []):
			var eye: Vector3 = c.origin() + way * c.radius * q[0] + up * c.radius * q[1]; await t.fly_at(p, eye.normalized(), 400)
			var see := func() -> void: g.bird.position = p.position + eye; g.bird.stop(); g.bird.look_at(p.position + c.origin(), up if q[0] > .5 else -way)
			for k in 200: see.call(); await t.process_frame
			await t.settled(p); for k in 60: see.call(); await t.process_frame   # 木と岩が並び終わるまで
			g.set_process(false); g.cam.global_transform = Transform3D(Basis.looking_at(c.origin() - eye, up if q[0] > .5 else -way), p.position + eye); await t.shot("%s_%s" % [c.title, q[2]]); g.set_process(true)
		g.mode = g.Mode.WALK; var spot := up
		for i in 80:
			spot = (up + way.rotated(up, (i % 40) * .03 * (1 if i % 2 else -1)) * (c.radius * (1.12 + (i / 40) * .15)) / p.R).normalized()
			if p.height(spot) > p.sea + 2 and p.overlooks(spot, c): break
		await t.stand(spot * p.R); await t.look(c.origin() + up * 14); await t.secs(5); await t.shot("%s_地上" % c.title)
