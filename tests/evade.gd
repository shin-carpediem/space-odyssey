extends "res://tests/play.gd"
# 調べる用: 前ぶれを見て半秒後に動きだす人が、歩きか走りだけで攻撃をよけられるか
const DT := 1 / 30.0
var p: Planet; var w: Walker
func me() -> Vector3: return w.pos - p.position
func put(at: Vector3) -> void: var d := at.normalized(); w.place(p.position + d * (p.R + p.wade(d, at.length())), w.facing); w.grounded = true
func run() -> void:
	await boot(); p = planet("地球"); w = g.walker; await hoops(); await section(); await shroud()
func stage(at: Vector3) -> void: await land(p, at.normalized()); g.set_process(false); g.monsters.clear(); g.monsters.wait = 1e9; g.fauna.wait = 1e9
# 印 [中心, 半径] から離れる向き
func go(way: Vector3, much: float, run_: bool) -> void:
	if way.slide(me().normalized()).length() > .01: w.facing = way.slide(me().normalized()).normalized()
	w.step(p, Vector2.ZERO, Vector2(0, much), run_, false, DT)
func hoops() -> void:
	var c: Cave = p.dwellers.filter(func(o): return o[0].song == "crystal_hall")[0][0]; await stage(c.mouth + c.out * 90); var n := c.node; var hall: Vector3 = n.mesh.get_meta("spots").heart
	put(n.transform * (hall + Vector3(0, .5, -12))); g.monsters.tick(p, me(), DT); var h: Hoops = g.monsters.list.filter(func(q): return q is Hoops)[0]; h.wake()
	for q: Array in [["barrel", 0, 1], ["drop", 1, 1], ["twin", 2, 1]]: for run_: bool in [false, true]: for late: float in [.3, .6]:
		var hit := 0; var lost := []
		for k in 16:
			put(n.transform * (hall + Vector3(sin(k * 2.4) * 3 * sqrt(k + 1), .5, cos(k * 2.4) * 3 * sqrt(k + 1)))); var from := here_(h); h.stage = q[1]; h.turn = q[2] - 1 if q[0] != "barrel" else 1; h._me = h.into * me(); h._do("warn"); var seen := -1.0
			for i in int((h.warn_sec + h.strike_sec - .1) / DT):
				var l := here_(h); var away := Vector3.ZERO; var marks: Array = h.guns.map(func(o): return Vector3(o[1].x, o[1].z, Hoops.WIDE)) + h.drops.map(func(o): return Vector3(o[0].x, o[0].z, h.size[o[1]] + .3))
				if seen < 0 and (not h.drops.is_empty() or h.move != "drop" and h.t > h.warn_sec - Hoops.FACE): seen = h.t
				if seen >= 0 and h.t > seen + late or h.act == "strike":
					for m: Vector3 in marks: var o := Vector3(l.x - m.x, 0, l.z - m.y); if o.length() < m.z + 1.5: away += (o + Vector3(.05, 0, .02)).normalized() / maxf(o.length(), .3)
				go(h.back.basis * away if away else w.facing, float(away != Vector3.ZERO), run_); g.monsters.tick(p, me(), DT)
				if h._done: hit += 1; lost.append(from.snappedf(.1)); break
		print("結果 輪 %s %s 気づき %.1f 秒: %d 回のうち当たり %d %s" % [h.move, "走り" if run_ else "歩き", late, 16, hit, lost.slice(0, 3)])
func here_(h: Hoops) -> Vector3: return h.into * me()
func section() -> void:
	var c: Cave = p.caves.filter(func(q): return q.song == "lumen")[0]; await stage(c.mouth + c.out * 90); var l := p.lumen; l.make(); l.show_(g, true)
	var at := func(x: float, z: float) -> Vector3: return l.transform * l.in_town(Lumen.FIELD + Vector3(x, 0, z)).origin
	put(at.call(0, 25)); g.monsters.tick(p, me(), DT); await frames(3); for i in 10: g.monsters.tick(p, me(), DT)
	var s: Section = g.monsters.list.filter(func(q): return q is Section)[0]; s.wake()
	for odd in 2: for run_: bool in [false, true]: for late: float in [.3, .6]:
		var hit := 0; var lost := []
		for k in 16:
			var r := 12.0 + 30.0 * k / 16; put(at.call(sin(k * 2.4) * r, cos(k * 2.4) * r)); s.stage = k % 3; s._turn = odd + 1; s._do("warn")   # enter が 1 足す: odd 0 で _turn 2 (道), 1 で 3 (落ちる)
			for i in int((s.warn_sec + 3.2) / DT):
				var q := s._in_mark(s.veil.transform.affine_inverse() * Vector3.ZERO) if false else Vector2.INF; var inv := (s.back).affine_inverse(); var at_ := inv * me(); q = s._in_mark(at_); var way := Vector3.ZERO
				if s.t > s.warn_sec - Section.FIX + late and s.act == "warn" or s.act == "strike":
					if absf(q.x) < s._half.x + 1 and absf(q.y) < s._half.y + 1: way = (Vector3(signf(q.x + .01), 0, 0) if s._half.x - absf(q.x) < s._half.y - absf(q.y) else Vector3(0, 0, signf(q.y))).rotated(Vector3.UP, s._face)
				go(s.back.basis * way if way else w.facing, float(way != Vector3.ZERO), run_); g.monsters.tick(p, me(), DT)
				if s._done: hit += 1; lost.append([r, s.stage]); break
				if s.act == "open": break
		print("結果 断面 %s %s 気づき %.1f 秒: 16 回のうち当たり %d %s" % ["落ちる幕" if odd else "走る幕", "走り" if run_ else "歩き", late, hit, lost.slice(0, 4)])
	l.show_(g, false)
func shroud() -> void:
	var spot := meadow(p, Planet.latlon(50, 60)); await stage(spot * p.R); g.monsters.clear(); var f := g.monsters.spawn(p, "懸層岩", (spot * p.R + w.facing * 120).normalized() * p.R, -w.facing); await frames(2)
	print("岩の層 大きさ %.1f 足もと %.1f m 踏みつけの半径 %.1f m 始まる隔たり %.1f m" % [f.big(), f.room(), 30 + f.big() * 2, 45 + f.big() * 2])
	for q: Array in [["光", 2.0, 24.0, 0.0], ["踏みつけ 足もと", 1.8, 30 + f.big() * 2, f.room()], ["踏みつけ 15 m 離れて", 1.8, 30 + f.big() * 2, f.room() + 15]]: for run_: bool in [false, true]:
		var need := INF; put(spot * p.R); var up := me().normalized(); var out := w.facing; var c := up * p.R - out * float(q[3]); c = c.normalized() * me().length(); for i in 300: go(out, 1, run_); if me().distance_to(c) >= q[2]: need = (i + 1) * DT; break
		print("結果 %s %s: 前ぶれ %.1f 秒、出るのに %.1f 秒" % [q[0], "走り" if run_ else "歩き", q[1], need])
