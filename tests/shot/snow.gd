extends RefCounted
# 雪面を、雪の境目(緯度二通り)と極地で撮る。斜めの日でざらつかないかを見る
func run(t: ShotStage) -> void:
	await t.boot(false, false); var g := t.g; g.hud.help = false; g.monsters.wait = 1e9
	var earth := t.planet("地球"); var d0 := (g.star.position - earth.position).normalized(); d0.y = 0; d0 = d0.normalized()
	for y in [.84, .88, .97]:
		var d := t.meadow(earth, (d0 * sqrt(1 - y * y) + Vector3.UP * y).normalized())
		await t.stand(d * earth.R); await t.look((d + d0 * .01).normalized() * earth.R); g.walker.pitch = -.25; await t.secs(3); await t.shot("緯度%d" % int(y * 100))
