extends "res://tests/play.gd"
# 方角の矢印 (ui/pointer.gd)。閉じた場所では、そこの敵。外では、怪物がまだいる、いちばん近い場所の入口。向き、消えるとき、置き場所
var p: Planet; var o: Pointer
func run() -> void:
	angles(); await boot(); p = planet("地球"); o = g.hud.pointer; g.fauna.wait = 1e9
	await outside(); await lairs(); await crypt(); await caves(); await room()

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
	title = "外"; var n: Node3D = p.ruins[1]; var far := n.position + n.basis.z * 400; await land(p, meadow(p, far)); await face(far, door(n), 90); await wait_lit(true, "遺構の方角が出る")
	check(o.goal == Pointer.Goal.LAIR and o.seek(g)[1] == door(n), "いちばん近い遺構"); check(Vector2.from_angle(o.turn).x < -.8 and o.at.x < g.hud.c.size.x / 2, "右を向けば、左を指す %.2f" % o.turn)
	g.hud.listening = true; g.hud.drawn.clear(); await look(n.position + n.basis.y * 50); await secs(.5); check(not g.hud.drawn.any(func(t): return t.contains("遺構")), "名は出ない"); g.hud.listening = false; check(o.lit == 1, "遠くに見えるだけなら、消えない")
	check(Vector2.from_angle(o.turn).y > .8, "正面にあれば、上から下を指す")
	await face(n.position + n.basis.z * 90, door(n)); await wait_lit(false, "着いて入口が見えていれば、消える"); await face(n.position + n.basis.z * 90, door(n), 150); await wait_lit(true, "着いても、背を向ければ出る")
	await face(n.position - n.basis.z * 80, n.position); await wait_lit(true, "うらからは、入口が見えないので出る")
	var d := Pointer.way(p, n.position.normalized() * (p.R + 2), n.basis.x * 900 - n.position); check(absf(d.dot(n.position.normalized())) < .1, "星のうら側の遺構は、地面の下でなく、地平を指す")
	var c := p.cities[0]; await stand(c.center * p.R); await secs(1); eq(o.seek(g)[0], Pointer.Goal.NONE, "街の中"); await wait_lit(false, "街の中では消える")
	await stand(far); await boarded(); await secs(1); eq(o.seek(g)[0], Pointer.Goal.LAIR, "鳥の上でも出る"); await land(p, meadow(p, far))

