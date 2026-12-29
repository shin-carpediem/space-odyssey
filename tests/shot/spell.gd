extends RefCounted
# 技を一つ、敵に向けて撃ち、進み具合を撮る。CITY=1 で東京のすぐ外。 ARGS='SPELL=蒼穹貫光&STEP=.7&FAR=30' tests/shot/run.sh spell
func run(t: ShotStage) -> void:
	if t.arg("CITY", "") != "": await t.boot(false, false); t.m = t.g.magic; t.earth = t.planet("地球"); t.g.hud.help = false; t.g.monsters.wait = 1e9; await t.secs(2)   # CITY=1 で東京のすぐ外。敵は置かない
	else:
		await t.start()
		var f := await t.foe("石番兵", float(t.arg("FAR", "30"))); f.held = 1e9
	if t.arg("PRE", "") != "": await t.cast(t.arg("PRE", "")); await t.secs(7)   # 先に壊しておく。再生の技を撮るとき
	var t0 := Time.get_ticks_msec(); Engine.time_scale = float(t.arg("SLOW", "1")); await t.cast(t.arg("SPELL", "蒼穹貫光"))   # 短い技は SLOW=.2 でゆっくり進めて撮る
	if t.arg("SIDE", "") != "":   # SIDE=40 : 撃ったあと横へ 40m 離れて、技を真横から撮る
		var me := t.here(); var aim: Vector3 = me + t.g.walker.facing * float(t.arg("FAR", "30")) * .6; await t.stand(me + t.g.walker.facing.cross(me.normalized()) * float(t.arg("SIDE"))); await t.look(aim)
	for i in int(t.arg("N", "5")): await t.secs(float(t.arg("STEP", ".7"))); await t.shot("%d" % i)
	if t.arg("HIGH", "") != "":   # 上から見下ろして撮る。HIGH=高さ(m)
		var st: Array = t.earth.get_children().filter(func(c): return c is MeshInstance3D and c.material_override is ShaderMaterial and c.material_override.shader.resource_path.contains("halo"))
		var up := (t.g.walker.pos - t.earth.position).normalized(); t.g.walker.pos += up * float(t.arg("HIGH")); t.g.walker.vel = Vector3.ZERO
		if not st.is_empty(): await t.look(st[0].position)
		await t.shot("上")
	Engine.time_scale = 1
	var ws: Array = t.earth.scars.wrecks.get(t.earth._crater_key(), [])
	if t.arg("CITY", "") != "" and not ws.is_empty():   # 壊した跡の道を、そばまで行って撮る
		var d := Vector3(ws[-1][0], ws[-1][1], ws[-1][2]); var c := d * (t.earth.R + t.earth.ground(d)); var side := d.cross(Vector3(.3, .8, .5)).normalized()
		await t.secs(6); await t.stand(c + side * 30); await t.look(c); await t.secs(1.5); await t.shot("跡")
		await t.stand(c + side * 75); await t.look(c); await t.secs(1.5); await t.shot("跡_縁")
	await t.until(func(): return t.earth.get_children().filter(func(c): return c is Arcana.Stage).is_empty(), 20)
	print("技が終わるまで %.1f 秒" % ((Time.get_ticks_msec() - t0) / 1000.0))
