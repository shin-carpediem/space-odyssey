extends RefCounted
# 浮いた街の別世界を、裂け目の外から、昇る穴、足場、街、怪物まで順に撮る。 ARGS='ONLY=0,1' で場面を選ぶ (0 外 / 1 昇る / 2 足場と街 / 3 怪物 / 4 落ちる、守りの円 / 5 橋の端 / 6 中だけの技)
var t: ShotStage; var a: Aloft; var p: Planet
func run(stage: ShotStage) -> void:
	t = stage; await t.start(); p = t.earth; a = p.aloft; var g := t.g; var up := a.host.position.normalized(); var c := a.well
	g.star.position = p.position + p.global_basis * (up * .75 + c.out * .55 + up.cross(c.out) * .4).normalized() * 60000
	var go := func(k: String) -> bool: return t.arg("ONLY") == "" or t.arg("ONLY").split(",").has(k)
	await t.stand(c.mouth + c.out * 24); await t.secs(5)
	if go.call("0"):
		for q: Array in [["00遠く", 62.0, 42.0, 12.0], ["01裂け目の前", 15.0, 6.0, 5.0], ["02戸口", 2.5, 3.0, 0.0]]:
			var d: Vector3 = (c.mouth + c.out * q[1] + up.cross(c.out) * q[3]).normalized(); await t.stand(d * (p.R + p.ground(d))); await t.secs(1); await t.look(c.mouth + up * q[2] - c.out * 3); await t.secs(.5); await t.shot(q[0])
	for i in 600: if not a.ready_(): await t.frames(1)
	var low := a.host.position + up * Pillars.FLOOR; if go.call("0"): await t.stand(low + c.out * 11); g.walker.place(p.position + low + c.out * 11, -c.out); await _aim(.12, -c.out); await t.shot("03入ってすぐ")
	await t.stand(low - c.out * 2.5); g.walker.place(p.position + low - c.out * 2.5, c.out); a._armed = false
	if go.call("1"): await t.look(c.mouth + up * 2); await t.secs(.4); await t.shot("10中から外"); await _aim(1.35, -c.out); await t.shot("11見上げる")
	a._armed = true; g.walker.facing = -c.out; g.walker.pitch = .55
	for q: Array in [["12昇りはじめ", 2.6], ["13移る前", 5.0], ["14移った後", 5.9], ["15上の口", 8.4]]:
		for i in 2000: if a._t < q[1]: await t.frames(1)
		if go.call("1"): Engine.time_scale = .001; await t.frames(2); await t.shot(q[0]); Engine.time_scale = 1
	for i in 2000: if a._t >= 0: await t.frames(1)
	if go.call("2"):
		await see("20出た所", Vector3(0, Aloft.TOP, 2), Aloft.TOWN + Vector3(10, 22, 0)); await see("21足場と石", Vector3(10, Aloft.TOP, 12), Aloft.FIELD + Vector3(0, 12, 0)); var two: Vector3 = preload("res://world/aloft_bake.gd").steps()[1][0]; await see("22渡る石", two, Aloft.TOWN + Vector3(0, 8, 0))
		await see("23街の一角", Aloft.TOWN + Vector3(9, .2, 33), Aloft.TOWN + Vector3(-9, 13, -14)); await see("25階段", Aloft.TOWN + Vector3(-24, .2, 3), Aloft.TOWN + Vector3(-50, 6, 15)); await see("26高い床への階段", Aloft.TOWN + Vector3(27, .2, -3), Aloft.TOWN + Vector3(42, 9, -27)); await see("24街の床", Aloft.TOWN + Vector3(-2, .2, 15), Aloft.TOWN + Vector3(3, -3, -3)); await see("25足もと", Aloft.TOWN + Vector3(2, .2, 5), Aloft.TOWN + Vector3(3.5, -4, 1)); await see("26街から怪物", Aloft.TOWN + Vector3(36, .4, 9), Aloft.FIELD + Vector3(0, 14, 0))
		var on: Array = preload("res://world/aloft_bake.gd").steps(); var mid: Vector3 = (on[2][0] + on[3][0]) / 2; await see("28橋の上", mid + Vector3.UP * .6, mid.lerp(on[3][0], 1.2) + Vector3(0, -7, 0)); await see("29橋から怪物", (on[8][0] + on[9][0]) / 2 + Vector3.UP * .6, Aloft.FIELD + Vector3(0, 8, 0))
		await see("27高い床", Aloft.TOWN + Vector3(-60, 9.3, 30), Aloft.TOWN + Vector3(0, 12, 0))
	if go.call("5"):   # 橋の端が石に載る所を、みな
		var i := 0
		for line: Array in preload("res://world/aloft_bake.gd").roads():
			for end: Array in [[line[0], line[2]], [line[-1], line[-3]]]:
				t.g.walker.place(p.position + a.transform * (end[1] as Vector3), a.basis.z); a._fell = -1; a._spot = a._local(a.transform * (end[1] as Vector3)); a._seen = a._spot; a._armed = false
				for k in 3: await t.look(a.transform * (end[0] as Vector3)); await t.secs(.3)
				await t.shot("6%02d端" % i); i += 1
	if go.call("3"): await _foe()
	if go.call("4"):
		await see("50円を張る前", Vector3(10, Aloft.TOP, -18), Aloft.TOWN + Vector3(0, 18, 0)); t.g.magic.choose(0); t.g.magic.cast(); await t.secs(1.6); await t.shot("51守りの円")
		await t.secs(6); var l := Vector3(24, Aloft.TOP, 8); await see("52へり", l, l + Vector3(30, -20, 10)); g.walker.place(p.position + a.transform * (Aloft.on(Vector3(34, Aloft.TOP - 1, 12)).origin), a.basis.x); await t.secs(3.4); await t.shot("53風に戻される")
	if go.call("6"):
		await see("70技の前", Aloft.FIELD + Vector3(-9, .2, 22), Aloft.FIELD + Vector3(0, 10, 0)); var h: Lacquer = g.monsters.list.filter(func(q): return q is Lacquer)[0]
		for q: Array in [[0, [.5, 1.1, 1.7]], [1, [.5, 1.0, 1.8]], [2, [.35, .7, 1.2]]]:
			h._do(""); await t.look(h.face_at(g.magic._eye(), g.magic._look())[0]); g.magic.choose(q[0]); await t.secs(1); g.magic.cast(); var was := 0.0
			for s: float in q[1]: await t.secs(s - was); was = s; Engine.time_scale = .001; await t.frames(2); await t.shot("7%d%s %.1f" % [q[0] + 1, g.magic.current.name, s]); Engine.time_scale = 1
			await t.secs(2)
