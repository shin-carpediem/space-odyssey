extends RefCounted
# 渦の中心の黒い太陽 (life/basin_sun.gd) を、渦の中心のくぼ地に置いて撮る。 ARGS='ONLY=遠く,足もと,攻め,影,重さ' tests/shot/run.sh basin_sun
# 渦の中心の向きは world/whorl.gd から読む。その地面がまだない枝でも、ほかの撮影の邪魔をしないように、名前でなく道で呼ぶ
var t: ShotStage; var home: Node3D; var boss: BasinSun; var up: Vector3; var p: Planet
func away(x: float, z: float) -> Vector3: var r := Vector2(x, z).length() / p.R; return up * cos(r) + (home.basis * Vector3(x, 0, z)).normalized() * sin(r) if r > 0 else up
func eye(x: float, z: float, y: float, at: Vector3, fov := 75.0) -> void:
	var d := away(x, z); await t.stand(d * p.R); await t.settled(p); await t.secs(1); t.paused = true; var e := p.to_global(d * (p.R + p.ground(d) + y)); t.g.cam.global_transform = Transform3D(Basis(), e).looking_at(home.to_global(at), home.global_basis.y); t.g.cam.fov = fov; await t.frames(8)
func snap(n: String, x: float, z: float, y: float, at: Vector3, fov := 75.0) -> void: await eye(x, z, y, at, fov); await t.shot(n); t.paused = false
func run(stage: ShotStage) -> void:
	t = stage; await t.start(); t.g.hud.visible = false; p = t.earth; var plan = load("res://world/whorl.gd"); up = plan.heart(); home = Node3D.new(); home.process_mode = Node.PROCESS_MODE_ALWAYS
	var side: Vector3 = plan.dir(50, float(t.arg("FROM", ".5"))); side = side.slide(up).normalized(); p.add_child(home); home.transform = Transform3D(Basis(up.cross(side), up, side), up * (p.R + p.ground(up))); boss = BasinSun.new(); home.add_child(boss); boss._t = float(t.arg("T", "3"))   # +Z が、道の入って来る側
	for a in boss.arms: print("WEIGHT 手の下の地面 %d / 手首 %d 計 1 秒" % [p.ground(away(a.goal.x, a.goal.z)) - p.ground(up) - Vector2(a.goal.x, a.goal.z).length_squared() / 2 / p.R, a.goal.y])
	boss.still = true; await t.secs(2); var only := t.arg("ONLY", "遠く,足もと,攻め").uri_decode().split(",")
	for k in only: await call(k)
func 遠く() -> void: await snap("遠く", 130, 905, 8, Vector3(0, 215, 0), 62)
func 足もと() -> void: await snap("足もと", -40, 372, 1.75, Vector3(-30, 205, 0))
func 攻め() -> void:   # 一本が頭の上で止まって指を開き (合図)、となりの一本は、もう地面をたたいている
	var a := boss.arms[0]; var was := [a.goal, a.grip, a.palm, a.bow.duplicate()]; a.goal = Vector3(-168, 158, 306); a.grip = 0.0; a.palm = Vector3(.25, -.75, .65); a.bow.assign([Vector3(-170, 190, 60), Vector3(-70, 130, -40)]); var b := boss.arms[1]; var old := [b.goal, b.palm, b.bow.duplicate()]; b.goal = Vector3(118, 26, 288); b.palm = Vector3(0, -1, .1); b.bow.assign([Vector3(150, -60, 120), Vector3(40, 120, -60)]); b.grip = .05; boss._pose(boss._t)
	await snap("攻め", 60, 430, 1.75, Vector3(10, 165, 100)); a.goal = was[0]; a.grip = was[1]; a.palm = was[2]; a.bow.assign(was[3]); b.goal = old[0]; b.palm = old[1]; b.bow.assign(old[2]); b.grip = .12
func 手() -> void: await snap("手", -330, 330, 14, boss.arms[0].goal)
func 影() -> void: await snap("影", 0, 760, 40, Vector3(0, 300, 0), 70)   # 正面から見た、影の形
func 重さ() -> void:
	await eye(-40, 372, 1.75, Vector3(-30, 205, 0)); boss.still = false; var ms := {}
	for r in 4: for on: bool in [true, false]: boss.visible = on; boss.set_process(on); await t.frames(20); await sample(ms.get_or_add(on, []), 1.5)
	for on in ms: var a: Array = ms[on]; a.sort(); print("WEIGHT %s: 中央 %.2f ms / 計 1 秒" % ["いる" if on else "いない", a[a.size() / 2]])
func sample(to: Array, sec: float) -> void:
	var last := Time.get_ticks_usec(); var end := last + sec * 1e6
	while last < end: await t.process_frame; var now := Time.get_ticks_usec(); to.append((now - last) / 1000.0); last = now
