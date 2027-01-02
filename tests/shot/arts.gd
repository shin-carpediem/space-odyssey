extends RefCounted
# 番人の攻撃の、床に出る形 (life/ward_arts.gd の sheet) を、石室の中で一つずつ撮る。前ぶれの半ばと、当たる寸前。 tests/shot/run.sh arts 240
func run(t: ShotStage) -> void:
	await t.boot(false, false); var g := t.g; var p := t.planet("地球"); g.hud.hide(); g.monsters.wait = 1e9; g.fauna.wait = 1e9; Intro.shows = false
	var n: Node3D = p.ruins[0]; await t.stand(n.position + n.basis.z * 24); await t.until(func() -> bool: return p.settled(), 90); g.monsters.set_process(false); g.set_process(false)
	for f in g.monsters.list: f.queue_free()
	g.monsters.list.clear(); var o := Vector3.UP * Crypt.FLOOR; var b := Vector3.BACK; Crypt.tell(n, Vector4(0, 9, 0, .25), Color.ORANGE, .75)
	var eye := Vector3(0, Crypt.FLOOR + 13, 27); g.cam.global_transform = n.global_transform * Transform3D(Basis.looking_at(Vector3(0, 0, 2) - eye), eye); g.cam.fov = 62
	var rain: Array = range(14).map(func(i: int) -> Dictionary: var far := 20.0 - i * 1.4; return WardArts.disc(o + Vector3(sin(i * 2.4), 0, cos(i * 2.4)) * far, 3.0 + i * .12, i * .2, .8))
	var wells: Array[Vector3] = [Vector3(6, 6, 3), Vector3(-9, 2, 3), Vector3(1, -8, 3)]
	for q: Array in [["扇", [WardArts.fan(o, b, 20, .6)]], ["筋", [WardArts.bar(o, b, 24, 2, .5)]], ["輪", [WardArts.ring(o, 14, 8)]], ["落ちる影", rain], ["安全な丸", [WardArts.safe(wells)]]]:
		var s := Fx.part(n, WardArts.sheet(q[1]), "footing", Color(Monsters.KINDS["石番兵"][3]), {"wind": 2.0, "safe": 3 if q[0] == "安全な丸" else 0, "holes": PackedVector3Array(wells)})
		for k: Array in [["半ば", 1.0], ["寸前", 1.9]]: s.material_override.set_shader_parameter("clock", k[1]); await t.shot(q[0] + "_" + k[0])
		s.free()
