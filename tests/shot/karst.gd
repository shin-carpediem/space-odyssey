extends RefCounted
# ハロン湾の奇岩を、浜から、海から、上から、手の届く近さで撮り、技で欠けた姿と、棚に立った所も撮る。 ARGS='ONLY=1,5'
func run(t: ShotStage) -> void:
	await t.start(); var g := t.g; var p: Planet = t.earth; var n: Node3D = p.wonders.filter(func(q): return q.get_meta("name") == "ハロン湾")[0]; var at := n.transform; g.hud.visible = false
	g.star.position = p.position + p.global_basis * (n.position.normalized() * .62 + at.basis * Vector3(-.75, 0, .15)).normalized() * 60000
	await t.stand(at * Vector3(-95, 0, 70)); await t.secs(3); var cam := Camera3D.new(); cam.far = 20000; cam.fov = 72; p.add_child(cam); var tri := (n.mesh as Mesh).generate_triangle_mesh()
	var see := func(name: String, l: Vector3, to: Vector3) -> void:
		if t.arg("ONLY") != "" and not Array(t.arg("ONLY").split(",")).any(func(q): return name.begins_with(q)): return
		cam.look_at_from_position(p.to_global(at * l), p.to_global(at * to), p.global_basis * at.basis.y); await t.secs(.8); cam.make_current(); await t.shot(name)
	await see.call("1浜から", Vector3(-104, 5, 84), Vector3(-14, 21, 12)); await see.call("2根もと", Vector3(-58, 3.2, 62), Vector3(-34, 8, 39)); await see.call("3海から", Vector3(-118, 8, -60), Vector3(0, 26, -10)); await see.call("4上から", Vector3(-90, 130, 60), Vector3(0, 10, -8))
	var hit := tri.intersect_ray(Vector3(-60, 9, 50), Vector3(1, 0, -.72).normalized()); var q: Vector3 = hit.position; await see.call("5手の届く近さ", q + hit.normal * 3.0 + Vector3(0, .4, 1), q + Vector3(0, .6, 0))
	var top := tri.intersect_ray(Vector3(-25, 90, 31), Vector3.DOWN); await see.call("6頂に立つ", top.position + Vector3(0, 1.7, 0), Vector3(-7, 50, 2))
	var way := Wonders.HALONG; var skin: ShaderMaterial = n.mesh.surface_get_material(0)   # 洞窟
	await see.call("8入口", Vector3(-60, 1.9, 66), Vector3(-38, 5, 43)); await see.call("8入口の縁", Vector3(-38, 4, 44), Vector3(-26, 8, 41)); await see.call("8入口の横", Vector3(-46, 3, 36), Vector3(-36, 5, 41)); await see.call("8入口の前", Vector3(-48, 1.9, 54), Vector3(-30, 3, 35))
	for q_ in [["9途中", 2, 3, 0.0], ["9振り返る", 3, 1, 0.0], ["9暗がり", 3, 4, .3], ["9闇の中", 5, 6, .3], ["9行き止まり", 6, 7, .3]]:
		var a := way[q_[1]]; var b := way[q_[2]]; var eye := Vector3(a.x, 2.5, a.z); skin.set_shader_parameter("feet", Vector4(a.x, .8, a.z, 11)); await see.call(q_[0], eye, Vector3(b.x, 2.2, b.z))
	p.grand.strike(at * (q + Vector3(3, 10, -2)), 14); await t.secs(6); await see.call("7技の跡", Vector3(-62, 9, 62), q + Vector3(2, 9, -2)); cam.queue_free()
