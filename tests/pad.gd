extends "res://tests/play.gd"
# ゲームパッドだけで遊べるか。一時停止と設定、機器ごとの案内

func run() -> void:
	await boot()
	bindings()
	await flying()
	await walking()
	await spells()
	await boarded()
	await pausing()
	await settings()
	await touching()

func button(b: JoyButton, down: bool) -> void:
	var e := InputEventJoypadButton.new(); e.button_index = b; e.pressed = down
	Input.parse_input_event(e); Input.flush_buffered_events()

func push(b: JoyButton) -> void:
	button(b, true); await frames(1)
	button(b, false); await frames(1)

func tilt(a: JoyAxis, v: float) -> void:
	var e := InputEventJoypadMotion.new(); e.axis = a; e.axis_value = v
	Input.parse_input_event(e); Input.flush_buffered_events()

func lean(a: JoyAxis, v: float, sec: float) -> void:
	tilt(a, v); await secs(sec); tilt(a, 0); await frames(1)

func bindings() -> void:
	title = "割り当て"
	var seen := {}
	for a in Controls.MAP:
		for e in InputMap.action_get_events(a):
			var k: String = e.as_text()
			check(not seen.has(k), "%s と %s が同じ %s" % [a, seen.get(k), k]); seen[k] = a
		if not a.begins_with("school_"):
			check(InputMap.action_get_events(a).any(func(e): return e is InputEventJoypadButton or e is InputEventJoypadMotion), a + " をパッドで操作できる")

func flying() -> void:
	title = "パッドで飛ぶ"
	var earth := planet("地球")
	await fly_at(earth, Vector3(-1, .2, .3), 400)
	await lean(JOY_AXIS_LEFT_Y, -1, 3); var full: float = g.bird.speed
	check(full > 60, "左スティックの上で前進"); check(Controls.pad, "パッドを使っていると分かる")
	g.bird.stop(); await lean(JOY_AXIS_LEFT_Y, -.5, 3)
	check(g.bird.speed > 30 and g.bird.speed < full * .7, "半分倒すと遅く進む")
	await lean(JOY_AXIS_TRIGGER_LEFT, 1, 2); check(g.bird.speed > full, "LTで力いっぱい羽ばたく")
	await fly_at(earth, Vector3(-1, .2, .3), 400); var q: Quaternion = g.bird.quaternion
	await lean(JOY_AXIS_RIGHT_X, .1, .5); check(g.bird.quaternion.angle_to(q) < .03, "微かな傾きでは曲がらない")
	await lean(JOY_AXIS_RIGHT_X, 1, .5); check(g.bird.quaternion.angle_to(q) > .3, "右スティックで旋回")
	await push(JOY_BUTTON_Y); check(g.mode == g.Mode.FLY, "飛んでいる間は、Yで何も起きない")

func walking() -> void:
	title = "パッドで歩く"
	var earth := planet("地球")
	await fly_at(earth, meadow(earth, Planet.latlon(50, 60)), 30)
	eq(Controls.glyphs(g.prompt()), "[X] 降りる", "案内がボタン名になる")
	await push(JOY_BUTTON_X)
	check(await until(func(): return g.mode == g.Mode.WALK, 5), "Xで降りる")
	await secs(.5)
	tilt(JOY_AXIS_LEFT_Y, -1); await secs(1); near_eq(g.walker.vel.length(), 7, .8, "歩く速さはキーボードと同じ"); tilt(JOY_AXIS_LEFT_Y, 0)
	var p: float = g.walker.pitch
	await lean(JOY_AXIS_RIGHT_Y, -1, .3); check(g.walker.pitch > p + .1, "右スティックの上で見上げる")
	Settings.invert = true; p = g.walker.pitch
	await lean(JOY_AXIS_RIGHT_Y, -1, .2); check(g.walker.pitch < p - .1, "上下反転"); Settings.invert = false
	g.walker.pitch = 0.0; await until(func(): return g.walker.grounded, 5)
	for b: JoyButton in [JOY_BUTTON_A, JOY_BUTTON_B]: p = g.walker.pos.distance_to(earth.position); button(b, true); await frames(10); check(g.walker.grounded and g.walker.vel.length() < .5 and absf(g.walker.pos.distance_to(earth.position) - p) < .1, "A と B では、何も起きない"); button(b, false)
	await push(JOY_BUTTON_Y); eq(g.mode, g.Mode.FLY, "Yを押せば、もう鳥の背で飛んでいる")
	await land(earth, meadow(earth, Planet.latlon(50, 60)))
	await tap(KEY_H); check(not Controls.pad and Controls.glyphs("[F]") == "[F]", "キーを押すとキーの案内に戻る"); await tap(KEY_H)

