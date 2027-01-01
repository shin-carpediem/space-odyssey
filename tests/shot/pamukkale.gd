extends RefCounted
# パムッカレの丘の中を、入口から奥まで歩いた順に撮り、受け台に乗って上がる途中も撮る。ONLY=7,9 なら、その番号で始まるものだけ (乗るのは r)
func run(t: ShotStage) -> void:
	await t.start(); var w: Node3D = t.earth.wonders.filter(func(q): return q.get_meta("name") == "パムッカレ")[0]; var at := func(v: Vector3) -> Vector3: return w.transform * v
	var only := t.arg("ONLY").split(",", false); var want := func(n: String) -> bool: return only.is_empty() or Array(only).any(func(o: String) -> bool: return n.begins_with(o))
	for q in [["1外_遠く", Vector3(260, 5, -60), Vector3(0, 15, 0)], ["2外_前", Vector3(80, 1, -14), Vector3(60, 6, -10)], ["3入口", Vector3(68, 1, -9.5), Vector3(58, 4, -11)], ["4通路", Vector3(44, 1, -23.2), Vector3(34, 2, -29)], ["5通路_奥", Vector3(-17, -.7, -23.5), Vector3(-29, 0, -13)], ["6せり出し", Vector3(-22, -3.2, 15.4), Vector3(20, -4, 14)], ["7床から", Vector3(2, -20, -6), Vector3(16, -8, 20)], ["7a受け台", Vector3(19.5, -20, 24), Vector3(15, -14, 10)], ["7b橋の上", Vector3(24, -7.6, -3.6), Vector3(33, -9, 14)], ["7c歯車の間近", Vector3(21, -20, 14), Vector3(13, -8, 22)], ["8街の下の道", Vector3(23.8, -14, 21.5), Vector3(25.6, -11, 4)], ["8b街の上の道", Vector3(33.8, -8, 20), Vector3(34.5, -6, 2)], ["9広間", Vector3(3, -20, -31), Vector3(2, -14, -46)], ["5a通路_中ほど", Vector3(10, 0, -25), Vector3(-6, 1.6, -25.5)], ["9a広間の床", Vector3(6, -20, -32), Vector3(1, -20, -41)]]:
		if not want.call(q[0]): continue
		var p: Vector3 = at.call(q[1]); var g: Game = t.g; g.walker.pos = g.near.position + p.normalized() * (g.near.R + g.near.wade(p.normalized(), (at.call(q[1] + Vector3.UP * 1.5)).length())); g.walker.vel = Vector3.ZERO
		for i in 3000:   # 中の描き方の支度が済むまで
			if g.near.works and g.near.works._fit > 4: break
			await t.frames(1)
		await t.look(at.call(q[2])); await t.secs(3 if q[0][0] != "1" else 6); await t.shot(q[0])
	if not want.call("r"): return
	var k: Works = t.g.near.works; var low := func() -> int: return k._seats.find_custom(func(m: MeshInstance3D) -> bool: return m.position.y < -19.2 and m.position.z > 11 and m.position.z < 15)   # 上がり始める受け台
	while low.call() < 0: await t.frames(1)
	var n: int = low.call(); var g: Game = t.g; var put: Vector3 = at.call(k._seats[n].position + Vector3.UP * .1); g.walker.pos = g.near.position + put; g.walker.vel = Vector3.ZERO
	for i in 5:
		var s: Vector3 = k._seats[n].position; print("受け台の高さ ", s.y, " 人との隔たり ", (g.walker.pos - g.near.position).distance_to(at.call(s))); await t.look(at.call(Vector3(33, [-14.0, -12.0, -11.0, -9.0, -7.0][i], [16.0, 14.0, 10.0, 5.0, 0.0][i]))); await t.shot("r%d乗って上がる" % (i + 1)); await t.secs(2.6)
