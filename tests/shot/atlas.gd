extends RefCounted
# 世界地図と、移ること。PART=絵 (何も付けない時): 地図の画面と、移った先。PART=冷: 始まって WAIT 秒後に、(AIM=秒 なら、地図でその長さ指してから) 遠くへ初めて移る時の、隠した秒と長いコマ (TO=街,遺産,遺構,洞窟,野)。PART=連: 移る前、地図、切りかえの途中、着いた直後の続いた絵 (TO=街,遺構,洞窟,野,海)。PART=十: 続けて十回移り、そのたびのメモリ。PART=重: 地図を開いている間、閉じた後、移った直後のコマの長さと、指してから画面に出るまで
func run(t: ShotStage) -> void:
	match t.arg("PART", "絵"):
		"冷": await cold(t)
		"十": await ten(t)
		"連": await strip(t)
		"重": await lag(t)
		"図": await pick(t)
		_: await look(t)

func mark(g: Game, what: String) -> Callable:
	var p: Planet = g.near; var sun := g.star.position - p.position
	for c in p.cities: if c.title == what: return func(): return Travel.city(p, c)
	for c in p.caves: if c.node.get_meta("name") == what: return func(): return Travel.cave(p, c)
	match what:
		"街": return func(): return Travel.city(p, p.cities[1])
		"遺構": return func(): return Travel.ruin(p, p.ruins[1])
		"洞窟": return func(): return Travel.cave(p, p.caves[0])
		"野": return func(): return Travel.spot(p, Whorl.field(0))
	return func(): return Travel.site(p, p.wonders.filter(func(n): return n.get_meta("name") == what)[0], sun)

func look(t: ShotStage) -> void:
	await t.start(); var g := t.g; var a := g.hud.atlas; Controls.touch = t.arg("TOUCH", "") != ""; await t.until(func(): return a._step == 0, 60)
	g.hud.atlas.open(); await t.secs(.3); await t.shot("地図_0開く")
	for who in ["サガルマータ", "東京", "富士山", "グランドキャニオン"]: var i: int = a.marks.find_custom(func(m): return m[1] == Names.of(who)); a.aimed = true; a.at = a._spots[i] + Vector2(6, 4); a._snap(); await t.secs(.2); await t.shot("地図_" + who)
	a.at = a._put(-Whorl.heart()); a._snap(); await t.secs(.2); await t.shot("地図_印のない所"); a.close()
	for who in t.arg("TO", "街,サガルマータ,洞窟,遺構,野,イグアスの滝").split(","): g.travel.go(t.g.near, mark(g, who).call()); await t.until(func(): return g.mode == Game.Mode.WALK and g.hud.veil == 0, 10); await t.shot("着いた_" + who); await t.secs(1.5); await t.shot("着いた_%s_あと" % who)

func strip(t: ShotStage) -> void:
	await t.start(); var g := t.g; var a := g.hud.atlas; Controls.touch = t.arg("TOUCH", "") != ""; await t.until(func(): return a._step == 0, 60)
	for who in t.arg("TO", "街,遺構,洞窟,野,海").split(","):
		await t.shot(who + "_1前"); a.open(); a.aimed = true; var kind: int = {"街": Atlas.Kind.CITY, "遺構": Atlas.Kind.RUIN, "洞窟": Atlas.Kind.CAVE}.get(who, -1)
		a.at = a._put(Whorl.field(0) if who == "野" else Planet.latlon(30, -45)) if kind < 0 else a._spots[range(a.marks.size()).filter(func(i): return a.marks[i][0] == kind)[-1]]
		a._snap(); await t.secs(1.2); await t.shot(who + "_2地図"); a.go(); await t.frames(1)
		for i in 4: if g.mode == Game.Mode.TWEEN: await t.shot(who + "_3途中%d" % i); await t.secs(.1)
		await t.until(func(): return g.mode == Game.Mode.WALK and g.hud.veil < .6, 20); await t.shot(who + "_4晴れる"); await t.until(func(): return g.hud.veil == 0, 3); await t.shot(who + "_5着いた"); await t.secs(2)

