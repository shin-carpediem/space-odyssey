extends "res://tests/play.gd"
# 画面の見せ方: 敵・名札・鳥の背に数字を出さない。名札は視線の近くだけで、重ならない。説明はひとりでに消え、地図データの表示は消えない
var digit := RegEx.create_from_string("[0-9０-９]")

func run() -> void:
	names()
	await boot(false, false)
	await helping()
	var earth := planet("地球"); await boarded(); await land(earth, meadow(earth, Planet.latlon(50, 60)))
	await fighting(earth)
	await marking(earth)
	await flying(earth)
	await naming(); await touching()

# n コマのあいだに画面へ書かれた文。押すキーの名 (技の系統と操作の説明) だけは数字でよい
func texts(n := 3) -> Array:
	g.hud.drawn.clear(); g.hud.listening = true; await frames(n); g.hud.listening = false
	var keys := range(Magic.SCHOOLS).map(func(i): return str(i + 1))
	for q in [true, false]: keys.append_array(Controls.guide(q))
	return g.hud.drawn.filter(func(t): return t not in keys)

func quiet(what: String) -> Array:
	var all := await texts(); var bad := all.filter(func(t): return digit.search(t))
	check(not g.hud.drawn.is_empty() and bad.is_empty(), "%sに数字が出ない %s" % [what, bad]); return all

func names() -> void:
	title = "名"
	var seen := {}
	for k in Themes.CITY:
		for i in 16: var n := Themes.city_name(k, i, 1); check(not digit.search(n) and not seen.has(n), "街の名が重なる " + n); seen[n] = true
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
	for k in ["巨神", "懸層岩", "石番兵"]:
		g.monsters.clear(); var here := g.walker.pos - earth.position
		var f := g.monsters.spawn(earth, k, (here + g.walker.facing * 90).normalized() * earth.R, -g.walker.facing); f.held = 1e9; await secs(2); await look(f.heart())
		var wear := [-1.0]
		for n in 4:
			f.hp = f.row[5] * [.9, .6, .3, .1][n] + 1; f.poise = -1e9; g.monsters._hit(f, 1.0); eq(f.worn, n, k + "の弱り具合の段")
			if f is Cairn: await frames(2); var fell: int = f._lost; check(fell > wear[-1], "弱るほど、かけらがこぼれ落ちる %d" % fell); wear.append(fell)
			else: var w: float = f.skin.get_shader_parameter("wear"); check(w > wear[-1] and int(w) == n, "弱るほど、ひびと光が増す"); wear.append(w)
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
	var me: Vector3 = g.walker.pos - earth.position; var far: City = earth.cities.reduce(func(a, b): return a if me.distance_to(a.origin()) < me.distance_to(b.origin()) else b); var id := far.get_instance_id(); await look(far.center * (earth.R + far.h + 60)); await secs(.5)
	check(g.hud._seen.has(id), "見ている先の街には名札が出る"); check((await quiet("名札")).has(Names.of(far.title)), "名は残る")
	var near: Color = g.hud.marks.filter(func(m): return m[0] == id)[0][3]; check(near.a > 0, "色がある")
	g.walker.facing = g.walker.facing.rotated((g.walker.pos - earth.position).normalized(), PI / 2); await secs(.3); check(not g.hud._seen.has(id), "視線から離れた名札は消える")
	check(Hud.FAINT >= .75, "遠い名札も、読める濃さより淡くしない")
	var up := (g.walker.pos - earth.position).normalized()
	for i in 12: g.walker.facing = g.walker.facing.rotated(up, TAU / 12); await quiet("歩いているとき"); apart()

func cheap() -> void:   # 毎コマ描く側は、番号を使う形 (丸、輪、折れ線、多角形) を使わない
	for q in [["res://ui/hud.gd", "c\\."], ["res://ui/touch.gd", ""]]:
		var costly := RegEx.create_from_string("(?m)^[^#\\n]*(?<![\\w.])" + q[1] + "draw_(circle|arc|polyline|polygon|colored_polygon)\\(").search(FileAccess.get_file_as_string(q[0]))
		check(costly == null, "%s は、毎コマ番号を使わない %s" % [q[0], costly.get_string() if costly else ""])

