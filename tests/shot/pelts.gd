extends RefCounted
# 地球の動物を一種ずつ、顔の近く・全身・10m 離れた所から撮る。 ARGS='KIND=deer,bear' で選ぶ (省くと全種)、VIEW=顔,全身,遠く,横 と、軽い体にかわる直前・直後 (境前,境後。望遠) で場所を、OLD=1 で前の姿 (ほかの星と同じ体と肌)、BACK=1 で日の反対側から
# 顔のカメラは、頭の骨の位置から決めるので、どの体つきでも顔に寄る
func run(t: ShotStage) -> void:
	await t.start(); var g := t.g; var earth := t.earth; g.set_process(false); g.hud.visible = false; g.ship.visible = false
	var up := t.here().normalized(); var sun: Vector3 = (g.star.position - earth.position).slide(up).normalized() * (-1.0 if t.arg("BACK") != "" else 1.0)
	var want := t.arg("KIND", "").split(",", false); var views := t.arg("VIEW", "顔,全身,遠く").split(",")
	for sp: Species in Species.of("earth"):
		if not want.is_empty() and not want.has(sp.model()): continue
		if t.arg("OLD") != "": sp = Species.new("before", Species.TABLE.earth[Species.of("earth").find(sp)])
		var d := (t.here() + sun * (6 + sp.size * 4)).normalized(); var c := Creature.new(sp, d * (earth.R + earth.ground(d) + (1.6 * sp.size if sp.flies() or sp.move == "swim" else 0.0)), sun.rotated(up, 1.0), sp.size); earth.add_child(c)
		c.transform = Transform3D(Basis.looking_at(c.fwd.slide(d).normalized(), d).scaled_local(Vector3.ONE * sp.size), c.pos); c.phase = .6; c.sway(.12)
		var sk: Skeleton3D = c._skel; var i := maxi(sk.find_bone("head"), 0); var head: Vector3 = c.transform * (sk.transform * sk.get_bone_global_pose(i).origin); var f := -c.basis.z.normalized(); var r := c.basis.x.normalized() * (1.0 if c.basis.x.dot(sun) > 0 else -1.0)
		var s := sp.size; var mid := c.pos + d * s * (.75 if not sp.flies() and sp.move != "swim" else 0.0); var n := t.arg("OLD", "").replace("1", "前") + sp.name
		for v in views:
			var big: Vector2 = {"elephant": Vector2(.22, 2.3), "dolphin": Vector2(.62, 1.5), "whale": Vector2(.62, 1.9)}.get(sp.model(), Vector2(.16, 1)); var at := head + f * s * big.x; var eye := at + (r * .72 + f * .62 + d * .10) * s * big.y * float(t.arg("NEAR", "1.0"))
			if v == "全身": at = mid; at = mid.lerp(head, .35) if head.length() > mid.length() else mid; eye = at + (r * .9 + f * .5 + d * .06).normalized() * maxf(s * 3.1, (head - mid).length() * 3.6)
			elif v == "遠く": at = mid; eye = mid + (r * .9 + f * .5).normalized() * 10 + d * .9
			elif v.begins_with("境"): at = mid; eye = mid + (r * .9 + f * .5 + d * .25).normalized() * Pelt.FAR * maxf(s, .7) * (.97 if v == "境前" else 1.03)
			elif v == "横": at = mid; eye = mid + r * s * 3.3
			g.cam.fov = 6 if v.begins_with("境") else 45; g.cam.h_offset = 0; g.cam.v_offset = 0; g.lamp.visible = false; g.cam.global_transform = Transform3D(Basis.looking_at(at - eye, d), earth.position + eye)
			await t.frames(6); await t.shot(n + "_" + v)
		c.free()
