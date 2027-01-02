extends RefCounted
# 捲土 (大地をめくって進むもの) を、本物の出現・前ぶれ・波・倒れ方のまま撮る。 ARGS='ONLY=front,gash' tests/shot/run.sh peel 400
# ONLY: front 200 m と 100 m / gash 裂け目のふちを 8 つの瞬間 / bird 鳥の背から / wave 前ぶれから波が過ぎるまで / fall 倒れて草原に戻る / hits 技が当たる所
var t: ShotStage; var p: Planet; var f: Peel; var home: PeelSheet.Land
func run(stage: ShotStage) -> void:
	t = stage; await t.start(); p = t.earth; t.g.monsters.wait = 1e9; await ground(); t.g.hud.visible = false
	for k in t.arg("ONLY", "front,gash,bird,wave,fall").split(","): await call(k)

# 出られる所を本物の探し方で見つけ、日が面に斜めに当たるものを選ぶ
func ground() -> void:
	var sun: Vector3 = t.g.heavens.sun.global_basis.z; var best := -9.0; var v := sun.cross(Vector3(.3, .8, .5)).normalized(); var w := sun.cross(v)
	for i in 900:
		var a := i * 2.39996; var d := (sun + (v * cos(a) + w * sin(a)) * lerpf(1.0, 2.0, i / 900.0)).normalized(); if d.dot(sun) < .4 or p.ecotope(d) not in [Planet.Eco.GRASS, Planet.Eco.EDGE]: continue
		var s := Peel.Survey.new(p, d)
		while not s.step(): if not s.land and s._way > 5: break
		if not s.land or not s._ok or p.ecotope(s.land.up) != Planet.Eco.GRASS: continue
		var q := sun.slide(s.land.up).normalized().dot(s.land.fwd); if absf(q - .7) < .25 and sun.dot(s.land.up) > .35: home = s.land; best = q; break
	if not home: t.check(false, "撮る所がない"); return
	await t.fly_at(p, home.up, 40); await t.stand(home.at(0, 240, 0)); await t.settled(p); await t.secs(1)

# at (面の座標) に立つ人の前で、もう一度立ち上がらせ、sec 秒たった姿
func rise(s: float, z: float, sec := 9.0) -> void:
	t.g.monsters.clear(); await t.stand(home.at(s, z, 0)); await t.settled(p); await t.secs(1)
	f = t.g.monsters.spawn(p, Peel.KIND, home.up * home.base, home.fwd); f.slam = 1e9; f.held = 1e9; f.tick(p, t.here(), sec); await t.secs(4)   # 木と岩が乗るまで
func eye(s: float, z: float, y: float, at: Vector3, fov := 0.0) -> void:   # 面の座標の (s, z)、地面から y m の目で、at を見る
	t.paused = true; var e := home.at(s, z, y); t.g.cam.global_transform = Transform3D(Basis(), p.global_position + e).looking_at(p.global_position + at, e.normalized())
	if fov > 0: t.g.cam.fov = fov
	await t.frames(6)
func snap(n: String, s: float, z: float, y: float, at: Vector3, fov := 0.0) -> void: await eye(s, z, y, at, fov); await t.shot(n); t.paused = false

func front() -> void:
	for far: float in [200.0, 100.0]:
		await rise(24, f_z() + far); f._do("rest"); await t.secs(.5); print("正面 ", far, " near ", f._near, " run ", f.sheet.run, " foot ", f.sheet.foot(24), " low ", f.sheet.low); await snap("正面_%dm" % far, 24, f.sheet.foot(24) + far, 1.75, home.at(0, f.sheet.lead(0), 32 if far > 150 else 42))
func f_z() -> float: return 34.0
func gash() -> void:
	await rise(10, 330)
	for i in 8: f.held = 0; f._do("go"); f.tick(p, t.here() if i % 2 else home.at(0, 900, 0), 1.3); await t.secs(.2); var s := f.sheet.tears[0].x; await snap("ふち_%d" % (i + 1), s - 12 + 5 * (i % 5), f.sheet.foot(s) + 62, 3, home.at(s, f.sheet.lead(s), 15), 55)
func bird() -> void:
	await rise(0, 330); await t.boarded(); var at := home.at(60, -330, 130); t.g.bird.position = p.global_position + at; t.g.bird.stop(); t.g.bird.basis = Basis.looking_at((home.at(0, 60, 0) - at).normalized(), at.normalized()); await t.until(func(): return p.pending.is_empty() and p.done.is_empty(), 20); await t.secs(3); await t.shot("鳥の背_乗ったまま")
	await snap("鳥の背_うしろ上", 120, -420, 170, home.at(0, -40, 0)); await snap("鳥の背_横の尾", -290, -150, 60, home.at(-60, -120, 0)); await snap("鳥の背_まえ上", -150, 260, 160, home.at(0, -30, 10))
