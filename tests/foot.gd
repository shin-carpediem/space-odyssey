extends "res://tests/play.gd"
# 徒歩・採取・会話・生き物・屋内・改造

var earth: Planet
var spot: Vector3

func run() -> void:
	await boot()
	earth = planet("地球")
	spot = meadow(earth, Planet.latlon(50, 60))
	await land(earth, spot)
	await walking()
	await creatures()
	await town()
	await relic()
	await boarded()
	await calling()
	title = "はじまり"; Ahead._made.clear()
	await boot(false, false); check(not g.ahead._todo.is_empty() and not g.ahead._todo.values().any(func(q): return q[1]), "空の物だけは、初めの一コマで支度する")
	var home := planet("地球"); var tokyo := home.cities[0]; var here: Vector3 = g.walker.pos - home.position; var dir := here.normalized()
	check(g.mode == g.Mode.WALK and tokyo.title == "東京" and not tokyo.holds(here) and tokyo.distance(dir) - tokyo.span() < 120, "東京のすぐ外に立って始まる 縁から %.0f m" % (tokyo.distance(dir) - tokyo.span()))
	check(g.walker.facing.dot((tokyo.center - dir).slide(dir).normalized()) > .99 and home.overlooks(dir, tokyo) and home.normal_at(dir).dot(dir) > .95, "平らな地面から、街を向いている")
	await until(func(): return home.pending.is_empty() and home.done.is_empty(), 20); await frames(5)
	var off: Vector3 = Planet.latlon(50, 60) * (home.R + 30); var fine := func(): return home.chunks.keys().any(func(k): return k.y > 0 and home.chunks[k].mi.visible and home.chunks[k].mi.scale.x > .5)
	home.prepare_ground(off); home._patience = 1; await frames(3); check(not home._crew.is_empty() and not fine.call(), "先に頼んだ地面は、そろうまで見せない")
	await until(func(): return home._crew.is_empty(), 60); home.update_lod(off, g.clock); check(home.pending.is_empty() and fine.call() and home.chunks.keys().any(func(k): return k.y == home.max_depth and home.chunks[k].mi.visible), "そろったら、いちばん細かい所まで、いちどに見せる")
	var eye: Vector3 = g.cam.position - home.position; var ahead := home.things_near(eye, 60).filter(func(f): var to: Vector3 = f.pos() - eye; return f.kind == Fragile.TREE and not f in tokyo.things and to.normalized().dot(g.walker.facing) > .95 and f.at.basis.y.length() * f.top > to.length() * .15)
	check(ahead.is_empty(), "正面の塔を隠すほど、大きく見える木はない %s" % [ahead.map(func(f): return "%.0f m 大きさ %.2f" % [f.pos().distance_to(eye), f.at.basis.y.length()])])
	check(g.bird.way == Bird.Way.AWAY and g.prompt() == "", "鳥は、呼ぶまでいない " + g.prompt())
	var held := []; for p in g.ahead._held: for h in g.ahead._held[p][1]: if h[0].layers == 0: held.append([p] + h)
	check(g.planets.all(func(p): return p.find_children("*", "MultiMeshInstance3D", true, false).all(func(n): return n.layers != 0)), "束で描く物は、始めから隠さない")
	check(held.size() > 9 and held.all(func(h): return Ahead._look(h[0], h[4], h[5], g.cam.global_position) < Ahead.PLAIN), "遠くて点にもならない物だけを、支度がすむまで描かない %d" % held.size())
	check(g.planets.all(func(p): return p.chunks.values().all(func(c): return c.mi.layers != 0)) and held.all(func(h): return h[5] == null or (h[0].global_position + h[5]).distance_to(g.cam.global_position) > 100), "地面と、近くの物は隠さない")
	check(not g.magic.hushed() and g.magic.hush == 0, "技の印は明るい"); g.monsters.wait = 1e9; await tap(KEY_Q)
	check(g.magic.haven._ring(tokyo) != null, "すぐ技を使えて、円が東京を囲む"); check(await until(func(): return g.magic.casts == 1, 3), "円が閉じて、最初の技が放たれる"); check(tokyo.things.all(func(f): return not home.scars.has(f.id)), "東京は無傷")
	Ahead._made.clear(); await boot(false, false); await tap(KEY_V); await until(func(): return g.bird.way == Bird.Way.WAIT, 8); await stand(g.bird._goal + (g.walker.pos - g.near.position - g.bird._goal).normalized() * 9); await tap(KEY_F); check(await until(func(): return g.mode == g.Mode.FLY, 5), "始めてすぐ、鳥を呼んで飛べる")
	home = planet("地球"); held = g.ahead._held[home][1].duplicate(); await fly_at(home, Vector3.UP, 15000); var seen := func() -> Array: return held.filter(func(h): return Ahead._look(home, h[3], h[4], g.cam.global_position) > Ahead.SPECK)
	check(seen.call().size() > 0 and seen.call().any(func(h): return h[0].layers == 0), "宇宙から地球を見ると、見え始めた物の支度が始まる %d 個のうち %d" % [held.size(), seen.call().size()])
	await settled(home); check(await until(func(): return seen.call().all(func(h): return h[0].layers == h[1]), 20), "支度がすむと、見える物はどれも描く")
	Ahead._made.clear(); await boot(false, false); home = planet("地球"); held = g.ahead._held[home][1].duplicate(); await boarded()
	var left: int = g.ahead._todo.size()
	g.ahead._due[g.ahead._todo.keys()[0]] = 1.0; g.magic._spell_t = 2.0; await frames(40); check(Crash.rush and g.ahead._todo.size() == left, "技のあいだは、空や遺構の支度を止める"); check(await until(func(): return not Crash.rush and g.ahead._todo.size() < left, 10), "技が終われば、続ける")
	g.ahead.hop(); await fly_at(home, Vector3.UP, 1000)
	var now := func() -> Array: return held.filter(func(h): return Ahead._look(home, h[3], h[4], g.cam.global_position) > Ahead.SPECK)
	var bare := func() -> Array: return held.filter(func(h): return h[0].layers != 0 and h[2].any(func(k): return not Ahead._made.has(k)) and (g.cam.global_position - home.global_position - h[4]).length() < 6000)
	check(bare.call().is_empty() and now.call().any(func(h): return h[0].layers == 0), "一気に移った先では、描き方のない物を、いちどに出さない %s" % [bare.call().map(func(h): return h[0].name)])
	check(await until(func(): return now.call().all(func(h): return h[0].layers == h[1]), 20) and g.cam.get_children().filter(func(n): return n is MeshInstance3D and n.position.z == -Ahead.FAR).size() < 3, "移った先でも、支度がすめば、どれも描く")
	title = "隠した物"; var bring := func() -> void: for own in g.ahead._held.values(): for h in own[1]: if is_instance_valid(h[0]): h[0].layers = h[1]
	var fresh := func() -> void: bring.call(); Ahead._made.clear(); g.ahead = Ahead.new(g.planets, g.star, g.cam.global_position); g.ahead.hop(); g.ahead._late = 0
	await fly_at(home, Vector3.UP, 1000); bring.call(); planet("金星"); g.ahead = Ahead.new(g.planets, g.star, g.cam.global_position); var rock: MeshInstance3D = home.wonders.filter(func(n): return n.get_meta("name") == "ウルル")[0]; var odd: Array = g.planets.filter(func(p): return p != home).map(func(p): return p.wonders.filter(func(n): return n.mesh.get_surface_count() > 0 and not Ahead._shines(n)).map(func(n): return [p, n])).reduce(func(a, b): return a + b, []); var gear: MeshInstance3D = odd[0][1]; var whole := rock.mesh; var seat := gear.basis
	gear.basis = seat * .02; fresh.call(); gear.basis = seat; g.magic._spell_t = 99.0; Crash.rush = true; check(rock.layers == 0 and gear.layers == 0, "支度の前は、どちらも隠してある")
	check(g.ahead._held[odd[0][0]][1].any(func(h): return h[0] == gear and h[3] >= gear.mesh.get_aabb().size.length() * .99), "点の大きさの時に隠しても、元の大きさで測っておく")
	home.grand.strike(rock.position + rock.position.normalized() * 20, 60); var swapped := func() -> bool: home.grand.settle(true); return rock.mesh != whole   # 裏の糸の削りは、終わるまで待つ (tests/wounds.gd と同じ)
	check(await until(swapped, 12) and rock.layers == 0, "隠している間に技が当たって、形が差し替わる"); g.magic._spell_t = 0.0
	await fly_at(home, rock.position.normalized(), 900); check(await until(func(): return rock.layers != 0, 20), "差し替わった形も、近づけば必ず現れる")
	await fly_at(odd[0][0], gear.position.normalized(), 5000); check(await until(func(): return gear.layers != 0, 20), "点の大きさの時に隠した異物も、元の大きさで見える所まで近づけば必ず現れる")
	fresh.call(); await until(func(): return g.planets.all(func(p): return p._crew.is_empty()), 20); Fx.Pace.calm = 99; g.ahead.hop(); g.ahead._due[g.ahead._todo.keys()[0]] = 1.0; var before: int = g.ahead._todo.size(); g.ahead.tick(g.cam, g.planets, 0.0)
	check(before > 0 and g.ahead._todo.size() == before, "一気に移った瞬間の一コマには、支度を重ねない"); check(await until(func(): return g.ahead._todo.size() < before, 5), "その後は、支度を続ける")
	var wood: MeshInstance3D = home.wonders.filter(func(n): return n.get_meta("name") == "レッドウッド")[0]; var kin := [wood] + wood.get_children().filter(func(c): return c is MeshInstance3D and c.visibility_range_end == 0); var torn := [0]
	await fly_at(home, -wood.position.normalized(), 1500); fresh.call(); await fly_at(home, wood.position.normalized(), 300); g.ahead.hop(); check(kin.all(func(c): return c.layers == 0), "巨木の森は、支度の前は幹も葉も隠してある")
	check(await until(func(): torn[0] += int(kin.any(func(c): return c.layers == 0) and kin.any(func(c): return c.layers != 0)); return kin.all(func(c): return c.layers != 0), 20) and torn[0] == 0, "巨木の森は、幹と葉がそろって現れる (片方だけのコマ %d)" % torn[0])

