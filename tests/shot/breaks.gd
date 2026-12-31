extends RefCounted
# 壊す技で一部が壊れた姿を、遊ぶときと同じ場所と仕組みで撮る。  ARGS='SHOW=遺産&WHO=ウルル' tests/shot/run.sh breaks 400
# SHOW: 遺産 (WHO に名前)、異物 (WHO に星の名)、木、柱、棚、扉、遺構、跡 (浅い跡)、溝 (技の通り道)。 N は続けて当てる回数、AIM は最初に狙う所の番号、NIGHT=1 で夜、HEAL=1 で回復の技で戻る途中も
var t: ShotStage; var g: Game; var p: Planet
var way := Vector3.ZERO   # 異物を見る側
const REACH := 70.0   # 技が一度に壊す半径の上限 (Arcana.REACH)

func run(stage: ShotStage) -> void:
	t = stage; var what := t.arg("SHOW", "木")
	if what in ["柱", "棚"]: await t.boot(false, true); g = t.g; t.m = g.magic; p = g.planets.filter(func(q): return q.landable and q.body.gem and q.body.name.contains(t.arg("WHO", "エウロパ")))[0]
	else: await t.start(); g = t.g; p = t.earth
	g.monsters.wait = 1e9; g.fauna.wait = 1e9; g.hud.help = false; g.hud.visible = false
	match what:
		"遺産": for who in t.arg("WHO", "ウルル").split(","): await wonder(who)
		"異物":
			await t.boarded()
			for who in t.arg("WHO", "金星").split(","):   # 海でなく、手前の丘に隠れない側 (marvel.gd と同じ) に降りる
				p = g.planets.filter(func(q): return q.body.name.contains(who))[0]; var n: Node3D = p.wonders[0]; var up := n.basis.y; var ways := range(24).map(func(i): return n.basis.x.rotated(up, i * TAU / 24))
				var tall := func(w: Vector3, far: float) -> float: return p.height((up + w * far / p.R).normalized())
				var seen := func(w: Vector3) -> float: return -INF if minf(tall.call(w, 240), tall.call(w, 120)) < p.sea + 4 else tall.call(w, 240) - maxf(tall.call(w, 180), tall.call(w, 120))
				way = ways.reduce(func(a, b): return b if seen.call(b) > seen.call(a) else a); await t.land(p, (up + way * 240 / p.R).normalized()); await wonder(n.get_meta("name")); await t.boarded()
		"木": await wood()
		"柱": await pillar(true); await pillar(false)
		"棚": await shelf()
		"扉": await door()
		"遺構": await ruin()
		"跡": await marks()
		"溝": await rents()
		"地面": await grounds()

func light(at: Vector3, to: Vector3) -> void:   # 見る側から、斜めに日を当てる
	var up := at.normalized(); var side := (at - to).slide(up).normalized(); side = side.rotated(up, .7)
	g.star.position = p.position + (-up if t.arg("NIGHT") != "" else (up + side * .9).normalized()) * g.star.position.distance_to(p.position)
func settle() -> void: await t.until(func(): return p.pending.is_empty() and p.done.is_empty() and p.grand._busy.is_empty(), 25); await t.secs(.6)
func calm() -> void: await t.until(func(): return p.grand._busy.is_empty(), 15); await t.secs(.1)
func view(at: Vector3, to: Vector3, lift := 0.0) -> void:   # lift: 木より上から見下ろす高さ
	for i in 24:
		await t.stand(at)
		if lift > 0: g.walker.pos += at.normalized() * lift; g.walker.grounded = false
		await t.look(to)
func snap(name: String, at: Vector3, to: Vector3, lift := 0.0) -> void: await view(at, to, lift); await t.shot(name)

# 唱えてから戻りきるまで
func back(name: String, at: Vector3, to: Vector3, lift := 0.0) -> void:
	if t.arg("HEAL") == "": return
	await t.cast("万象再生"); var born := p.reborn
	if born == null: print("NG 戻らない"); return
	for sec in [4.5, 7.5, 10.5, 13.5]:
		while is_instance_valid(born) and born.now < sec: await t.process_frame
		await view(at, to, lift); Engine.time_scale = 0; await t.shot("%s_4戻る%04.1f" % [name, sec]); Engine.time_scale = 1
	await t.secs(5); await snap(name + "_5戻った後", at, to, lift)

