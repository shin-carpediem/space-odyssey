extends RefCounted
# どこでも日中: 6つの街を順光と逆光で、野・雪・海・空の上・雨・洞窟・遺構を一枚ずつ。同じカメラなので、版どうしで並べられる。 ARGS='SET=東京,パリ' か SET=野,雪,海,空,雨 か SET=遺構,谷,氷 tests/shot/run.sh daylight 400
# STAY=1 なら、撮らずに、その場面の終わりの所に留まる (重さを ab.mjs で比べる)
var t: ShotStage; var g: Game; var p: Planet
func run(stage: ShotStage) -> void:
	t = stage; await t.boot(false, false); g = t.g; p = t.planet("地球"); t.earth = p; t.m = g.magic; g.hud.help = false; g.hud.visible = t.arg("TOUCH") != ""; g.monsters.wait = 1e9; g.fauna.wait = 1e9
	if t.arg("TOUCH") != "":
		Controls.touch = true
		for n in g.hud.get_children(): if n is Touch: n.visible = true
		g._fit_scale()
	for what in t.arg("SET", "東京").split(","):
		var c := p.cities.filter(func(q): return q.title == what)
		if c: await city(c[0])
		elif what == "空": await sky()
		elif what == "遺構": await hall()
		elif what in ["谷", "氷"]: await cave(what)
		else: await wild(what)
	if t.arg("STAY") == "": return
	g.heavens.weather = false; g.heavens.rain = 0; g.heavens.gale = 0; g.fauna.clear(); var at := g.walker.pos; print("READY")
	while true: g.walker.pos = at; g.walker.rise = 0; g.walker.vel = Vector3.ZERO; await t.process_frame

func snap(n: String) -> void: if t.arg("STAY") == "": await t.shot(n)

# その土地から見た、日の来る方角。main では沈んでいても、同じ向き
func sunward(up: Vector3) -> Vector3: return (-p.body.pos.normalized()).slide(up).normalized()
func clear(c: City, d: Vector3, r: float) -> bool: return c.things.all(func(f): return f.pos().distance_to(d * p.R) > r + f.size * .5) and c.buildings.all(func(b): return c.at(b.x, b.z).origin.normalized().distance_to(d) * p.R > r + b.radius)

func city(c: City) -> void:
	var up := c.center; var s := sunward(up)
	for q in [["1順光", s, 1.12], ["2逆光", -s, 1.12], ["3街なか", -s, .3]]:
		var spot := up
		for i in 200:
			spot = (up + (q[1] as Vector3).rotated(up, (i % 20) * .05 * (1 if i % 2 else -1)) * c.radius * (q[2] + (i / 20) * .03) / p.R).normalized()
			if clear(c, spot, 4) and (q[2] < 1 or p.height(spot) > p.sea + 2 and p.overlooks(spot, c)): break
		await t.stand(spot * p.R); await t.settled(p); await t.look((spot + (c.center - spot).normalized() * 60 / p.R) * (p.R + p.ground(spot)) + up * 9); await t.secs(3); await snap(c.title + q[0])

func wild(what: String) -> void:
	var d := t.meadow(p, Planet.latlon(50, 60)) if what == "野" else t.meadow(p, Planet.latlon(44, -100)) if what in ["雨"] else Planet.latlon(72, 100)
	if what == "海":
		for i in 4000:
			d = Planet.latlon(20 * sin(i * .7), -50 + i * .01); if p.height(d) > p.sea + .5 and p.height(d) < p.sea + 2: break
	if what == "雨": g.heavens.weather = false; g.heavens.rain = 1; t.process_frame.connect(func(): g.heavens.rain = 1)
	await t.stand(d * p.R); await t.settled(p); var up := d.normalized()
	for q in [["1日を背に", -1.0], ["2日へ", 1.0]]: g.walker.facing = sunward(up).rotated(up, .5) * q[1]; g.walker.pitch = .02; await t.secs(4); await snap(what + q[0])

func sky() -> void:
	await t.boarded()
	for q in [["東京の上", Planet.latlon(35.7, 139.7)], ["球の裏", Planet.latlon(20, -105)]]: for h in [250, 1090]:
		for w in [["日を背に", -1.0], ["日へ", 1.0]]:
			var up: Vector3 = q[1]; var at: Vector3 = up * (p.R + h); var see := func() -> void: g.bird.stop(); g.bird.position = p.position + at; g.bird.basis = Basis.looking_at((sunward(up).rotated(up, .4) * w[1] - up * .25).normalized(), up)
			for k in 150: see.call(); await t.process_frame
			await t.settled(p); for k in 60: see.call(); await t.process_frame
			await snap("%s%d%s" % [q[0], h, w[0]])

func hall() -> void:
	for i in p.ruins.size():
		var n := p.ruins[i]; for z in [56.0, 30.0]: await t.stand(n.position + n.basis.z * z); await t.look(n.position + n.basis.y * 7); await t.secs(4); await snap("遺構%d_%d" % [i, z])

func cave(what: String) -> void:
	var c: Cave = p.caves.filter(func(q): return (q.node.get_meta("name") == "グランドキャニオン") == (what == "谷"))[0]; var n := c.node; var tri: TriangleMesh = n.mesh.generate_triangle_mesh(); var way := Curve3D.new()
	for v in c.path: way.add_point(Vector3(v.x, v.y, v.z))
	var on := func(l: Vector3) -> Vector3: var h := tri.intersect_ray(l + Vector3.UP, Vector3.DOWN); return h.position if h else l
	for k: float in [.0, .12, .5, .93]:
		var s := way.get_baked_length() * k; var foot: Vector3 = on.call(way.sample_baked(s)); await t.stand(n.transform * foot); g.walker.place(p.position + n.transform * foot, n.basis.x)
		for i in 3: await t.look(n.transform * (way.sample_baked(s + 12) + Vector3.UP * (1.5 if k > .9 else 0.0)) if k < .9 else n.transform * (Vector3(way.sample_baked(s).x, way.sample_baked(s).y + 4, way.sample_baked(s).z) + (way.sample_baked(s) - way.sample_baked(s - 9)))); await t.secs(.7)
		await snap("%s%02d" % [what, k * 100])
