extends RefCounted
# 地球の氷河の、夜のオーロラと、昼の吹雪を撮る。
func run(t: ShotStage) -> void:
	await t.boot(false, false); var g := t.g; g.hud.help = false; g.hud.visible = false; g.monsters.wait = 1e9; g.fauna.wait = 1e9
	var p := t.planet("地球"); var sun := (g.star.position - p.position).normalized(); var side := Vector3(sun.x, 0, sun.z).normalized(); var ice := p.glaciers[0]
	print("氷河の日の高さ ", snappedf(ice.normalized().dot(sun), .01), " 倍")
	for q in [["1極地の夜", -side * .22 + Vector3.UP, .62, 0], ["2氷河", ice.normalized(), .14, 0], ["5見上げる", -side * .16 + Vector3.UP, 1.05, 0], ["3極地の昼", side * .22 + Vector3.UP, .08, 0], ["4極地の昼_吹雪", side * .22 + Vector3.UP, .08, 1], ["6横風", side * .22 + Vector3.UP, .08, 2]]:
		var up: Vector3 = q[1].normalized(); var out := up.cross(Vector3(.3, .2, .9)).normalized(); var glacier: bool = q[0] == "2氷河"; var spot := t.meadow(p, (up + out * 170 / p.R).normalized() if glacier else up)
		await t.stand(spot * p.R); var way := out
		if q[0] in ["1極地の夜", "5見上げる"]:   # 地平の開けた向き
			var low := INF
			for k in 12: var f := out.rotated(spot, k * TAU / 12); var top := range(1, 9).map(func(j): return (p.height((spot + f * j * 60 / p.R).normalized()) - p.height(spot)) / j).max() as float; if top < low: low = top; way = f
		elif q[3] == 2: way = up.cross(Vector3(.3, .8, .52)).normalized().rotated(up, 1.3)
		await t.look(ice if glacier else spot * p.R + way * 400); g.walker.pitch = q[2]
		for i in 16:
			if q[3]: g.heavens.gale = 1   # 天気は止めてあるので、薄れる分を足しつづける
			await t.secs(.25)
		await t.shot(q[0]); var me := t.here().normalized(); print(q[0], " 凍てつき ", snappedf(Heavens.frost(p, me), .01), " 日の高さ ", snappedf(me.dot(sun), .01), " 倍")
