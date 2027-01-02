extends "res://tests/magic.gd"
# 攻める巨体: 柱のような岩の層と、山の巨体。どの種類が攻めるかは assault.gd の表だけで決まる。遺構の番人は assault_ward.gd、攻めない種類は calm.gd
var base: Vector3
func run() -> void:
	await boot(); m = g.magic; earth = planet("地球"); spot = meadow(earth, Planet.latlon(50, 60)); await land(earth, spot); g.fauna.wait = 1e9; g.monsters.wait = 1e9; await secs(1); base = here()
	title = "描き方の支度"; var kit: Node3D = g.cam.get_node("warm_assault"); check(kit.get_child_count() == 10 and not kit.visible, "始めに少しだけ描いて、あとは隠れている")
	title = "攻める種類"; eq(Monsters.KINDS.keys().filter(func(k): return Assault.FIERCE.has(k)), ["石番兵", "氷晶兵", "鋼球兵", "懸層岩", "鉱脈蛇", "泥甲獣", "山嶽"], "攻めるのは、遺構の番人と、大きな四種だけ")
	await pillar(); await fury(); await gathering(); await flares(); await cleaving(); await sparing(); await turns(); await vanishing(); await rocky()

func put(k: String, far: float) -> Monsters.Foe:
	g.monsters.clear(); await stand(base); var f := g.monsters.spawn(earth, k, (base + g.walker.facing * far).normalized() * earth.R, -g.walker.facing); f.rise = 0; f.held = 0; f.born = 9; f.slam = 1e9; await secs(1.6); return f   # 抜け出てきた揺れが収まるまで

func parts() -> Array: return earth.find_children("*", "MeshInstance3D", true, false)
func omens() -> Array: return parts().filter(func(n): return n.material_override is ShaderMaterial and n.material_override.shader.resource_path.ends_with("omen.gdshader"))
func beams() -> Array: return parts().filter(func(n): return n.mesh == Fx._kept.get("tube"))

func attack(what: String, f: Monsters.Foe, me: Vector3) -> void:
	match what:
		"光": Assault._gaze(g, earth, f, me)
		"連弾": Assault._volley(g, earth, f, me)
		"踏みつけ": Assault._stomp(g, earth, f)
		"一撃": Assault._cleave(g, earth, f, me)

func pillar() -> void:
	for q in [["光", 260.0, 2.6], ["連弾", 130.0, 2.4], ["踏みつけ", 42.0, 3.2]]:   # 攻め、隔たり、予兆の秒
		title = "岩の層の" + q[0]; var f := await put("懸層岩", q[1]); g.shake = 0; var me := here(); var near: float = q[1]
		attack(q[0], f, me); await frames(3); check(omens().size() == (3 if q[0] == "連弾" else 1), "届く所の地面が、放つ前に光る"); check(f.get_children().filter(func(n): return n is CPUParticles3D).size() >= 3, "体の光がすきまへ集まる")
		if q[0] == "光": check(beams().size() == 6 and Assault.GAPS.all(func(v): return beams().filter(func(n): return n.position.distance_to(f.transform * v) < f.big() * .3).size() == 2), "体のすきまの三か所から、細い線が狙いを示す")
		var sec := .05; var at := f.pos
		while g.shake < .85 and sec < 5: await frames(1); sec += 1 / 60.0
		check(sec > q[2] - .5 and sec < q[2] + .4, "予兆は %.1f 秒" % sec); check(f.pos.distance_to(at) < 3, "予兆のあいだは立ち止まる %.1f m" % f.pos.distance_to(at))
		await secs(3); var far := here().distance_to(me); check(far > 1 and far < 12 and g.mode == g.Mode.WALK and g.walker.grounded, "当たっても倒れず、軽く押されるだけ %.1f m" % far); check(omens().is_empty() and beams().is_empty(), "済めば何も残らない")
	title = "岩の層の攻め"; var f2 := await put("懸層岩", 130.0); f2.slam = 0; await frames(2); check(f2.slam > 10 and f2.brace > 0, "間をあけて攻める %.0f 秒" % f2.slam); await secs(4)
	f2 = await put("懸層岩", 500.0); f2.slam = 0; await secs(1); check(f2.brace <= 0, "遠すぎる人は攻めない")

