extends RefCounted
# 造語の名とふりがな: 近づいた時の名札 (街、珊瑚礁の ñ)、地図、移る間。 ARGS='TOUCH=1' PHONE=1 tests/shot/run.sh names 240
func run(t: ShotStage) -> void:
	await t.start(); var g := t.g; var p := t.earth; var a := g.hud.atlas; Controls.touch = t.arg("TOUCH") != ""; g._fit_scale(); g.hud.help = false; g.monsters.wait = 1e9
	await t.until(func(): return a._step == 0, 60)
	a.open(); await t.secs(.3); await t.shot("地図_開く")
	var at_ := {}; for k: String in Whorl.PLACES: at_[Names.of(k)] = Whorl.spot(k)   # 印を、渦巻きの大陸の置き場所へ移して見る。地面が渦になったら、この3行は要らない
	a.marks = a.marks.filter(func(m): return at_.has(m[1])); for m in a.marks: m[2] = at_[m[1]]
	a._far = .86; a._spots.clear(); a._lay(); a.aimed = true
	var high := range(a.marks.size()); high.sort_custom(func(x, y): return a._spots[x].y < a._spots[y].y)
	for who: String in ["Coralsueño", "Fuegohondo", a.marks[high[0]][1], a.marks[high[-1]][1]]: a.at = a._spots[a.marks.find_custom(func(m): return m[1] == who)]; a._snap(); a._dots.queue_redraw(); await t.secs(.4); await t.shot("地図_" + who)
	a.close()
	g.hud.bound = Names.of("グレートバリアリーフ"); g.hud.veil = 1; g.set_process(false); g.hud.c.queue_redraw(); await t.frames(3); await t.shot("移る間"); g.set_process(true); g.hud.veil = 0
	var n: Node3D = p.wonders.filter(func(q): return q.get_meta("name") == "グレートバリアリーフ")[0]; var c := p.cities[0]
	for q in [["珊瑚礁", Travel.site(p, n, g.star.position - p.position), n.position + n.basis.y * (n.get_meta("top") + 15.0)], ["街", [c.beside(deg_to_rad(Game.FROM.x), Game.FROM.y)], c.center * (p.R + c.h + 60)]]:
		if q[0] == "街": await t.stand(q[1][0] * (p.R + p.ground(q[1][0]))); await t.secs(2)
		else: g.travel.go(p, q[1]); await t.until(func(): return g.mode == Game.Mode.WALK and g.hud.veil == 0, 20)
		await t.look(q[2]); await t.secs(2); await t.shot("名札_" + q[0])
