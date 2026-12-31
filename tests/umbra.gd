extends "res://tests/breather.gd"
# キリマンジャロの山腹の洞窟と、奥の部屋に浮く黒い塊 (life/umbra.gd)。歩き方と確かめ方は、息をする壁と同じ物を使う
const PATH := [Vector3(-108, 0, 0), Vector3(-93, 0, .5), Vector3(-84, 0, 4), Vector3(-76, 0, 3.5), Vector3(-69, 0, 0), Vector3(-65, 0, -1)]
var m: Umbra

func put(x: float, z: float) -> void: var d := at(Vector3(x, 15, z)); w.pos = p.position + d.normalized() * p.rocks.under(d.normalized(), d.length()); w.halt(); w.grounded = true
func low(path: Array) -> float:   # 道のいちばん低い天井
	var o := INF
	for i in range(1, path.size() - 1): for k in 8: var q := at((path[i + 1] as Vector3).lerp(path[i], k / 8.0) + Vector3.UP * 14.6); var u := q.normalized(); o = minf(o, p.rocks.reach(q, u, 30) + p.rocks.reach(q, -u, 30))
	return o
func _widest(eye: Vector3) -> float:   # 部屋の中から見た、いちばん遠い壁。道の口は除く
	var o := 0.0
	for i in 30: o = maxf(o, p.rocks.reach(eye, (n.basis * Vector3.RIGHT.rotated(Vector3.UP, -PI + .7 + i * (TAU - 1.4) / 29)).normalized(), 200))
	return o
func turned(a: float, far := 10.5) -> Vector3: return Lava.HALL + Vector3(cos(a), 0, sin(a)) * far   # 部屋の床の、まん中から見た向き a の所
func face(a: float, far := 10.5) -> void: var q := turned(a, far); put(q.x, q.z)
func fresh(what: String) -> void: m.asleep = false; m._do(what)

