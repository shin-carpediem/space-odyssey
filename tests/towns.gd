extends "res://tests/play.gd"
# 地球以外の星の街: 減らしたあとも、残る街・扉・遺構の番号がずれず、街のなくなった所に立てること。水晶の星 (Body.gem)
var gems := []

func run() -> void:
	title = "街の数"
	var solar := Galaxy.bodies()
	for b in solar:
		if not b.landable(): continue
		var p := made(b); var want: int = 6 if b.map else Themes.TOWNS.get(b.theme, 0)
		check(p.cities.size() <= want and (p.cities.size() == want or p.lots.size() < want), "%s の街 %d" % [b.name, p.cities.size()])
		check(range(p.cities.size()).all(func(i): return p.cities[i] == p.lots[i] and p.cities[i].title == (Planet.EARTH_CITIES[p.cities[i].no][0] if b.map else Themes.city_name(b.theme, i, 1)) and (b.map or p.cities[i].no == i)), b.name + ": 残る街の番号と名は、減らす前と同じ")
		if b.map: fields(p); hem(p); away(p); continue
		check(p.doors.size() % 2 == 0 and p.doors.size() > 20 and p.doors.all(func(d): var up: Vector3 = d.basis.y; return absf(d.position.length() - p.R - p.height(up)) < .05 and p.height(up) >= p.sea + 8 and p.push_out(d.position + d.basis.z * 4.5, .6) == d.position + d.basis.z * 4.5), b.name + ": 扉は陸の地面に立ち、前がふさがれない")
		var bad := 0   # 建たない敷地には、ならした跡も当たりも残らない
		for c in p.lots.slice(p.cities.size()):
			for q in 9: var at: Vector3 = c.at(cos(q * .7) * q * 20, sin(q * .7) * q * 20).origin.normalized(); bad += int(p.in_city(at) or not is_equal_approx(p.natural_height(at), Gem.land(p, at) if b.gem else p._raw_height(at)) and p._sites.all(func(s): return s.origin.distance_to(at * p.R) > 200) and p.cities.all(func(o): return o.distance(at) > o.radius + 180))
		check(bad == 0, "%s: 街の建たない敷地は、元の野山に戻る (外れ %d)" % [b.name, bad])
		if b.gem: gems.append(b)
		elif Marvels.KINDS.has(b.theme): marvels(p)
		p.build_cities(); var ends := {}   # 街の扉は、どれも行き先がある。街が一つきりでも
		for c in p.cities:
			for i in c.gates.size():
				var from: Vector3 = c.at(c.gates[i].x, c.gates[i].y).origin; var to := p.gate_near(from); var ok: bool = not to.is_empty() and to[0] != c and to[1].distance_to(from) > 300
				if ok: ends[to[1]] = true; var d: Vector3 = to[1].normalized(); ok = p.height(d) > p.sea and p.push_out(d * (p.R + p.height(d)), .5).distance_to(d * (p.R + p.height(d))) < .05
				check(ok, "%s %s の扉 %d は、同じ星の別の所へ通じる" % [b.name, c.title, i])
			check(c.gates.size() == 4)
			wide(p, c)
		if p.cities.size() == 1: eq(ends.size(), 4, b.name + ": 扉ごとに行き先が違う")
		away(p)
	eq(solar.filter(func(b): return b.landable()).map(func(b): return [b.name, Planet.STANDING.size() if b.map else Themes.TOWNS.get(b.theme, 0)]), [["水星", 1], ["金星", 1], ["地球", 6], ["月", 1], ["火星", 2], ["エウロパ", 0], ["ガニメデ", 1], ["トリトン", 2]], "星ごとの街の数")
	title = "水晶の星"
	check(not gems.is_empty(), "太陽系に水晶の星がある")
	for b in gems: crystal(b)
	await old_save()
	kept()

