extends "res://tests/play.gd"
# 決まった場所に棲む相手の、共通の流れ (life/denizen.gd)。姿のない相手を、洞窟の代わりの空洞に置いて試す
class Dummy extends Denizen:
	var seen := []; var deaf := false; var sucked := 0; var push := Vector3.ZERO; var last := -1.0
	func enter(what: String) -> void: seen.append(what)
	func soft() -> float: return 0.0 if deaf else 1.0
	func absorbed(_at: Vector3) -> void: sucked += 1
	func reach(_me: Vector3) -> Vector3: return push
	func ending(k: float) -> void: last = k
var p: Planet; var c: Cave; var made := []

func run() -> void:
	await boot(); p = planet("地球"); var n: Node3D = p.wonders.filter(func(q): return q.get_meta("name") == "サガルマータ")[0]
	var out := n.position + n.basis.z * (float(n.get_meta("r")) + 40); await land(p, out); await stand(out); var mo := g.monsters
	c = Cave.new(n, [Vector4(0, 3, 60, 4), Vector4(0, 3, 0, 4), Vector4(0, 6, -20, 15)]); p.caves.append(c)
	p.dwellers.append([c, func(game, planet, cave, key): var d := Dummy.new(game, planet, cave, key); made.append(d); return d])
	var at := func(x: float, y: float, z: float) -> Vector3: return n.transform * Vector3(x, y, z)
	g.set_process(false); mo.clear(); mo.wait = 1e9   # ここからは、人の位置を渡して、手で進める
	var go := func(me: Vector3, sec: float) -> void: for i in int(sec * 20): mo.tick(p, me, .05)
	title = "現れる"; var hall: Vector3 = at.call(0, 5, -8); var far: Vector3 = at.call(0, 3, 400); var way: Vector3 = at.call(0, 3, 30)
	go.call(far, 1); eq(made.size(), 0, "遠くにはいない"); go.call(way, 5); eq(made.size(), 1, "道に入ると、奥に一体だけいる")
	var f: Dummy = made[0]; check(f.asleep and f.seen.is_empty(), "近づくまで、静か")
	title = "流れ"; go.call(at.call(0, 5, -9), .2); eq(f.seen, ["wake"], "近づくと気づく"); go.call(hall, 3); eq(f.seen, ["wake"], "いきなり襲わない")
	go.call(hall, 13); eq(f.seen.slice(0, 6), ["wake", "warn", "strike", "open", "", "warn"], "前ぶれ、攻め、隙、間をくり返す")
	go.call(way, .2); eq(f.act, "", "部屋を出れば、攻めをやめる"); go.call(way, 11); check(f.asleep, "やがて静かに戻る")
	title = "出会い"; var met := []; mo.met.connect(func(q: Monsters.Foe, first: bool) -> void: met.append([q, first, q.asleep])); mo.facing = null; mo._known.clear(); g.mode = g.Mode.WALK
	go.call(way, 1); go.call(at.call(0, 3, 6), 1); check(met.is_empty() and mo.facing == null, "通路から見通せるだけでは、出会わない"); var lip: Vector3 = at.call(0, 6, -20) + n.basis.z * 14.5; f.near = 1.0; go.call(lip, 1); check(f.gap(lip) > 7 and met.is_empty(), "部屋に入っても、遠ければまだ %.1f" % f.gap(lip)); f.near = 12
	go.call(lip, .05); eq(met, [[f, true, true]], "気づかれる前に、一度だけ知らせる"); eq(mo.facing, f); go.call(hall, 2); eq(met.size(), 1, "向き合っている間は、くり返さない"); check(not f.asleep, "そのあとで気づく")
	for q in 4: go.call(at.call(0, 6, -20) + n.basis.z * 16.5, .2); go.call(lip, .2)
	eq(met.size(), 1, "部屋の境で行き来しても、くり返さない"); go.call(way, .1); eq(mo.facing, null, "離れれば終わる"); go.call(lip, .1); eq(met.size(), 2); eq(met[1].slice(0, 2), [f, false], "二度めは、初めてではない"); go.call(way, 12); check(f.asleep, "静かに戻る"); g.mode = g.Mode.FLY; go.call(hall, .1); eq(mo.facing, null, "乗っている間は出会わない"); g.mode = g.Mode.WALK; go.call(way, 12); f.seen.clear()
	title = "技"; check(mo.hit_near(at.call(0, 60, -20), 60, 1e6, 1) == 0 and f.asleep, "岩の外で放った技は届かない")
	mo.hit_near(f.home, 5, 1e6, 2); eq(f.stage, 1, "一度の技で一段"); mo.hit_near(f.home, 5, 1e6, 2); eq(f.stage, 1, "同じ技の続きは通らない"); check(not f.asleep, "打たれれば気づく")
	f.deaf = true; mo.hit_near(f.home, 5, 1e6, 3); check(f.stage == 1 and f.sucked == 1, "吸う時は、傷つかずに返事をする"); f.deaf = false
	go.call(way, 12); check(f.asleep and f.stage == 1, "静かに戻っても、傷は残る")
	title = "印と曲"; f.asleep = false; var look := func(me: Vector3) -> Vector3: return (f.heart() - me).normalized()
	check(mo.ahead(hall, look.call(hall), 400) == f, "部屋の中では狙える"); eq(mo.threats(hall), [f], "部屋の中では、向きの印が出る")
	for me: Vector3 in [far, way, at.call(0, 60, -20)]: check(mo.ahead(me, look.call(me), 1000) == null and mo.threats(me).is_empty(), "岩ごしには、狙わず、向きの印も出ない")
	var old := p.rocks; var wall := MeshInstance3D.new(); wall.mesh = BoxMesh.new(); wall.mesh.size = Vector3(8, 8, 1); wall.transform = n.transform * Transform3D(Basis(), Vector3(0, 5, -14)); wall.set_meta("name", ""); p.add_child(wall)
	p.rocks = Footing.new([wall], p.R); check(mo.ahead(hall, look.call(hall), 400) == null and mo.threats(hall).is_empty(), "同じ部屋でも、柱や壁の陰にいれば狙わない"); var side: Vector3 = at.call(9, 5, -18); check(mo.ahead(side, look.call(side), 400) == f, "陰から出れば狙える"); p.rocks.drop(); p.rocks = old; wall.free()
	var wild := Monsters.Foe.new("懸層岩", hall + (hall - f.heart()).normalized() * 30, n.basis.z); mo.list.append(wild); check(mo.ahead(far, (wild.heart() - far).normalized(), 1000) == wild and mo.threats(far) == [wild], "外を歩く敵の狙い方は変わらない"); mo.list.erase(wild); wild.free()
	f.asleep = true; check(mo.ahead(hall, look.call(hall), 400) == null, "眠っている間は、照準の印でそこにいると知らせない"); f.asleep = false
	title = "前ぶれと曲"; var m: Music = g.sound.music; f.asleep = false; f.quiet = .2; var pass_ := func(sec: float) -> void: for i in roundi(sec * 20): mo.tick(p, hall, .05); m.tick(p, hall, true, .05)
	f._do("warn"); pass_.call(.3); near_eq(m.dip, .2, .01, "前ぶれに入ると、すぐ曲が引く"); pass_.call(f.warn_sec - .5); near_eq(m.dip, .2, .01, "攻めるまで引いたまま"); while f.act == "warn": pass_.call(.05)
	pass_.call(.1); eq([f.act, m.dip], ["strike", 1.0], "攻めが出ると、すぐ戻る")
	f._do("warn"); for i in 20: f.stagger(Vector3.ZERO); pass_.call(.3)
	check(f.act == "warn" and m.dip == 1, "技で前ぶれがやり直しになりつづけても、曲は戻る %.2f" % m.dip); f.quiet = 1; f._do("warn"); pass_.call(.3); eq(m.dip, 1.0, "引かない相手もいる"); f._do("")
	title = "押される"; f.asleep = false; g.walker.vel = Vector3.ZERO; f.push = Vector3(3, 0, 0); f._do("strike"); go.call(hall, .1); check(g.walker.vel.x > 2.9 and g.walker.vel.x < 3.1, "押されるだけ"); g.walker.vel = Vector3.ZERO; go.call(hall, .5); check(g.walker.vel == Vector3.ZERO, "一度の攻めで一度だけ")
	title = "終わり"; for i in 2: mo.hit_near(f.home, 5, 1e6, 10 + i)
	eq(f.stage, 3); check(f.dying >= 0, "三段で倒れる"); go.call(hall, 5.5); check(f.last > .95 and not mo.list.has(f), "終わりを見せて消える")
	go.call(hall, 60); eq(made.size(), 1, "すぐには現れない"); go.call(hall, 560); eq(made.size(), 1, "時がたっても、中に人がいる間は、目の前に現れない"); go.call(c.mouth + c.out * 5, .1); eq(made.size(), 2, "出れば、また現れる"); check(made[1].stage == 0, "傷のない姿で")
	go.call(far, 1); check(not mo.list.any(func(q): return q is Denizen), "離れれば片づける %s" % [mo.list.map(func(q): return q.ward)])
	title = "支度を待つ"; var slow := Dummy.new(g, p, c, "y"); slow._stock = [["まだの支度"]]; var wait := func(sec: float) -> void: for i in int(sec * 20): slow.tick(p, at.call(0, 5, -9), .05)
	wait.call(Denizen.LATE - 1); check(slow.asleep, "済むまでは、そばへ寄っても眠っている"); wait.call(2); check(not slow.asleep, "済まないままでも、待つのは LATE 秒まで"); slow.free()
	var hit := Dummy.new(g, p, c, "z"); hit._stock = [["まだの支度"]]; mo._hit(hit, 1e6, 4); check(not hit.asleep, "技を当てれば、済んでいなくても起きる"); hit.free()
	title = "目覚める距離"   # 支度が済んでいれば、どの洞窟の相手も、決めた近さ (near) で目を覚ます
	for row: Array in p.dwellers:
		if row[0] == c: continue
		row[0].set("on", true)   # 光の街の空は、街に入っている間だけ中と数える (world/lumen.gd)
		var d: Denizen = row[1].call(g, p, row[0], "near"); p.add_child(d); for s: Array in d._stock: g.prewarm._done[s[0]] = true
		var path := Curve3D.new(); for v: Vector4 in row[0].path: path.add_point(row[0].node.transform * Vector3(v.x, v.y, v.z))
		path.add_point(d.heart()); var k := 0.0; var woke := -1.0; var met_ := -1.0
		while woke < 0 and k < path.get_baked_length(): var me := path.sample_baked(k); met_ = d.gap(me) if met_ < 0 and d.meets(me) else met_; d.tick(p, me, .02); k += .1; if not d.asleep: woke = d.gap(me)
		print("目覚める距離 %s %.2f m (near %.1f)、出会い %.2f m" % [d.get_script().get_global_name(), woke, d.near, met_]); check(woke > 0 and woke <= d.near and (woke > d.near - .5 or path.sample_baked(k - .1).distance_to(d.home) > d.wide - .5), "%s は %.1f m で目を覚ます (%.2f)" % [d.get_script().get_global_name(), d.near, woke]); check(met_ >= woke and met_ <= d.near + Monsters.EARLY, "その手前で出会う (%.2f)" % met_); d.free(); row[0].set("on", false)
	g.set_process(true)
