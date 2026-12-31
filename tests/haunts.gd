extends "res://tests/play.gd"
# どこに何が現れるか (haunts.gd): どの場所にも、ここでしか会えない姿があること、割合、土地の姿の体
const EARTHLY := ["森", "草原", "砂漠と乾いた谷", "雪山と岩山", "岸と湿った所", "街の近く"]

func run() -> void:
	await boot(); g.fauna.wait = 1e9; var earth := planet("地球"); table(); lands(earth); await meets(earth); await bodies(earth); await shares()

func table() -> void:
	title = "場所の表"; var only: Array = Haunts.PLACES.values().map(func(r): return r[0]); check(only.all(func(k): return Haunts.FORMS.has(k) and only.count(k) == 1 and Haunts.PLACES.values().all(func(r): return k not in r.slice(1))), "どの場所にも、ここでしか会えない姿がある")
	eq(Haunts.FORMS.keys().filter(func(k): return k not in only), [], "使われない土地の姿はない"); check(Haunts.PLACES.values().all(func(r): return r.slice(1).all(func(k): return Monsters.KINDS.has(k) and k not in Monsters.WARDS and k != Monsters.VAST)), "ほかに出るものは、野の種類だけ")
	check(EARTHLY.all(func(q): return Haunts.PLACES.has(q) and Haunts.PLACES[q].all(func(k): return Monsters.KINDS[Haunts.kind_of(k)][1] not in Monsters.ASTRAL)), "地球に、星の獣は出ない")
	var land: Array = Monsters.KINDS.keys().filter(func(k): return k not in Monsters.WARDS and k not in [Monsters.VAST, "懸層岩"]); check(land.all(func(k): return Haunts.PLACES.values().any(func(r): return r.any(func(q): return Haunts.kind_of(q) == k))), "どの種類にも、出る場所がある")

func shares() -> void:
	title = "割合"; seed(5); const N := 1200
	for p: Planet in g.planets.filter(func(q): return q.landable and not q.body.map): share(p, N)
	var ice := planet("エウロパ"); eq([Haunts.place(ice, Gem.CROWN), Haunts.place(ice, -Gem.CROWN)], ["水晶の峰", "エウロパ"], "エウロパは、水晶の峰の土地だけ、出るものがちがう")
func share(p: Planet, N: int) -> void:
	check(Haunts.PLACES.has(p.body.name), p.body.name + " の行がある"); if not Haunts.PLACES.has(p.body.name): return
	var seen := {}; for i in N: var k := Haunts.pick(p, Vector3.UP); seen[k] = seen.get(k, 0) + 1
	check(absf(seen["懸層岩"] / float(N) - 1 / 6.0) < .04, "%s: 垂れる岩の層は、今までどおり6回に1回 %s" % [p.body.name, seen]); check(seen[Haunts.PLACES[p.body.name][0]] > N * .35 and seen.size() == Haunts.PLACES[p.body.name].size() + 1, "ここだけの姿に、いちばんよく会う")

func lands(earth: Planet) -> void:
	title = "地球の場所"; var seen := {}
	for i in 4000: var d := Vector3(sin(i * 1.7), cos(i * .37), sin(i * .91 + 1)).normalized(); if earth.height(d) > earth.sea + 1: seen[Haunts.place(earth, d)] = 1
	check(EARTHLY.slice(0, 5).all(func(q): return seen.has(q)), "森も草原も砂漠も山も岸も見分ける %s" % [seen.keys()]); var c := earth.cities[0]; eq([Haunts.place(earth, c.beside(1, 300)), Haunts.place(earth, c.beside(1, 900)) == "街の近く"], ["街の近く", false], "街の縁から 400m までが、街の近く")

# 歩いていて現れるのは、その場所のものだけ。巨神は地平に一体だけ立つ
func meets(earth: Planet) -> void:
	title = "現れるもの"; var mo := g.monsters; mo.rare = 0; await land(earth, meadow(earth, Planet.latlon(50, 60))); var done := 0
	for i in 3000:
		var d := Vector3(sin(i * 1.7), cos(i * .37), sin(i * .91 + 1)).normalized(); if done >= 60: break
		if earth.height(d) < earth.sea + 6 or earth.in_city(d, 30) or earth.ruin_near(d * earth.R, 700): continue
		mo.clear(); mo.ripe = Haunts.pick(earth, d); mo.wait = -1; mo.tick(earth, d * (earth.R + earth.ground(d)), 0.0); if mo.list.is_empty(): continue
		done += 1; var f: Monsters.Foe = mo.list[0]; var k: String = f.form if f.form != "" else f.kind; var far := f.pos.distance_to(d * (earth.R + earth.ground(d)))
		if mo.list.size() != 1 or not Haunts.here(earth, d, k) or far < (200 if f.kind == Monsters.BOSS else 120): check(false, "%s に %s が %.0f m" % [Haunts.place(earth, d), k, far])
	check(done >= 60, "%d 回現れた" % done); mo.clear(); var at := here(); mo.ripe = "創星輪"; mo.wait = -1; mo.tick(earth, at, 0.0); check(mo.list.is_empty() and Haunts.here(earth, at.normalized(), mo.ripe), "支度の間に土地が変われば、選び直す")
func here() -> Vector3: return g.walker.pos - g.near.position

func bodies(earth: Planet) -> void:
	title = "土地の姿"; var mo := g.monsters
	for k: String in Haunts.FORMS:
		mo.clear(); var d := (here() + g.walker.facing * 200).normalized(); var f := mo.spawn(earth, k, d * (earth.R + earth.ground(d)), -g.walker.facing); var own: String = Haunts.FORMS[k].of; var bits := f.find_child("bits", true, false) as MeshInstance3D
		check(f.kind == own and f.form == k and f.hp == Monsters.KINDS[own][5] and is_equal_approx(f.big(), Monsters.KINDS[own][4] * Monsters.GROW[own]) and f.fierce() == Assault.FIERCE.has(own), k + ": 強さも大きさも攻めも、もとの種類と同じ")
		var skel := f._skel; var bare := ["head", "neck", "seg00"].map(func(b): return skel.find_bone(b)).filter(func(b): return b >= 0); var many := 0; var clean := true
		for i in bits.mesh.get_surface_count(): var a := bits.mesh.surface_get_arrays(i); many += a[Mesh.ARRAY_VERTEX].size() / 3; for b in range(0, a[Mesh.ARRAY_BONES].size(), 4): clean = clean and bits.skin.get_bind_bone(a[Mesh.ARRAY_BONES][b]) not in bare and bits.skin.get_bind_name(a[Mesh.ARRAY_BONES][b]) not in ["head", "neck", "seg00"]
		check(clean, k + ": 頭には何も付かない"); check(own != "泥甲獣" or Bits._perch.loam.all(func(q): return q[2] > -.9), k + ": 目の上にも、その前にも、とがった物は立たない"); check(many > 500 and many < 24000, "%s: 付くものは三角 %d" % [k, many]); f.held = 0; f.born = 9; await secs(.2)
		if k == "真鍮獣": check(range(2).all(func(i): return Array(Bits._made[k].surface_get_arrays(i)[Mesh.ARRAY_VERTEX]).all(func(v): return v.z > -.3)), "管も歯車も、頭の近くには付かない")
	mo.clear()
