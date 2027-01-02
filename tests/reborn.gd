extends "res://tests/magic.gd"
# 壊れた木、岩、大地が、塵と光からゆっくり戻る流れ (world/rebirth.gd)
func run() -> void:
	await boot(); m = g.magic; earth = planet("地球"); g.fauna.wait = 1e9; g.monsters.wait = 1e9
	await land(earth, meadow(earth, Whorl.field(0))); await settle(earth); Engine.time_scale = 3   # 長い流れを、三コマに一コマの速さで確かめる
	await wood(); await joined(); await again(); await away(); await chipped()
	var mars := planet("火星"); title = "ほかの星の岩場"; await boarded(); await land(mars, meadow(mars, Whorl.field(0))); await settle(mars)
	var all := ruin(mars); await cast("万象再生"); await wait(3); check(all.size() > 5 and all.all(func(f): return not f.shown) and mars.reborn != null, "すぐには戻らない %d" % all.size())
	check(await until(func(): return mars.reborn == null, 18) and back(all), "ゆっくり戻る")

func wait(sec: float) -> void: var to := g.clock + sec; await until(func(): return g.clock >= to, sec * 2)   # 時の速さによらず、ゲームの中の秒で待つ

func settle(p: Planet) -> void:
	await stand(meadow(p, Whorl.field(0)) * p.R); await wait(3)
	await built(func(): return p.pending.is_empty() and p.done.is_empty() and p.things_near(here(), 200).size() > 5); await settled(p); await look(here() + here().normalized().cross(Vector3.UP).normalized() * 60)

func ruin(p: Planet) -> Array:
	var out := p.things_near(here(), 200).filter(func(f): return f.shown and not p.scars.has(f.id))
	for f in out: p.set_broken(f, true)
	return out
func back(all: Array) -> bool: return all.all(func(f): return f.shown)

func joined() -> void:
	title = "あとからつなぐ物"
	var own := earth.healers.duplicate(); var got := []; var idle := []; earth.healers = [func(_at, r, k): got.append([r, k]); return true, func(_at, _r, k): idle.append(k); return false] as Array[Callable]
	await cast("万象再生"); await wait(5); var ks := got.map(func(a): return a[1]); var rise := range(1, ks.size()).all(func(i): return ks[i] >= ks[i - 1])
	check(ks[0] == 0 and ks[-1] > .2 and ks[-1] < .5 and rise and got[0][0] > 1000, "ほかに壊れた物がなくても、範囲と進み具合がゆっくり届く %.2f" % ks[-1]); eq(idle, [0.0], "戻す物がなければ、尋ねるだけ")
	check(Rebirth.wave(.5, 0) > Rebirth.wave(.5, 1) and Rebirth.wave(1, 1) == 1 and Rebirth.wave(0, 0) == 0, "中心から外へ進む")
	earth.reborn.hurry(); check(await until(func(): return earth.reborn == null, 5) and got[-1][1] == 1 and got.filter(func(a): return a[1] == 1).size() == 1, "最後は一度だけ 1 で終わる"); earth.healers = own

func wood() -> void:
	title = "森と穴"
	var all := earth.things_near(here(), 120).filter(func(f): return not broken(f) and f.shown); var hole := here() + here().normalized().cross(Vector3.UP).normalized() * 60; await look(hole); earth.dig(hole, 40, 12); earth.wreck(hole, 60); await until(earth.still, 5)
	for f in all: earth.set_broken(f, true)
	var rung := {}; var note := func(n: String, _at: Vector3): if not rung.has(n): rung[n] = g.clock
	g.sound.spells.rang.connect(note)
	await cast("万象再生"); var r := earth.reborn; var from := g.clock; check(all.size() > 10 and all.all(func(f): return not broken(f) and not f.shown), "記録は戻り、姿はまだ無い %d" % all.size())
	check(r.get_children().any(func(n): return n is MultiMeshInstance3D and n.multimesh.visible_instance_count > 0), "塵と光が舞う"); var most := 0; var when := {}; var soil := 0.0
	while is_instance_valid(r) and g.clock - from < 20:
		await process_frame
		if not is_instance_valid(r): break
		if soil == 0 and earth.dip(hole.normalized()) > -.1: soil = g.clock - from
		most = maxi(most, r.get_children().filter(func(n): return n is MeshInstance3D).size())
		for f in all: if f.shown and not when.has(f): when[f] = g.clock - from
	var ends := when.values(); ends.sort(); check(most > 5 and most <= Rebirth.SOLO, "目の前の %d 本が、組み上がって見える" % most)
	check(when.size() == all.size() and ends[0] > Rebirth.BUILD - .2 and ends[-1] < Rebirth.END + 1 and earth.reborn == null, "時間をずらして、すべて戻る %.1f〜%.1f 秒" % [ends[0], ends[-1]])
	check(soil > 2 and soil < ends[0] + .3, "地面が先に戻る %.1f 秒" % soil); check(earth.scars.wrecks.get("1:2", []).is_empty(), "汚れも消える")
	await wait(.5); g.sound.spells.rang.disconnect(note)
	var due := {"mend_rise": .2, "mend_flock": Rebirth.GATHER, "mend_set": Rebirth.BUILD, "mend_end": Rebirth.END}
	for k in due: check(rung.has(k) and absf(rung[k] - from - due[k]) < .4, "%s が見た目と同じ時に鳴る %.1f 秒" % [k, rung.get(k, 0) - from])
	for f in all: earth.set_broken(f, true)
	await cast("万象再生"); await wait(6); r = earth.reborn; var one: Fragile = r.held.values().filter(func(it): return it.solo != null)[0].f; earth.set_broken(one, true); await frames(3)
	check(broken(one) and not one.shown and not r.held.has(one.id), "途中で壊せば、壊れたまま"); await cast("万象再生"); check(await until(func(): return earth.reborn == null, 25) and one.shown, "もう一度唱えれば戻る")

