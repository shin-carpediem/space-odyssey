extends "res://tests/play.gd"
# 守りの円: 街の外で使った技は、円が閉じてから放たれ、街には何も及ばない。街の中では、どの技も出ない。円は力がおさまれば消える
var earth: Planet
var m: Magic
var c: City                  # 調べる街
var beats := []              # 円の時刻の記録: [何が, 街]

func run() -> void:
	await boot(false, false)
	m = g.magic; earth = planet("地球"); c = earth.cities[0]; g.fauna.wait = 1e9; g.hud.help = false
	m.haven.beat.connect(func(what, city, _at, _power): beats.append([what, city]))
	await until(func(): return earth.cities.all(func(q): return not q.people.is_empty()), 20)
	await parts()

# 負荷が高いときの時間切れを防ぐため、六つに分ける。haven.gd と haven_rim.gd は縁ぎりぎりから、haven_near.gd と haven_walk.gd は少し離れた所から、haven_city.gd は街の中から、haven_else.gd はほかの場合
func parts() -> void: await borders(); await outside(2.0, attacks().slice(0, 4))

func attacks() -> Array: return m.spells.filter(func(s): return s.reach.is_valid())
func pick(n: String) -> void: m.current = m.spells.filter(func(s): return s.name == n)[0]
func stages() -> int: return g.get_tree().get_nodes_in_group("spell").size()
func here() -> Vector3: return g.walker.pos - g.near.position

# 街 q の中心から、横へ d m の向き
func off(q: City, d: float, turn := 0.0) -> Vector3: var th := 2 * asin(d / 2 / q.R); return q.center * cos(th) + q.east.rotated(q.center, turn) * sin(th)

# 街の様子。守られていれば、技の前後で変わらない
func look_of(p: Planet, q: City) -> Dictionary:
	var ground := []
	for i in 60: ground.append(snappedf(p.height(off(q, q.span() * sqrt((i + .5) / 60.0) * .9999, i * 2.4)), .001))
	return {"壊れたもの": q.things.filter(func(f): return p.scars.has(f.id)).size(), "崩れた建物": q.buildings.filter(func(b): return b.broken).size(), "瓦礫": q._rubble.size(), "地面": ground, "住人": q.people.size(), "乗り物": q.rides.size() + q.vehicles.size(),
		"見える物": q.things.filter(func(f): return f.shown).size(), "汚れ": p.scars.wrecks.get(p._crater_key(), []).any(func(w): return q.distance(Vector3(w[0], w[1], w[2])) < q.span() + w[3] * 1.1 and not q in p._named(w[4] if w.size() > 4 else []))}

func same(p: Planet, q: City, was: Dictionary, what: String) -> void:
	var now := look_of(p, q)
	for k in was: check(now[k] == was[k], "%s: %sが変わらない" % [what, k])

# 広い街は、近づいてから少しずつ立ち上がる。数を比べる前に、終わるのを待つ
func raised(q: City) -> bool: return not q.people.is_empty() and (not q is Town or not q.plots.is_empty() and q.plots.values().all(func(x): return x.up))

func calm_folk(q: City) -> bool: return (q.people + q.rides + q.vehicles).all(func(o): return o.run == 0)

# 前の技の跡を片づける
func clean(p: Planet) -> void:
	for s in g.get_tree().get_nodes_in_group("spell"): s.free()
	for f in g.get_tree().get_nodes_in_group("fire"): f.free()
	p.falling.clear(); p.fill(p.cities[0].origin(), p.R * 3); p.mend(p.cities[0].origin(), p.R * 3)
	for q in p.cities: for f in q.things: if p.scars.has(f.id): p.set_broken(f, false)
	p.scars.broken.clear(); await until(p.still, 5)

func borders() -> void:
	title = "境"
	for q in earth.cities.slice(0, 6):
		var up := off(q, q.span() - 1); var out := off(q, q.span() + 1)
		check(q.holds(up * (q.R + q.h + 1.7)) and not q.holds(out * (q.R + q.h + 1.7)), "敷地の縁で、内と外が分かれる " + q.title)
		check(not q.holds(q.center * (q.R + q.h + q.roof() + 5)), "円の頂より高い空は外")
		check(q.buildings.all(func(b): return q.film(q.at(b.x, b.z).origin.normalized()) > b.top), "建物が円におさまる " + q.title)
	check(m.haven.around(earth, off(c, c.span() + 1) * (c.R + c.h + 2), c.origin(), c.origin(), 1).has(c), "縁のすぐ外からなら囲む")
	check(m.haven.around(earth, off(c, c.span() - 1) * (c.R + c.h + 2), c.origin(), c.origin(), 1).has(c), "待つあいだに中へ入った街も囲む")

