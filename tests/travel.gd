extends "res://tests/play.gd"
# 地図から、どこへでもすぐ移る (core/travel.gd)。どの印でも、乾いた足場に立ち、入口や遺産が正面に見える
var p: Planet
func run() -> void: await boot(false, false); p = planet("地球"); g.fauna.wait = 1e9; await marked(); await anywhere(); await anytime(); await hands()

func here() -> Vector3: return g.walker.pos - p.position
# 移って、地面がそろうまで: [隠した秒, 呼んだコマの ms]
func moved(to: Array) -> Array:
	var t0 := Time.get_ticks_usec(); g.travel.go(p, to); var ms := (Time.get_ticks_usec() - t0) / 1000.0; var n := 0
	while g.mode != g.Mode.WALK and (n < 1200 or Time.get_ticks_usec() - t0 < (Travel.LONG - 1000) * 1000): OS.delay_msec(2); await frames(1); n += 1
	check(g.mode == g.Mode.WALK, "着く"); return [n / 60.0, ms]   # 遅い機械ではコマだけが先に進むので、時間でも待つ。時間切れ (LONG) で出るより前に、そろうこと
# 立つ所 me のまわり 5 m で、いちばん低い足場までの落ち込み。3 m を超えたら、崖の縁
func brink(me: Vector3) -> float:
	var d := me.normalized(); var side := d.cross(Vector3(.3, .8, .5)).normalized()
	return range(24).map(func(k: int) -> float: return me.length() - p.R - p.deck((me + side.rotated(d, k * TAU / 24) * 5).normalized(), me.length() + 2)).max()
# 立っている所のよしあし
func sound_(what: String) -> void:
	var me := here(); var d := me.normalized(); await frames(30)
	check(here().distance_to(me) < .6, "%s: 立ったまま、ずり落ちも押し出しもされない %.2f m" % [what, here().distance_to(me)]); me = here(); d = me.normalized()
	check(me.length() - p.R > p.sea + .4 and p.water(d) < me.length() - p.R + .1, "%s: 水の中でない %.1f" % [what, me.length() - p.R - p.sea]); check(p.push_out(me + d, .5) == me + d, what + ": 家や壁の中でない")
	check(p.dip(d) > -4, what + ": 深い穴でない"); check(brink(me) < 3, "%s: 崖の縁でない %.1f m" % [what, brink(me)]); check(p.gloom_at(me) == 0, what + ": 中へは入らない"); check(p.crags(me).reach(me + d * 1.2, d, 8) >= 8, what + ": 頭の上がふさがらない")
	check(p.things_near(me, 6).all(func(f): return not f.shown or f.pos().distance_to(me) > 1), what + ": 木や岩と重ならない"); check(g.monsters.list.all(func(f): return f.pos.distance_to(me) > 25), what + ": モンスターの足もとでない")

func marked() -> void:
	title = "印へ"; g.hud.atlas.open(); var marks: Array = g.hud.atlas.marks.duplicate(); g.hud.atlas.close(); check(marks.size() >= p.cities.size() + p.ruins.size() + p.wonders.size() and marks.all(func(m): return m[1] != ""), "街、遺構、洞窟、遺産がみな、名と一緒に載る %d" % marks.size())
	for i in marks.size():
		var m: Array = marks[i]; g.hud.atlas.open(); g.hud.atlas.pick = i; var t0 := Time.get_ticks_usec(); g.hud.atlas.go(); var ms := (Time.get_ticks_usec() - t0) / 1000.0; var n := 0
		while g.mode != g.Mode.WALK and (n < 1200 or Time.get_ticks_usec() - t0 < Travel.LONG * 2000): OS.delay_msec(2); await frames(1); n += 1
		var me := here(); var look: Vector3 = g.walker.facing; var to: Vector3 = (m[3].origin() if m[0] == Atlas.Kind.CITY else m[3].mouth if m[0] == Atlas.Kind.CAVE else m[3].position) - me; var flat := to.slide(me.normalized())
		print("%s %s: 隔たり %.0f m、向きのずれ %.0f 度、隠した %.2f 秒、決めたコマ %.0f ms" % [["街", "遺構", "洞窟", "遺産"][m[0]], m[1], to.length(), rad_to_deg(look.angle_to(flat.normalized())), n / 60.0, ms])
		await sound_(m[1]); var far: float = [m[3].span() if m[0] == Atlas.Kind.CITY else 0.0, 110.0, 45.0, maxf(m[3].get_meta("r") + 16, m[3].get_meta("top") * 1.5) * 1.7 + 30 if m[0] == Atlas.Kind.SITE else 0.0][m[0]]
		if m[0] == Atlas.Kind.SITE and p.natural_height(m[2]) < p.sea: far = maxf(far, 900)   # 海の中の切り立った岩は、いちばん近い岸から眺める
		check(to.length() < far, "%s: そばに着く %.0f m" % [m[1], to.length()])
		if m[0] == Atlas.Kind.RUIN: to = m[3].position + m[3].basis.z * (Planet.HALL + 2) - me; flat = to.slide(me.normalized())   # 戸口
		if m[0] != Atlas.Kind.CITY: check(not Travel.hid(p, here(), g.travel._look), m[1] + ": すぐ前の木に、隠れない")
		check(look.angle_to(flat.normalized()) < .5, m[1] + ": 街のまん中、入口、遺産が正面")