# 地球の、街をなくした敷地: ならした跡が残らず、もとの野山に木と岩が生え、扉は戻った地面に立つ
func fields(p: Planet) -> void:
	var bad := 0; var most := 0.0
	for c in p.lots.slice(p.cities.size()):
		for q in 40:
			var at: Vector3 = c.at(cos(q * 2.4) * q * 7, sin(q * 2.4) * q * 7).origin.normalized(); if p._held.any(func(h): return at.distance_to(Vector3(h.x, h.y, h.z)) * p.R < h.w + 60): continue
			bad += int(p.in_city(at) or absf(p.natural_height(at) + p._gully(at) + (Falls.dug(p, at, p.worn(at)) if p.pools else 0.0) - p._raw_height(at)) > .01); most = maxf(most, absf(p.natural_height(at) - c.h))
	check(bad == 0 and most > 5, "街の建たない敷地は、元の野山に戻る (外れ %d、ならした面との差は %.0f m まで)" % [bad, most])
	check(p.doors.all(func(d): var up: Vector3 = d.position.normalized(); return absf(d.position.length() - p.R - p.natural_height(up)) < .05 and p.natural_height(up) >= p.sea + 2), "扉は地面に立つ"); check(p._held.size() > 3, "跡地のそばに、自然遺産と扉がある %d" % p._held.size())
	for n in p.ruins + p.wonders:   # 足もとの地面は、街をなくす前と同じ
		var r: float = n.get_meta("r", 105.0); var up: Vector3 = n.position.normalized(); var side := up.cross(Vector3(.3, .8, .5)).normalized()
		check(range(24).all(func(q): return p._untrod((up + side.rotated(up, q * 2.4) * r * (q / 24.0) / p.R).normalized()) == 0), "遺構と自然遺産の足もとは、変わらない %s" % n.get_meta("name", "遺構"))
	var grown := 0; var deep: int = p.max_depth - 2; var n := 1 << deep   # 敷地の中の区画に、木か岩が立つ
	for lot in p.lots.slice(p.cities.size()):
		for f in 6:
			for a in n: for b in n:
				if Planet.face_dir(f, (a + .5) * 2.0 / n - 1, (b + .5) * 2.0 / n - 1).distance_to(lot.center) * p.R > lot.radius * .5: continue
				var made_ := p._build(Vector4i(f, deep, a, b)); for t: Transform3D in made_.get("tree", []) + made_.get("rock", []): grown += int(lot.covers(t.origin.normalized()) and t.basis.x.length() > .01)
	check(grown > 60, "跡地に木と岩が立つ (%d)" % grown)

# 地球の街の縁: 家も街灯も並木も守りの円の中の、平らな台に立つ。円は街並みの広がりに合い、道と畑は円の外の野まで続く
func hem(p: Planet) -> void:
	p.build_cities()
	for c in p.cities:
		var out := c.buildings.filter(func(b): return Vector2(b.x, b.z).length() + b.radius > c.span()).size() + c.things.filter(func(f): return not c.covers(f.pos().normalized())).size()
		var hang := c.things.filter(func(f): return absf(p.natural_height(f.pos().normalized()) - c.h) > .05).size(); var far: float = c.buildings.map(func(b): return Vector2(b.x, b.z).length() + b.radius).max()
		check(out == 0 and hang == 0 and c.span() - far < 20 and c.span() < c.radius, "%s: 街の物は、みな円の中の平らな台に立つ (円 %.0f m、敷地 %.0f m、はみ出し %d、傾き %d)" % [c.title, c.span(), c.radius, out, hang])
		var rim := range(72).map(func(i): return c.brink(c.at(cos(i * TAU / 72) * 100, sin(i * TAU / 72) * 100).origin.normalized())); check(rim.max() - rim.min() > 18 and c.skirt > c.span() + 60, "%s: 台の縁は円くなく、道と畑は円の外へ続く (%.0f〜%.0f m、すそ %.0f m)" % [c.title, rim.min(), rim.max(), c.skirt])
		check(range(48).all(func(i): var d: Vector3 = c.at(cos(i * TAU / 48) * c.span() * 1.0, sin(i * TAU / 48) * c.span()).origin.normalized(); return c.R + c.h + c.sill(d) >= p.R + p.natural_height(d) - .3), c.title + ": 円のすそは、縁の地面に沿う")

