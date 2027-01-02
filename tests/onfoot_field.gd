extends "res://tests/ride.gd"
# 跳ばずに、歩きと走りだけで通れるか: 野の穴と溝、水から岸、滝つぼ、遺構の床、街。建物に囲まれて歩いて出られない所では、鳥に乗るか、地図で移れる
const DT := 1 / 30.0
func run() -> void:
	await boot(); earth = planet("地球"); spot = meadow(earth, Planet.latlon(50, 60)); await land(earth, spot); g.fauna.wait = 1e9; off(); g._eased = false; await until(func(): return g._eased, 15)
	var only := OS.get_environment("ONLY")
	for q: Callable in [pits, shores, halls, towns]: if only == "" or q.get_method() == only: await q.call()

# at から way へ、跳ばずに sec 秒。着いたら真。着いた所は、free で見る
func gets(at: Vector3, way: Vector3, run_: bool, sec: float, free: Callable) -> bool:
	var w := Walker.new(); var d := at.normalized(); w.place(earth.position + d * (earth.R + earth.wade(d, at.length())), way.slide(d).normalized()); w.grounded = true
	for f in int(sec / DT): w.step(earth, Vector2.ZERO, Vector2(0, 1), run_, DT); if free.call(w.pos - earth.position): return true
	return false
func around(at: Vector3, n := 8) -> Array: var up := at.normalized(); var x := up.cross(Vector3(.3, .8, .5)).normalized(); return range(n).map(func(i): return x.rotated(up, i * TAU / n))

func pits() -> void:
	var base := spot * earth.R; var x := spot.cross(Vector3.UP).normalized(); var up := spot
	for q: Array in [["隕石の穴", func(): earth.dig(base, 60, 20)], ["同じ所に重ねた穴", func(): for i in 4: earth.dig(base + x * i * 6, 40, 20)], ["一直線の溝", func(): Trench.carve(earth, [(base - x * 250).normalized(), (base + x * 250).normalized()] as Array[Vector3], Assault.HALF, Assault.DEPTH)], ["溝と穴の重なり", func(): Trench.carve(earth, [(base - x * 250).normalized(), (base + x * 250).normalized()] as Array[Vector3], Assault.HALF, Assault.DEPTH); earth.dig(base, 50, 20)]]:
		title = q[0]; (q[1] as Callable).call(); await until(earth.still, 10); var deep := -earth.dip(up); var stuck := []
		for s: Vector3 in [Vector3.ZERO, x * 15, x.cross(up) * 12]: for run_: bool in [false, true]:
			var out := around(base + s).filter(func(way): return gets(base + s, way, run_, 20.0 if run_ else 40.0, func(me): return not earth.in_crater(me))); if out.size() < 2: stuck.append([s, run_, out.size()])   # 溝は、長い向きへは出られない
		check(deep > 8 and stuck.is_empty(), "深さ %.0f m の底から、歩いても走っても出られる %s" % [deep, stuck]); earth.fill(base, 5000); await until(earth.still, 10)

func shores() -> void:
	title = "海から岸へ"; var dry := func(me: Vector3) -> bool: var d := me.normalized(); return earth.height(d) > earth.water(d) + .3
	var tried := 0; var stuck := []
	for k in 200000:
		var d := Vector3(sin(k * 1.7) * cos(k * .37), sin(k * .91), cos(k * 1.7) * cos(k * .37)).normalized(); var h := earth.height(d) - earth.sea; if h < .5 or h > 40 or earth.in_city(d, 60): continue
		var ways := around(d * earth.R).filter(func(w): return earth.height((d * earth.R + w * 40).normalized()) < earth.sea - 2); if ways.is_empty(): continue
		tried += 1; var sea: Vector3 = d * earth.R + ways[0] * 40
		for run_: bool in [false, true]: if not gets(sea, -ways[0], run_, 15, dry): stuck.append([d, run_])
		if tried >= 60: break
	check(tried >= 40 and stuck.is_empty(), "%d か所の海から、岸へ上がれる %s" % [tried, stuck.slice(0, 4)])
	title = "滝つぼから岸へ"; stuck = []; tried = 0
	for s: Falls.Site in earth.pools:
		var back := s.inward.inverse(); var mid: Vector3 = back * Vector3(s.form.pool.x, earth.R + s.level, s.form.pool.y)
		tried += 1; for run_: bool in [false, true]: if not around(mid).any(func(way): return gets(mid, way, run_, 60, func(me): return dry.call(me) and Falls.pool_at(earth, me.normalized()).all(func(_v): return Falls.pool_at(earth, me.normalized())[0] > 2))): stuck.append([s.node.get_meta("name"), run_])
	check(tried == earth.pools.size() and tried > 0 and stuck.is_empty(), "%d か所の滝つぼから、岸へ上がれる %s" % [tried, stuck])

