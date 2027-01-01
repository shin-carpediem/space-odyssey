extends "res://tests/play.gd"
# 方角の矢印 (ui/pointer.gd)。閉じた場所では、そこの敵。外では、いちばん近い遺構。向き、消えるとき、置き場所
var p: Planet; var o: Pointer
func run() -> void:
	angles(); await boot(); p = planet("地球"); o = g.hud.pointer; g.fauna.wait = 1e9
	await outside(); await crypt(); await caves(); await room()

func angles() -> void:
	title = "向き"; var q := Pointer.new(); var up := Vector3.UP; var cam := Basis()   # -z を向いて立つ
	var at := func(yaw: float, high: float) -> Vector3: return Vector3(0, 0, -1).rotated(Vector3.RIGHT, deg_to_rad(high)).rotated(up, -deg_to_rad(yaw))
	check(q.bearing(cam, up, at.call(90, 0)).x > .99 and q.bearing(cam, up, at.call(-90, 0)).x < -.99, "右と左")
	check(q.bearing(cam, up, at.call(0, 60)).y < -.99 and q.bearing(cam, up, at.call(0, -60)).y > .99, "上と下"); check(q.bearing(cam, up, at.call(170, 80)).y < -.8, "頭の真上のやや後ろは、見上げれば早い")
	check(q.bearing(cam, up, at.call(120, 30)).x > .9 and q.bearing(cam, up, at.call(120, 30)).y < -.1, "背中側でも、上下を取り違えない")
	var was := q.bearing(cam, up, at.call(140, 0)).x; check(was > .9 and q.bearing(cam, up, at.call(-175, 0)).x > .9, "真後ろで、左右に跳ねない"); check(q.bearing(cam, up, at.call(-140, 0)).x < -.9, "はっきり左へ来れば、左を指す")
	var tip := Basis(Vector3.BACK, deg_to_rad(-30)); check(q.bearing(tip, up, at.call(0, 60)).x < -.4, "画面が右へ傾けば、真上は左上に見える")

func wait_lit(on: bool, what: String) -> void: check(await until(func(): return o.lit == (1.0 if on else 0.0), 4), what + " (濃さ %.2f、種類 %d)" % [o.lit, o.goal])
# foot に立ち、to から横へ turn 度そらして見る
func face(foot: Vector3, to: Vector3, turn := 0.0) -> void:
	g.walker.place(p.position + foot, g.walker.facing); await frames(2); await look(to); g.walker.facing = g.walker.facing.rotated(foot.normalized(), -deg_to_rad(turn)); await secs(.5)

func outside() -> void:
	title = "外"; var n: Node3D = p.ruins[1]; var far := n.position + n.basis.z * 400; await land(p, meadow(p, far)); await face(far, Pointer.door(n), 90); await wait_lit(true, "遺構の方角が出る")
	check(o.goal == Pointer.Goal.RUIN and o.seek(g)[2] == n, "いちばん近い遺構"); check(Vector2.from_angle(o.turn).x < -.8 and o.at.x < g.hud.c.size.x / 2, "右を向けば、左を指す %.2f" % o.turn)
	g.hud.listening = true; g.hud.drawn.clear(); await look(n.position + n.basis.y * 50); await secs(.5); check(not g.hud.drawn.any(func(t): return t.contains("遺構")), "名は出ない"); g.hud.listening = false; check(o.lit == 1, "遠くに見えるだけなら、消えない")
	check(Vector2.from_angle(o.turn).y > .8, "正面にあれば、上から下を指す")
	var beat := func(i: int) -> void: p.scars.wards["%d:%d:%d" % [p.sys_id, p.body.index, i]] = true
	beat.call(1); var next: Node3D = o.seek(g)[2]; check(next != n and p.ruins.all(func(r): return r == n or r.position.distance_to(far) >= next.position.distance_to(far)), "番人を倒した遺構でなく、まだいる中で一番近い物"); beat.call(0); beat.call(2); check(o.seek(g)[2] == n, "みな倒したあとは、いちばん近い遺構"); p.scars.wards.clear()
	await face(n.position + n.basis.z * 90, Pointer.door(n)); await wait_lit(false, "着いて入口が見えていれば、消える"); await face(n.position + n.basis.z * 90, Pointer.door(n), 150); await wait_lit(true, "着いても、背を向ければ出る")
	await face(n.position - n.basis.z * 80, n.position); await wait_lit(true, "うらからは、入口が見えないので出る")
	var d := Pointer.way(p, n.position.normalized() * (p.R + 2), n.basis.x * 900 - n.position); check(absf(d.dot(n.position.normalized())) < .1, "星のうら側の遺構は、地面の下でなく、地平を指す")
	var c := p.cities[0]; await stand(c.center * p.R); await secs(1); eq(o.seek(g)[0], Pointer.Goal.NONE, "街の中"); await wait_lit(false, "街の中では消える")
	await stand(far); await boarded(); await secs(1); eq(o.seek(g)[0], Pointer.Goal.RUIN, "鳥の上でも出る"); await land(p, meadow(p, far))