func cold(t: ShotStage) -> void:
	await t.boot(false, false); var g := t.g; Controls.touch = t.arg("TOUCH", "") != ""; g.monsters.wait = 1e9; var was := [Time.get_ticks_usec()]; var t0: int = was[0]; var seen := []
	var run_ := func(part: String, over: Callable) -> void:
		while not over.call(): await t.process_frame; var now := Time.get_ticks_usec(); var ms: float = (now - was[0]) / 1000.0; was[0] = now; seen.append([ms, part]); if ms > 100: print("PERF 長い %d ms %s / %.1f 秒後 (処理 %.0f ms、地面の残り %d、支度の残り %d、描いた物 %d)" % [ms, part, (now - t0) / 1e6, Performance.get_monitor(Performance.TIME_PROCESS) * 1000, t.g.near.pending.size(), t.g.ahead._due.size(), Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)])
	var for_ := func(sec: float) -> Callable: var end := Time.get_ticks_usec() + int(sec * 1e6); return func(): return Time.get_ticks_usec() > end
	await run_.call("立つ", for_.call(float(t.arg("WAIT", "8")))); print("PERF 地図の絵 段 %d 幅 %d" % [g.hud.atlas._row, g.hud.atlas._step])
	g.hud.atlas.open(); await run_.call("地図", for_.call(1.0)); g.hud.atlas.close()
	for who in t.arg("TO", "街,サガルマータ,洞窟,野").split(","):
		var to: Array = mark(g, who).call()
		if t.arg("AIM"):   # 地図を開いて、AIM 秒だけ指してから移る。いつもの使い方に近い
			var a := g.hud.atlas; a.open(); a.aimed = true; a.at = a._put(to[0].normalized()); a._snap(); a._land = to; g.travel.ready(t.g.near, a._land); await run_.call(who + " 指す", for_.call(float(t.arg("AIM")))); a.close()
		var from := Time.get_ticks_usec(); g.travel.go(t.g.near, to); var ground := [0]
		var there := func() -> bool:
			if ground[0] == 0 and t.g.near.settled(): ground[0] = Time.get_ticks_usec() - from
			return g.mode == Game.Mode.WALK
		await run_.call(who + " 隠す", there)
		print("PERF %s: 隠した %.2f 秒 (地面 %.2f 秒、残りの支度 %d)" % [who, (Time.get_ticks_usec() - from) / 1e6, ground[0] / 1e6, g.ahead._due.size()]); await run_.call(who + " 着いて", for_.call(4.0))
		for part in ["指す", "隠す", "着いて"]: var own := seen.filter(func(q): return q[1] == who + " " + part).map(func(q): return int(q[0])); own.sort(); own.reverse(); print("PERF 最長 %s %s: %s" % [who, part, own.slice(0, 4)])
	await t.shot("移った"); print("OK atlas 1 件中 0 件失敗")

func ten(t: ShotStage) -> void:
	await t.boot(false, false); var g := t.g; Controls.touch = t.arg("TOUCH", "") != ""; g.monsters.wait = 1e9; await t.secs(8); var note := func(i: int) -> void: print("PERF メモリ %d 回: エンジン %.1f MB、物 %d、区画 %d、画面の側 %.1f MB" % [i, OS.get_static_memory_usage() / 1048576.0, Performance.get_monitor(Performance.OBJECT_COUNT), t.g.near.chunks.size(), Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0])
	note.call(0); var to := ["街", "サガルマータ", "洞窟", "野", "遺構", "イグアスの滝", "富士山", "キリマンジャロ"]
	for turn in int(t.arg("TURNS", "2")): for i in to.size(): g.travel.go(t.g.near, mark(g, to[i]).call()); await t.until(func(): return g.mode == Game.Mode.WALK, 10); await t.secs(2.5); note.call(turn * 10 + i + 1)
	await t.shot("十回"); print("OK atlas 1 件中 0 件失敗")

