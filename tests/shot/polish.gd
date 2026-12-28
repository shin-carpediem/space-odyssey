extends RefCounted
# 決まったカメラから世界の見た目を撮り、そのつどコマ時間も測る。変える前と後で同じ画を見比べるために。
# ARGS='SET=earth' (既定) か SET=worlds か SET=move (進みながらの連写。tests/shot/flicker.py でちらつきを測る)。 ONLY=森,夜 で名前の一部が合うものだけ。 UNCAP=1 を付けて動かすとコマ時間が画面の更新に縛られない
var t: ShotStage; var g: Game; var only: PackedStringArray

func run(stage: ShotStage) -> void:
	t = stage; await t.boot(false, false); g = t.g; g.hud.visible = false; g.monsters.wait = 1e9; g.fauna.wait = 1e9
	only = t.arg("ONLY", "").split(",", false); g.set_process(false); g.ship.visible = false; g.ship.pit.visible = false
	if t.arg("SET", "earth") == "earth": await earth()
	elif t.arg("SET") == "move": await move()
	else: await worlds()

# p の dir の上 up_m に置いたカメラを、向き yaw・見下ろし pitch (度) で構え、地形がそろうまで待って撮る
func view(n: String, p: Planet, dir: Vector3, up_m: float, yaw: float, pitch: float, fov := 70.0) -> void:
	if not only.is_empty() and not Array(only).any(func(o): return n.contains(o)): return
	dir = dir.normalized(); var at := dir * (p.R + (p.ground(dir) if p.landable else 0.0) + up_m)
	var fwd := dir.cross(Vector3.UP if absf(dir.y) < .95 else Vector3.RIGHT).normalized().rotated(dir, deg_to_rad(yaw))
	fwd = fwd.rotated(fwd.cross(dir).normalized(), deg_to_rad(pitch))
	g.shift_origin(p.position + at); g.cam.fov = fov; g.cam.h_offset = 0; g.cam.v_offset = 0; g.lamp.visible = false
	g.cam.transform = Transform3D(Basis.looking_at(fwd, dir if absf(pitch) < 89 else Vector3.UP.slide(dir).normalized()), p.position + at)
	var calm := 0
	for i in 1500:   # 地形の作りかけがなくなるまで
		tick(p, up_m); await t.process_frame
		calm = calm + 1 if p.pending.is_empty() and p.done.is_empty() else 0
		if calm > (12 if t.arg("QUICK") != "" else 40) and i > (30 if t.arg("QUICK") != "" else 90): break
	if t.arg("QUICK") != "": print("PERF %s まで %.1f 秒" % [n, Time.get_ticks_msec() / 1000.0]); await t.shot(n); return   # 見た目だけ
	var ms := []; var last := Time.get_ticks_usec()
	for i in 500:
		tick(p, up_m); await t.process_frame
		var now := Time.get_ticks_usec(); ms.append((now - last) / 1000.0); last = now
	ms.sort(); print("PERF [%.0f秒] %s: 速い1割 %.2f ms / 中央 %.2f ms / 遅い1割 %.2f ms / 計 1 秒" % [Time.get_ticks_msec() / 1000.0, n, ms[50], ms[250], ms[450]])   # ほかの仕事で混んでいるときは、速い1割で比べる
	await t.shot(n)

func tick(p: Planet, alt: float) -> void:
	g.near = p; g.alt = alt; g.clock = 100.0; RenderingServer.global_shader_parameter_set("game_time", 100.0)
	g.heavens.shoot = 0; g.heavens.update(g.cam.position, p, alt, g.star.position, g.progress.here().col, g.planets)
	for q in g.planets: q.update_lod(g.cam.position - q.position, 100.0)

func sun_of(p: Planet) -> Vector3: return (g.star.position - p.position).normalized()

# 条件に合う場所を、決まった順に探す
func find(p: Planet, ok: Callable) -> Vector3:
	for i in 60000:
		var d := Vector3(sin(i * 1.7), cos(i * .37), sin(i * .91 + 1)).normalized()
		if not p.in_city(d, 400) and ok.call(d): return d
	t.check(false, "場所がない"); return Vector3.UP

