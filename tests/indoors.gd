extends "res://tests/base.gd"
# 閉じた場所 (洞窟と石室) の中では、壁を登れない。どの床に落ちても、入口まで歩いて戻れる
const DT := 1 / 60.0; const GRID := Vector3(1, .8, 1)
var p: Planet; var c: Cave; var inv: Transform3D; var land := {}; var seen := {}   # seen: 升 -> [場所, そこへ来られる升]
func run() -> void:
	p = Planet.new(); p.setup(Galaxy.earth(), 1); p.position = Vector3.ZERO; var only := OS.get_environment("CAVE")   # 手元では、一つずつ分けて並べて動かせる
	check(p.dwellers.size() >= 2, "洞窟がある")
	for q: Array in p.dwellers: if only in ["", q[0].song]: c = q[0]; inv = c.node.transform.affine_inverse(); title = "洞窟 " + c.song; flood()
	if only in ["", "遺構"]: halls()
	p.rocks.drop(); p.free()

func ground(d: Vector3, foot: float) -> float:
	if not land.has(d): land[d] = p.R + p.footing(d)[0]
	return maxf(land[d], p.crags(d * foot).under(d, foot))
func cell(v: Vector3) -> Vector3i: return Vector3i((inv * v / GRID).round())
# 壁を登らない歩みで、入口から行ける所の全部をたどり、そこから入口へ戻れるかを見る
func flood() -> void:
	land.clear(); seen.clear(); var todo := [c.along(3)]; if c.song == "gears": p.works.make(true); todo.append(c.node.transform * Vector3(32, -7, 14))   # 受け台で上がる、街の上の段からも
	for i in todo.size(): var q: Vector3 = todo[i]; todo[i] = q.normalized() * ground(q.normalized(), q.length()); seen[cell(todo[i])] = [todo[i], []]
	var home := cell(todo[0])
	while todo:
		var at: Vector3 = todo.pop_back(); var k := cell(at); var x := c.node.basis.x.slide(at.normalized()).normalized(); var s := Walker._slope(at, ground); var ways: Array = [s] if s else range(8).map(func(i): return x.rotated(at.normalized(), i * TAU / 8))
		for w: Vector3 in ways:
			var b := at; var ok := true
			for i in 5:
				var d := (b + w * .25).normalized(); var h := ground(d, b.length())
				if h - b.length() > Walker.STEEP:
					if not Walker._ledge(b, w, b.length() + Walker.STEP, ground): ok = false; break
					h = ground(d, b.length() + Walker.STEP - Footing.LIP)
				b = d * h
			if not ok or c.into(b) < 0: continue
			var q := cell(b); if q == k: continue
			if not seen.has(q): seen[q] = [b, []]; todo.append(b)
			seen[q][1].append(k)
	var back := {home: home}; var open := [home]   # 升 -> 入口へ向かう、次の升
	while open: var k: Vector3i = open.pop_front(); for f in seen[k][1]: if not back.has(f): back[f] = k; open.append(f)
	var near := func(at: Vector3) -> Vector3i: return back.keys().reduce(func(a, b): return b if seen[b][0].distance_squared_to(at) < seen[a][0].distance_squared_to(at) else a)
	var free := func(at: Vector3) -> bool:   # 升目の道筋から外れた所 (跳んで乗った段や、くぼみ) からも、歩くか跳ぶかすれば、道筋へ戻れるか
		for i in 16:
			var w := Walker.new(); var up := at.normalized(); w.place(at, c.node.basis.x.slide(up).normalized().rotated(up, i * TAU / 8))
			for f in 240: w.step(p, Vector2.ZERO, Vector2(0, 1), false, i > 7 and f % 30 == 0, DT)
			if w.grounded and not w.grip and seen[near.call(w.pos)][0].distance_to(w.pos) < 1.5: return true
		return false
	var odd := seen.keys().filter(func(q): return not back.has(q) and c.into(seen[q][0]) > 2); var lost := odd if odd.size() > 60 else odd.filter(func(q): return not free.call(seen[q][0]))
	check(seen.size() > 500 and odd.size() < 60 and lost.is_empty(), "行ける %d か所のどこからも、入口へ歩いて戻れる (確かめ直し %d) %s" % [seen.size(), odd.size(), lost.slice(0, 5)])
	var dim := back.keys().filter(func(q): return c.into(seen[q][0]) > Cave.DARK.y and not p.sealed(seen[q][0])); check(dim.is_empty(), "奥の床は、どこも壁を登れない所 %d %s" % [dim.size(), dim.slice(0, 5)])
	var all := back.keys().filter(func(q): return c.into(seen[q][0]) > 4); var held := 0.0; var lone := []; var stuck := []; var swift := 0
	for i in 24:   # 床のあちこちから、壁へ向かって走り、跳びつづける
		var w := Walker.new(); var at: Vector3 = seen[all[int(all.size() * (i + .5) / 24)]][0]; var up := at.normalized(); w.place(at, c.node.basis.x.slide(up).normalized().rotated(up, i * 2.4)); var low := 0.0
		for f in 420:
			var b4 := w.pos; var bg := w.grip; var bs := [w.grounded, w._slip, w.rise, w.vel.length(), w._base - w.pos.length()]
			w.step(p, Vector2(3.0 if f % 90 < 20 else 0.0, 0), Vector2(0, 1), i % 2 == 0, i % 3 > 0 and f % 25 == 0, DT)
			if absf(w.pos.length() - b4.length()) > .7 or low and w.grip and w.pos.length() - low > 1.5 and w.pos.length() > b4.length() + .05: print('跳ね %d %d ' % [i, f], inv * b4, ' → ', inv * w.pos, ' 手 ', bg, w.grip, bs, [w.grounded, w._slip, w.rise], ' 床 ', ground(b4.normalized(), b4.length()) - b4.length(), ' ', ground(w.pos.normalized(), w.pos.length()) - w.pos.length(), ' 前で ', ground(w.pos.normalized(), b4.length()) - b4.length())
			if not w.grip or not p.sealed(w.pos): low = 0
			else: low = low if low else w.pos.length(); held = maxf(held, w.pos.length() - low)   # 手をかけてから、上がった高さ
		for f in 90: w.step(p, Vector2.ZERO, Vector2.ZERO, false, false, DT)
		if not p.sealed(w.pos): continue   # 外へ出た
		var best: Vector3i = near.call(w.pos); var gap: float = seen[best][0].distance_to(w.pos)
		if not w.grounded or w.grip or gap > 1.5:
			if not free.call(w.pos): lone.append([inv * w.pos, gap, w.grounded, w.grip])
			continue
		if i % 4: continue
		var k: Vector3i = best; var t := 0   # 着いた所から、入口まで、本当に歩いて戻る
		while k != home and t < 9000:
			var to: Vector3 = seen[k][0]; up = w.pos.normalized(); var way := (to - w.pos).slide(up); if way.length() < .5: k = back[k]; continue
			w.facing = way.normalized(); w.step(p, Vector2.ZERO, Vector2(0, 1), false, t % 240 > 200 and t % 20 == 0, DT); t += 1
		swift = maxi(swift, t); if k != home: stuck.append(inv * w.pos)
	check(lone.is_empty(), "壁へ走っても跳んでも、戻れない所には、とどまらない %s" % [lone.slice(0, 5)]); check(held <= Walker.STEP + .1, "手をかけるのは、低い段だけ (%.2f m)" % held); check(stuck.is_empty(), "入口まで歩いて戻れる (長くて %.0f 秒) %s" % [swift / 60.0, stuck])
	var hung := []; var tried := 0   # 登っている途中で中へ入った人と、登っている途中の控え
	for i in 24:
		var s := c.along({"canyon": 4 + i * 1.1, "gears": 60 + i * 5.0}.get(c.song, 200 + i * 5.0)); var up := s.normalized(); var side := c.node.basis.x.slide(up).normalized().rotated(up, i * 2.4); var far := p.rocks.reach(s, side, 40); if far >= 40: continue
		var w := Walker.new(); var at := s + side * (far - .05); w.place(at, side); w.grip = side; w.grounded = true; if i % 2: w.place(up * (p.R + p.deck(at.normalized(), at.length())), side)
		for f in 720: w.step(p, Vector2.ZERO, Vector2(0, 1 if f < 120 else 0), false, false, DT)
		tried += 1; if not w.grounded or w.grip or p.sealed(w.pos) and Walker._slope(w.pos, ground): hung.append([inv * w.pos, w.grounded, w.grip, w._slip])
	check(tried > 8 and hung.is_empty(), "壁に手をかけたまま中へ入っても、床へ降りる (%d) %s" % [tried, hung])
	var out := 0; var rock := 0   # 空の下の面は、外
	for x in range(-24, 25, 2): for z in range(-24, 25, 2): var d := (c.mouth + c.node.basis.x * x + c.node.basis.z * z).normalized(); var h := p.rocks.under(d); if h > p.R + p.height(d) + 1: rock += 1; out += int(p.sealed(d * h))
	check(rock > 20 and out == 0, "入口のまわりの、外の岩は、今までどおり登れる (%d / %d)" % [out, rock])

func halls() -> void:
	for n: Node3D in p.ruins:
		title = "遺構 %d" % p.ruins.find(n); var high := 0.0; var left := 0
		for i in 16:
			var at := n.position + n.basis.x.rotated(n.basis.y, i * 2.4) * sqrt(i / 16.0) * 33; var d := at.normalized(); var w := Walker.new(); w.place(d * (p.R + p.wade(d)), n.basis.x.rotated(n.basis.y, i * 1.7)); var low := w.pos.length()
			for f in 300: w.step(p, Vector2.ZERO, Vector2(0, 1), true, f % 30 == 0, DT); if w.grounded: high = maxf(high, w.pos.length() - low)
			for goal: float in [20.0, 60.0]:
				var t := 0
				while t < 900: var way := (n.position + n.basis.z * goal - w.pos).slide(w.pos.normalized()); if way.length() < 2: break
				else: w.facing = way.normalized(); w.step(p, Vector2.ZERO, Vector2(0, 1), false, false, DT); t += 1
			left += int(p.sealed(w.pos))
		check(high < 2.5, "中で壁を登れない (%.1f m)" % high); eq(left, 0, "どこからも、歩いて出られる")
