extends "res://tests/base.gd"
# 閉じた場所 (洞窟と石室) の中では、壁を登れない。どの床に落ちても、入口まで歩いて戻れる
const DT := 1 / 60.0; const GRID := Vector3(1, .8, 1)
var p: Planet; var c: Cave; var inv: Transform3D; var land := {}; var seen := {}   # seen: 升 -> [場所, そこへ来られる升]
func places() -> Array: return ["canyon", "void", "遺構"]   # 残りは indoors_○○.gd。場所を足す時も、そこへ分ける (enter.gd の頭の注と同じ)
func run() -> void:
	p = Planet.new(); p.setup(Galaxy.earth(), 1); p.position = Vector3.ZERO; var only := [OS.get_environment("CAVE")] if OS.get_environment("CAVE") else places()   # 手元では、一つずつ分けて並べて動かせる
	check(p.dwellers.size() >= 2, "洞窟がある")
	for q: Array in p.dwellers: if q[0].song in only and q[0] is not Aloft.Above: c = p.lumen.well if q[0] is Lumen.Above else q[0]; inv = c.node.transform.affine_inverse(); title = "洞窟 " + c.song; flood()
	if "遺構" in only: halls()
	if "lumen" in only: town()
	if "sky" in only: sky()
	p.rocks.drop(); p.free()

func ground(d: Vector3, foot: float) -> float:
	if not land.has(d): land[d] = p.R + p.footing(d)[0]
	return maxf(land[d], p.crags(d * foot).under(d, foot))
func cell(v: Vector3) -> Vector3i: return Vector3i((inv * v / GRID).round())
# 壁を登らずに、at から一歩で行ける所
func paces(at: Vector3, side: Vector3) -> Array[Vector3]:
	var out: Array[Vector3] = []; var x := side.slide(at.normalized()).normalized(); var s := Walker._slope(at, ground); var ways: Array = [s] if s else range(8).map(func(i): return x.rotated(at.normalized(), i * TAU / 8))
	for w: Vector3 in ways:
		var b := at; var ok := true
		for i in 5:
			var d := (b + w * .25).normalized(); var h := ground(d, b.length())
			if h - b.length() > Walker.STEEP:
				if not Walker._ledge(b, w, b.length() + Walker.STEP, ground): ok = false; break
				h = ground(d, b.length() + Walker.STEP - Footing.LIP)
			b = d * h
		if ok: out.append(b)
	return out
