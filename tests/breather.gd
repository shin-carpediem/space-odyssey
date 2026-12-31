extends "res://tests/play.gd"
# グランドキャニオンの奥の洞窟と、そこで息をする壁 (life/breather.gd)。本物の洞窟の中を歩き、技を放って確かめる
var p: Planet; var n: MeshInstance3D; var c: Cave; var f: Breather; var w: Walker; var hop := false
const WAY := [Vector3(-13.5, 0, 6), Vector3(-13, 0, -7), Vector3(-11, 0, -18), Vector3(-18, 0, -28), Vector3(-21, 0, -36), Vector3(-21, 0, -46)]

const EYE := Vector3(-21, 6, -48)

func _tall() -> float:   # 道のいちばん低い天井
	var low := INF
	for i in WAY.size() - 1: for k in 8: var q := at((WAY[i + 1] as Vector3).lerp(WAY[i], k / 8.0) + Vector3.UP * 5); var u := q.normalized(); low = minf(low, p.rocks.reach(q, u, 30) + p.rocks.reach(q, -u, 30))
	return low
func _far() -> float:   # 部屋のまん中から見た、いちばん遠い壁。道の口は除く
	var o := 0.0
	for i in 36: o = maxf(o, p.rocks.reach(at(EYE), (n.basis * Vector3.BACK.rotated(Vector3.UP, .35 + i * (TAU - .7) / 35)).normalized(), 200))
	return o
func at(l: Vector3) -> Vector3: return n.transform * l
func me() -> Vector3: return w.pos - p.position
func here() -> Vector3: return n.transform.affine_inverse() * me()
func put(x: float, z: float) -> void: var d := at(Vector3(x, 5, z)); w.pos = p.position + d.normalized() * p.rocks.under(d.normalized(), d.length()); w.halt(); w.grounded = true
# 遺産の座標の横の向き to へ、強さ much (1 でふつうの歩き) で sec 秒歩く。相手も一緒に進む
func go(to: Vector3, much: float, sec: float, tick := true) -> void:
	for i in roundi(sec * 30):
		if to != Vector3.ZERO: w.facing = (n.basis * to).slide(me().normalized()).normalized()
		w.step(p, Vector2.ZERO, Vector2(0, much), false, hop and i == 0, 1 / 30.0)
		if tick: g.monsters.tick(p, me(), 1 / 30.0)
func walk(path: Array) -> bool:
	for q: Vector3 in path:
		for i in 60:
			var to := (q - here()) * Vector3(1, 0, 1); if to.length() < 1: break
			hop = i > 20 and i % 12 == 0; go(to.normalized(), 1, .1, false); hop = false   # 技でえぐれた深い穴は、跳んで出る
		if ((q - here()) * Vector3(1, 0, 1)).length() >= 1: check(false, "%s で止まった (行き先 %s)" % [here(), q]); return false
	return true
func calm() -> void: while not p.grand._busy.is_empty(): OS.delay_msec(2); await process_frame

