extends RefCounted
# 大きな物が壊れる時と戻る時の、コマの長さ。どの版でも同じ所で同じ技を使う。  ARGS='WHO=サガルマータ' tests/shot/run.sh hitch 90
# WHO: 遺産の名前、木、参道。1発目と、戻さずに同じ所へ続けた3発目の、唱えた瞬間 (0.5 秒) と、当たって欠けるまで (そのあと 6 秒)。それから戻りはじめ (2 秒) と戻り終わりまで。それぞれの、いちばん長い一コマを出す。N は繰り返す回数。SLASH=1 なら、先に野原で地面に溝を刻む大刃を二度放ち、戻す所は測らない
var t: ShotStage; var g: Game; var p: Planet

func run(stage: ShotStage) -> void:
	t = stage; await t.start(); g = t.g; p = t.earth; g.hud.help = false; g.monsters.wait = 1e9; g.fauna.wait = 1e9; var web := OS.has_feature("web")
	var slash := t.arg("SLASH") != ""
	if slash:
		var on := t.meadow(p, Planet.latlon(50, 60)) * p.R; var toward := (on + on.normalized().cross(Vector3.UP).normalized() * 90).normalized(); toward *= p.R + p.ground(toward); await t.stand(on); await t.look(toward); await calm()
		for k in [1, 2]:
			await t.secs(2); await t.stand(on); await t.look(toward); t.m.current = t.m.spells.filter(func(s): return s.name == "天断大刃")[0]
			await part("溝 %d発目 唱えた瞬間" % k, func(): t.m.cast(), .5); await part("溝 %d発目 刻む" % k, Callable(), 6)
	var who := t.arg("WHO", "サガルマータ"); var to: Vector3; var eye: Vector3; var up: Vector3
	if who == "木":
		eye = t.meadow(p, Planet.latlon(20, 60)) * p.R; await t.stand(eye); await calm(); up = eye.normalized()
		var tree: Fragile = p.things_near(eye, 200).filter(func(f): return f.kind == Fragile.TREE and f.pos().distance_to(eye) > 40)[0]; to = tree.pos() + up
	elif who == "参道": var n := p.ruins[0]; up = n.basis.y; to = n.position + n.basis.z * 75 + up * 5; eye = to + n.basis.z * 60 + n.basis.x * 14
	else:
		var n: Node3D = p.wonders.filter(func(q): return q.get_meta("name") == who)[0]; up = n.position.normalized(); var out := up.cross(Vector3(.3, .8, .5)).normalized(); var r: float = n.get_meta("r"); var best := INF
		for i in 12: var d := out.rotated(up, i * TAU / 12); var high := p.ground((n.position + d * r * 1.7).normalized()); if high < best: best = high; eye = n.position + d * (r * 1.4 + 25)
		to = n.position + up * 12
	await t.stand(eye); await t.look(to); await calm()
	for i in int(t.arg("N", "1")):
		for k in [1, 2, 3]:
			await t.secs(3); await t.stand(eye); await t.look(to); t.m.current = t.m.spells.filter(func(s): return s.name == "巨星隕墜")[0]
			if k == 2: t.m.cast(); await t.secs(6.5 if web else .5); continue
			await part("%s %d-%d発目 唱えた瞬間" % [who, i, k], func(): t.m.cast(), .5); await part("%s %d-%d発目 当たって欠ける" % [who, i, k], Callable(), 6)
		if not web: print("PERF 済み"); print("READY"); t.quit(); return
		if slash: continue
		await t.secs(2); t.m.current = t.m.spells.filter(func(s): return s.name == "万象再生")[0]
		await part("%s %d 戻りはじめ" % [who, i], func(): t.m.cast(), 2); await part("%s %d 戻り終わりまで" % [who, i], Callable(), 16)
	print("PERF 済み / 計 1 秒")   # 引っかかりを数える道具への、終わりの合図。末尾が「秒」の行だけが記録に残る

func calm() -> void: await t.until(func(): return p.pending.is_empty() and p.done.is_empty(), 25); await t.secs(2)
# 本当の時刻で sec 秒のあいだの、コマの長さ。計る道具 (heavy/hitch.mjs) が読む形で出す
func part(what: String, first: Callable, sec: float) -> void:
	if not OS.has_feature("web"): sec = minf(sec, .5)   # 画面なしでは、通しで動くことだけを確かめる
	var from := Time.get_ticks_usec(); var last := from; var ms := []; var most := 0.0; var when := 0.0
	if first: first.call()
	while last - from < sec * 1e6:
		await t.process_frame; var now := Time.get_ticks_usec(); var d := (now - last) / 1000.0; ms.append(d); last = now
		if d > most: most = d; when = (now - from) / 1e6
	ms.sort(); print("PERF %s: コマ数 %d / 中央 %.1f ms / 遅い上位 %s / 最長は %.2f 秒後 / 計 %s 秒" % [what, ms.size(), ms[ms.size() / 2], ms.slice(-5).map(func(x): return int(x)), when, sec])
