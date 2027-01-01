extends "res://tests/spawn.gd"
func run() -> void:
	await boot(); await land(planet("地球"), Planet.latlon(20, 30)); title = "数える"; g.monsters.clear(); g.set_process(false); g.set_physics_process(false); var p := planet("地球")
	if kind() == 0: vast(p); return
	var sd := kind(); var hours := 20.0; var dry := tally(p, int(hours * 3600 / SEC), sd)
	print("OK RESULT 種 %d  %.0f 時間  出会い %d 回  うち陸を歩いた %.1f 時間  陸では %.2f 分に一度" % [sd, hours, dry[0], dry[1] * SEC / 3600, dry[1] * SEC / 60 / maxf(dry[0], 1)]); check(true, "数えた")
func kind() -> int: return 1
func tally(p: Planet, steps: int, sd: int) -> Array:
	seed(sd); var mo := g.monsters; mo.clear(); mo.planet = p; mo.wait = 18; var d := Vector3(.35, .3, .85).rotated(Vector3.UP, sd * .7).normalized(); var to := d.cross(Vector3.UP).normalized(); var count := 0; var land_ := 0; var known := {}; var was := p.get_children()
	for i in steps:
		var ax := d.cross(to).normalized(); d = d.rotated(ax, 7.0 * SEC / p.R).normalized(); to = ax.cross(d).normalized().rotated(d, sin(i * .003) * .004)
		if p.height(d) > p.sea + 1 and not p.in_city(d): land_ += 1
		if mo.ripe == "" and mo.wait < Monsters.AHEAD: mo.ripe = Haunts.pick(p, d)
		mo._need = []; mo.tick(p, d * (p.R + p.ground(d)), SEC)
		for f in mo.list:
			for k in ["slam", "mood", "bite"]: f.set(k, 1e9)
			f.held = 0; f.rise = 0
			if f.ward == "" and not known.has(f.get_instance_id()): known[f.get_instance_id()] = 1; count += 1
		if i % 40 == 0:
			var used := []
			for f in mo.list:
				if f is Lode: used.append_array(f._mouths); used.append_array(f._dust); used.append_array([f._ridge, f._mark])
				elif f is Loam: used.append_array([f._dust, f._plow])
			for n in p.get_children(): if n not in was and n not in p.ruins and not n is Monsters.Foe and n not in used: n.free()
	mo.clear(); return [count, land_]
func vast(p: Planet) -> void:   # 山の巨体: 人の立てる陸の点ごとに、前の決まりで出た割合と、今の決まりで出る割合
	seed(9); var mo := g.monsters; var n := 0; var was := 0; var wet := 0; var now := 0; var usec := 0; var worst := 0
	while n < 3000:
		var up := Vector3(randfn(0, 1), randfn(0, 1), randfn(0, 1)).normalized(); if p.height(up) < p.sea + 1 or p.in_city(up): continue
		n += 1; var fits := func(dir: Vector3) -> bool: return not p.in_city(dir, 590) and not p.ruin_near(dir * p.R, 910) and p.danger(dir) == Vector3.ZERO
		var side := up.cross(Vector3(.3, .7, .64)).normalized().rotated(up, randf() * TAU); var dir := (up + side * 870 / p.R).normalized()
		if fits.call(dir): was += 1; if p.height(dir) < p.sea: wet += 1
		var t := Time.get_ticks_usec(); side = mo.call("_berth", p, up); t = Time.get_ticks_usec() - t; usec += t; worst = maxi(worst, t); dir = (up + side * 870 / p.R).normalized()
		if side != Vector3.ZERO and fits.call(dir) and p.solid(dir) < p.height(dir) + 1: now += 1
	print("OK RESULT 山の巨体 陸の点 %d: 前は %.1f%% で出た (うち海から %.1f%%)、今は %.1f%%。場所さがし 平均 %d us 最大 %d us" % [n, was * 100.0 / n, wet * 100.0 / n, now * 100.0 / n, usec / n, worst]); check(true, "数えた")
