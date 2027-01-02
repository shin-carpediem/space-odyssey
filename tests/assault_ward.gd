extends "res://tests/calm.gd"
# 遺構の番人の攻め: 前ぶれのあとに放つ、逃げ場がある、当たれば突き飛ばされるだけ。石室に収まり、わきを通って奥へ入り、出られること
func run() -> void:
	await field(); var before: int = earth.scars.broken.size()
	for k in Monsters.WARDS: fits(k)
	for k in Monsters.WARDS: await hall(k)
	title = "番人が途中で消える"; for k in Monsters.WARDS: await gone(earth.ruins[0], k)
	eq(earth.scars.broken.size(), before, "番人の攻めは、街も野も壊さない"); check(earth.cities.all(func(c): return c.things.all(func(t): return not earth.scars.has(t.id))) and earth.craters.is_empty(), "地面もえぐらない")

# 大きくなった番人が、立つ所のどこでも、天井・壁・奥の石柱にめり込まない。体の点を一つずつ確かめる
func fits(k: String) -> void:
	title = "石室に収まる " + k; var n := earth.ruins[0]; var w := Ward.make(g, earth, n, k, "x"); var pts := []; var gap := 1e9; var wall := 1e9; var post := 1e9
	for mi in w.find_children("*", "MeshInstance3D", true, false): for i in mi.mesh.get_surface_count(): for v in mi.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]: pts.append(v * w.big())
	var at := Ward.POSTS.duplicate(); for i in 8: at.append(Vector3.BACK.rotated(Vector3.UP, i * TAU / 8) * Ward.ROAM)
	for q: Vector3 in at: for turn in 3:
		var b := Basis(Vector3.UP, turn * 1.1)
		for i in range(0, pts.size(), 7): var v: Vector3 = b * pts[i] + q; var d := Vector2(v.x, v.z).length(); gap = minf(gap, Crypt.roof(d) - v.y - Crypt.FLOOR); wall = minf(wall, Crypt.APO - d); if q in Ward.POSTS: post = minf(post, maxf(absf(v.x - 11), absf(v.z + 26)) - 2.5)
	check(gap > .5 and wall > 2 and post > 1, "天井まで %.1f m、壁まで %.1f m、奥の石柱まで %.1f m" % [gap, wall, post]); check(w.room() < Planet.HALL - Ward.ROAM + 2 , "わきを通れる広さが残る"); w.free()

func hall(k: String) -> void:
	title = "番人の攻め " + k; var n := earth.ruins[0]; var at := func(z: float, x := 0.0) -> Vector3: return n.position + n.basis.z * z + n.basis.x * x
	g.monsters._back.clear(); g.monsters.clear(); await stand(at.call(18.0)); g.walker.facing = -n.basis.z
	g.monsters.clear()   # 立っている間に、ゲームが置いた番人。二体いると、片方が待つ
	var w := Ward.make(g, earth, n, k, "%d:%d:0" % [earth.sys_id, earth.body.index]); g.monsters.planet = earth; earth.add_child(w); g.monsters.list.append(w); await secs(1); check(not w.asleep, "奥へ進むと目を覚ます")
	await great(w, n, at); w.slam = 1e9; await until(func(): return w.act == "", 8)
	for q in [1, 2]:
		await stand(at.call(18.0)); g.monsters._hit(w, 1e6, q); eq(w.stage, q, "殻が砕ける"); await secs(.5); Engine.time_scale = 1
		check(await until(func(): return w.act == "warn", 3) and await until(func(): return w.act == "open", 3), "砕けるたび、大技を放つ"); w.slam = 1e9; check(await until(func(): return w.act == "", 6) and w.dying < 0, "番人は立ち直っている")
	# 番人のわきを歩いて奥へ入り、歩いて出る
	for run_ in [[-1.0, -28.0], [1.0, 60.0]]:
		await stand(at.call(18.0 if run_[0] < 0 else -28.0, -15.0)); g.walker.facing = n.basis.z * run_[0]; g.walker.pitch = 0; var bend: float = 0.0
		press(KEY_W, true)
		for i in 1800:
			var l: Vector3 = n.basis.inverse() * (here() - n.position); if (l.z - run_[1]) * run_[0] >= 0: break
			g.walker.facing = (at.call(run_[1], -15.0 if run_[0] < 0 else 0.0 if l.z > 8 else -15.0) - here()).slide(here().normalized()).normalized(); await frames(1); bend += 1
		press(KEY_W, false); await frames(1)
		var now: Vector3 = n.basis.inverse() * (here() - n.position); check((now.z - run_[1]) * run_[0] >= -.5, "%s (%.0f コマ、いま %s)" % ["番人のわきを通って、奥へ入れる" if run_[0] < 0 else "奥から、外の参道まで歩いて出られる", bend, now])
	await stand(at.call(18.0)); g.monsters._hit(w, 1e6, 3); await frames(1); check(w.dying >= 0 and g.monsters._back.size() == 1, "技で倒せる"); await secs(Ward.FALL + 1); Engine.time_scale = 1; g.monsters._back.clear(); g.monsters.clear()

