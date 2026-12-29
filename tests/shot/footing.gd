extends "res://tests/shot/polish.gd"
# 自然遺産へ船で近づくあいだと、上を歩くあいだのコマ時間を、昼と夜に測る。立つ面のない前の版でも動く。
# UNCAP=1 PHONE=1 ARGS='TOUCH=1' tests/shot/run.sh footing 200      STAY=サガルマータ&PLACE=頂&H=夜 なら、そこに留まりつづける (版を交互に比べる道具のため)
const WHO := "サガルマータ,レッドウッド,武陵源,ロス・グラシアレス"

func run(stage: ShotStage) -> void:
	t = stage; await t.boot(false, true); g = t.g; g.monsters.wait = 1e9; g.fauna.wait = 1e9; g.hud.help = false
	var p := t.planet("地球"); var all := []; var hold := t.arg("STAY", "")
	if hold != "": await stay(p, p.wonders.filter(func(q): return q.get_meta("name") == hold)[0], t.arg("H", "昼") == "夜"); return
	g.set_process(false)   # 下見: 描画の支度は、はじめの一度だけ何秒もかかるので、先に済ませる
	for who: String in t.arg("AT", WHO).split(","):
		var n: Node3D = p.wonders.filter(func(q): return q.get_meta("name") == who)[0]; var up := n.position.normalized()
		for q in [[1900, 330], [1000, 320], [160, 300]]:
			for el in [42, -45]: hour(p, up, 0, el, -70); var at: Vector3 = n.position + n.basis.x * q[0] + up * q[1]; await frame("", p, at, (n.position - at).normalized(), up, q[1])
	g.set_process(true)
	for who: String in t.arg("AT", WHO).split(","):
		var n: Node3D = p.wonders.filter(func(q): return q.get_meta("name") == who)[0]; var up := n.position.normalized(); var side := n.basis.x; var night := all.size() & 1 == 1
		hour(p, up, 0, -45 if night else 42, -70)
		var a := (n.position + side * 1900).normalized() * (n.position.length() + 330); var b := n.position + side * 160 + up * 300
		g.ship.speed = 0; g.ship.vel = Vector3.ZERO
		all.append(await meter("%s %s 近づく" % [who, "夜" if night else "昼"], 9, func(s: float): g.ship.position = p.position + a.lerp(b, clampf((s - 2) / 5, 0, 1)); g.ship.basis = Basis.looking_at((n.position - g.ship.position + p.position).normalized(), up); g.ship.vel = Vector3.ZERO; g.ship.speed = 0))
	for who: String in t.arg("LAND", "ウルル,グランドキャニオン,ナミブ砂海").split(","):   # 近づいて、すぐ降りる
		var n: Node3D = p.wonders.filter(func(q): return q.get_meta("name") == who)[0]; var up := n.position.normalized(); var far := (n.position + n.basis.x * 1900).normalized() * (n.position.length() + 330)
		g.ship.position = p.position + far; g.ship.vel = Vector3.ZERO; g.ship.speed = 0; hour(p, up, 0, 42, -70); await t.frames(3)
		var f := [false]
		await meter("%s すぐ降りる" % who, 9, func(s: float):
			if s < 2.2: g.ship.position = p.position + far.lerp(n.position + up * 65, clampf((s - 1.6) / .6, 0, 1)); g.ship.vel = Vector3.ZERO; g.ship.speed = 0
			elif not f[0]: f[0] = true; g._land())
		print("PERF %s 降りられたか %s / 計 1 秒" % [who, g.mode == g.Mode.WALK]); if g.mode == g.Mode.WALK: await t.boarded(); await t.secs(1)
	var dune: Node3D = p.wonders.filter(func(q): return q.get_meta("name") == "ナミブ砂海")[0]   # どちらの版でも歩ける、平らな一つ
	await t.land(p, (dune.position + dune.basis.x * 170).normalized())
	for night in [false, true]:
		hour(p, dune.position.normalized(), 0, -45 if night else 42, -70); await t.stand(dune.position + dune.basis.x * 120); await t.look(dune.position + dune.basis.y * 20); t.press(KEY_W, true)
		await meter("歩いて登る %s" % ("夜" if night else "昼"), 12, func(_s): pass); t.press(KEY_W, false)

# PLACE=ふもと / 頂 (立っているだけ)、歩く (ふもとを横へ)、登る (頂へ登りつづけ、着いたら下から。登れない前の版では、ふもとを歩く)
func stay(p: Planet, n: MeshInstance3D, night: bool) -> void:
	var place := t.arg("PLACE", "ふもと"); var tri := n.mesh.generate_triangle_mesh(); var tip := Vector3(0, -1e9, 0); var up := n.position.normalized(); var climbs: bool = p.get("rocks") != null
	for step: float in [3.0, .25]:
		var mid := tip if step < 1 else Vector3.ZERO; var half := 3.0 if step < 1 else 120.0
		for x in range(int(-half / step), int(half / step) + 1): for z in range(int(-half / step), int(half / step) + 1):
			var hit := tri.intersect_ray(Vector3(mid.x + x * step, 400, mid.z + z * step), Vector3.DOWN); if not hit.is_empty() and hit.position.y > tip.y: tip = hit.position
	if place == "登る" and not climbs: place = "歩く"
	if not climbs: n.set_meta("wall", 0)   # 前の版の、見えない壁
	var out := (n.basis * Vector3(tip.x, 0, tip.z)).normalized() if Vector2(tip.x, tip.z).length() > 5 else n.basis.x; var top := n.transform * tip; var edge := (n.position + n.basis.x * (n.mesh.get_aabb().end.x + 6)).normalized()
	await t.land(p, (n.position + n.basis.x * 260).normalized()); g.fauna.clear(); hour(p, up, 0, -45 if night else 42, -70)
	var low := edge if place != "登る" else (top + out * (90.0 if n.get_meta("top") > 200 else 14.0)).normalized()
	var home := top if place == "頂" else low * (p.R + p.wade(low)); var go := place in ["歩く", "登る"]
	g.walker.place(p.position + home, -out); await t.look(n.position + n.basis.y * (40 if place != "頂" else 0) + (Vector3.ZERO if place != "頂" else -out * 500)); await t.secs(8); g.walker.pos = p.position + home; var since := 0
	if go: t.press(KEY_W, true)
	print("READY")
	while true:
		var me := g.walker.pos - p.position; var head := me.normalized(); since += 1
		if place == "登る":
			g.walker.facing = (top - me).slide(head).normalized()
			if head.angle_to(top.normalized()) * p.R < 1.5: g.walker.pos = p.position + home
		elif place == "歩く":
			g.walker.facing = up.cross(me - n.position).slide(head).normalized()
			if me.distance_to(home) > 30: g.walker.pos = p.position + home
		else: g.walker.pos = p.position + home; g.walker.rise = 0; if not climbs and place == "頂": g.walker.grounded = false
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
