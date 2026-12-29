extends RefCounted
# 決まったカメラから世界の見た目を撮り、そのつどコマ時間も測る。変える前と後で同じ画を見比べるために。
# ARGS='SET=earth' (既定) か SET=worlds か SET=aged (遺構・森・草花を、同じ所の昼と夕で) か SET=light (同じ場所の朝・昼・夕・夜) か SET=small (夕の岩山・薄明の星・赤い岩・遠くの海・昼のワームホール) か SET=walk (森と参道を歩く連写と、老木の幹の間近) か SET=move (進みながらの連写。tests/shot/flicker.py でちらつきを測る)。 ONLY=森,夜 で名前の一部が合うものだけ。 UNCAP=1 を付けて動かすとコマ時間が画面の更新に縛られない
var t: ShotStage; var g: Game; var only: PackedStringArray

func run(stage: ShotStage) -> void:
	t = stage; await t.boot(false, false); g = t.g; g.hud.visible = false; g.monsters.wait = 1e9; g.fauna.wait = 1e9
	only = t.arg("ONLY", "").split(",", false); g.set_process(false); g.ship.visible = false; g.ship.pit.visible = false
	match t.arg("SET", "earth"):
		"earth": await earth()
		"aged": await aged()
		"move": await move()
		"light": await light()
		"walk": await walk()
		"small": await small()
		_: await worlds()

# p の dir の上 up_m に置いたカメラを、向き yaw・見下ろし pitch (度) で構え、地形がそろうまで待って撮る
func view(n: String, p: Planet, dir: Vector3, up_m: float, yaw: float, pitch: float, fov := 70.0) -> void:
	if not only.is_empty() and not Array(only).any(func(o): return n.contains(o)): return
	dir = dir.normalized(); var at := dir * (p.R + (p.ground(dir) if p.landable else 0.0) + up_m)
	var fwd := dir.cross(Vector3.UP if absf(dir.y) < .95 else Vector3.RIGHT).normalized().rotated(dir, deg_to_rad(yaw))
	fwd = fwd.rotated(fwd.cross(dir).normalized(), deg_to_rad(pitch))
	await frame(n, p, at, fwd, dir if absf(pitch) < 89 else Vector3.UP.slide(dir).normalized(), up_m, fov)

# 星の座標 at から fwd を向いて撮る
func frame(n: String, p: Planet, at: Vector3, fwd: Vector3, head: Vector3, up_m: float, fov := 70.0) -> void:
	if not only.is_empty() and not Array(only).any(func(o): return n.contains(o)): return
	g.shift_origin(p.position + at); g.cam.fov = fov; g.cam.h_offset = 0; g.cam.v_offset = 0; g.lamp.visible = false
	g.cam.transform = Transform3D(Basis.looking_at(fwd, head), p.position + at)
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
	g.heavens.crypt = p.dusk_at(g.cam.position - p.position) * .4 if p.landable else 0.0; g.heavens.shelter = p.gloom_at(g.cam.position - p.position) if p.landable else 0.0   # main.gd と同じ
	g.heavens.shoot = 0; g.heavens.update(g.cam.position, p, alt, g.star.position, g.progress.here().col, g.planets)
	for q in g.planets: q.update_lod(g.cam.position - q.position, 100.0)
	if g.has_method("_pale_holes"): g._pale_holes()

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

# 日を動かして、dir の地平から deg 度の高さに置く。az は dir のまわりの向き (度)
func sun_at(p: Planet, dir: Vector3, deg: float, az: float) -> void:
	var side := dir.cross(Vector3.UP).normalized().rotated(dir, deg_to_rad(az))
	g.star.position = p.position + (side * cos(deg_to_rad(deg)) + dir * sin(deg_to_rad(deg))) * g.star.position.distance_to(p.position); relight(p)

