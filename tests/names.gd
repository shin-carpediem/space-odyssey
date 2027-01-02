extends "res://tests/play.gd"
# 画面に出る名: 地球の街と自然遺産は、どこでも造語とふりがなで出し、実在の地名を残さない
var real: Array = Wonders.SITES.map(func(s): return s[0]) + Planet.STANDING

func run() -> void:
	table(); written()
	await boot(false, false); await spread(); await seen()

func table() -> void:
	title = "造語の表"; var all := Names.SHOWN.values(); var font: Font = load("res://fonts/NotoSansJP.woff2"); var kana := RegEx.create_from_string("^[ァ-ヶー]+$")
	eq(Planet.STANDING.filter(func(n): return not Names.SHOWN.has(n)), [], "どの街にも造語がある"); eq(Names.SHOWN.size(), real.size(), "街と遺産のほかに、鍵はない")
	for k in 2: eq(all.filter(func(s): return all.filter(func(o): return o[k] == s[k]).size() > 1), [], "重ならない")
	for s in all: check(kana.search(s[1]) != null, "ふりがなはカタカナ " + s[1]); eq(Array((s[0] + s[1]).split("")).filter(func(x): return not font.has_char(x.unicode_at(0))), [], "同梱の字体にある字だけ " + s[0])

# 台本の中の文: 実在の地名は、鍵としてそれだけで書く。文の中に混ざっていれば、画面に出てしまう
func written() -> void:
	title = "台本の文"; var text := RegEx.create_from_string("\"([^\"\\n]*)\""); var note := RegEx.create_from_string("#(?=[^\"]*(?:\"[^\"]*\"[^\"]*)*$).*$"); var bad := []; var read := 0
	for dir in ["core", "life", "magic", "player", "sound", "ui", "world"]: for f in DirAccess.get_files_at("res://" + dir):
		if not f.ends_with(".gd"): continue
		for line in FileAccess.get_file_as_string("res://%s/%s" % [dir, f]).split("\n"): for m in text.search_all(note.sub(line, "")):
			var t := m.get_string(1); read += 1
			if t not in real and real.any(func(n): return t.contains(n)): bad.append("%s: %s" % [f, t])
	check(read > 1000, "台本を読めている %d" % read); eq(bad, [], "文の中に、実在の地名はない")

func drew(n := 3) -> Array: g.hud.drawn.clear(); g.hud.listening = true; await frames(n); g.hud.listening = false; return g.hud.drawn.duplicate()
func clean(all: Array, what: String) -> void: eq(all.filter(func(t): return real.any(func(n): return t.contains(n))), [], what + "に、実在の地名は出ない")
func named(all: Array, key: String, what: String) -> void: check(Names.SHOWN[key].all(func(t): return t in all), "%sに、造語とふりがなが出る %s" % [what, key])

func seen() -> void:
	title = "画面"; var p := planet("地球"); var a: Atlas = g.hud.atlas
	check(p.wonders.all(func(n): return Names.SHOWN.has(n.get_meta("name"))), "どの遺産にも造語がある")
	a.open(); a.aimed = true; clean(await drew(), "地図"); var whos := a.marks.map(func(m): return m[1])
	for key: String in Names.SHOWN:
		var i := whos.find(Names.of(key)); check(i >= 0, "地図にある " + key); if i < 0: continue
		a.at = a._spots[i]; a._snap(); a.pick = i; a._hand.queue_redraw(); a._dots.queue_redraw(); var all := await drew(); clean(all, "地図"); named(all, key, "地図")
	a.close()
	for key: String in ["シドニー", "グレートバリアリーフ"]:
		g.hud.bound = Names.of(key); g.hud.veil = 1; var all := await drew(1); g.hud.veil = 0; g.hud.bound = ""; named(all, key, "移る間")
	for c in p.cities: await near(c.title, p.position + c.center * (p.R + c.h + 60), c.center * (p.R + c.h) + c.east * (c.radius + 300))
	for n in p.wonders: if Names.SHOWN.has(n.get_meta("name")):
		var by: Node3D = p.wonders.filter(func(o): return o != n).reduce(func(x, y): return x if x.position.distance_to(n.position) < y.position.distance_to(n.position) else y)   # いちばん近いほかの遺産の、反対側から見る
		await near(n.get_meta("name"), p.position + n.position + n.basis.y * (n.get_meta("top") + 15.0), n.position + (n.position - by.position).normalized() * 300)
	check(drawn_ >= Names.SHOWN.size() - 4, "名札は、ふりがなごと描かれる %d / %d。方角の印や、ほかの名札をよけて出ない所もある" % [drawn_, Names.SHOWN.size()])