func wonder(who: String) -> void:
	var n: MeshInstance3D = p.wonders.filter(func(q): return q.get_meta("name") == who)[0]; var r: float = n.get_meta("r"); var top := n.mesh.get_aabb().end.y if way == Vector3.ZERO else float(n.get_meta("top")); var id: String = p.grand.name_of("wonder:" + who + ("" if p == t.earth else "#0")); var all: Array = p.grand.hosts.values().filter(func(q): return q.id.begins_with(id)); var h: Breakage.Host = all[0]
	var up := n.position.normalized(); var east := up.cross(Vector3(.3, .8, .5)).normalized(); var side := east; var best := INF
	var face := way if way != Vector3.ZERO else n.basis.z if p.pools.any(func(q): return q.node == n) else Vector3.ZERO   # 滝は正面から
	if Wonders.SITES.any(func(q): return q[0] == who and q[3] == "氷河"): face = n.basis.x   # 氷の壁は +x の端 (icefield.gd)
	for i in 24:   # 手前が低く開けた側に立つ
		var d := east.rotated(up, i * TAU / 24); var high := -INF
		for k in 6: high = maxf(high, p.ground((n.position + d * r * (1 + k * .3)).normalized()))
		if face != Vector3.ZERO: high = -d.dot(face)
		if high < best: best = high; side = d
	var at := n.position + side * (r * float(t.arg("FAR", "1.9")) + 30); var to := n.position + up * top * .4; var lift := float(t.arg("UP", str(top * .3))); light(at, to); await view(at, to, lift); await settle()
	await snap(who + "_0無傷", at, to, lift); var eye := at + up * lift; var w := p.grand
	var blow := func(i: int) -> void:   # 見えている所へ、遊ぶときと同じ半径で
		var aim: Vector3 = n.position + up * top * [.3, .6, .15, .45, .8][i % 5] + side.cross(up) * sin(i * 2.4) * r * .6; var hit := w.ray(eye, (aim - eye).normalized(), 2000)
		for k in 40:   # 輪の穴のように、狙った先が素通しなら、近くの見えている所へ
			if hit != Vector3.INF: break
			hit = w.ray(eye, (aim + (side.cross(up) * cos(k * 2.4) + up * sin(k * 2.4)) * k * top * .02 - eye).normalized(), 2000)
		w.strike(hit if hit != Vector3.INF else aim, REACH)
	var first := int(t.arg("AIM", "0")); blow.call(first); var slow := 0; var t0 := Time.get_ticks_msec()
	while all.all(func(q): return q.bites.is_empty()) and Time.get_ticks_msec() - t0 < 5000: var a := Time.get_ticks_msec(); await t.process_frame; slow = maxi(slow, Time.get_ticks_msec() - a)
	for q: Breakage.Host in all: if not q.bites.is_empty(): h = q
	print("%s: 欠けるまで %d ミリ秒、いちばん長い一コマ %d ミリ秒" % [who, Time.get_ticks_msec() - t0, slow])
	await t.secs(.35); await snap(who + "_1その時", at, to, lift); await t.secs(3); await snap(who + "_2一度", at, to, lift)
	if not h.bites.is_empty():   # 割れ口を近くから
		var into := h.at.affine_inverse(); var seen := h.bites.filter(func(q): return not h.solid.veiled(into * q[0], (into.basis * q[3]).normalized(), 14)); print("%s: 欠け %d、水の外 %d 秒" % [who, h.bites.size(), seen.size()])
		if seen.is_empty(): seen = h.bites.duplicate()
		seen.sort_custom(func(a, c): return a[1] > c[1]); var b: Array = seen[0]; var out: Vector3 = b[3].normalized(); out = (out.slide(up).normalized() if out.slide(up).length() > .2 else side) * (b[1] * 2.2 + 12); var turn := 0
		while turn < 11 and (h.solid.inside(h.at.affine_inverse() * (b[0] + out.rotated(up, turn * .5))) >= 0 or w.ray(b[0] + out.rotated(up, turn * .5), -out.rotated(up, turn * .5).normalized(), out.length() - b[1] - 1) != Vector3.INF): turn += 1   # 物の中や陰に立たない
		await snap(who + "_2近く", b[0] + out.rotated(up, turn * .5), b[0], maxf((b[0] - n.position).dot(up), 0))
	for i in int(t.arg("N", "14")): blow.call(first + i + 1); await calm()
	await t.secs(4); await snap(who + "_3何度も", at, to, lift); print("%s: 欠け %d 秒" % [who, h.bites.size()]); await back(who, at, to, lift)