func spells() -> void:
	title = "パッドで魔法"
	var m: Magic = g.magic
	m.current = m.spells[0]
	await push(JOY_BUTTON_DPAD_DOWN); eq(m.current.name, "暗黒太陽崩壊", "十字キー下で次の呪文")
	await push(JOY_BUTTON_DPAD_UP); await push(JOY_BUTTON_DPAD_UP); eq(m.current.name, "岩塊崩落", "上で前の呪文(端からは反対の端へ)")
	await push(JOY_BUTTON_DPAD_LEFT); eq(m.current.name, "天断大刃", "左で前の系統(端からは反対の端へ)"); await push(JOY_BUTTON_DPAD_RIGHT); eq(m.current.name, "巨星隕墜", "右で次の系統")
	m.current = m.spells.filter(func(s): return s.name == "天断大刃")[0]; var n0 := m.casts
	await push(JOY_BUTTON_RIGHT_SHOULDER); eq(m.casts, n0 + 1, "RBで唱える")

func pausing() -> void:
	title = "一時停止"
	for way in ["ESC", "MENU"]:
		if way == "ESC": await tap(KEY_ESCAPE)
		else: await push(JOY_BUTTON_START)
		check(g.hud.menu.visible, way + "で開く")
		check(root.gui_get_focus_owner() != null, "最初の項目が選ばれている")
		var t := g.clock; var at: Vector3 = g.bird.position
		await secs(1); eq([g.clock, g.bird.position], [t, at], "世界が止まる")
		if way == "ESC": await tap(KEY_ESCAPE)
		else: await push(JOY_BUTTON_B)
		check(not g.hud.menu.visible, "閉じる"); await secs(.2); check(g.clock > t, "動き出す")
	await push(JOY_BUTTON_START); g.held = true; await push(JOY_BUTTON_A); check(not g.hud.menu.visible and not g.held, "Aで「ゲームに戻る」")
	g.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT); check(g.hud.menu.visible, "他の窓に移ると止まる"); g.hud.menu.close()

func settings() -> void:
	title = "設定"
	await push(JOY_BUTTON_START); await push(JOY_BUTTON_DPAD_DOWN)
	check(root.gui_get_focus_owner() is HSlider, "十字キーでつまみへ")
	for i in 5: await push(JOY_BUTTON_DPAD_LEFT)
	check(Settings.look < 1, "左で下げる"); Settings.look = 1.0
	g.hud.menu.close()
	Settings.shake = 0.0; g.shake = 2.0; await frames(3); eq([g.cam.h_offset, g.cam.v_offset], [0.0, 0.0], "揺れを消せる")
	Settings.text = 1.25; Settings.save(); Settings.text = 1.0; Settings.shake = 1.0; Settings.restore()
	eq([Settings.text, Settings.shake], [1.25, 0.0], "設定が残る")
	near_eq(root.content_scale_factor, 1.25, .001, "文字が大きくなる")
	for w in [800.0, 1600.0]:   # 伸縮の倍率が変わっても、同じ手の動きなら同じだけ動く
		var e := InputEventMouseMotion.new(); e.relative = Vector2(w, 0); e.screen_relative = Vector2(100, 0)
		near_eq(Controls.turn(e).x, 60, .01, "窓の大きさで感度が変わらない")