# どこを選んでも、街の名どうしも、選んだ所の大きな名も、ふりがなごと重ならない
func spread() -> void:
	title = "地図の名"; var a: Atlas = g.hud.atlas; check(await until(func(): return a._step == 0, 60), "地図の絵ができる")
	for q in [[Vector2i(1280, 720), false, 1.0], [Vector2i(844, 390), true, 1.0], [Vector2i(844, 390), true, 1.25]]:
		root.size = q[0]; Controls.touch = q[1]; Settings.text = q[2]; Settings.apply(); await frames(3); a.open(); await frames(2); var bad := []
		for k in a.marks.size():
			a.aimed = true; a.at = a._spots[k]; a._snap(); a._dots.queue_redraw(); await frames(2); if a.pick != k: bad.append("選べない " + a.marks[k][1]); continue
			var big := a._big(); var tags: Array = a._tags.values(); var shut := Rect2(a._shut_button(), Vector2.ZERO).grow(a._shut_button().y * .7); if not a.get_rect().encloses(big) or big.intersects(shut) or Controls.touch and big.intersects(a._go_button()): bad.append("%s が、端かボタンにかかる" % a.marks[k][1])
			for i in tags.size(): if not a.get_rect().encloses(tags[i]) or tags[i].intersects(big) or range(i).any(func(j): return tags[i].intersects(tags[j])): bad.append("%s を選ぶと %s" % [a.marks[k][1], a.marks[a._tags.keys()[i]][1]])
		a.aimed = false; a._snap(); a._dots.queue_redraw(); await frames(2); eq(a._tags.size(), 6, "街の名は6つとも出る"); eq(bad, [], "名が重ならない %s 文字 %.2f" % [q[0], q[2]]); a.close(); await dodged(q)
	Settings.text = 1.0; Settings.apply(); Controls.touch = false; root.size = Vector2i(1280, 1280); await frames(3)
# 遊び始めの場所では、自分の印がどの名も隠さない。どの名の上に立っても、よけた名が、ほかの名や点、端にかからない
func dodged(q: Array) -> void:
	var a: Atlas = g.hud.atlas; var p := planet("地球"); var was := g.walker.pos; var bad := []; var moved := 0; check(g.on_foot(), "歩いている")
	g.walker.pos = p.position + p.cities[0].beside(deg_to_rad(Game.FROM.x), Game.FROM.y) * p.R; a.open(); await frames(2); eq(a._tags.values().filter(a._under), [], "遊び始めの場所で、名が印に隠れない %s 文字 %.2f" % [q[0], q[2]]); a.close()
	for i in a._tags.keys():
		a.open(); await frames(2); g.walker.pos = p.position + a._dir(a._tags[i].get_center()) * p.R; a._dots.queue_redraw(); await frames(2); var b: Rect2 = a._tags[i]; if a._under(b): a.close(); continue
		moved += 1; if not a.get_rect().encloses(b) or a._tags.keys().any(func(j): return j != i and a._tags[j].intersects(b)) or a._spots.any(func(m): return b.has_point(m)): bad.append(a.marks[i][1])
		a.close()
	check(moved > 0, "よける名がある %d" % moved); eq(bad, [], "よけた名が、何にもかからない"); g.walker.pos = was
var drawn_ := 0
# 空から見て、名札が出る。at は宇宙での場所、from は星の中の場所
func near(key: String, at: Vector3, from: Vector3) -> void:
	var p := g.near; var up := from.normalized(); g.set_process(false); g.cam.global_position = p.position + up * (maxf(p.R + p.natural_height(up), at.distance_to(p.position)) + 260); g.cam.look_at(at, up); g.alt = 300; g.hud._seen.clear()
	var all := []; g.hud.listening = true; g.hud.drawn.clear()
	for i in 20: g.hud._dt = .1; g.hud.c.queue_redraw(); await process_frame
	all = g.hud.drawn.duplicate(); g.hud.listening = false; g.set_process(true); clean(all, "名札"); check(g.hud.marks.any(func(m): return m[2] == Names.of(key)), "近づくと、造語の名札を頼む " + key); if Names.SHOWN[key].all(func(t): return t in all): drawn_ += 1