func wood() -> void:
	var spot := t.meadow(p, Planet.latlon(20, 60)) * p.R; await view(spot, spot + spot.cross(Vector3.UP)); await settle()
	var all := p.things_near(spot, 400).filter(func(f): return f.kind == Fragile.TREE); var best := spot; var most := -1
	for f in all.slice(0, 80): var n: int = all.filter(func(q): return q.pos().distance_to(f.pos()) < 40).size(); if n > most: most = n; best = f.pos()
	var out := (best - spot).normalized(); var at := best - out * 24; var to := best + best.normalized() * 3; light(at, to); await view(at, to); await settle(); await t.until(func(): return p.stumps._wanted.is_empty() and p.stumps._making == null, 20)
	await snap("木_0無傷", at, to); t.m._break(p, all.filter(func(f): return f.pos().distance_to(best) < 22), true, at + out * 6, 40)   # 狙いは丘の向こうへ抜けるので、技と同じ入口から、見えている木立へ
	await t.secs(.15); await t.shot("木_1その時"); await t.secs(4); await snap("木_2そのあと", at, to)
	var cut := all.filter(func(f): return p.stumps.standing.has(f.id)); cut.sort_custom(func(a, b): return a.pos().distance_to(at) < b.pos().distance_to(at)); print("折れた木 %d 秒" % cut.size())
	for i in mini(cut.size(), 2): var q: Vector3 = cut[i].pos(); await snap("木_3根もと%d" % i, q + (at - q).slide(q.normalized()).normalized() * 4, q + q.normalized() * .6)
	await back("木", at, to)
	var rock: Array = p.things_near(at, 500).filter(func(f): return f.kind == Fragile.ROCK and f.shown); rock.sort_custom(func(a, b): return a.at.basis.get_scale().x > b.at.basis.get_scale().x)
	for i in mini(rock.size(), 1):
		var f: Fragile = rock[i]; var k := f.at.basis.get_scale().x; var q := f.pos(); var a := q + (at - q).slide(q.normalized()).normalized() * (k * 3 + 4); light(a, q); await snap("岩%d_0無傷" % i, a, q + q.normalized() * k)
		t.m._break(p, [f], false, a, 20); await t.secs(.4); await t.shot("岩%d_1その時" % i); await t.secs(4); await snap("岩%d_2そのあと" % i, a, q + q.normalized() * k)

func marks() -> void:
	var spot := t.meadow(p, Planet.latlon(50, 60)) * p.R; var up := spot.normalized(); var side := up.cross(Vector3.UP).normalized(); light(spot, spot + side); var i := 0
	for q in [["くぼみ", Scars.Mark.HOLLOW], ["割れた土", Scars.Mark.ROOTS], ["刺し跡", Scars.Mark.STABS]]:
		var to := (spot + side * 60).normalized(); to *= p.R + p.ground(to); await view(spot, to, 14); await settle()
		if i == 0: await snap("跡_0無傷", spot, to, 14)
		t.m._break(p, p.things_near(to, 50).filter(func(f): return not p.scars.has(f.id)), true, to, 50); p.wreck(to, 50, [] as Array[City], q[1]); i += 1
		await t.secs(4); await snap("跡_%d%s" % [i, q[0]], spot, to, 14); await snap("跡_%d%s近く" % [i, q[0]], to - side * 26, to, 1); p.mend(to, 100)

func pillar(slim: bool) -> void:
	var sun: Vector3 = (g.star.global_position - p.global_position).normalized(); var best: Gem.Pillar = null; var name := "柱細め" if slim else "柱峰"
	for q in p.gem.pillars: if q.thick > 0 and q.foot.normalized().dot(sun) > .4 and (q.h < 100 and q.h > 25) == slim and (best == null or (q.h / q.w > best.h / best.w if slim else q.h > best.h)): best = q
	var up := best.foot.normalized(); var side := up.cross(Vector3.UP).normalized(); var at := best.foot + side * (best.h * .7 + 12); var to := best.foot + best.up * best.h * .45; var lift := best.h * .35
	if g.near != p or not g.on_foot(): await t.land(p, (at + side * 40).normalized())
	light(at, to); await view(at, to, lift); await settle(); await snap(name + "_0無傷", at, to, lift)
	for i in 1 + int(t.arg("N", "8")):
		p.grand.strike(best.foot + best.up * best.h * [.5, .3, .7, .2, .6][i % 5] + (at - best.foot).slide(best.up).normalized().rotated(best.up, sin(i * 2.4)) * best.w, REACH if not slim else 30.0); await calm()
		if i == 0: await t.secs(.35); await snap(name + "_1その時", at, to, lift); await t.secs(3); await snap(name + "_2一度", at, to, lift); await near(name, best, "_2近く")
	await t.secs(4); await snap(name + "_3何度も", at, to, lift); await near(name, best, "_3近く"); await back(name, at, to, lift)
