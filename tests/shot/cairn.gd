extends RefCounted
# 巨神の並び: 正面・よそから・気づいて向きを合わせる・倒れる・歩く・苔・弱った時。木の少ない所に立つ。 ARGS='ONLY=front,turn,fall,side,walk,moss,weak&FAR=170' tests/shot/run.sh cairn 400
var t: ShotStage; var f: Cairn; var face: Vector3; var far: float
func run(stage: ShotStage) -> void:
	t = stage; await t.start(); t.g.hud.visible = false
	if t.arg("TOUCH") != "": Controls.touch = true; t.g._fit_scale()
	far = float(t.arg("FAR", "170")); await clear()
	if t.arg("SKY") == "晴れ": t.process_frame.connect(func(): t.g.heavens.dread = 0.0)
	for k in t.arg("ONLY", "front,turn,fall").split(","): await call(k)
func clear() -> void:   # 見通しをよくする: 間と足もとの木と岩を、そばまで行って片づける。遠いうちは、まだ読み込まれていない
	var p := t.earth; var at := t.here(); face = t.g.walker.facing.slide(at.normalized()).normalized()
	for s: float in [.35, .7, 1.05, 1.4]:
		var d := (at + face * far * s).normalized(); await t.stand(d * (p.R + p.ground(d))); await t.secs(2.5); t.g.magic._break(p, p.things_near(t.here(), 75).filter(func(x): return x.kind in [Fragile.TREE, Fragile.ROCK]), false); await t.secs(2)
	await t.stand(at); await t.secs(3)
func rise(seen: bool, k := "巨神") -> void:
	t.g.monsters.clear(); var d := (t.here() + face * far).normalized(); f = t.g.monsters.spawn(t.earth, k, d * (t.earth.R + t.earth.ground(d)), -face); f.pause = true; f.timer = 1e9
	if not seen: f.pause = false; f.held = 1e9
	await t.secs(3.0 + Monsters.EMERGE)
func eye(turn: float, high := 1.7, near := 1.0) -> void:   # 目だけを、巨神のまわりに回す
	t.paused = true; var up := f.pos.normalized(); var at := f.pos + ((t.here() - f.pos).slide(up) * near).rotated(up, deg_to_rad(turn)); at = at.normalized() * (t.earth.R + t.earth.ground(at.normalized()) + high)
	t.g.cam.global_transform = Transform3D(Basis(), t.earth.global_position + at).looking_at(t.earth.global_position + f.pos + up * 40, up); t.g.cam.fov = 50; await t.frames(5)
func snap(n: String, turn: float, high := 1.7, near := 1.0) -> void: await eye(turn, high, near); await t.shot(n); t.paused = false
func still() -> void: await t.until(func(): return f._calm > .99, 20)
func front() -> void: await rise(true); await still(); await snap("正面", 0)
func side() -> void: await rise(true); await still(); await snap("向き30", 30, 24); await snap("向き90", 90, 24)
func turn() -> void:
	await rise(false); f.pause = true
	for i in 6: await snap("気づく%d" % (i + 1), 0); await t.secs(1.1)
func fall() -> void:
	await rise(false); t.g.monsters._hit(f, 1e6, -1, false, true)
	for i in 6: var at: float = [.2, 1.7, 2.6, 3.4, 4.4, 7.5][i]; await t.until(func(): return f.dying > at, 20); await snap("倒れる%d" % (i + 1), 0, 9)
func walk() -> void:
	await rise(false); f.held = 0; f.way = face.cross(f.pos.normalized()); await t.secs(5)
	for i in 4: await snap("歩く%d" % (i + 1), 0); await t.secs(1.3)
func moss() -> void: await rise(true, "苔巨神"); await still(); await snap("苔_正面", 0, 1.7, .6); await snap("苔_よそ", 50, 24, .5)
func weak() -> void:
	await rise(true)
	f.hp = f.row[5] * .42 + 1; f.poise = -1e9; t.g.monsters._hit(f, 1); await t.secs(3); await still()   # これより弱ると、背を向けて離れていく
	await snap("弱った", 0)

# 重さ。同じ場面で、いない・合って立つ・歩くを、交互に出して比べる。 UNCAP=1 PHONE=1 ARGS='TOUCH=1&ONLY=first,cost' tests/shot/run.sh cairn 300   機械が静かな時に
func cost() -> void:
	var ms := {}; var calls := {}; t.g.fauna.clear()
	for r in 4: for k: String in ["いない", "立つ", "歩く"]:
		t.g.monsters.clear()
		if k != "いない": await rise(k == "立つ"); if k == "歩く": f.held = 0; f.way = face.cross(f.pos.normalized())
		await t.look((t.here() + face * far).normalized() * (t.earth.R + 45)); await t.secs(1); await sample(ms.get_or_add(k, []), 2.5)
		calls[k] = [RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)]
	for k in ms: var a: Array = ms[k]; a.sort(); print("WEIGHT %s: 中央 %.2f ms / 速い側4分の1 %.2f / 平均 %.2f / 最長 %.1f / 描く回数と三角 %s / %d コマ / 計 10 秒" % [k, a[a.size() / 2], a[a.size() / 4], a.reduce(func(x, y): return x + y, 0.0) / a.size(), a[-1], calls[k], a.size()])
	await rise(true); f.held = 1e9; var me := t.here(); var out := []
	for i in 300: var from := Time.get_ticks_usec(); f.tick(t.earth, me, .016); out.append((Time.get_ticks_usec() - from) / 1000.0)
	out.sort(); print("WEIGHT 動かす計算 1 コマ: 中央 %.2f ms / 速い側4分の1 %.2f / 計 1 秒" % [out[150], out[75]])
func sample(to: Array, sec: float) -> void:
	var last := Time.get_ticks_usec(); var end := last + sec * 1e6
	while last < end: await t.process_frame; var now := Time.get_ticks_usec(); to.append((now - last) / 1000.0); last = now
# 止まり。支度から、本物の探し方で初めて現れるまでと、現れてからの、いちばん長い一コマ。cost より先に、この遊びで初めて出る時だけ意味がある
func first() -> void:
	var mo := t.g.monsters; await t.secs(3); var ms := []; await sample(ms, 5); said("何もない 5 秒", ms)
	mo.ripe = "巨神"; mo.wait = 30; ms = []; var from := Time.get_ticks_msec()
	while mo.list.is_empty() and Time.get_ticks_msec() - from < 90000:
		if mo.ripe == "": mo.ripe = "巨神"
		await sample(ms, .01)
	said("支度と、現れる一コマ", ms)
	if mo.list.is_empty(): t.check(false, "現れない"); return
	mo.wait = 1e9; print("現れたもの ", mo.list[0].kind); ms = []; await sample(ms, 8); said("現れてからの 8 秒", ms); mo._hit(mo.list[0], 1e6, -1, false, true); ms = []; await sample(ms, 8); said("倒れる", ms); mo.clear()
func said(k: String, ms: Array) -> void: ms.sort(); print("HITCH %s: 最長 %s ms / 中央 %.1f / %d コマ / 計 8 秒" % [k, ms.slice(-4).map(func(x): return int(x)), ms[ms.size() / 2], ms.size()])