func finger(i: int, at: Vector2, down: bool) -> void:
	var e := InputEventScreenTouch.new(); e.index = i; e.position = root.get_final_transform() * at; e.pressed = down   # 窓の画素で送る
	Input.parse_input_event(e); Input.flush_buffered_events(); await frames(2)

# スマホ: いまできることを、1文字のボタンで出す。できることがなければ出さず、ほかのボタンは動かさない
func words(earth: Planet, pads: Touch) -> void:
	title = "1文字のボタン"; g.fauna.clear(); var own := func() -> Array: return pads._buttons().filter(func(b): return b[0] == "interact")
	var word := func() -> String: return own.call()[0][1] if own.call() else ""
	var rest := func() -> Array: return pads._buttons().filter(func(b): return b[0] != "interact")
	await secs(.5); eq(word.call(), "", "野では出さない"); var still: Array = rest.call()
	var c := earth.cities[0]; await stand(c.at(17, 60).origin); await until(func(): return not c.people.is_empty(), 3); await frames(3); var who = c.people[0]
	var near := func(sec: float) -> void: for i in int(sec * 60): await stand(who.node.position)
	g.hud.msgs.clear(); await near.call(.1); eq(word.call(), "話", "住人のそば"); check(g.prompt().begins_with("[話]"), "案内も同じ文字 " + g.prompt()); eq(rest.call(), still, "ほかのボタンは動かない")
	var at: Vector2 = own.call()[0][2]; await finger(2, at, true); check(g.hud.msgs.is_empty() and pads._roles[2] != "interact", "出た瞬間の指では、話さない"); await finger(2, at, false)
	await near.call(.5); await finger(2, at, true); await finger(2, at, false); check(g.hud.msgs.size() == 1, "「話」で話す")
	await boarded(); await fly_at(earth, ocean(earth), 30); eq(word.call(), "", "海の上では出さない"); await fly_at(earth, ocean(earth), 500); eq(word.call(), "", "海の上の高い所でも出さない")
	var spot := meadow(earth, Planet.latlon(50, 60)); await fly_at(earth, spot, 500); eq(word.call(), "降", "高い所"); await fly_at(earth, spot, 70); eq(word.call(), "降", "低い所"); still = rest.call()
	await secs(.5); at = own.call()[0][2]; await finger(2, at, true); await finger(2, at, false); eq(g.bird.way, Bird.Way.SINK, "「降」で降りはじめる"); eq(word.call(), "飛", "降りる途中"); eq(rest.call(), still, "ほかのボタンは動かない")
	await finger(2, at, true); await finger(2, at, false); eq(g.bird.way, Bird.Way.SINK, "文字が変わった瞬間の、二度目の指では、飛び上がらない")
	await secs(.5); await finger(2, at, true); await finger(2, at, false); eq(g.bird.way, Bird.Way.RIDE, "「飛」で、また飛ぶ"); await land(earth, spot)
	check(not Controls.guide(true).any(func(l): return l.contains("F")) and not Controls.guide(false).any(func(l): return l.contains("F")), "説明にも F は出ない")