func calling() -> void:
	title = "鳥を呼ぶ"; g.mode = g.Mode.FLY; await fly_at(earth, spot, 100); g.bird._go(Bird.Way.AWAY); g.mode = g.Mode.WALK; g.monsters.wait = 1e9; g.fauna.wait = 1e9
	var tokyo: City = earth.cities[0]; var hall: Node3D = earth.ruins[0]
	for q in [["野", meadow(earth, (spot + spot.cross(Vector3.UP).normalized() * .05).normalized()), 25.0], ["街の中", tokyo.at(0, 0).origin.normalized(), 130.0], ["海の上", ocean(earth), 45.0], ["雪の高峰", earth.wonders.filter(func(n): return n.get_meta("name") == "サガルマータ")[0].position.normalized(), 130.0]]:
		title = "鳥を呼ぶ " + q[0]; await stand(q[1] * earth.R); await until(func(): return earth.pending.is_empty() and earth.done.is_empty(), 20); await frames(3); var me := here_(); await tap(KEY_V)
		eq(g.bird.way, Bird.Way.COME, "空から来る"); check(g.bird.visible and (g.bird.position - earth.position).distance_to(me) > 250, "遠くの空から現れる"); check(g.mode == g.Mode.WALK, "そのあいだも歩ける")
		check(await until(func(): return g.bird.way == Bird.Way.WAIT, 8), "舞い降りる"); await secs(.5); var goal: Vector3 = g.bird._goal
		check(here_().distance_to(me) < .5 and goal.distance_to(me) > 8 and goal.distance_to(me) < q[2], "人をよけて、近くに降りる %.0f m" % goal.distance_to(me)); check(earth.push_out(goal + goal.normalized() * 5, 5) == goal + goal.normalized() * 5, "家にも岩にも触れない")
		if q[0] != "雪の高峰": eq(g.bird.afloat, q[0] == "海の上", "足場があれば立ち、なければ羽ばたいて待つ")
		if not g.bird.afloat: await stand(goal + (me - goal).normalized() * 9)
		eq(g.prompt(), "[F] 鳥の背に乗る", "近づくと乗れる"); await tap(KEY_V if q[0] == "野" else KEY_F)
		var up_ := await until(func(): return g.mode == g.Mode.FLY, 5); await frames(2); check(up_ and g.alt > 14, "背に乗って飛び立つ %.0f m" % g.alt); g.bird._go(Bird.Way.AWAY); g.mode = g.Mode.WALK
	title = "鳥を呼べない所"; await stand(hall.position); check(earth.gloom_at(here_()) > 0, "石室の中"); await tap(KEY_V); eq(g.bird.way, Bird.Way.AWAY, "石室へは来ない"); check(said("空の開けた所"), "わけを知らせる")
	title = "もう一度呼ぶ"; await stand(spot * earth.R); await tap(KEY_V); await until(func(): return g.bird.way == Bird.Way.WAIT, 8)
	for q in ["待つ鳥", "飛び去る鳥"]:
		if q == "飛び去る鳥": g.bird.leave(here_()); await secs(4)
		else: await stand((spot + spot.cross(Vector3.UP).normalized() * 140 / earth.R).normalized() * earth.R)
		var last: Vector3 = g.bird.position - earth.position; var jump := 0.0; await tap(KEY_V); eq(g.bird.way, Bird.Way.COME, q + "が来る")
		while g.bird.way == Bird.Way.COME: var now: Vector3 = g.bird.position - earth.position; jump = maxf(jump, now.distance_to(last)); last = now; await frames(1)
		check(jump < 6, "%sは消えずに、いる所から飛んで来る (一コマにいちばん動いて %.1f m)" % [q, jump]); check(g.bird._goal.distance_to(here_()) < 25, "そばに降りる")
	title = "待つ鳥"; await stand(spot * earth.R); await tap(KEY_V); await until(func(): return g.bird.way == Bird.Way.WAIT, 8); await stand((spot * earth.R + spot.cross(Vector3.UP).normalized() * 320).normalized() * earth.R); await frames(3)
	eq(g.bird.way, Bird.Way.LEAVE, "離れると、飛び去る"); check(await until(func(): return not g.bird.visible, 25), "遠くの空へ消える"); await stand(spot * earth.R)
