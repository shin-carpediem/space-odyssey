extends RefCounted
# 始まりの場所を、いくつかの向きで撮る
func run(t: ShotStage) -> void:
	await t.boot(false, false); var g := t.g; g.hud.help = false; g.monsters.wait = 1e9
	var up := (g.walker.pos - g.near.position).normalized()
	await t.secs(3); await t.shot("1正面")
	g.walker.facing = g.walker.facing.rotated(up, 1.6); await t.secs(1); await t.shot("2横")
	g.walker.pitch = .5; await t.secs(.5); await t.shot("3見上げ"); g.walker.pitch = 0
	g.walker.facing = g.walker.facing.rotated(up, 1.6); await t.secs(1); await t.shot("4後ろ")
	g.walker.pitch = 1.1; await t.secs(.5); await t.shot("5空"); g.walker.pitch = 0
	g.walker.facing = g.walker.facing.rotated(up, 1.6); g.walker.pitch = .25; await t.secs(1); await t.shot("6反対")
