extends RefCounted
# 遺構と、その中心に眠る番人。離れて一枚、近づいて目を覚ましたところを一枚
func run(t: ShotStage) -> void:
	await t.boot(false, false); var g := t.g; g.hud.help = false; g.monsters.wait = 1e9; g.fauna.wait = 1e9
	var earth := t.planet("地球")
	for i in mini(int(t.arg("N", "2")), earth.ruins.size()):
		var n: Node3D = earth.ruins[i]; var up := n.position.normalized()
		await t.stand(n.position + n.basis.z * 70); await t.look(n.position + up * 8); await t.secs(2); await t.shot("遺構%d_遠" % i)
		await t.stand(n.position + n.basis.z * 34); await t.look(n.position + up * 8); await t.secs(2.5); await t.shot("遺構%d_近" % i)
