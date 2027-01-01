extends RefCounted
# 入口から部屋まで、歩く向きを見ながら進み、矢印がどこを指すかを続けて撮る。 ARGS='ONLY=壁' (壁、大、石)。&NEAR=1 なら、入口のすぐ外から、くぐるまでだけ
func run(t: ShotStage) -> void:
	await t.start(); var g := t.g; var p: Planet = t.earth; var who: String = t.arg("ONLY", "壁"); g.monsters._back.clear(); g.fauna.clear()
	var way := Curve3D.new(); way.bake_interval = .5; var c: Cave; var n: Node3D; var from := 1.0; var steps := 12
	if who == "石": n = p.ruins[0]; for z in ([64.0, 32.0] if t.arg("NEAR") else [115.0, 16.0]): way.add_point(n.position + n.basis.z * z + n.basis.y * 3)
	else: c = p.caves.filter(func(q): return q.song == ("canyon" if who == "壁" else "crystal_hall"))[0]; n = c.node; if t.arg("NEAR"): way.add_point(c.mouth + c.out * 24)
	if c: for v in c.path: way.add_point(n.transform * Vector3(v.x, v.y, v.z))
	if who == "石": from = 0
	var tri: TriangleMesh = n.mesh.generate_triangle_mesh() if who == "大" else null
	var up := n.position.normalized(); g.star.position = p.position + (up * .75 + up.cross(Vector3.UP).normalized() * .66) * 60000
	var far := way.get_baked_length() - (0.0 if who == "石" else 8.0); if who == "大" and not t.arg("NEAR"): steps = 18
	if t.arg("NEAR") and c: from = 0; far = 32
	var first := way.sample_baked(0); await t.stand(first + (first - way.sample_baked(4)) * 5); await t.secs(4)
	for i in steps:
		var s := lerpf(from, far, i / float(steps - 1)); var at := way.sample_baked(s); var d := at.normalized(); var on := way.sample_baked(minf(s + 5, way.get_baked_length())); var back := way.sample_baked(maxf(s - 2, 0))
		var foot := d * (p.R + (p.wade(d, at.length() + 1) if who != "石" else p.ground(d)))
		if tri: var h := tri.intersect_ray(n.transform.affine_inverse() * at, Vector3.DOWN); foot = n.transform * h.position if not h.is_empty() else foot   # 大空洞は、床の面に立つ
		g.walker.place(p.position + foot, (on - back).slide(d).normalized()); g.walker.pitch = 0; await t.secs(1.2); await t.shot("%s%02d" % [who, i + 1])
