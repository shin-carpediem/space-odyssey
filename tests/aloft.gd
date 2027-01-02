extends "res://tests/play.gd"
# 武陵源の石柱と、その奥の、浮いた街の別世界 (world/pillars.gd、world/aloft.gd、life/lacquer.gd)。怪物の共通の流れは tests/denizen.gd
const STEP := 1 / 30.0
var p: Planet; var a: Aloft; var h: Lacquer
func run() -> void:
	await boot(); p = planet("地球"); a = p.aloft; var n := a.host; var up := n.position.normalized(); var c := a.well
	title = "石柱"; var list: Array = p.wonders.filter(func(q): return Wonders.kind_of(q) == "石柱林"); eq(list, [n], "地球に一つ"); check(n.mesh.has_meta("closed") and n.mesh.get_surface_count() == 2, "岩と、中の面")
	var tops := 0; for q in 60: var l := Vector3(cos(q * 2.4), 0, sin(q * 2.4)) * sqrt(q / 60.0) * 66; var d := (n.transform * l).normalized(); if p.solid(d) > p.height(d) + 30: tops += 1
	check(tops > 5 and tops < 30, "柱のあいだが空いている (60 か所のうち柱の上は %d)" % tops)
	title = "外から"; await fly_at(p, (c.mouth + c.out * 90).normalized(), 60); await settled(p); await land(p, c.mouth + c.out * 90); await stand(c.mouth + c.out * 60); g.monsters.wait = 1e9; g.monsters.clear()
	check(not a.inside() and p.kept() == p.cities, "外では、街の円も空も今までどおり"); var over := a.transform * Aloft.on(Aloft.TOWN).origin
	check(p.gloom_at(over) == 0 and p.cave_at(over) == null and p.rocks.under(over.normalized(), over.length() + 5) < over.length() - 1000, "裂け目から入らなければ、空には何もない"); check(over.length() - p.R > Loft.TOP * 2, "鳥の届く空より、ずっと上")
	for i in 900: if not a.ready_(): await frames(1)
	check(a.ready_(), "近づくと、裏で読み終える"); check(a._inside.all(func(q): return not q.visible), "読んでも、外では見せない")
	title = "裂け目"; var tri: TriangleMesh = n.mesh.generate_triangle_mesh(); var out := ((n.basis.inverse() * c.out) * Vector3(1, 0, 1)).normalized(); var clear := 0
	for x: float in [-.9, 0, .9]: var from := out * 20 + out.cross(Vector3.UP) * x + Vector3.UP * 1.9; var hit := tri.intersect_ray(from, -out); clear += int(not hit.is_empty() and Vector2(hit.position.x, hit.position.z).dot(Vector2(out.x, out.z)) < -4)
	eq(clear, 3, "人の幅で、奥まで通れる"); var lofty := range(1300).filter(func(i): var at := c.along(i * .01); return p.wade(at.normalized(), at.length() + 1) + p.R > at.length() + 1); check(lofty.is_empty(), "天井の合わせ目の真下でも、床に立つ %s" % [lofty.slice(0, 5)]); check(p.gloom_at(n.position + up * 2) > .8 and p.gloom_at(c.mouth + c.out * 6) == 0, "中だけが暗い")
	title = "昇る"; await _go_in(); var low := g.walker.pos - p.position; for i in 900: if a._t < 0: await frames(1)
	check(a._t >= 0, "石に立つと、動きだす"); var slow := 0.0; var was := _l().y
	for i in 1500:
		if a._t < 0: break
		await frames(1); var y := _l().y; if absf(y - was) < 20: slow = maxf(slow, y - was)
		was = y
	check(a._t < 0 and a.inside() and absf(_l().y - Aloft.TOP) < .5 and g.walker.grounded, "上の足場に着く (%s)" % _l()); check(slow < 1, "石は、一コマに %.2f m より速くは動かない" % slow); check(g.walker.pos.distance_to(p.position + low) > 3000, "ほんとうは、ずっと上の空")
	check(g.cam.far < 2000 and a._inside.all(func(q): return q.visible), "別の空が見える"); await secs(3); check(a._t < 0, "着いた石は、いちど離れるまで動かない"); eq(p.kept(), [a.town] as Array[City], "円で守るのは、ここの街だけ")
	title = "渡る"; var bad := []
	for q: Array in preload("res://world/aloft_bake.gd").steps() + [[Aloft.TOWN + Vector3(0, 0, 36)], [Aloft.TOWN + Vector3(-60, 9, 30)], [Aloft.FIELD + Vector3(-20, 0, 20)], [Vector3(12, Aloft.TOP, 0)]]: var at := a.transform * Aloft.on(q[0]).origin; var on := p.rocks.under(at.normalized(), at.length() + 1); if absf(on - at.length()) > .5: bad.append([q[0], on - at.length()])
	check(bad.is_empty(), "どの石にも床にも立てる %s" % [bad])
	title = "橋"; var lanes := preload("res://world/aloft_bake.gd").roads(); eq(lanes.size(), 15, "街へ八つ、怪物の足場へ七つ"); var missed := []; var fell := 0; var held := 0; var stall := 0
	var spot := func(line: Array, s: float, off: float) -> Vector3:   # 橋の始まりから s 枚目、まん中から off m 横
		var k := clampi(floori(s), 0, line.size() - 2); var way: Vector3 = line[k + 1] - line[k]; return a.transform * ((line[k] as Vector3) + way * clampf(s - k, -1, 2) + way.cross(Vector3.UP).normalized() * off)
	for run_: bool in [false, true]: for lane: Array in [[0.0, 0.0], [1.8, 1.8], [-1.8, -1.8], [-1.8, 1.8], [1.8, -1.8]]: for back in 2: for road: Array in [lanes.slice(0, 8), lanes.slice(8)]:   # まん中、両端、斜めに。行きも帰りも、歩きと走りだけで
		var marks := []; for line: Array in road:
			if marks: marks.append(a.transform * ((road[road.find(line) - 1][-1] + line[0]) / 2))   # 石のまん中あたりを通って、次の橋へ
			for s in line.size(): marks.append(spot.call(line, float(s), lerpf(lane[0], lane[1], s / (line.size() - 1.0))))
		marks.push_front(a.transform * Aloft.on(Vector3(0, Aloft.TOP, 0)).origin); if road != lanes.slice(0, 8): marks.append(a.transform * Aloft.on(Aloft.FIELD).origin)   # 街では、橋の終わりまで。その先は tests/indoors_sky.gd
		if back: marks.reverse()
		var w := Walker.new(); w.place(p.position + marks[0], a.basis.z); w.grounded = true; var t := 0; var late := 0
		for to: Vector3 in marks.slice(1):
			late = 0
			while late < 900:
				var me := w.pos - p.position; var u := me.normalized(); var left := (to - me).slide(u); if left.length() < .6: break
				w.facing = left.normalized(); var then := w.pos; w.step(p, Vector2.ZERO, Vector2(0, 1), run_, STEP); held += int(w.grip != Vector3.ZERO); stall += int(then.distance_to(w.pos) < .01); fell += int(not w.grounded); late += 1; t += 1
				if (to - me).dot(u) > 6: late = 900
			if late >= 900: missed.append([run_, lane, back, (a.transform.affine_inverse() * (w.pos - p.position)).snappedf(.1)]); break
	check(missed.is_empty(), "歩きでも走りでも、街と怪物の足場へ行って、昇る石へ戻れる %s" % [missed]); check(held < 10 and stall == 0 and fell < 10, "板のすきまで、手をかけず、止まらず、足が離れない (手 %d、止まる %d、宙 %d コマ)" % [held, stall, fell])   # 昇る石の縁の細いすきまを、一コマでまたぐ分は許す
	title = "落ちる"; _put(Vector3(14, Aloft.TOP, 0)); await secs(1.2); var stood := _l(); _put(Vector3(40, Aloft.TOP - 2, 20)); a._spot = stood; a._seen = stood; g.walker.grounded = false; var deep := 0.0; var back := -1.0; var sec := 0.0
	while sec < 12 and back < 0: await frames(1); sec += 1 / 60.0; deep = minf(deep, _l().y - Aloft.TOP); if g.walker.grounded: back = sec
	check(back > 0 and back < 7 and _l().distance_to(stood) < 1.5, "風に受けられて、立っていた所へ %.1f 秒で戻る (%s)" % [back, _l()]); check(deep < -10 and deep > -45, "落ちたのは %.0f m" % -deep)
	title = "街"; _put(Aloft.TOWN + Vector3(0, .2, 12)); await secs(.5); check(g.magic.hushed(), "街の中では、技が使えない"); _put(Vector3(10, Aloft.TOP, -10)); await secs(.5); check(not g.magic.hushed(), "街の外では使える")
	var far := a.transform * Aloft.on(Aloft.FIELD).origin; check(a.town.distance(far.normalized()) > Aloft.SPAN + Aloft.WIDE * .5, "怪物の足場は、守りの円の外"); check(not g.near.kept().any(func(q): return q.holds(far)) and p.shut(far) and g.magic.nook.cave == a.sky and g.magic.shelf().size() == 3, "そこでは、閉じた場所の三つの技が使える")
	title = "矢印"; var o: Pointer = g.hud.pointer; _put(Aloft.FIELD + Vector3(0, .2, 26)); g.walker.place(g.walker.pos, a.basis.z); await secs(2); eq(o.seek(g)[0], Pointer.Goal.BEAST, "足場では、怪物を指す"); check(o.lit > .9, "背中を向ければ、出る")
	g.walker.place(g.walker.pos, -a.basis.z); g.walker.pitch = .5; await secs(2); check(o.lit < .05, "正面に見えれば、消える"); g.walker.pitch = 0
	check(Resume.pack(g).walk and Resume._spot(Resume.pack(g), "at").distance_to(a.outside()) < 1, "中で開き直されたら、裂け目の前から"); g.call_bird(); check(not Bird.open(g.near, g.walker.pos - p.position) and g.mode == g.Mode.WALK, "鳥は呼べない")
	await _foe()
	title = "降りる"; _put(Vector3(12, Aloft.TOP, 0)); await secs(.4); _put(Vector3(1, Aloft.TOP, 0)); for i in 1800: if a.inside() or a._t >= 0 or i < 200: await frames(1)
	check(not a.inside() and a._t < 0 and g.cam.far > 1e5, "同じ石で、地上へ戻れる"); check(g.walker.pos.distance_to(p.position + low) < 8, "裂け目の中に立つ"); await secs(1); check(p.kept() == p.cities and a._inside.all(func(q): return not q.visible), "外へ出れば、別世界は消える")
	title = "地図から"; a._show(g, true); _put(Vector3(10, Aloft.TOP, 0)); await secs(.3); check(a.inside(), "別世界の中"); g.travel.go(p, Travel.cave(p, c)); await until(func(): return g.mode == g.Mode.WALK, 20); await frames(3)
	check(not a.inside() and g.cam.far > 1e5 and a._inside.all(func(q): return not q.visible), "中からも、地図で出られる"); var gate := c.mouth - (g.walker.pos - p.position); print("隔たり測り ずれ %.2f rad 名 %s 立つ案 %s いま %s" % [g.walker.facing.angle_to(gate.slide(g.walker.pos.normalized())), c.node.get_meta("name"), Travel.cave(p, c), [g.walker.pos - p.position, g.walker.facing]]); check(gate.length() < 45 and g.walker.facing.angle_to(gate.slide(g.walker.pos.normalized())) < .5, "裂け目の正面に立つ (%.0f m)" % gate.length())
	title = "放す"; await stand(c.mouth + c.out * 480); for i in 200: if a._res: await frames(1)
	check(a._res == null and a._rocks.is_empty() and a.get_children().all(func(q): return q is SubViewport), "離れると、形も、立つ面も放す")
	title = "技の跡"; var count: int = n.mesh.surface_get_array_len(0); p.grand.strike(n.position + up * 60 + n.basis.x * 14, 9)
	for i in 1800: if n.mesh.surface_get_array_len(0) == count and n.mesh.get_surface_count() == 2: await frames(1)   # 欠けた形は裏の糸で作る
	check(n.mesh.surface_get_array_len(0) != count or n.mesh.get_surface_count() > 2, "技で一部だけ欠ける"); var d := (n.position + n.basis.x * 2).normalized(); check(p.solid(d) > p.height(d) + 90, "柱は立ったまま")

