extends "res://tests/play.gd"
# 画面の見せ方: 敵・名札・船に数字を出さない。名札は視線の近くだけで、重ならない。説明はひとりでに消え、地図データの表示は消えない
var digit := RegEx.create_from_string("[0-9０-９]")

func run() -> void:
	names()
	await boot(false, false)
	await helping()
	var earth := planet("地球"); await boarded(); await land(earth, meadow(earth, Planet.latlon(50, 60)))
	await fighting(earth)
	await marking(earth)
	await flying(earth)
	await touching()

# n コマのあいだに画面へ書かれた文。押すキーの名 (技の系統と操作の説明) だけは数字でよい
func texts(n := 3) -> Array:
	g.hud.drawn.clear(); g.hud.listening = true; await frames(n); g.hud.listening = false
	var keys := []
	for i in Magic.SCHOOLS.size(): keys.append_array(["▶ %d %s" % [i + 1, Magic.SCHOOLS[i]], "    %d %s" % [i + 1, Magic.SCHOOLS[i]]])
	for q in [true, false]: keys.append_array(Controls.guide(q))
	return g.hud.drawn.filter(func(t): return t not in keys)

func quiet(what: String) -> Array:
	var all := await texts(); var bad := all.filter(func(t): return digit.search(t))
	check(not all.is_empty() and bad.is_empty(), "%sに数字が出ない %s" % [what, bad]); return all

func names() -> void:
	title = "名"
	var s := Galaxy.systems(); var seen := {}
	for o in s: seen[o.name] = true; check(not digit.search(o.name), o.name)
	eq(seen.size(), s.size(), "星系の名は重ならない")
	seen.clear()
	for k in Themes.CITY:
		for i in 16: var n := Themes.city_name(k, i, Galaxy.START); check(not digit.search(n) and not seen.has(n), "街の名が重なる " + n); seen[n] = true
	check(Themes.INFO.keys().all(func(k): return k == "earth" or Themes.CITY.has(k) == Themes.TOWNS.has(k)), "街のある文明には、街の名がある")

func helping() -> void:
	title = "説明"
	check(g.hud.help and g.hud.help_t > 20, "はじめは出ている"); g.hud.help_t = .1; await secs(.3)
	var shown := func(all: Array) -> bool: return all.has(Controls.guide(true)[0])
	g.hud.listening = true; g.hud.drawn.clear(); await frames(2); check(not shown.call(g.hud.drawn), "しばらくすると、ひとりでに消える")
	await tap(KEY_H); g.hud.drawn.clear(); await frames(2); check(shown.call(g.hud.drawn), "Hで戻る")
	await tap(KEY_H); g.hud.drawn.clear(); await frames(2); check(not shown.call(g.hud.drawn), "もう一度Hで消える"); g.hud.listening = false
	await tap(KEY_H); credit("歩いているとき")

func credit(what: String) -> void:
	var l: Label = g.hud.credit
	check(l.is_visible_in_tree() and l.text.contains("© OpenStreetMap contributors") and g.hud.c.get_rect().encloses(l.get_rect()) and l.get_theme_font_size("font_size") >= Hud.SMALL and l.get_index() == g.hud.get_child_count() - 1, "地図データの表示が、いつも読める: " + what)

func fighting(earth: Planet) -> void:
	title = "敵"
	for k in ["巨神", "懸層岩", "石番兵", "氷星嵐"]:
		g.monsters.clear(); var here := g.walker.pos - earth.position
		var f := g.monsters.spawn(earth, k, (here + g.walker.facing * 90).normalized() * earth.R, -g.walker.facing); f.held = 1e9; await secs(2); await look(f.heart())
		var wear := [-1.0]
		for n in 4:
			f.hp = f.row[5] * [.9, .6, .3, .1][n] + 1; f.poise = -1e9; g.monsters._hit(f, 1.0); eq(f.worn, n, k + "の弱り具合の段")
			var w: float = f.skin.get_shader_parameter("wear"); check(w > wear[-1] and int(w) == n, "弱るほど、ひびと光が増す"); wear.append(w)
			check((f.row[1] in Monsters.ASTRAL) == (f.glint != null and f.glint.get_shader_parameter("wear") == w), k + "の光る輪や粒も、透ける体なら一緒に欠ける")
			await quiet("戦っているとき")
	title = "弱点"
	var f: Monsters.Foe = g.monsters.list[0]; f.poise = -1e9; f.down = 0
	var bits := func() -> int: return earth.get_children().filter(func(q): return q is CPUParticles3D).reduce(func(a, q): return a + q.amount, 0)
	f.hp = 90; await secs(3); var b0: int = bits.call(); g.monsters._hit(f, 1); var plain: int = bits.call() - b0
	await secs(3); b0 = bits.call(); g.magic.imbue = 5; g.magic._tint = Monsters.WEAK[f.row[1]]; g.monsters._hit(f, 1); g.magic.imbue = 0; f.poise = -1e9
	var keen: int = bits.call() - b0; check(plain > 0 and keen > plain * 4, "弱点に入ると、かけらと光がずっと多い %d → %d" % [plain, keen]); g.monsters.clear()

