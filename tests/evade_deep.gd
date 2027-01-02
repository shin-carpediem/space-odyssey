extends "res://tests/play.gd"
# 洞窟の奥の輪と、光の街の断面の攻めは、気づくまで 0.6 秒かかる人でも、歩きだけでよけられる。跳ばない、避けない
const DT := 1 / 30.0; const LATE := .6; const TRIES := 16
var p: Planet; var w: Walker
func run() -> void: await boot(); p = planet("地球"); w = g.walker; await hoops(); await section()
func me() -> Vector3: return w.pos - p.position
func put(at: Vector3) -> void: var d := at.normalized(); w.place(p.position + d * (p.R + p.wade(d, at.length())), w.facing); w.grounded = true
func stage(at: Vector3) -> void: await land(p, at.normalized()); g.set_process(false); g.monsters.clear(); g.monsters.wait = 1e9; g.fauna.wait = 1e9
func go(way: Vector3) -> void:
	way = way.slide(me().normalized()); if way.length() > .01: w.facing = way.normalized()
	w.step(p, Vector2.ZERO, Vector2(0, float(way.length() > .01)), false, false, DT); g.monsters.tick(p, me(), DT)

func hoops() -> void:
	var c: Cave = p.dwellers.filter(func(o): return o[0].song == "crystal_hall")[0][0]; await stage(c.mouth + c.out * 90); var n := c.node; var hall: Vector3 = n.mesh.get_meta("spots").heart
	put(n.transform * (hall + Vector3(0, .5, -12))); g.monsters.tick(p, me(), DT); var h: Hoops = g.monsters.list.filter(func(q): return q is Hoops)[0]; h.wake()
	for kind: int in 3:
		var hit := []; title = "輪の攻め %d" % kind
		for k in TRIES:
			put(n.transform * (hall + Vector3(sin(k * 2.4) * 3 * sqrt(k + 1), .5, cos(k * 2.4) * 3 * sqrt(k + 1)))); h.stage = kind; h.turn = 1 if kind == 0 else 0; h._me = h.into * me(); h._do("warn"); var seen := -1.0
			for i in int((h.warn_sec + h.strike_sec - .1) / DT):
				var l: Vector3 = h.into * me(); var away := Vector3.ZERO; var marks: Array = h.guns.map(func(o): return Vector3(o[1].x, o[1].z, Hoops.WIDE)) + h.drops.map(func(o): return Vector3(o[0].x, o[0].z, h.size[o[1]] + .3))
				if seen < 0 and (not h.drops.is_empty() or h.move != "drop" and h.t > h.warn_sec - Hoops.FACE): seen = h.t
				if seen >= 0 and h.t > seen + LATE or h.act == "strike":
					for m: Vector3 in marks: var o := Vector3(l.x - m.x, 0, l.z - m.y); if o.length() < m.z + 1.5: away += (o + Vector3(.05, 0, .02)).normalized() / maxf(o.length(), .3)
				go(h.back.basis * away); if h._done: hit.append(k); break
		check(hit.is_empty(), "%s: 歩いてよけられる %s" % [h.move, hit])

func section() -> void:
	var c: Cave = p.caves.filter(func(q): return q.song == "lumen")[0]; await stage(c.mouth + c.out * 90); var l := p.lumen; l.make(); l.show_(g, true)
	var at := func(x: float, z: float) -> Vector3: return l.transform * l.in_town(Lumen.FIELD + Vector3(x, 0, z)).origin
	put(at.call(0, 25)); g.monsters.tick(p, me(), DT); await frames(3); for i in 10: g.monsters.tick(p, me(), DT)
	var s: Section = g.monsters.list.filter(func(q): return q is Section)[0]; s.wake()
	for odd in 2:
		var hit := []; title = "断面の攻め: " + ["走る幕", "落ちる幕"][odd]
		for k in TRIES:
			var r := 12.0 + 30.0 * k / TRIES; put(at.call(sin(k * 2.4) * r, cos(k * 2.4) * r)); s.stage = k % 3; s._turn = odd + 1; s._do("warn")
			for i in int((s.warn_sec + 3.2) / DT):
				var q := s._in_mark(s.back.affine_inverse() * me()); var way := Vector3.ZERO
				if (s.t > s.warn_sec - Section.FIX + LATE and s.act == "warn" or s.act == "strike") and absf(q.x) < s._half.x + 1 and absf(q.y) < s._half.y + 1: way = (Vector3(signf(q.x + .01), 0, 0) if s._half.x - absf(q.x) < s._half.y - absf(q.y) else Vector3(0, 0, signf(q.y))).rotated(Vector3.UP, s._face)
				go(s.back.basis * way); if s._done: hit.append(k); break
				if s.act == "open": break
		check(hit.is_empty(), "歩いてよけられる %s" % [hit])
	l.show_(g, false)
