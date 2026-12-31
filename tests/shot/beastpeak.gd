extends "res://tests/shot/beside.gd"
# 新しい2種が、初めて現れる時、地面から出る時、転がり始める時、襲う時の、いちばん長い一コマ。 UNCAP=1 PHONE=1 ARGS='TOUCH=1' tests/shot/run.sh beastpeak 300
# 前の版でも走る。二種のいない版では、同じ番に、前からいる巨体が同じ所へ現れ、攻める
const TURNS := [["蛇が初めて現れ、地面から出る", "赤鉄蛇", "巨神", "", 9.0], ["泥の獣が初めて現れる", "葦泥獣", "懸層岩", "", 6.0], ["転がり始める", "泥甲獣", "懸層岩", "roll", 9.0], ["蛇が襲う", "鉱脈蛇", "懸層岩", "hunt", 12.0], ["泥の獣が襲う", "泥甲獣", "懸層岩", "hunt", 9.0]]   # [場面, 現れるもの, 前の版で現れるもの, すること, 測る秒]
var base: Vector3; var face: Vector3

func run(stage: ShotStage) -> void:
	t = stage; await t.start(); g = t.g; p = t.earth; Controls.touch = t.arg("TOUCH") == "1"; if Controls.touch: g._fit_scale()
	g.ship.position = p.position - t.here().normalized() * p.R * 1.5; base = t.here(); face = g.walker.facing; g.monsters.clear(); g.monsters.wait = 1e9; g.fauna.wait = 1e9; await t.secs(8)
	g.monsters.spawn(p, "懸層岩", (base + face * 105.0).normalized() * p.R, -face).slam = 1e9; await t.secs(8)   # 裂け目が初めて開く時の支度は、どの版にもある。先に済ませ、二種の分だけを比べる
	for q in TURNS: await turn(q)
	print("PERF 済み / 計 1 秒")   # 計る道具への、終わりの合図。末尾が「秒」の行だけが記録に残る

func turn(q: Array) -> void:
	var fresh: bool = Monsters.KINDS.has("鉱脈蛇"); var k: String = q[1] if fresh else q[2]; g.monsters.clear(); await t.stand(base); g.walker.facing = face
	if fresh: load("res://life/haunts.gd").ready(k, g.cam)   # 出番の8秒前に、支度が始まる (Monsters.tick と同じ)
	await t.secs(8); var d := (base + face * (130.0 if k == "巨神" else 105.0)).normalized(); var f: Monsters.Foe
	if q[3] != "": f = g.monsters.spawn(p, k, d * (p.R + p.ground(d)), -face); f.slam = 1e9; await t.secs(4)
	var ms := []; var from := Time.get_ticks_usec(); var last := from; var worst := 0.0; var when := 0.0; var done := false
	while last - from < q[4] * 1e6:
		if not done and last - from > 5e5:
			done = true
			if q[3] == "": f = g.monsters.spawn(p, k, d * (p.R + p.ground(d)), -face); f.slam = 1e9
			elif not fresh: f.slam = 0
			elif q[3] == "roll": f.set("_tired", 0.0); f.set("shed", .6)
			else: f.slam = 0
		await t.process_frame; var now := Time.get_ticks_usec(); var one := (now - last) / 1000.0; last = now; ms.append(one)
		if one > worst: worst = one; when = (now - from) / 1e6
	ms.sort(); print("PERF %s: コマ数 %d / 中央 %.1f ms / 33ms超 %d / 遅い上位 %s / 最長は %.2f 秒後 / 計 %.0f 秒" % [q[0], ms.size(), ms[ms.size() / 2], ms.filter(func(x): return x > 33).size(), ms.slice(-5).map(func(x): return int(x)), when, q[4]])