# 壁を登らない歩みで、入口から行ける所の全部をたどり、そこから入口へ戻れるかを見る
func flood() -> void:
	land.clear(); seen.clear(); var todo := [c.along(3)]; if c.song == "gears": p.works.make(true); todo.append(c.node.transform * Vector3(32, -7, 14))   # 受け台で上がる、街の上の段からも
	for i in todo.size(): var q: Vector3 = todo[i]; todo[i] = q.normalized() * ground(q.normalized(), q.length()); seen[cell(todo[i])] = [todo[i], []]
	var home := cell(todo[0])
	while todo:
		var at: Vector3 = todo.pop_back(); var k := cell(at)
		for b in paces(at, c.node.basis.x):
			var q := cell(b); if c.into(b) < 0 or q == k: continue
			if not seen.has(q): seen[q] = [b, []]; todo.append(b)
			seen[q][1].append(k)
	var back := {home: home}; var open := [home]   # 升 -> 入口へ向かう、次の升
	while open: var k: Vector3i = open.pop_front(); for f in seen[k][1]: if not back.has(f): back[f] = k; open.append(f)
	var near := func(at: Vector3) -> Vector3i: return back.keys().reduce(func(a, b): return b if seen[b][0].distance_squared_to(at) < seen[a][0].distance_squared_to(at) else a)
	var free := func(at: Vector3) -> bool:   # 升目の道筋から外れた所 (段の上や、くぼみ) からも、歩けば、道筋へ戻れるか
		for i in 16:
			var w := Walker.new(); var up := at.normalized(); w.place(at, c.node.basis.x.slide(up).normalized().rotated(up, i * TAU / 8))
			for f in 240: w.step(p, Vector2.ZERO, Vector2(0, 1), false, DT)
			if w.grounded and not w.grip and seen[near.call(w.pos)][0].distance_to(w.pos) < 1.5: return true
		return false
	var odd := seen.keys().filter(func(q): return not back.has(q) and c.into(seen[q][0]) > 2); var lost := odd if odd.size() > 90 else odd.filter(func(q): return not free.call(seen[q][0]))
	check(seen.size() > 200 and odd.size() < 90 and lost.is_empty(), "行ける %d か所のどこからも、入口へ歩いて戻れる (確かめ直し %d) %s" % [seen.size(), odd.size(), lost.slice(0, 5)])
	var dim := back.keys().filter(func(q): return c.into(seen[q][0]) > Cave.DARK.y and not p.sealed(seen[q][0])); check(dim.is_empty(), "奥の床は、どこも壁を登れない所 %d %s" % [dim.size(), dim.slice(0, 5)])
	var all := back.keys().filter(func(q): return c.into(seen[q][0]) > 4); var held := 0.0; var lone := []; var stuck := []; var swift := 0
	for i in 24:   # 床のあちこちから、壁へ向かって走りつづける
		var w := Walker.new(); var at: Vector3 = seen[all[int(all.size() * (i + .5) / 24)]][0]; var up := at.normalized(); w.place(at, c.node.basis.x.slide(up).normalized().rotated(up, i * 2.4)); var low := 0.0
		for f in 420:
			w.step(p, Vector2(3.0 if f % 90 < 20 else 0.0, 0), Vector2(0, 1), i % 2 == 0, DT)
			if not w.grip or not p.sealed(w.pos): low = 0
			else: low = low if low else w.pos.length(); held = maxf(held, w.pos.length() - low)   # 手をかけてから、上がった高さ
		for f in 90: w.step(p, Vector2.ZERO, Vector2.ZERO, false, DT)
		if not p.sealed(w.pos): continue   # 外へ出た
		var best: Vector3i = near.call(w.pos); var gap: float = seen[best][0].distance_to(w.pos)
		if not w.grounded or w.grip or gap > 1.5:
			if not free.call(w.pos): lone.append([inv * w.pos, gap, w.grounded, w.grip])
			continue
		if i % 4: continue
		var k: Vector3i = best; var t := 0; var since := 0; var aside := 0   # 着いた所から、入口まで、跳ばずに歩いて戻る。since: この目印へ向かいはじめた時
		while k != home and t < 9000:
			var to: Vector3 = seen[k][0]; up = w.pos.normalized(); var way := (to - w.pos).slide(up); if way.length() < .5: k = back[k]; since = t; continue
			if t - since > 150:   # 柱や急な面につかえた。人と同じに、わきへ少しよけてから、道を選び直す
				aside += 1; w.facing = way.normalized().rotated(up, aside * 2.4); for f in 60: w.step(p, Vector2.ZERO, Vector2(0, 1), false, DT); t += 1
				k = near.call(w.pos); since = t; continue
			w.facing = way.normalized(); w.step(p, Vector2.ZERO, Vector2(0, 1), false, DT); t += 1
		swift = maxi(swift, t); if k != home: stuck.append(inv * w.pos)
	check(lone.is_empty(), "壁へ走っても、戻れない所には、とどまらない %s" % [lone.slice(0, 5)]); check(held <= Walker.STEP + Footing.LIP, "手をかけるのは、低い段だけ (%.2f m)" % held); check(stuck.is_empty(), "入口まで歩いて戻れる (長くて %.0f 秒) %s" % [swift / 60.0, stuck])
	var hung := []; var tried := 0   # 登っている途中で中へ入った人と、登っている途中の控え
	for i in 24:
		var s := c.along({"canyon": 4 + i * 1.1, "void": 4 + i * 1.6, "lumen": 4 + i * 2.0, "gears": 60 + i * 5.0}.get(c.song, 200 + i * 5.0)); var up := s.normalized(); var side := c.node.basis.x.slide(up).normalized().rotated(up, i * 2.4); var far := p.rocks.reach(s, side, 40); if far >= 40: continue
		var w := Walker.new(); var at := s + side * (far - .05); w.place(at, side); w.grip = side; w.grounded = true; if i % 2: w.place(up * (p.R + p.deck(at.normalized(), at.length())), side)
		for f in 720: w.step(p, Vector2.ZERO, Vector2(0, 1 if f < 120 else 0), false, DT)
		tried += 1; if p.sealed(w.pos) and (not w.grounded or w.grip or Walker._slope(w.pos, ground)): hung.append([inv * w.pos, w.grounded, w.grip, w._slip])
	check(tried > 8 and hung.is_empty(), "壁に手をかけたまま中へ入っても、床へ降りる (%d) %s" % [tried, hung])
	var stale := 0; var flips := 0   # 入口の境目を速く越えても、場所が飛んでも、登れるかどうかを必ず調べ直す
	for rate: float in [20.0, 60.0]: for how in 2: for way: float in [1.0, -1.0]:   # 走る、突き飛ばされる。入る、出る
		var w := Walker.new(); var at := c.along(0) + c.out * 7 if way > 0 else c.along(13); var up := at.normalized(); w.place(up * (p.R + p.wade(up, at.length())), -c.out * way); var was := -1
		for f in int(rate * 3):
			var here := w.pos; var goal := c.along(maxf(c.into(here), 0) + 4) if way > 0 else c.mouth + c.out * 12; w.facing = (goal - here).slide(here.normalized()).normalized()
			if how == 1 and f % 20 == 0: w.vel = w.facing * 42
			w.step(p, Vector2.ZERO, Vector2(0, 1), true, 1 / rate); if not p.crags(here).close(here): continue
			if here.distance_to(w.pos) > .05 and w._asked == here: stale += int(w._shut != p.sealed(here)); flips += int(was >= 0 and was != int(w._shut)); was = int(w._shut)
			elif here.distance_to(w._asked) > .051: stale += 1
	check(stale == 0 and flips >= 6, "境目を越えるたびに、登れるかどうかを調べ直す (古いまま %d、切り替わり %d)" % [stale, flips])
	var leap := Walker.new(); var miss := 0
	for i in 12: var to := c.along(15) if i % 2 == 0 else c.along(0) + c.out * 7; to = to.normalized() * (p.R + p.wade(to.normalized(), to.length())); leap.pos = to; leap.step(p, Vector2.ZERO, Vector2.ZERO, false, DT); miss += int(p.crags(to).close(to) and leap._shut != p.sealed(to))
	check(miss == 0, "場所が飛んでも、その場で調べ直す (%d)" % miss)
	var out := 0; var rock := 0   # 空の下の面は、外
	for x in range(-24, 25, 2): for z in range(-24, 25, 2): var d := (c.mouth + c.node.basis.x * x + c.node.basis.z * z).normalized(); var h := p.rocks.under(d); if h > p.R + p.height(d) + 1: rock += 1; out += int(p.sealed(d * h))
	check(rock > 20 and out == 0, "入口のまわりの、外の岩は、今までどおり登れる (%d / %d)" % [out, rock])

