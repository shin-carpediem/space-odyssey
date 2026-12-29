extends RefCounted
# 自然遺産の種類ごとに、目の前へ形を置き、無傷・一度当てたあと・何度も当てたあと、を撮る。  ARGS='SHOW=火山,一枚岩' tests/shot/run.sh breaks 400
# SHOW=木 で、切り株と割れ岩。N は続けて当てる回数、R は当たりの半径
func run(t: ShotStage) -> void:
	if t.arg("SHOW", "") == "柱": await pillar(t); return
	await t.start(); t.g.hud.visible = false; var p: Planet = t.earth; var b := Breakage.new(); p.add_child(b); var st := Stumps.new(); p.add_child(st); var ground := func(d: Vector3) -> float: return p.R + p.height(d)
	b.ground = ground; b.broke = func(at, out, r, ma): Debris.burst(p, at, out, r, ma, ground)
	for kind in t.arg("SHOW", "火山,一枚岩,卓状台地,石柱林,滝,巨木の森,柱状節理,氷河").split(","):
		if kind == "木": await wood(t, p, st); continue
		var far: float = Wonders.KINDS[kind][1] * float(t.arg("FAR", "1.5")) + 30; var d := (t.here() + t.g.walker.facing * far).normalized(); var n := MeshInstance3D.new(); n.mesh = Wonders.mesh(kind, t.arg("WHO", "エンジェルフォール" if kind == "滝" else ""))
		var x := d.cross(t.g.walker.facing).normalized(); n.transform = Transform3D(Basis(x, d, x.cross(d)).rotated(d, float(t.arg("TURN", "0"))), ground.call(d) * d); p.add_child(n); var whole := n.mesh
		var h := b.add(kind, whole, n.transform, func(m): n.mesh = m if m else whole, Wonders.KINDS[kind][1] * .16)
		var hi: float = Wonders.KINDS[kind][3]; var r := float(t.arg("R", "60")); var me := t.here().normalized(); var side := me.cross(t.g.walker.facing).normalized(); var home: Vector3 = t.g.walker.pos; var stand := t.here()
		var see := func() -> void:
			for i in 20: t.g.walker.pos = home + me * hi * .3; t.g.walker.rise = 0.0; t.g.walker.grounded = false; await t.look(n.position + d * hi * .35)
		b._start(h)
		while not b._busy.is_empty(): await t.process_frame
		var blow := func(i: int) -> void:   # 手前から狙って、線が最初に触れた所へ。遊ぶときの当たり方と同じ
			var eye: Vector3 = stand + me * hi * .3; var to: Vector3 = n.position + d * hi * [.25, .6, .1, .45][i % 4] + side * sin(i * 2.4) * Wonders.KINDS[kind][1] * .6; var at := b.ray(eye, (to - eye).normalized(), 900)
			if at == Vector3.INF: return   # 狙いが外れた
			b.hit(at, r)
			while not b._busy.is_empty(): await t.process_frame
		await see.call(); await t.shot(kind + "_0無傷"); blow.call(0); await t.secs(.5); await see.call(); await t.shot(kind + "_1その時"); await t.secs(2.5); await see.call(); await t.shot(kind + "_2一度")
		for i in int(t.arg("N", "16")): await blow.call(i + 1)
		await t.secs(4); await see.call(); await t.shot(kind + "_3何度も"); print("%s: 欠け %d" % [kind, h.bites.size()]); b.drop(kind); n.queue_free(); t.g.walker.pos = home

func wood(t: ShotStage, p: Planet, st: Stumps) -> void:
	for list in p.tree_forms.slice(0, 1): for m in list: st.prepare(m, false)
	st.prepare(p.rock_mesh, true); await t.secs(3); var me := t.here(); var up := me.normalized(); var side := up.cross(t.g.walker.facing).normalized(); var all := []
	for i in 6:
		var m: Mesh = p.rock_mesh if i == 5 else p.tree_forms[0][i]; var d := (me + t.g.walker.facing * 7 + side * (i - 2.5) * 2.4).normalized(); var x := d.cross(side).normalized()
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = m; mm.instance_count = 1; var f := Fragile.new(Fragile.ROCK if i == 5 else Fragile.TREE, "x", Transform3D(Basis(x, d, x.cross(d)), d * (p.R + p.height(d))), [mm], 0); f.draw(true); mm.set_instance_transform(0, f.at)
		var n := MultiMeshInstance3D.new(); n.multimesh = mm; p.add_child(n); all.append(f)
	await t.look(me + t.g.walker.facing * 7 + up * 1.5); await t.secs(.5); await t.shot("木_0")
	for f in all: f.draw(false); st.show_at(f, true); if f.kind == Fragile.TREE: st.fell(f, f.pos() - me, randf() * .3)
	await t.secs(.7); await t.shot("木_1"); await t.secs(3); await t.shot("木_2")

# SHOW=柱&NAME=星の名の一部: 水晶の星の大きな柱。一度当てたあとと、何度も当てたあと
func pillar(t: ShotStage) -> void:
	await t.boot(false, true); var g := t.g; g.hud.help = false; g.monsters.wait = 1e9; g.fauna.wait = 1e9
	var p: Planet = g.planets.filter(func(q): return q.landable and q.body.gem and q.body.name.contains(t.arg("NAME", "エウロパ")))[0]; var sun: Vector3 = (g.star.global_position - p.global_position).normalized(); var best: Gem.Pillar = null
	for q in p.gem.pillars: if q.foot.normalized().dot(sun) > .5 and (best == null or q.h > best.h): best = q
	var f := best.foot.normalized(); var s := f.cross(Vector3.UP).normalized(); var ground := func(d: Vector3) -> float: return p.R + p.height(d)
	var b := Breakage.new(); p.add_child(b); b.ground = ground; b.broke = func(at, out, r, ma): Debris.burst(p, at, out, r, ma, ground)
	for n in p.get_children(): if n is MultiMeshInstance3D and str(n.name).begins_with("柱"): for i in n.multimesh.instance_count: b.add_one("%s:%d" % [n.name, i], n.multimesh, i, n.multimesh.get_instance_transform(i), INF, 10, [[Vector3.ZERO, Vector3.UP, .24]] if n.multimesh.mesh.get_aabb().size.y > 1 else [], 1)
	await t.land(p, (f + s * best.h * float(t.arg("FAR", ".55")) / p.R).normalized()); await t.stand(t.here() + s * 30); g.hud.visible = false
	var see := func(name: String) -> void: await t.look(best.foot + f * best.h * .45); await t.shot("柱_" + name)
	await t.secs(3); await see.call("0無傷"); var side := (t.here() - best.foot).slide(best.up).normalized()
	for i in 1 + int(t.arg("N", "10")):
		b.hit(best.foot + best.up * best.h * [.4, .6, .2, .5, .3][i % 5] + side.rotated(best.up, sin(i * 2.4) * 1.2) * best.w, float(t.arg("R", "60"))); var t0 := Time.get_ticks_msec()
		while not b._busy.is_empty(): await t.process_frame
		if i == 0: print("最初の一度 %d ms、物 %d" % [Time.get_ticks_msec() - t0, b.hosts.size()]); await t.secs(.5); await see.call("1その時"); await t.secs(3); await see.call("2一度")
	await t.secs(4); await see.call("3何度も")
