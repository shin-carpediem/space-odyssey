extends "res://tests/manner.gd"
# 攻めない代わりのふるまい: 遺構の番人は立ち上がって向き合い、追わず、道をあける
func run() -> void:
	await field(); await guarding()

func guarding() -> void:
	var n := earth.ruins[0]; var inv := n.basis.inverse()
	for k in Monsters.WARDS:
		title = "番人のふるまい " + k; earth.scars.wards.clear(); g.monsters.clear(); await stand(n.position + n.basis.z * 30)
		var w := Ward.new(g, earth, n, k, "%d:%d:0" % [earth.sys_id, earth.body.index]); g.monsters.planet = earth; earth.add_child(w); g.monsters.list.append(w); w.slam = 1e9; await secs(1); check(w.asleep and w._lean < -.25, "膝をついて眠っている")
		await stand(n.position + n.basis.z * 20 + n.basis.x * 8); await secs(9); var l := inv * (w.pos - n.position)
		check(w._up == 1 and absf(w._lean) < .17 and l.z > 1 and l.x > 1, "立ち上がり、奥への道をふさぐように向き合う %s" % l); check(w.fwd.dot((here() - w.pos).slide(n.basis.y).normalized()) > .95, "こちらを見ている")
		await stand(n.position - n.basis.z * 20 - n.basis.x * 20); await secs(1); var at := w.pos; await secs(8); check(w.pos.distance_to(at) < 3, "わきを抜けた人を追わない %.1f m" % w.pos.distance_to(at))
		g.monsters._hit(w, 1e6, 1); await secs(1)
		await stand(n.position + n.basis.z * 26); await secs(15); l = inv * (w.pos - n.position); check(l.x < -8, "砕けると、わきへ退いて道をあける %s" % l)
	g.monsters.clear(); earth.scars.wards.clear()