func door(n: Node3D) -> Vector3: return n.transform * Vector3(0, 6, Planet.HALL + 4)
# 怪物の棲む場所の全部 (遺構と洞窟) から、まだ倒されていない、いちばん近い所を選ぶ
func lairs() -> void:
	title = "外で指す場所"; var mo := g.monsters; var all := mo.lairs(p); eq(all.size(), p.ruins.size() + p.dwellers.size(), "遺構も洞窟も入っている"); check(p.ruins.size() == 3 and p.dwellers.size() >= 2, "遺構3か所と、洞窟"); g.set_process(false); mo.clear(); mo.wait = 1e9
	var from := func(at: Vector3) -> Array: g.walker.place(p.position + at, g.walker.facing); return o.seek(g)
	var nearest := func(at: Vector3) -> Vector3: return mo.lairs(p).reduce(func(a, b): return b if b[0].distance_to(at) < a[0].distance_to(at) else a)[0]
	for i in all.size():
		var q: Array = all[i]; var at: Vector3 = q[0] + q[1] * 400; var cave := i - p.ruins.size(); var key := "cave:%d" % cave if cave >= 0 else "%d:%d:%d" % [p.sys_id, p.body.index, i]; var what := "%s: " % key
		eq(from.call(at).slice(0, 2), [Pointer.Goal.LAIR, q[0]], what + "そばでは、そこを指す")
		if cave >= 0:
			mo.tick(p, at.normalized() * q[0].length(), 0); mo.tick(p, q[0], .05); var f: Denizen = mo.list.filter(func(d): return d.ward == key)[0]; f.stage = 3; f.dying = 0; mo.tick(p, q[0], 0); check(from.call(at)[1] != q[0], what + "倒れたら、すぐ指さない"); f.dying = f.gone; mo.tick(p, q[0], .05)
			check(mo.list.is_empty() and from.call(at)[1] == nearest.call(at) and from.call(at)[1] != q[0], what + "倒したあとは、次に近い所"); mo._clock += Monsters.AGAIN + 1
		else: mo._back[key] = mo._clock + 1; check(from.call(at)[1] == nearest.call(at) and from.call(at)[1] != q[0], what + "倒したあとは、次に近い所"); mo._clock += 2
		eq(from.call(at)[1], q[0], what + "戻って来れば、また指す")
	for i in p.ruins.size(): mo._back["%d:%d:%d" % [p.sys_id, p.body.index, i]] = mo._clock + 1e6
	for i in p.dwellers.size(): mo._back["cave:%d" % i] = mo._clock + 1
	eq(from.call(all[0][0] + all[0][1] * 400), [Pointer.Goal.NONE], "みな倒して、戻っていなければ、出ない"); mo._clock += 2; check(from.call(all[0][0])[1] in p.dwellers.map(func(d): return d[0].mouth), "洞窟だけ戻れば、遠くても洞窟")
	g.monsters._back.erase("%d:%d:0" % [p.sys_id, p.body.index]); for i in range(1, p.dwellers.size()): mo._back["cave:%d" % i] = mo._clock + 1e6
	var a: Vector3 = all[0][0]; var b: Vector3 = all[p.ruins.size()][0]; var mid := func(k: float) -> Vector3: return a.normalized().slerp(b.normalized(), k) * p.R
	from.call(mid.call(.2)); var first := o._door; var hops := 0; for i in 40: hops += int(from.call(mid.call(.5 + (.01 if i % 2 else -.01)))[1] != first)
	eq([first, hops], [a, 0], "同じくらいの隔たりでは、行ったり来たりしない"); check(from.call(mid.call(.7))[1] == b and from.call(mid.call(.51))[1] == b, "はっきり近い所ができれば移り、また留まる")
	mo._back.clear(); g.set_process(true)
	for q: Array in all:   # 外から、入口をくぐって中へ。途中で、外の矢印が出ない
		var i := p.caves.find_custom(func(o: Cave) -> bool: return o.mouth == q[0]); var c: Cave = p.caves[i] if i >= 0 else null   # 同じ入口なら、地上の空洞が先 (lumen.gd)
		title = "くぐる " + (c.song if c else "遺構"); var most := 0.0; var s := 34.0; var up: Vector3 = q[0].normalized(); await stand(q[0] + q[1] * s); await secs(1); g.walker.facing = (-q[1]).slide(up).normalized(); g.walker.pitch = 0; await wait_lit(false, "正面に見えている")
		while s > -8:
			var at: Vector3 = q[0] + q[1] * s if s > 0 or not c else c.along(-s); var d := at.normalized(); g.walker.place(p.position + (d * (p.R + p.wade(d, at.length() + 1)) if c else at - up * 6), (-q[1]).slide(d).normalized()); g.walker.pitch = 0; await frames(3); if o.goal == Pointer.Goal.LAIR: most = maxf(most, o.lit)
			s -= .5
		eq(most, 0.0, "外の矢印は、一度も出ない"); mo.clear()
	for q: Array in p.dwellers:
		var c: Cave = q[0]; title = "入口 " + c.song; await stand(c.mouth + c.out * 25); await secs(1); await look(c.mouth); await wait_lit(false, "着いて入口が見えたら、消える"); g.walker.facing = -g.walker.facing; await wait_lit(true, "背を向ければ出る"); eq(o.goal, Pointer.Goal.LAIR)
		check(not o._visible([Pointer.Goal.LAIR, c.mouth, c.out], c.mouth - c.out * 40, p), "うらからは、見えていない"); mo.clear()

func crypt() -> void:
	title = "石室"; var n: Node3D = p.ruins[0]; var mid := n.position + n.basis.y * 7; await stand(n.position + n.basis.z * 60); await secs(.5); eq(o.seek(g)[0], Pointer.Goal.LAIR, "敷居の外では、入口"); var w: Ward = g.monsters.list.filter(func(f): return f is Ward and f.home.distance_to(n.position) < 1)[0]
	w.slam = 1e9; await face(n.position + n.basis.z * 27, mid, 90); check(o.seek(g)[0] == Pointer.Goal.BEAST and o.seek(g)[2] == w, "中では番人"); await wait_lit(true, "横を向けば出る"); eq(o.goal, Pointer.Goal.BEAST); check(Vector2.from_angle(o.turn).x < -.8, "右を向けば、左を指す")
	await look(w.heart()); await wait_lit(false, "見えていれば消える"); g.walker.pitch = 1.4; await secs(.6); check(o.lit > .5 and Vector2.from_angle(o.turn).y > .8, "見上げれば、下を指す"); g.walker.pitch = -1.4; await secs(1); check(o.lit > .5 and Vector2.from_angle(o.turn).y < -.8, "足もとを見れば、上を指す")
	w.asleep = false; w.slam = 1e9; await stand(n.position + n.basis.z * 70); await secs(.3); check(w.lead(g.walker.pos - p.position) == Vector3.ZERO and g.monsters.quarry(g.walker.pos - p.position) == null, "起きた番人も、外からは指さない")
	await face(n.position + n.basis.z * 27, mid, 90); w._die(); Engine.time_scale = 1; eq(o.seek(g)[0], Pointer.Goal.NONE, "倒せば出ない。中なので、外の場所も指さない"); await wait_lit(false, "消える"); g.monsters._back.clear(); g.monsters.clear()

