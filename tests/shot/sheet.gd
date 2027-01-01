extends RefCounted
# 折り板 (life/sheet.gd) を、静か、折りたたむ、歩く、前ぶれ、倒れ込み、傷、終わりの順に撮る
func run(t: ShotStage) -> void:
	await t.start(); var g: Game = t.g; var w: Node3D = t.earth.wonders.filter(func(q): return q.get_meta("name") == "パムッカレ")[0]
	var stand := func(v: Vector3) -> void: var p: Vector3 = w.transform * v; g.walker.pos = g.near.position + p.normalized() * (g.near.R + g.near.wade(p.normalized(), (w.transform * (v + Vector3.UP * 1.5)).length())); g.walker.vel = Vector3.ZERO
	stand.call(Vector3(3, -20, -37))
	for i in 3000:   # 中の描き方の支度が済むまで
		if g.near.works and g.near.works._fit > 4: break
		await t.frames(1)
	await t.look(w.transform * Vector3(2, -15.5, -50)); await t.secs(3); await t.shot("1静か"); await t.look(w.transform * Vector3(3, -14, 0)); await t.secs(1); await t.shot("1b背を向ける"); stand.call(Vector3(3, -20, -31))
	var f: Sheet = g.monsters.list.filter(func(q): return q is Sheet)[0]; var until := func(act: String, sec: float) -> void:
		for i in 900: if f.act == act and f.t >= sec: break
		else: await t.frames(1)
		await t.look(f.pos)
	f.near = 40; await until.call("wake", 1.2); await t.shot("2折りたたむ"); await until.call("", 1.6); await t.shot("3歩く"); await until.call("warn", 1.25); await t.shot("4前ぶれ"); await until.call("open", .4); await t.shot("5倒れた")
	for i in 2: g.monsters.hit_near(f.pos, 5, 1e6, 900 + i); await t.secs(.2)
	await until.call("", 2.3); await t.shot("6傷のあと"); g.monsters.hit_near(f.pos, 5, 1e6, 950)
	for i in [["7終わり_はじめ", .9], ["8終わり_なかば", 2.2]]:
		while f.dying < i[1]: await t.frames(1)
		await t.look(f.transform * f._palm.origin); await t.shot(i[0])