# 長い時がたった跡。遺構と森と草花を、同じカメラで昼と夕に撮る
func aged() -> void:
	var p := t.planet("地球"); var s := sun_of(p); var E := Planet.Eco
	var land := func(e: int) -> Vector3: return find(p, func(d): return d.dot(s) > .5 and d.dot(s) < .8 and p.ecotope(d) == e and p.normal_at(d).dot(d) > .97)
	var wood: Vector3 = land.call(E.FOREST); var field: Vector3 = land.call(E.GRASS); var edge: Vector3 = land.call(E.EDGE)
	for q in [["昼", 48.0, 60.0], ["夕", 7.0, 60.0]]:
		for i in p.ruins.size():   # [名前, 立つ所 (遺構の座標), 見る所]
			var n := p.ruins[i]; var up := n.basis.y; sun_at(p, up, q[1], q[2] if i == 0 else 200.0)
			for c in [["遠く", Vector3(70, 1.75, 150), Vector3(0, 16, 0)], ["参道", Vector3(3, 1.75, 104), Vector3(-2, 11, 0)], ["折れ柱", Vector3(19, 1.75, 76), Vector3(4, 3, 58)], ["基壇", Vector3(58, 1.75, 22), Vector3(38, 3, 2)], ["列柱", Vector3(41.5, 3.2, 14), Vector3(20, 9, 48)], ["壁", Vector3(-46, 3.2, 14), Vector3(-39, 6, -2)], ["奥", Vector3(0, 3.2, 26), Vector3(0, 9, -20)]]:
				if c[0] == "奥" and q[0] == "夕": continue
				var at: Vector3 = n.position + n.basis * Vector3(c[1].x, 0, c[1].z); var d := at.normalized(); var high: float = maxf(p.R + p.ground(d) + 1.75, n.position.length() + c[1].y if c[1].y > 2 else 0.0)
				await frame("遺構%d%s_%s" % [i, c[0], q[0]], p, d * high, (n.position + n.basis * c[2] - d * high).normalized(), up, 1.75)
		sun_at(p, wood, q[1], q[2])
		for a in 3: await view("森%d_%s" % [a, q[0]], p, wood, 1.75, a * 120.0, 0)
		await view("森4上_%s" % q[0], p, wood, 45, 0, -12)
		await view("森5遠く_%s" % q[0], p, wood, 14, 200, 0, 28)
		await view("森6足もと_%s" % q[0], p, wood, 1.5, 60, -40)
		var logs := []   # いちばん近い倒木を、三方から
		for c in p.chunks.values(): if c.props: for n in c.props.get_children(): if n.name == "log": for i in n.multimesh.instance_count: logs.append(n.multimesh.get_instance_transform(i))
		logs.sort_custom(func(a, b): return a.origin.distance_to(wood * p.R) < b.origin.distance_to(wood * p.R))
		for i in mini(3, logs.size()):
			var l: Transform3D = logs[i]; var at: Vector3 = l.origin + l.basis.z.normalized() * 5.5 + l.basis.x.normalized() * (i * 4 - 4); at = at.normalized() * (p.R + p.ground(at.normalized()) + 1.75)
			await frame("倒木%d_%s" % [i, q[0]], p, at, (l.origin - at).normalized(), l.origin.normalized(), 1.75)
		sun_at(p, edge, q[1], q[2])
		await view("林縁_%s" % q[0], p, edge, 1.75, 40, -6); await view("林縁2_%s" % q[0], p, edge, 1.75, 220, -6)
		sun_at(p, field, q[1], q[2])
		await view("草0原_%s" % q[0], p, field, 1.75, 30, -4); await view("草1足もと_%s" % q[0], p, field, 1.75, 30, -50); await view("草2花_%s" % q[0], p, field, .6, 30, -12)

func worlds() -> void:
	for n in ["水星", "金星", "月", "火星", "エウロパ", "ガニメデ", "チタニア", "トリトン"]:
		var p := t.planet(n); var s := sun_of(p)
		await view(n + "3宇宙", p, (s + Vector3(.5, .4, .3)).normalized(), p.R * 1.9, 0, -90, 55)
		var d: Vector3 = find(p, func(q): return q.dot(s) > .4 and q.dot(s) < .75 and p.height(q) > p.sea + 8 and p.normal_at(q).dot(q) > .96)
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

# 恒星を動かして、p の dir に立つ人から見た時刻を変える。el: 日の高さ、az: カメラの向き yaw から見た日の方角 (度。左が正)
func hour(p: Planet, dir: Vector3, yaw: float, el: float, az: float) -> void:
	dir = dir.normalized(); var f := dir.cross(Vector3.UP).normalized().rotated(dir, deg_to_rad(yaw + az))
	g.star.position = p.position + (f * cos(deg_to_rad(el)) + dir * sin(deg_to_rad(el))) * 60000; relight(p)