func fury() -> void:
	title = "怒り"; var f := await put("懸層岩", 130.0); f.hp = f.row[5] * .4 + 1; g.monsters._hit(f, 5); check(f.rage and said("怒り狂った") and not f.leaving, "攻める巨体は、体力が4割を切ると怒り狂う"); f.held = 0; f.down = 0; f.slam = 0; await frames(3); check(f.slam < 11, "怒ると攻めの間が詰まる %.0f" % f.slam)
	await secs(4); f.hp = 1; g.monsters._hit(f, 10); check(f.dying >= 0, "技で倒せる"); Engine.time_scale = 1; await secs(1.5); Engine.time_scale = 1; g.monsters.clear()

# 閃きのにじみの板が、足もとの地面に刺さって線を出さない
func flares() -> void:
	title = "閃きの板"; var eye := Vector3(100, 2, 30); var ahead := Vector3.FORWARD
	for at: Vector3 in [Vector3(100, 5, -60), Vector3(145, 5, 25), Vector3(40, 8, 10), Vector3(100, 5, 90)]:
		var to := Assault._back(eye, ahead, at) * at - eye; var was := at - eye
		check(to.normalized().is_equal_approx(was.normalized()) and (was.dot(ahead) <= 0 or absf(to.dot(ahead) - was.length()) < .01), "見える向きは同じまま、閃きと同じ遠さに立つ %.1f → %.1f m" % [was.dot(ahead), to.dot(ahead)])
	var had := earth.get_child_count(); Assault._flare(g, earth, here() + g.walker.facing * 80, Color.ORANGE); var lens: Node3D = earth.get_children().slice(had).filter(func(n): return n.get_child_count() == 2)[0]
	check(lens.get_children().all(func(n): return n is MeshInstance3D and n.mesh is QuadMesh), "板の二枚だけを下げる"); await secs(3); check(not is_instance_valid(lens), "済めば残らない")

	title = "噴き上がる土くれ"; var close := Assault._dirt(g, earth, here(), 30, 30, 1, here().normalized()); var apart := Assault._dirt(g, earth, here() + g.walker.facing * 60, 30, 30, 1, here().normalized())
	check(close.emission_shape == CPUParticles3D.EMISSION_SHAPE_RING and close.emission_ring_inner_radius > 8 and close.radial_accel_min > 0 and close.position.distance_to(here()) < 3, "足もとで噴く時は、人を囲む輪から外へ散る"); check(apart.emission_shape == CPUParticles3D.EMISSION_SHAPE_POINT, "離れた所では、一点から噴く"); await secs(1.5)
	title = "閃きの明るさ"; var me := here(); check(Assault._soft(g, earth, me) < .2 and Assault._soft(g, earth, me + g.walker.facing * 200) == 1.0, "人のすぐそばだけ抑える")
	var f := await put("懸層岩", 140.0); f.slam = 1e9; var fades := []
	for q: float in [1.0, 0.0]:
		Settings.flash = q; var old := parts(); Assault._gaze(g, earth, f, me); await secs(1)
		fades.append(parts().filter(func(n): return n not in old and n.material_override is ShaderMaterial and n.material_override.shader.resource_path.ends_with("beam.gdshader")).map(func(n): return n.material_override.get_shader_parameter("fade")).max()); await secs(3)
	Settings.flash = 1; check(fades[0] == 1.0 and fades[1] < .4, "「閃光の強さ」が、光の柱にも効く %s" % [fades])
	for q in [["光", Assault._gaze], ["連弾", Assault._volley]]:   # 描かれた明るさを、当たる前から消えるまで、一コマも抜かさずに見る。出したコマだけ明るいと、まっ白にちらつく
		seed(3); var others := earth.get_children(); var peak := {"板": 0.0, "灯り": 0.0, "柱": 0.0}; q[1].call(g, earth, f, me)
		for i in 220:
			await process_frame   # 台本が進むより先に来る。見えるのは、いま描き終えたコマの明るさ。描く合図 (frame_pre_draw) は、画面なしでは来ない
			for n: Node in earth.get_children().filter(func(o): return o not in others).reduce(func(sum, o): return sum + [o] + o.get_children(), []):
				if n is OmniLight3D: peak["灯り"] = maxf(peak["灯り"], n.light_energy)
				elif n is MeshInstance3D and n.get_parent() == earth and n.mesh is QuadMesh: var c: Vector3 = n.material_override.get_shader_parameter("col"); peak["板"] = maxf(peak["板"], maxf(c.x, maxf(c.y, c.z)))
				elif n is MeshInstance3D and n.mesh == Fx._kept.get("tube") and n.basis.x.length() > 1: peak["柱"] = maxf(peak["柱"], n.material_override.get_shader_parameter("fade"))   # 太くなった柱だけ。狙いを示す細い線は、明るくてよい
		check(peak["板"] > 0 and peak["板"] < .4 and peak["灯り"] > 0 and peak["灯り"] < 1.6 and peak["柱"] < .2, "%sは、作ったコマから弱い %s" % [q[0], peak]); await secs(1)
	g.monsters.clear()

