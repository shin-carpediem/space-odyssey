extends "res://tests/manner.gd"
# 巨神の体 (cairn.gd): 見る人の所からだけ影に重なり、よそからはほどける。合った時だけ止まる。すき間にも技が当たる。弱ると欠け、倒れると一度そろってから上から落ちる
var f: Cairn
func run() -> void:
	var base := await field(); g.fauna.wait = 1e9; f = await put("巨神", base, 170); f.pause = true; f.timer = 1e9
	title = "作り置き"; check(FileAccess.get_file_as_string("res://life/cairn.json") == JSON.stringify(load("res://life/cairn_bake.gd").rows()), "かけらの並びが、作り置きと同じ。変えたら cairn_bake.gd を動かす")
	await aligned(); await reach(); await walk(); await weak(); await fall(base)

# 目の所から見て、かけらが影の中の決めた所から、どれだけずれているか (m)。中ほどの値
func off(eye: Vector3) -> float:
	var up := f.pos.normalized(); var away := f.pos - eye; var far := away.slide(up).length(); var a := -away.slide(up).normalized(); var side := up.cross(a); var out := []
	for b in f._bits:
		if b.loose: continue
		var d := b.now - eye; d *= far / d.dot(-a); var q := eye + d - f.pos; out.append(Vector2(q.dot(side), q.dot(up)).distance_to(b.at))
	out.sort(); return out[out.size() / 2]
func met() -> bool: return await until(func(): return f._calm >= 1, 20)

func aligned() -> void:
	title = "並び"; var t0 := f.born; check(await met() and f.born - t0 < 5, "気づいて、まもなく重なる %.1f 秒" % (f.born - t0))
	var eye := here() + here().normalized() * Walker.EYE; var on := off(eye); check(on < .5, "人の目からは、ぴたりと重なる %.2f m" % on)
	for turn: float in [-.52, .52, 1.57]: var o := off(f.pos + (eye - f.pos).rotated(f.pos.normalized(), turn)); check(o > 3, "よそからは、ほどけて見える %.1f m" % o)
	var b: Cairn.Bit = f._bits[0]; var was := b.now; await frames(10); check(was.distance_to(b.now) < .02, "合っている間は、揺れが止まる")
	var held := 0.0; while f._calm >= 1 and held < 9: await frames(1); held += 1 / 60.0
	check(held > .6 and held < 2.5, "合うのは一瞬 %.1f 秒" % held); await secs(1.0); check(off(eye) > on, "端からほどける"); check(await met(), "また合う")
	check(f.find_children("*", "Skeleton3D", true, false).is_empty() and f.find_children("*", "Light3D", true, false).is_empty(), "関節も、光る所もない")

func reach() -> void:
	title = "当たり"; var miss := 0
	for b in f._bits: miss += int(not f.within(b.now, 1.0))
	eq(miss, 0, "どのかけらに当たっても効く"); var up := f.pos.normalized()
	for h: float in [3, 20, 45, 70, 86]: check(f.within(f.pos + up * h, .5), "すき間も通り抜けない 高さ %d m" % h)
	check(not f.within(f.pos + up * 50 + f.fwd * 60, 1), "離れた所には当たらない"); check(f.find_children("*", "CollisionObject3D", true, false).is_empty(), "鳥も人も、ぶつからない")

func walk() -> void:
	title = "動き"; f.pause = false; f.way = f.fwd.cross(f.pos.normalized()); var most := 0.0; var was := []; var late := 0.0
	await secs(3)
	for i in 240:
		await frames(1); var now := f._bits.map(func(b): return b.now)
		if was: for j in now.size(): most = maxf(most, now[j].distance_to(was[j]))
		was = now; late = maxf(late, f._root[0].distance_to(f._root[Cairn.LAYERS]))
	check(late > 4 and late < 25, "上のかけらは、下に遅れてついてくる %.1f m" % late); check(most < 2, "跳ぶようには動かない 一コマに %.2f m" % most); f.pause = true

func weak() -> void:
	title = "弱った時"; f.hp = f.row[5] * .5; g.monsters._hit(f, 1); f.poise = -1e9; await secs(6)
	var low: Array = f._bits.filter(func(b): return b.loose); check(low.size() > 10 and low.size() < f._bits.size() * .3, "かけらの一部がこぼれ落ちる %d / %d" % [low.size(), f._bits.size()])
	check(low.all(func(b): return (b.now).length() < b.low + 1), "落ちたかけらは、宙に残らない"); var at: Vector3 = low[0].now; f.pos += f.fwd * 5; await frames(2); check(at.distance_to(low[0].now) < 1.5, "落ちたかけらは、体について動かない")

func fall(base: Vector3) -> void:
	title = "倒れる"; g.monsters.clear(); f = await put("巨神", base, 170); f.pause = false; f.held = 1e9; await secs(1); g.monsters._hit(f, 1e6, -1, false, true); check(f.dying >= 0, "倒れる")
	await until(func(): return f.dying > Cairn.ALIGN - .1, 20); Engine.time_scale = 1; var eye := here() + here().normalized() * Walker.EYE; check(off(eye) < .6 and f._bits.all(func(b): return not b.loose), "一度だけ、そろって立つ %.2f m" % off(eye))
	await until(func(): return f.dying > Cairn.ALIGN + Cairn.POUR * .5, 9); var top := 0.0; var left := 0.0; var n := 0
	for b in f._bits: if b.loose: top += b.high; n += 1
	for b in f._bits: if not b.loose: left += b.high
	check(n > 0 and top / n > left / (f._bits.size() - n) + .3, "上から順に落ちる"); await until(func(): return f.dying > Cairn.ALIGN + Cairn.POUR + 3.4, 9)
	var high := 0.0
	for b in f._bits: high = maxf(high, (b.now).length() - b.low)
	check(high < .1, "みな地面に積もる %.2f m" % high); var g_ := g.monsters; check(await until(func(): return g_.list.is_empty(), 12), "やがて土に沈んで消える")
