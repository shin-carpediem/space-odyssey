extends "res://tests/magic.gd"
func avg(a: Array) -> float: return a.reduce(func(x, y): return x + y, 0.0) / maxi(a.size(), 1)
func say(s: String) -> void: check(false, "COUNT " + s)
func run() -> void:
	await boot(); g.set_process(false); var p := planet("地球"); seed(5); var E := Planet.Eco
	for light in [false, true]:
		Controls.light = light
		for who in [["草原", [E.GRASS], 0.0], ["森", [E.FOREST], 0.0], ["水辺", [E.SHORE, E.WETLAND], 0.0], ["海", [E.WATER], 0.0], ["空", [], 120.0]]:
			var n := 0; var total := []; var air := []; var near := []; var least := 1e9; var swaps := 0; var alone := []; var kinds := {}; var i := 0
			while n < 6 and i < 60000:
				i += 1; var d := Vector3(sin(i * 1.7), cos(i * .37), sin(i * .91 + 1)).normalized()
				if who[1] and not p.ecotope(d) in who[1] or p.in_city(d, 300) or p.ruin_near(d * p.R, 400): continue
				n += 1; var fa := Fauna.new(); var ax := d.cross(Vector3(.3, .7, .2)).normalized(); var me := func() -> Vector3: return d * (p.R + p.ground(d) + who[2])
				for k in 200: fa.tick(p, me.call(), .05, false)
				var was := {}; for c in fa.list: was[c] = 1
				for k in 400:   # 20 秒、毎秒 5 m で歩く (空は 30 m)
					d = d.rotated(ax, (30.0 if who[2] else 5.0) * .05 / p.R).normalized(); fa.tick(p, me.call(), .05, false)
					for c in fa.list: if not was.has(c): was[c] = 1; swaps += 1; least = minf(least, c.pos.distance_to(me.call()))
					if k % 40 == 0:
						total.append(fa.list.size()); air.append(fa.list.filter(func(c): return c.species.flies()).size()); near.append(fa.list.filter(func(c): return c.pos.distance_to(me.call()) < 100).size())
						for c in fa.list: kinds[c.species.name] = 1
						alone.append(float(fa.list.filter(func(c): return not fa.list.any(func(o): return o != c and o.species == c.species and o.pos.distance_to(c.pos) < 40)).size()) / maxi(fa.list.size(), 1))
				fa.clear()
			say("%s%s: 同時 %.1f / うち飛ぶもの %.1f / 100m以内 %.1f / 種 %d / 仲間が40m以内にいない割合 %.2f / 20秒で入れ替わり %.1f 頭 / 新しく出たいちばん近い隔たり %.0f m (%d か所)" % ["軽い設定 " if light else "", who[0], avg(total), avg(air), avg(near), kinds.size(), avg(alone), swaps / 6.0, least, n])
	Controls.light = false
	for b in ["地球", "火星", "木星", "金星", "水星", "土星", "エウロパ"]:
		var q = null
		for w in g.find_children("*", "", true, false): if w is Planet and w.body.name == b: q = w
		if q: towns(q)
	for w in g.find_children("*", "", true, false): if w is Planet and not w.body.name in ["地球", "火星", "木星", "金星", "水星", "土星", "エウロパ"] and not w.cities.is_empty(): towns(w)
func towns(q: Planet) -> void:
	for c: City in q.cities:
		if c is Town: c.raise(Vector2.ZERO, true)
		var near := []; var mid := []; var quarters := []; var t := 0.0; var kinds := {}; var gap := []
		for pt in [Vector2(17, 60), Vector2(-60, 20), Vector2(80, -70), Vector2(-90, -90)]:
			var at: Vector3 = c.at(pt.x, pt.y).origin; var cam := at + at.normalized() * 1.7
			for k in 900: t += .05; c.animate(cam, t, q.ground, q.dip, [])
			var on: Array = c.people.filter(func(w): return w.node.visible and w.at != Vector2.INF); near.append(on.filter(func(w): return w.node.position.distance_to(cam) < 60).size()); mid.append(on.size())
			var me := c._flat(cam.normalized()); var quad := {}; for w in on: quad[int(floorf((w.at - me).angle() / (TAU / 8)))] = 1
			quarters.append(quad.size()); for w in on: gap.append(on.filter(func(o): return o != w and o.at.distance_to(w.at) < 4).size())
		for w in c.people: kinds[w.species.name] = 1
		say("街 %s %s: 歩く住人 %d / 自転車 %d / 車 %d / 見える 260m以内 %.1f / 60m以内 %.1f / 8方位のうちいる向き %.1f / 4m以内の仲間 %.2f / 種 %d" % [q.body.name, c.title, c.people.size(), c.rides.filter(func(r): return r.who != null).size(), c.rides.filter(func(r): return r.who == null).size(), avg(mid), avg(near), avg(quarters), avg(gap), kinds.size()])