func cleaving() -> void:
	title = "山の巨体の一撃"; var f := await put("山嶽", 870.0); var me := here(); var trees := earth.things_near(me, 400).filter(func(t): return t.kind == Fragile.TREE).size(); f.slam = 0; await frames(2)
	check(f.brace > 3 and omens().size() == 1 and not earth.falling.is_empty(), "地面に光の帯が走り、生き物も逃げる"); check(f.slam > 40, "撃つ間は長い %.0f 秒" % f.slam)
	var sec := .03; var old := parts()
	var side := g.walker.facing.cross(me.normalized()); var key := KEY_A if earth.things_near(me, 40).any(func(t): return t.kind == Fragile.ROCK and t.at.basis.x.length() > 2 and (t.pos() - me).dot(side) > 0) else KEY_D   # 大岩のない側へ。まっすぐ登ると、その分だけ遅れて出きれない
	press(key, true)   # 線を横切って、歩いて出る
	while earth.craters.is_empty() and sec < 6: await frames(1); sec += 1 / 60.0
	check(sec > 3 and sec < 4.3, "予兆は %.1f 秒。岩の層より長い" % sec); if earth.craters.is_empty(): return
	var glare := parts().filter(func(n): return n not in old and n.mesh is QuadMesh and n.scale.x > 500).map(func(n): return n.material_override.get_shader_parameter("fade")); check(glare.size() == 1 and glare[0] < .1, "放つコマに、大きなにじみだけが先に光らない %s" % [glare])
	var line := [earth.craters[0].a, earth.craters[0].b] as Array[Vector3]; var off := here().normalized().distance_to(line[0].slerp(line[1], Assault._along(line, here().normalized()))) * earth.R; press(key, false)
	check(off > Assault.HIT + 1, "予兆のあいだに、歩いて線の外へ出られる 芯から %.1f m" % off); await frames(2); var at := here(); check(g.shake > 3.5, "岩の層よりはるかに強く揺れる %.1f" % g.shake); await secs(1.5); check(here().distance_to(at) < 4, "線の外の人は飛ばされない %.1f m" % here().distance_to(at))
	await until(earth.still, 5); var t: Trench = earth.craters[0]; check(line[0].distance_to(line[1]) * earth.R > 500, "一直線に長い %.0f m" % (line[0].distance_to(line[1]) * earth.R)); check(earth.dip(line[0].slerp(line[1], .6)) < -15, "地形が変わる深さ %.0f m" % -earth.dip(line[0].slerp(line[1], .6)))
	check(line[0].slerp(line[1], Assault._along(line, me.normalized())).distance_to(me.normalized()) * earth.R < 12, "狙った人のいた所を通る"); check(trees == 0 or earth.things_near(me, 400).filter(func(q): return q.kind == Fragile.TREE and earth._over({"base": q.at.origin, "size": 0.0}, [t], .5)).all(func(q): return earth.scars.has(q.id) or not earth.in_crater(q.at.origin)), "線の上の木は吹き飛ぶ")
	await secs(8); check(omens().is_empty() and earth.falling.is_empty(), "済めば、溝のほかは何も残らない")
	title = "山の巨体の一撃を受ける"; earth.fill(base, 5000); await until(earth.still, 5); f = await put("山嶽", 870.0); me = here(); Assault._cleave(g, earth, f, me); await until(func(): return g.walker.rise > 10, 7); var high := 0.0; var far := 0.0
	for i in 360: await frames(1); high = maxf(high, here().length() - me.length()); far = maxf(far, here().distance_to(me))
	check(far > 25 and high > 10 and g.mode == g.Mode.WALK and g.walker.grounded, "大きく吹き飛ばされるが、倒れない 高さ %.0f 遠さ %.0f m" % [high, far])
	earth.fill(base, 5000); await until(earth.still, 5); g.monsters.clear(); await secs(1)
	title = "途中で倒せば放たない"; f = await put("山嶽", 870.0); Assault._cleave(g, earth, f, here()); await secs(2); f.hp = 1; g.monsters._hit(f, 10); Engine.time_scale = 1; await secs(6); Engine.time_scale = 1; check(earth.craters.is_empty() and earth.falling.is_empty() and omens().is_empty(), "溝も帯も残らない"); g.monsters.clear()

