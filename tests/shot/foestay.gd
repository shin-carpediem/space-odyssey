extends "res://tests/shot/beside.gd"
# 敵のいる場面に留まりつづける。版どうしの重さを交互に測るため (支度が済んだら READY)。 ?scene=foestay&TOUCH=1&K=懸層岩&H=昼
# K は敵の名か、溝 (刻まれた跡のそば) か、一撃 (番が来るたびに放つ。window.__turn)。攻めも溝もない前の版では、同じ所にただ立つ
var line: Array[Vector3] = []; var felled := []; var spot := Vector3.ZERO; var stage_: Node3D

func run(stage: ShotStage) -> void:
	t = stage; await t.start(); g = t.g; p = t.earth; Controls.touch = t.arg("TOUCH") == "1"; if Controls.touch: g._fit_scale()
	var k: String = t.arg("K", "懸層岩"); var who := "山嶽" if k in ["溝", "一撃"] else k; var base := t.here(); var face: Vector3 = g.walker.facing; var trench = load("res://world/trench.gd") if ResourceLoader.exists("res://world/trench.gd") else null
	for i in 3:   # 地形ができきってから、まわりの木と岩を倒す。混んでいると、倒した後から並んだ木が残っていた
		await t.until(func(): return p.pending.is_empty() and p.done.is_empty(), 60); g.magic._break(p, p.things_near(base, 260).filter(func(q): return q.kind != Fragile.BUILDING), false); await t.secs(1)
	g.monsters.clear(); var f: Node3D
	if who in Monsters.WARDS:
		var n := p.ruins[0]; await t.stand(n.position + n.basis.z * 21); sun(t.arg("H") == "夜"); await t.look(n.position + n.basis.y * 7); await t.secs(1)
		for q in g.monsters.list: q.free()
		g.monsters.list.clear(); f = load("res://life/ward.gd").new(g, p, n, who, "%d:%d:0" % [p.sys_id, p.body.index]) if ResourceLoader.exists("res://life/ward.gd") else Monsters.Foe.new(who, n.position, n.basis.z); p.add_child(f); g.monsters.list.append(f)
	else:
		sun(t.arg("H") == "夜"); var d: Vector3 = (base + face * FAR.get(who, 75.0)).normalized(); f = g.monsters.spawn(p, who, d * (p.R + p.ground(d)), -face)
	if who == "山嶽": f.rise = 0; f.held = 0   # 立ち上がりを待たない
	spot = f.pos; calm(f); var eye := func(): await aim(f, 1)   # 敵が出来てから。先に作ると、空の敵を覚えてしまう
	for i in 180: calm(f); await eye.call(); await t.process_frame
	if trench and k in ["溝", "一撃"]: line.assign(load("res://life/assault.gd")._lane(p, f.pos.normalized(), f.big() * f.girth * .9, base.normalized()))
	if k == "溝":
		g.monsters.clear(); f = null; if trench: trench.carve(p, line, 26.0, 18.0)
		await t.secs(3); await t.stand(base + face.cross(base.normalized()).normalized() * -45); eye = func(): await t.look(base + face * 200)
	if k == "一撃": await t.stand(base + face.cross(base.normalized()).normalized() * -45)   # 線の外。飛ばされると、立つ所が毎回変わる。反対の側は、目の前の幹が画面の半分を隠す
	g.fauna.clear(); g.fauna.wait = 1e9   # 動物が横切ると、描く量が番ごとに変わる
	for i in 240:
		if f: calm(f)
		await eye.call()
	if OS.has_environment("WOUT"): FileAccess.open(OS.get_environment("WOUT"), FileAccess.WRITE).store_string(where(f, base))   # 画面なしの確かめ (gate.py --ready) は印字を見せないので
	print(where(f, base)); print("READY"); var turn := 0
	while true:
		if f: calm(f)
		var now := int(str(JavaScriptBridge.eval("window.__turn||0")))
		if now != turn:   # 番が来た。描く量が毎回そろうかも出す
			print("COUNT %s %d: 描く回数 %d / 三角 %d" % [k, now, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)]); turn = now; print(where(f, base))
			if k == "一撃" and trench: strike(f)
		await eye.call(); await t.process_frame

func where(f: Node3D, base: Vector3) -> String:   # どの版でも同じ所から同じ物を見ているか
	var me := t.here(); var near := p.things_near(me, 200).filter(func(q): return q.kind in [Fragile.TREE, Fragile.ROCK] and not p.scars.has(q.id)).size()
	return "WHERE 動物 %d / 人のずれ %.1f m / 立つ木と岩 %d / 敵 %s" % [g.fauna.list.size(), me.distance_to(base), near, "なし" if not is_instance_valid(f) else "%.0f m 目線から %.0f 度 大きさ %.1f 姿のずれ %.0f m" % [f.pos.distance_to(me), rad_to_deg((-g.cam.global_basis.z).angle_to(p.global_position + f.position + f.pos.normalized() * f.big() * f.tall * .5 - g.cam.global_position)), f.big(), f.position.distance_to(f.pos)]]

func calm(f: Node3D) -> void:
	f.pos = spot   # 歩き方は版ごとに違う。同じ所に留めて、同じ見え方で比べる
	f.set("slam", 1e9); if "bite" in f: f.set("bite", 4.0)   # 攻めの有り無しで、測る中身が変わらないように。前の版の bite は、大きくすると姿が前へ飛んで写らない

func strike(f: Node3D) -> void:   # 前の一撃の残りと溝を消し、倒した木も立て直してから、もう一度放つ。遊ぶ時は36秒より短い間では続かないので、煙や土くれを重ねない
	var a = load("res://life/assault.gd"); if is_instance_valid(stage_): stage_.free()
	for n in p.get_children(): if n is CPUParticles3D or (n is OmniLight3D and n.omni_range > 100): n.queue_free()
	p.scars.trenches.clear(); p.call("_reshape"); for c in p.craters: c.t = 1.0   # 埋まる途中の溝も、すぐに片づける
	for q in felled: p.set_broken(q, false)
	stage_ = a._stage(p, f); felled = a._loose(p, line).map(func(q): return q[1]); a._sever(g, p, line, stage_, f.transform * a.CRACK, Color(f.row[3]))
