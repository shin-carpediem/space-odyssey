extends RefCounted
# 地球のほかの星の街を、中心・中ほど・外れ・空から撮る。 NAME=惑星 N=街の番号 ONLY=空,中心,中ほど,外れ,見晴らし NIGHT=1 で夜 (日を反対へ回す)
func run(t: ShotStage) -> void:
	await t.boot(false, true); var g := t.g; g.hud.help = false; g.monsters.wait = 1e9; g.fauna.wait = 1e9
	var p: Planet = g.planets.filter(func(q): return q.landable and q.body.name.contains(t.arg("NAME", "火星")))[0]; var c: City = p.cities[int(t.arg("N", "0"))]
	if t.arg("NIGHT") != "":   # 恒星を星の反対側へ移して、同じ場所を夜にする
		var way: Vector3 = (g.star.position - p.position); var up := c.center; g.star.position = p.position + (way - up * way.dot(up) * 2.0 - up * way.length() * .35)
	var only := t.arg("ONLY").split(",", false); var on := func(n: String) -> bool: return only.is_empty() or n in only
	var size: float = c.get("wide") if c.get("wide") else c.radius; var tag := "夜" if t.arg("NIGHT") != "" else "昼"
	var ready := func() -> void:
		await t.until(func(): return not c.people.is_empty() and (not "plots" in c or c.plots.values().all(func(q): return q.up)), 20); await t.secs(1)
	var road := func(r: float) -> Array:   # 中心から r のあたりの、道の上と、その道の向き
		var N: Array = c.map.n; var E: Array = c.map.e; var best := []; var bd := 1e9
		for j in range(0, E.size(), 3):
			var a := Vector2(N[E[j] * 2], N[E[j] * 2 + 1]); var b := Vector2(N[E[j + 1] * 2], N[E[j + 1] * 2 + 1]); var m := (a + b) / 2; var d: float = absf(m.length() - r) - E[j + 2] * 3 + absf(m.angle_to(Vector2(1, .4))) * 12
			if d < bd and a.distance_to(b) > 4 and c.open(m.x, m.y): bd = d; best = [m, (a - b).normalized() if (a - b).dot(m) < 0 else (b - a).normalized()]
		return best
	if on.call("空"):
		await t.ship_at(p, c.center, 700); await ready.call()
		for v in [["1空_高く", 900.0, 1.25], ["2空_低く", 260.0, 1.5]]:
			var way: Vector3 = c.east.rotated(c.center, .6); var from: Vector3 = (c.center + way * size * v[2] / p.R).normalized()
			g.ship.position = p.position + from * (p.R + c.h + v[1]); g.ship.stop(); g.ship.pit.visible = false; g.ship.look_at(p.position + c.origin(), from); g.ship.cam_rot = g.ship.quaternion; await t.secs(2.5); await t.shot(v[0] + tag)
	for v in [["中心", 72.0], ["中ほど", size * .38], ["外れ", size * .8]]:
		if not on.call(v[0]): continue
		var r: Array = road.call(v[1]); var at: Transform3D = c.at(r[0].x, r[0].y); await t.land(p, c.at(r[0].x * 1.02, r[0].y * 1.02).origin.normalized()); await ready.call(); await t.stand(at.origin); g.ship.visible = false
		var ahead: Vector3 = c.at(r[0].x + r[1].x * 30, r[0].y + r[1].y * 30, 6).origin; await t.look(ahead); await t.secs(4); await t.shot("3%s_中へ%s" % [v[0], tag])
		await t.look(c.at(r[0].x - r[1].x * 30, r[0].y - r[1].y * 30, 4).origin); await t.secs(.6); await t.shot("4%s_外へ%s" % [v[0], tag]); g.ship.visible = true; await t.boarded()
	if on.call("見晴らし"):   # 街のまわりで、いちばん高い所から
		var top := Vector3.ZERO; var hi := -1e9
		for i in 400: var d := (c.center + c.east.rotated(c.center, i * 2.4) * (size * (.5 + .5 * i / 400.0)) / p.R).normalized(); if p.height(d) > hi and p.normal_at(d).dot(d) > .85: hi = p.height(d); top = d
		await t.land(p, top); await ready.call(); g.ship.visible = false; await t.look(c.at(0, 0, 30).origin); await t.secs(2); await t.shot("5見晴らし" + tag)
