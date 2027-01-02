extends "res://tests/base.gd"
# 歩く人の目の高さ: 低い天井の下では下がり、岩に入らない。上げ下げは、なめらか。閉じた場所の中を、壁へ寄りながらあちこち歩いて確かめる
const DT := 1 / 60.0
var p: Planet
func places() -> Array: return ["canyon", "void", "gears"]   # 残りは eye_far.gd
func run() -> void:
	p = Planet.new(); p.setup(Galaxy.earth(), 1); p.position = Vector3.ZERO; Walker.clock = func() -> int: return _t
	for c in p.caves: if c.song in places() and c is not Lumen.Above and c is not Aloft.Above:
		if c.song == "gears": p.works.make(true); p.works._pose(); p.rocks.turned(p.works.hill)
		title = "目 " + c.song; var far := 0.0; for i in c.path.size() - 1: far += c._at(i).distance_to(c._at(i + 1))
		stroll(range(18).map(func(i: int) -> Vector3: return c.along(far * (i + .3) / 18)), c.node.basis.x)
	if "遺構" in places(): title = "目 遺構"; var n: Node3D = p.ruins[0]; stroll(range(18).map(func(i: int) -> Vector3: return n.position + n.basis * Vector3(sin(i * 2.4) * 3, 3, i * 3.5)), n.basis.x)
	if "lumen" in places():
		var l := p.lumen; l.make(); l.sky.on = true; title = "目 光の街"
		stroll(range(18).map(func(i: int) -> Vector3: return (l.transform * l.in_town(Vector3(sin(i * 2.4) * i * 2, 1, Lumen.FAR - 12 - i * 5))).origin), l.basis.x); l.sky.on = false
	if "sky" in places():
		var a := p.aloft; root.add_child(p); a._res = load(Aloft.FILE); a._plan(); while a._todo: a._todo.pop_front().call()
		a.sky.on = true; for q in a._rocks: p.rocks.solid(q, true)
		var on: Array = preload("res://world/aloft_bake.gd").steps(); title = "目 浮いた街"
		stroll(on.map(func(q: Array) -> Vector3: return (a.transform * Aloft.on(q[0] + Vector3.UP * .6)).origin) + range(12).map(func(i: int) -> Vector3: return (a.transform * Aloft.on(Aloft.TOWN + Vector3(sin(i * 2.4), 0, cos(i * 2.4)) * (26 + i * 2) + Vector3.UP * .3)).origin), a.basis.x)
	Walker.clock = Time.get_ticks_msec; p.rocks.drop(); p.free()

var _t := 0
func stroll(from: Array, x: Vector3) -> void:
	var hit := []; var rush := 0.0; var bad := []; var low := 99.0; var high := 0.0; var steps := 0
	for i in from.size():
		var up: Vector3 = from[i].normalized(); var w := Walker.new(); w.place(up * (p.R + p.wade(up, from[i].length())), x.slide(up).normalized().rotated(up, i * 2.4)); w.grounded = true
		for f in 30: w.step(p, Vector2.ZERO, Vector2.ZERO, false, DT)
		for f in 420:
			var was := w.tall; var foot_ := w.pos.length(); w.step(p, Vector2(6.0 if f % 80 < 14 else 0.0, 0), Vector2(0, 1), i % 2 == 0, DT); _t += 17
			if w.pos.length() < from[i].length() - 30: break   # 空に浮く所から落ちた
			var jolt := absf(w.pos.length() + w.tall - foot_ - was) - absf(w.pos.length() - foot_)   # 目の動きのうち、足の動きを超えた分
			rush = maxf(rush, jolt); if jolt > .31: bad.append([i, f, snappedf(was, .01), snappedf(w.tall, .01), snappedf(w.pos.length() - foot_, .01)])
			low = minf(low, w.tall); high = maxf(high, w.tall); steps += 1
			if f % 3: continue
			up = w.pos.normalized(); var eye := w.eye(p).origin; if touches(x, w.pos + up, eye) and not touches(x, w.pos + up, eye - up * (w.tall - Walker.LOW)): hit.append([i, f, snappedf(w.tall, .01)])   # 狭いすき間で、低い目でも触れる所は数えない
	check(steps > 2000 and hit.is_empty(), "目が岩に入らない (%d コマのうち %d) %s" % [steps / 3, hit.size(), hit.slice(0, 6)]); check(rush < .31, "目の高さは、なめらかに変わる (一コマで %.2f m、%.2f〜%.2f m) %d %s" % [rush, low, high, bad.size(), bad.slice(0, 6)]); check(low >= Walker.LOW and high <= Walker.EYE + .001, "高さの幅")
func touches(x: Vector3, from: Vector3, eye: Vector3) -> bool:
	var up := from.normalized(); var crags := p.crags(eye); var far := from.distance_to(eye)
	return crags.reach(from, from.direction_to(eye), far) < far or (range(8).map(func(k: int) -> Vector3: return x.slide(up).normalized().rotated(up, k * TAU / 8)) + [up]).any(func(d: Vector3) -> bool: return crags.reach(eye, d, .15) < .15)