# 縁から near m 離れて、手前の丘に狙いを遮られない方角
func clear(near: float) -> float:
	for i in 24:
		var d := off(c, c.span() + near, i * TAU / 24); var eye := d * (c.R + earth.ground(d) + 1.7); var hit := earth.raycast(eye, (c.at(0, 0, 60).origin - eye).normalized(), 900)
		if hit == Vector3.INF or c.covers(hit.normalized()): return i * TAU / 24
	check(false, "見通せる方角がある"); return 0.0

func outside(near: float, some: Array) -> void:
	for s in some:
		title = "外から %s (縁から %.0f m)" % [s.name, near]
		await stand(off(c, c.span() + near, clear(near)) * c.R); await look(c.at(0, 0, 60).origin); await frames(20)
		var was := look_of(earth, c); m.current = s; beats.clear(); var n0 := m.casts; var held: bool = m.haven._ring(c) != null
		await tap(KEY_Q); var t := 0; var early := false; var quiet := true
		while m.casts == n0 and t < 120: early = early or stages() > 0 or not earth.falling.is_empty() or earth.scars.broken.size() > 0; t += 1; await frames(1)
		check(m.casts == n0 + 1 and not early, "円が閉じるまで、技は届かない")
		if held: check(t <= 1 and not beats.has(["run", c]), "張ったままの円は、閉じ直さない")
		else: check(t >= 36 and t <= 54 and beats.has(["close", c]), "0.6〜0.9 秒で閉じて、放たれる (%.2f 秒)" % (t / 60.0))
		for i in 1500:
			await frames(1); if i % 10 == 0: quiet = quiet and calm_folk(c)
			if i > 60 and stages() == 0 and earth.falling.all(func(z): return z[1] < 100) and earth.still(): break
		await secs(1.5)
		same(earth, c, was, "済んだあと"); check(quiet and calm_folk(c), "住人も乗り物も逃げない"); check(m.haven._ring(c) != null, "おさまるまで円が残る"); check(beats.has(["take", c]), "円が力を受ける")
		if s.name == "巨星隕墜":
			var pit: Planet.Crater = earth.craters[-1]; var side := pit.dir.cross(Vector3.UP).normalized(); var low := 0.0
			for i in 16: low = minf(low, earth.dip((pit.dir + side.rotated(pit.dir, i * TAU / 16) * pit.r * .5 / earth.R).normalized()))
			check(low < -10, "円の外は深くえぐれる %.0f" % low)
			eq(earth.dip(off(c, c.span() - .5)), 0.0, "穴は円の縁で止まる")
		await clean(earth); await frames(2)

func settling() -> void:
	title = "消える"
	beats.clear(); check(await until(func(): return m.haven._rings.is_empty(), 12), "最後の技がおさまれば、円は消える"); check(beats.has(["fade", c]) and beats.has(["gone", c]), "静かに薄れてから消える"); check(not earth.get_children().any(func(n): return n is Dome and not n.is_queued_for_deletion()), "姿も残らない")
	await stand(off(c, c.span() + 60) * c.R); await look(c.origin()); pick("天断大刃"); beats.clear(); var n0 := m.casts
	for i in 6: await tap(KEY_Q); await frames(8)
	await secs(2); eq(m.casts, n0 + 6, "待つあいだに続けて唱えた技も、みな放たれる"); eq(beats.count(["run", c]), 1, "続けて使っても、円は一度だけ閉じる")
	check(await until(func(): return m.haven._rings.is_empty(), 25), "続けて使っても、残り続けない"); await clean(earth)

func walking() -> void:
	title = "通り抜ける"
	await stand(off(c, c.span() + 12) * c.R); await look(c.origin()); pick("天断大刃"); await tap(KEY_Q); await secs(1); check(m.haven._ring(c) != null, "円が張られている")
	await hold([KEY_W, KEY_SHIFT], 3); check(c.covers(here().normalized()), "歩いて円の中へ入れる %.0f" % c.distance(here().normalized()))
	var at := here(); await secs(.5); check(here().distance_to(at) < 3, "中で挟まれたり、押し出されたりしない"); await clean(earth)

