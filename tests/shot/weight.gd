extends RefCounted
# 傷ついた巨体が画面をふさぐ近さでの、一コマの重さ。同じ場面のまま、一秒ごとに肌だけを取りかえて比べるので、ほかの仕事の波に惑わされない。
# UNCAP=1 PHONE=1 ARGS='TOUCH=1&KIND=懸層岩' tests/shot/run.sh weight   比べたい前の肌を tests/shot/fur_old.gdshader に置くと、それも測る
func run(t: ShotStage) -> void:
	await t.start(); var g := t.g
	if t.arg("TOUCH") != "":
		Controls.touch = true
		for n in g.hud.get_children(): if n is Touch: n.visible = true
		g._fit_scale()
	var f: Monsters.Foe = await t.pose(t.arg("KIND", "懸層岩"), float(t.arg("FAR", "24")))
	var mi: MeshInstance3D = f.find_children("*", "MeshInstance3D", true, false)[0]; var skins := {"無傷": mi.get_surface_override_material(0)}
	f.hp = f.row[5] * .3 + 1; f.poise = -1e9; g.monsters._hit(f, 1); skins["傷"] = f.skin
	if ResourceLoader.exists("res://tests/shot/fur_old.gdshader"):
		for v in [["前の無傷", .5], ["前の傷", 2.6]]: var m: ShaderMaterial = f.skin.duplicate(); m.shader = load("res://tests/shot/fur_old.gdshader"); m.set_shader_parameter("veins", v[1]); skins[v[0]] = m
	await t.secs(3); g.fauna.clear(); await t.look(f.pos + f.pos.normalized() * f.big() * f.tall * .45)
	var ms := {}
	for r in 8: for k in skins:
		mi.set_surface_override_material(0, skins[k]); f.phase = 1.0; await t.frames(12)
		if r == 0: await t.secs(.5); await t.shot(k)
		var last := Time.get_ticks_usec(); var end := last + 900000
		while last < end:
			await t.process_frame
			var now := Time.get_ticks_usec(); ms.get_or_add(k, []).append((now - last) / 1000.0); last = now
	for k in skins:
		var a: Array = ms[k]; a.sort(); print("WEIGHT %s: 平均 %.2f ms 中央 %.2f ms 速い側4分の1 %.2f ms / %d コマ / 計 7 秒" % [k, a.reduce(func(x, y): return x + y, 0.0) / a.size(), a[a.size() / 2], a[a.size() / 4], a.size()])