func here_() -> Vector3: return g.walker.pos - earth.position

func height_error() -> float:
	var me: Vector3 = g.walker.pos - g.near.position
	return absf(me.length() - g.near.R - g.near.ground(me.normalized()))

func walking() -> void:
	title = "徒歩"
	var pace := func(keys: Array) -> float:
		await stand(spot * earth.R)
		await hold(keys, 1.0)
		var from: Vector3 = g.walker.pos - earth.position
		await hold(keys, 1.0)
		check(height_error() < .1, "地面に沿う")
		return from.distance_to(g.walker.pos - earth.position)
	near_eq(await pace.call([KEY_W]), 7, .8, "歩く速さ")
	near_eq(await pace.call([KEY_W, KEY_SHIFT]), 15, 1.5, "走る速さ")
	near_eq(await pace.call([KEY_W, KEY_D]), 7, .8, "斜めでも速くならない")
	await stand(spot * earth.R)
	g.bird.settle(earth, here_() + g.walker.facing * 20, g.walker.facing); var gap: Vector3 = g.walker.pos - g.bird.position
	g.shift_origin(Vector3(900, 40, -7))
	check((g.walker.pos - g.bird.position).distance_to(gap) < .01, "原点をずらしても鳥との位置関係は同じ")
	await frames(2)
	await tap(KEY_SPACE)
	check(not g.walker.grounded, "跳ぶ")
	check(await until(func(): return g.walker.grounded, 3), "着地する")
	await tap(KEY_SPACE); await hold([KEY_SPACE], 1.5)
	check(height_error() < 4, "押し続けても飛ばない。跳んで落ちるだけ %s" % height_error())
	await until(func(): return g.walker.grounded, 5)
	g.walker.rise = -60.0; g.walker.grounded = false
	g.walker.pos += g.walker.pos.direction_to(earth.position) * -2
	await secs(.5)
	check(g.mode == g.Mode.WALK and g.walker.grounded, "高いところから落ちても倒れない")

