extends "res://tests/save.gd"
# 街が壊れえた頃の記録: どの星の街も元の姿に戻り、街の外の記録は残る。地球だけは、地面が替わったので街の外の記録も捨てる
func run() -> void:
	var home := OS.get_environment("SO_TEST_HOME")
	if home == "" or not OS.get_user_data_dir().begins_with(home): check(false, "本物のセーブを守るため tests/run.sh から実行すること"); return
	title = "壊れた街の記録"
	await boot(false, false); var broken := {}; var pits := {}; var burns := {}; var rest := {"rock:1:4:2:3:4:1": true}
	for p: Planet in [planet("地球"), planet("火星")]:
		var c: City = p.cities[0]; var a := c.center; var side := c.east; var key := p._crater_key()
		var at := func(d: float) -> Array: var v := (a + side * d / p.R).normalized(); return [v.x, v.y, v.z]
		raise(p, c)
		for f in c.things.slice(0, 400) + c.things.slice(-60) if p.body.map else []: broken[f.id] = true   # 中心の建物、ふつうの建物、街灯と街路樹
		for k in 0 if p.body.map else 460: broken["%sb:%s:0:%d" % [City.MARK, key, k]] = true   # ほかの星の街は、広くなる前の番号。壊れえたのは、その頃だけ
		pits[key] = [at.call(20) + [60, 15], at.call(c.span() + 60) + [120, 40], at.call(c.span() + 900) + [20, 8]]; burns[key] = [at.call(20) + [60], at.call(c.span() + 60) + [120], at.call(c.span() + 900) + [20]]
	var all := broken.duplicate(); all.merge(rest)
	write(JSON.stringify({"version": 2, "sys": 1, "visited": {"1": true, "9": true}, "broken": all, "wards": {"1:3:0": true}, "craters": pits, "wrecks": burns}))
	for turn in ["読んだとき", "書いて読み直しても"]:
		await boot(true, false)
		eq(g.progress.scars.broken, rest, turn + ": 街の壊れた記録は消え、外のものは残る"); check(g.progress.scars.craters.keys() == [planet("火星")._crater_key()], turn + ": ほかの記録は失われない")
		for p: Planet in [planet("地球"), planet("火星")]:
			var c: City = p.cities[0]; var on := func(d: float) -> Vector3: return (c.center + c.east * d / p.R).normalized()
			raise(p, c)
			check(c.buildings.all(func(b): return not b.broken) and c._rubble.is_empty() and c.things.all(func(f): return not p.scars.has(f.id)), turn + ": 建物も街路樹も街灯も元の姿 " + p.body.name)
			check(range(0, int(c.span()), 8).all(func(d): return p.dip(on.call(d)) == 0 and not p.razed(on.call(d))), turn + ": 街の中に、穴も跡もない " + p.body.name)
			if p.body.map: check(p.craters.is_empty() and not p.scars.wrecks.has(p._crater_key()), turn + ": 前の地面の穴と跡は、街の外にも残らない " + p.body.name); continue
			check(p.craters.size() == 2 and p.scars.wrecks[p._crater_key()].size() == 2 and p.dip(on.call(c.span() + 90)) < -5 and p.dip(on.call(c.span() + 900)) < -5 and p.razed(on.call(c.span() + 90)), turn + ": 街の外の穴と跡は残る " + p.body.name)
		g.progress.save()

# 街は近づくまで建たない。遠い星の街も、その場で終わりまで建てる
func raise(p: Planet, c: City) -> void:
	p._build_city(p._style(), 0)
	if c is Town: c.raise(Vector2.ZERO, true)
	check(c.things.size() > 100, "%s の街が建った %d" % [p.body.name, c.things.size()])