# 星の姿と、置いた物の場所の指紋: 性質・地形・遺構・扉・水晶の柱。ほかの星をなくしても、足しても、変わらない。わざと変えたときは、出た値に書きかえる
const KEPT := {"水星": "e194a42662cd5e2f226b7177cbb09cd2", "金星": "35e1b2bb1f449f23f52a0209f29f540f", "地球": "c11463df3c252f4fd9a08327b4c51e82", "月": "c1301dc3a1e737d90b2a610f26d6f906", "火星": "4ba89801b20aa3c81b807413fa206d08", "エウロパ": "a5fb3a57aeb580a06cee88a0a14bfcb8", "ガニメデ": "fe84ef0cb90666c59299d51286be9ee9", "トリトン": "8dc0c49ed0f7986338f3dc02073395a7"}
func kept() -> void:
	title = "残した星"
	for b in Galaxy.bodies().filter(func(q): return q.landable()):
		var p := made(b); var got := mark(p); check(KEPT.get(b.name) == got, "%s は、星を減らす前と同じ (%s)" % [b.name, got]); away(p)

static func mark(p: Planet) -> String:
	var b := p.body; var gem := b.theme == "crystal"   # エウロパは、一地方だけを作り替えた。空の色と、その地方の高さは問わない
	var it := [b.name, b.index, b.type, b.theme, "%.0v" % b.pos, roundi(b.R), b.seed, b.sea, b.cols, b.water, b.ring, b.tree, b.leaf] + ([] if gem else [b.atmo, b.clouds])
	for n in p.ruins + p.doors: it.append("%.3v" % n.position.normalized())
	if gem: for q in p.gem.pillars.filter(func(q): return q.foot.normalized().dot(Gem.CROWN) < .5): it.append(["%.0v" % q.foot, q.form, roundi(q.h)])
	elif not b.map: for i in 400:   # 地球の地形は、名所の手入れでよく変わるので問わない。置いた物の場所だけを見る
		var y := 1.0 - (i + .5) / 200.0; var a := i * 2.399963; it.append("%.1f" % p.height(Vector3(cos(a) * sqrt(1 - y * y), y, sin(a) * sqrt(1 - y * y))))
	return str(it).md5_text()

func made(b: Body) -> Planet:
	var p := Planet.new(); root.add_child(p); p.setup(b, 1); return p
# 先に木から外す。街が敷地を測る裏の糸は、外す時に待つ。測っている最中の星は、free が断られて残る
func away(p: Planet) -> void: root.remove_child(p); p.free()

