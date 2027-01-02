extends RefCounted
# 巨神の並び: 正面・よそから・気づいて向きを合わせる・倒れる・歩く・苔・弱った時。木の少ない所に立つ。 ARGS='ONLY=front,turn,fall,side,walk,moss,weak&FAR=170' tests/shot/run.sh cairn 400
var t: ShotStage; var f: Cairn; var face: Vector3; var far: float
func run(stage: ShotStage) -> void:
	t = stage; await t.start(); t.g.hud.visible = false; far = float(t.arg("FAR", "170")); await clear()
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
func side() -> void: await rise(true); await still(); await snap("向き30", 30, 9); await snap("向き90", 90, 9)
func turn() -> void:
	await rise(false); f.pause = true
	for i in 6: await snap("気づく%d" % (i + 1), 0); await t.secs(1.1)
func fall() -> void:
	await rise(false); t.g.monsters._hit(f, 1e6, -1, false, true)
	for i in 6: var at: float = [.2, 1.7, 2.6, 3.4, 4.4, 7.5][i]; await t.until(func(): return f.dying > at, 20); await snap("倒れる%d" % (i + 1), 0, 9)
func walk() -> void:
	await rise(false); f.held = 0; f.way = face.cross(f.pos.normalized()); await t.secs(5)
	for i in 4: await snap("歩く%d" % (i + 1), 0); await t.secs(.8)
func moss() -> void: await rise(true, "苔巨神"); await still(); await snap("苔_正面", 0, 1.7, .6); await snap("苔_よそ", 50, 9, .5)
func weak() -> void:
	await rise(true)
	for q: float in [.5, .1]: f.hp = f.row[5] * q + 1; f.poise = -1e9; t.g.monsters._hit(f, 1); await t.secs(1.2); if q < .2: await t.secs(5); await still()
	await snap("弱った", 0)