func run() -> void:
	await boot(); p = planet("地球"); n = p.wonders.filter(func(q): return q.get_meta("name") == "グランドキャニオン")[0]; c = p.caves.filter(func(q): return q.node == n)[0]; w = g.walker
	await land(p, at(Vector3(150, 0, 60))); g.set_process(false); g.monsters.clear(); g.monsters.wait = 1e9
	title = "道"; put(-13.5, 6); check(c.into(me()) < 0, "入口の前は外"); check(walk(WAY), "谷の床から、奥の部屋まで歩ける"); check(p.gloom_at(me()) == 1, "奥は暗い")
	var back := WAY.duplicate(); back.reverse(); check(walk(back) and c.into(me()) < 0, "歩いて外へ戻れる")
	check(_tall() > 3.5, "頭の上に、技を唱える高さがある (%.1f m)" % _tall())
	title = "中で読み込み直した時"; put(-21, -46); var kept = JSON.parse_string(JSON.stringify(Resume.pack(g))); var stood := here(); put(-13.5, 20); check(Resume.return_to(g, kept), "控えを読める")
	check(here().distance_to(stood) < .3 and c.into(me()) > 40, "同じ所に、岩に埋まらずに立つ %s → %s" % [stood, here()]); check(walk(back), "歩いて外へ出られる")
	title = "息をする壁"; put(-21, -40); go(Vector3.ZERO, 0, .1); f = g.monsters.list.filter(func(q): return q is Breather)[0]
	var kit := Prewarm._drawn(Breather.kit()); eq(kit.map(func(q): return Prewarm.layout(q)), [f.hide, f._lamp].map(func(q): return Prewarm.layout(q)), "支度の見本は、頂点の並びまで本物と同じ"); eq(f._stock.size(), 4, "岩肌と光の帯を、色と奥行きの2回ずつ"); kit[0].get_parent().free()
	var lone := Node3D.new(); f._stock[0][1].call(lone); eq(Prewarm._drawn(lone).filter(func(q): return q.mesh != null).size(), 1, "一度に描くのは、見本一つだけ"); lone.free()
	check(not f._inked and not f._lamp.visible and f.hide.layers == 0, "支度が済むまでは、動かない岩のまま"); for s in f._stock: g.prewarm._done[s[0]] = true
	go(Vector3.ZERO, 0, 1.1); check(f._inked and f._lamp.visible and f.hide.layers != 0, "済めば、息をする岩肌が出る")
	check(f.asleep, "近づくまでは静か"); go(Vector3.ZERO, 0, 12); check(f.asleep and here().distance_to(Vector3(-21, here().y, -40)) < .1, "静かな間は、何もしない")
	walk([Vector3(-21, 0, -53)]); go(Vector3.ZERO, 0, .2); eq(f.act, "wake", "壁のそばで気づく")
	put(-19, -48); while f.act == "wake": go(Vector3.ZERO, 0, .1)
	eq(f.act, "warn"); var was := here(); go(Vector3.ZERO, 0, 3); var drawn := was.z - here().z
	check(drawn > 1.5 and drawn < 7 and absf(here().x - was.x) < .3, "壁の方へ、ゆっくり吸い寄せられる (%.1f m)" % drawn); check(f._full > .95, "ふくらみきって止まる")
	title = "狙い"
	for q: Vector3 in [Vector3(-21, 0, -46), Vector3(-10, 0, -45), Vector3(-31, 0, -52), Vector3(-19, 0, -58), Vector3(-9, 0, -56), Vector3(-21, 0, -36)]:
		put(q.x, q.z); var eye := me() + me().normalized() * Walker.EYE; check(g.monsters.ahead(eye, (f.heart() - eye).normalized(), 400) == f and g.monsters.threats(eye) == [f], "部屋の %s から狙え、向きの印も出る" % q)
	for q: Vector3 in [Vector3(-13.5, 0, 6), Vector3(-11, 0, -18)]: put(q.x, q.z); check(g.monsters.ahead(me() + me().normalized(), (f.heart() - me()).normalized(), 400) == null, "外と道からは狙わない")
	put(-19, -48); f._do("warn"); go(Vector3.ZERO, 0, 3)
	title = "よける"; go(Vector3.RIGHT, 1, .01); go(Vector3.ZERO, 0, .4); w.vel = Vector3.ZERO; go(Vector3.RIGHT, 1, 1.4); check(f.act == "strike" and not f._done, "止まったのを見てから、ふつうに横へ歩けば当たらない")
	for i in 400: if f.act != "warn": go(Vector3.ZERO, 0, .1)
	was = here(); go(Vector3.BACK, 1, 2); check(here().z > was.z + 8, "吸われても、歩いて離れられる (%.1f m)" % (here().z - was.z))
	put(-21, -46); go(Vector3.ZERO, 0, .1); f._do("warn"); go(Vector3.ZERO, 0, 3.7); was = here(); go(Vector3.ZERO, 0, 1.6); check(f._done and here().z > was.z + 1 and here().z < was.z + 9, "立っていれば、入口の方へ押される (%.1f m)" % (here().z - was.z)); check(c.into(me()) > 20, "外までは飛ばされない")
	title = "ふくらみ"; put(-21, -60.5); f._do("warn"); go(Vector3.FORWARD, 1, 3.6); check(here().z > f._swollen(here().x, here().y + .6) + .7, "ふくらんだ岩肌に埋まらない (z %.1f)" % here().z)
	await _spells(); await _ends()

func _spells() -> void:
	title = "技"; f.asleep = true; f._do(""); var b := p.grand; var eye := at(EYE)
	var first: float = _far(); var spot := at(Vector3(-6, 6, -50)); var side := (spot - eye).normalized(); var wall := p.rocks.reach(eye, side, 200)
	for i in 30: b.strike(eye + side * (wall - .5), 40); await calm()   # 同じ壁へ、大きな技を 30 回
	var h: Breakage.Host = b.hosts[b.name_of("wonder:グランドキャニオン")]; check(not h.bites.is_empty(), "壁に跡が残る"); var deep := p.rocks.reach(eye, side, 200) - wall
	check(deep < 2.5, "同じ所に放ち続けても、跡は深くなり続けない (%.1f m)" % deep); check(p.rocks.reach(eye + side * (wall + deep + .3), side, 200) > 3, "壁の向こうに、まだ厚みがある")
	for x: Vector3 in [Vector3(-21, 4, -37), Vector3(-19, 4, -30), Vector3(-11, 4, -17), Vector3(-13, 4, -9), Vector3(-21, 4, -60)]: for i in 4: b.strike(at(x), 40); await calm()
	check(_far() < first + 2.5, "外へは抜けない (いちばん遠い壁 %.1f → %.1f m)" % [first, _far()]); check(h.bites.size() <= h.limit - 20, "外の崖が欠ける分は、残っている (%d / %d)" % [h.bites.size(), h.limit])
	put(-21, -46); var back := WAY.duplicate(); back.reverse(); check(walk(back), "欠けたあとも、出口まで歩ける"); check(walk(WAY), "また奥まで入れる")
	title = "戻る"; for i in 21: b.heal(eye, 400, i / 20.0); await calm(); go(Vector3.ZERO, 0, .1, false)
	check(h.bites.is_empty(), "跡は消える"); check(c.into(me()) > 40 and here().y > 2 and here().y < 5, "中にいる人は、岩に埋まらない %s" % here()); check(walk(back), "歩いて出られる"); near_eq(_far(), first, .1, "壁は元の形")

func _ends() -> void:
	title = "終わり"; put(-21, -48); go(Vector3.ZERO, 0, .1); if f.asleep: f.wake()
	for i in 3: f._do("open"); g.monsters.hit_near(f.home, 30, 1e6, 100 + i); eq(f.stage, i + 1, "傷が一段進む"); go(Vector3.ZERO, 0, 1)
	var was := here(); go(Vector3.ZERO, 0, 3); check(is_instance_valid(f) and here().distance_to(was) < .2, "倒れる間は、何もしない"); go(Vector3.ZERO, 0, 2.5)
	check(not g.monsters.list.any(func(q): return q is Breather), "長い息を吐いて、ただの壁に戻る"); near_eq(((n.mesh.surface_get_material(0) as ShaderMaterial).get_shader_parameter("ember") as Vector4).w, 0, .001, "赤みが残らない")