# 目当ての種を1体だけ目の前に置く
func creature(plan: String, dist := 8.0, table := "earth", named := ""):
	g.fauna.clear(); g.fauna.planet = g.near
	for tries in 4000:
		g.fauna._spawn(g.near, g.walker.pos - g.near.position)
		for c in g.fauna.list:
			if c.species.plan == plan and named in ["", c.species.name]:
				for o in g.fauna.list: if o != c: o.free()
				g.fauna.list.assign([c])
				g.fauna.wait = 1e9
				var me: Vector3 = g.walker.pos - g.near.position
				var dir := (me + me.normalized().cross(Vector3(.3, .7, .64)).normalized() * dist).normalized()
				c.pos = dir * (g.near.R + g.near.ground(dir) + (2.0 if c.species.flies() else 0.0))
				await frames(1)
				return c
	check(false, "%s が出現しない" % plan)

func creatures() -> void:
	title = "生き物"
	await stand(spot * earth.R + spot.cross(Vector3.UP).normalized() * 60)
	var dog = await creature("quad", 8.0, "earth", "イヌ")   # 同じ体型のキツネは人になつかない
	await look(dog.crown())
	check(await until(func(): return dog.pos.distance_to(g.walker.pos - earth.position) < 3.5, 10), "人なつこい種は寄ってくる")
	check(g.prompt().contains("なでる"), "なでる案内 " + g.prompt())
	await tap(KEY_F)
	check(dog.follow > 50, "なでると、しばらくついてくる"); check(said(dog.species.note), "なでると、その生き物のひとことが出る")
	await tap(KEY_F); eq(g.mode, g.Mode.WALK, "もう一度なでても、背には乗らない"); check(not g.prompt().contains("乗る"), "乗る案内は出ない " + g.prompt())
	g.walker.facing = g.walker.facing.rotated(g.walker.pos.direction_to(earth.position), PI); await hold([KEY_W], 5)
	check(await until(func(): return dog.pos.distance_to(g.walker.pos - earth.position) < 6, 10), "歩いて離れても、ついてくる")
	var bird = await creature("bird", 30, "earth", "カモメ"); bird.pos += bird.pos.normalized() * 12; await look(bird.pos)
	eq(g.prompt(), "", "遠くの鳥を見つめても、呼ぶ案内は出ない")
	title = "回避"
	var was: Vector3 = g.walker.pos
	await hold([KEY_UP], 1); check(g.walker.pos.distance_to(was) > 1, "矢印キーでも歩ける")
	was = g.walker.pos; await tap(KEY_E); check(g.cam.fov > 76, "回避の勢いで視界が広がる %s" % g.cam.fov); g.struck(); check(said("見切り"), "ぎりぎりでかわすと見切り")
	await secs(1.0); check(g.walker.pos.distance_to(was) > 8, "回避で一気に駆け抜ける %s" % g.walker.pos.distance_to(was))
	await stand(spot * earth.R + spot.cross(Vector3.UP).normalized() * 60)   # 逃げ道が水辺でふさがれない、開けた草原で
	var deer = await creature("deer", 20)
	await until(func(): return false, 1)
	var d0: float = deer.pos.distance_to(g.walker.pos - earth.position)
	deer.fwd = (g.walker.pos - earth.position - deer.pos).slide(deer.pos.normalized()).normalized()   # いちばん向き直りにくい、真正面から
	var trail := ["%s 大きさ%.2f %.0f m" % [deer.species.name, deer.sc, d0]]; press(KEY_SHIFT, true)
	for i in 8: await secs(.5); trail.append("%.0f m" % deer.pos.distance_to(g.walker.pos - earth.position))   # 向きを変えてから走り出すので、少し待つ
	press(KEY_SHIFT, false)
	check(deer.pos.distance_to(g.walker.pos - earth.position) > d0 + 5, "臆病な種は走ると逃げる " + " ".join(trail))
	g.fauna.clear(); g.fauna.wait = 1e9

