extends RefCounted
# 守りの円を、走る・立つ・閉じる・受ける・消えるの順に撮る。 ARGS='SPELL=万剣降臨&FAR=90&HIGH=0' tests/shot/run.sh haven
# WEIGHT=1 で重さ: UNCAP=1 PHONE=1 ARGS='TOUCH=1&WEIGHT=1&FAR=30' tests/shot/run.sh haven   円のない前の版でも、同じものを測れる
# NIGHT=1 で夜、WORLD=火星 でほかの星、HIGH=400 で上空から、INSIDE=1 で円の中の住人 (番号) のそばから、AT=0.6,1.2 で技を放ってから撮る秒
# HUSH=1 で、街の中で技を使おうとしたとき (ほどける光と、暗くなる印)
var t: ShotStage; var g: Game; var p: Planet; var c: City; var pin := Vector3.ZERO; var goal := Vector3.ZERO

func run(stage: ShotStage) -> void:
	t = stage; await t.boot(false, false); g = t.g; t.m = g.magic; t.earth = t.planet("地球"); g.hud.help = false; g.monsters.wait = 1e9; g.fauna.wait = 1e9
	p = t.planet(t.arg("WORLD", "地球")); c = p.cities[int(t.arg("CITY", "0"))]; var far := float(t.arg("FAR", "90")); var high := float(t.arg("HIGH", "0"))
	if p != g.near: g.mode = g.Mode.FLY; await t.ship_at(p, off(c.span() + far), 30); g.ship.show_outside(); g.mode = g.Mode.WALK
	relight(-40.0 if t.arg("NIGHT", "") != "" else float(t.arg("SUN", "45")))
	g.ship.position = p.position - c.origin()   # 船を写さない
	pin = off(c.span() + far) * p.R; pin = pin.normalized() * (p.R + p.ground(pin.normalized()) + high); goal = c.at(0, 0, float(t.arg("TALL", "30"))).origin
	if t.arg("WEIGHT", "") != "": await weigh(); return
	if t.arg("HUSH", "") != "": await hush(); return
	await hold(6.0); await shot("0前")
	g.magic.current = g.magic.spells.filter(func(s): return s.name == t.arg("SPELL", "万剣降臨"))[0]; g.magic.cast(); var r = g.magic.get("haven")._ring(c)
	for q in [["1走る", .20], ["2つながる", .36], ["3立つ", .55], ["4閉じる", .745]]: await until(func(): return r.t >= q[1]); await shot(q[0])
	var t0: float = r.t; var i := 5
	for s in t.arg("AT", "0.9,1.6,2.6,3.8").split(","): await until(func(): return r.t - t0 >= float(s)); await shot("%d受ける%s" % [i, s]); i += 1
	if t.arg("INSIDE", "") != "": var who: City.Passerby = c.people[int(t.arg("INSIDE"))]; pin = who.node.position + (who.node.basis.x.normalized() - who.node.basis.z.normalized() * .6) * 2.6; goal = who.node.position + who.node.position.normalized() * 1.2; await hold(.4); goal = who.node.position + who.node.position.normalized() * 1.2; await shot("%d中から" % i); i += 1
	await until(func(): return r.calm > 2.6 or not is_instance_valid(r.dome)); await shot("%d消える" % i); await until(func(): return not is_instance_valid(r.dome)); await shot("%d後" % (i + 1))

func off(d: float) -> Vector3: var th := 2 * asin(d / 2 / c.R); var side := c.east.rotated(c.center, float(t.arg("TURN", "0.4"))); return c.center * cos(th) + side * sin(th)
func stay() -> void: g.walker.pos = p.position + pin; g.walker.vel = Vector3.ZERO; g.walker.rise = 0; g.walker.grounded = true; await t.look(goal)
func hold(sec: float) -> void: var end := g.clock + sec; await until(func(): return g.clock >= end)
func until(f: Callable) -> void:
	for i in 6000:
		if f.call(): return
		await stay()
func shot(n: String) -> void: Engine.time_scale = .0001; await stay(); await t.shot(n); Engine.time_scale = float(t.arg("SLOW", ".3"))

# 太陽を、街から見て高さ deg 度へ置く。夜は地平の下
func relight(deg: float) -> void:
	var to := g.star.position - p.position; var up := c.center; g.star.position = p.position + (c.east.rotated(up, .9) * cos(deg_to_rad(deg)) + up * sin(deg_to_rad(deg))) * to.length(); var sun := (g.star.position - p.position).normalized()
	for n in p.get_children(): if n is MeshInstance3D and n.material_override is ShaderMaterial: for k in ["sun", "sun_l"]: if n.material_override.get_shader_parameter(k) != null: n.material_override.set_shader_parameter(k, sun)
	p.mat.set_shader_parameter("sun_l", sun)

func hush() -> void:
	if t.arg("TOUCH", "") != "":
		Controls.touch = true
		for n in g.hud.get_children(): if n is Touch: n.visible = true
		g._fit_scale()
	await hold(5.0); await shot("0外"); pin = c.at(100, 17, 0).origin; goal = c.at(40, 17, 6).origin; await hold(3.0); await shot("1街の中")
	g.magic.cast(); var from := g.clock
	for s in [.14, .28, .46, .6, .8, 1.1]: await until(func(): return g.clock - from >= s); await shot("2ほどける%s" % s)

# --- 重さ --- 何もしないとき、技を使っているあいだ、円を同じ場面で出したり消したりしたとき
func weigh() -> void:
	if t.arg("TOUCH", "") != "":
		Controls.touch = true
		for n in g.hud.get_children(): if n is Touch: n.visible = true
		g._fit_scale()
	Engine.time_scale = 1.0; var name := "%s m %s" % [t.arg("FAR", "90"), "夜" if t.arg("NIGHT", "") != "" else "昼"]
	await hold(6.0); var idle := []; await gauge(idle, 4.0); tell(name + " 何もしない", idle)
	var busy := []
	for n in ["万剣降臨", "天断大刃", "岩塊崩落"]: g.magic.current = g.magic.spells.filter(func(s): return s.name == n)[0]; g.magic.cast(); await gauge(busy, 5.0)
	tell(name + " 技を使うあいだ", busy)
	var guard: Variant = g.magic.get("haven")
	if guard == null: return
	var on := []; var non := []
	for i in 8:
		var r = guard._ring(c); r.calm = 0.0; r.dome.ripple(c.at(-c.span() * .6, 0, 40).origin, 1.2)
		for q in guard._rings: q.dome.visible = i % 2 == 0
		await hold(.15); await gauge(on if i % 2 == 0 else non, 1.0)
	tell(name + " 円あり", on); tell(name + " 円なし", non)

func gauge(ms: Array, sec: float) -> void:
	var last := Time.get_ticks_usec(); var end := last + int(sec * 1e6)
	while last < end: await stay(); var now := Time.get_ticks_usec(); ms.append((now - last) / 1000.0); last = now
func tell(n: String, ms: Array) -> void: ms.sort(); print("WEIGHT %s: 平均 %.2f ms 中央 %.2f ms 遅い側20分の1 %.2f ms / %d コマ / 計 1 秒" % [n, ms.reduce(func(a, b): return a + b, 0.0) / ms.size(), ms[ms.size() / 2], ms[ms.size() * 19 / 20], ms.size()])
