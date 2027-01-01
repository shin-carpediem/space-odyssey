extends RefCounted
# 地球の遺構の山場: 歩いて入り、番人と向き合い、歩いて出る。昼と夜と雨で。 ARGS='SET=昼,夜,雨' (歩いて出入り) か SET=戦 (番人との一戦を、放つ技ごとに。 SPELLS=天断大刃,光矢奔流、KEEP=1 で、閉じているあいだも唱え続ける)
var t: ShotStage; var g: Game; var p: Planet; var n: Node3D; var wet := false

func run(stage: ShotStage) -> void:
	t = stage; await t.start(); g = t.g; p = t.planet(t.arg("P", "地球")); t.m = g.magic; n = p.ruins[int(t.arg("N", "0"))]; Controls.touch = t.arg("TOUCH") == "1"
	if p != t.earth: await t.boarded(); await t.land(p, n.position + n.basis.z * 150); g.fauna.wait = 1e9; g.monsters.wait = 1e9
	t.process_frame.connect(func(): if wet: g.heavens.rain = 1.0)
	for job in t.arg("SET", "昼,夜,雨").split(","):
		wet = job == "雨"; sun(-40.0 if job == "夜" else 42.0)
		if job == "戦": await fight()
		elif job == "星": await world()
		elif job == "速": await pace()
		elif job == "段": await stages()
		elif job == "術": await spells()
		else: await walk(job)

# 遺構から見た日の高さを変える
func sun(deg: float) -> void:
	var up := n.basis.y; var side := (n.basis.z + n.basis.x * .6).normalized(); g.star.position = p.position + (side * cos(deg_to_rad(deg)) + up * sin(deg_to_rad(deg))) * g.star.position.distance_to(p.position); var s := (g.star.position - p.position).normalized()
	for q in p.find_children("*", "MeshInstance3D", false, false): if q.material_override is ShaderMaterial: q.material_override.set_shader_parameter("sun", s)
	p.mat.set_shader_parameter("sun_l", s)

func at(z: float, x := 0.0) -> Vector3: return n.position + n.basis.z * z + n.basis.x * x
func snap(name: String) -> void:
	print("%s 描画 %d 回 三角形 %d %.1f 秒" % [name, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), Time.get_ticks_msec() / 1000.0]); await t.shot(name)

func walk(job: String) -> void:
	g.monsters.clear(); var up := n.basis.y; var k := 0
	for z in [90.0, 56.0, 44.0, 39.5, 35.0, 28.0]:
		await t.stand(at(z)); await t.look(n.position + up * 7.0); await t.secs(4 if k == 0 else 1.2); await snap("%s_入%d" % [job, k]); k += 1
	k = 0
	for z in [25.0, 33.0, 37.5, 42.0, 56.0]:
		await t.stand(at(z)); await t.look(at(110.0) + up * 6.0); await t.secs(1.2); await snap("%s_出%d" % [job, k]); k += 1

# ほかの星で: 入口の前、敷居、石室の中、大技の前ぶれと、突き上がったところ
func world() -> void:
	g.monsters.clear(); var up := n.basis.y; var k := 0
	for z in [90.0, 58.0, 44.0, 39.5, 27.0]: await t.stand(at(z)); await t.look(n.position + up * 7.0); await t.secs(3); await snap("%s_%d" % [p.body.name, k]); k += 1
	foe = g.monsters.list.filter(func(f): return f.ward != "")[0]; if t.arg("AS"): foe.free(); g.monsters.list.clear(); foe = Ward.new(g, p, n, t.arg("AS"), "%d:%d:%d" % [p.sys_id, p.body.index, p.ruins.find(n)]); p.add_child(foe); g.monsters.list.append(foe)
	foe.asleep = false; await t.secs(1); foe._warn(g.walker.pos - p.position); await t.secs(1.4); await snap("%s_3前ぶれ" % p.body.name)
	dodge(); await t.look(foe.pos + up * 4.0); await t.secs(.8); await snap("%s_4大技" % p.body.name)

# 石室の中で放つ技の明るさ。番人は倒れず、動かない。FLASH=0 で「閃光の強さ」を下げて。OUT=1 なら、外の参道で、番人なしで
const TIMES := {"暗黒太陽崩壊": [1.2, 2.2, 2.86, 3.0, 3.2, 3.6], "光矢奔流": [.75, 1.1, 1.5], "万剣降臨": [1.2, 2.2, 3.8], "次元断裂": [1.2, 2.05, 2.3]}
func spells() -> void:
	var out := t.arg("OUT") == "1"; Settings.flash = float(t.arg("FLASH", "1"))
	for name in t.arg("SPELLS", ",".join(TIMES.keys())).split(","):
		await t.stand(at(110 if out else 24)); await t.secs(.5)
		for f in g.monsters.list: f.free()
		g.monsters.list.clear(); foe = Ward.new(g, p, n, "石番兵", "%d:%d:%d" % [p.sys_id, p.body.index, p.ruins.find(n)]); p.add_child(foe); g.monsters.list.append(foe); foe.asleep = out; foe.slam = 1e9; foe.held = 1e9
		await t.look(at(300) if out else n.position + n.basis.y * 7.0); await t.secs(1); foe.act = "recoil"; foe.left = 1e9   # 閉じた殻は何も通さない
		g.magic.current = g.magic.spells.filter(func(s): return s.name == name)[0]; var from := g.clock; g.magic.cast()
		for sec in TIMES[name]:
			while g.clock - from < sec: await t.process_frame
			await snap("%s_%.2f" % [name, sec])
		await t.secs(4)