# ときどき放つ大技。どこに立っていても、前ぶれのあいだに歩いて出られる安全な所がある
func great(w: Ward, n: Node3D, at: Callable) -> void:
	await until(func(): return w._up == 1, 5); var inv := n.basis.inverse(); var rng := RandomNumberGenerator.new(); rng.seed = 5; var worst := 0.0
	for i in 40:
		var a := rng.randf() * TAU; var q := Vector3(sin(a), 0, cos(a)) * rng.randf_range(4, 32); var me: Vector3 = n.position + n.basis * q; if me.distance_to(w.pos) < w.big() * w.girth: continue
		w._warn(me); var best := 1e9
		for r in range(0, 14): for t in 24:
			var c := q + Vector3(sin(t * TAU / 24), 0, cos(t * TAU / 24)) * r
			if Vector2(c.x, c.z).length() < 33 and w._spots.all(func(s): return Vector2(s[0].x - c.x, s[0].z - c.z).length() > Ward.REACH + .3): best = minf(best, r)
		worst = maxf(worst, best)
	check(worst <= 7 * (Ward.WARN - .4), "前ぶれのあいだに歩いて逃げられる所が、いつもある いちばん遠くて %.0f m" % worst); w._clear_sign(); w.act = ""
	await stand(at.call(18.0)); g.monsters.busy = 1e9; w.slam = 0; await frames(9); eq(w.act, "", "ほかの巨体が放っている間は、待つ"); g.monsters.busy = 0
	w._wound = false; var from := here(); await frames(3); check(g.monsters.busy > Ward.WARN, "番人が放つ間は、ほかの巨体が待つ"); check(w.act == "warn" and w._sign != null, "放つ前に、床の裂け目が当たる所を知らせる")
	var sec := 0.0; while w.act == "warn" and sec < 5: await frames(1); sec += 1 / 60.0
	check(sec > 1.5 and here().distance_to(from) < .05, "前ぶれは避けられる長さで、そのあいだは動かされない %.1f 秒" % sec)
	var most := 0.0
	for i in 120: await frames(1); most = maxf(most, here().distance_to(from))
	check(w._wound == (most > 1) and most < 25 and g.mode == g.Mode.WALK, "当たれば突き飛ばされるだけで、倒れない %.1f m" % most); check(Vector2((inv * (here() - n.position)).x, (inv * (here() - n.position)).z).length() < Planet.HALL, "壁の外へは飛ばされない")
	await stand(at.call(60.0)); w.slam = 0; w.act = ""; g.monsters.busy = 0; await secs(3); eq(w.act, "", "石室の外の人は攻めない"); await stand(at.call(18.0))

# 前ぶれの途中や、放った直後に番人が消えても、落ちず、何も残らない
func gone(n: Node3D, k: String) -> void:
	await stand(n.position + n.basis.z * 18); g.monsters.clear(); g.monsters.planet = earth; g.monsters._back["%d:%d:0" % [earth.sys_id, earth.body.index]] = 1e9; await secs(3)   # 次の番人が勝手に起きないように
	for when in [.5, 1.7, 2.0, 2.5, 3.2]: for how in ["free", "queue_free"]:
		for q in g.monsters.list: q.free()
		g.monsters.list.clear(); var w := Ward.make(g, earth, n, k, "%d:%d:0" % [earth.sys_id, earth.body.index]); earth.add_child(w); g.monsters.list.append(w); w.asleep = false; w.slam = 1e9; await secs(.2); check(is_instance_valid(w), "番人がいる"); var had := n.get_child_count()
		w._warn(here()); await secs(when); g.monsters.list.erase(w); w.call(how); await secs(2.4)
		check(n.get_child_count() <= had and not n.get_children().any(func(c): return c is MeshInstance3D and c.material_override is ShaderMaterial and c.material_override.shader.resource_path.ends_with("fissure.gdshader")), "%.1f 秒で%s: 前ぶれも大技も残らない" % [when, how])
