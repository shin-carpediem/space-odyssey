extends "res://tests/enter.gd"
# 閉じた場所の相手に照準を合わせ、本物の技を唱えると届くか。外の山には跡が残らず、そのあとも歩いて出入りできるか。残りの相手は reach_far.gd と reach_city.gd
# PLACE=void などで一か所だけ。FULL=1 で、見上げ、足もと、壁ごし、隕石と再生も放って表を出す
const ORDER := ["万象再生", "巨星隕墜", "蒼穹貫光", "天断大刃", "万剣降臨", "岩塊崩落", "暗黒太陽崩壊", "次元断裂", "千樹縛鎖"]
var f: Monsters.Foe; var c: Cave; var ruin: Node3D; var stand_: Callable; var spot: Vector3
func places() -> Array: return ["void", "canyon"]
func eye() -> Vector3: return g.magic._eye()
func put(q: Vector3) -> void: var d := q.normalized(); g.walker.place(p.position + d * (p.R + p.wade(d, q.length())), g.walker.facing); g.walker.grounded = true; g.walker.dodging = 0; await frames(2)
func fresh() -> void:
	f.hp = f.LIFE; f.stage = 0; f.dying = -1; f.hurt = 0; g.magic.chain = 0; g.magic._last = null; g.magic._chain_t = 0; if f is Denizen: f._felt.clear()
	if f is Umbra: f._ripple = -1
	if f is Ward: f.slam = 1e9; f.act = ""; f.left = 0; f._felt.clear(); Engine.time_scale = 1   # 殻を閉じている間は、何も通さない
func sweep_() -> void:
	for s in get_nodes_in_group("spell") + get_nodes_in_group("meteor"): s.queue_free()
	await frames(2)
func open_(yes: bool) -> void: if f is Umbra: f.act = "open" if yes else ""; f.t = 0; f._gape = 1.0 if yes else 0.0
func cast(n: String) -> Node3D:
	g.hud.msgs.clear(); g.magic.current = g.magic.spells.filter(func(s): return s.name == n)[0]; g.magic.cast(); await frames(1); var st := get_nodes_in_group("spell"); return st[-1] if st else null
func lands(n: String, sec := 6.0, hold := "") -> Array:   # [届いたか, 舞台の所]
	fresh(); var s := await cast(n); var at: Vector3 = s.position if s else Vector3.INF; var hit := false
	for i in int(sec * 60):
		if hold: open_(hold == "開")
		await process_frame
		if f.hp < f.LIFE or f.dying >= 0 or f is Umbra and f._ripple >= 0 and f._ripple < .3: hit = true; break
	await sweep_(); return [hit, at]
func run() -> void:
	await boot(); p = planet("地球")
	for q: String in [OS.get_environment("PLACE")] if OS.get_environment("PLACE") else places(): await one(q)
