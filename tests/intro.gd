extends "res://tests/play.gd"
# 閉じた場所の相手の、登場の場面 (core/intro.gd): いつ流れるか、飛ばしても見終えても元の視点に戻るか、カメラが岩の中に入らないか
var p: Planet; var n: Node3D; var i: Intro

func run() -> void:
	await boot(); p = planet("地球"); i = g.intro; i.tied = false; Intro.shows = true
	n = p.ruins[range(p.ruins.size()).filter(func(k: int) -> bool: return Monsters.guard(p, k) == "氷晶兵")[0]]
	await land(p, n.position + n.basis.z * 150)
	await parts()
func parts() -> void: await whole(); await around(); await skip(); await once()

func at(z: float, x := 0.0) -> Vector3: return n.position + n.basis.z * z + n.basis.x * x
func ward() -> Ward: var all := g.monsters.list.filter(func(f: Monsters.Foe) -> bool: return f is Ward and f.kind == "氷晶兵"); return all[0] if all else null
# 石室の中に立ってから、番人のそばまで歩く。fresh なら、まだ見ていない
func enter(fresh := true) -> void:
	if fresh: g.monsters._back.clear()
	await stand(at(34)); g.monsters.clear(); g.monsters.facing = null; if fresh: g.monsters._known.clear()
	g.walker.facing = -n.basis.z; g.walker.pitch = 0; await secs(.6)
	press(KEY_W, true); await until(func() -> bool: return i.on or g.walker.pos.distance_to(p.position + n.position) < 26, 6); press(KEY_W, false)
func eye() -> Transform3D: return g.cam.transform.translated(-p.position)
func same(a: Transform3D, b: Transform3D, name: String) -> void: check(a.origin.distance_to(b.origin) < .06 and a.basis.z.distance_to(b.basis.z) < .01, "%s、場所と向きと高さが元どおり (%.3f m)" % [name, a.origin.distance_to(b.origin)])
func in_stone(c: Vector3) -> bool:   # 石室の座標のカメラが、床・壁・天井・奥の石柱の中か
	var r := Vector2(c.x, c.z).length(); var gate := c.z > 0 and absf(c.x) < Planet.GATE - .3 and c.y < 12.5
	return c.y < Crypt.FLOOR + .3 or not gate and (r > Crypt.APO - .5 or c.y > Crypt.roof(r) - .5) or AABB(Vector3(-3, 0, -29), Vector3(6, 22.5, 6)).has_point(c)

func whole() -> void:
	title = "出会うまで"; g.monsters._known.clear(); await stand(at(52)); g.monsters.clear(); await secs(.6); var v := ward(); check(v.debut != null and not v.visible and not i.on, "入口から見通せても、始まらない。番人の姿はまだない"); g.walker.pos = p.position + at(33); await secs(.5); check(not i.on and v.asleep, "部屋に入っただけでも、始まらない")
	g.monsters._hit(v, 1e6, 400); check(v.stage == 0 and v.asleep and g.monsters.ahead(at(33) + n.basis.y * 3, -n.basis.z, 100) == null, "姿のない間は、狙えず、技も効かない")
	title = "終わりまで見る"; await enter(); check(i.on, "そばまで来ると、場面が始まる"); if not i.on: return
	var was := g.walker.eye(p).translated(-p.position); var w := ward(); var bad := 0; var near := INF; var calm := true; var t := 0.0; var jump := 0.0; var last := eye().origin; var hidden := true
	while i.on and t < 12:
		await frames(1); t += 1 / 60.0; var c := n.basis.inverse() * (eye().origin - n.position); bad += int(in_stone(c)); near = minf(near, Vector2(c.x, c.z).length())
		calm = calm and w.act == "" and w.moves == 0 and g.walker.vel.length() < .01
		if i._back > 0: jump = maxf(jump, last.distance_to(eye().origin))
		if i.on and t > .1: hidden = hidden and not g.hud.book.visible
		last = eye().origin
	check(t >= 5 and t <= 8.2, "長さは 5〜8 秒 (%.1f)" % t); eq(bad, 0, "どのコマも、カメラは岩の外"); check(near > 11, "番人の体にも入らない (%.1f m)" % near); check(calm, "その間、番人は攻めず、人は動かない"); check(hidden, "技の印を隠す")
	check(jump < 1.6, "戻りはなめらか (1 コマに %.2f m)" % jump); await frames(2); same(eye(), was, "見終えると"); check(g.hud.book.visible and w.visible and not w.asleep, "印が戻り、番人は起きている")
	var quiet := 0.0; g.walker.pos = p.position + at(30)
	while w.act == "" and quiet < 12: await frames(1); quiet += 1 / 60.0
	check(quiet > 1, "終わってから 1 秒は襲われない (%.1f 秒)" % quiet); check(w.act == "warn", "そのあとは、いつもどおり攻めてくる")