# スマホ: 画面に触れるだけで遊べるか
func touching() -> void:
	title = "触る操作"
	await boot(); root.content_scale_factor = 1.0; await frames(2)
	var earth := planet("地球"); await land(earth, meadow(earth, Planet.latlon(50, 60))); g.monsters.clear()
	var sz := root.get_visible_rect().size; var pads: Touch = g.hud.get_children().filter(func(n): return n is Touch)[0]
	check(not Controls.touch and not pads.visible, "触れるまでは出ない")
	var sun := g.heavens.sun; check(sun.directional_shadow_mode == DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS and sun.directional_shadow_max_distance == 350, "触れるまでは、PC の影")
	var from := g.walker.pos
	await finger(0, Vector2(200, sz.y - 200), true)
	check(Controls.touch and pads.visible, "触れるとボタンが現れる")
	near_eq(root.content_scale_factor, 1.5 * Settings.text, .01, "小さな画面では文字とボタンが大きくなる"); await frames(2); sz = root.get_visible_rect().size
	var d := InputEventScreenDrag.new(); d.index = 0; d.position = root.get_final_transform() * Vector2(200, sz.y - 320); d.relative = Vector2(0, -120); Input.parse_input_event(d); Input.flush_buffered_events()
	await secs(1); check(g.walker.pos.distance_to(from) > 3, "左側をなぞると歩く")
	await finger(0, Vector2(200, sz.y - 320), false); await secs(.5); from = g.walker.pos; await secs(.5)
	check(g.walker.pos.distance_to(from) < .5, "指を離すと止まる")
	var face := g.walker.facing; await finger(1, Vector2(sz.x * .6, 400), true)
	d = InputEventScreenDrag.new(); d.index = 1; d.position = root.get_final_transform() * Vector2(sz.x * .6 + 200, 400); d.relative = root.get_final_transform().basis_xform(Vector2(200, 0)); Input.parse_input_event(d); Input.flush_buffered_events(); await frames(3)
	check(g.walker.facing.angle_to(face) > .2, "右側をなぞると向きが変わる"); await finger(1, Vector2(sz.x * .6 + 200, 400), false)
	var at := func(a: String) -> Vector2: return pads._buttons().filter(func(b): return b[0] == a)[0][2]
	var land_ := planet("地球"); var me_ := g.walker.pos - land_.position; for n in land_.ruins: if n.position.distance_to(me_) < 2000: g.walker.facing = (me_ - n.position).slide(me_.normalized()).normalized()   # 遺構の結界の中へは落とせないので、背を向ける
	await frames(2)
	g.magic.current = g.magic.spells[0]; var cast0: int = g.magic.casts   # 向きや地形によらず撃てる技で
	await finger(2, at.call("cast"), true); await finger(2, at.call("cast"), false)
	await until(func(): return g.magic.casts > cast0, 2); eq(g.magic.casts, cast0 + 1, "「技」で唱える")   # 近くに街があれば、守りの円が閉じてから放たれる
	check(pads._buttons().all(func(b): return not b[1] in ["跳", "避"]) and not Controls.guide(true).any(func(l): return l.contains("跳") or l.contains("避")), "「跳」と「避」は、ボタンにも説明にもない")
	var bird: Vector2 = at.call("view"); await finger(2, bird, true); await finger(2, bird, false); eq(g.mode, g.Mode.FLY, "「鳥」に触れれば、もう鳥の背で飛んでいる"); await land(earth, meadow(earth, Planet.latlon(50, 60)))
	await words(earth, pads); title = "触る操作"
	await finger(2, at.call("pause"), true); await finger(2, at.call("pause"), false)
	check(g.hud.menu.visible, "「≡」で設定を開く"); g.hud.menu.close()
	eq(Input.mouse_mode != Input.MOUSE_MODE_CAPTURED or DisplayServer.get_name() == "headless", true, "触る操作ではマウスを捕まえない")
	check(Controls.guide(true)[0].contains("なぞる"), "案内も触る操作のものになる")
	Controls.touch = false; Controls.phone = true; await boot(); sun = g.heavens.sun
	check(sun.directional_shadow_mode == DirectionalLight3D.SHADOW_ORTHOGONAL and sun.directional_shadow_max_distance == 120 and not Controls.touch, "スマホだと分かっていれば、触れる前からスマホの影")
	check(Controls.guide(true)[0].contains("なぞる"), "説明も、触れる前から触る操作のもの")
	await until(func(): return get_nodes_in_group("glimpse").all(func(n): return not n.visible), 3)
	await finger(0, Vector2(200, 300), true); await frames(20); check(Controls.touch and get_nodes_in_group("glimpse").all(func(n): return not n.visible), "触れても、描き方を作り直さない")
	await finger(0, Vector2(200, 300), false); Controls.touch = false; Controls.phone = false