func wildlife() -> void:
	title = "動物"
	await stand(off(c, c.span() + 40) * c.R); await look(c.origin())
	var kind: Species = Species.of(earth.body.habitat()).filter(func(q): return q.move == "walk")[0]; var pets := []
	for d in [c.span() - 30, c.span() + 25]: var pet := Creature.new(kind, off(c, d, .1) * earth.R, c.center.slide(off(c, d)).normalized(), 1.0); pet.follow = 60; earth.add_child(pet); g.fauna.planet = earth; g.fauna.list.append(pet); pets.append(pet)
	await frames(2); pick("万剣降臨"); await tap(KEY_Q); var inner := 0.0; var outer := 0.0
	for i in 400: await frames(1); inner = maxf(inner, pets[0].scared); outer = maxf(outer, pets[1].scared)
	eq(inner, 0.0, "街の中の動物は逃げない"); check(outer > 0, "街の外の動物は逃げる"); g.fauna.clear(); await clean(earth)

func off_flat(d: Vector3) -> Vector3: return d.cross(Vector3.UP).normalized()
func far() -> void:
	title = "街から遠く"
	await until(func(): return m.haven._rings.is_empty(), 12)
	var lone := func(d: Vector3) -> float: return earth.cities.map(func(q): return q.distance(d) - q.span()).min()
	var spots := range(400).map(func(i): return Planet.latlon(-60 + i % 13 * 10, i * 11)).filter(func(d): return earth.height(d) > earth.sea + 8); spots.sort_custom(func(a, b): return lone.call(a) > lone.call(b))
	var spot: Vector3 = spots[0]; await stand(spot * earth.R); await look(here() + off_flat(spot) * 100)
	check(lone.call(spot) > 1300, "近くに街がない %.0f" % lone.call(spot)); check(attacks().all(func(s): return s.name == "巨星隕墜" or m._guarded(s).is_empty()), "囲む街がない")
	for s in attacks():
		if s.name == "巨星隕墜": continue
		m.current = s; var n0 := m.casts; m.cast(); eq(m.casts, n0 + 1, s.name + " は待たずに放たれる"); check(m.haven._rings.is_empty(), "円は張られない")
	await secs(1); await clean(earth)

func above() -> void:
	title = "街の上空"
	var up := c.center * (c.R + c.h + c.roof() + 120); g.walker.pos = earth.position + up; g.walker.grounded = false; await look(c.at(30, 0).origin); var was := look_of(earth, c); pick("暗黒太陽崩壊"); m.cast()
	for i in 70: g.walker.pos = earth.position + up; g.walker.vel = Vector3.ZERO; g.walker.rise = 0; await frames(1)
	check(m.haven._ring(c) != null, "頂より高い空からも囲む"); await until(func(): return stages() == 0, 15); await secs(1); same(earth, c, was, "上から"); await clean(earth)

func within() -> void:
	await until(func(): return m.haven._rings.is_empty(), 12)
	title = "街の中で"; g.near = earth
	await stand(c.at(100, 17).origin); await look(c.at(40, 17, 4).origin); await secs(.6)
	check(m.hush == 1, "技の印が鎮まる"); g.hud.msgs.clear(); var n0 := m.casts; var was := look_of(earth, c)
	await tap(KEY_Q); check(m.casts == n0 and is_instance_valid(m._wisp), "手もとに集まりかけた光が出る"); eq(g.hud.msgs, [], "文字は出さない")
	await secs(1.6); check(not is_instance_valid(m._wisp) and stages() == 0, "光はほどけて消える"); same(earth, c, was, "使おうとしても")
	title = "唱えてから街へ入る"
	await stand(off(c, c.span() + 4) * c.R); await look(c.origin()); await secs(.6); check(m.hush == 0, "外へ出れば、印は戻る")
	was = look_of(earth, c); pick("天断大刃"); await tap(KEY_Q); await stand(off(c, c.span() - 12) * c.R); check(m.hushed() and m.casts == n0, "放たれる前に、街の中へ入った")
	check(await until(func(): return m.casts == n0 + 1, 3), "始まった技は、最後まで続く"); check(m.haven._ring(c) != null, "街は囲まれている")
	await until(func(): return stages() == 0 and earth.still(), 14); await secs(1); same(earth, c, was, "済んだあと"); await clean(earth)