# 広い街: 道も遺構も野の扉もふさがず、外れまで建物と住人があり、目印がいちばん高い
func wide(p: Planet, c: Town) -> void:
	var name := "%s %s" % [p.body.name, c.title]; var N: Array = c.map.n; var E: Array = c.map.e; var walls := 0; var on_road := 0; var steps := 0; var lost := 0
	for i in range(0, E.size(), 3):
		var a := Vector2(N[E[i] * 2], N[E[i] * 2 + 1]); var b := Vector2(N[E[i + 1] * 2], N[E[i + 1] * 2 + 1]); var n := int(a.distance_to(b) / 8) + 1
		for k in n:
			var q := a.lerp(b, k / float(n)); if not c.open(q.x, q.y): lost += 1; continue
			var at := c.at(q.x, q.y).origin; steps += 1; on_road += int(p.push_out(at, .5).distance_to(at) > .3)
	eq(lost, 0, name + ": 道は、丘や水に突き当たって消えない")
	var deg := {}; for i in E.size(): if i % 3 < 2: deg[E[i]] = deg.get(E[i], 0) + 1
	var bare := deg.keys().filter(func(k): return deg[k] == 1 and not c.buildings.any(func(b): return Vector2(b.x - N[k * 2], b.z - N[k * 2 + 1]).length() < 16)); check(bare.is_empty(), "%s: 道の行き止まりには、家か大きな物が立つ %s" % [name, bare.map(func(k): return [N[k * 2], N[k * 2 + 1]])])
	var hang := c.things.filter(func(f): return f.building and f.building != c.buildings[0] and range(8).any(func(i): return c.R + c.h + c.rise(f.building.x + cos(i * PI / 4) * f.building.radius * .7, f.building.z + sin(i * PI / 4) * f.building.radius * .7) < f.at.origin.length() - Town.PLINTH * f.at.basis.y.length() - .5)).size(); check(hang < 3, "%s: 斜面の家の石積みは、低い側でも地面に届く (浮く %d)" % [name, hang])
	if p.body.theme == "future":   # 浮く塔: 下は歩いて通れ、岩と塔そのものには当たる
		var up_ := c.buildings.filter(func(b): return b.under > 8 and b.radius > b.foot + 2); var wrong := 0
		for b in up_:
			var side := c.at(b.x + b.foot + 1, b.z, b.y - c.rise(b.x + b.foot + 1, b.z) + 1).origin; var foot := c.at(b.x + 1, b.z, b.y - c.rise(b.x + 1, b.z) + 1).origin; var body := c.at(b.x + 1, b.z, b.y - c.rise(b.x + 1, b.z) + b.under + 4).origin
			wrong += int(Vector2(c._flat(c.push_out(side, .3).normalized())).distance_to(Vector2(b.x, b.z)) > b.radius - .5 and c.bins.get(Vector2i(floori((b.x + b.foot + 1) / Town.BIN), floori(b.z / Town.BIN)), []).size() < 2) + int(c.push_out(foot, .3).distance_to(foot) < .5) + int(c.push_out(body, .3).distance_to(body) < 2)
		var jamb := 0; var shut := 0   # 口の両脇の岩には当たり、口の中へは入れる。押し出された先は、もう押されない
		for b in up_.filter(func(b): return b.fit > .6):
			var front: Vector2 = Vector2(b.x, b.z) + b.mouth * (b.foot * .933 + 2.5 * b.fit); var rock: Vector2 = front + b.mouth.orthogonal() * 2 * b.fit; var hit: Array = [front, rock].map(func(q): return c.at(q.x, q.y).origin)
			shut += int(c.push_out(hit[0], .3).distance_to(hit[0]) > .01); var to := c.push_out(hit[1], .3); jamb += int(to.distance_to(hit[1]) < .1 or c.push_out(to, .3).distance_to(to) > .05)
		var ats := {}; for f in c.things: ats[f.id] = f.at   # 岩の口は、床が地面より浮かず、裾の岩が低い側まで届き、奥の地面も口をふさがない
		var hung := 0; var short := 0; var buried := 0; var worst := 0.0
		for b in c.buildings.filter(func(b): return b.foot > 0):
			var t: Transform3D = ats[b.id]; var z: float = b.foot * .933 / b.fit + 4; var gap := func(lx: float, lz: float) -> float: var w: Vector3 = t * Vector3(lx, 0, lz); return t.origin.length() - p.R - p.natural_height(w.normalized())
			var step: float = maxf(gap.call(0, z), gap.call(0, z + 1)); worst = maxf(worst, step); hung += int(step > .6); short += int(range(-3, 4).any(func(i): return gap.call(i, z) > 4 * t.basis.y.length())); buried += int(2.95 * t.basis.y.length() + gap.call(0, z - 3) < 1.3)
		check(hung + short + buried == 0, "%s: どの岩の口も、地面から歩いて入れる (床が浮く %d、裾の岩が届かない %d、土に埋まる %d、いちばん大きな段差 %.2f m)" % [name, hung, short, buried, worst])
		check(jamb < up_.size() * .03 and shut < up_.size() * .03, "%s: 岩の口に入れて、脇の岩には当たる (抜ける %d、ふさがる %d / %d)" % [name, jamb, shut, up_.size()])
		check(up_.size() > 60 and wrong == 0, "%s: 浮く塔 %d の下は歩いて通れ、岩と塔には当たる (外れ %d)" % [name, up_.size(), wrong]); check(c.porches.size() > 60, "%s: 岩の口に、住人の道筋が通る (%d)" % [name, c.porches.size()])
	check(steps > 500 and on_road < steps * .01, "%s: 道は歩いて通れる (%d か所のうち、ふさがる %d)" % [name, steps, on_road])
	for r in p.ruins: for z in range(40, 125, 5): var at: Vector3 = r.transform * Vector3(0, 0, z); walls += int(c.push_out(at, .6).distance_to(at) > .01)
	for d in p.doors: var at := d.position + d.basis.z * 4.5; walls += int(c.push_out(at, .6).distance_to(at) > .01)
	eq(walls, 0, name + ": 遺構の参道も、野の扉の前も、建物でふさがない")
	var far := c.buildings.filter(func(b): return Vector2(b.x, b.z).length() > c.wide * .6); var tops := c.buildings.map(func(b): return b.top); tops.sort()
	check(c.wide >= 300 and far.size() > maxi(c.buildings.size() / 16, 20) and c.buildings[0].top >= tops[-2], "%s: 半径 %d、建物 %d (外れに %d)。中心の目印 %d m がいちばん高い" % [name, c.wide, c.buildings.size(), far.size(), c.buildings[0].top])
	check(c.buildings.all(func(b): return b.id.begins_with("w:")) and c.people.size() >= 40 and (c.vehicles.size() > 0 or p.body.theme == "ancient") and c.routes.size() >= 20, "%s: 前の記録の建物と鍵が重ならず、住人 %d と乗り物 %d が道筋 %d を行く" % [name, c.people.size(), c.vehicles.size(), c.routes.size()])