func one(place_: String) -> void:
	var full := OS.get_environment("FULL") != ""; title = "技が届く " + place_; ruin = null; c = null; way.clear_points(); var path := []; var mouth: Vector3; var out: Vector3
	for i in p.ruins.size(): if Monsters.guard(p, i) == place_: ruin = p.ruins[i]
	if ruin: path = [Planet.HALL + 4, 26.0].map(func(z: float) -> Vector3: return ruin.position + ruin.basis * Vector3(0, 3, z)); mouth = path[0]; out = ruin.basis.z
	else:
		if place_ == "gears": p.works.make(true)
		if place_ == "lumen": p.lumen.make()
		for q: Array in p.dwellers: if q[0].song == place_ or place_ == "lumen" and q[0] is Lumen.Above: c = q[0]
		var w: Cave = p.lumen.well if place_ == "lumen" else c; var n := 1; while n < mini(w.path.size() - 1, Pamukkale.LEDGE) and w.path[n].w < 10: n += 1
		mouth = w.mouth; out = w.out; path = range(n + 1).map(func(i: int) -> Vector3: return w.node.transform * w._at(i))
	var up := mouth.normalized(); var flat := out.slide(up).normalized(); way.add_point(mouth + flat * 14); for q: Vector3 in path: way.add_point(q)
	await land(p, (mouth + flat * 90).normalized()); g.monsters._back.clear(); g.monsters.clear(); g.fauna.wait = 1e9
	var total := 0.0; if c: for k in c.path.size() - 1: total += c._at(k).distance_to(c._at(k + 1))
	var look_in := func() -> void:
		if place_ == "lumen": p.lumen.show_(g, true); g.walker.pos = p.position + p.lumen.transform * p.lumen.in_town(Lumen.FIELD + Vector3(0, 0, 25)).origin; g.walker.grounded = true
		elif ruin: await put(ruin.position + ruin.basis * Vector3(0, 3, 21))
		else: await put(c.along(total - 8))
	await look_in.call(); await secs(1); f = g.monsters.list.filter(func(q): return q.ward != "" and (ruin and q.home == ruin.position or c and q is Denizen and q.cave == c))[0]
	if f is Denizen: await until(func(): return f.prepared(), 60); f.wake(); await secs(f.wake_sec + .3)
	else: f.asleep = false; f.slam = 1e9; await secs(3)
	var ok := false; var saw := func() -> bool: return f.shown(eye()) and g.monsters.ahead(eye(), g.magic._look(), 400) == f and eye().distance_to(f.heart()) > 6
	if c and place_ != "lumen":
		for back in range(2, 40, 2):
			for side in [0.0, 4.0, -4.0, 8.0, -8.0]:
				await put(c.along(total - back) + c.node.basis.x * side); await look(f.heart()); await frames(1); ok = saw.call()
				if ok: break
			if ok: break
	else: await look(f.heart()); await frames(2); ok = saw.call()
	spot = g.walker.pos - p.position; print("立つ所 狙える %s 隔たり %.1f m" % [ok, eye().distance_to(f.heart())]); check(ok, "狙える")
	var back_ := func() -> void: g.walker.pos = p.position + spot; g.walker.vel = Vector3.ZERO; g.walker.rise = 0; g.walker.grounded = true; await frames(1)
	var marks := [p.craters.size(), p.scars.trenches.duplicate(true), p.scars.wrecks.duplicate(true), p.scars.broken.size()]; var home_ := func(q: Vector3) -> float: return q.length() - f.heart().length()
	for hold: String in (["閉", "開"] if f is Umbra else [""]):
		for way_: String in ["正面", "見上げ", "足もと"] if full else ["正面"]:
			var line := []
			for n: String in ORDER if full else ORDER.slice(2):
				await back_.call(); await look(f.heart()); if way_ == "見上げ": g.walker.pitch = .8
				if way_ == "足もと": g.walker.pitch = -1.0
				await frames(2); if hold: open_(hold == "開")
				var r := await lands(n, 6.0 if n != "万象再生" else 1.0, hold); var at: Vector3 = r[1]; if way_ == "正面" and ORDER.find(n) > 1: check(r[0], n + " が届く " + hold)
				line.append("%s %s%s" % [n.left(2), "○" if r[0] else "×", "" if at == Vector3.INF else " (%+.0fm%s)" % [home_.call(at), "" if not c or c.into(at + at.normalized()) >= 0 else " 外"]])
			print("表 %s%s %s: %s" % [place_, hold, way_, " / ".join(line)])
	# 壁の向こう
	var hid := Vector3.INF
	if not full: pass
	elif ruin: hid = ruin.position + ruin.basis * Vector3(Planet.HALL + 8, 3, 0)
	elif place_ != "lumen":
		for b in range(2, 60, 2): await put(c.along(total - b)); if not f._clear(eye(), f.heart(), 5): hid = g.walker.pos - p.position; break
	if hid != Vector3.INF:
		await put(hid); var far := eye().distance_to(f.heart()); var line := []
		for n: String in ORDER.slice(1): await put(hid); await look(f.heart()); var r := await lands(n); line.append(n.left(2) + (" 当たる" if r[0] else " 届かない"))
		print("壁ごし %s %.0f m: %s" % [place_, far, " / ".join(line)])
	await secs(1); var bites := 0; var outside := 0
	for h in p.grand.hosts.values(): for b: Array in h.bites: bites += 1; if not p.caves.any(inner.bind(b)): outside += 1; print("外の欠け %s %s 半径 %.2f" % [h.id, h.at.affine_inverse() * (b[0] as Vector3), b[1]])
	var same: bool = marks[1] == p.scars.trenches and marks[2] == p.scars.wrecks; print("跡 穴 %d→%d 溝と汚れが同じ %s 壊れた物 %d→%d 欠け %d うち洞窟の外 %d" % [marks[0], p.craters.size(), same, marks[3], p.scars.broken.size(), bites, outside])
	if c: check(same and p.craters.size() == marks[0] and outside == 0, "外の山には、穴も跡も欠けも残らない")
	if f is Umbra or f is Breather: await kill()
	g.monsters.clear()
	if p.lumen.inside(): p.lumen.show_(g, false)
	await place(mouth + flat * 16); for how: String in ["歩", "走"]: await go(how, 0.0, true); await go(how, 0.0, false)
# 欠け b は、洞窟 q の内側の面に付いたか。into は道に沿った太さのおおよそなので、くぼんだ壁や天井は、その外へ出る。入口より奥で、中の道から見えれば内側
func inner(q: Cave, b: Array) -> bool:
	var at: Vector3 = b[0]; if q.into(at) >= 0: return true
	if (at - q.mouth).dot(q.out) >= 0: return false
	at += (b[3] as Vector3).normalized() * .25; var s := 0.0; var from := q.along(0)
	while s < 400:
		if from.distance_to(at) < 30 and p.rocks.sight(from, at, 0).distance_to(at) < .05: return true
		s += 2; var next := q.along(s); if next == from: break
		from = next
	return false
func kill() -> void:
	f.hp = f.LIFE; f.stage = 0; f.dying = -1; var t := 0; var casts := 0; var i := 2; var at := []
	while f.dying < 0 and t < 60 * 180:
		if t % 120 == 0: g.walker.pos = p.position + spot; g.walker.vel = Vector3.ZERO; g.walker.grounded = true; await look(f.heart()); await cast(ORDER[i]); casts += 1; i = 2 + (i - 1) % 7
		var s: int = f.stage; await process_frame; t += 1; if f.stage != s: at.append("%d段 %.0f秒" % [f.stage, t / 60.0])
	print("倒しきり %s: %s %.0f 秒 %d 発 %s" % [title, f.dying >= 0, t / 60.0, casts, at]); check(f.dying >= 0, "本物の技だけで倒しきれる")