func _l() -> Vector3: return a._local(g.walker.pos - p.position)
func _put(l: Vector3) -> void: g.walker.place(p.position + a.transform * Aloft.on(l).origin, a.basis.z); g.walker.grounded = true; a._spot = l; a._seen = l; a._fell = -1; a._armed = true; a._still = 0
func _go_in() -> void: var at := a.host.position + a.host.position.normalized() * Pillars.FLOOR - a.well.out * 2; await stand(at); g.walker.place(p.position + at, -a.well.out)

func _foe() -> void:
	title = "怪物"; var mo := g.monsters; var found := mo.list.filter(func(q): return q is Lacquer); eq(found.size(), 1, "足場に一体だけいる"); h = found[0]; check(h.asleep, "静かにしている"); g.set_process(false)
	var at := func(x: float, z: float) -> Vector3: return a.transform * (Aloft.on(Aloft.FIELD) * Vector3(x, 0, z))
	check(h.home.distance_to(at.call(0, 0)) < 1 and h.wide >= Aloft.WIDE, "足場の真ん中を受け持つ")
	var go := func(me: Vector3, sec: float) -> void: for i in int(sec / STEP): mo.tick(p, me, STEP)
	go.call(at.call(0, 40), 2); check(h.asleep, "縁に立っただけでは、動かない"); h.wake(); var acts := {}; var first := -1.0; var sec := 0.0; g.walker.vel = Vector3.ZERO
	while first < 0 and sec < 20: mo.tick(p, at.call(0, 30), STEP); sec += STEP; acts[h.act] = true; if h.act == "strike": first = sec
	check(first > h.wake_sec + 3, "攻めるまで、%.1f 秒ある" % first)
	title = "攻め"
	for kind: String in ["sweep", "spin"]:
		var still := 0; var dodged := 0; var tries := 16
		for k in tries: var me: Vector3 = at.call(sin(k * 2.4) * (6 + k % 4 * 3.5), cos(k * 2.4) * (6 + k % 4 * 3.5)); still += int(_round(kind, me, false)); dodged += int(not _round(kind, me, true))
		check(still == tries and dodged == tries, "%s: 立ち止まると %d 回当たり、歩けば %d 回よけられる (%d 回ずつ)" % [kind, still, dodged, tries])
	title = "光の帯"; var edge := 0; var late := 0
	for k in 12:
		var me: Vector3 = at.call(sin(k * 2.4) * 30, cos(k * 2.4) * 30); h._do(""); h._me = h.into * me; h.turn = 0; h._do("warn"); var side := h._side() * h._way2; var l := h.into * me
		for i in int((h.warn_sec + h.strike_sec) / STEP):
			if h.act == "strike" and h.t > Lacquer.WAIT: l += side * 7 * STEP   # 帯が動きだしてから、進む側へ歩きだす
			mo.tick(p, h.back * l, STEP)
		late += int(not h._done); h._do("strike"); h.t = Lacquer.WAIT + Lacquer.SWEEP * .5; var push := h.into.basis * h.reach(h.back * (h._way() * 39)); edge += int(push.length() > 1 and push.dot(h._way()) < 0)
	check(late == 12, "動きだしてからでも、歩けば追いつかれない (%d 回)" % late); check(edge == 12, "足場の外へは押さない"); check(h._way2 * h._way2 == 1, "進む側は、前ぶれの間に決まっている")
	title = "傷"; h._do(""); h.stage = 0; h.hp = h.row[5]; var me: Vector3 = at.call(0, 30); var folds := [h.creases.length()]
	for k in 2: mo.hit_near(h.heart(), 30, 1e6, 60 + k); go.call(me, 1); folds.append(h.creases.length())
	check(folds[1] > folds[0] + 1 and folds[2] > folds[1] + .5, "傷むほど、折り目が増える %s" % [folds]); mo.hit_near(h.heart(), 30, 1e6, 70); eq(h.stage, 3); go.call(me, 8); check(h.fold < .05 and float(h._m.get_shader_parameter("peel")) > .9, "最期は、一枚に開ききって、朱がはがれる"); go.call(me, 6); check(not mo.list.has(h), "消える")
	check(g.hud.pointer.seek(g)[0] != Pointer.Goal.BEAST, "倒せば、矢印は指さない"); await frames(2); check((a.arena_skin().get_shader_parameter("ring") as Vector4) == Vector4.ZERO, "床の印を残さない"); g.set_process(true); g.walker.vel = Vector3.ZERO
# 予兆から攻めの終わりまで。walk なら、印を見て、いちばん近い外へ歩く。押されたら真
func _round(kind: String, me: Vector3, walk: bool) -> bool:
	h.asleep = false; h._do(""); h._me = h.into * me; h.turn = 1 if kind == "spin" else 0; h._do("warn"); g.walker.vel = Vector3.ZERO; var l := h.into * me; l.y = 0
	if h.move != kind: return not walk
	for i in int((h.warn_sec + h.strike_sec) / STEP):
		if walk and i > 12:
			var way := h._side() if kind == "sweep" else l.normalized(); var off := l.dot(way); if kind == "sweep" and off < 0: way = -way; off = -off
			if off < (Lacquer.ZONE + 1 if kind == "sweep" else Lacquer.OUT + 2): l += way * 7 * STEP
		g.monsters.tick(p, h.back * l, STEP); if h._done: return true
	return false