# 名札どうし、名札と板・ボタンが重ならない
func apart() -> void:
	var t: Array = g.hud.taken; var n: int = g.hud._seen.size()
	for i in range(t.size() - n, t.size()): for j in i: check(not t[i].intersects(t[j]), "名札が重なる %s %s" % [t[i], t[j]])

func marking(earth: Planet) -> void:
	title = "名札"
	var id := g.ship.get_instance_id(); g.ship.position = g.walker.pos + g.walker.facing * 90
	await look(g.ship.position - earth.position); await secs(.5); check(g.hud._seen.has(id), "見ている先の船には名札が出る"); check((await quiet("名札")).has("宇宙船"), "名は残る")
	var near: Color = g.hud.marks.filter(func(m): return m[0] == id)[0][3]; check(near.a > 0, "色がある")
	g.walker.facing = g.walker.facing.rotated((g.walker.pos - earth.position).normalized(), PI / 4); await secs(.3); check(not g.hud._seen.has(id), "視線から離れた名札は消える")
	check(Hud.FAINT >= .75, "遠い名札も、読める濃さより淡くしない")
	var up := (g.walker.pos - earth.position).normalized()
	for i in 12: g.walker.facing = g.walker.facing.rotated(up, TAU / 12); await quiet("歩いているとき"); apart()

func gauges() -> void:   # 計器。動かない線は、乗り降りしても描き直さない。毎コマ描く側は、番号を使う形 (丸、輪、折れ線、多角形) を使わない
	var pit: Cockpit = g.ship.pit; var drew := [0, 0]; pit.under.draw.connect(func(): drew[0] += 1); pit.over.draw.connect(func(): drew[0] += 1); pit.ui.draw.connect(func(): drew[1] += 1)
	await frames(20); check(drew[0] == 0 and pit.visible and drew[1] >= 18, "動く物は毎コマ描き、動かない線は描き直さない %s" % [drew])
	for q in [["res://player/cockpit.gd", "ui\\."], ["res://ui/hud.gd", "c\\."], ["res://ui/touch.gd", ""]]:
		var costly := RegEx.create_from_string("(?m)^[^#\\n]*(?<![\\w.])" + q[1] + "draw_(circle|arc|polyline|polygon|colored_polygon)\\(").search(FileAccess.get_file_as_string(q[0]))
		check(costly == null, "%s は、毎コマ番号を使わない %s" % [q[0], costly.get_string() if costly else ""])

func flying(earth: Planet) -> void:
	title = "船"
	g.settle_ship(); await boarded(); var sun: Vector3 = (g.star.global_position - earth.global_position).normalized()
	await ship_at(earth, sun, 9000); var most := 0
	for inside in [true, false]:
		g.ship.cockpit = inside; await frames(3)
		if inside: await gauges()
		for i in 10:
			var f := sun.rotated(sun.cross(Vector3.UP).normalized(), sin(i) * .3).rotated(Vector3.UP, i * TAU / 10); g.ship.basis = Basis.looking_at(f); g.ship.speed = 300 * i
			g.ship.cam_rot = g.ship.quaternion; var all := await quiet("船"); apart(); most = maxi(most, g.hud._seen.size())
			check(all.has("速度") and all.has("高度") and not all.any(func(t): return t.contains("訪れた")), "速さと高さは目盛りで出る")
	check(most > 0, "宇宙でも、視線の先の星の名は出る"); credit("船")
	check(Hud.speed_k(9000) == 1 and Hud.speed_k(400) > Hud.speed_k(100) and Hud.alt_k(20000) == 1 and Hud.alt_k(500) > Hud.alt_k(50), "目盛りは速さと高さで伸びる")
	g.set_map(true); g.hud.sel = 0; g.hud._refresh(); await frames(2); check(not digit.search(g.hud.info.text) and not digit.search(g.hud.jump_btn.text), "星図に数字が出ない " + g.hud.info.text); await quiet("星図"); credit("星図"); g.set_map(false)
	g.hud.menu.open(); await frames(2); credit("設定")
	for l in g.hud.menu.find_children("*", "Label", true, false): check(not digit.search(l.text), "設定に数字が出ない " + l.text)
	g.hud.menu.close()