# 壁へ歩きつづける。まっすぐ、ゆっくり向きを変えながら、歩きと走りで。手をかけてから、段の高さより上へは登らない
func creep(spots: Array, x: Vector3) -> void:
	var high := 0.0; var where := []
	for i in 72:
		var at: Vector3 = spots[int(spots.size() * (i + .5) / 72)]; var up := at.normalized(); var w := Walker.new(); w.place(at, x.slide(up).normalized().rotated(up, i * 2.4)); var low := 0.0
		for f in 480:
			w.step(p, Vector2([0.0, .6, -.6][i % 3], 0), Vector2(0, 1), i % 2 == 0, DT)
			if not w.grip or not p.sealed(w.pos): low = 0; continue
			low = low if low else w.pos.length(); if w.pos.length() - low > high: high = w.pos.length() - low; where = [i, f, w.pos]
	check(high <= Walker.STEP + .05, "歩きつづけても、低い段より上へは登らない (%.2f m) %s" % [high, where])

func halls() -> void:
	for n: Node3D in p.ruins:
		title = "遺構 %d" % p.ruins.find(n); var high := 0.0; var left := 0
		for i in 16:
			var at := n.position + n.basis.x.rotated(n.basis.y, i * 2.4) * sqrt(i / 16.0) * 33; var d := at.normalized(); var w := Walker.new(); w.place(d * (p.R + p.wade(d)), n.basis.x.rotated(n.basis.y, i * 1.7)); var low := w.pos.length()
			for f in 300: w.step(p, Vector2.ZERO, Vector2(0, 1), true, DT); if w.grounded: high = maxf(high, w.pos.length() - low)
			for goal: float in [20.0, 60.0]:
				var t := 0
				while t < 900: var way := (n.position + n.basis.z * goal - w.pos).slide(w.pos.normalized()); if way.length() < 2: break
				else: w.facing = way.normalized(); w.step(p, Vector2.ZERO, Vector2(0, 1), false, DT); t += 1
			left += int(p.sealed(w.pos))
		creep(range(72).map(func(i): var d := (n.position + n.basis.x.rotated(n.basis.y, i * 2.4) * sqrt((i + .5) / 72) * 34).normalized(); return d * (p.R + p.wade(d))), n.basis.x)
		check(high < 2.5, "中で壁を登れない (%.1f m)" % high); eq(left, 0, "どこからも、歩いて出られる")

