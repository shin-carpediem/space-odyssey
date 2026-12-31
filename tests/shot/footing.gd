extends "res://tests/shot/polish.gd"
# 自然遺産へ飛んで近づくあいだと、上を歩くあいだのコマ時間を、昼と夜に測る。
# UNCAP=1 PHONE=1 ARGS='TOUCH=1' tests/shot/run.sh footing 200      STAY=サガルマータ&PLACE=頂&H=夜 なら、そこに留まりつづける (版を交互に比べる道具のため)
const WHO := "サガルマータ,レッドウッド,武陵源,ロス・グラシアレス"

func run(stage: ShotStage) -> void:
	t = stage; await t.boot(false, true); g = t.g; g.monsters.wait = 1e9; g.fauna.wait = 1e9; g.hud.help = false
	if t.arg("LOAD", "") != "": print("BOOT"); return   # 読み込みの長さだけを測る時
	var p := t.planet("地球"); var all := []; var hold := t.arg("STAY", "")
	if hold != "": await stay(p, p.wonders.filter(func(q): return q.get_meta("name") == hold)[0], t.arg("H", "昼") == "夜"); return
	if t.arg("COLD", "") != "": await t.secs(12)   # 始まってから一つずつ進む支度 (Crash.warm_first) は、飛んで着くより先に済む
	g.set_process(false)   # 下見: 描画の支度は、はじめの一度だけ何秒もかかるので、先に済ませる。COLD=1 なら済ませず、初めて着く時の引っかかりを測る
	for who: String in t.arg("AT", WHO).split(",") if t.arg("COLD", "") == "" else []:
		var n: Node3D = p.wonders.filter(func(q): return q.get_meta("name") == who)[0]; var up := n.position.normalized()
		for q in [[1900, 330], [1000, 320], [160, 300]]:
			for el in [42, -45]: hour(p, up, 0, el, -70); var at: Vector3 = n.position + n.basis.x * q[0] + up * q[1]; await frame("", p, at, (n.position - at).normalized(), up, q[1])
	g.set_process(true)
	for who: String in t.arg("AT", WHO).split(","):
		var n: Node3D = p.wonders.filter(func(q): return q.get_meta("name") == who)[0]; var up := n.position.normalized(); var side := n.basis.x; var night := all.size() & 1 == 1
		hour(p, up, 0, -45 if night else 42, -70)
		var a := (n.position + side * 1900).normalized() * (n.position.length() + 330); var b := n.position + side * 160 + up * 300
		g.bird.speed = 0; g.bird.vel = Vector3.ZERO
		all.append(await meter("%s %s 近づく" % [who, "夜" if night else "昼"], 9, func(s: float): g.bird.position = p.position + a.lerp(b, clampf((s - 2) / 5, 0, 1)); g.bird.basis = Basis.looking_at((n.position - g.bird.position + p.position).normalized(), up); g.bird.vel = Vector3.ZERO; g.bird.speed = 0))
	for who: String in t.arg("LAND", "ウルル,グランドキャニオン,ナミブ砂海").split(","):   # 近づいて、すぐ降りる
		var n: Node3D = p.wonders.filter(func(q): return q.get_meta("name") == who)[0]; var up := n.position.normalized(); var far := (n.position + n.basis.x * 1900).normalized() * (n.position.length() + 330)
		g.bird.position = p.position + far; g.bird.vel = Vector3.ZERO; g.bird.speed = 0; hour(p, up, 0, 42, -70); await t.frames(3)
		var f := [false]
		await meter("%s すぐ降りる" % who, 9, func(s: float):
			if s < 2.2: g.bird.position = p.position + far.lerp(n.position + up * 65, clampf((s - 1.6) / .6, 0, 1)); g.bird.vel = Vector3.ZERO; g.bird.speed = 0
			elif not f[0]: f[0] = true; g._land())
		print("PERF %s 降りられたか %s / 計 1 秒" % [who, g.mode == g.Mode.WALK]); if g.mode == g.Mode.WALK: await t.boarded(); await t.secs(1)
	var dune: Node3D = p.wonders.filter(func(q): return q.get_meta("name") == "ナミブ砂海")[0]   # どちらの版でも歩ける、平らな一つ
	await t.land(p, (dune.position + dune.basis.x * 170).normalized())
	for night in [false, true]:
		hour(p, dune.position.normalized(), 0, -45 if night else 42, -70); await t.stand(dune.position + dune.basis.x * 120); await t.look(dune.position + dune.basis.y * 20); t.press(KEY_W, true)
		await meter("歩いて登る %s" % ("夜" if night else "昼"), 12, func(_s): pass); t.press(KEY_W, false)
	print("PERF 済み / 計 %.0f 秒" % (Time.get_ticks_msec() / 1000.0))   # 引っかかりを数える道具への、終わりの合図。末尾が「秒」の行だけが記録に残る

