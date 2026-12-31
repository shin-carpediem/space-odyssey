extends RefCounted
# その場所でしか会えない土地の姿を、その場所に立って撮る。 ARGS='PLACE=森,火星' tests/shot/run.sh haunts   (場所は haunts.gd の PLACES の名)。中ほどと近くの2枚ずつ。DO=頭 なら、頭を近くから3枚
var t: ShotStage; var g: Game; var p: Planet
func run(stage: ShotStage) -> void:
	t = stage; await t.boot(false, true); g = t.g; g.hud.visible = false; g.fauna.wait = 1e9
	for q in t.arg("PLACE").split(","): await one(q)

func on(d: Vector3) -> Vector3: return d.normalized() * (p.R + p.ground(d.normalized()))
func snap(n: String, at: Vector3) -> void: await t.look(at); await t.frames(2); Engine.time_scale = 0; await t.shot(n); Engine.time_scale = 1

# 立つ所 from から、足元 to の上 high までの見通し。間の地面と結晶からの、いちばん狭い隔たり
func clear(from: Vector3, to: Vector3, high: float) -> float:
	var a := on(from) + from.normalized() * 1.75; var b := on(to) + to.normalized() * high; var least := 9.0
	for i in 24: var q := a.lerp(b, i / 26.0); least = minf(least, q.length() - on(q).length() if p.push_out(q, 4).distance_to(q) < .1 else -9.0)
	return least
# 中心 c のまわりを、向き out から順に見て、最初に見通せる向き。どこも駄目なら、いちばんましな向き
func open(c: Vector3, out: Vector3, far: float, high: float, outward: bool) -> Vector3:
	var up := c.normalized(); var best := out; var most := -99.0
	for i in 24:
		var d := out.rotated(up, TAU * ((i + 1) / 2) * (1 if i % 2 else -1) / 24); var other := c + d * far; var v := clear(other, c, high) if outward else clear(c, other, high)
		if v > most: most = v; best = d
		if most > 1.2: break
	return best

func spot(q: String) -> Vector3:
	var sun: Vector3 = (g.star.position - p.position).normalized(); var best := Vector3.ZERO; var most := -9.0
	for i in 40000:   # 昼の、平らで開けた所
		var d := Vector3(sin(i * 1.7), cos(i * .37), sin(i * .91 + 1)).normalized() if q != "街の近く" else p.cities[i % p.cities.size()].beside(i * .7, 230)
		if d.dot(sun) < .45 or p.height(d) < p.sea + 2.5 or Haunts.place(p, d) != q or p.in_city(d, 220) or p.ruin_near(d * p.R, 420): continue
		var flat := p.normal_at(d).dot(d); if flat > most: most = flat; best = d
		if most > .992: break
	return best

func one(q: String) -> void:
	var star := q if t.planet(q) or q not in ["森", "草原", "砂漠と乾いた谷", "雪山と岩山", "岸と湿った所", "街の近く"] else "地球"
	if g.mode == g.Mode.WALK: await t.boarded()
	if not t.planet(star): for id in Galaxy.KEEP.keys() + [Galaxy.START]: g.load_system(id); await t.frames(3); if t.planet(star): break
	p = t.planet(star); g.monsters.wait = 1e9; g.fauna.wait = 1e9; var d := spot(q); if d == Vector3.ZERO: print("見つからない ", q); return
	await t.land(p, d); await t.stand(on(d)); await t.secs(5); g.ship.position = p.position - d * p.R * 1.5; await t.secs(1); var up := t.here().normalized(); var face := g.walker.facing.slide(up).normalized()
	var tall := Haunts.kind_of(Haunts.PLACES[q][0]) in ["鉱脈蛇", "巨神"]; var far := 200.0 if tall else 78.0; face = open(t.here(), face, far, 45.0 if tall else 14.0, false); var at := (t.here() + face * far).normalized()
	g.magic._break(p, (p.things_near(on(at), far * 1.05) + p.things_near(t.here(), 45)).filter(func(x): return x.kind in [Fragile.TREE, Fragile.ROCK] and not p.in_city(x.at.origin.normalized())), false); await t.secs(3)   # 見通しをよくする
	g.monsters.clear(); var f: Monsters.Foe = g.monsters.spawn(p, Haunts.PLACES[q][0], on(at), -face.rotated(up, .6)); f.slam = 1e9; f.timer = 1e9; f.mood = 1e9
	if t.arg("DO") == "頭": await head(q, f); return
	if f is Lode:
		await t.until(func(): return f.state == f.OUT and f._s > f._len * .72, 20); await snap(q + "_中", on((f._a + f._b)) + up * 45); var out := (t.here() - on(f._a)).slide(up).normalized(); out = open(on(f._a), out, 48, 18, true)
		await t.until(func(): return f._s > f._len + f.big(), 20); await t.stand(on(f._a * p.R + out * 48)); await snap(q + "_近", on(f._a) + up * 18)
	else:
		if f is Loam: f._tired = 1e9
		f.pause = true; await t.secs(2.6); await snap(q + "_中", f.pos + up * f.big() * f.tall * .55); await t.stand(on(f.pos + (t.here() - f.pos).slide(up).normalized() * (f.big() * f.girth + 20))); f.fwd = (t.here() - f.pos).slide(up).normalized().rotated(up, .7); f.held = 1e9; await t.secs(.3); await snap(q + "_近", f.pos + up * (f.big() * f.tall * .5 + f.row[7]))

# 頭を、正面、斜め、横から。時を止めて、宙から見る
func head(q: String, f: Monsters.Foe) -> void:
	if f is Lode: await t.until(func(): return f.state == f.OUT and f._s > f.big() * 3.2, 20)
	else:
		if f is Loam: f._tired = 1e9
		f.pause = true; await t.secs(2.6)
	f._skel.force_update_all_bone_transforms(); var b: Transform3D = f._skel.global_transform * f._skel.get_bone_global_pose(f._skel.find_bone("seg00" if f is Lode else "head")); var to := -b.basis.z.normalized() if f is Lode else f.fwd; var up := b.origin - p.position; var x := to.cross(up).normalized(); var far := f.big() * (5.0 if f is Lode else 2.4 if f is Loam else 1.1); var at := b.origin - p.position + to * f.big() * (.3 if f is Lode else .4 if f is Loam else .0)
	for v in [["正面", to], ["斜め", (to + x + up.normalized() * .3).normalized()], ["横", x]]:
		Engine.time_scale = 0; g.walker.pos = p.position + at + v[1] * far; g.walker.grounded = false; await t.look(at); await t.frames(2); await t.shot("%s_%s" % [q, v[0]]); Engine.time_scale = 1