# 光の街: 黒い水のどこに落ちても、塔のあいだを通って、通路の口まで歩いて戻れる。段の上からも、壁を登らずに降りて戻れる
func town() -> void:
	title = "光の街"; var l := p.lumen; l.make(); l.sky.on = true; land.clear(); const N := 130; const CELL := 1.5; var wide := N * 2 + 1
	var spot := func(i: int, y: float) -> Vector3: return l.transform * l.in_town(Vector3((i % wide - N) * CELL, y, (i / wide - N) * CELL)).origin
	var index := func(at: Vector3) -> int: var v: Vector3 = (l.transform * l.in_town(Vector3.ZERO)).affine_inverse() * at; return roundi(v.x / CELL) + N + (roundi(v.z / CELL) + N) * wide if maxf(absf(v.x), absf(v.z)) < N * CELL else -1   # -1: 升の外
	var open := PackedByteArray(); open.resize(wide * wide); var decks := []
	for i in open.size():
		var q: Vector3 = spot.call(i, 0); var d := q.normalized(); open[i] = int([Vector3.ZERO, l.basis.x, -l.basis.x, l.basis.z, -l.basis.z].all(func(o: Vector3) -> bool: return p.rocks.under((q + o * .7).normalized(), q.length()) < q.length() + .5))   # 体の幅で立てるか
		if open[i] and i % wide > N - 30 and i % wide < N + 30 and i / wide > N + 55: var top := p.rocks.under(d, q.length() + 14) - q.length(); if top > 2: decks.append(d * (q.length() + top))
	var home: int = index.call(l.transform * l.in_town(Vector3(0, 0, Lumen.FAR - 12)).origin); var back := {home: home}; var todo := [home]; var k := 0
	while k < todo.size():
		var i: int = todo[k]; k += 1
		for j: int in [i - 1, i + 1, i - wide, i + wide]: if j >= 0 and j < open.size() and absi(j % wide - i % wide) < 2 and open[j] and not back.has(j):
			var a: Vector3 = spot.call(i, 1); var b: Vector3 = spot.call(j, 1); if p.rocks.reach(a, a.direction_to(b), CELL) >= CELL: back[j] = i; todo.append(j)   # 通路の薄い壁をまたがない
	var wet := open.count(1); check(wet > 40000 and back.size() == wet, "水の上の %d か所のうち、口まで歩いて戻れない所 %d" % [wet, wet - back.size()]); check(decks.size() > 60, "段の上 %d" % decks.size())
	var left := []; var high := 0.0; var tried := 0
	for i in 32:   # 半分は段の上から、半分は水の上から、壁や塔へ走りつづける
		var w := Walker.new(); var at: Vector3 = decks[decks.size() * (i / 2) / 16] if i % 2 else spot.call(todo[todo.size() * i / 64], 0); var up := at.normalized(); w.place(at, l.basis.x.slide(up).normalized().rotated(up, i * 2.4)); w.grounded = true; var floor_ := at.length()
		for f in 600: w.step(p, Vector2(2.0 if f % 90 < 20 else 0.0, 0), Vector2(0, 1), i % 4 > 1, DT); if w.grounded: high = maxf(high, w.pos.length() - floor_)
		var j: int = index.call(w.pos); var t := 0
		while j != home and t < 4800:   # 本当に歩いて戻る。段の上なら、まず端から降りる
			if not back.has(j) or w.pos.length() - (spot.call(j, 0) as Vector3).length() > 1.5:
				var side := [j - 1, j + 1, j - wide, j + wide, j - 1 - wide, j + 1 - wide, j - 1 + wide, j + 1 + wide].filter(func(q): return j >= 0 and back.has(q)); var k_ := floori(t / 90.0)   # 道筋の外。隣の道筋か、口の方へ。塔の角につかえないよう、一度おきに、わきへそれる
				if t % 90 == 0: w.facing = ((spot.call(side[k_ % side.size()] if side else home, 0) as Vector3) - w.pos).slide(w.pos.normalized()).normalized().rotated(w.pos.normalized(), 0.0 if side or k_ % 2 == 0 else k_ * .9)
				w.step(p, Vector2.ZERO, Vector2(0, 1), false, DT); t += 1; j = index.call(w.pos); continue
			var to: Vector3 = spot.call(back[j], 0); var way := (to - w.pos).slide(w.pos.normalized()); if way.length() < .6: j = back[j]; continue
			w.facing = way.normalized(); w.step(p, Vector2.ZERO, Vector2(0, 1), true, DT); t += 1
		tried += 1; if j != home: left.append(((l.transform * l.in_town(Vector3.ZERO)).affine_inverse() * w.pos).snappedf(.1))
	creep(range(72).map(func(i): return decks[decks.size() * (i / 2) / 36] if i % 2 else spot.call(todo[todo.size() * i / 72], 0)), l.basis.x)
	check(left.is_empty(), "どこで走っても、口まで歩いて戻れる (%d 通り) %s" % [tried, left]); check(high < 7, "塔や段の壁を登れない (%.1f m)" % high); l.sky.on = false