func anywhere() -> void:
	title = "印のない所"; var seed_ := RandomNumberGenerator.new(); seed_.seed = 5; var slow := 0.0
	for i in 20:
		var d := Vector3(seed_.randfn(), seed_.randfn(), seed_.randfn()).normalized(); if i == 0: d = ocean(p)
		var t0 := Time.get_ticks_usec(); var to := Travel.spot(p, d); var ms := (Time.get_ticks_usec() - t0) / 1000.0; slow = maxf(slow, ms); var far: float = to[0].normalized().angle_to(d) * p.R
		if p.natural_height(d) > p.sea + 3: check(far < 260, "陸では、指した所のそば %.0f m (%s)" % [far, d])
		else: print("海 %s から岸まで %.0f m、%.0f ms" % [d, far, ms])
		await moved(to); await sound_("%d 番" % i)
	print("所を選ぶのに、長くて %.0f ms" % slow)
	title = "陸のどこでも"; var n := 0; var edge := []; var wet := []; var most := 0.0
	while n < 300:
		var d := Vector3(seed_.randfn(), seed_.randfn(), seed_.randfn()).normalized(); if p.natural_height(d) < p.sea + 1.2: continue
		n += 1; var at: Vector3 = Travel.spot(p, d)[0]; var low := brink(at); most = maxf(most, low); if low >= 3: edge.append([d, low])
		if at.length() - p.R < p.sea + .4 or p.water(at.normalized()) > at.length() - p.R: wet.append(d)
	print("300 か所の落ち込みは、大きくて %.1f m" % most); check(edge.is_empty(), "崖の縁に立たせない %d か所 %s" % [edge.size(), edge.slice(0, 5)]); check(wet.is_empty(), "水の中に立たせない %s" % [wet.slice(0, 5)])
	title = "深い穴を指す"; var hole := meadow(p, Whorl.field(0)); p.dig(hole * p.R, 60, 20); await until(p.still, 10); await moved(Travel.spot(p, hole)); await sound_("穴")

