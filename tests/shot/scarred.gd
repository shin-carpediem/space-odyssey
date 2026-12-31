extends RefCounted
# 壊れた物の前に留まる。枝と main の一コマの重さを、同じ所と向きで比べる (heavy/ab.mjs)。欠ける仕組みのない版でも動き、その版では山と柱は無傷のまま写る
# WHAT: 遺産の名前、柱、森、溝。 N: 当てる回数 (0 なら無傷)。 AGAIN=1: 番が来るたびに、もう一度当てる (壊した直後)。森では、もう折れた木も、もう一度倒す。 NIGHT=1: 夜
var t: ShotStage; var g: Game; var p: Planet

func run(stage: ShotStage) -> void:
	t = stage; var what := t.arg("WHAT", "サガルマータ"); var n := int(t.arg("N", "12")); var gem := what == "柱"
	if gem: await t.boot(false, true); g = t.g; t.m = g.magic; p = g.planets.filter(func(q): return q.landable and q.body.gem and q.body.name.contains("エウロパ"))[0]
	else: await t.start(); g = t.g; p = t.earth
	g.monsters.wait = 1e9; g.fauna.wait = 1e9; g.hud.help = false
	if t.arg("TOUCH") != "":
		Controls.touch = true
		for q in g.hud.get_children(): if q is Touch: q.visible = true
		g._fit_scale()
	var eye: Vector3; var to: Vector3; var up: Vector3; var hit: Callable
	if what == "森":
		var spot := t.meadow(p, Planet.latlon(20, 60)) * p.R; await t.stand(spot); await calm()
		var all := p.things_near(spot, 400).filter(func(f): return f.kind == Fragile.TREE); var most := -1; var mid := spot
		for f in all.slice(0, 80): var many: int = all.filter(func(q): return q.pos().distance_to(f.pos()) < 40).size(); if many > most: most = many; mid = f.pos()
		var out := (mid - spot).normalized(); eye = mid - out * 26; to = mid + mid.normalized() * 3; up = mid.normalized()
		hit = func(i: int) -> void: var at := mid + out.rotated(up, i * 2.4) * (0.0 if i == 0 else 14.0); t.m._break(p, p.things_near(at, 16).filter(func(f): return f.shown or i > n), true, at + out * 4, 16)
	elif what == "溝":   # 四本まで。溝を残す技のない版では、無傷のまま写る
		eye = t.meadow(p, Planet.latlon(50, 60)) * p.R; up = eye.normalized(); var side := up.cross(Vector3.UP).normalized(); to = eye + side * 90; n = mini(n, 4); var force = Force.new(p)
		hit = func(i: int) -> void: if force.has_method("rend"): var at := eye + side * (60 + i % 4 * 35); var way := up.cross(side).rotated(up, .3 * sin(i)) * 130; force.rend(at - way, at + way, 11, 6.5, i > n)
	else:
		var foot: Vector3; var high: float; var wide: float
		if gem: await t.land(p, p.gem.pillars[0].foot.normalized()); var all: Array = p.gem.pillars.filter(func(q): return q.h > 40 and q.h < 160); var q = all[0]; foot = q.foot; high = q.h; wide = q.w; up = q.up
		else: var n0: Node3D = p.wonders.filter(func(q): return q.get_meta("name") == what)[0]; foot = n0.position; up = foot.normalized(); high = n0.mesh.get_aabb().end.y; wide = n0.get_meta("r")
		var side := up.cross(Vector3(.3, .8, .5)).normalized(); var low := INF; var face := side
		for i in 24:   # 手前が低く開けた側
			var d := side.rotated(up, i * TAU / 24); var top: float = range(1, 7).map(func(k): return p.ground((foot + d * (wide * (1 + k * .2) + 6)).normalized())).max()
			if top < low: low = top; face = d
		eye = foot + face * (wide * 1.5 + 25 if gem else wide * 1.1 + 8)   # 山は、手前の木に隠れない近さ
		to = foot + up * high * .4
		var grand = p.get("grand")
		hit = func(i: int) -> void: if grand: grand.strike(foot + up * high * [.3, .6, .15, .45][i % 4] + face * wide * .5 + face.cross(up) * sin(i * 2.4) * wide * .5, 60)
	var hold := func() -> void:
		if t.arg("NIGHT") != "": g.star.position = p.position - up * g.star.position.distance_to(p.position)
		else: g.star.position = p.position + (up + face_of(eye, up, to) * .9).normalized() * g.star.position.distance_to(p.position)
		g.walker.pos = p.position + eye.normalized() * (p.R + p.wade(eye.normalized())); g.walker.vel = Vector3.ZERO; g.fauna.clear()
	hold.call(); await t.stand(eye); await t.look(to); await calm()
	for i in n: hit.call(i); await t.secs(.3); await calm()
	hold.call(); await t.look(to); await t.secs(1 if t.arg("AGAIN") != "" or not OS.has_feature("web") else 20); g.fauna.clear()   # 岩くずが沈むまで
	print("READY"); var turn := 0; var web := OS.has_feature("web")
	if not web: t.quit(); return
	while true:
		if t.arg("AGAIN") != "": var now := int(JavaScriptBridge.eval("window.__turn||0")); if now != turn: turn = now; hit.call(n + turn)
		hold.call(); await t.process_frame

static func face_of(eye: Vector3, up: Vector3, to: Vector3) -> Vector3: return (eye - to).slide(up).normalized().rotated(up, .7)
func calm() -> void:
	var grand = p.get("grand"); var stumps = p.get("stumps")
	await t.until(func(): return p.pending.is_empty() and p.done.is_empty() and (not grand or grand._busy.is_empty()) and (not stumps or (stumps._wanted.is_empty() and stumps._making == null)), 30); await t.secs(.1)