func gathering() -> void:
	title = "線の上の木と岩"; var f := await put("山嶽", 870.0); var lane := Assault._lane(earth, f.pos.normalized(), f.big() * f.girth * .9, here().normalized()); var mid := lane[0].slerp(lane[1], .5) * earth.R
	var ids := func(l: Array) -> Array: l.sort(); return l
	var found: Array = ids.call(Assault._loose(earth, lane).map(func(q): return q[1].id)); var all: Array = ids.call(earth.things_near(mid, lane[0].distance_to(lane[1]) * earth.R / 2 + 90).filter(func(t): return t.kind in [Fragile.TREE, Fragile.ROCK] and not earth.scars.has(t.id) and not earth.in_city(t.at.origin.normalized()) and Assault._aside(earth, lane, t.at.origin.normalized()) < Assault.HALF * 1.4).map(func(t): return t.id))
	check(not all.is_empty() and found == all, "かかる地形だけを見ても、まわりを丸ごと調べたときと同じ %d %d" % [found.size(), all.size()])
	g.monsters.clear()

# 街と遺構のそばでは、手前で止める
func sparing() -> void:
	title = "街を壊さない"; var c := earth.cities[0]; var e := c.center.cross(Vector3.UP).normalized(); var broken := earth.scars.broken.size()
	var out := (c.center * earth.R + e * (c.span() + 200)).normalized(); await stand(out * (earth.R + earth.ground(out))); g.walker.facing = e; g.monsters.clear(); var f := g.monsters.spawn(earth, "山嶽", (here() + e * 870).normalized() * earth.R, -e); f.rise = 0; f.held = 0; f.slam = 1e9; await frames(3)
	var whole := func() -> bool: return c.things.all(func(t): return not earth.scars.has(t.id)) and range(60).all(func(i): return is_zero_approx(earth.dip((c.center * earth.R + e.rotated(c.center, i * 2.4) * c.span() * i / 60.0).normalized())))   # 建物・街灯・街路樹と、地面
	Assault._cleave(g, earth, f, here()); await secs(7); check(whole.call(), "街のものは一つも壊れず、地面もへこまない"); var line: Array = earth.scars.trenches.get("1:2", []); check(line.is_empty() or range(30).all(func(i): return c.distance(Vector3(line[0][0], line[0][1], line[0][2]).slerp(Vector3(line[0][3], line[0][4], line[0][5]), i / 29.0)) > c.span() + 40), "溝は街の手前で止まる"); g.monsters.clear(); earth.fill(here(), 5000); await until(earth.still, 5)
	# 街の中の人を、縁に立つ岩の層と、向こうの山が狙う。大きな足が街の際で足踏みしても、何も壊れない
	await stand(c.center * (earth.R + earth.ground(c.center))); var edge := (c.center * earth.R + e * (c.span() + 40)).normalized()
	for a in ["光", "連弾", "踏みつけ", "足踏み", "一撃"]:
		g.monsters.clear(); f = g.monsters.spawn(earth, "山嶽" if a == "一撃" else "懸層岩", edge * earth.R if a != "一撃" else (c.center * earth.R + e * (c.span() + 700)).normalized() * earth.R, -e); f.rise = 0; f.held = 0; f.slam = 1e9; await frames(3)
		attack(a, f, here()); await secs(7); check(whole.call(), "%s: 街の建物も街路樹も街灯も地面も、壊れない" % a)
	g.monsters.clear(); earth.fill(here(), 5000)