func _aim(pitch: float, face: Vector3) -> void: t.g.walker.facing = face; t.g.walker.pitch = pitch; await t.secs(.4)
func see(name: String, l: Vector3, to: Vector3) -> void:
	t.g.walker.place(p.position + a.transform * Aloft.on(l).origin, a.basis.z); a._fell = -1; a._spot = l; a._seen = l; a._armed = false; for i in 3: await t.look(a.transform * Aloft.on(to).origin); await t.secs(.35)
	await t.shot(name)
func _foe() -> void:
	var g := t.g; var foot := Aloft.FIELD + Vector3(-14, 0, 29); var to := Aloft.FIELD + Vector3(0, 15, 0); await see("30静か", Aloft.FIELD + Vector3(-16, 0, 27), to)
	g.walker.place(g.walker.pos, a.basis.z); await t.secs(1.5); await t.shot("30矢印"); var h: Lacquer = g.monsters.list.filter(func(q): return q is Lacquer)[0]; h.wake()
	var snap := func(name: String, act: String, sec: float, at := to) -> void:
		for i in 1500: if h.act != act or h.t < sec: await t.frames(1)
		g.walker.place(p.position + a.transform * Aloft.on(foot).origin, a.basis.z); await t.look(a.transform * Aloft.on(at).origin); Engine.time_scale = .001; await t.frames(3); await t.shot(name); Engine.time_scale = 1
	var low := Aloft.FIELD + Vector3(0, 9, 0); await snap.call("31ひるがえる", "wake", 1.3)
	for q: Array in [["32前ぶれ", "warn", 1.2], ["33ひるがえる", "strike", .35], ["34光が落ちる", "strike", .95], ["35なでる", "strike", 2.0], ["36なで終わる", "strike", 3.6], ["37空に溶ける", "open", 1.6], ["38朱に戻る", "open", 3.95]]: await snap.call(q[0], q[1], q[2], low)
	foot = Aloft.FIELD + Vector3(-9, 0, 18); g.walker.place(p.position + a.transform * Aloft.on(foot).origin, a.basis.z); await snap.call("39薙ぐ前", "warn", 2.7); foot = Aloft.FIELD + Vector3(-12, 0, 27); await snap.call("40薙ぐ", "strike", .6)
	for k in 2: h.strike(1e6, 900 + k); await snap.call("41傷%d" % (k + 1), "", 1.0); h._do("")
	h.strike(1e6, 950)
	for q: Array in [["44開く", 2.8], ["45はがれる", 5.6], ["46消える", 9.4]]:
		for i in 1500: if h.dying < q[1]: await t.frames(1)
		Engine.time_scale = .001; await t.look(a.transform * Aloft.on(to).origin); await t.frames(2); await t.shot(q[0]); Engine.time_scale = 1