func touching() -> void:
	title = "触る操作"
	Controls.touch = true; root.size = Vector2i(844, 390); root.content_scale_factor = 1.5; var pads: Touch = g.hud.get_children().filter(func(n): return n is Touch)[0]; pads.visible = true; await frames(3)
	var drew := [0, 0]; g.hud.book.draw.connect(func(): drew[0] += 1); pads.draw.connect(func(): drew[1] += 1); await frames(30)
	eq(drew, [0, 0], "技の板とボタンは、変わらない間は描き直さない (描き直すたびに、ブラウザ版のメモリが増える)")
	g.magic.step(1); await frames(3); g.magic.step(-1); pads._run = true; await frames(3); pads._run = false; await frames(3)
	eq(drew, [2, 2], "変われば描き直す")
	var k0 := root.content_scale_factor; root.content_scale_factor = k0 * 1.2; await frames(3); check(drew[0] > 2 and drew[1] > 2, "文字の大きさが変われば描き直す"); drew[0] = 0; drew[1] = 0
	root.size = Vector2i(390, 844); await frames(3); check(drew[0] > 0 and drew[1] > 0, "画面を回せば描き直す"); root.content_scale_factor = k0; root.size = Vector2i(844, 390); await frames(3)
	var mode0 := g.mode; var text0 := Settings.text
	for big in [1.0, 1.25]:   # 文字の大きさが、ふつうの時と、いちばん大きい時
		Settings.text = big; Settings.apply(); await frames(3)
		for mode in [Game.Mode.WALK, Game.Mode.FLY]:
			g.mode = mode; var all := pads._buttons(); g.mode = mode0
			for i in all.size(): for j in i: check(all[i][2].distance_to(all[j][2]) > all[i][3] + all[j][3], "%s と %s のボタンが重ならない %s" % [all[i][1], all[j][1], pads.size])
	check(pads.size.y < 500, "文字を大きくすると、画面の縦が短くなる"); Settings.text = text0; Settings.apply(); await frames(3)
	g.hud.help = false; g.hud.toggle_help(); await frames(3)
	var bs := g.hud._pads(); check(bs.size() > 5, "ボタンがある")
	for r in g.hud.taken.filter(func(r): return r not in bs and r.size.x < 1000): check(bs.all(func(b): return not b.intersects(r)), "ボタンに何も重ならない %s" % r)
	apart(); credit("スマホ")
	for s: Vector2 in [Vector2(1600, 900), Vector2(1280, 900), Vector2(2100, 900), Vector2(1298, 600), Vector2(1039, 480), g.hud.map.size]:   # パソコン、縦に長い画面、横に長い画面、スマホ (文字の大きさは、ふつうと、いちばん大きい時)
		var all := Orrery.AT.keys(); var names := {}; for n: String in all: names[n] = Orrery.label(n, s, g.hud.width(Orrery.called(n, n), Orrery.FONT))
		for n: String in all:
			var r: Rect2 = names[n]; var p := Orrery.spot(n, s); eq(Orrery.pick(p, s), n, "指で選べる %s" % s); check(Rect2(Vector2.ZERO, s - Vector2(0, 4)).encloses(r) and not r.intersects(Rect2(15, 15, 370, 440)) and not Rect2(15, 15, 370, 440).has_point(p), "%s の名が、画面の中で、板に隠れない %s" % [n, s])
			for o: String in all: if o != n: check(not r.intersects(names[o]) and (p.distance_to(Orrery.spot(o, s)) > Orrery.half(n, s) + Orrery.half(o, s)) and Orrery.spot(o, s).distance_to(Orrery.spot(o, s).clamp(r.position, r.end)) > Orrery.half(o, s), "%s と %s が重ならない %s" % [n, o, s])
	g.set_map(true); await frames(2); check(g.hud.solar and g.hud.info.text.contains("触れて") and not g.hud.info.text.contains("ホイール"), "太陽系の図の説明も、触る操作のもの"); g.hud.zoom_by(.5); check(g.hud.info.text.contains("触れて") and not g.hud.info.text.contains("クリック") and not g.hud.info.text.contains("ホイール"), "星図の説明も、触る操作のもの")
	var z: float = g.hud.zoom; check(not g.hud.solar, "狭めると、銀河の図")
	for q in [[0, Vector2(300, 200)], [1, Vector2(400, 200)]]: var e := InputEventScreenTouch.new(); e.index = q[0]; e.position = q[1]; e.pressed = true; pads._input(e)
	var d := InputEventScreenDrag.new(); d.index = 1; d.position = Vector2(500, 200); pads._input(d); near_eq(g.hud.zoom / z, 2, .01, "二本の指を広げると拡大"); g.hud.zoom_by(9); check(g.hud.solar, "寄ると、太陽系の図")
	for q in [[340, false, "二本の指で縮めると、銀河の図"], [1200, true, "二本の指で広げると、太陽系の図"]]: d.position.x = q[0]; pads._input(d); eq(g.hud.solar, q[1], q[2])
	g.set_map(false); Controls.touch = false