func earth() -> void:
	var p := t.planet("地球"); var s := sun_of(p); var E := Planet.Eco
	var land := func(e: int, lo: float, hi: float) -> Vector3: return find(p, func(d): return d.dot(s) > lo and d.dot(s) < hi and p.ecotope(d) == e and p.normal_at(d).dot(d) > .97)
	var dusk := find(p, func(d): return d.dot(s) > .03 and d.dot(s) < .16 and p.height(d) > p.sea + 8 and absf(d.y) < .8 and p.normal_at(d).dot(d) > .97)
	await view("01草原", p, land.call(E.GRASS, .55, .85), 1.75, 30, -4)
	await view("02森", p, land.call(E.FOREST, .5, .8), 1.75, 0, 0)
	await view("03足もと", p, land.call(E.GRASS, .55, .85), 1.75, 30, -50)
	await view("04高山", p, land.call(E.ALPINE, .4, .8), 1.75, 60, 0)
	await view("05乾いた地", p, find(p, func(d): return d.dot(s) > .5 and absf(d.y) > .33 and absf(d.y) < .45 and p.ecotope(d) == E.DRY), 1.75, 0, -3)
	await view("06岸", p, find(p, func(d): return d.dot(s) > .5 and d.dot(s) < .8 and p.ecotope(d) == E.SHORE and p.height((d + d.cross(Vector3.UP).normalized() * .02).normalized()) < p.sea - 5), 3, 0, -8)
	await view("07雪原", p, land.call(E.SNOW, .2, .8), 1.75, 0, 0)
	var steep := func(lo: float, hi: float) -> Vector3: return find(p, func(d): return d.dot(s) > lo and d.dot(s) < hi and p.height(d) > p.amp * .45 and p.normal_at(d).dot(d) < .85)
	await view("08岩山の中腹", p, steep.call(.4, .8), 60, 0, -12)
	await view("09山地400m", p, steep.call(.4, .8), 400, 120, -22)
	await view("10海岸1200m", p, find(p, func(d): return d.dot(s) > .5 and p.ecotope(d) == E.SHORE), 1200, 0, -35)
	await view("11夕の草原", p, dusk, 1.75, 0, 0)
	var de := dusk; var side := de.cross(Vector3.UP).normalized(); var to := s.slide(de).normalized()
	await view("12夕日へ", p, de, 12, rad_to_deg(side.signed_angle_to(to, de)), 2)
	await view("13夕の山", p, steep.call(.05, .3), 250, 60, -15)
	await view("14夜の草原", p, land.call(E.GRASS, -.9, -.4), 1.75, 0, 8)
	await view("15上空6km", p, (s + Vector3(.2, .5, .1)).normalized(), 1500, 40, -28)
	var o := (s + s.cross(Vector3.UP) * .6 + Vector3(0, .35, 0)).normalized()
	await view("16軌道の昼", p, o, 7000, 0, -90, 55)
	await view("17軌道の縁", p, (s + s.cross(Vector3.UP) * 3 + Vector3(0, .3, 0)).normalized(), 900, 180, -20)
	await view("18軌道の明暗境", p, (s * .1 + s.cross(Vector3.UP) + Vector3(0, .3, 0)).normalized(), 7000, 0, -90, 55)
	await view("19軌道の夜", p, (-s + s.cross(Vector3.UP) * .9 + Vector3(0, .5, 0)).normalized(), 5000, 0, -90, 55)
	await view("20街", p, p.cities[0].at(6, Themes.CELL * 1.5).origin, 1.75, 90, -8)

func worlds() -> void:
	for n in ["水星", "金星", "月", "火星", "エウロパ", "ガニメデ", "チタニア", "トリトン"]:
		var p := t.planet(n); var s := sun_of(p)
		await view(n + "3宇宙", p, (s + Vector3(.5, .4, .3)).normalized(), p.R * 1.9, 0, -90, 55)
		var d := find(p, func(q): return q.dot(s) > .4 and q.dot(s) < .75 and p.height(q) > p.sea + 8 and p.normal_at(q).dot(q) > .96)
		await view(n + "1地表", p, d, 1.75, 60, 0)
		var side := d.cross(Vector3.UP).normalized(); var yaw := rad_to_deg(side.signed_angle_to(s.slide(d).normalized(), d))
		await view(n + "4空", p, d, 1.75, yaw + 12, 38, 85)   # 日のある側の空
		await view(n + "2上空", p, d, 220, 60, -14)

# 歩き (1.5cmずつ) と低空の飛行 (15cmずつ) を、時計を止めて連写する。動くのはカメラだけなので、細かな明滅はすべて模様のちらつき
func move() -> void:
	for n in ["水星", "金星", "月", "火星", "エウロパ", "ガニメデ", "チタニア", "トリトン", "地球"]:
		var p := t.planet(n); var s := sun_of(p)
		var d := find(p, func(q): return q.dot(s) > .4 and q.dot(s) < .75 and p.height(q) > p.sea + 8 and p.normal_at(q).dot(q) > .96)
		for m in [["歩き", 1.75, .015, -6.0], ["低空", 45.0, .15, -16.0]]:
			await view(n + m[0], p, d, m[1], 60, m[3])
			if not only.is_empty() and not Array(only).any(func(o): return (n + m[0]).contains(o)): continue
			var from := g.cam.position; var fwd := (-g.cam.basis.z).slide(d).normalized()
			for i in 8:
				g.cam.position = from + fwd * m[2] * (i + 1); tick(p, m[1]); await t.process_frame; await t.shot("%s%s+%d" % [n, m[0], i])