func chipped() -> void:
	title = "欠けた自然遺産"
	var b := earth.grand; var h: Breakage.Host = b.hosts[b.name_of("wonder:サガルマータ")]; var n: MeshInstance3D = earth.wonders.filter(func(q): return q.get_meta("name") == "サガルマータ")[0]; var whole := n.mesh; var up := n.position.normalized(); var side := up.cross(Vector3(.3, .8, .5)).normalized()
	await stand(n.position + side * 170); await wait(2); await look(n.position + side * 100); check(earth.wonders.all(func(q): return b.hosts.values().any(func(o): return o.id.begins_with(b.name_of("wonder:" + q.get_meta("name"))))), "自然遺産は、すべて載っている")
	var face := func(way: Vector3) -> Vector3: var d := (n.position + way * 70).normalized(); return d * earth.rocks.under(d)   # 岩の面
	var chip := func() -> bool: b.hit(face.call(side), 40); return await until(func(): return h.task < 0 and not h.bites.is_empty() and n.mesh != whole, 20)
	check(await chip.call() and b.log.has(h.id), "欠ける"); var wide: float = h.bites[0][1]; var chipped := n.mesh; await cast("万象再生"); var r := earth.reborn
	check(r != null and not b.log.has(h.id) and n.mesh != whole, "唱えた時に記録は戻り、姿はまだ欠けている")
	if r == null: return
	await wait(1); check(r.get_children().filter(func(q): return q is MultiMeshInstance3D and q.multimesh.visible_instance_count > 0 and q.custom_aabb.has_point(h.full[0][0])).size() >= 2, "欠けた所へ、塵と光が集まる")
	var held := func() -> bool:   # 画面のない試験では、ゲームの時計が実時間より速く進む。裏の計算が終わるまで、時計を待たせる
		if h.level > 0 and h.task >= 0: OS.delay_msec(30)
		return h.level > 0 and h.level < Breakage.STEPS and n.mesh != chipped
	check(await until(held, 15) and h.bites[0][1] < wide and n.mesh != whole, "途中では、欠けが浅くなっている")
	check(await until(func(): return earth.reborn == null and h.task < 0, 20) and n.mesh == whole and h.bites.is_empty() and h.chunks.is_empty(), "終わりには、元の形そのものに戻る")
	eq(b.heal(here(), 1500, 0), false, "戻す物がなければ、ないと答える")
	check(await chip.call(), "戻ったあとも、また欠ける"); await cast("万象再生"); await wait(6); b.hit(face.call(side.rotated(up, .4)), 40); check(await until(func(): return b.log.has(h.id) and h.task < 0, 20), "戻る途中でも、また欠ける")
	await until(func(): return earth.reborn == null, 20); check(n.mesh != whole and b.log.has(h.id), "途中で欠けた分は、欠けたまま")
	await cast("万象再生"); await wait(6); var home := here().normalized(); await stand((home + home.cross(Vector3.UP).normalized() * 5000 / earth.R).normalized() * earth.R)
	check(await until(func(): return earth.reborn == null, 3) and h.bites.is_empty() and not b.log.has(h.id), "遠くへ離れれば、すぐ戻り終わる")
	var calm := func() -> bool:
		if h.task >= 0: OS.delay_msec(30)
		return h.task < 0
	check(await until(calm, 20) and n.mesh == whole, "走りかけの裏の計算が済めば、元の形に戻る")

func again() -> void:
	title = "途中でもう一度"
	var all := ruin(earth); await cast("万象再生"); await wait(7)
	var some := all.slice(0, 5); for f in some: earth.set_broken(f, true)
	await frames(3); check(some.all(func(f): return broken(f) and not f.shown), "途中で壊せば、壊れた姿になる")
	await cast("万象再生"); check(await until(func(): return earth.reborn == null, 25) and back(all), "重ねて唱えても、すべて戻る")

func away() -> void:
	title = "途中で離れる"
	var home := here(); var all := ruin(earth); await cast("万象再生"); await wait(6); await stand((home.normalized() + home.normalized().cross(Vector3.UP).normalized() * 5000 / earth.R).normalized() * earth.R)
	check(await until(func(): return earth.reborn == null, 3) and all.size() > 5 and all.all(func(f): return not broken(f)), "遠くへ離れれば、すぐ戻り終わる")
	await settle(earth); all = ruin(earth); var ids := all.map(func(f): return f.id); await cast("万象再生"); await frames(1); check(ids.all(func(i): return not earth.scars.has(i)), "唱えた時に、記録は戻っている (途中でセーブしても半端に残らない)")
	await wait(6); earth = remade("地球"); await frames(3); await boarded(); await land(earth, home.normalized()); await settle(earth)
	check(earth.reborn == null and earth.things_near(here(), 200).filter(func(f): return f.id in ids and f.shown).size() > ids.size() / 2, "記録から作り直しても、木は元のまま")
