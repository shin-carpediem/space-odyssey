extends "res://tests/shot/polish.gd"
# 自然遺産を歩いて登り、ふもと、中腹、頂で、歩く人の目から、昼と夜に撮る。ふもとと全景は、形が変わっても同じ場所から。 ARGS='QUICK=1&ONLY=ウルル' tests/shot/run.sh climb 900
func run(stage: ShotStage) -> void:
	t = stage; await t.boot(false, false); g = t.g; g.hud.visible = false; g.monsters.wait = 1e9; g.fauna.wait = 1e9
	only = t.arg("ONLY", "").split(",", false); g.set_process(false); g.ship.visible = false; g.ship.pit.visible = false
	var p := t.planet("地球"); var kinds := {}
	for n: MeshInstance3D in p.wonders:
		var who: String = n.get_meta("name"); var kind := Wonders.kind_of(n); if kind == "滝" or kinds.has(kind) or not only.is_empty() and not who in only: continue
		kinds[kind] = true; var up := n.position.normalized(); var box: AABB = n.mesh.get_aabb(); var r: float = n.get_meta("r")
		for q in [["_全景", r * 2.1, 34.0], ["_ふもと", r + 14, 1.75]]:   # 目の高さは地面から
			var d: Vector3 = (n.position + n.basis.x * q[1]).normalized(); var at: Vector3 = d * (p.R + p.wade(d) + q[2]); var to: Vector3 = n.position + up * float(n.get_meta("top")) * .42 - at; await both(who + q[0], p, up, at, to.normalized(), q[2])
		var top := Vector3.ZERO; var high := -1e9   # いちばん高い所
		for x in range(-120, 121, 4): for z in range(-120, 121, 4): var d := (n.transform * Vector3(x, 0, z)).normalized(); var h := p.rocks.under(d); if h > high: high = h; top = d
		var near: Vector3 = n.transform.affine_inverse() * (top * high)
		for x in range(-16, 17): for z in range(-16, 17): var d := (n.transform * Vector3(near.x + x * .25, 0, near.z + z * .25)).normalized(); var h := p.rocks.under(d); if h > high: high = h; top = d   # 細い頂を細かく探す
		var out := (top * n.position.length() - n.position).slide(up); out = out.normalized() if out.length() > 5 else n.basis.x; var far := maxf(box.size.x, box.size.z) / 2 + 12
		var w := Walker.new(); var from := (n.position + out * far).normalized(); w.place(p.position + from * (p.R + p.wade(from)), -out); var base := p.R + p.wade(from); var mid := false
		for f in 60 * 120:
			var lp := w.pos - p.position; if lp.normalized().angle_to(top) * p.R < .12: break
			w.facing = (top * lp.length() - lp).slide(lp.normalized()).normalized(); w.step(p, Vector2.ZERO, Vector2(0, 1), false, false, 1 / 60.0)
			if not mid and w.pos.distance_to(p.position) > lerpf(base, high, .5): mid = true; await see(who + "_中腹", p, w, 12); await see(who + "_中腹から外", p, w, -10, PI)
		await see(who + "_頂", p, w, -14)

func see(n: String, p: Planet, w: Walker, tilt: float, turn := 0.0) -> void:   # frame は原点をずらすので、歩く人の位置も星から測り直す
	var at := w.pos - p.position; var up := at.normalized(); var eye := w.eye(p).origin - p.position; var fwd := w.facing.rotated(up, turn); fwd = fwd.rotated(fwd.cross(up).normalized(), deg_to_rad(tilt))
	await both(n, p, up, eye, fwd, 1.75); w.pos = p.position + at

func both(n: String, p: Planet, up: Vector3, eye: Vector3, fwd: Vector3, up_m: float) -> void:
	for h in [["昼", 34, 62], ["夜", -45, 0]]: hour(p, up, 130, h[1], h[2]); await frame(n + h[0], p, eye, fwd, eye.normalized(), up_m)