func near(name: String, q: Gem.Pillar, what: String) -> void:   # 欠けた角を近くから
	var h: Breakage.Host = p.grand.hosts.get(p.grand.name_of("pillar:%d" % p.gem.pillars.find(q)))
	if h == null or h.bites.is_empty(): print("NG 欠けていない"); return
	var b: Array = h.bites[-1]; print("%s: 欠け %d、半径 %s 秒" % [name, h.bites.size(), h.bites.map(func(c): return snappedf(c[1], .1))]); if b[2] < 0: b = h.bites[0]
	var out: Vector3 = b[3].slide(b[0].normalized()).normalized(); var eye: Vector3 = b[0] + out.rotated(b[0].normalized(), .5) * (b[1] * 2 + q.w * 2 + 4); await snap(name + what, eye, b[0], maxf(b[0].length() - p.R - p.ground(eye.normalized()), 0))

func door() -> void:
	var sun: Vector3 = (g.star.position - p.position).normalized(); var n: MeshInstance3D = p.doors.reduce(func(a, b): return a if a.position.normalized().dot(sun) > b.position.normalized().dot(sun) else b); var up := n.position.normalized()
	var at := n.position + n.basis.z * 9 + n.basis.x * 3; var to := n.position + up * 2.3; light(at, to); await view(at, to); await settle(); await snap("扉_0無傷", at, to)
	p.grand.strike(to + n.basis.z * 2 + n.basis.x * 2, 14); await calm(); await t.secs(.3); await snap("扉_1その時", at, to); await t.secs(3); await snap("扉_2一度", at, to)
	for i in 8: p.grand.strike(to + n.basis.z * 3 * (1 if i % 2 else -1) + n.basis.x * sin(i * 2.4) * 3, 40); await calm()
	await t.secs(4); await snap("扉_3何度も", at, to); await snap("扉_3裏", n.position - n.basis.z * 7 + n.basis.x * 3, to); await back("扉", at, to)

func ruin() -> void:
	var n := p.ruins[0]; var up := n.basis.y; var w := p.grand; var way := n.position + n.basis.z * 120 + n.basis.x * 24; var to := n.position + n.basis.z * 70 + up * 7; light(way, to); await view(way, to, 6); await settle(); await snap("参道_0無傷", way, to, 6)
	var ivy: Array = n.get_meta("ivy", []); var near := ivy.filter(func(q): return Vector2(q.x, q.y).length() < 50); var c: Vector2 = near[0] if near else Vector2(0, 44); var post := n.position + n.basis * Vector3(c.x, 8, c.y); var off := n.basis * Vector3(c.x, 0, c.y).normalized(); var close := post - up * 8 + off * 15
	light(close, post); await view(close, post); await settle(); await snap("蔦_0無傷", close, post); w.strike(post + off * 3, 20); await calm(); await t.secs(3.5); await snap("蔦_2一度", close, post)
	light(way, to); w.strike(n.position + n.basis.z * 80 + up * 7, 30); await calm(); await t.secs(.3); await snap("参道_1その時", way, to, 6); await t.secs(3); await snap("参道_2一度", way, to, 6)
	for i in 12: w.strike(n.position + n.basis.z * (55 + i * 6) + up * 7 + n.basis.x * sin(i * 2.4) * 12, REACH); await calm()
	for i in 6: w.strike(post + off * 3 + up * (i * 3 - 6), 40); await calm()
	await t.secs(4); await snap("参道_3何度も", way, to, 6); await snap("蔦_3何度も", close, post); var far := n.position + n.basis.z * 90 + n.basis.x * 70; await snap("石室_3何度も", far, n.position + up * 14, 12); await back("参道", way, to, 6)