# 技で欠けた石室の床から、入口の外まで
func halls() -> void:
	for n: Node3D in earth.ruins:
		title = "遺構 %d" % earth.ruins.find(n); var up := n.basis.y.normalized(); var spots := range(8).map(func(i): return n.position + n.basis.x.rotated(up, i * 2.4) * (4 + i * 3) + up * 2)
		await stand(n.position + n.basis.z * 80); g.monsters.clear()
		for t in 3: for q: Vector3 in spots: earth.grand.strike(q, 40); while not earth.grand._busy.is_empty(): OS.delay_msec(2); await process_frame
		var stuck := []
		for q: Vector3 in spots: for run_: bool in [false, true]:
			var w := Walker.new(); var d := q.normalized(); w.place(earth.position + d * (earth.R + earth.wade(d, q.length())), n.basis.z); w.grounded = true; var goals := [n.position + n.basis.z * 20, n.position + n.basis.z * 60]
			for f in 1200:
				var to: Vector3 = (goals[0] - (w.pos - earth.position)).slide(d); if to.length() < 3: goals.pop_front()
				if goals.is_empty(): break
				w.facing = to.normalized(); w.step(earth, Vector2.ZERO, Vector2(0, 1), run_, DT)
			if goals: stuck.append([n.transform.affine_inverse() * (w.pos - earth.position), run_])
		check(stuck.is_empty(), "技で荒らした床のどこからも、外へ出られる %s" % [stuck]); earth.grand.heal(n.position, 400, 0); earth.grand.heal(n.position, 400, 1); while not earth.grand._busy.is_empty(): OS.delay_msec(2); await process_frame

# 2 m の升で、外から歩いて行けない所を探す。見つかった所では、鳥に乗って飛び立て、地図でも移れる
func towns() -> void:
	const C := 2.0
	for c: City in earth.cities:
		title = "街 " + c.title; var half := int((c.span() + 20) / C); var wide := half * 2 + 1; var open := PackedByteArray(); open.resize(wide * wide); var x := c.center.cross(Vector3.UP).normalized(); var z := c.center.cross(x)
		var at := func(i: int) -> Vector3: var d := (c.center * earth.R + x * (i % wide - half) * C + z * (i / wide - half) * C).normalized(); return d * (earth.R + earth.ground(d))
		var index := func(q: Vector3) -> int: var v := q.normalized() * earth.R - c.center * earth.R; return clampi(roundi(v.dot(x) / C) + half, 0, wide - 1) + clampi(roundi(v.dot(z) / C) + half, 0, wide - 1) * wide
		for i in open.size(): var q: Vector3 = at.call(i); open[i] = int(c.push_out(q, .6) == q)
		var seen := PackedByteArray(); seen.resize(open.size()); var todo := [0]; seen[0] = 1; var k := 0
		while k < todo.size():
			var i: int = todo[k]; k += 1
			for j: int in [i - 1, i + 1, i - wide, i + wide, i - 1 - wide, i + 1 - wide, i - 1 + wide, i + 1 + wide]: if j >= 0 and j < open.size() and absi(j % wide - i % wide) < 2 and open[j] and not seen[j]: seen[j] = 1; todo.append(j)
		var lost := range(open.size()).filter(func(i): return open[i] and not seen[i]); print("%s: 立てる升 %d、囲まれた升 %d" % [title, open.count(1), lost.size()]); check(lost.size() < 40, "囲まれた所は、わずか (%d)" % lost.size())
		for i: int in [lost[0], lost[-1]] if lost else []:
			await quiet((at.call(i) as Vector3).normalized()); var me := here_(); var o := await called(3.0); check(o[0] > 0 and apart(bird_(), me) > 30, "囲まれた所から、鳥で飛び立てる (%.0f m、家までの隔たり %.1f m)" % [apart(bird_(), me), o[0]])
			await quiet((at.call(i) as Vector3).normalized()); me = here_(); g.travel.go(earth, Travel.city(earth, c)); check(await until(func(): return g.mode == g.Mode.WALK, 20) and seen[index.call(here_())], "地図で、歩いて外へ出られる所へ移れる (%.0f m)" % apart(here_(), me))
func apart(a: Vector3, b: Vector3) -> float: return a.normalized().distance_to(b.normalized()) * earth.R