# 街のない野に立つ異物: 街・遺構・扉に重ならず、足もとは平らで、互いに離れている
func marvels(p: Planet) -> void:
	var w := p.wonders; check(w.size() == Marvels.COUNT, "%s に異物が %d" % [p.body.name, w.size()])
	for n in w:   # 目の前と空からは見え、地平の下のものは描かない
		var up := n.position.normalized(); var side := up.cross(Vector3(.3, .8, .5)).normalized()
		Marvels.look(p, n.position + side * 120); check(n.visible and w.all(func(q): return q == n or not q.visible), "%s の%s: 足もとからは、それだけを描く" % [p.body.name, n.get_meta("name")])
		Marvels.look(p, (up + side * .45).normalized() * (p.R + 700)); check(n.visible, "空からは、離れていても見える")
		Marvels.look(p, -up * (p.R + 300)); check(not n.visible, "星の裏側からは描かない")
	for n in w:
		var d := n.position.normalized(); var r: float = n.get_meta("r")
		check(not p.in_city(d, r + 100) and not p.ruin_near(n.position, r + 100) and p.doors.all(func(q): return q.position.distance_to(n.position) > r + 20) and n.position.length() > p.R + p.sea + 5, "%s の%sは、街・遺構・扉・海から離れて立つ" % [p.body.name, n.get_meta("name")])
		var feet := range(48).map(func(q): var at: Vector3 = (n.transform * (Vector3.RIGHT.rotated(Vector3.UP, q * TAU / 16) * r * (.3 + .29 * (q / 16)))).normalized(); return (n.transform.affine_inverse() * (at * (p.R + p.natural_height(at)))).y)
		check(feet.min() > (-13.0 if Marvels.KINDS[p.body.theme][4] else -30.0) and feet.max() < 30, "%s の%sの足もとは、出来上がった地面に合う (%.1f〜%.1f m)" % [p.body.name, n.get_meta("name"), feet.min(), feet.max()])
		check(w.all(func(q): return q == n or q.position.normalized().angle_to(d) > .8), "%s の%sは、互いに離れている" % [p.body.name, n.get_meta("name")])

