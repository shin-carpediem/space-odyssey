extends RefCounted
# 通りの車を、近くから撮る
func run(t: ShotStage) -> void:
	await t.boot(false, false); var g := t.g; g.hud.help = false; g.monsters.wait = 1e9
	await t.secs(3)
	var done := {}
	for c in g.near.cities.filter(func(c): return c.crowd.visible):   # 遠い街の乗り物は描かれないので、いまいる街だけ
		for i in mini(12, c.rides.size()):
			var r = c.rides[i]; var k: int = r.node.get_child(0).mesh.get_rid().get_id() % 100000
			if done.has(k) or not r.node.visible: continue
			done[k] = true
			var p: Vector3 = r.node.global_position - g.near.position; var up := p.normalized()
			await t.stand(p + (r.node.global_basis.x * 4.5 - r.node.global_basis.z * 3.5)); await t.look(r.node.global_position - g.near.position + up * .8); await t.frames(3)
			await t.look(r.node.global_position - g.near.position + up * .8); await t.frames(2); await t.shot("車%d" % k)