# 開く前、開いている間 (じっと、動かし続ける、止めては動かす)、閉じた後のコマの長さ。UNCAP=1 で呼ぶと、1 コマにかかる手間そのものが出る
func lag(t: ShotStage) -> void:
	await t.boot(false, false); var g := t.g; var a := g.hud.atlas; Controls.touch = t.arg("TOUCH", "") != ""; g.monsters.wait = 1e9; await t.until(func(): return a._step == 0 and g.near.settled(), 60); await t.secs(6)
	var spent := func(name: String, sec: float, each: Callable) -> void:
		var all := []; var was := Time.get_ticks_usec(); var end := was + int(sec * 1e6)
		while was < end: each.call(was); await t.process_frame; var now := Time.get_ticks_usec(); all.append((now - was) / 1000.0); was = now
		all.sort(); print("PERF %s: %d コマ、ふつう %.1f ms、遅い方 5%% %.1f ms、最長 %.0f ms、100 ms 超え %d 回、描いた物 %d、計る秒" % [name, all.size(), all[all.size() / 2], all[int(all.size() * .95)], all[-1], all.filter(func(x): return x > 100).size(), Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)])
	var none := func(_now: int) -> void: pass
	var point := func(at: Vector2) -> void:
		if Controls.touch: var e := InputEventScreenDrag.new(); e.position = at; a._input(e)
		else: var e := InputEventMouseMotion.new(); e.position = at; a._held = false; a._input(e)
	await spent.call("開く前", 3, none); a.open(); await spent.call("開いた直後", 1, none); await spent.call("地図、さわらない", 3, none)
	a.aimed = true; await spent.call("地図、動かし続ける", 4, func(now: int) -> void: point.call(a._rect().get_center() + Vector2.from_angle(now * 1e-6) * a._rect().size.x * (.2 + .1 * sin(now * 1.7e-6))))
	for kind: String in ["印", "野"]:   # 0.35 秒ごとに次の所を指す。コマが止まっていれば、その分だけ遅れて届く
		var late := []; var next := [Time.get_ticks_usec() + 350000, 0]
		await spent.call("地図、%sを次々に指す" % kind, 8, func(now: int) -> void:
			if now < next[0]: return
			var i: int = next[1]; next[1] += 1; var due: int = next[0]; next[0] = maxi(due + 350000, now); point.call(a._spots[i * 5 % a._spots.size()] if kind == "印" else a._put(Whorl.field(i % 5)) + Vector2.from_angle(i * 2.4) * 40)
			RenderingServer.frame_post_draw.connect(func() -> void: late.append((Time.get_ticks_usec() - due) / 1000.0), CONNECT_ONE_SHOT))
		late.sort(); print("PERF 指してから出るまで %s: ふつう %.0f ms、最長 %.0f ms (%d 回)、計る秒" % [kind, late[late.size() / 2], late[-1], late.size()])
	var time := func(name: String, f: Callable) -> void: var t0 := Time.get_ticks_usec(); f.call(); print("PERF 手間 %s %.1f ms、計る秒" % [name, (Time.get_ticks_usec() - t0) / 1000.0])
	for i in a.marks.size(): a.pick = i; time.call("立つ所 " + a.marks[i][1], func() -> void: a._land = a._aim()); if i % 6 == 0: time.call("地面を頼む", func() -> void: g.travel.ready(g.near, a._land)); time.call("描き方を頼む", func() -> void: g.ahead.soon(g.cam, g.near, g.near.position + a._land[0]))
	t.root.disable_3d = true; a.pick = -1; a.aimed = false; await spent.call("地図、さわらない、3D なし", 3, none); t.root.disable_3d = false
	a.close(); for i in 4: await spent.call("閉じた後 %d 秒め" % (i * 3), 3, none)
	for i in 5: a.open(); await t.secs(.3); a.close(); await t.secs(.2)
	await spent.call("5 回開け閉めした後", 3, none)
	g.travel.go(g.near, mark(g, "街").call()); await spent.call("移った直後", 10, none); await t.shot("おわり"); print("OK atlas 1 件中 0 件失敗")

# 地図の画面を一枚と、開く時の止まりの内訳 (1 回め、2 回め、絵を描かない時)
func pick(t: ShotStage) -> void:
	await t.boot(false, false); var g := t.g; var a := g.hud.atlas; Controls.touch = t.arg("TOUCH", "") != ""; g.monsters.wait = 1e9; await t.until(func(): return a._step == 0 and g.near.settled(), 90); await t.secs(3)
	var spent := {}
	for q: Array in [["dots", a._dots, a._draw_dots], ["hand", a._hand, a._draw_hand]]:
		q[1].draw.disconnect(q[2]); q[1].draw.connect(func() -> void: var u := Time.get_ticks_usec(); q[2].call(); spent[q[0]] = (Time.get_ticks_usec() - u) / 1000.0)
	for turn in 3:
		spent.clear(); var u := Time.get_ticks_usec(); a.open(); var own := (Time.get_ticks_usec() - u) / 1000.0
		if turn == 2: a._sheet.render_target_update_mode = SubViewport.UPDATE_DISABLED
		var all := []; for i in 8: var was := Time.get_ticks_usec(); await t.process_frame; all.append(int((Time.get_ticks_usec() - was) / 1000.0))
		print("PERF %d 回め open %.1f ms、印 %s、コマ %s ms、絵 %s、計る秒" % [turn, own, spent, all, a._sheet.size])
		if turn == 0: await t.shot("地図")
		if turn < 2: a.close(); await t.secs(1)
	print("OK atlas 1 件中 0 件失敗")