func crystal(b: Body) -> void:
	var p := made(b)
	check(p.cities.is_empty() and p.gem.pillars.size() > 200, "街がなく、大きな柱が立つ")
	check(p.ruins.size() >= 3 and p.ruins.all(func(n): return range(30).all(func(i): var at: Vector3 = n.transform * Vector3(0, 0, 150 - i * 5); at = at.normalized() * (p.R + p.wade(at.normalized())); return p.push_out(at, .6).distance_to(at) < .01)), "遺構へは、参道から中心まで、何にも当たらずに歩ける")
	var stuck := 0; var under := 0
	for i in p.gem.pillars.size():   # どの柱のそばからでも、押し出された先はもう押されない
		var q: Gem.Pillar = p.gem.pillars[i]; var t := q.foot.normalized().cross(Vector3(.3, .8, .5)).normalized()
		for k in 6:
			var d := (q.foot + t.rotated(q.foot.normalized(), k * 1.05) * q.w * (k % 3) * .5).normalized(); var at := d * (p.R + p.wade(d)); var to := p.push_out(at, .6)
			stuck += int(p.push_out(to, .6).distance_to(to) > .01); under += int(to.length() < at.length() - .1)
	check(stuck == 0 and under == 0, "柱の束に挟まれない (挟まる %d, 沈む %d)" % [stuck, under])
	var core := Gem.CROWN; var side := core.cross(Vector3.UP).normalized(); var last := 0.0; var jump := 0.0   # 峰の土地へは、線で切れずに移る
	for i in 2000: var w := Gem.bloom(core.rotated(side, 1.2 * (1 - i / 1999.0))); jump = maxf(jump, absf(w - last)); last = w
	check(last == 1 and Gem.bloom(-core) == 0 and jump < .02, "峰の土地は、少しずつ始まる (%.1f m ごとに最大 %.3f)" % [1.2 * p.R / 1999, jump])
	var tall := func(from: float, to: float) -> float: var l: Array = p.gem.pillars.filter(func(q): var c: float = q.foot.normalized().dot(core); return c > from and c <= to).map(func(q): return q.h); return l.max()
	check(tall.call(Gem.FULL, 1.1) > tall.call(-1.0, Gem.FROM - .1) * 1.5, "いちばん高い峰は、低い大地の柱よりずっと高い")
	var hides := Shattered.lane((-b.pos).normalized()); var jove: Vector3 = (Galaxy.bodies()[5].pos - b.pos).normalized(); check(hides[0].dot(core) > .3 and jove.dot(core) < -.1, "峰の土地の空には砕けた月があり、木星は地平の下")
	var shelf := []; var step := 2.0 / (1 << p.max_depth - 2); for k in 6: for i in 4: shelf += Gem.ledges(p, Vector4i(k, p.max_depth - 2, i, i), -1 + i * step, -1 + i * step, step)
	check(shelf.size() > 5 and shelf.all(func(x): return absf(x.origin.length() - p.R - p.height(x.origin.normalized())) < 3 and x.origin.length() > p.R + p.sea + 5), "割れた棚は、陸の地面から突き出る (%d)" % shelf.size())
	var hold := Node3D.new(); var key := Vector4i(9, 9, 9, 9); p.gem.shelve(p, key, shelf, p.ledge_mesh, hold); var through := 0; var caught := 0; var held: Array = p.gem.shelves[key]
	for x in held:   # 棚は通り抜けられず、押し出された先はもう押されない
		var d: Vector3 = x.foot.normalized(); var at: Vector3 = d * (p.R + p.wade(d)); var to := p.push_out(at, .6); through += int(to.distance_to(at) < 1); caught += int(p.push_out(to, .6).distance_to(to) > .01)
	check(held.size() > 0 and through == 0 and caught == 0, "割れた棚は、通り抜けられず、挟まれもしない (棚 %d, 抜ける %d, 挟まる %d)" % [held.size(), through, caught])
	check(shelf.all(func(x): return Gem.rooted(p, x)), "棚の根は、斜面の低い側でも地面の中")
	var off := 0; var walker := Walker.new()
	for x in held:   # 上から降りれば棚の上に立ち、足もとは地面より高い
		var d: Vector3 = (x.foot + x.up * x.h).normalized(); walker.place(p.position + d * (p.R + p.height(d) + x.h * 2 + 4), Vector3.FORWARD.slide(d).normalized())
		for i in 240: walker.step(p, Vector2.ZERO, Vector2.ZERO, false, false, 1 / 60.0)
		var l: Vector3 = walker.pos - p.position - x.foot; off += int(l.dot(x.up) < x.h - .3)
	check(off == 0, "棚の上に立てる (落ちる %d)" % off)
	chipped(p, key, held[0], hold)
	p.gem.unshelve(key); hold.free(); check(p.gem._near.values().all(func(l): return l.all(func(q): return not q.flat)), "地形をしまうと、棚の当たりも消える")
	var sea := 0; var steep := 0
	for i in 4000:
		var y := 1.0 - (i + .5) / 2000.0; var a := i * 2.399963; var d := Vector3(cos(a) * sqrt(1 - y * y), y, sin(a) * sqrt(1 - y * y)); var h := p.height(d)
		if h <= p.sea: sea += 1; steep += int(absf(p.wade(d) - p.sea) > .01 or p.water(d) > -1e8)
	check(sea > 200 and steep == 0, "海は固まった結晶で、その上を歩ける (%d)" % sea)
	check(p.find_children("*", "MeshInstance3D", false, false).all(func(m): return not m.material_override is ShaderMaterial or not m.material_override.shader.resource_path.ends_with("water.gdshader")), "水の膜はない")
	away(p)