func wave() -> void:
	await rise(30, f_z() + 200); f.slam = -1; f.held = 0; f.act = "rest"; f._t = 0; await t.until(func(): return f.act == "aim" and f._t > 0, 9)
	for q in [["前ぶれ1", 1.2], ["前ぶれ2", 4.0], ["前ぶれ3", 7.6]]:
		await t.until(func(): return f._t > q[1], 9); await at_wave(q[0])
	for z: float in [30.0, 100.0, 165.0]: await t.until(func(): return f.act != "wave" and f.act != "aim" or f.act == "wave" and f.surge.run > z, 12); await at_wave("波_%d" % z)
func at_wave(n: String) -> void:   # 人の目のまま、帯の外へ出た所から、来るほうを見る
	var l := f.surge.land; var z := 200.0; t.paused = true; var e := l.at(34, z, 1.75); t.g.cam.global_transform = Transform3D(Basis(), p.global_position + e).looking_at(p.global_position + l.at(0, maxf(z - 70, 0), 6), e.normalized()); await t.frames(4); await t.shot(n); t.paused = false
func fall() -> void:
	await rise(14, f_z() + 170); f.held = 0; t.g.monsters._hit(f, 1e6, -1, false, true)
	for i in 8: await t.until(func(): return not is_instance_valid(f) or f.dying > .8 + i * 1.25, 12); await snap("倒れる_%d" % (i + 1), 14, f_z() + 190, 1.75, home.at(0, 0, 28))
func hits() -> void:
	await rise(20, f_z() + 190); f.hp = 1e6
	for n in t.arg("SPELLS", "次元断裂,蒼穹貫光,暗黒太陽崩壊").split(","): await t.look(f.heart()); await t.cast(n); for i in 4: await t.secs(.7); await t.shot("技_%s_%d" % [n, i + 1])

# 重さ。同じ場面で、いない・待機・前ぶれと波を交互に出して比べる (UNCAP=1)
func cost() -> void:
	var ms := {}; var calls := {}
	for r in 4: for k in ["いない", "待機", "攻め"]:
		if k == "いない": t.g.monsters.clear(); await t.stand(home.at(20, 170, 0)); await t.look(home.at(0, 30, 25)); await t.secs(1.5)
		elif k == "待機":
			f = t.g.monsters.spawn(p, Peel.KIND, home.up * home.base, home.fwd); f.slam = 1e9; f.held = 1e9; f.tick(p, t.here(), 8); await t.secs(2)
		else: f.held = 0; f.slam = -1; f.act = "rest"; f._t = 0; t.g.monsters.busy = 0; t.g.monsters.rest = 0; await t.until(func(): return f.act == "aim" and f._t > 3, 12); await t.look(home.at(0, 30, 25))
		await sample(ms.get_or_add(k, []), 3.0 if k != "攻め" else 7.0); calls[k] = [RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)]
	for k in ms: var a: Array = ms[k]; a.sort(); print("WEIGHT %s: 中央 %.2f ms / 速い側4分の1 %.2f / 平均 %.2f / 最長 %.1f / 描く回数と三角 %s / %d コマ / 計 1 秒" % [k, a[a.size() / 2], a[a.size() / 4], a.reduce(func(x, y): return x + y, 0.0) / a.size(), a[-1], calls[k], a.size()])
func sample(to: Array, sec: float) -> void:
	var last := Time.get_ticks_usec(); var end := last + sec * 1e6
	while last < end: await t.process_frame; var now := Time.get_ticks_usec(); to.append((now - last) / 1000.0); last = now
# 止まり。支度から、本物の探し方で初めて現れ、初めて攻め、伏せるまでの、いちばん長い一コマ
func hitch() -> void:
	var mo := t.g.monsters; mo.clear(); await t.stand(home.at(0, 340, 0)); await t.settled(p); await t.secs(3); mo.rare = 1; mo.turf = 1; mo.wait = 30; mo.ripe = ""
	await longest("支度と居場所探し", func(): return not mo.list.is_empty(), 90)
	if mo.list.is_empty(): t.check(false, "現れない"); return
	f = mo.list[0]; mo.wait = 1e9; await longest("立ち上がる", func(): return f.act == "go", 15); f.slam = -1; f._do("rest"); mo.busy = 0; mo.rest = 0
	await longest("前ぶれ", func(): return f.act == "wave", 25); await longest("波", func(): return f.act == "rest", 25); mo._hit(f, 1e6, -1, false, true); mo._hit(f, 1e6, -1, false, true); await longest("倒れる", func(): return not is_instance_valid(f), 15)
func longest(k: String, done: Callable, most: float) -> void:
	var ms := []; var from := Time.get_ticks_msec()
	while not done.call() and Time.get_ticks_msec() - from < most * 1000: await sample(ms, .01)
	ms.sort(); print("HITCH %s: 最長 %s ms / 中央 %.1f / %d コマ / 計 %d 秒" % [k, ms.slice(-4).map(func(x): return int(x)), ms[ms.size() / 2], ms.size(), (Time.get_ticks_msec() - from) / 1000])