# どこから近づいても、カメラは岩の外
func around() -> void:
	title = "まわり"
	for a: float in [-.5, 1.2, 2.2, 2.9, 3.4, 4.6]:
		g.monsters._known.clear(); var o := Basis(n.basis.y, a) * n.basis.z; await stand(n.position + o * 31); g.monsters.clear(); g.monsters.facing = null; await secs(.4); g.walker.pos = p.position + n.position + o * 27; var was := g.walker.eye(p).translated(-p.position); await until(func() -> bool: return i.on, 2)
		check(i.on, "%.1f の向きから出会う" % a); var bad := 0; was = g.walker.eye(p).translated(-p.position); await until(func() -> bool: bad += int(in_stone(n.basis.inverse() * (eye().origin - n.position))); return not i.on, 12); eq(bad, 0, "カメラは岩の外"); await frames(2); same(eye(), was, "見終えると")

func skip() -> void:
	title = "飛ばす"
	for k: Key in [KEY_Q, KEY_SPACE, KEY_M]:
		await enter(); check(i.on, "始まる"); var was := g.walker.eye(p).translated(-p.position); var casts := g.magic.casts
		await tap(k); check(i.on and i._back < 0, "始まってすぐは飛ばない"); await secs(.6); await tap(k); check(i._back >= 0, "0.5 秒たてば飛ぶ"); await secs(Intro.BACK + .1)
		check(not i.on and g.magic.casts == casts and not g.hud.covered(), "技も地図も出ない"); same(eye(), was, "飛ばすと"); near_eq(g.cam.fov, 75, .5, "画角も戻る"); near_eq(g.walker.tall, Walker.EYE, .01, "目の高さ")
		var w := ward(); check(w.visible and w._up == 1 and w._own.all(func(q: Variant) -> bool: return not is_instance_valid(q)), "番人は立ち、氷は片づいている"); await secs(1); check(w.act == "", "1 秒は襲われない")
	title = "押しっぱなしと連打"; await enter(); press(KEY_W, true); await secs(1); check(i.on and i._back < 0, "走るボタンを押したままでは、飛ばない"); press(KEY_W, false)
	for k in 2: var j := InputEventJoypadMotion.new(); j.axis = JOY_AXIS_TRIGGER_RIGHT; j.axis_value = .9 - k * .1; i._pull[j.axis] = true; i.press(j)
	check(i._back < 0, "引き金を引いたままでも、飛ばない"); await secs(.6); await tap(KEY_Q); check(i._back >= 0, "離して、新しく押せば飛ぶ"); await secs(1)
	await enter(); while i.t < 1.3: await tap(KEY_Q); await secs(.1)
	check(i.on and i._back < 0, "始まる前からの連打では、飛ばない"); await secs(.6); await tap(KEY_Q); check(i._back >= 0, "間をあけて押せば飛ぶ"); await secs(1)
	title = "触れて飛ばす"; await enter(); await secs(.6); var casts := g.magic.casts; var e := InputEventScreenTouch.new(); e.position = g.hud.c.size + Vector2(-150, -150); e.pressed = true; Input.parse_input_event(e); await frames(2)
	check(i._back >= 0 and g.magic.casts == casts, "「技」のある所に触れても、飛ばすだけ"); e = e.duplicate(); e.pressed = false; Input.parse_input_event(e); await secs(1.2); eq(g.magic.casts, casts, "離しても技は出ない"); Controls.touch = false; g._fit_scale()

func once() -> void:
	title = "一度ずつ"; await enter(); check(i.on, "初めて"); await secs(.6); await tap(KEY_Q); await secs(1.2); check(g.monsters._known.has(ward().ward), "見たことを覚える")
	await enter(false); var w := ward(); check(not i.on and w.visible and w.debut == null and g.monsters.facing == w, "倒さずにまた出会うと、場面はなく、いつもの姿がいる")
	w.asleep = false; for k in 3: w.act = ""; w.strike(1e9, 100 + k); w.act = ""
	check(w.dying >= 0, "倒した"); await secs(Ward.FALL + .5); check(g.monsters._known.is_empty(), "倒すと、見たことを忘れる")
	await stand(at(34)); await secs(.3); press(KEY_W, true); await secs(1.5); press(KEY_W, false); check(not i.on and g.monsters.facing == null, "戻るまでは、場面も開始用の曲も流れない")
	await stand(at(62)); await frames(3); g.monsters._clock += Monsters.AGAIN + 1; await secs(.3); await enter(false); check(i.on, "また現れた後に出会うと、流れる"); await secs(.6); await tap(KEY_Q); await secs(1.2)