# 何体いても、放つのは一度に一体だけ。待たされたものは、順に放つ。山の一撃は、続けて来ない (番人の番は assault_ward.gd)
func turns() -> void:
	title = "一度に一体だけ"; var out := [await put("懸層岩", 130.0)]; var up := here().normalized(); g.monsters.busy = 0; g.monsters.rest = 0
	for q in [["懸層岩", 200.0, .5], ["山嶽", 870.0, .2], ["山嶽", 870.0, -.6], ["鉱脈蛇", 150.0, 1.2], ["泥甲獣", 100.0, -1.2]]:
		var f := g.monsters.spawn(earth, q[0], (base + g.walker.facing.rotated(up, q[2]) * q[1]).normalized() * earth.R, -g.walker.facing); f.rise = 0; f.held = 0; f.born = 9; out.append(f)
	for f in out: f.slam = 0
	var on := func(f) -> bool: return f.striking() if f is Lode or f is Loam else f.brace > 0
	var most := 0; var did := {}
	for i in 900:
		await frames(1); var now := out.filter(on); most = maxi(most, now.size()); for f in now: did[f] = true
	eq(most, 1, "同時に放つ数"); check(did.size() == 3 and did.has(out[0]) and did.has(out[1]), "待ってから順に放ち、大地を崩す攻めは、続けて来ない %d" % did.size()); check(g.monsters.rest > 20, "次の一撃まで、間があく %.0f 秒" % g.monsters.rest)
	title = "新しい二種も、順に放つ"; most = 0; did.clear(); g.monsters.clear(); earth.fill(here(), 5000); await stand(base + base.cross(Vector3.UP).normalized() * 160); await secs(1); out.clear()
	for q in [["鉱脈蛇", .9, 120], ["泥甲獣", -.9, 100]]: var d: Vector3 = (here() + g.walker.facing.rotated(up, q[1]) * q[2]).normalized(); out.append(g.monsters.spawn(earth, q[0], d * (earth.R + earth.ground(d)), -g.walker.facing))
	await secs(2); g.monsters.busy = 0; g.monsters.rest = 0
	for f in out: f.slam = 0
	await until(func(): return out.any(on), 20)
	for i in 1200:
		await frames(1); var now := out.filter(on); most = maxi(most, now.size()); for f in now: did[f] = true
	eq([most, did.size()], [1, 1], "片方が放てば、もう片方は待つ")
	g.monsters.clear(); g.monsters.busy = 0; g.monsters.rest = 0; await secs(1); earth.fill(base, 5000); await until(earth.still, 5)

# 放つ本人が、予兆の途中や放った直後に消えても、倒されても、落ちず、何も残らない。人も揺さぶられない
func vanishing() -> void:
	title = "放つ本人が消える"
	for q in [["懸層岩", 230.0, "光", 2.0], ["懸層岩", 130.0, "連弾", 2.0], ["懸層岩", 60.0, "踏みつけ", 1.8], ["山嶽", 870.0, "一撃", 4.0]]:
		for when in [.4, q[3] - .3, q[3] + .1, q[3] + .6]: for how in ["free", "queue_free", "倒す"]:
			var f := await put(q[0], q[1]); var me := here(); var last: bool = when > q[3]
			attack(q[2], f, me)
			if q[2] == "一撃" and last: await stand(me + g.walker.facing.cross(me.normalized()) * 60)
			await secs(when)
			if how == "倒す": f.hp = 1; g.monsters._hit(f, 10); g.shake = 0; Engine.time_scale = 1
			else: g.monsters.list.erase(f); f.call(how)
			await secs(.1); check(omens().is_empty() and beams().is_empty() and earth.falling.is_empty(), "%s %.1f 秒で%s: 前ぶれも光も一緒に消える" % [q[2], when, how])
			if q[2] == "一撃": Engine.time_scale = 1; await secs(4.5 - minf(when, 4)); check(earth.craters.is_empty() != last, "%.1f 秒で%s: 溝は、放ったあとだけ残る" % [when, how]); earth.fill(base, 5000); await until(earth.still, 5)
	Engine.time_scale = 1; g.monsters.clear()

# 人を飛ばす攻めは、みな Assault.toss を通る。すぐそばの野の岩へ飛ばされても、触れて 2〜4 m で止まらず、よけて飛ぶ
func rocky() -> void:
	title = "岩のそば"; g.monsters.clear(); await stand(base); await settled(earth); var rocks := earth.things_near(base, 260).filter(func(q): return q.kind == Fragile.ROCK and q.shown).slice(0, 24)   # 急な上り坂のそばの岩も混じる
	for k: float in [1.0, Lode.FORCE, Loam.FORCE, Peel.PUSH]:
		var flown := 0; var bent := 0; var short := []
		for t: Fragile in rocks:
			var up := t.pos().normalized(); var at := (t.pos() + up.cross(Vector3(.3, .8, .5)).normalized() * 3).normalized(); await stand(at * earth.R); await frames(10); var from := here(); if not g.walker.grounded or from.distance_to(at * (earth.R + earth.ground(at))) > .5: continue
			var way := (t.pos() - from).slide(up).normalized(); Assault.toss(g, way, k); var got := g.walker.vel.normalized(); bent += int(got.dot(way) < .99); flown += 1
			check(absf(g.walker.vel.length() - 60 * k) < .1 and got.dot(way) > 0, "速さは同じで、後ろへは飛ばさない"); await frames(45)
			if here().distance_to(from) < 7: short.append("%.1f m" % here().distance_to(from))
		check(flown > 12 and bent > 0 and bent < flown and short.is_empty(), "強さ %.2f: よけて飛ぶ (%d 回、よけた %d、途中で止まった %s)" % [k, flown, bent, short])