func caves() -> void:
	for q: Array in p.dwellers.filter(func(d): return d[0] is not Lumen.Above and d[0] is not Aloft.Above):   # 光の街と浮いた街は、中にいる間だけ在る (tests/lumen.gd、tests/aloft.gd)
		var c: Cave = q[0]; title = "洞窟 " + c.song; var end := c.node.transform * c._at(c.path.size() - 1); var mouth := c.mouth - c.out * 4; var mo := g.monsters; g.set_process(false); mo.clear(); mo.wait = 1e9
		mo.tick(p, c.mouth + c.out * 6, .05); check(mo.list.any(func(f): return f is Denizen) and mo.quarry(c.mouth + c.out * 6) == null, "外からは指さない"); mo.tick(p, mouth, .05); var f: Denizen = mo.quarry(mouth)
		check(f != null and f.asleep and f.lead(mouth) != Vector3.ZERO, "入れば、指す"); var far := 0.0; for i in c.path.size() - 1: far += c._at(i).distance_to(c._at(i + 1))
		var off := 0; var early := 0; var most := 0.0; var s := 3.0
		while s < far - 1: var at := c.along(s); var to := f.lead(at); off += int(to != f.core() and (p.rocks.reach(at, at.direction_to(to), at.distance_to(to)) < at.distance_to(to) - .5 or c.into(to) < c.into(at) - 1)); var skew := rad_to_deg((to - at).angle_to(c.along(s + 4) - at)) if to != f.core() else 0.0; most = maxf(most, skew); early += int(s < f._room - 25 and (to == f.core() or f._open)); s += .5
		check(off <= 12 and most < 35, "入口から部屋まで、壁でなく、通れる先を指す (口のふちにかかる所 %d、通路の向きとの差は最大 %.0f 度)" % [off, most]); eq(early, 0, "部屋の口の手前まで歩く間、横の窓から見えても、一度も相手のほうへ向かない"); eq(f.lead(end), f.core(), "部屋では、相手を指す"); check(f is not Breather or f.lead(end) == f.home, "壁は、動きだすまで、部屋の奥としか言わない")
		f.lead(end); check(f.in_sight(end, f.core()) and not f.in_sight(c.mouth + c.out * 6, f.core()), "部屋では見え、外からは見えない"); f.lead(mouth); check(f is Breather or not f.in_sight(mouth, c.along(12)), "通路の先が画面に入っても、消えない"); f.wake(); check(mo.quarry(mouth) == f, "起きても指す"); f.dying = 0; check(mo.quarry(mouth) == null, "倒れれば指さない"); mo.clear(); g.set_process(true)
	title = "野の敵"; var far := p.ruins[1].position + p.ruins[1].basis.z * 400; await stand(far); var wild := g.monsters.spawn(p, "懸層岩", far + p.ruins[1].basis.x * 90, p.ruins[1].basis.x); check(wild.lead(far) == Vector3.ZERO and o.seek(g)[0] == Pointer.Goal.LAIR, "野の敵は指さない"); g.monsters.clear()

# どの向きを指す時も、板・ボタン・案内に重ならず、画面の中にある
func room() -> void:
	title = "置き場所"; var n: Node3D = p.ruins[1]; var far := n.position + n.basis.z * 400; var text0 := Settings.text; var size0 := root.size
	for q: Array in [[Vector2i(1600, 900), false, 1.0], [Vector2i(844, 390), true, 1.0], [Vector2i(844, 390), true, 1.25], [Vector2i(667, 375), true, 1.25], [Vector2i(390, 844), true, 1.0]]:
		root.size = q[0]; Controls.touch = q[1]; Settings.text = q[2]; Settings.apply(); if q[1]: root.content_scale_factor = 1.5 * q[2]
		await frames(3); var bad := 0; var most := 0
		for i in 24:
			await face(far, door(n), i * 15); var t: Array = g.hud.taken; var k := t.find_custom(func(r): return r.size.is_equal_approx(Vector2.ONE * Pointer.SIZE * Pointer.big() * 2)); if k < 0: continue
			most += 1; bad += int(not g.hud.c.get_rect().encloses(t[k]) or range(t.size()).any(func(j): return j != k and t[j].intersects(t[k])))
		check(most == 24 and bad == 0, "%s 文字 %.2f: 何にも重ならない (出た %d、重なった %d)" % [q[0], q[2], most, bad])
	Controls.touch = false; Settings.text = text0; root.size = size0; Settings.apply()
