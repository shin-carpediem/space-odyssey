extends "res://tests/magic.gd"
# 壊れた街が、塵と光からゆっくり戻る流れ (world/rebirth.gd)
var c: City

func run() -> void:
	await boot(); m = g.magic; earth = planet("地球"); c = earth.cities[0]
	await settle(earth, c); Engine.time_scale = 3   # 長い流れを、三コマに一コマの速さで確かめる
	await joined(); await slow(); await inside(); await again(); await away()
	var mars := planet("火星"); c = mars.cities[0]; await settle(mars, c); title = "ほかの星の街"; await stand(c.at(0, Themes.CELL * 1.5).origin)
	var all := ruin(mars); await cast("万象再生"); await wait(3); check(all.size() > 20 and all.all(func(f): return f.building.broken) and mars.reborn != null, "すぐには戻らない")
	check(await until(func(): return mars.reborn == null, 18) and all.all(func(f): return not f.building.broken and f.shown), "ゆっくり戻る"); plain(all)

func wait(sec: float) -> void: var to := g.clock + sec; await until(func(): return g.clock >= to, sec * 2)   # 時の速さによらず、ゲームの中の秒で待つ

func settle(p: Planet, town: City) -> void:
	if g.mode != Game.Mode.FLY: await boarded()
	await land(p, town.at(100, 17).origin.normalized()); await stand(town.at(100, 17).origin); g.fauna.wait = 1e9; g.monsters.wait = 1e9
	await until(func(): return not town.people.is_empty(), 5); await look(town.at(60, 17, 3).origin); await wait(1)

func ruin(p: Planet, r := 300.0) -> Array:
	var out := c.things.filter(func(f): return f.building != null and f.pos().distance_to(c.at(60, 17).origin) < r)
	for f in out: p.set_broken(f, true)
	return out

# 描く側に、戻る途中の材質や値が残っていない
func plain(all: Array) -> void:
	check(all.all(func(f): return range(f.mesh().get_surface_count()).all(func(i): var q: Material = f.mesh().surface_get_material(i); return not (q is ShaderMaterial and "define REBIRTH" in q.shader.code))), "元の描き方に戻っている")

func slow() -> void:
	title = "ゆっくり戻る街"
	earth.dig(c.at(60, 17).origin, 60, 20); earth.wreck(c.at(60, 17).origin, 80); await until(earth.still, 5)
	var all := ruin(earth); check(all.size() > 50, "街が壊れている %d" % all.size())
	var lamp: Fragile = c.things.filter(func(f): return f.kind == Fragile.LAMP and f.pos().distance_to(here()) < 150)[0]; earth.set_broken(lamp, true)
	await wait(.5); await cast("万象再生"); var from := g.clock; var r := earth.reborn; var foot := c.at(60, 17).origin.normalized()
	check(all.all(func(f): return not broken(f)), "記録の上では、もう戻っている (途中でセーブしても半端に残らない)")
	check(all.all(func(f): return f.building.broken) and earth.dip(foot) < -15, "すぐには何も戻らない")
	var begun := {}
	for f in all: begun[f] = r.held[f.id].start
	var when := {}; var soil := 0.0; var lit := 0.0
	while is_instance_valid(r) and g.clock - from < 20:
		await process_frame; var t := g.clock - from
		if soil == 0 and absf(earth.dip(foot)) < .5: soil = t
		if lit == 0 and not r.held.has(lamp.id): lit = t
		for f in all: if not f.building.broken and not when.has(f): when[f] = t
	var ends: Array = when.values(); ends.sort(); eq(when.size(), all.size(), "すべて戻る")
	check(ends[0] > 6 and ends[-1] > ends[0] + 3 and ends[-1] < 13.5 and lit > ends[0], "建物は時間をずらして戻る %.1f〜%.1f 秒、街灯 %.1f 秒" % [ends[0], ends[-1], lit])
	check(soil > 2 and soil < ends[0], "地面が先に戻る %.1f 秒" % soil); check(g.clock - from < Rebirth.END + 3, "15 秒ほどで終わる %.1f" % (g.clock - from))
	var close := all.filter(func(f): return f.pos().distance_to(here()) < 70); var off := all.filter(func(f): return f.pos().distance_to(here()) > 180); var mean := func(a: Array) -> float: return a.reduce(func(s, f): return s + begun[f], 0.0) / a.size()
	check(mean.call(close) < mean.call(off) - 1, "近くから外へ、波のように戻る"); plain(all); check(c._rubble.is_empty() and earth.scars.wrecks.get("1:2", []).is_empty(), "瓦礫も汚れも消える")