# 割れた棚も、柱と同じに欠ける
func chipped(p: Planet, key: Vector4i, q: Gem.Pillar, hold: Node3D) -> void:
	var w := p.grand; var d := q.foot.normalized(); var side := d.cross(Vector3(.3, .8, .5)).normalized()
	for i in 4: w.strike(q.foot + q.up * q.h + side.rotated(d, i * TAU / 4) * q.w * .8, 70); while not w._busy.is_empty(): w.settle(true)
	var id := w._shelf(q); check(w.hosts.has(id) and not w.hosts[id].bites.is_empty() and w.log.has(id), "割れた棚も欠けて、記録に残る"); var dips := 0; var shoved := 0; var many := 0
	for i in 400:   # 欠けた所では、立つ高さが割れ口まで下がり、そこで押し出されない
		var at := (q.foot + side.rotated(d, i * 2.4) * q.w * sqrt(i / 400.0) * .9 + q.up * q.h).normalized(); var top := at * ((q.h + q.foot.dot(q.up)) / at.dot(q.up)); var foot := p.gem._top(q, at)
		if foot > top.length() - .3 or foot < p.R + p.ground(at): continue
		many += 1; dips += int(Breakage._within(w.hosts[id].chunks, at * (foot + .1))); shoved += int(p.perch(top) < foot - .01 or p.gem._hit(at * foot, .6).size() > 0 and p.gem._hit(at * foot, .6)[0] == q)
	check(many > 5 and dips > many * .9 and shoved == 0, "欠けた棚の割れ口に立てる (欠けた所 %d、割れ口の上 %d、押される %d)" % [many, dips, shoved])
	w.unshelved(key); check(not w.hosts.has(id) and w.log.has(id), "地形をしまっても、記録は残る"); w.shelved(key); while not w._busy.is_empty(): w.settle(true)
	check(w.hosts.has(id) and hold.get_child_count() > 1, "また現れた時も、欠けたまま"); w.unshelved(key); check(w.heal(q.foot, 500, 0) and not w.log.has(id), "見えていない棚も、回復の技で戻る")

# 街を減らす前の記録: なくなった街の建物が壊れ、敷地がえぐれている
func old_save() -> void:
	title = "前の記録"
	await boot(false, true); g.monsters.wait = 1e9; g.fauna.wait = 1e9
	for b in Galaxy.bodies():
		if not b.landable() or b.map: continue
		var p := planet(b.name)
		if p.lots.size() <= p.cities.size(): continue
		var c: City = p.lots[p.cities.size()]; var i := c.no; var key := "%d:%d" % [1, b.index]
		g.progress.scars.broken = {"b:%s:%d:0" % [key, i]: true, "b:%s:%d:12" % [key, i]: true, "xb:%s:%d:3" % [key, i]: true, "rock:%s:2:3:4:1" % key: true}
		g.progress.scars.craters = {key: [[c.center.x, c.center.y, c.center.z, 40, 12]]}; g.progress.scars.wrecks = {key: [[c.center.x, c.center.y, c.center.z, 30]]}
		p = remade(b.name); await frames(3); c = p.lots[p.cities.size()]
		await fly_at(p, c.center, 60); await frames(30)
		check(g.bird.position.distance_to(p.position) - p.R > p.ground((g.bird.position - p.position).normalized()), p.body.name + ": なくなった街の上から飛べる")
		var spot := c.center; var t := c.east
		for k in 400: spot = (c.center + t.rotated(c.center, k * 2.4) * sqrt(k) * 8 / p.R).normalized(); if p.height(spot) > p.sea + 2 and p.normal_at(spot).dot(spot) > .9 and p.push_out(spot * (p.R + p.height(spot)), 12) == spot * (p.R + p.height(spot)): break
		await land(p, spot); await hold([KEY_W], 1.5); var at: Vector3 = g.walker.pos - p.position
		check(absf(at.length() - p.R - p.wade(at.normalized())) < .7 and p.push_out(at, .5).distance_to(at) < .05, p.body.name + ": なくなった街の敷地に降りて、歩ける")
		await boarded()