func anytime() -> void:
	title = "いつでも"; var far := Travel.spot(p, Whorl.field(0)); var back := Travel.city(p, p.cities[0])
	await boarded(); check(g.mode == g.Mode.FLY, "乗っている"); await moved(far); check(not g.bird.visible and g.bird.way == Bird.Way.AWAY, "背からでも移り、鳥はいなくなる"); await sound_("背から")
	await boarded(); await secs(1); await tap(KEY_F); check(await until(func(): return g.mode == g.Mode.TWEEN, 10), "背から降りる途中"); await moved(back); await secs(2); check(here().distance_to(back[0]) < 30 and g.mode == g.Mode.WALK, "降りる途中の動きに、引き戻されない")
	var c: Cave = p.caves[0]; g.walker.pos = p.position + c.along(1e6); await frames(2); check(p.gloom_at(here()) > .5, "洞窟のいちばん奥"); await moved(far); await sound_("洞窟から")
	g.walker.pos = p.position + p.ruins[0].position; await frames(2); await moved(back); await sound_("石室から")
	title = "戦いの最中"; var foe := g.monsters.spawn(p, "山嶽", (here() + g.walker.facing * 60).normalized() * p.R, -g.walker.facing); foe.rise = 0; foe.held = 0; foe.born = 9; await secs(2); check(g.monsters.list.has(foe), "相手が目の前にいる"); await moved(far); await secs(2); check(g.monsters.list.is_empty() and here().distance_to(far[0]) < 3, "相手は付いて来ず、飛ばされもしない"); await sound_("戦いから")
	title = "先に作る"; var old := here(); g.travel.ready(p, far); await secs(.3); var seen: bool = p.shown.keys().any(func(n): return n == p.chunks.values().filter(func(c): return c.size < 40 and c.center.distance_to(here()) < 40)[0].mi); check(seen, "先に作る間も、足もとの細かい地面は消えない"); g.travel.ready(p, back); await built(p.settled); check(p._working == 0 and p._ahead.is_empty(), "途中で行き先を変えても、仕事が残らない"); check(here().distance_to(old) < 1, "先に作るだけでは、動かない")
	title = "近くでしか描かない物"; Ahead._made.clear(); g.ahead = Ahead.new(g.planets, g.star, g.cam.global_position); var falls: Node3D = p.wonders.filter(func(n): return n.get_meta("name") == "イグアスの滝")[0]; var mists := falls.find_children("*", "GeometryInstance3D", true, false).filter(func(n): return n.visibility_range_end > 0); for n in mists: n.layers = 1
	await frames(2); g.ahead.soon(g.cam, p, p.position + falls.position)
	check(mists.size() > 0 and mists.all(func(n): return n.layers != 0), "指している間は、いまの景色から消さない"); g.travel.go(p, Travel.site(p, falls, Vector3.UP)); check(mists.any(func(n): return n.layers == 0), "支度の前は、着いたコマに水煙をいちどに出さない")
	if g.travel._till: g.travel._till += 60000   # 見るのは、そろって見せる時。遅い機械の時間切れ (LONG) では、支度の前に見せる
	var there := await built(func(): return g.mode == g.Mode.WALK); var bare := mists.filter(func(n): return n.layers == 0).size(); check(there and bare == 0, "見せる時には、みな描いている (着いた %s、隠れたまま %d、地面 %s、支度の残り %d)" % [there, bare, p.settled(), g.ahead._due.size()])
	title = "移る間"; var clouds := Hud.wisps(3.0); var later := Hud.wisps(3.1); check(clouds.all(func(q: Array) -> bool: return not later.any(func(o: Array) -> bool: return o[0] == q[0])) and clouds.any(func(q: Array) -> bool: return q[3] > .4), "雲が、ずっと流れている")
	title = "いまいる所"; var near := Travel.spot(p, here().normalized()); await settled(p); var o := await moved(near); check(o[0] < .05 and g.hud.veil == 0, "地面がそろっていれば、隠さない %.2f" % o[0])
	title = "地図"; press(KEY_M, true); press(KEY_M, false); check(g.hud.atlas.visible and paused, "M で開き、世界が止まる"); press(KEY_M, true); press(KEY_M, false); check(not g.hud.atlas.visible and not paused, "もう一度で閉じる")