func joined() -> void:
	title = "あとからつなぐ物"
	var got := []; var idle := []; earth.healers = [func(_at, r, k): got.append([r, k]); return true, func(_at, _r, k): idle.append(k); return false] as Array[Callable]
	await cast("万象再生"); await wait(5); var ks := got.map(func(a): return a[1]); var rise := range(1, ks.size()).all(func(i): return ks[i] >= ks[i - 1])
	check(ks[0] == 0 and ks[-1] > .2 and ks[-1] < .5 and rise and got[0][0] > 1000, "ほかに壊れた物がなくても、範囲と進み具合がゆっくり届く %.2f" % ks[-1]); eq(idle, [0.0], "戻す物がなければ、尋ねるだけ")
	check(Rebirth.wave(.5, 0) > Rebirth.wave(.5, 1) and Rebirth.wave(1, 1) == 1 and Rebirth.wave(0, 0) == 0, "中心から外へ進む")
	earth.reborn.hurry(); check(await until(func(): return earth.reborn == null, 5) and got[-1][1] == 1 and got.filter(func(a): return a[1] == 1).size() == 1, "最後は一度だけ 1 で終わる"); earth.healers.clear()

func inside() -> void:
	title = "建物の中に立っていても"
	var all := ruin(earth, 90); var f: Fragile = all.filter(func(q): return q.size > 6)[0]; await stand(f.pos()); await cast("万象再生"); var at := here(); var worst := 0.0; var from := g.clock
	while g.clock - from < 17: await process_frame; worst = maxf(worst, here().distance_to(at))
	check(worst < 1.5 and f.building.broken, "挟まれも、飛ばされも、沈みもしない %.2f m" % worst); check(f.shown and all.all(func(q): return q == f or not q.building.broken), "ほかの建物は戻り終わる")
	await stand(c.at(f.building.x + f.size + 6, f.building.z).origin); check(await until(func(): return not f.building.broken and earth.reborn == null, 2), "出れば、その建物にも当たりが付く"); plain(all)

func again() -> void:
	title = "途中でもう一度"
	await stand(c.at(100, 17).origin); var all := ruin(earth); await cast("万象再生"); await wait(7)
	for f in all.slice(0, 5): earth.set_broken(f, true)
	await frames(3); check(all.slice(0, 5).all(func(f): return broken(f) and not f.shown and c._rubble.has(f.id) and not earth.reborn.held.has(f.id)), "途中で壊せば、壊れた姿になる")
	await wait(1); await cast("万象再生"); check(await until(func(): return earth.reborn == null, 25), "重ねて唱えても終わる")
	check(all.all(func(f): return not broken(f) and f.shown and not f.building.broken) and c._rubble.is_empty(), "すべて戻っている"); plain(all)

func away() -> void:
	title = "途中で離れる"
	var all := ruin(earth); await cast("万象再生"); await wait(6); await stand((c.center + c.east * 5000 / earth.R).normalized() * earth.R); await wait(1.5)
	check(all.all(func(f): return not f.building.broken and f.shown), "遠くへ離れれば、すぐ戻り終わる"); await until(func(): return earth.reborn == null, 5); plain(all)
	await stand(c.at(100, 17).origin); all = ruin(earth); await cast("万象再生"); await wait(6); g.load_system(1); await frames(3); earth = planet("地球"); c = earth.cities[0]; await settle(earth, c)
	check(earth.reborn == null and c.buildings.all(func(b): return not b.broken) and c._rubble.is_empty(), "星を離れて戻ると、街は元のまま")