func flying(earth: Planet) -> void:
	title = "鳥の背"; cheap()
	await boarded(); var sun: Vector3 = (g.star.global_position - earth.global_position).normalized()
	await fly_at(earth, earth.cities[0].beside(0, 300), 900); var most := 0
	for i in 20:
		var f := sun.rotated(sun.cross(Vector3.UP).normalized(), sin(i) * .3).rotated(Vector3.UP, i * TAU / 20); g.bird.basis = Basis.looking_at(f); g.bird.speed = 20 * i
		var all := await quiet("鳥の背"); apart(); most = maxi(most, g.hud._seen.size()); check(not all.any(func(t): return t.contains("速度") or t.contains("高度") or t.contains("訪れた")), "計器は出ない")
	check(most > 0, "空の上でも、視線の先の街の名は出る"); credit("鳥の背")
	g.hud.menu.open(); await frames(2); credit("設定")
	for l in g.hud.menu.find_children("*", "Label", true, false): check(not digit.search(l.text), "設定に数字が出ない " + l.text)
	g.hud.menu.close()

# 技の名は、替えた時だけ短く出て、ひとりでに消える。1〜3 の数字は、キーで選ぶ時だけ
func naming() -> void:
	title = "技の名"; var m := g.magic; var drew := func(t: String) -> bool: await texts(); return t in g.hud.drawn
	m.current = m.spells[0]; await secs(Hud.NAMED + .3); check(not await drew.call(m.current.title), "替えなければ、出ない")
	m.choose(1); var t := m.current.title; check(await drew.call(t), "替えると出る"); await secs(Hud.NAMED + .3); check(not await drew.call(t), "ひとりでに消える")
	check(await drew.call("1"), "キーで選ぶ時は、数字が出る"); Controls.pad = true; check(not await drew.call("1"), "コントローラーでは出ない"); Controls.pad = false
	Controls.touch = true; check(not await drew.call("1"), "触る操作では出ない"); Controls.touch = false

func touching() -> void:
	title = "触る操作"
	Controls.touch = true; root.size = Vector2i(844, 390); root.content_scale_factor = 1.5; var pads: Touch = g.hud.get_children().filter(func(n): return n is Touch)[0]; pads.visible = true; await frames(3)
	var drew := [0, 0]; g.hud.book.draw.connect(func(): drew[0] += 1); pads.draw.connect(func(): drew[1] += 1); await frames(30)
	eq(drew, [0, 0], "技の絵とボタンは、変わらない間は描き直さない (描き直すたびに、ブラウザ版のメモリが増える)")
	g.magic.step(1); await frames(3); g.magic.step(-1); pads._run = true; await frames(3); pads._run = false; await frames(3)
	eq(drew, [2, 2], "変われば描き直す")
	var k0 := root.content_scale_factor; root.content_scale_factor = k0 * 1.2; await frames(3); check(drew[0] > 2 and drew[1] > 2, "文字の大きさが変われば描き直す"); drew[0] = 0; drew[1] = 0
	root.size = Vector2i(390, 844); await frames(3); check(drew[0] > 0 and drew[1] > 0, "画面を回せば描き直す"); root.content_scale_factor = k0; root.size = Vector2i(844, 390); await frames(3)
	var mode0 := g.mode; var text0 := Settings.text
	for big in [1.0, 1.25]:   # 文字の大きさが、ふつうの時と、いちばん大きい時
		Settings.text = big; Settings.apply(); await frames(3)
		for mode in [Game.Mode.WALK, Game.Mode.FLY]:
			g.mode = mode; var was := pads._word; pads._word = "降"; var all := pads._buttons(); pads._word = was; g.mode = mode0
			for i in all.size(): for j in i: check(all[i][2].distance_to(all[j][2]) > all[i][3] + all[j][3], "%s と %s のボタンが重ならない %s" % [all[i][1], all[j][1], pads.size])
		g.hud.help = false; g.hud.toggle_help()   # 説明と、替えた技の名を、いっしょに出す
		for s in g.magic.spells:
			g.magic.current = s; g.hud.name_t = 1; await frames(3); check(g.hud.name_t > 0, "名が出ている"); var ps := g.hud._pads(); var own: Array = g.hud.taken.filter(func(r): return r not in ps and r.size.x < 1000)
			for r in own: check(g.hud.taken.all(func(q): return q == r or q.size.x >= 1000 or not q.intersects(r)), "技の絵、名、説明、ボタンが重ならない %s %s" % [big, r])
	check(pads.size.y < 500, "文字を大きくすると、画面の縦が短くなる"); Settings.text = text0; Settings.apply(); await frames(3)
	g.hud.help = false; g.hud.toggle_help(); await frames(3)
	var bs := g.hud._pads(); check(bs.size() >= 5, "ボタンがある")
	for r in g.hud.taken.filter(func(r): return r not in bs and r.size.x < 1000): check(bs.all(func(b): return not b.intersects(r)), "ボタンに何も重ならない %s" % r)
	apart(); credit("スマホ")
	Controls.touch = false