# 三つの操作: 開いて、指して、決める
func hands() -> void:
	var a: Atlas = g.hud.atlas; var dune := func() -> int: return a.marks.find_custom(func(m): return m[1] == Names.of("ナミブ砂海"))
	var near := func() -> bool: return here().distance_to(p.wonders.filter(func(n): return n.get_meta("name") == "ナミブ砂海")[0].position) < 250
	title = "マウス"; g.travel.go(p, Travel.city(p, p.cities[0])); await until(func(): return g.mode == g.Mode.WALK, 20); await tap(KEY_M); check(a.visible, "開く"); await click(a._spots[dune.call()] + Vector2(8, 5)); check(not a.visible and not paused, "一度のクリックで移る"); await until(func(): return g.mode == g.Mode.WALK, 20); check(near.call(), "指した印のそばに着く")
	await tap(KEY_M); await tap(KEY_ESCAPE); check(not a.visible and not g.hud.menu.visible and not paused, "ESC は地図だけを閉じる")
	title = "丸い地図"; await until(func(): return a._step == 0, 60); await tap(KEY_M); var box := a._rect().grow(1)
	for lat in range(-80, 90, 10): for lon in range(-180, 180, 20):
		var d := Planet.latlon(lat, lon); var q := a._put(d); var far: bool = Atlas._flat(d).length() > a._far
		if not far: check(a._dir(q).distance_to(d) < .002, "画面の場所と、地面の向きが行き来できる %s" % [[lat, lon]])
		elif p.natural_height(d) > p.sea + 4: check(false, "地図からはみ出す陸がある %s" % [[lat, lon]])
	check(a._spots.all(func(q: Vector2) -> bool: return box.has_point(q)), "印は、みな地図の中"); check(a._put(Whorl.heart()).distance_to(box.get_center()) < .1, "渦の中心が、地図のまん中"); var up: Vector3 = Whorl.heart(); check(a._put((up + Vector3.UP * .1).normalized()).y < a._put(up).y - 5, "北が上"); check(a._put((up + up.cross(Vector3.DOWN) * .1).normalized()).x > a._put(up).x + 5, "東が右 (裏返しでない)"); await tap(KEY_M)
	title = "地図の後ろ"; await tap(KEY_M); await frames(3); check(root.disable_3d, "地図が出ている間は、見えない 3D を描かない"); a.aimed = true; a.at = a._spots[0]; a._snap(); var odd := []
	for i in 90: await frames(1); if root.disable_3d == Ahead.asking() or g.cam.cull_mask != Ahead.LAYER: odd.append(i)
	check(odd.is_empty() and not a._land.is_empty(), "描くのは、行き先の描き方を頼む板だけ %s" % [odd]); check(a._land == Travel.city(p, a.marks[0][3]), "コマを分けて探しても、立つ所は同じ"); await tap(KEY_M); await frames(1); check(not root.disable_3d and g.cam.cull_mask == 0xFFFFF, "閉じれば、また描く")
	title = "地図の絵"; check(a._sheet.size.x <= 4, "閉じている間は、絵の場所を持たない %s" % a._sheet.size); await tap(KEY_M); await frames(2); check(a._sheet.size == Vector2i(Vector2(root.size) * minf(1, Atlas.MOST / float(maxi(root.size.x, root.size.y)))) and a._sheet.size.x > 4 and a._ink.get_shader_parameter("tall") != null and a._ink.get_shader_parameter("trod") != null, "開いた時に、一枚描く %s" % a._sheet.size); check(a._sheet.render_target_update_mode != SubViewport.UPDATE_ALWAYS, "毎コマは描き直さない"); await tap(KEY_M)
	for shape: Array in [Atlas.ROOF, Atlas.PEAK, Atlas.SLAB]: check(Geometry2D.triangulate_polygon(PackedVector2Array(shape)).size() == (shape.size() - 2) * 3 and shape.all(func(v: Vector2) -> bool: return v.length() < 1.45), "印の形が塗れて、大きすぎない")
	title = "海を指す"; var wet := ocean(p); await tap(KEY_M); a.aimed = true; a.at = a._put(wet); a._snap(); check(a.pick == -1, "印のない海"); var off := a._ring; await secs(1.2); check(not a._land.is_empty() and a._ring.distance_to(a._put(a._land[0].normalized())) < 2 and a._ring.distance_to(off) > 3, "決める前に、輪が岸へ寄る %.0f px" % a._ring.distance_to(off))
	var shore: Vector3 = a._land[0]; a.go(); await until(func(): return g.mode == g.Mode.WALK, 20); check(here().distance_to(shore) < 15, "輪の所に立つ %.1f m" % here().distance_to(shore))
	title = "パッド"; await push(JOY_BUTTON_BACK); check(a.visible, "VIEW で開く"); var i: int = a.marks.find_custom(func(m): return m[1] == Names.of("シドニー")); var n := 0
	while a.pick != i and n < 300:
		var to: Vector2 = a._spots[i] - a.at; 
		for q in [[JOY_AXIS_LEFT_X, to.x], [JOY_AXIS_LEFT_Y, to.y]]: tilt(q[0], clampf(q[1] / 40, -1, 1) if absf(q[1]) > 3 else 0.0)
		await frames(1); n += 1
	for x in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y]: tilt(x, 0)
	check(a.pick == i, "左スティックで印に届く"); await push(JOY_BUTTON_A); check(not a.visible, "A で移る"); await until(func(): return g.mode == g.Mode.WALK, 20); check(p.cities[5].distance(here().normalized()) < p.cities[5].span(), "シドニーに着く"); await frames(20); check(g.walker.grounded, "決めたボタンで、跳ばない")
	await push(JOY_BUTTON_BACK); await push(JOY_BUTTON_B); check(not a.visible, "B で閉じる")
	title = "名"; g.hud.listening = true; await tap(KEY_M); g.hud.drawn.clear(); a._snap(); await frames(2); g.hud.drawn.sort(); var towns := []; for c in p.cities: towns.append_array(Names.SHOWN[c.title])   # 造語の名と、ふりがな
	var open_ := towns + ["×"]; open_.sort(); eq(g.hud.drawn, open_, "開いたままでは、街の名と、閉じる印だけ"); a.aimed = true; a.at = a._spots[dune.call()]; g.hud.drawn.clear(); a._snap(); await frames(2); check(Names.of("ナミブ砂海") in g.hud.drawn and g.hud.drawn.all(func(w: String) -> bool: return w in ["×"] + Names.SHOWN["ナミブ砂海"] + towns), "選んだ所の名を足す %s" % [g.hud.drawn]); Controls.pad = true; g.hud.drawn.clear(); a._snap(); await frames(2); check(Names.of("ナミブ砂海") in g.hud.drawn and not "×" in g.hud.drawn, "コントローラーでは、閉じる印を出さない"); Controls.pad = false
	var was := here(); await click(a._shut_button()); check(not a.visible and not paused and g.mode == g.Mode.WALK and here().distance_to(was) < 1, "右上の × をクリックすると、移らずに閉じる"); g.hud.listening = false
	title = "指"; root.size = Vector2i(844, 390); await finger(Vector2(5, 200), true); await finger(Vector2(5, 200), false); check(Controls.touch, "触る操作"); await frames(3); var pads: Touch = g.hud.get_children().filter(func(q): return q is Touch)[0]; var spot: Vector2 = pads._buttons().filter(func(b): return b[0] == "map")[0][2]
	await finger(spot, true); await finger(spot, false); check(a.visible, "右上の印で開く"); await frames(2); var bad := []
	for k in a.marks.size():   # どの印も、指で狙って選べる。近い印は、指を少し動かせば隣へ移る
		await finger(a._spots[k], true); if a.pick != k: bad.append(a.marks[k][1])
		await finger(a._spots[k], false)
	for big in [1.0, 1.25]:
		Settings.text = big; Settings.apply(); await frames(3); check(a._dot > 3, "点が小さすぎない %.1f" % a._dot)
		for k in a._spots.size(): for l in k: check(a._spots[k].distance_to(a._spots[l]) > a._dot * (a._wide(k) + a._wide(l)), "点がくっつかない")
		for k in a.marks.size():   # どこを選んでも、大きな名と街の名、街の名どうしが重ならない
			a.aimed = true; a.at = a._spots[k]; a._snap(); await frames(2); var tags: Array = a._tags.values()
			check(not a._tags.has(k) and tags.all(func(b: Rect2) -> bool: return not b.intersects(a._big()) and not b.intersects(Rect2(a._spots[k], Vector2.ZERO).grow(18 * a._z())) and a.get_rect().encloses(b) and tags.all(func(o: Rect2) -> bool: return o == b or not o.intersects(b))), "名が重ならない " + a.marks[k][1])
	Settings.text = 1.0; Settings.apply(); await frames(3)
	check(bad.is_empty(), "どの印も選べる %s" % [bad]); check(a.visible, "触れただけでは移らない"); await finger(a._spots[dune.call()], true); await finger(a._spots[dune.call()], false); await finger(a._go_button().get_center(), true); await finger(a._go_button().get_center(), false); check(not a.visible, "「ここへ」で移る"); await until(func(): return g.mode == g.Mode.WALK, 20); check(near.call(), "選んだ印のそばに着く")
	await finger(spot, true); await finger(spot, false); await frames(2); await finger(a._shut_button(), true); check(not a.visible, "×で閉じる"); await finger(a._shut_button(), false); Controls.touch = false

func click(at: Vector2) -> void:
	var m := InputEventMouseMotion.new(); m.position = root.get_final_transform() * at; Input.parse_input_event(m); Input.flush_buffered_events(); await frames(1)
	for down in [true, false]: var e := InputEventMouseButton.new(); e.button_index = MOUSE_BUTTON_LEFT; e.position = m.position; e.pressed = down; Input.parse_input_event(e); Input.flush_buffered_events(); await frames(1)
func finger(at: Vector2, down: bool) -> void: var e := InputEventScreenTouch.new(); e.index = 0; e.position = root.get_final_transform() * at; e.pressed = down; Input.parse_input_event(e); Input.flush_buffered_events(); await frames(1)
func push(b: JoyButton) -> void: for down in [true, false]: var e := InputEventJoypadButton.new(); e.button_index = b; e.pressed = down; Input.parse_input_event(e); Input.flush_buffered_events(); await frames(1)
func tilt(x: JoyAxis, v: float) -> void: var e := InputEventJoypadMotion.new(); e.axis = x; e.axis_value = v; Input.parse_input_event(e); Input.flush_buffered_events()
