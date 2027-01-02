extends RefCounted
# 遺構の番人3体を、石室での戦いの間に、正面から1枚ずつ撮る。目や紋が光っていなければ NG と書く。 tests/shot/run.sh wards 400
const MARK := {"石番兵": Vector3(0, 1.5, -.46), "氷晶兵": Vector3(0, 1.98, -.5), "鋼球兵": Vector3(0, 1.45, -.79)}   # 目や紋のまん中 (creatures/make.py)
func run(t: ShotStage) -> void:
	await t.boot(false, false); var g := t.g; var p := t.planet("地球"); g.hud.help = false; g.monsters.wait = 1e9; g.fauna.wait = 1e9; Intro.shows = false
	for k: String in MARK:
		var n: Node3D = p.ruins[range(p.ruins.size()).filter(func(i: int) -> bool: return Monsters.guard(p, i) == k)[0]]; await t.stand(n.position + n.basis.z * 22); g.walker.facing = -n.basis.z; g.walker.pitch = .35
		await t.until(func() -> bool: return p.settled() and g.prewarm.ready(n.get_meta("asked", [["", null]])), 90); var w: Ward
		var from := Time.get_ticks_msec()
		while Time.get_ticks_msec() - from < 20000 and not w:
			await t.process_frame; for f in g.monsters.list: if f is Ward and f.kind == k and not f.asleep and f._up == 1: w = f
		if not w: print("NG %s が起きない" % k); continue
		w.slam = 1e9; await t.secs(1); await RenderingServer.frame_post_draw; var view := g.get_viewport(); var img := view.get_texture().get_image(); var at := g.cam.unproject_position(w.global_transform * MARK[k]) * img.get_size().x / view.get_visible_rect().size.x; var best := 0.0
		for x in range(-8, 9): for y in range(-8, 9): var c := Vector2i(at) + Vector2i(x, y); if Rect2i(Vector2i.ZERO, img.get_size()).has_point(c): best = maxf(best, img.get_pixelv(c).v)
		print("光る所 %s: いちばん明るい点 %.2f、立って 1 秒" % [k, best]); if best < .5: print("NG %s の目や紋が暗い" % k)
		await t.shot(k)
	g.sound.music._drop()
