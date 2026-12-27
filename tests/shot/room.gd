extends RefCounted
# 始まりの街の建物に入り、1階と展望室を撮る
func run(t: ShotStage) -> void:
	await t.boot(false, false); var g := t.g; g.hud.help = false; g.monsters.wait = 1e9
	var city: City = g.near.cities[0]
	var bs := city.buildings.filter(func(b): return b.enterable() and b.tall())
	var up := (g.walker.pos - g.near.position).normalized()
	for i in 2:
		g._enter_room(bs[i * 7]); await t.secs(2); await t.shot("%d階下" % i)
		g.walker.facing = g.walker.facing.rotated((g.walker.pos - g.near.position).normalized(), 2.2); await t.secs(.5); await t.shot("%d階下の横" % i)
		g._enter_room(bs[i * 7], true); await t.secs(2); await t.shot("%d展望" % i)
