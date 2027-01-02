extends "res://tests/play.gd"
# 画面に出る名: 地球の街と自然遺産は、どこでも造語とふりがなで出し、実在の地名を残さない
# まもなくなくなる遺産。なくなったら、この行も消す
const LEAVING := ["ウルル", "ヨセミテ", "デナリ", "アコンカグア", "ナンダ・デヴィ", "エンジェルフォール", "ナイアガラの滝", "プリトヴィツェ", "グトルフォス", "イエローストーン", "ガラパゴス諸島", "ジャイアンツ・コーズウェー"]
var real: Array = (Wonders.SITES + Planet.EARTH_CITIES).map(func(s): return s[0]).filter(func(n): return n not in LEAVING)

func run() -> void:
	table(); written()
	await boot(false, false); await spread(); await seen()

func table() -> void:
	title = "造語の表"; var all := Names.SHOWN.values(); var font: Font = load("res://fonts/NotoSansJP.woff2"); var kana := RegEx.create_from_string("^[ァ-ヶー]+$")
	eq(Planet.STANDING.filter(func(n): return not Names.SHOWN.has(n)), [], "どの街にも造語がある"); eq(Names.SHOWN.keys().filter(func(n): return n not in real), [], "鍵は、街か遺産の名")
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
	check(p.wonders.all(func(n): return Names.SHOWN.has(n.get_meta("name")) or n.get_meta("name") in LEAVING), "どの遺産にも造語がある")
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
# 渦巻きの大陸の置き場所 (Whorl.PLACES) に印を置いた地図で、街の名どうし、選んだ所の大きな名と、ふりがなごと重ならない。地面が渦になったら、置き直さずにそのまま同じことが言える
func spread() -> void:
	title = "地図の名"; var a: Atlas = g.hud.atlas
	for q in [[Vector2i(1280, 720), false, 1.0], [Vector2i(844, 390), true, 1.0], [Vector2i(844, 390), true, 1.25]]:
		root.size = q[0]; Controls.touch = q[1]; Settings.text = q[2]; Settings.apply(); await frames(3); a.open(); whorl(a); await frames(2); var bad := []
		for k in a.marks.size():
			a.aimed = true; a.at = a._spots[k]; a._snap(); a._dots.queue_redraw(); await frames(2); if a.pick != k: bad.append("選べない " + a.marks[k][1]); continue
			var big := a._big(); var tags: Array = a._tags.values(); var shut := Rect2(a._shut_button(), Vector2.ZERO).grow(a._shut_button().y * .7); if not a.get_rect().encloses(big) or big.intersects(shut) or Controls.touch and big.intersects(a._go_button()): bad.append("%s が、端かボタンにかかる" % a.marks[k][1])
			for i in tags.size(): if not a.get_rect().encloses(tags[i]) or tags[i].intersects(big) or range(i).any(func(j): return tags[i].intersects(tags[j])): bad.append("%s を選ぶと %s" % [a.marks[k][1], a.marks[a._tags.keys()[i]][1]])
		a.aimed = false; a._snap(); a._dots.queue_redraw(); await frames(2); eq(a._tags.size(), 6, "街の名は6つとも出る"); eq(bad, [], "名が重ならない %s 文字 %.2f" % [q[0], q[2]]); a.close()
	Settings.text = 1.0; Settings.apply(); Controls.touch = false; root.size = Vector2i(1280, 1280); await frames(3)
# 印を、渦の場所へ移す
static func whorl(a: Atlas) -> void:
	var at_ := {}; for k: String in Whorl.PLACES: at_[Names.of(k)] = Whorl.spot(k)
	var n := 0; for m in a.marks: if m[0] == Atlas.Kind.RUIN: n += 1; m[1] = "遺構%d" % n
	a.marks = a.marks.filter(func(m): return at_.has(m[1])); for m in a.marks: m[2] = at_[m[1]]
	a._far = .86; a._spots.clear(); a._lay(); a._snap()

var drawn_ := 0
# 空から見て、名札が出る。at は宇宙での場所、from は星の中の場所
func near(key: String, at: Vector3, from: Vector3) -> void:
	var p := g.near; var up := from.normalized(); g.set_process(false); g.cam.global_position = p.position + up * (maxf(p.R + p.natural_height(up), at.distance_to(p.position)) + 260); g.cam.look_at(at, up); g.alt = 300; g.hud._seen.clear()
	var all := []; g.hud.listening = true; g.hud.drawn.clear()
	for i in 20: g.hud._dt = .1; g.hud.c.queue_redraw(); await process_frame
	all = g.hud.drawn.duplicate(); g.hud.listening = false; g.set_process(true); clean(all, "名札"); check(g.hud.marks.any(func(m): return m[2] == Names.of(key)), "近づくと、造語の名札を頼む " + key); if Names.SHOWN[key].all(func(t): return t in all): drawn_ += 1
