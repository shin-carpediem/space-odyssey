extends RefCounted
# 壊れた街が戻る流れを、同じ場所から時を止めながら撮る。 ARGS の AT で星、NIGHT=1 で夜、HIGH=1 で上空から、X・Z で立つ所 (街の平面座標)
func run(t: ShotStage) -> void:
	await t.start(); var g := t.g; var p := t.planet(t.arg("AT", "地球")); var c := p.cities[0]; var x := float(t.arg("X", "0")); var z := float(t.arg("Z", "60"))
	if p != t.earth: await t.boarded(); await t.land(p, c.at(x + 30, z + 90).origin.normalized())   # 船が画面をふさがないよう、後ろへ降りる
	if t.arg("HIGH") != "": g.walker.soft = true
	await t.stand(c.at(x, z).origin); await t.secs(5)
	var up := t.here().normalized(); var far: float = g.star.position.distance_to(p.position)
	if t.arg("NIGHT") != "": g.star.position = p.position - up * far
	else: g.star.position = p.position + (up + c.east * .9 + c.south * .5).normalized() * far
	await t.look(c.at(0, 0, 14).origin); await t.secs(1); await t.shot("a元の街")
	for f in c.things: if f.pos().distance_to(c.origin()) < 300: p.set_broken(f, true)
	if t.arg("PIT", "1") != "": p.dig(c.at(30, 20).origin, 45, 14); p.wreck(c.at(0, 0).origin, 200)
	await t.secs(4); var cam := Camera3D.new()
	if t.arg("HIGH") != "": cam.fov = 60; cam.far = 600000; p.add_child(cam); var from := c.at(x, z + 150, 170).origin; cam.look_at_from_position(p.position + from, p.position + c.at(0, 0, 0).origin, from.normalized()); cam.make_current()
	await t.shot("b壊れた街"); await t.cast("万象再生"); var born := p.reborn; if born == null: print("SHOT:NG"); return
	for at in [1.2, 2.6, 4.0, 5.2, 6.4, 7.6, 8.8, 10.2, 11.6, 13.2, 14.6]:
		while is_instance_valid(born) and born.now < at: await t.process_frame
		Engine.time_scale = 0; await t.shot("c%04.1f" % at); await t.frames(6); Engine.time_scale = 1
	await t.secs(3); await t.shot("d戻った街")
