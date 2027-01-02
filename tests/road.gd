extends "res://tests/base.gd"
# 東京のすぐ外から、歩きと走りの入力だけで、水に入らずに、街・遺構・洞窟の入口のどこへも歩き着き、帰ってこられる (順は world/whorl.gd の PLACES)。腕から腕へ渡る近道も歩く
const CELL := 24.0; const WIDE := 30   # 道を探す升の大きさ (m) と、まっすぐな線から左右へ探す升の数
const GORGE: Array[Vector2] = [Vector2(-122, -8), Vector2(-96, -6), Vector2(-84, 0), Vector2(-72, 4), Vector2(-64, 8), Vector2(-48, 12), Vector2(-30, 8), Vector2(-14, 12)]   # グランドキャニオンの外から、谷の底を通って洞窟の前まで (台地の節の x、z)。狭い谷なので、24 m の升では探せない
var p: Planet; var walked := 0.0; var wet := 0

func run() -> void:
	p = Planet.new(); p.setup(Galaxy.earth(), 1); p.position = Vector3.ZERO
	var goals := {}   # 名前 → 着く所 (星の座標)
	for c in p.cities: var to := Whorl.spot("富士山") if c.title == "東京" else p.cities[0].center; goals[c.title] = _dry(c.center, to, c.radius + 30, c.radius + 260)
	for n in p.wonders: goals[n.get_meta("name")] = _dry(n.position.normalized(), p.cities[0].center, n.get_meta("r") if Wonders.kind_of(n) == "滝" else 0.0, n.get_meta("r") + 130)   # 滝は、川と滝つぼの外の岸
	for i in p.ruins.size(): goals["遺構%d" % (i + 1)] = (p.ruins[i].transform * Vector3(0, 2, Planet.HALL + 62)).normalized()
	for i in p.ruins.size(): var off := p.ruins[i].position.normalized().angle_to(Whorl.spot("遺構%d" % (i + 1))) * p.R; check(off < 150, "遺構%d は、決めた所のそばに立つ (%.0f m)" % [i + 1, off])   # 平らな所を探して遠くへずれると、道の景色も、隕石の落とせる野も変わる
	var mouths := {}
	for c in p.caves: if c.node.get_meta("name") != "": mouths[c.node.get_meta("name")] = c; goals[c.node.get_meta("name")] = (c.mouth + c.out * 26).normalized()   # 名のない空洞は、洞窟の奥からだけ行く別世界
	check(mouths.size() >= 3 and p.ruins.size() == 3, "入口のある所 %s" % [mouths.keys()])
	var gorge: Array = GORGE.map(func(q): return (mouths["グランドキャニオン"].node.transform * Vector3(q.x, 0, q.y)).normalized()); goals["グランドキャニオン"] = gorge[0]
	var roads := [Whorl.PLACES.keys()]; for i in Whorl.BRIDGES.size():
		var t: float = Whorl.BRIDGES[i][0]; var two := ["近道%d の外の腕" % (i + 1), "近道%d の内の腕" % (i + 1)]; goals[two[0]] = _dry(Whorl.at(t, 330 - Whorl.half(t)), Whorl.at(t), 0, 200); goals[two[1]] = _dry(Whorl.at(t - 1, Whorl.half(t - 1) - 330), Whorl.at(t - 1), 0, 200); roads.append(two)
	var reached := {"東京": true}; var w := Walker.new()
	for road in roads: for i in road.size() - 1:
		title = road[i] + "→" + road[i + 1]; var a: Vector3 = goals[road[i]]; var b: Vector3 = goals[road[i + 1]]; var path := _path(a, b)
		check(not path.is_empty(), "水に入らない道がある"); if path.is_empty(): continue
		_put(w, a); walked = 0; wet = 0; var ok := true
		for q in path: ok = ok and _go_to(w, q, 3.0, true)
		check(ok and wet == 0, "歩き着く (%.0f m、水の中 %d 歩、残り %.0f m)" % [walked, wet, w.pos.normalized().angle_to(b) * p.R]); if ok and reached.has(road[i]): reached[road[i + 1]] = true
		if not ok: continue
		path.reverse(); path.append(a); walked = 0; wet = 0; for q in path: ok = ok and _go_to(w, q, 3.0, true)
		check(ok and wet == 0, "歩いて帰れる (%.0f m、水の中 %d 歩、残り %.0f m)" % [walked, wet, w.pos.normalized().angle_to(a) * p.R])
	for k: String in goals: if not k.begins_with("近道"): check(reached.has(k), "東京から続いている " + k)
	for k: String in mouths:
		title = "入口 " + k; var c: Cave = mouths[k]; _put(w, goals[k]); wet = 0; var at := INF
		if k == "グランドキャニオン": check(gorge.all(func(q): return _go_to(w, q, 2.5, true)), "谷の底を通って、洞窟の前へ歩ける")
		for i in 30 * 14: _step(w, c.along(8), true); at = c.into(w.pos); if at > 0: break   # くぐるまで。光の街の洞窟の中は、はじめから浅い水
		for i in 30 * 8: var was := wet; _step(w, c.along(8), true); wet = was; at = c.into(w.pos); if at > 4: break
		check(at > 4 and at < 1e9 and wet == 0, "入口の前から中へ入れる (%.1f m 奥、水の中 %d 歩)" % [at, wet])
		if k == "グランドキャニオン": for i in gorge.size() - 1: _go_to(w, gorge[-1 - i], 2.5, true)
		check(_go_to(w, goals[k], 3.0, true), "中から、入口の前へ歩いて出られる (残り %.0f m)" % (w.pos.normalized().angle_to(goals[k]) * p.R))
	for i in p.ruins.size():
		title = "遺構%d" % (i + 1); _put(w, goals[title]); wet = 0; for k in 30 * 14: _step(w, p.ruins[i].transform * Vector3(0, 2, 12), true)
		check(p.ruins[i].position.distance_to(w.pos) < 20 and wet == 0, "参道から石室へ入れる (残り %.0f m)" % p.ruins[i].position.distance_to(w.pos))
		check(_go_to(w, goals[title], 3.0, true), "石室から、参道の外へ歩いて出られる (残り %.0f m)" % (w.pos.normalized().angle_to(goals[title]) * p.R))