# 浮いた街: 裂け目の中でも、街のどの段でも、壁を登らずに、入った所へ歩いて戻れる。落ちた人を風が戻すのと、石を渡る道は tests/aloft.gd
func sky() -> void:
	title = "浮いた街"; root.add_child(p); var a := p.aloft; c = a.well; var out := c.out; var high := 0.0; var left := []
	for i in 24:   # 裂け目の奥で、壁へ歩き、走りつづけてから、外へ出て、また奥まで入る
		var w := Walker.new(); var at := c.along(13.5); var up := at.normalized(); w.place(up * (p.R + p.wade(up, at.length())), out.slide(up).normalized().rotated(up, i * 2.4)); var low := w.pos.length()
		for f in 420:
			if c.into(w.pos) < 6: break   # 外へ出たら、そこまで。石柱の外の面は、登ってよい
			w.step(p, Vector2(2.0 if f % 90 < 20 else 0.0, 0), Vector2(0, 1), i % 2 == 0, DT); high = maxf(high, w.pos.length() - low)
		var t := 0
		var road := range(12, -1, -1).map(func(m: int) -> Vector3: return c.along(m)) + [c.mouth + out * 12]; var gone := false
		for to: Vector3 in road + range(14).map(func(m: int) -> Vector3: return c.along(m)):   # 道のまん中を、外まで出て、また奥まで
			while t < 2400 and (to - w.pos).slide(w.pos.normalized()).length() > .7: w.facing = (to - w.pos).slide(w.pos.normalized()).normalized(); w.step(p, Vector2.ZERO, Vector2(0, 1), i % 2 == 0, DT); t += 1
			gone = gone or not p.sealed(w.pos)
		if t >= 2400 or not gone: left.append((c.node.transform.affine_inverse() * w.pos).snappedf(.1))
	check(left.is_empty(), "裂け目のどこからも、歩いて出て、また奥まで入れる %s" % [left]); check(high < 3, "裂け目の壁を登れない (%.1f m)" % high)
	a._res = load(Aloft.FILE); a._plan(); while a._todo: a._todo.pop_front().call()
	a.sky.on = true; for q in a._rocks: p.rocks.solid(q, true)
	var flat := a.transform * Aloft.on(Aloft.TOWN); inv = flat.affine_inverse(); land.clear(); seen.clear(); var from := flat * Vector3(6, .2, 30); var home := cell(from); seen[home] = [from, []]; var todo := [from]
	while todo:
		var at: Vector3 = todo.pop_back(); var k := cell(at)
		for b in paces(at, flat.basis.x):
			var q := cell(b); if q == k or (inv * b).y < -2: continue   # 縁の外へは落ちて、風に戻される
			if not seen.has(q): seen[q] = [b, []]; todo.append(b)
			seen[q][1].append(k)
	var back := {home: true}; var open := [home]
	while open: for f in seen[open.pop_back()][1]: if not back.has(f): back[f] = true; open.append(f)
	var freed := func(w: Walker) -> bool:   # 道筋から外れた所 (すきまなど) からも、歩けば、道筋へ戻れるか。縁から落ちれば、風に戻される
		for t in 1920:
			if (inv * w.pos).y < -2 or w.grounded and back.has(cell(w.pos)): return true
			w.facing = flat.basis.x.slide(w.pos.normalized()).normalized().rotated(w.pos.normalized(), floorf(t / 240.0) * TAU / 8); w.step(p, Vector2.ZERO, Vector2(0, 1), false, DT)
		return false
	var odd := seen.keys().filter(func(q): return not back.has(q)); var lost := odd.filter(func(q): var w := Walker.new(); w.place(seen[q][0], flat.basis.x); return not freed.call(w))
	check(seen.size() > 5000 and odd.size() < 40 and lost.is_empty(), "歩ける %d か所のどこからも、着いた所へ戻れる (確かめ直し %d) %s" % [seen.size(), odd.size(), lost.slice(0, 5)])
	for q: Array in preload("res://world/aloft_bake.gd").DECKS: check(back.keys().any(func(k): var v: Vector3 = inv * seen[k][0] - q[0]; return absf(v.y) < .6 and Vector2(v.x, v.z).length() < q[1] * .6), "高さ %.0f m の床へ、歩いて行き来できる" % q[0].y)
	var all := back.keys(); var stuck := []
	for i in 32:   # 床のあちこちから、塔や花びらへ歩き、走りつづける
		var w := Walker.new(); var at: Vector3 = seen[all[int(all.size() * (i + .5) / 32)]][0]; var up := at.normalized(); w.place(at, flat.basis.x.slide(up).normalized().rotated(up, i * 2.4))
		for f in 420: if (inv * w.pos).y > -2: w.step(p, Vector2(2.0 if f % 90 < 20 else 0.0, 0), Vector2(0, 1), i % 2 == 0, DT)
		if not freed.call(w): stuck.append((inv * w.pos).snappedf(.1))
	check(stuck.is_empty(), "どこで壁へ走っても、道筋へ戻れる %s" % [stuck]); a.sky.on = false; root.remove_child(p)