func town() -> void:
	title = "街"
	var c = earth.cities[0]
	check(earth.doors.size() >= 20 and earth.doors.size() % 2 == 0, "街の外にも扉が何十も %d" % earth.doors.size())
	for i in 2:
		var d := earth.doors[i]
		await stand(d.position + d.basis.z * 2); await frames(2)
		check(g.prompt().contains("扉をくぐる"), "野の扉の案内 " + g.prompt())
		await tap(KEY_F); await frames(3)
		check((g.walker.pos - g.near.position).distance_to(earth.doors[i ^ 1].position) < 12 and earth.gate_near(g.walker.pos - g.near.position).is_empty(), "野の扉は相方の前へ出る")
		check(g.alt < 6, "地面の上に出る %.1f" % g.alt)
	var shut := []; var astray := []
	for i in earth.doors.size():   # どの扉にも、少し離れた所から歩いて入れ、相方の前へ出る
		var d := earth.doors[i]
		for again in 2:
			if again: await settled(earth)   # 歩いている途中で、裏の糸の作った岩が行く手に現れると、手間取る。まわりがそろってから、もう一度だけ歩く
			await stand(d.position + d.basis.z * 20)
			for k in 8:
				if g.prompt().contains("扉をくぐる"): break
				await look(d.position); await hold([KEY_W, KEY_SHIFT], .3)
			if g.prompt().contains("扉をくぐる"): break
		if not g.prompt().contains("扉をくぐる"): shut.append(i); continue
		await tap(KEY_F); await frames(2)
		if (g.walker.pos - g.near.position).distance_to(earth.doors[i ^ 1].position) > 6: astray.append(i)
	check(shut.is_empty() and astray.is_empty(), "すべての扉に歩いて入れ、相方のすぐ前へ出る (入れない %s / それる %s)" % [shut, astray])
	var hid := earth.doors[5]   # 高い山の真裏にある扉。前は見えない壁で近づけなかった
	await stand(hid.position + hid.basis.z * 40)
	for i in 14:
		if g.prompt().contains("扉をくぐる"): break
		await look(hid.position); await hold([KEY_W], .7)
	check(g.prompt().contains("扉をくぐる"), "山の真裏の扉へ歩いて着ける %.1f m" % (g.walker.pos - g.near.position).distance_to(hid.position))
	var sangay := Vector3(-.202664, .034899, -.978626).normalized()   # 前にサンガイの山があった所の真裏
	var by: City = earth.lots.filter(func(q): return q.distance(sangay) < q.radius)[0]
	var rim := (sangay - by.center * sangay.dot(by.center)).normalized(); await stand((by.center + rim * (by.distance(sangay) + 150) / earth.R).normalized() * earth.R)
	for i in 30:
		await look(sangay * (earth.R + earth.ground(sangay))); await hold([KEY_W], .7)
	var left: float = (g.walker.pos - g.near.position).normalized().distance_to(sangay) * earth.R
	check(left < 60, "山の真裏にあたる街の端へ、外から歩いて入れる (%s, 残り %.0f m)" % [by.title, left])
	await stand(c.at(17, 60).origin); await secs(1)
	var zone := [c.center, 700.0]; earth.falling.append(zone); await secs(1.5)
	var seen: Array = c.people.filter(func(p): return p.node.visible)
	check(not seen.is_empty() and seen.all(func(p): return p.run > 10), "隕石が来ると、住人は走って逃げる %d" % seen.size())
	check(c.rides.filter(func(r): return r.node.visible).all(func(r): return r.run > 15), "乗り物も全速で離れる")
	check(c.vehicles.filter(func(v): return v.radius < 600).all(func(v): return v.run > 30), "街を巡る乗り物も外へ離れる")
	earth.falling.erase(zone); await frames(3)
	check(c.people.any(func(p): return p.run > 0) and await until(func(): return c.people.all(func(p): return p.run == 0), 6), "去れば、歩いて元の通りへ戻る")
	earth.dig(c.center * earth.R, 300, 2); await until(func(): return earth.still(), 10); await frames(3)
	check(c.people.all(func(p): return not p.node.visible) and c.rides.all(func(r): return not r.node.visible), "えぐれた跡には、住人も乗り物も入らない")
	check(c.vehicles.filter(func(v): return v.radius < 250).all(func(v): return not v.node.visible), "街を巡る乗り物も、跡の上には来ない")
	earth.fill(c.center * earth.R, 400); await until(func(): return earth.still(), 10); await frames(3)
	check(c.people.any(func(p): return p.node.visible), "大地が戻れば、住人も戻る")
	var d0 := earth.doors[0]; var top := d0.position.length()
	earth.dig(d0.position, 60, 20); await until(func(): return earth.still(), 10); await frames(2)
	check(d0.position.length() < top - 5, "足元をえぐられた扉は、地面まで下がる"); earth.fill(d0.position, 80)
	await stand(c.at(17, 60).origin)
	check(await until(func(): return c.gates.size() == 4, 3), "街ごとに扉が四つ")
	var ends := {}
	for i in 4:
		await stand(c.at(c.gates[i].x, c.gates[i].y).origin); await frames(2)
		var to: City = earth.gate_near((g.walker.pos - g.near.position))[0]; ends[to] = true
		check(g.prompt().contains("扉をくぐる") and to != c, "扉の案内 " + g.prompt())
		await tap(KEY_F); await frames(3)
		check(to.distance((g.walker.pos - g.near.position).normalized()) < to.radius and said("扉を抜けた"), "扉をくぐると別の街に出る %s" % to.title)
		check(earth.gate_near((g.walker.pos - g.near.position)).is_empty(), "出た先で、すぐまた扉に入らない")
	eq(ends.size(), 4, "扉ごとに行き先が違う")
	# 骨で動く体は、一つごとに頂点の写しを持つ。見えない街の分まで持つと、スマホのページが落ちる
	var folk := func(q: City) -> Array: return q.people + q.rides.map(func(r): return r.who).filter(func(w): return w != null)
	var full := func(q: City) -> bool: return folk.call(q).all(func(w): return w.body != null)
	var bare := func(q: City) -> bool: return folk.call(q).all(func(w): return w.body == null)
	await stand(c.at(17, 60).origin); check(await until(func(): return full.call(c) and earth.cities.all(func(q): return q == c or bare.call(q)), 20), "体を持つ住人は、いる街の分だけ")
	var bones := g.find_children("*", "Skeleton3D", true, false).size(); check(bones < 250, "骨で動く体は、星系の全部で 250 より少ない (%d)" % bones)
	var kin: Array = folk.call(c).map(func(w): return w.species.name); await stand(c.at(c.gates[0].x, c.gates[0].y).origin); var there: City = earth.gate_near(g.walker.pos - g.near.position)[0]
	check(await until(func(): return full.call(there), 20), "扉に近づくと、くぐる前に、行き先の住人の体がそろう")
	await tap(KEY_F); check(await until(func(): return bare.call(c) and full.call(there), 20), "去った街の体は片づける")
	await stand(c.at(17, 60).origin); check(await until(func(): return full.call(c), 20) and folk.call(c).map(func(w): return w.body.species.name) == kin, "戻れば、同じ住人が同じ所にいる")
	await stand(c.at(17, 60).origin)
	check(await until(func(): return not c.people.is_empty(), 3), "街ができる")
	await frames(3)
	var p = c.people[0]
	await stand(p.node.position)
	await stand(p.node.position)
	check(g.prompt().contains("話しかける"), "会話の案内 " + g.prompt())
	await tap(KEY_F)
	var first: String = g.hud.msgs[-1][0]
	check(Themes.INFO.earth.lines.any(func(l): return first == "「%s」" % l), "その文明の台詞")
	await tap(KEY_F)
	check(g.hud.msgs[-1][0] != first, "話すたびに台詞が進む")
	# 建物に向かって走り続けても中に入り込まない
	await stand(c.at(40, 0).origin)
	g.walker.facing = (c.at(0, 0).origin - (g.walker.pos - earth.position)).normalized()
	await hold([KEY_W, KEY_SHIFT], 4)
	var me: Vector3 = g.walker.pos - earth.position
	check(earth.push_out(me, .5).distance_to(me) < .01, "壁で止まる")