# どの星系の、どの星の、どの街でも、縁のすぐ中では九つの技がどれも出ず、すぐ外では出せて、その街が囲まれる
func everywhere() -> void:
	var n := 0
	for sys in g.progress.systems:
		g.load_system(sys.id); await frames(3)
		for p: Planet in g.planets.filter(func(q): return not q.cities.is_empty()):
			title = "どの街でも %s" % p.body.name; g.near = p; g.alt = 2; n += p.cities.size(); var bad := []; var deaf := []
			for q: City in p.cities:
				for d in [0.0, q.span() * .5, q.span() - 2]:
					var up := off(q, d, 1.0); g.cam.position = p.position + up * (q.R + q.h + q.sill(up) + 1.7)
					for s in m.spells: m.current = s; var n0 := m.casts; m.cast(); if m.casts != n0 or not m.haven._queue.is_empty() or stages() > 0: bad.append([q.title, s.name])
				var out := off(q, q.span() + 2, 1.0); g.cam.position = p.position + out * (q.R + q.h + q.sill(out) + 1.7)
				if m.hushed() or not q in m._guarded(m.spells[0]): deaf.append(q.title)
			eq(bad, [], "%d の街の中で、九つの技がどれも出ない" % p.cities.size()); eq(deaf, [], "縁のすぐ外なら使えて、街は囲まれる"); check(m.haven._rings.is_empty() and p.scars.broken.is_empty(), "円も張られず、何も壊れない")
	eq(n, 24 + Themes.TOWNS.values().reduce(func(a, b): return a + b), "調べた街の数")

# 巨体が街を踏み歩いても、街のものは倒れない
func giants() -> void:
	title = "巨体"; await stand(c.at(100, 17).origin); g.monsters.wait = 1e9; var was := look_of(earth, c)
	var tree: Fragile = c.things.filter(func(f): return f.kind == Fragile.TREE)[0]; var near := Force.new(earth, earth.cities).targets(tree.pos(), 30)
	check(near.all(func(f): return not f in c.things) and not earth.things_near(tree.pos(), 30).is_empty(), "街路樹も街灯も、踏み倒す相手に入らない"); same(earth, c, was, "そのまま")

func healing() -> void:
	title = "回復"
	var f: Fragile = c.things.filter(func(q): return q.kind == Fragile.BUILDING and c.distance(q.pos().normalized()) > c.span() * .6)[0]
	earth.set_broken(f, true); var side := (f.pos().normalized() - c.center).normalized()
	await stand((c.center + side * (c.span() + 20) / c.R).normalized() * c.R); await look(f.pos()); await until(func(): return m.haven._rings.is_empty(), 12)
	pick("万象再生"); m.cast(); check(not earth.scars.has(f.id), "壊れた街は、外からでも回復する技で戻る"); check(m.haven._rings.is_empty(), "回復する技は、円に遮られない"); await secs(9)

func marks() -> void:
	title = "記録"
	var at := off(c, c.span() + 150) * earth.R; earth.dig(at, 400, 90, [c] as Array[City]); earth.wreck(at, 400, [c] as Array[City]); await until(earth.still, 5)
	var deep := earth.dip(off(c, c.span() + 160)); check(deep < -20 and earth.dip(off(c, c.span() - 5)) == 0, "穴は縁で止まる %.0f" % deep)
	var back: Dictionary = JSON.parse_string(JSON.stringify({"c": earth.scars.craters, "w": earth.scars.wrecks})); earth.scars.craters = back.c; earth.scars.wrecks = back.w
	earth._reshape(); earth._tell_wrecks(); await until(earth.still, 5); near_eq(earth.dip(off(c, c.span() + 160)), deep, .01, "書いて読んでも、外の穴は同じ"); eq(earth.dip(off(c, c.span() - 5)), 0.0, "街は守られたまま")
	check(not earth.razed(off(c, c.span() - 5)) and earth.razed(off(c, c.span() + 60)), "汚れも縁で止まる")
	await clean(earth)

func elsewhere() -> void:
	title = "ほかの星"
	var p := planet("火星"); var q: City = p.cities[0]; await clean(earth); g.mode = g.Mode.FLY; await ship_at(p, off(q, q.span() + 60), 30); check(await until(func(): return raised(q), 40), "街が立ち終わる")
	g.ship.show_outside(); g.mode = g.Mode.WALK; await stand(off(q, q.span() + 60) * p.R); await look(q.origin()); await frames(5)
	var was := look_of(p, q); pick("暗黒太陽崩壊"); m.cast(); await secs(1.2); check(m.haven._ring(q) != null, "囲む"); await until(func(): return stages() == 0, 12); await secs(1); same(p, q, was, "火星の街")
	g.load_system(3); await frames(5); check(m.haven._rings.is_empty(), "星系を移れば、円も片づく")
