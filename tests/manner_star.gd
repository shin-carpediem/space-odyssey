extends "res://tests/manner.gd"
# 攻めない代わりのふるまい: 星の獣は見つめて、ついて来るか離れる。遺構の番人は立ち上がって向き合い、身を守り、道をあける
func run() -> void:
	await gazing(await field()); await guarding()

func gazing(base: Vector3) -> void:
	for k in Monsters.KINDS: if Monsters.KINDS[k][1] in Monsters.ASTRAL: for shy in [false, true]:
		title = "見つめる " + k; var f := await put(k, base, 80); f.shy = shy; f.mood = 1e9; f.fwd = f.fwd.rotated(f.pos.normalized(), 2.5); var d0 := f.pos.distance_to(here()); await secs(12)
		check(f.fwd.dot((here() - f.pos).slide(f.pos.normalized()).normalized()) > .97, "向きを変えて、こちらを見つめる"); var d1 := f.pos.distance_to(here())
		check(d1 > d0 + 10 if shy else d1 < d0 - 10, "%s %.0f → %.0f m" % ["見つめたまま離れていく" if shy else "ついて来る", d0, d1])

func guarding() -> void:
	var n := earth.ruins[0]; var inv := n.basis.inverse()
	for k in Monsters.WARDS:
		title = "番人のふるまい " + k; earth.scars.wards.clear(); g.monsters.clear(); await stand(n.position + n.basis.z * 30)
		var w := Ward.new(g, earth, n, k, "%d:%d:0" % [earth.sys_id, earth.body.index]); g.monsters.planet = earth; earth.add_child(w); g.monsters.list.append(w); await secs(1); check(w.asleep and w._lean < -.25, "膝をついて眠っている")
		await stand(n.position + n.basis.z * 20 + n.basis.x * 8); await secs(9); var l := inv * (w.pos - n.position)
		check(w._up == 1 and absf(w._lean) < .17 and l.z > 1 and l.x > 1, "立ち上がり、奥への道をふさぐように向き合う %s" % l); check(w.fwd.dot((here() - w.pos).slide(n.basis.y).normalized()) > .95, "こちらを見ている")
		await stand(n.position - n.basis.z * 20 - n.basis.x * 20); await secs(1); var at := w.pos; await secs(8); check(w.pos.distance_to(at) < 3, "わきを抜けた人を追わない %.1f m" % w.pos.distance_to(at))
		await stand(w.pos + n.basis.z * 1.55 * w.big()); g.monsters._hit(w, 1e6, 1); await secs(3); eq(w.act, "guard", "砕けると身を守る")
		var ring: Array = n.get_children().filter(func(c): return c is MultiMeshInstance3D and c.multimesh.instance_count in range(6, 12) and c.material_override.get_shader_parameter("raw") and c.multimesh.mesh != Fx._kept.get("ward_shard"))
		check(ring.size() == 1 and range(ring[0].multimesh.instance_count).all(func(i): var q: Vector3 = ring[0].multimesh.get_instance_transform(i).origin - inv * (here() - n.position); return Vector2(q.x, q.z).length() > 4), "守りの環は、番人のまわりだけ。人の足もとには立たない")
		await stand(n.position + n.basis.z * 26); await secs(14); l = inv * (w.pos - n.position); check(l.x < -8, "砕けると、わきへ退いて道をあける %s" % l)
	g.monsters.clear(); earth.scars.wards.clear()