func run() -> void:
	await boot(); p = planet("地球"); n = p.wonders.filter(func(q): return q.get_meta("name") == "キリマンジャロ")[0]; c = p.caves.filter(func(q): return q.node == n)[0]; w = g.walker
	await land(p, at(Vector3(-130, 15, 0))); g.set_process(false); g.monsters.clear(); g.monsters.wait = 1e9; var back := PATH.duplicate(); back.reverse()
	title = "道"; put(-108, 0); check(c.into(me()) < 0, "入口の前は外"); check(walk(PATH), "山腹から、奥の部屋まで歩ける"); check(p.gloom_at(me()) == 1, "奥は暗い"); check(walk(back) and c.into(me()) < 0, "歩いて外へ戻れる"); check(low(PATH) > 3.5, "頭の上に、技を唱える高さがある (%.1f m)" % low(PATH))
	title = "中で読み込み直した時"; put(-65, -1); var kept = JSON.parse_string(JSON.stringify(Resume.pack(g))); var stood := here(); put(-120, 0); check(Resume.return_to(g, kept), "控えを読める"); check(here().distance_to(stood) < .3 and c.into(me()) > 30, "同じ所に、岩に埋まらずに立つ %s → %s" % [stood, here()])
	title = "黒い塊"; put(-76, 3.5); go(Vector3.ZERO, 0, .1); m = g.monsters.list.filter(func(q): return q is Umbra)[0]; eq(m._stock.size(), 2, "支度は、色と奥行きの2回"); var kit := Umbra.kit(); var forms := Prewarm._drawn(kit).map(Prewarm.layout); check(Prewarm._drawn(m).all(func(q): return Prewarm.layout(q) in forms), "支度の見本に、本物の頂点の並びがそろっている"); kit.free()
	check(not m.visible, "支度が済むまでは、部屋に何も浮いていない"); for s in m._stock: g.prewarm._done[s[0]] = true
	go(Vector3.ZERO, 0, 6); check(m.visible, "済めば、浮いている"); check(m.asleep and m._open < .01, "近づくまでは、閉じて浮いているだけ")
	face(PI, 8.5); go(Vector3.ZERO, 0, .3); eq(m.act, "wake", "そばへ行くと気づく"); go(Vector3.ZERO, 0, m.wake_sec); eq(m.act, "warn"); go(Vector3.ZERO, 0, 2); check(m._open > .8 and m._shade > .5, "割れて、床に影の線が落ちる")
	title = "閉じている時"; fresh(""); go(Vector3.ZERO, 0, 2.5); var whole := m.hp; m._ripple = -1; g.monsters.hit_near(m.home, 30, 1e6, 50); check(m.hp == whole and m.stage == 0, "技は効かない"); check(m._ripple >= 0 and m._dim > .5, "吸い込んだと分かる返事がある (面の波紋と、沈む明かり)")
	title = "影"; for way: float in [-1.0, 1.0]:
		var ready := func(a: float) -> void: face(PI); go(Vector3.ZERO, 0, .05); fresh("warn"); m._way = way; m._from = PI; face(PI + a * way); go(Vector3.ZERO, 0, m.warn_sec - .1)
		ready.call(0.0); var was := here(); while m.act == "warn": go(Vector3.ZERO, 0, .05)
		for i in 80: if not m._done: go(Vector3.ZERO, 0, .034)
		check(m._done and m._heavy > 0, "立っていれば触れて、体が重くなる"); go(Vector3.ZERO, 0, 1); check(here().distance_to(was) > .5 and here().distance_to(was) < 7 and c.into(me()) > 30, "軽く押されるだけ (%.1f m)" % here().distance_to(was))
		ready.call(-.9); while m.act == "warn": go(Vector3.ZERO, 0, .05)
		go(Vector3.ZERO, 0, m.strike_sec - .1); check(m.act == "strike" and not m._done, "線の後ろへ回れば当たらない")
		face(PI); go(Vector3.ZERO, 0, .05); fresh("warn"); m._way = way; m._from = PI; var to := (turned(PI - .95 * way) - here()) * Vector3(1, 0, 1); go(Vector3.ZERO, 0, .8); go(to.normalized(), 1, m.warn_sec - .85); while m.act == "warn": go(Vector3.ZERO, 0, .05)
		go(Vector3.ZERO, 0, m.strike_sec - .1); check(not m._done, "線が見えてから、ふつうに歩いて間に合う (押された: %s)" % m._done)
		ready.call(0.0); while m.act == "warn": go(Vector3.ZERO, 0, .05)
		for i in 90:
			if w.grounded and m.ahead(here() - Lava.HALL) > 0 and m.ahead(here() - Lava.HALL) < 2.5: w.step(p, Vector2.ZERO, Vector2.ZERO, false, true, 1 / 30.0); g.monsters.tick(p, me(), 1 / 30.0)
			else: go(Vector3.ZERO, 0, .034)
			if m.act != "strike": break
		check(not m._done, "跳び越えれば当たらない")
	title = "狙い"; fresh("open")
	for a: float in [PI, PI * .5, -PI * .5, .3]: face(a); var eye := me() + me().normalized() * Walker.EYE; check(g.monsters.ahead(eye, (m.heart() - eye).normalized(), 400) == m, "部屋のどこからも狙える (%.1f)" % a)
	put(-108, 0); check(g.monsters.ahead(me() + me().normalized(), (m.heart() - me()).normalized(), 400) == null, "外からは狙わない")
	title = "技"; m.asleep = true; m._do(""); var b := p.grand; var spot := at(Vector3(-54, 15, 0));
	var first: float = _widest(spot); for q: Vector3 in [Vector3(-40, 15, 0), Vector3(-54, 15, 11), Vector3(-76, 14, 3), Vector3(-93, 16, 0), Vector3(-54, 11.6, -2)]: for i in 3: b.strike(at(q), 40); await calm()
	check(_widest(spot) < first + 2.5, "外へは抜けない (いちばん遠い壁 %.1f → %.1f m)" % [first, _widest(spot)]); put(-65, -1); check(walk(back), "欠けたあとも、出口まで歩ける"); check(walk(PATH), "また奥まで入れる"); for i in 21: b.heal(spot, 400, i / 20.0); await calm()
	near_eq(_widest(spot), first, .1, "壁は元の形に戻る")
	title = "終わり"; face(PI); go(Vector3.ZERO, 0, .1)
	for i in 3: fresh("open"); m._open = 1; g.monsters.hit_near(m.home, 30, 1e6, 100 + i); eq(m.stage, i + 1, "傷が一段進む"); go(Vector3.ZERO, 0, .5); if i == 1: check((m.get_child(5) as Node3D).visible, "かけらが離れて回る")
	go(Vector3.ZERO, 0, m.gone + 1); check(not g.monsters.list.any(func(q): return q is Umbra), "折り畳まれて消える"); near_eq(((n.mesh.surface_get_material(0) as ShaderMaterial).get_shader_parameter("gleam") as Vector4).w, 0, .001, "明かりが残らない")
