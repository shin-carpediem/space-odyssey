extends RefCounted
# 敵のそばに 20 秒立っている人から見た様子を、昼と夜で。 ARGS='KINDS=懸層岩,氷星嵐,巨神,石番兵&SUN=昼,夜' tests/shot/run.sh beside 300   番兵の名を渡すと、遺構の番人として石室で撮る
# GAUGE=1 なら、撮らずに一コマの重さを測る (前の版とも比べられるよう、敵の中身には触らない。UNCAP=1 で画面の更新に合わせずに)
const FAR := {"懸層岩": 105.0, "巨神": 130.0, "山嶽": 870.0}
var t: ShotStage; var g: Game; var p: Planet

func run(stage: ShotStage) -> void:
	t = stage; await t.start(); g = t.g; p = t.earth; Controls.touch = t.arg("TOUCH") == "1"; if Controls.touch: g._fit_scale()
	var base := t.here(); var face: Vector3 = g.walker.facing
	await t.secs(3); g.magic._break(p, p.things_near(base, 260).filter(func(q): return q.kind != Fragile.BUILDING), false); await t.secs(3)   # 木で隠れないように
	for day in t.arg("SUN", "昼,夜").split(","):
		for k in t.arg("KINDS", "懸層岩,氷星嵐,巨神,石番兵").split(","):
			g.monsters.clear(); var f: Monsters.Foe
			if k in Monsters.WARDS:
				var n := p.ruins[0]; p.scars.wards.clear(); await t.stand(n.position + n.basis.z * 21); sun(day == "夜"); await t.look(n.position + n.basis.y * 7); await t.secs(1)
				for q in g.monsters.list: q.free()
				g.monsters.list.clear(); f = Ward.new(g, p, n, k, "%d:%d:0" % [p.sys_id, p.body.index]); p.add_child(f); g.monsters.list.append(f)
			else:
				await t.stand(base); g.walker.facing = face; sun(day == "夜"); await t.frames(2)
				var d: Vector3 = (base + face * FAR.get(k, 75.0)).normalized(); f = g.monsters.spawn(p, k, d * (p.R + p.ground(d)), -face); await t.secs(1.5)
			if t.arg("GAUGE") == "1": await gauge("%s %s" % [day, k], f); continue
			var from := g.clock
			for i in 6:
				while g.clock - from < i * 4: await aim(f, .1)
				await t.frames(2); await aim(f, 1); await t.shot("%s_%s_%02d" % [k, day, i * 4])

func aim(f: Monsters.Foe, k: float) -> void:   # 目は、ゆっくり追う
	var was: Vector3 = g.walker.facing; var pit: float = g.walker.pitch; await t.look(f.position + f.position.normalized() * f.big() * f.tall * .5)
	g.walker.facing = was.slerp(g.walker.facing, k).normalized(); g.walker.pitch = lerpf(pit, g.walker.pitch, k)

func sun(night: bool) -> void:
	var up := t.here().normalized(); var a := deg_to_rad(-40.0 if night else 42.0); var side: Vector3 = (-g.walker.facing + g.walker.facing.cross(up) * .7).slide(up).normalized()
	g.star.position = p.position + (side * cos(a) + up * sin(a)) * g.star.position.distance_to(p.position); var s := (g.star.position - p.position).normalized()
	for q in p.find_children("*", "MeshInstance3D", false, false): if q.material_override is ShaderMaterial: q.material_override.set_shader_parameter("sun", s)
	p.mat.set_shader_parameter("sun_l", s)

func gauge(name: String, f: Monsters.Foe) -> void:
	await t.secs(1); var ms := []; var last := Time.get_ticks_usec(); var end := last + 6000000
	while last < end: await aim(f, 1); var now := Time.get_ticks_usec(); ms.append((now - last) / 1000.0); last = now
	ms.sort(); print("WEIGHT %s: 平均 %.2f 中央 %.2f p95 %.2f ms 描画 %d 回 / %d コマ / 計 6 秒" % [name, 6000.0 / ms.size(), ms[ms.size() / 2], ms[int(ms.size() * .95)], RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), ms.size()])