func crypt() -> void:
	title = "石室"; var n: Node3D = p.ruins[0]; var mid := n.position + n.basis.y * 7; await stand(n.position + n.basis.z * 60); await secs(.5); eq(o.seek(g)[0], Pointer.Goal.RUIN, "敷居の外では、遺構"); var w: Ward = g.monsters.list.filter(func(f): return f is Ward and f.home.distance_to(n.position) < 1)[0]
	w.slam = 1e9; await face(n.position + n.basis.z * 27, mid, 90); check(o.seek(g)[0] == Pointer.Goal.BEAST and o.seek(g)[2] == w, "中では番人"); await wait_lit(true, "横を向けば出る"); eq(o.goal, Pointer.Goal.BEAST); check(Vector2.from_angle(o.turn).x < -.8, "右を向けば、左を指す")
	await look(w.heart()); await wait_lit(false, "見えていれば消える"); g.walker.pitch = 1.4; await secs(.6); check(o.lit > .5 and Vector2.from_angle(o.turn).y > .8, "見上げれば、下を指す"); g.walker.pitch = -1.4; await secs(1); check(o.lit > .5 and Vector2.from_angle(o.turn).y < -.8, "足もとを見れば、上を指す")
	w.asleep = false; w.slam = 1e9; await stand(n.position + n.basis.z * 70); await secs(.3); check(w.lead(g.walker.pos - p.position) == Vector3.ZERO and g.monsters.quarry(g.walker.pos - p.position) == null, "起きた番人も、外からは指さない")
	await face(n.position + n.basis.z * 27, mid, 90); w._die(); Engine.time_scale = 1; eq(o.seek(g)[0], Pointer.Goal.NONE, "倒せば出ない。中なので、遺構も指さない"); await wait_lit(false, "消える"); p.scars.wards.clear(); g.monsters.clear()

func caves() -> void:
	for q: Array in p.dwellers:
		var c: Cave = q[0]; title = "洞窟 " + c.song; var end := c.node.transform * c._at(c.path.size() - 1); var mouth := c.mouth - c.out * 4; var mo := g.monsters; g.set_process(false); mo.clear(); mo.wait = 1e9
		mo.tick(p, c.mouth + c.out * 6, .05); check(mo.list.any(func(f): return f is Denizen) and mo.quarry(c.mouth + c.out * 6) == null, "外からは指さない"); mo.tick(p, mouth, .05); var f: Denizen = mo.quarry(mouth)
		check(f != null and f.asleep and f.lead(mouth).distance_to(end) < f.wide, "入れば、奥を指す"); check(f is not Breather or f.lead(mouth) == f.home, "壁は、動きだすまで、部屋の奥としか言わない")
		check(f.in_sight(end, f.core()) and not f.in_sight(c.mouth + c.out * 6, f.core()), "部屋では見え、外からは見えない"); f.wake(); check(mo.quarry(mouth) == f, "起きても指す"); f.dying = 0; check(mo.quarry(mouth) == null, "倒れれば指さない"); mo.clear(); g.set_process(true)
	title = "野の敵"; var far := p.ruins[1].position + p.ruins[1].basis.z * 400; await stand(far); var wild := g.monsters.spawn(p, "懸層岩", far + p.ruins[1].basis.x * 90, p.ruins[1].basis.x); check(wild.lead(far) == Vector3.ZERO and o.seek(g)[0] == Pointer.Goal.RUIN, "野の敵は指さない"); g.monsters.clear()

# どの向きを指す時も、板・ボタン・案内に重ならず、画面の中にある
func room() -> void:
	title = "置き場所"; var n: Node3D = p.ruins[1]; var far := n.position + n.basis.z * 400; var text0 := Settings.text; var size0 := root.size
	for q: Array in [[Vector2i(1600, 900), false, 1.0], [Vector2i(844, 390), true, 1.0], [Vector2i(844, 390), true, 1.25], [Vector2i(667, 375), true, 1.25], [Vector2i(390, 844), true, 1.0]]:
		root.size = q[0]; Controls.touch = q[1]; Settings.text = q[2]; Settings.apply(); if q[1]: root.content_scale_factor = 1.5 * q[2]
		await frames(3); var bad := 0; var most := 0
		for i in 24:
			await face(far, Pointer.door(n), i * 15); var t: Array = g.hud.taken; var k := t.find_custom(func(r): return r.size.is_equal_approx(Vector2.ONE * Pointer.SIZE * Pointer.big() * 2)); if k < 0: continue
			most += 1; bad += int(not g.hud.c.get_rect().encloses(t[k]) or range(t.size()).any(func(j): return j != k and t[j].intersects(t[k])))
		check(most == 24 and bad == 0, "%s 文字 %.2f: 何にも重ならない (出た %d、重なった %d)" % [q[0], q[2], most, bad])
	Controls.touch = false; Settings.text = text0; root.size = size0; Settings.apply()