# PLACE=全景 (手前の木に隠れないよう、宙に留まる) / ふもと / 頂 (立っているだけ)、歩く (ふもとを横へ)、登る (中ほどの壁を、1.3 秒ごとに同じ所から登り直す。通しで登ると、測るたびに眺めが違う)。立つ所は、形が変わっても同じ
func stay(p: Planet, n: MeshInstance3D, night: bool) -> void:
	var place := t.arg("PLACE", "ふもと"); var up := n.position.normalized(); var top := Vector3.ZERO; var r: float = n.get_meta("r")
	for step: float in [3.0, .25]:   # いちばん高い、立てる所
		var mid := n.transform.affine_inverse() * top if step < 1 else Vector3.ZERO; var half := 3.0 if step < 1 else 120.0
		for x in range(int(-half / step), int(half / step) + 1): for z in range(int(-half / step), int(half / step) + 1):
			var d := (n.transform * Vector3(mid.x + x * step, 0, mid.z + z * step)).normalized(); var h: float = p.rocks.under(d); if h > top.length(): top = d * h
	var aside := (top - n.position).slide(up); var out := aside.normalized() if aside.length() > 5 else n.basis.x; var edge := (n.position + n.basis.x * (r * 2.1 if place == "全景" else r + 14)).normalized()
	var dune: Node3D = p.wonders.filter(func(q): return q.get_meta("name") == "ナミブ砂海")[0]; await t.land(p, (dune.position + dune.basis.x * 170).normalized()); g.fauna.clear()   # 遺産のそばは降りられない所があるので、平らな所に降りてから移る
	hour(p, up, 0, -45 if night else 42, -70)
	var low := edge if place != "登る" else (top + out * (90.0 if n.get_meta("top") > 200 else 14.0)).normalized()
	var home := top if place == "頂" else low * (p.R + p.wade(low) + (32.0 if place == "全景" else 0.0)); var go := place in ["歩く", "登る"]
	var to := -out if t.arg("TO", "") == "" else n.basis * Vector3.RIGHT.rotated(Vector3.DOWN, deg_to_rad(float(t.arg("TO", "0"))))   # TO=度: 頂で向く方角。形が変わると、いちばん高い所が移って眺めも変わるので、比べる時はそろえる
	g.walker.place(p.position + home, to); await t.look(top + to * 500 - up * 100 if place == "頂" else n.position + n.basis.y * (n.get_meta("top") * .42 if place == "全景" else 40.0)); await t.secs(8); g.walker.pos = p.position + home; var since := 0.0; var from_ := home; var hand := Vector3.ZERO
	if place == "登る":   # 先に一人で登らせて、中ほどの所と、つかんでいる壁を覚える
		var w := Walker.new(); w.place(p.position + home, -out); var half := lerpf(home.length(), top.length(), .5)
		for f in 60 * 40:
			var me := w.pos - p.position; w.facing = (top - me).slide(me.normalized()).normalized(); w.step(p, Vector2.ZERO, Vector2(0, 1), false, false, 1 / 60.0)
			if w.grip and me.length() > from_.length(): from_ = w.pos - p.position; hand = w.grip
			if hand and from_.length() > half: break
		print("登り直す所: ふもとから %.1f m、頂まで %.1f m" % [from_.length() - home.length(), top.length() - from_.length()])
		home = from_; since = 9.0
	if go: t.press(KEY_W, true)
	print("READY")
	while true:
		var me := g.walker.pos - p.position; var head := me.normalized(); since += t.root.get_process_delta_time()
		if place == "登る":
			g.walker.facing = (top - me).slide(head).normalized()
			if since > 1.3: since = 0; g.walker.pos = p.position + home; g.walker.grip = hand; g.walker.grounded = true; g.walker.rise = 0
		elif place == "歩く":
			g.walker.facing = up.cross(me - n.position).slide(head).normalized()
			if me.distance_to(home) > 30: g.walker.pos = p.position + home
		else: g.walker.pos = p.position + home; g.walker.rise = 0
		await t.process_frame

func meter(n: String, sec: float, each: Callable) -> Array:
	var ms := []; var t0 := Time.get_ticks_usec(); var last := t0; var worst := 0.0; var when := 0.0
	while Time.get_ticks_usec() - t0 < sec * 1e6:
		each.call((last - t0) / 1e6); await t.process_frame
		var now := Time.get_ticks_usec(); var d := (now - last) / 1000.0; last = now
		if now - t0 < 1.5e6: continue   # 場所を移した直後は除く
		ms.append(d); if d > worst: worst = d; when = (now - t0) / 1e6
	ms.sort(); print("PERF %s: コマ数 %d / 中央 %.1f ms / 95%% %.1f ms / 33ms超 %d / 遅い上位 %s / 最長は %.2f 秒後 / 計 %d 秒" % [n, ms.size(), ms[ms.size() / 2], ms[int(ms.size() * .95)], ms.filter(func(x): return x > 33).size(), ms.slice(-5).map(func(x): return int(x)), when, sec])
	return ms
