extends RefCounted
# 動物の群れのそばでの、一コマの重さ。昼と夜。動物は決まった所に置き、足だけ動かす。隠したときとの差も測るので、ほかの仕事の波に惑わされにくい
# UNCAP=1 PHONE=1 ARGS='TOUCH=1' tests/shot/run.sh herd 200   main と比べるときは、main の作業場所にこの一枚を写して動かす
func run(t: ShotStage) -> void:
	await t.start(); var g := t.g; var earth := t.earth
	if t.arg("TOUCH") != "":
		Controls.touch = true
		for n in g.hud.get_children(): if n is Touch: n.visible = true
		g._fit_scale()
	var me := t.here(); var up := me.normalized(); var f: Vector3 = g.walker.facing.slide(up).normalized(); var side := f.cross(up); var herd: Array[Creature] = []
	var kinds := Species.of("earth").filter(func(s): return s.move in ["walk", "hop"])
	for i in 24:   # 3m から 60m まで、扇に広がる
		var sp: Species = kinds[i % kinds.size()]; var far := 3.0 + sp.size * 1.5 + pow(i / 23.0, 1.6) * 55; var d := (me + (f * cos((i * .618 - floorf(i * .618) - .5) * 1.1) + side * sin((i * .618 - floorf(i * .618) - .5) * 1.1)) * far).normalized()
		var c := Creature.new(sp, d * (earth.R + earth.ground(d)), side, sp.size); earth.add_child(c); c.transform = Transform3D(Basis.looking_at(side.slide(d).normalized(), d).scaled_local(Vector3.ONE * sp.size), c.pos); herd.append(c)
	await t.look(me + f * 12 + up * 1.2); var home := g.star.position
	for when in ["昼", "夜"]:
		if when == "夜": g.star.position = earth.position - (home - earth.position)
		await t.secs(1.5); var ms := {"群れ": [], "なし": []}
		for r in 6: for k in ms:
			for c in herd: c.visible = k == "群れ"
			await t.frames(12); var last := Time.get_ticks_usec(); var end := last + 1200000
			while last < end:
				for c in herd: c.phase += .1; c.sway(.6)
				await t.process_frame; var now := Time.get_ticks_usec(); ms[k].append((now - last) / 1000.0); last = now
		for k in ms: var a: Array = ms[k]; a.sort(); print("HERD %s %s: 中央 %.2f ms 速い4分の1 %.2f ms / %d コマ / 計 7 秒" % [when, k, a[a.size() / 2], a[a.size() / 4], a.size()])
		for c in herd: c.visible = true
		await t.shot(when)
