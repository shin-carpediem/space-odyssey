extends "res://tests/enter.gd"
# 跳ばずに、歩きと走りだけで通れるか: 技で何度も荒らした入口を、外から部屋まで入り、出てくる。残りの場所は onfoot_○○.gd。野と街は onfoot_field.gd
func places() -> Array: return ["canyon", "void"]
func sides() -> Array: return [0.0]
func run() -> void: patience = 1.5; await super()
func hows() -> Array: return ["歩", "走"]
func level(at: Vector3) -> float: var d := at.normalized(); return p.R + p.deck(d, at.length())   # 道のまん中から見下ろした床
func calm() -> void: while not p.grand._busy.is_empty(): OS.delay_msec(2); await process_frame
func visit(mouth: Vector3, out: Vector3, path: Array) -> void:
	await batter(mouth, out, path); await through(mouth, out, path)
	p.grand.heal(mouth, 400, 0); p.grand.heal(mouth, 400, 1); await calm()
func through(mouth: Vector3, out: Vector3, path: Array) -> void: await super.visit(mouth, out, path)
# 崖ごと崩す大きな技を、入口の内と外へ何度も。床の深さを見る
func batter(mouth: Vector3, out: Vector3, path: Array) -> void:
	await land(p, (mouth + out.slide(mouth.normalized()).normalized() * 90).normalized()); await secs(1); g.monsters.clear()
	var line := Curve3D.new(); for q: Vector3 in path: line.add_point(q)
	var marks := range(0, int(minf(line.get_baked_length(), 60)), 2).map(func(s: int) -> Vector3: return line.sample_baked(s)); var was := marks.map(level); var up := mouth.normalized(); var side := out.cross(up).normalized()
	for turn in 4: for at: Vector3 in [mouth + out * 3, mouth - out * 3, mouth + side * 6 + up * 2, mouth - side * 6 + up * 2, mouth + up * 8, path[-1], marks[marks.size() / 2]]: p.grand.strike(at, 40); await calm()   # 崖ごと崩す大きな技を、入口の内と外へ何度も
	var deep := 0.0; for i in marks.size(): deep = maxf(deep, was[i] - level(marks[i]))
	var n: int = p.grand.hosts.values().reduce(func(a: int, h: Breakage.Host) -> int: return a + h.bites.size(), 0); check(n > 3, "欠けている (%d)" % n); check(deep < 1.05, "床は 1 m より深くえぐれない (%.2f m)" % deep)
