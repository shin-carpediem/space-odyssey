extends "res://tests/shot/beside.gd"
# 敵のいる場面に留まりつづける。版どうしの重さを交互に測るため (支度が済んだら READY)。 ?scene=foestay&TOUCH=1&K=懸層岩&H=昼
# K は敵の名か、溝 (刻まれた跡のそば) か、一撃 (番が来るたびに放つ。window.__turn)。攻めも溝もない前の版では、同じ所にただ立つ
var line: Array[Vector3] = []; var felled := []

func run(stage: ShotStage) -> void:
	t = stage; await t.start(); g = t.g; p = t.earth; Controls.touch = t.arg("TOUCH") == "1"; if Controls.touch: g._fit_scale()
	var k: String = t.arg("K", "懸層岩"); var who := "山嶽" if k in ["溝", "一撃"] else k; var base := t.here(); var face: Vector3 = g.walker.facing; var trench = load("res://world/trench.gd") if ResourceLoader.exists("res://world/trench.gd") else null
	g.magic._break(p, p.things_near(base, 260).filter(func(q): return q.kind != Fragile.BUILDING), false); await t.secs(3); g.monsters.clear(); var f: Node3D
	if who in Monsters.WARDS:
		var n := p.ruins[0]; await t.stand(n.position + n.basis.z * 21); sun(t.arg("H") == "夜"); await t.look(n.position + n.basis.y * 7); await t.secs(1)
		for q in g.monsters.list: q.free()
		g.monsters.list.clear(); f = load("res://life/ward.gd").new(g, p, n, who, "%d:%d:0" % [p.sys_id, p.body.index]) if ResourceLoader.exists("res://life/ward.gd") else Monsters.Foe.new(who, n.position, n.basis.z); p.add_child(f); g.monsters.list.append(f)
	else:
		sun(t.arg("H") == "夜"); var d: Vector3 = (base + face * FAR.get(who, 75.0)).normalized(); f = g.monsters.spawn(p, who, d * (p.R + p.ground(d)), -face)
	if who == "山嶽": f.rise = 0; f.held = 0   # 立ち上がりを待たない
	calm(f); var eye := func(): await aim(f, 1)   # 敵が出来てから。先に作ると、空の敵を覚えてしまう
	for i in 180: await eye.call(); await t.process_frame
	if trench and k in ["溝", "一撃"]: line.assign(load("res://life/assault.gd")._lane(p, f.pos.normalized(), f.big() * f.girth * .9, base.normalized()))
	if k == "溝":
		g.monsters.clear(); f = null; if trench: trench.carve(p, line, 26.0, 18.0)
		await t.secs(3); await t.stand(base + face.cross(base.normalized()).normalized() * 45); eye = func(): await t.look(base + face * 200)
	if k == "一撃": await t.stand(base + face.cross(base.normalized()).normalized() * 45)   # 線の外。飛ばされると、立つ所が毎回変わる
	print("READY"); var turn := 0
	while true:
		if f: calm(f)
		var now := int(str(JavaScriptBridge.eval("window.__turn||0")))
		if now != turn:   # 番が来た。描く量が毎回そろうかも出す
			print("COUNT %s %d: 描く回数 %d / 三角 %d" % [k, now, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)]); turn = now
			if k == "一撃" and trench: strike(f)
		await eye.call(); await t.process_frame

func calm(f: Node3D) -> void: for q in ["slam", "bite"]: if q in f: f.set(q, 1e9)   # 攻めの有り無しで、測る中身が変わらないように

func strike(f: Node3D) -> void:   # 前の溝を消し、倒した木も立て直してから、もう一度放つ
	var a = load("res://life/assault.gd"); p.scars.trenches.clear(); p.call("_reshape"); for q in felled: p.set_broken(q, false)
	felled = a._loose(p, line).map(func(q): return q[1]); a._sever(g, p, line, a._stage(p, f), f.transform * a.CRACK, Color(f.row[3]))
