extends "res://tests/play.gd"
# 閉じた場所の6つの入口を、キーの入力だけで、外から部屋まで入り、出てくる。人のように、見えている道のいちばん先を、半秒ごとに目指す
# PLACE=canyon などで一か所だけ。FPS は、--fixed-fps に渡したのと同じ数
const KEYS := {"歩": [KEY_W], "走": [KEY_W, KEY_SHIFT], "跳": [KEY_W], "跳び走": [KEY_W, KEY_SHIFT], "避": [KEY_W]}
var p: Planet; var way := Curve3D.new(); var fps := 60.0
var patience := INF   # これより長く (秒) 進めなければ、人のように、わきへ一歩よける。荒らした入口 (onfoot.gd) だけで使う
# 場所を足す時は、places だけを替えた enter_○○.gd を作り、run.sh の一覧に、GitHub での秒と一緒に足す。1本 300 秒までが目安で、長ければ enter_far のように sides でも分ける
func places() -> Array: return ["canyon", "遺構"]
func sides() -> Array: return [0.0, 1.0, -1.0]   # 正面と、左右の斜めから
func hows() -> Array: return KEYS.keys()
func run() -> void:
	if OS.get_environment("FPS"): fps = float(OS.get_environment("FPS"))
	await boot(); p = planet("地球"); var only := [OS.get_environment("PLACE")] if OS.get_environment("PLACE") else places()
	for c in p.caves: if c.song in only and c is not Lumen.Above:
		var n := 1; while n < mini(c.path.size() - 1, Pamukkale.LEDGE) and c.path[n].w < 10: n += 1
		title = "入口 " + c.song; if c.song == "gears": p.works.make(true)
		if c.song == "lumen": p.lumen.make()
		await visit(c.mouth, c.out, range(n + 1).map(func(i: int) -> Vector3: return c.node.transform * c._at(i)))
	if "遺構" in only:
		title = "入口 遺構"; var n := p.ruins[0]; var path := [Planet.HALL + 4, 26.0].map(func(z: float) -> Vector3: return n.position + n.basis * Vector3(0, 3, z))
		await visit(path[0], n.basis.z, path)
func me() -> Vector3: var at := g.walker.pos - p.position; return p.lumen.host.transform * (p.lumen.transform.affine_inverse() * at) if p.lumen.inside() else at   # 光の街の通路は、途中から、ずっと上にある同じ形の通路 (lumen.gd)。下の通路での場所に直す
func visit(mouth: Vector3, out: Vector3, path: Array) -> void:
	way.clear_points(); var up := mouth.normalized(); var flat := out.slide(up).normalized(); way.add_point(mouth + flat * 14); for q: Vector3 in path: way.add_point(q)
	await land(p, (mouth + flat * 90).normalized()); await place(mouth + flat * 30); await secs(2)
	for how: String in hows(): for side: float in sides():
		g.monsters.clear(); await place(mouth + flat.rotated(up, side) * 18); await go(how, side, true); if not p.lumen.inside(): await place(way.sample_baked(way.get_baked_length() - 2))
		await go(how, side, false)
func clear(eye: Vector3, aim: Vector3) -> bool:   # 体の幅で、見通せるか
	var to := aim - eye; var side := to.cross(eye).normalized() * .6; return [Vector3.ZERO, side, -side].all(func(q: Vector3) -> bool: return p.rocks.reach(eye + q, to.normalized(), to.length()) >= to.length() - .1)
func place(at: Vector3) -> void: var d := at.normalized(); g.walker.place(p.position + d * (p.R + p.wade(d, at.length())), g.walker.facing); g.walker.grounded = true; await frames(3)
func go(how: String, side: float, deeper: bool) -> void:
	var long := way.get_baked_length(); var most := 0.0; var back := 0.0; var t := 0.0; var aim := me(); var last := long * 2.5 / (11.0 if KEY_SHIFT in KEYS[how] else 7.0) + 12; var idle := 0.0; var still := 0.0; var within := false   # within: 一度でも、中に入ったか
	for k: Key in KEYS[how]: press(k, true)
	while t < last:
		var here := way.get_closest_offset(me()); var high := deeper and (me() - way.sample_baked(here)).dot(me().normalized()) > 3 and not p.sealed(g.walker.pos - p.position); within = within or p.sealed(g.walker.pos - p.position); var s := (here if within else minf(here, 14)) if deeper else long - here; still = 0.0 if s > most else still + 1 / fps; idle = maxf(idle, still); most = maxf(most, s); back = maxf(back, most - s) if within or not deeper else 0.0; if s > long - 3: break
		if int(t * 2) != int((t - 1 / fps) * 2) or t == 0:
			var eye := me() + me().normalized() * Walker.EYE
			for far: float in range(36, 0, -2): aim = way.sample_baked(here + far if deeper else here - far); if clear(eye, aim): break
			if high: aim = way.sample_baked(6)   # 入口の上の崖へ登ってしまったら、入口の前へ降りる
		if aim.distance_to(me()) > .5: g.walker.facing = (aim - me()).slide(me().normalized()).normalized()
		if "跳" in how: press(KEY_SPACE, fmod(t, .7) < .1)
		if how == "避" and fmod(t, 1.0) < 1 / fps: press(KEY_E, true); press(KEY_E, false)
		if still > patience and fmod(still, patience) < .7: g.walker.facing = (aim - me()).slide(me().normalized()).normalized().rotated(me().normalized(), floori(still / patience) * 2.4)
		await process_frame; t += 1 / fps
	for k: Key in KEYS[how] + [KEY_SPACE]: press(k, false)
	var c := p.cave_at(me()); var at: Vector3 = c.node.transform.affine_inverse() * me() if c else Vector3.ZERO
	check(t < last and back < 3, "%s %+.0f %s: %.0f 秒 / %.0f m、戻された %.1f m、止まった %.1f 秒、%.0f m まで %s" % [how, side, "入る" if deeper else "出る", t, long, back, idle, most, at.snappedf(.1)])
	if OS.get_environment("SAY"): print("   %s %+.0f %s: %.1f 秒 / %.0f m、戻された %.1f m、止まった %.1f 秒" % [how, side, "入る" if deeper else "出る", t, long, back, idle])
