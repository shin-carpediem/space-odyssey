extends RefCounted
# 遺構と、その中心に眠る番人。外から、入口から、中で番人が目を覚ましたところ
func run(t: ShotStage) -> void:
	await t.boot(false, false); var g := t.g; g.hud.help = false; g.monsters.wait = 1e9; g.fauna.wait = 1e9
	var earth := t.planet("地球")
	for i in mini(int(t.arg("N", "2")), earth.ruins.size()):
		var n: Node3D = earth.ruins[i]; var up := n.position.normalized()
		await t.stand(n.position + n.basis.z * 150 + n.basis.x * 40); await t.look(n.position + up * 14); await t.secs(2); await t.shot("遺構%d_遠く" % i)
		await t.stand(n.position + n.basis.z * 110); await t.look(n.position + up * 14); await t.secs(2); await t.shot("遺構%d_外" % i)
		await t.stand(n.position + n.basis.z * 60 + n.basis.x * 2); await t.look(n.position + up * 10); await t.secs(2); await t.shot("遺構%d_参道" % i)
		await t.stand(n.position + n.basis.x * 43 + n.basis.z * 20); await t.look(n.position + n.basis.z * 46 + up * 8); await t.secs(2); await t.shot("遺構%d_列柱" % i)
		await t.stand(n.position + n.basis.z * 33); await t.look(n.position + up * 8); await t.secs(2); await t.shot("遺構%d_入口" % i)
		await t.stand(n.position + n.basis.z * 20); await t.look(n.position + up * 8); await t.secs(2.5); await t.shot("遺構%d_中" % i)
		var w: Array = g.monsters.list.filter(func(f): return f.ward != "" and f.home.distance_to(n.position) < 1)
		if w.is_empty(): continue
		if t.arg("SPELL", "") != "":   # 石室の中で技を撃つ。SPELL=蒼穹貫光 など
			t.m = g.magic; w[0].held = 1e9; await t.look(w[0].heart()); await t.cast(t.arg("SPELL", ""))
			for j in 3: await t.secs(.9); await t.shot("遺構%d_技%d" % [i, j])
			continue
		for j in 8: w[0].slam = 0; await t.secs(.1)   # 番人だけの大技が出るまで促す
		await t.secs(.9); await t.shot("遺構%d_大技" % i)