func grounds() -> void:   # 雪、砂、草、火星などの地面の溝。雪と砂は、まわりもその色のまま
	for who in t.arg("WHO", "雪,砂,火星").split(","):
		var spot: Vector3; await t.boarded()
		if who in ["雪", "砂"]:
			var best := -INF; var img: Image = p.mat.get_shader_parameter("tex").get_image(); if img.is_compressed(): img.decompress()
			for i in 6000:   # 砂漠は、terrain.gdshader の dry がいちばん濃い所
				var d := Planet.latlon(rad_to_deg(asin(1 - i / 6000.0 * .04 if who == "雪" else lerpf(.33, .43, fposmod(i * .618, 1)))), i * 137.5); var h := p.height(d)
				if h < p.sea + 12 or p.normal_at(d).dot(d) < .985 or p.in_city(d, 300) or p.ruin_near(d * p.R, 300) or p.wonders.any(func(n): return n.position.normalized().distance_to(d) * p.R < 400): continue
				var uv := Vector2(d.x, d.z) * p.R * .00021; var k := img.get_pixel(int(fposmod(uv.x, 1) * img.get_width()), int(fposmod(uv.y, 1) * img.get_height())).r if who == "砂" else -h * .001
				if k > best: best = k; spot = d
			print("  %s: %.2f" % [who, best])
		elif who == "草": spot = t.meadow(p, Planet.latlon(50, 60))
		else: p = g.planets.filter(func(q): return q.body.name.contains(who))[0]; spot = t.meadow(p, Planet.latlon(20, 40))
		await t.land(p, spot); spot *= p.R; var up := spot.normalized(); var at := (spot + up.cross(Vector3.UP).normalized() * 90).normalized(); at *= p.R + p.ground(at); light(spot, at); await view(spot, at); await settle(); await snap(who + "_0前", spot, at, 25)
		await view(spot, at); await t.cast("天断大刃"); await t.secs(6); await snap(who + "_1後", spot, at, 12); await snap(who + "_2上から", spot, at, 45)
		var cuts: Array = p.craters.filter(func(c): return c is Trench)   # 溝の縁に立ち、向かいの壁と先の方を見る
		if cuts:
			var line: Trench = cuts[-1]; var core := line.core(spot.normalized()); var near := (core + (spot.normalized() - core).normalized() * line.r * 1.2 / p.R).normalized(); var end := line.a if line.a.distance_to(core) > line.b.distance_to(core) else line.b
			var ahead := (core.lerp(end, .45) - (spot.normalized() - core).normalized() * line.r * .6 / p.R).normalized(); g.ship.visible = false; await snap(who + "_3目の高さ", near * (p.R + p.ground(near)), ahead * (p.R + p.ground(ahead))); g.ship.visible = true

func rents() -> void:   # 三つの技の溝を、少し高い所から。一つずつ埋めて、同じ野で
	var spot := t.meadow(p, Planet.latlon(50, 60)) * p.R; var up := spot.normalized(); var side := up.cross(Vector3.UP).normalized(); var at := (spot + side * 90).normalized(); at *= p.R + p.ground(at); light(spot, at)
	for n in ["天断大刃", "蒼穹貫光", "次元断裂"]:
		await view(spot, at); await settle(); await snap(n + "_0前", spot, at, 12); await t.cast(n); await t.secs(2.6); await snap(n + "_1直後", spot, at, 12); await t.secs(6); await snap(n + "_2後", spot, at, 12); await snap(n + "_3上から", spot, at, 45)
		p.fill(spot, 3000, .1); await t.until(p.still, 5)

func shelf() -> void:   # 水晶の星の割れた棚。大きな物を一つ選んで、上から見下ろす
	var all := []; var step := 2.0 / (1 << p.max_depth - 2)
	for k in 6: for i in 12: all += Gem.ledges(p, Vector4i(k, p.max_depth - 2, i, i), -1 + i * step, -1 + i * step, step)
	all = all.filter(func(x): return not p.ruin_near(x.origin, 190) and p.doors.all(func(d): return d.position.distance_to(x.origin) > 24)); var x: Transform3D = all.reduce(func(a, b): return b if b.basis.y.length() > a.basis.y.length() else a); var s := x.basis.y.length(); var up := x.origin.normalized()
	var at := (x.origin + x.basis.x.normalized() * s * 2.4).normalized(); at *= p.R + p.ground(at); var to := x.origin + up * s * .2; light(at, to); await t.land(p, at.normalized()); await view(at, to, s * .7); await settle()
	await snap("棚_0無傷", at, to, s * .7); var w := p.grand; var eye := at + up * s * .7
	for i in 6:
		var hit := w.ray(eye, (to + up.cross(eye - to).normalized() * sin(i * 2.4) * s * .7 - eye).normalized(), 500); w.strike(hit if hit != Vector3.INF else to, REACH); await calm()
		if i in [0, 5]: await t.secs(.3); await snap("棚_%d%s" % [i + 1, "度その時"], at, to, s * .7); await t.secs(3); await snap("棚_%d%s" % [i + 1, "度"], at, to, s * .7)
	await back("棚", at, to, s * .7)
