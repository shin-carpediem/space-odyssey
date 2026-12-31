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
	await boot(); p = planet("地球"); var n: Node3D = p.wonders.filter(func(q): return q.get_meta("name") == "ウルル")[0]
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
	title = "技"; check(mo.hit_near(at.call(0, 60, -20), 60, 1e6, 1) == 0 and f.asleep, "岩の外で放った技は届かない")
	mo.hit_near(f.home, 5, 1e6, 2); eq(f.stage, 1, "一度の技で一段"); mo.hit_near(f.home, 5, 1e6, 2); eq(f.stage, 1, "同じ技の続きは通らない"); check(not f.asleep, "打たれれば気づく")
	f.deaf = true; mo.hit_near(f.home, 5, 1e6, 3); check(f.stage == 1 and f.sucked == 1, "吸う時は、傷つかずに返事をする"); f.deaf = false
	go.call(way, 12); check(f.asleep and f.stage == 1, "静かに戻っても、傷は残る")
	title = "押される"; f.asleep = false; g.walker.vel = Vector3.ZERO; f.push = Vector3(3, 0, 0); f._do("strike"); go.call(hall, .1); check(g.walker.vel.x > 2.9 and g.walker.vel.x < 3.1, "押されるだけ"); g.walker.vel = Vector3.ZERO; go.call(hall, .5); check(g.walker.vel == Vector3.ZERO, "一度の攻めで一度だけ")
	g.walker.dodging = .3; f._do("strike"); go.call(hall, .1); check(g.walker.vel == Vector3.ZERO, "避けている間は当たらない"); g.walker.dodging = 0; Engine.time_scale = 1
	title = "終わり"; for i in 2: mo.hit_near(f.home, 5, 1e6, 10 + i)
	eq(f.stage, 3); check(f.dying >= 0, "三段で倒れる"); go.call(hall, 5.5); check(f.last > .95 and not mo.list.has(f), "終わりを見せて消える")
	go.call(hall, 60); eq(made.size(), 1, "すぐには現れない"); go.call(hall, 560); eq(made.size(), 2, "しばらくすると、また現れる"); check(made[1].stage == 0, "傷のない姿で")
	go.call(far, 1); check(not mo.list.any(func(q): return q is Denizen), "離れれば片づける %s" % [mo.list.map(func(q): return q.ward)]); g.set_process(true)
