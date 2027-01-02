extends "res://tests/base.gd"
# 歯車の世界の階段 (world/stairs.gd): どの段も、歩きと走りで、跳ばずに上り下りできる。すそを板で囲った岩は、登れない
const DT := 1 / 60.0
var p: Planet; var n: Node3D; var inv: Transform3D
func run() -> void:
	p = Planet.new(); p.setup(Galaxy.earth(), 1); p.position = Vector3.ZERO; n = p.works.hill; inv = n.transform.affine_inverse(); p.works.make(true); p.works._pose(); p.rocks.turned(n)
	var all := Stairs.flights(); title = "階段"; eq(all.size(), 3, "三つ")
	for i in all.size():
		var line: Array[Vector3] = all[i][0]; var back := line.duplicate(); back.reverse()
		for fast: bool in [false, true]: for lane: float in [-.8, 0.0, .8]:
			title = "階段 %d %s %+.1f" % [i + 1, "走り" if fast else "歩き", lane]; climb(line, lane * all[i][1], fast); climb(back, -lane * all[i][1], fast)
	title = "岩のすそ"; var high := []; var tried := 0
	for b: Array in Stairs.BANKS:
		var l: Array = b[1]
		for i in l.size() - 1:
			var mid: Vector2 = (l[i] + l[i + 1]) / 2; var d: Vector2 = (l[i + 1] - l[i]).normalized(); var out := Vector2(-d.y, d.x); var w := put(Vector3(mid.x + out.x * 2, b[0] + .1, mid.y + out.y * 2)); var l0 := inv * w.pos
			if l0.y > b[0] + 1: continue   # 柱や歯車の中
			w.facing = (n.basis * Vector3(-out.x, 0, -out.y)).slide(w.pos.normalized()).normalized(); tried += 1
			for f in 150: w.step(p, Vector2.ZERO, Vector2(0, 1), i % 2 == 0, DT)
			var at := inv * w.pos; if at.y > b[0] + Walker.STEP + .2 and at.distance_to(l0) < 6: high.append(at.snappedf(.1))
	check(tried > 50 and high.is_empty(), "すそから登れない (%d か所) %s" % [tried, high])
	p.rocks.drop(); p.free()

func put(l: Vector3) -> Walker:
	var w := Walker.new(); var at := n.transform * (l + Vector3.UP * .4); var up := at.normalized(); w.place(up * (p.R + p.wade(up, at.length())), n.basis.x.slide(up).normalized()); return w
# 線に沿って、端から端まで行く。高さが線から離れず、立ったまま、目が跳ねない
func climb(line: Array[Vector3], lane: float, fast: bool) -> void:
	var c := Curve3D.new(); for q in line: c.add_point(q)
	var far := c.get_baked_length(); var spot := func(s: float) -> Vector3: var d: Vector3 = (c.sample_baked(minf(s + .5, far)) - c.sample_baked(maxf(s - .5, 0))) * Vector3(1, 0, 1); return c.sample_baked(s) + d.normalized().cross(Vector3.UP) * lane
	var w := put(spot.call(0.0)); var off := 0.0; var jolt := 0.0; var air := 0; var s := 0.0; var t := 0
	while s < far - .3 and t < 2400:
		var was := (inv * w.pos).y; s = maxf(s, c.get_closest_offset(inv * w.pos)); var way: Vector3 = (n.basis * (spot.call(minf(s + 1.2, far)) - inv * w.pos)).slide(w.pos.normalized()); if way.length() < .3: break
		w.facing = way.normalized(); w.step(p, Vector2.ZERO, Vector2(0, 1), fast, DT); t += 1; var at := inv * w.pos
		off = maxf(off, absf(at.y - c.sample_baked(c.get_closest_offset(at)).y)); jolt = maxf(jolt, absf(at.y - was)); air += int(not w.grounded)
	check(s > far - 1 and t < far / (7.0 if fast else 3.5) * 60, "着く (%.1f / %.1f m、%.1f 秒)" % [s, far, t / 60.0]); check(off < .45, "段から落ちない (%.2f m)" % off); check(jolt < (.35 if fast else .2), "つまずかない (一コマで %.2f m)" % jolt); eq(air, 0, "足が離れない")