func relight(p: Planet) -> void:
	for q in g.planets:
		if q == p or q.landable or q.body.type == "gas": for m in q.find_children("*", "MeshInstance3D", false, false): if m.material_override is ShaderMaterial: m.material_override.set_shader_parameter("sun", sun_of(q))
		if q.mat: q.mat.set_shader_parameter("sun_l", sun_of(q))

func light() -> void:
	var p := t.planet("地球"); var home := g.star.position - p.position;
	var grass := Vector3(.56226, .595681, -.573609); var wood := Vector3(.834692, -.224606, -.502833)   # 場所は決め打ち。探すと1枚ごとに10秒かかる
	for c in [["谷", Vector3(.540729, .665566, -.514426), 6, 90, -3], ["山裾", Vector3(-.192243, .5886, .785234), 4, 270, -2], ["草原", grass, 1.75, 30, -2], ["森", wood, 1.75, 0, 0]]:
		for h in [["1朝", 5, 150], ["2昼", 42, -70], ["3夕", 3, 28], ["4夜", -45, 0]]:
			hour(p, c[1], c[3], h[1], h[2]); await view(c[0] + h[0], p, c[1], c[2], c[3], c[4])
	g.star.position = p.position + home; relight(p)   # ここからは、ゲームの中のほんとうの日の向き
	for c in [["ニューヨーク", Vector3(-.104961, .684458, .721457)], ["リオ", Vector3(.662088, -.148914, .734482)], ["リマ", Vector3(.352812, -.307445, .883743)]]:   # 夜の街を、離れた高みから
		var d: Vector3 = c[1]; var to: Vector3 = p.cities.reduce(func(a, b): return a if a.center.distance_to(d) < b.center.distance_to(d) else b).center
		await view("街の灯" + c[0], p, d, 4, yaw_to(d, to), -3)
	await view("本当の夜の草原", p, Vector3(.6184, -.224058, .753246), 1.75, yaw_to(Vector3(.6184, -.224058, .753246), t.planet("土星").position - p.position) + 50, 6)
	for c in [["土星", Vector3(.961766, -.097789, -.255821)], ["木星", Vector3(.311974, .834869, -.453505)], ["月", grass]]:   # 昼の空の、ほかの星
		var to: Vector3 = (t.planet(c[0]).position - p.position).normalized(); await view("昼空の" + c[0], p, c[1], 1.75, yaw_to(c[1], to), rad_to_deg(asin(c[1].normalized().dot(to))) * .7, 60)

func yaw_to(d: Vector3, to: Vector3) -> float: d = d.normalized(); return rad_to_deg(d.cross(Vector3.UP).normalized().signed_angle_to(to.slide(d).normalized(), d))

