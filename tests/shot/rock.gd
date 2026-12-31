extends RefCounted
# 野の大きな岩へ、キーを押して実際に歩き、ぶつかった所と、登って上に立った所を撮る。本人の目と、横から (人のいる所に、背丈 1.75m の橙の目印を立てる)
# ARGS='WHO=地球,火星&N=2' tests/shot/run.sh rock 300   WHO: 星の名、N: 岩の数、AT: 何番目の岩から
func run(t: ShotStage) -> void:
	await t.boot(); var g := t.g; g.hud.help = false; g.monsters.wait = 1e9; g.fauna.wait = 1e9
	var body := MeshInstance3D.new(); var form := CapsuleMesh.new(); form.radius = .28; form.height = 1.75; body.mesh = form; body.material_override = Themes.mat(Color(1, .35, .05), 0, 0, .6, 9); g.add_child(body); body.visible = false
	var side_cam := Camera3D.new(); side_cam.fov = 50; g.add_child(side_cam)
	for who: String in t.arg("WHO", "地球,火星").split(","):
		var p := t.planet(who); var spot := Vector3.ZERO
		for i in 4000:
			var d := Vector3(sin(i * 1.3), sin(i * 2.7) * .7, cos(i * 1.9)).normalized(); var h := p.height(d)
			if h > p.sea + 6 and not p.in_city(d, 150) and p.normal_at(d).dot(d) > .97 and (p.rocks == null or not p.rocks.near(d * (p.R + h), 200)) and not p.ruin_near(d * p.R, 200): spot = d; break
		g.star.position = p.position + (spot + spot.cross(Vector3(.3, .8, .5)).normalized() * .9).normalized() * g.star.position.distance_to(p.position)
		await t.land(p, spot); await t.until(func(): return p.pending.is_empty() and p.done.is_empty(), 25)
		var big: Array = p.things_near(t.here(), 220).filter(func(f): return f.kind == Fragile.ROCK and p.stands(f) and f.at.basis.x.length() > 2); var from := int(t.arg("AT", "0"))
		for k in mini(int(t.arg("N", "1")), big.size() - from):
			var f: Fragile = big[from + k]; var c := f.pos(); var up := c.normalized(); var s := f.at.basis.x.length(); var way: Vector3 = (t.here() - c).slide(up).normalized()
			await t.stand(c + way * (s * 3 + 4)); await t.look(c + up * s * .6); await t.secs(1); t.press(KEY_W, true); var held := false
			for i in 3000:
				var me := t.here(); var to := (c - me).slide(me.normalized()); g.walker.facing = to.normalized()
				if to.length() < 1.0: break
				var high := me.length() - p.R - p.height(me.normalized())
				if not held and high > .3: held = true; t.press(KEY_W, false); await t.frames(8); await pics(t, p, side_cam, body, way, s, "%s%d_ぶつかる" % [who, k]); t.press(KEY_W, true)
				await t.frames(1)
			t.press(KEY_W, false); g.walker.pitch = -.35; await t.secs(1); print("  %s%d: 大きさ %.1f 上の高さ %.1f m 秒" % [who, k, s, t.here().length() - p.R - p.height(t.here().normalized())]); await pics(t, p, side_cam, body, way, s, "%s%d_上に立つ" % [who, k])
		await t.boarded()

func pics(t: ShotStage, p: Planet, cam: Camera3D, body: MeshInstance3D, way: Vector3, s: float, n: String) -> void:
	await t.shot(n + "_目"); var me := t.here(); var up := me.normalized(); var side := up.cross(way).normalized(); var at := me + side * (s * 3.2 + 4) + way * s; at = at.normalized() * (maxf(at.length(), p.R + p.height(at.normalized())) + 2.5)
	body.transform = Transform3D(Basis(side, up, side.cross(up)), t.g.walker.pos + up * .875); body.visible = true; cam.look_at_from_position(p.position + at, t.g.walker.pos + up * .5 - way * s * .4, up); cam.current = true; t.g.hud.visible = false
	await t.secs(.5); await t.shot(n + "_横"); t.g.cam.current = true; body.visible = false; t.g.hud.visible = true
