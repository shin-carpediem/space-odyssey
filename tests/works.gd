extends "res://tests/play.gd"
# パムッカレの丘の中 (world/pamukkale.gd、world/works.gd) と、折り板 (life/sheet.gd)
var p: Planet; var n: MeshInstance3D; var k: Works; var inv: Transform3D
func run() -> void:
	await boot(); p = planet("地球"); n = p.wonders.filter(func(q): return q.get_meta("name") == "パムッカレ")[0]; k = p.works; inv = n.transform.affine_inverse()
	await land(p, n.transform * Vector3(82, 0, -9)); await stand(n.transform * Vector3(82, 0, -9)); g.set_process(false); g.monsters.clear(); g.monsters.wait = 1e9
	title = "作る"; var cam: Vector3 = n.transform * Vector3(20, -5, 10); k.tick(cam, 0, null); check(k._todo.is_empty() and k.visible, "近くでは、中の物がそろう"); k.tick(n.transform * Vector3(400, 0, 0), 0, null); check(not k.visible, "離れれば描かない"); check(Pamukkale.inner.shader == Works.FAR, "離れれば、岩の長い式も組み立てない"); k.tick(n.transform * Vector3(84, 1, -14), 0, null); check(k.visible and not k._solid[0].visible and not k._ships[0].visible and k._ducts.visible, "入口の外では、街も歯車も描かない"); k.tick(cam, 0, null); check(k._solid.all(func(m): return m.visible), "入れば描く"); check(Pamukkale.inner.shader == Works.ROCK, "近くでは、本物の岩"); check((Breakage._core(Pamukkale.inner) as ShaderMaterial).shader == Works.ROCK, "欠けた中も、本物の岩"); k.tick(cam, 0, null)
	title = "支度"; k._fit = 0; k._show(); var warm := Prewarm.new(); k.tick(cam, 0, null, warm); check(k._steps.size() == 5 and k._steps[1].size() == 3 and k._steps.all(func(q): return not q.is_empty()), "岩は、影と色と奥行きを分けて支度する %s" % [k._steps.map(func(q): return q.size())])
	check(Pamukkale.inner.shader == k._plain and not k._solid[0].visible and not k._plume.visible, "済むまでは、外の丘と同じ描き方で見せ、歯車は出さない"); for i in 4: for q in k._steps[i]: warm._done[q[0]] = true
	k.tick(cam, 0, null, warm); check(k._fit == 4 and k._plume.visible and Pamukkale.inner.shader == Works.ROCK and k._solid.all(func(m): return m.visible), "済めば、本物を見せる"); k.tick(cam, 0, null)
	var w := Walker.new(); var put := func(l: Vector3) -> void: var q: Vector3 = n.transform * l; w.pos = p.position + q.normalized() * (p.R + p.wade(q.normalized(), q.length())); w.vel = Vector3.ZERO
	var walk := func(to: Vector3, sec: float) -> bool:
		for i in int(sec * 30):
			var d: Vector3 = to - inv * (w.pos - p.position); d.y = 0
			if d.length() < 1.2: return true
			w.facing = (n.basis * d).slide((w.pos - p.position).normalized()).normalized(); w.step(p, Vector2.ZERO, Vector2(0, 1), false, false, 1 / 30.0)
		return false
	title = "道"; put.call(Vector3(78, 3, -9)); var sec := 0
	for c: Vector4 in Pamukkale.WAY.slice(0, 10) + [Vector4(-20, 0, 15, 0), Vector4(-13, 0, 26, 0), Vector4(0, 0, 38, 0), Vector4(18, 0, 38, 0), Vector4(8, 0, 34, 0), Vector4(3, 0, 14, 0), Vector4(9, 0, -12, 0), Vector4(7, 0, -22, 0), Vector4(2, 0, -34, 0)]: check(walk.call(Vector3(c.x, c.y, c.z), 12), "歩いて着く %s (いま %s)" % [c, (inv * (w.pos - p.position)).snappedf(.1)])
	near_eq((inv * (w.pos - p.position)).y, -20, .4, "奥の広間の床"); eq(p.gloom_at(w.pos - p.position), 1.0, "中は暗い")
	title = "受け台"; put.call(Vector3(17.6, -19.7, 14)); var top := -99.0
	for i in 30 * 26:
		k.tick(cam, 1 / 30.0, w); var l := inv * (w.pos - p.position); top = maxf(top, l.y); var off := l.y > -8.05 and l.z < 0 or l.x > 20; w.facing = n.basis.x; w.step(p, Vector2.ZERO, Vector2(0, float(off and l.x < 36)), false, false, 1 / 30.0)
	check(top > -8.1 and (inv * (w.pos - p.position)).x > 30 and (inv * (w.pos - p.position)).y > -8.3, "乗ったまま上がり、橋を渡って街の上の段へ %s" % (inv * (w.pos - p.position)))
	check(k.town(w.pos - p.position) and not k.town(n.transform * Vector3(34, 1, -29)) and not k.town(n.transform * Vector3(4, -19, 14)) and not k.town(n.transform * Vector3(2, -19, -39)), "技が使えないのは、街の段の上だけ")
	title = "折り板"; var home: Array = p.dwellers.filter(func(q): return q[0].node == n)[0]; var c: Cave = home[0]; var f: Sheet = home[1].call(g, p, c, "試し"); p.add_child(f); var worst := 0.0; var low := 0.0; var seen := {}; var was: Array = []; var me: Vector3 = n.transform * Vector3(3, -19, -40)
	var shape := func() -> Array:
		var o := []; var root := f._root()
		for x in [-2.0, 2.0]: for i in 7: o.append(f.spot(root, x, f.long * i / 6))
		return o
	for i in 60 * 40:
		f.tick(p, me, 1 / 60.0); seen[f.act] = true; var now: Array = shape.call()
		if was and f.act != "strike": worst = maxf(worst, now.reduce(func(a, q): return maxf(a, was.reduce(func(b, r): return minf(b, q.distance_to(r)), INF)), 0.0))
		was = now
		if f.edge.distance_to(Sheet.MID) > 13: low = 1
	check(seen.has_all(["wake", "warn", "strike", "open", ""]), "ひととおり動く"); check(worst < 1.1, "形が飛ばない (一コマで %.2f m)" % worst); eq(low, 0.0, "広間から出ない")
	f._do("strike"); f.t = .29; f.edge = Sheet.MID; f.fwd2 = Vector3.BACK; var at := func(x: float, z: float) -> bool: return f.reach(n.transform * (Sheet.MID + Vector3(x, 1, z))) != Vector3.ZERO
	check(at.call(0, 4) and at.call(1.9, 8) and not at.call(2.2, 4) and not at.call(0, 9.3) and not at.call(0, -1), "当たるのは、線の中だけ"); f.t = .1; check(not at.call(0, 4), "倒れきる前は当たらない")
	for i in 3: f.strike(1e6, 50 + i)
	check(g.sound.music._hush[0] == 6, "倒れると、曲が引く"); var when := 0.0
	for i in 60 * 6: f.tick(p, me, 1 / 60.0); when += 1 / 60.0 if f._rang == 0 else 0.0
	check(when > 1.5 and when < 5.5, "曲が引いた間に、落ちて鳴る %.1f 秒" % when); check(f._size.length() < .4 and f._rang == 1, "手のひらほどに折りたたまれ、一度だけ鳴る %s" % f._size); f.free()
	title = "奥では外を描かない"; var lens := get_root().get_camera_3d(); k.tick(n.transform * Vector3(400, 0, 0), 0, null); var whole := lens.far; var sealed := func(l: Vector3) -> bool: k.tick(n.transform * l, 0, null); return lens.far < 200
	for l: Vector3 in [Vector3(40, 2, -26), Vector3(-30, 0, 8), Vector3(4, -18.4, 14), Vector3(36, -6.4, 20), Vector3(2, -18.4, -39)]: check(sealed.call(l), "奥 %s" % l)
	for i in Pamukkale.WAY.size() - 1: for u: float in [0.0, .5]:
		var q := Pamukkale.WAY[i].lerp(Pamukkale.WAY[i + 1], u); k.tick(n.transform * (Vector3(q.x, minf(q.y, 2), q.z)), 0, null); check(k.visible and k._open, "道のどこでも、中の物が見える %s" % q)
	for l: Vector3 in [Vector3(12, 27, 14), Vector3(0, 22, 14), Vector3(-14, 17, 16), Vector3(56, 3.5, -13), Vector3(82, 2, -9), Vector3(400, 0, 0)]: check(not sealed.call(l) and lens.far == whole, "外と、入口の見える所 %s" % l)
	for l: Vector3 in [Vector3(12, 27, 14), Vector3(0, 22, 14), Vector3(-14, 17, 16)]: eq(p.gloom_at(n.transform * l), 0.0, "丘の上は、洞窟の中ではない %s" % l)
	var bare := 0
	for x: float in [43.9, 40.0, 36.0]: for z in range(-34, -14, 2): for y: float in [1.5, 3.5]:
		var e: Vector3 = n.transform * Vector3(x, y, z)
		for o: Vector3 in [Vector3(72, 1, -13), Vector3(72, 4, -10), Vector3(72, 7, -7), Vector3(72, 4, -7), Vector3(72, 2, -10)]: var to: Vector3 = n.transform * o - e; if c.into(e) >= 0 and p.rocks.reach(e, to.normalized(), to.length()) >= to.length() - .01: bare += 1
	eq(bare, 0, "縮める所から、外は見えない"); k.tick(cam, 0, null)
	title = "曲"; var loud := func(l: Vector3) -> Array: return Music.place(p, n.transform * l)
	check(loud.call(Vector3(4, -18.4, 14)) == ["gears", 1.0] and Music.LAYERS.all(func(q): return ResourceLoader.exists("res://sound/gears_%s.ogg" % q)), "大空間では、いっぱいに鳴る"); var hint: Array = loud.call(Vector3(70, 2, -10)); check(hint[0] == "gears" and hint[1] > 0 and hint[1] < .35, "入口のそばでは、小さく漏れる %s" % [hint]); check(loud.call(Vector3(-62, 2, 0))[1] == 0, "丘の裏では聞こえない")
	title = "狙い"; f = home[1].call(g, p, c, "狙い"); p.add_child(f); var mo := g.monsters; mo.list.append(f); var seen_by := func(l: Vector3) -> bool: var e: Vector3 = n.transform * l; return mo.ahead(e, (f.heart() - e).normalized(), 900) == f and mo.threats(e) == [f]
	var lost := 0; var last := []
	for act: String in ["wake", "", "warn", "open"]:
		f.asleep = false; f._do(act)
		for i in 12: f.tick(p, me, 1 / 60.0)
		for i in 12:
			var l := Vector3(2, -18.4, -39) + Vector3.BACK.rotated(Vector3.UP, i * TAU / 12) * (4.0 + i % 3 * 3.5)
			if not seen_by.call(l): lost += 1; last = [act, l]
		for l: Vector3 in [Vector3(90, 3, -10), Vector3(200, 5, -60), Vector3(2, 20, -120), Vector3(62, 3, -10), Vector3(34, 1.6, -29), Vector3(4, -18.4, 14), Vector3(5, -18.4, -8), Vector3(34, -6.4, 10), Vector3(2, -18.4, -62)]:
			var e: Vector3 = n.transform * l; check(mo.ahead(e, (f.heart() - e).normalized(), 900) == null and mo.threats(e).is_empty(), "岩ごしには、狙わず、向きの印も出ない %s %s" % [act, l])
	eq(lost, 0, "広間の中なら、どこからでも狙える %s" % [last]); mo.list.erase(f); f.free()
	title = "技の跡"; var eye: Vector3 = n.transform * Vector3(2, -15, -39); var way := func() -> float:
		var far := 0.0
		for i in 24: far = maxf(far, p.rocks.reach(eye, (n.basis * Vector3.BACK.rotated(Vector3.UP, .6 + i * (TAU - 1.2) / 23)), 60))
		return far
	for i in 3: p.grand.strike(eye + n.basis * Vector3(i * 4 - 4, 0, 0), 30)
	await until(func(): p.rocks.tick(eye); return p.grand._busy.is_empty(), 60); var h: Breakage.Host = p.grand.hosts.values().filter(func(q): return "パムッカレ" in q.id)[0]
	check(not h.bites.is_empty() and h.bites.all(func(q): return q[1] < 1.3), "壁と床に、浅い跡が残る (%d か所)" % h.bites.size()); check(way.call() < 24, "外へ抜けない (%.1f m)" % way.call())
	g.set_process(true)
