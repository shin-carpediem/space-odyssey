extends "res://tests/calm.gd"
# だれも攻めない: 遺構の番人。わきを通って奥へ入り、出られること
func run() -> void:
	await field()
	for k in Monsters.WARDS: fits(k)
	for k in Monsters.WARDS: await hall(k)

# 大きくなった番人が、立つ所のどこでも、天井・壁・奥の石柱にめり込まない。体の点を一つずつ確かめる
func fits(k: String) -> void:
	title = "石室に収まる " + k; var n := earth.ruins[0]; var w := Ward.new(g, earth, n, k, "x"); var pts := []; var gap := 1e9; var wall := 1e9; var post := 1e9
	for mi in w.find_children("*", "MeshInstance3D", true, false): for i in mi.mesh.get_surface_count(): for v in mi.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]: pts.append(v * w.big())
	var at := Ward.POSTS.duplicate(); for i in 8: at.append(Vector3.BACK.rotated(Vector3.UP, i * TAU / 8) * Ward.ROAM)
	for q: Vector3 in at: for turn in 3:
		var b := Basis(Vector3.UP, turn * 1.1)
		for i in range(0, pts.size(), 7): var v: Vector3 = b * pts[i] + q; var d := Vector2(v.x, v.z).length(); gap = minf(gap, Crypt.roof(d) - v.y - Crypt.FLOOR); wall = minf(wall, Crypt.APO - d); if q in Ward.POSTS: post = minf(post, maxf(absf(v.x - 11), absf(v.z + 26)) - 2.5)
	check(gap > .5 and wall > 2 and post > 1, "天井まで %.1f m、壁まで %.1f m、奥の石柱まで %.1f m" % [gap, wall, post]); check(w.room() < Planet.HALL - Ward.ROAM + 2 , "わきを通れる広さが残る"); w.free()

func hall(k: String) -> void:
	title = "攻めない 番人 " + k; var n := earth.ruins[0]; var at := func(z: float, x := 0.0) -> Vector3: return n.position + n.basis.z * z + n.basis.x * x
	earth.scars.wards.clear(); g.monsters.clear(); await stand(at.call(18.0)); g.walker.facing = -n.basis.z
	var w := Ward.new(g, earth, n, k, "%d:%d:0" % [earth.sys_id, earth.body.index]); g.monsters.planet = earth; earth.add_child(w); g.monsters.list.append(w); await secs(1); check(not w.asleep, "奥へ進むと目を覚ます")
	await still(20); calm("番人のそばに 20 秒立っても")
	g.walker.pos = earth.position + w.pos; await stand(here()); await still(6); calm("番人に触れていても")
	for s in [1, 2]:
		await stand(at.call(18.0)); g.monsters._hit(w, 1e6, s); eq(w.stage, s, "殻が砕ける"); await secs(.5); Engine.time_scale = 1
		await still(12); calm("殻が %d 段砕けても" % s); check(w.dying < 0 and w.act == "", "番人は立ち直っている")
	# 番人のわきを歩いて奥へ入り、歩いて出る
	for run_ in [[-1.0, -28.0], [1.0, 60.0]]:
		await stand(at.call(18.0 if run_[0] < 0 else -28.0, -15.0)); g.walker.facing = n.basis.z * run_[0]; g.walker.pitch = 0; var bend: float = 0.0
		press(KEY_W, true)
		for i in 1800:
			var l: Vector3 = n.basis.inverse() * (here() - n.position); if (l.z - run_[1]) * run_[0] >= 0: break
			g.walker.facing = (at.call(run_[1], -15.0 if run_[0] < 0 else 0.0 if l.z > 8 else -15.0) - here()).slide(here().normalized()).normalized(); await frames(1); bend += 1
		press(KEY_W, false); await frames(1)
		var now: Vector3 = n.basis.inverse() * (here() - n.position); check((now.z - run_[1]) * run_[0] >= -.5, "%s (%.0f コマ、いま %s)" % ["番人のわきを通って、奥へ入れる" if run_[0] < 0 else "奥から、外の参道まで歩いて出られる", bend, now])
	await stand(at.call(18.0)); g.monsters._hit(w, 1e6, 3); check(w.dying >= 0 and earth.scars.wards.size() == 1, "技で倒せる"); await secs(Ward.FALL + 1); Engine.time_scale = 1; earth.scars.wards.clear(); g.monsters.clear()