func relic() -> void:
	title = "遺構"
	await boarded()
	eq(earth.ruins.size(), 3, "地球の遺構は三か所")
	var at: Vector3 = earth.ruins[0].position; var side: Vector3 = earth.ruins[0].basis.z
	await land(earth, at + side * 120)
	await stand(at + side * 100); await frames(3)
	var w: Array = g.monsters.list.filter(func(f): return f.ward != "" and f.home.distance_to(at) < 1)
	check(w.size() == 1 and w[0].asleep and w[0].big() > 4 and w[0].pos.distance_to(at) < 3, "遺構の中心に、大きな番人が眠っている %d %s" % [w.size(), g.monsters.list.map(func(f): return f.ward)])
	if w.is_empty(): return
	var was: Vector3 = w[0].pos; await secs(1); check(w[0].asleep and w[0].pos.distance_to(was) < .01, "離れているあいだは動かない")
	await stand(at + side * 30); await frames(3)
	check(w[0].asleep and earth.gloom_at(at + side * 30) > .3 and earth.gloom_at(at + side * 60) == 0, "石室に入っただけでは起きない。中は暗い")
	var wall: Vector3 = at + earth.ruins[0].basis.x * (Planet.HALL + 2)
	check(earth.push_out(wall, .6) != wall and earth.push_out(at + side * (Planet.HALL + 2), .6) == at + side * (Planet.HALL + 2), "壁は通れず、入口だけ通れる")
	await stand(at + side * 18); await frames(3)
	check(not w[0].asleep and said("目を覚ました"), "奥へ進むと目を覚ます")
	await secs(4); check(w[0].pos.distance_to(at) < 25, "番人は石室を出ない %s" % w[0].pos.distance_to(at))
	for i in 3: w[0].act = ""; g.monsters._hit(w[0], 1e6)   # 三段の殻を砕く。戦いの流れは tests/ward.gd
	await secs(1.5)
	check(g.progress.scars.wards.size() == 1, "倒した番人は記録に残る")
	check(said("番人を倒した") and g.monsters.list.all(func(f): return f.home.distance_to(at) > 1 or f.dying >= 0), "倒すと、その遺構にはもう現れない")
	g.magic.current = g.magic.spells.filter(func(q): return q.name == "万象再生")[0]; g.magic.cast(); await secs(.5)
	check(g.progress.scars.wards.is_empty() and g.monsters.list.any(func(f): return f.home.distance_to(at) < 1 and f.dying < 0), "再生の技で、番人も石室に戻る")