# 地球の森を歩く連写 (下草や倒木が急に現れないか) と、老木の幹・枝の付け根の間近、参道を踏んで歩く足もと
func walk() -> void:
	var p := t.planet("地球"); var s := sun_of(p); var wood := find(p, func(d): return d.dot(s) > .5 and d.dot(s) < .8 and p.ecotope(d) == Planet.Eco.FOREST and p.normal_at(d).dot(d) > .97)
	sun_at(p, wood, 48, 60)
	for i in 24: await view("歩き+%02d" % i, p, (wood + wood.cross(Vector3.UP).normalized() * i * float(t.arg("STEP", "1.5")) / p.R).normalized(), 1.75, 0, -6)
	await view("幹を探す", p, wood, 1.75, 0, 0)
	var old := []
	for c in p.chunks.values(): for q in c.things: if q.kind == Fragile.TREE and Flora.form_of(q.xf) == 4: old.append(q.xf)
	old.sort_custom(func(a, b): return a.origin.distance_to(wood * p.R) < b.origin.distance_to(wood * p.R))
	for i in 2:
		var x: Transform3D = old[i]; var up := x.origin.normalized(); var out := up.cross(Vector3.UP).normalized(); var k := x.basis.y.length()
		await frame("老木%d根" % i, p, x.origin + out * 2.6 * k + up * 1.75, (up * .6 - out * 2.6 * k + up * -1.75).normalized(), up, 1.75)
		await frame("老木%d幹" % i, p, x.origin + out * 1.9 * k + up * 1.75, (up * .5 - out * 1.9 * k).normalized(), up, 1.75)
		await frame("老木%d枝" % i, p, x.origin + out * 2.0 * k + up * 2.2 * k, (up * 1.1 * k - out * 1.9 * k).normalized(), up, 1.75)
	for kind in ["fern", "shrub", "sprout", "log"]:   # 描く範囲に入る瞬間の前後。中心までの距離で決まるので、中心へ向かって歩く
		var best: MultiMeshInstance3D
		for c in p.chunks.values(): if c.props: for n in c.props.get_children(): if n.name == kind and (best == null or n.multimesh.instance_count > best.multimesh.instance_count): best = n
		if best == null: continue
		var mid := best.multimesh.get_aabb().get_center(); var end := best.visibility_range_end; var side := mid.normalized().cross(Vector3.UP).normalized()
		for q: float in [.5, -.5, -.08 * end, -.16 * end, -.24 * end, -.32 * end]:
			var d := (mid + side * (end + q)).normalized(); var at := d * (p.R + p.ground(d) + 1.75); at = mid + (at - mid).normalized() * (end + q)
			await frame("現れる%s%+05.1f" % [kind, q], p, at, (mid - at).normalized(), mid.normalized(), 1.75, 40)
	for i in p.ruins.size():
		var n := p.ruins[i]; sun_at(p, n.basis.y, 48, 200)
		for j in 5: var w: Vector3 = n.transform * Vector3(1.5, 0, 108 - j * 13); await frame("参道%d+%d" % [i, j], p, w.normalized() * (p.R + p.wade(w.normalized()) + 1.75), (n.basis * Vector3(0, -.55, -1)).normalized(), n.basis.y, 1.75)

# 小さな直しを見比べる。どれも同じカメラで、日だけを動かす
func small() -> void:
	var p := t.planet("地球"); var home := g.star.position - p.position; var grass := Vector3(.56226, .595681, -.573609); var vale := Vector3(.540729, .665566, -.514426)
	hour(p, grass, 30, 3, 28); await view("1夕の岩山", p, grass, 1.75, 38, 6, 35)
	hour(p, grass, 30, 5, 150); await view("1朝日の当たる岩山", p, grass, 1.75, 38, 6, 35)
	for el in [6, 0, -4, -8, -12, -20]: hour(p, vale, 90, el, 28); await view("2星%+03d度" % el, p, vale, 6, 90, 24, 85)
	var red: Node3D = p.wonders.filter(func(w): return w.get_meta("name") == "ウルル")[0]; var up := red.position.normalized(); var side := up.cross(Vector3.UP).normalized(); var at := (red.position + side * 420).normalized(); at *= p.R + p.ground(at) + 40
	for h in [["夕", 4, 40], ["朝もや", 5, 200], ["夜", -45, 0]]: hour(p, up, 180, h[1], h[2]); await frame("3赤い岩_" + h[0], p, at, (red.position + up * 20 - at).normalized(), up, 40)
	g.star.position = p.position + home; relight(p)
	await view("4海岸の上", p, find(p, func(d): return d.dot(sun_of(p)) > .5 and p.ecotope(d) == Planet.Eco.SHORE), 1200, 0, -35)
	await view("4軌道の海", p, (sun_of(p) + sun_of(p).cross(Vector3.UP) * .6 + Vector3(0, .35, 0)).normalized(), 7000, 0, -90, 55)
	var m := t.planet("水星"); var to := (p.position - m.position).normalized(); await frame("4水星から見た地球", m, to * (m.R + 60), to, Vector3.UP, 60, 14)
	var moon: Vector3 = (t.planet("月").position - p.position).normalized(); await view("5昼のワームホール", p, grass, 1.75, yaw_to(grass, moon), rad_to_deg(asin(grass.normalized().dot(moon))) * .7, 60)
	var eye: Vector3 = p.position + grass.normalized() * (p.R + p.ground(grass.normalized()) + 1.75); var holes := g.wormholes.filter(func(w): return w.from == p); holes.sort_custom(func(a, b): return (a.node.global_position - eye).normalized().dot(grass) > (b.node.global_position - eye).normalized().dot(grass))
	await frame("5ねらったとき", p, eye - p.position, (holes[0].node.global_position - eye).normalized(), grass.normalized(), 1.75, 60)