# 三つの段を、姿ごとに同じ所から。はじめ、一段目、二段目 (体力の帯は無いので、殻と光だけで読めるか)
func stages() -> void:
	await t.stand(at(24)); await t.secs(.5)
	for kind in Monsters.WARDS:
		for f in g.monsters.list: f.free()
		g.monsters.list.clear(); foe = Ward.new(g, p, n, kind, "%d:%d:%d" % [p.sys_id, p.body.index, p.ruins.find(n)]); p.add_child(foe); g.monsters.list.append(foe); foe.asleep = false; foe.held = 1e9
		for s in 3:
			if s > 0: foe.strike(1e9, 1000 + s)
			foe.act = ""; foe.slam = 1e9; foe.hp = Ward.PART * (2.6 - s); await t.look(n.position + n.basis.y * 7.0); await t.secs(3); await snap("%s_%d段" % [kind, s])

# 一コマの時間。石室の中と、大技のあいだ。古い版とも比べられるよう、番人の中身には触らない (UNCAP=1 で画面の更新に合わせず測る)
func pace() -> void:
	await t.stand(at(27)); await t.look(n.position + n.basis.y * 7.0); await t.secs(4); await gauge("石室", func(): pass)
	foe = g.monsters.list.filter(func(f): return f.ward != "")[0]; foe.asleep = false; await t.secs(1)
	await gauge("大技", func(): if foe.act == "": foe.slam = 0)

func gauge(name: String, each: Callable) -> void:
	for turn in 3:
		var ms := []; var last := Time.get_ticks_usec(); var from := last
		while last - from < 6e6: each.call(); await t.process_frame; var now := Time.get_ticks_usec(); ms.append((now - last) / 1000.0); last = now
		ms.sort(); print("%s 中央 %.2f 平均 %.2f p95 %.2f ms 描画 %d 回 / 計 6 秒" % [name, ms[ms.size() / 2], 6000.0 / ms.size(), ms[int(ms.size() * .95)], RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])

# 番人との一戦。技ごとに、起こしてから崩れ落ちるまでの秒と、放った回数を測る。人が続けて放つ間合い (2.5 秒) で、床が裂けるあいだは放たず見ている
var foe: Ward
func fight() -> void:
	var shoot := t.arg("SHOTS", "1") == "1"
	var kinds := t.arg("AS", "石番兵").split(","); var turn := -1
	for spell in t.arg("SPELLS", "天断大刃").split(","):
		turn += 1; var kind := kinds[turn % kinds.size()]; var name := kind + spell
		g.monsters._back.clear(); g.monsters.clear(); for m in 3: await t.process_frame
		await t.stand(at(float(t.arg("FAR", "22")))); await t.look(n.position + n.basis.y * 7.0); await t.secs(.5); foe = g.monsters.list.filter(func(f): return f.ward != "")[0]
		foe.free(); g.monsters.list.clear(); foe = Ward.new(g, p, n, kind, "%d:%d:%d" % [p.sys_id, p.body.index, p.ruins.find(n)]); p.add_child(foe); g.monsters.list.append(foe)
		foe.asleep = false; var from := g.clock; var n0 := g.magic.casts; var last := -9.0; var log := []; var done := {}; g.magic.current = g.magic.spells.filter(func(s): return s.name == spell)[0]
		var once := func(k: String, on: bool) -> void:
			if on and not done.has(k): done[k] = true; log.append("%s %.1f" % [k, g.clock - from]); if shoot: await snap("%s_%s" % [name, k])
		var live := func() -> bool: return is_instance_valid(foe)   # 撮っているあいだに番人が消えることがある
		while live.call() and g.clock - from < 60:
			await t.process_frame; if not live.call(): break
			g.walker.facing = (foe.pos - (g.walker.pos - p.position)).slide(n.basis.y).normalized(); g.walker.pitch = .12
			if foe.dying < 0 and (not foe.sealed() or t.arg("KEEP") == "1") and g.clock - last > 2.5 and g.clock - from > 1.5: last = g.clock; g.magic.cast()
			await once.call("0目覚め", foe.stage == 0 and g.clock - from > .6)
			for s in [1, 2]:
				if not live.call() or foe.stage != s: continue
				await once.call("%d砕ける" % s, foe.act == "recoil" and foe.left < .9); await once.call("%d前ぶれ" % s, foe.act == "warn" and foe.left < .7)
				if foe.act == "warn" and foe.left < .5: dodge()
				await once.call("%d大技" % s, foe.act == "open" and foe.left < Ward.OPEN - .3); await once.call("%d隙" % s, foe.act == "open" and foe.left < 1.6)
			for q in [["31あふれる", .5], ["32闇", 1.3], ["33倒れる", 1.9], ["34崩れる", 3.0]]: await once.call(q[0], live.call() and foe.dying > q[1])
		print("%s 倒すまで %.1f 唱えた数 %d %s 秒" % [name, g.clock - from - Ward.FALL, g.magic.casts - n0, " ".join(log)])
		if shoot: await t.secs(2.5); await snap(name + "_4静けさ")

# 裂け目のあいだの、いちばん近い安全な所へ
func dodge() -> void:
	var me := n.basis.inverse() * (g.walker.pos - p.position - n.position); me.y = Crypt.FLOOR; var best := me; var score := 1e9
	for x in range(-12, 13): for z in range(-12, 13):
		var c := me + Vector3(x, 0, z); if c.length() < 33 and absf(x) + absf(z) * 3 < score and foe._spots.all(func(s): return s[0].distance_to(c) > 3.4): best = c; score = absf(x) + absf(z) * 3
	if best.distance_to(me) > .1: g.walker.pos = p.position + n.position + n.basis * best
