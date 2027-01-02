extends "res://tests/play.gd"
# 調べる用: 技で欠けた床の穴から、跳ばずに出られるか。HOP=1 なら跳ぶ
const DT := 1 / 30.0
var p: Planet; var hop := false
func where() -> String: return OS.get_environment("PLACE")
func calm() -> void: while not p.grand._busy.is_empty(): OS.delay_msec(2); await process_frame
func floor_(at: Vector3) -> Vector3: var d := at.normalized(); return d * (p.R + p.deck(d, at.length()))
func inside(at: Vector3) -> Vector3: var d := at.normalized(); return d * (p.R + p.wade(d, at.length()))
# 16 の向きへ、まっすぐ 6 秒歩く。どれかで far m 離れられるか
func leaves(at: Vector3, far: float) -> Array:
	var most := 0.0; var up := at.normalized(); var x := up.cross(Vector3(.3, .8, .5)).normalized(); var n := 0
	for run_ in [false, true]: for i in 16:
		var w := Walker.new(); w.place(p.position + at, x.rotated(up, i * TAU / 16)); w.grounded = true; var best := 0.0
		for f in 180:
			w.step(p, Vector2.ZERO, Vector2(0, 1), run_, hop and f % 15 == 0, DT); best = maxf(best, (w.pos - p.position - at).slide(up).length()); if best > far: n += 1; break
		most = maxf(most, best)
	return [n, most]
func run() -> void:
	await boot(); p = planet("地球"); var only := where(); hop = "+" in only; only = only.trim_suffix("+")
	for q: Array in p.dwellers:
		var c: Cave = p.lumen.well if q[0] is Lumen.Above else q[0]; if only != c.song: continue
		if c.song == "gears": p.works.make(true)
		if c.song == "lumen": p.lumen.make()
		await land(p, (c.mouth + c.out * 90).normalized()); g.set_process(false); g.monsters.clear(); g.monsters.wait = 1e9; var long := 0.0; for i in c.path.size() - 1: long += c._at(i).distance_to(c._at(i + 1))
		var spots := []; var n := 14; for i in n: spots.append(c.along(2 + (long - 6) * (i + .5) / n))
		await bite(c.song, spots, func(at): return c.into(at))
	if only == "遺構": for n: Node3D in p.ruins:
		await land(p, (n.position + n.basis.z * 90).normalized()); g.set_process(false); g.monsters.clear(); g.monsters.wait = 1e9
		await bite("遺構 %d" % p.ruins.find(n), range(12).map(func(i): return n.position + n.basis.x.rotated(n.basis.y.normalized(), i * 2.4) * (4 + i * 2.5) + n.basis.y.normalized() * 3), func(at): return at.distance_to(n.position))
	if only == "外": for n: MeshInstance3D in p.wonders:
		await land(p, n.position.normalized().rotated(n.basis.x.normalized(), 200 / p.R)); g.set_process(false); g.monsters.clear(); g.monsters.wait = 1e9; var wide := n.mesh.get_aabb().size.x * .3; var s := []
		for i in 4: var d := (n.position + n.basis.x.rotated(n.basis.y.normalized(), i * 2.4).normalized() * wide * sqrt((i + .5) / 4)).normalized(); s.append(d * (p.rocks.under(d) + 1.5) if p.rocks.under(d) > 0 else d * (p.R + p.ground(d) + 1.5))
		await bite(n.get_meta("name"), s, func(at): return at.distance_to(n.position))
func bite(what: String, spots: Array, deep: Callable) -> void:
	title = what; var bad := 0; var worst := 0.0; var tried := 0; var was := spots.map(func(q): return inside(q).length())
	for t in 3: for q: Vector3 in spots: p.grand.strike(inside(q) + q.normalized() * .5, 40); await calm()
	for i in spots.size(): for o in 5:
		var q: Vector3 = spots[i]; var up := q.normalized(); var x := up.cross(Vector3(.3, .8, .5)).normalized(); var at := inside(q + (x.rotated(up, o * TAU / 4) * 1.6 if o else Vector3.ZERO)); tried += 1
		if o == 0: worst = maxf(worst, was[i] - at.length())
		if p.grand and absf(at.length() - q.length()) > 15: continue
		var got := leaves(at, 6.0); if got[0] == 0: bad += 1; print("  出られない %s 奥 %.0f m 深さ %.1f 進めた %.1f m 閉じた所 %s" % [what, deep.call(at), was[i] - at.length(), got[1], p.sealed(at)])
	print("結果 %s: 調べた %d、出られない %d、いちばん深い穴 %.1f m" % [what, tried, bad, worst])
