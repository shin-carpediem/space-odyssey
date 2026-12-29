extends "res://tests/shot/haven.gd"
# 旅の始まりの一目を、昼・夕・夜に撮る。CAST=1 で、その場で最初の技を使ったところを続けて。PHONE=1 と TOUCH=1 でスマホ。SPOTS=190:50,200:40 で、東京のほかの側と隔たりも試せる
func run(stage: ShotStage) -> void:
	t = stage; await t.boot(false, false); g = t.g; t.m = g.magic; t.earth = t.planet("地球"); g.monsters.wait = 1e9; p = t.earth; c = p.cities[0]
	if t.arg("TOUCH", "") != "":
		Controls.touch = true
		for n in g.hud.get_children(): if n is Touch: n.visible = true
		g._fit_scale(); g.hud.help = false
	if t.arg("SPOTS", "") != "":
		g.hud.help = false
		for s in t.arg("SPOTS").split(","):
			var q := s.split(":"); var d := c.beside(deg_to_rad(float(q[0])), float(q[1])); g.walker.place(p.position + d * (p.R + p.ground(d)), (c.center - d).slide(d).normalized()); g.walker.pitch = float(t.arg("PITCH", "0.08")); await t.secs(4); await t.shot("%s_%s" % [q[0], q[1]])
		return
	await t.secs(3)
	if t.arg("CAST", "") == "":
		await t.shot("1昼"); g.walker.facing = -g.walker.facing; await t.secs(1); await t.shot("4振り返る"); g.walker.facing = -g.walker.facing
		for q in [["2夕", 5.0], ["3夜", -40.0]]: relight(q[1]); await t.secs(3); await t.shot(q[0])
		return
	await t.shot("0始まり"); g.magic.cast(); var r = g.magic.haven._ring(c); Engine.time_scale = .3
	for q in [["1走る", .2], ["2つながる", .36], ["3立つ", .55], ["4閉じる", .75], ["5陣", 1.9], ["6出る", 3.4], ["7落ちる", 4.7], ["8当たる", 5.15], ["9広がる", 6.5]]:
		while r.t < q[1]: await t.process_frame
		Engine.time_scale = .0001; await t.shot(q[0]); Engine.time_scale = .3