func _open(d: Vector3) -> bool: var h := p.height(d); return h > p.sea + .8 and p.water(d) < h and p.ground(d) - h < .6 and not p.in_city(d, 4) and not p.ruin_near(d * p.R, Planet.HALL + 24)
# ぬれずに、広い野まで歩き出せるか。崖の途中の棚、川の中の岩、柱のあいだを、出発点に選ばない
func _roomy(d: Vector3) -> bool:
	var t := d.cross(Vector3(.3, .8, .5)).normalized(); var s := d.cross(t); var seen := {Vector2i.ZERO: d}; var next: Array[Vector2i] = [Vector2i.ZERO]
	while next and seen.size() < 300:
		var k: Vector2i = next.pop_front()
		for o: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			if seen.has(k + o): continue
			var e := (d + (t * (k + o).x + s * (k + o).y) * CELL / p.R).normalized(); var from: Vector3 = seen[k]
			if _open(e) and absf(p.height(e) - p.height(from)) < CELL * .55 and _open((e + from).normalized()) and _dry_line(from, e): seen[k + o] = e; next.append(k + o)
	return seen.size() >= 300
# at のまわりで、乾いて空いた所。to の側から探す
func _dry(at: Vector3, to: Vector3, least: float, most: float) -> Vector3:
	var t := (to - at * at.dot(to)).normalized(); var r := least
	while r < most:
		for k in 24: var d := (at + t.rotated(at, (k + 1) / 2 * (1 if k & 1 else -1) * TAU / 24) * r / p.R).normalized(); if _open(d) and _roomy(d): return d
		r += 12
	check(false, "まわりに乾いた所がない"); return at

# 水と急な坂をよけて a から b へ。升の上の A* で探す
func _path(a: Vector3, b: Vector3) -> PackedVector3Array:
	var far := a.angle_to(b); var t := (b - a * a.dot(b)).normalized(); var s := a.cross(t); var long := int(far * p.R / CELL) + 25; var net := AStar2D.new(); var high := {}; var dirs := {}
	for i in long: for j in range(-WIDE, WIDE + 1):
		var u := (i - 12) * CELL / p.R; var d := ((a * cos(u) + t * sin(u)) * cos(j * CELL / p.R) + s * sin(j * CELL / p.R)).normalized(); if not _open(d): continue
		var id := i * 1000 + j + 500; high[id] = p.height(d); dirs[id] = d; net.add_point(id, Vector2(i, j))
	for id: int in high:
		for step: int in [1000, 1, 1001, 999]:
			if high.has(id + step) and absf(high[id + step] - high[id]) < CELL * .55 * (1.4 if step in [1001, 999] else 1.0) and _open((dirs[id] + dirs[id + step]).normalized()): net.connect_points(id, id + step)
	if dirs.is_empty(): return []
	var from := _near(net, dirs, a); var to := _near(net, dirs, b)
	while from >= 0 and to >= 0:   # 升の間の細い川は、通る所だけ細かく見て、ぬれるなら、つながりを切って探し直す
		var out := PackedVector3Array(); var ids := net.get_id_path(from, to); var wets := false
		for i in ids.size():
			out.append(dirs[ids[i]])
			if i and not _dry_line(dirs[ids[i - 1]], dirs[ids[i]]): net.disconnect_points(ids[i - 1], ids[i]); wets = true
		if not wets: if not out.is_empty(): out.append(b)
		if not wets: return out
	return []

# d から、ぬれずにまっすぐ行ける、いちばん近い升
func _near(net: AStar2D, dirs: Dictionary, d: Vector3) -> int:
	var ids := dirs.keys().filter(func(id: int) -> bool: return d.angle_to(dirs[id]) * p.R < 150 and not net.get_point_connections(id).is_empty())
	ids.sort_custom(func(x: int, y: int) -> bool: return d.distance_squared_to(dirs[x]) < d.distance_squared_to(dirs[y]))
	for id: int in ids: if _dry_line(d, dirs[id]): return id
	return -1
func _dry_line(a: Vector3, b: Vector3) -> bool:
	var n := ceili(a.angle_to(b) * p.R / 2); var side := a.cross(b).normalized() * 3 / p.R
	for i in n + 1: for k: int in [-1, 0, 1]:
		var d: Vector3 = (a.lerp(b, float(i) / maxi(n, 1)) + side * k).normalized(); if p.water(d) > p.height(d): return false
	return true

func _put(w: Walker, d: Vector3) -> void: w.place(d * (p.R + p.ground(d)), d.cross(Vector3(.3, .8, .5)).normalized()); w.vel = Vector3.ZERO
func _step(w: Walker, to: Vector3, run: bool) -> void:
	var was := w.pos; w.facing = (to - w.pos).slide(w.pos.normalized()).normalized(); w.step(p, Vector2.ZERO, Vector2(0, 1), run, 1 / 30.0); walked += was.distance_to(w.pos)
	var d := w.pos.normalized(); if p.water(d) > p.height(d) + .05 and w.pos.length() < p.R + p.water(d) + .5: wet += 1
func _go_to(w: Walker, d: Vector3, close: float, run: bool) -> bool:
	for i in 30 * 20:
		if w.pos.normalized().angle_to(d) * p.R < close: return true
		_step(w, d * p.R, run)
	return false
