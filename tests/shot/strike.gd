extends RefCounted
# 攻めの続き絵: 予兆、放った瞬間、跡。 ARGS='JOBS=光,連弾,踏みつけ,一撃,一撃横,番人&SUN=昼,夜' tests/shot/run.sh strike 400
# GAUGE=1 なら、撮らずに、山の巨体が立っているだけ・一撃のあいだ・溝が残ったあとの一コマの重さを測る (前の版では、立っているだけのところまで)
var t: ShotStage; var g: Game; var p: Planet; var b: RefCounted; var clock := 0.0; var base: Vector3; var face: Vector3; var high := Vector3.INF; var low: Vector3

func run(stage: ShotStage) -> void:
	t = stage; await t.start(); g = t.g; p = t.earth; Controls.touch = t.arg("TOUCH") == "1"; if Controls.touch: g._fit_scale()
	b = load("res://tests/shot/beside.gd").new(); b.t = t; b.g = g; b.p = p; base = t.here(); face = g.walker.facing
	await t.secs(3)
	for day in t.arg("SUN", "昼").split(","):
		if t.arg("GAUGE") == "1": await gauge(day); continue
		for job in t.arg("JOBS", "光,連弾,踏みつけ,一撃,一撃横,番人").split(","):
			match job:
				"番人": for k in t.arg("KINDS", "石番兵,氷晶兵,鋼球兵").split(","): await ward(k, day)
				"一撃", "一撃横": await cleave(job, day)
				_: await pillar(job, day)

func put(k: String, far: float, day: String) -> Monsters.Foe:
	g.monsters.clear(); p.fill(base, 5000); await t.stand(base); g.walker.facing = face; b.sun(day == "夜"); await t.frames(2)
	var d := (base + face * far).normalized(); var f := g.monsters.spawn(p, k, d * (p.R + p.ground(d)), -face); f.slam = 1e9; f.rise = 0; await t.secs(2.4); await b.aim(f, 1); return f

# 時計 sec になるまで進め、止めて撮る
func at(sec: float, name: String, eye: Callable) -> void:
	while clock < sec: await t.process_frame; clock += g.get_process_delta_time(); eye.call()
	t.paused = true; if high != Vector3.INF: g.cam.global_transform = Transform3D(Basis.looking_at(low - high, high.normalized()), p.position + high)   # 止めているあいだだけ、高い所から見る
	await t.shot(name); t.paused = false

func pillar(job: String, day: String) -> void:
	var f := await put("懸層岩", {"光": 230.0, "連弾": 140.0, "踏みつけ": 95.0}[job], day); g.magic._break(p, p.things_near(base, 160).filter(func(q): return q.kind != Fragile.BUILDING), false); await t.secs(2); var me := t.here(); clock = 0
	if job != "踏みつけ": await t.stand(me - face * 34); me = me + face * 6
	await t.look(f.pos + f.pos.normalized() * f.big() * (1.6 if job == "光" else 1.0))
	match job:
		"光": Assault._gaze(g, p, f, me)
		"連弾": Assault._volley(g, p, f, me)
		_: Assault._stomp(g, p, f)
	var i := 1
	for s in {"光": [.5, 1.2, 1.85, 2.08, 2.4, 4.5], "連弾": [.5, 1.2, 1.9, 2.1, 2.6, 4.5], "踏みつけ": [.5, 1.1, 1.7, 1.9, 2.2, 4.0]}[job]: await at(s, "%s_%s_%d" % [job, day, i], func(): pass); i += 1

func cleave(job: String, day: String) -> void:
	var f := await put("山嶽", 870, day); g.magic._break(p, p.things_near(base, 260).filter(func(q): return q.kind != Fragile.BUILDING), false); await t.secs(11); var me := t.here(); var up := me.normalized(); var side := face.cross(up).normalized(); high = me + side * 300 - face * 160 + up * 190 if job == "一撃横" else Vector3.INF; low = me + face * 200
	var aim := f.pos + up * 90 if job == "一撃" else me + face * 330 + up * 30
	await t.look(aim); clock = 0; Assault._cleave(g, p, f, me); var i := 1
	for s in [.8, 2.2, 3.8, 4.15, 4.6, 5.3, 7.0, 11.0]:
		if job == "一撃" and s == 3.8: await t.stand(me - side * 45); await t.look(aim)   # 放たれる前に、線の外へ
		await at(s, "%s_%s_%d" % [job, day, i], func(): pass); i += 1
	g.monsters.clear()
	if job == "一撃": return
	high = Vector3.INF; var c := p.craters[0] as Trench; var mid := c.a.slerp(c.b, .62); var along := (c.b - c.a).normalized(); var off := mid.cross(along).normalized()
	for q in [["縁", off * 34 - along * 40, along * 200 - off * 30], ["底", Vector3.ZERO, along * 160], ["跡_離れて", off * 90, -off * 10]]:
		await t.stand((mid * p.R + q[1]).normalized() * p.R); await t.look((mid * p.R + q[2]).normalized() * (p.R + p.ground((mid * p.R + q[2]).normalized()))); await t.secs(1.5); await t.shot("%s_%s_%s" % [job, day, q[0]])

func ward(k: String, day: String) -> void:
	var n := p.ruins[0]; g.monsters._back.clear(); await t.stand(n.position + n.basis.z * 24); b.sun(day == "夜"); await t.look(n.position + n.basis.y * 5); await t.secs(1)
	for q in g.monsters.list: q.free()
	g.monsters.list.clear(); var f := Ward.new(g, p, n, k, "%d:%d:0" % [p.sys_id, p.body.index]); p.add_child(f); g.monsters.list.append(f); await t.secs(1.5); f.asleep = false; f.slam = 1e9; await t.secs(3)
	await t.look(f.pos + f.pos.normalized() * f.big() * 1.2); clock = 0; var me := t.here(); f._warn(me); var i := 1; var back := n.position + n.basis.z * 30 + n.basis.x * 6
	for s in [.6, 1.6, 1.98, 2.25, 3.2, 5.6]:
		if i == 3: await t.stand(back); await t.look(f.pos + f.pos.normalized() * f.big() * 1.2)
		await at(s, "番人_%s_%s_%d" % [k, day, i], func(): pass); i += 1

func gauge(day: String) -> void:
	var f := await put("山嶽", 870, day); await meter("%s 立っているだけ" % day, 6)
	if not ResourceLoader.exists("res://world/trench.gd"): return
	Assault._cleave(g, p, f, t.here()); await meter("%s 一撃のあいだ" % day, 8); g.monsters.clear(); await t.stand(base + face.cross(base.normalized()).normalized() * 45); await t.look(base + face * 200); await t.secs(3); await meter("%s 溝が残ったあと" % day, 6)
	p.fill(base, 5000); await t.secs(3); await meter("%s 溝を埋めたあと" % day, 6)

func meter(name: String, sec: float) -> void:
	var ms := []; var last := Time.get_ticks_usec(); var end := last + int(sec * 1e6)
	while last < end: await t.process_frame; var now := Time.get_ticks_usec(); ms.append((now - last) / 1000.0); last = now
	ms.sort(); print("WEIGHT %s: 平均 %.2f 中央 %.2f p95 %.2f ms 最大 %.0f / %d コマ / 測り終わった秒" % [name, sec * 1000.0 / ms.size(), ms[ms.size() / 2], ms[int(ms.size() * .95)], ms[-1], ms.size()])
