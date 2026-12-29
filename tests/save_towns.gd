extends "res://tests/save.gd"
# 街が壊れえた頃の記録: どの星の街も元の姿に戻り、街の外の記録は残る
func run() -> void:
	var home := OS.get_environment("SO_TEST_HOME")
	if home == "" or not OS.get_user_data_dir().begins_with(home): check(false, "本物のセーブを守るため tests/run.sh から実行すること"); return
	title = "壊れた街の記録"
	await boot(false, false); var broken := {}; var pits := {}; var burns := {}; var rest := {"rock:1:2:3:4:1": true, "tree:1:2:0:5:5:3": true}
	for p: Planet in g.planets.filter(func(q): return not q.cities.is_empty()):
		var c: City = p.cities[0]; var a := c.center; var side := c.east; var key := p._crater_key()
		var at := func(d: float) -> Array: var v := (a + side * d / p.R).normalized(); return [v.x, v.y, v.z]
		await until(func(): return not c.things.is_empty(), 20)
		for f in c.things.slice(0, 400): broken[f.id] = true   # 中心の建物、ふつうの建物
		for f in c.things.slice(-60): broken[f.id] = true      # 街灯と街路樹
		pits[key] = [at.call(20) + [60, 15], at.call(c.span() + 60) + [120, 40], at.call(c.span() + 900) + [20, 8]]; burns[key] = [at.call(20) + [60], at.call(c.span() + 60) + [120], at.call(c.span() + 900) + [20]]
	var all := broken.duplicate(); all.merge(rest)
	write(JSON.stringify({"version": 1, "sys": 1, "visited": {"1": true, "9": true}, "broken": all, "wards": {"1:3:0": true}, "craters": pits, "wrecks": burns}))
	for turn in ["読んだとき", "書いて読み直しても"]:
		await boot(true, false)
		eq(g.progress.scars.broken, rest, turn + ": 街の壊れた記録は消え、外のものは残る"); check(g.progress.scars.wards.size() == 1 and g.progress.visited.has("9"), turn + ": ほかの記録は失われない")
		for p: Planet in g.planets.filter(func(q): return not q.cities.is_empty()):
			var c: City = p.cities[0]; var on := func(d: float) -> Vector3: return (c.center + c.east * d / p.R).normalized()
			await until(func(): return not c.things.is_empty(), 20)
			check(c.buildings.all(func(b): return not b.broken) and c._rubble.is_empty() and c.things.all(func(f): return not p.scars.has(f.id)), turn + ": 建物も街路樹も街灯も元の姿 " + p.body.name)
			check(range(0, int(c.span()), 8).all(func(d): return p.dip(on.call(d)) == 0 and not p.razed(on.call(d))), turn + ": 街の中に、穴も跡もない " + p.body.name)
			check(p.craters.size() == 2 and p.scars.wrecks[p._crater_key()].size() == 2 and p.dip(on.call(c.span() + 90)) < -5 and p.dip(on.call(c.span() + 900)) < -5 and p.razed(on.call(c.span() + 90)), turn + ": 街の外の穴と跡は残る " + p.body.name)
		g.progress.save()
	await lost()

# 前の版で、いまは無い街に居て保存した記録。立っていた所は残らないので、東京の街なかから普通に歩き始められ、無い街の壊れた物は消え、そこに開けた穴は残る
func lost() -> void:
	title = "なくなった街の記録"; await boot(false, false); var p := planet("火星"); var gone := p.lots.slice(p.cities.size()).map(func(c): return c.center); check(gone.size() >= 2, "火星には、なくなった街の跡地がある %d" % gone.size())
	var pits := gone.map(func(c): return [c.x, c.y, c.z, 60, 15]); var broken := {"rock:1:2:3:4:1": true}
	for i in range(p.cities.size(), p.lots.size()): for k in 40: broken["%s1:%d:%d:%d" % [City.MARK, p.body.index, i, k]] = true
	write(JSON.stringify({"version": 1, "sys": 1, "visited": {"1": true, "9": true}, "broken": broken, "wards": {"1:%d:0" % p.body.index: true}, "craters": {p._crater_key(): pits}, "wrecks": {}}))
	await boot(true, false); p = planet("火星")
	eq(g.progress.scars.broken, {"rock:1:2:3:4:1": true}, "なくなった街の壊れた物の記録は消え、外のものは残る"); check(g.progress.has_visited(9) and g.progress.scars.wards.size() == 1 and p.craters.size() == pits.size() and p.dip(gone[0]) < -5, "訪れた所、扉、跡地の穴の記録は残る")
	var from := g.walker.pos - g.near.position; await hold([KEY_W], 2.0); var at := g.walker.pos - g.near.position
	check(g.mode == g.Mode.WALK and g.near.body.name == "地球" and from.distance_to(at) > 3 and absf(at.length() - g.near.R - g.near.wade(at.normalized())) < 1, "地面を普通に歩き始められる (%.1f m)" % from.distance_to(at))
