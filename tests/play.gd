extends "res://tests/base.gd"
# 実際のゲーム画面(main.tscn)をキー入力で動かすテストの土台。--fixed-fps 60 で実時間より速く進む
var g: Game

# aboard: 東京のすぐ外から始まるので、鳥に乗って、高い空へ上がったところまで進めておく
func boot(saving := false, aboard := true) -> void:
	if g: g.free()
	Intro.shows = false   # 登場の場面は、intro.gd だけで試す
	Heavens.weather = false   # 天気は時刻で変わるので、テストでは晴れに固定
	g = load("res://main.tscn").instantiate()
	g.progress.save_enabled = saving
	root.add_child(g)
	g.monsters.wait = 1e9   # 敵は、試すテストが自分で起こす
	await frames(3); g._eased = true   # 始まりに鳥を待たせるのは、ride.gd だけで試す
	if aboard: await boarded(); await fly_at(planet("地球"), Vector3(.3, .5, .8), 900)

func frames(n: int) -> void:
	for i in n: await process_frame

func secs(s: float) -> void: await frames(int(s * 60))

# 裏の糸の仕事 (地面や、初めて描く物の支度) がそろうまで進める。混んだ機械ではコマだけが先に進むので、コマの数でなく、実際の秒で待つ
func built(cond: Callable, sec := 60.0) -> bool:
	var late := Time.get_ticks_msec() + int(sec * 1000)
	while Time.get_ticks_msec() < late:
		if cond.call(): return true
		OS.delay_msec(1); await process_frame
	return cond.call()

# 条件が成り立つまで、ゲームの中の sec 秒だけ進める。裏の糸の仕事を待つ時は built
func until(cond: Callable, sec := 20.0) -> bool:
	for i in int(sec * 60):
		if cond.call(): return true
		if i % 10 == 0: OS.delay_msec(1)
		await process_frame
	return false

func press(k: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = k; e.pressed = down
	Input.parse_input_event(e)
	Input.flush_buffered_events()

func tap(k: Key) -> void:
	press(k, true)
	await frames(1)
	press(k, false)
	await frames(1)

func hold(keys: Array, sec: float) -> void:
	for k in keys: press(k, true)
	await secs(sec)
	for k in keys: press(k, false)
	await frames(1)

# --- 場面づくり ---
# まわりの細かい地面と草木が、ひととおり並び終わるまで待つ。作りかけが無いコマが続けば、終わり
func settled(p: Planet) -> void:
	var calm := 0; var late := Time.get_ticks_msec() + 60000   # 地面は裏の糸が作るので、早回しのゲームの中のコマの数でなく、実際の時間で待つ
	var at: Vector3 = g.bird.position - p.position   # 鳥は止まらない。待つ長さは計算機の速さで変わるので、留めないと、遅い所では試す場所から何百 m も離れる
	while calm < 40 and Time.get_ticks_msec() < late:
		OS.delay_msec(1); await process_frame; calm = calm + 1 if p.pending.is_empty() and p.done.is_empty() else 0
		if g.mode == g.Mode.FLY: g.bird.position = p.position + at

func planet(n: String) -> Planet:
	for p in g.planets: if p.body.name == n: return p
	return remade(n)

# いまはゲームに出てこない星を、いまの記録のとおりに作って、宇宙の元の所に置く
# ponytail: ほかの星の街や地形は、地球へ移すか消すまでのあいだ、こわれていないことをここで見る
func remade(n: String) -> Planet:
	var all := Galaxy.bodies(); var b: Body = all[all.find_custom(func(q): return q.name == n)]; var home := g.planets[0]; var p := Planet.new()
	g.fauna.clear(); g.monsters.clear(); g.ahead = null
	g.world.add_child(p); p.setup(b, 1, g.progress.scars); p.position = home.position + b.pos - home.body.pos
	var i := g.planets.find_custom(func(q): return q.body.name == n); if i < 0: g.planets.append(p); return p
	var old := g.planets[i]; g.planets[i] = p; if g.near == old: g.near = p
	g.world.remove_child(old); old.free(); return p   # 先に木から外す。裏の糸が地形を作っている最中の星は、free が断られて残る。外す時に、それを待つ (planet.gd の _exit_tree)

# 天体 p の dir 方向、地表から alt の高さに、乗っている鳥を置く
func fly_at(p: Planet, dir: Vector3, alt: float, down := false) -> void:
	var up := dir.normalized()
	var side := up.cross(Vector3(.3, .8, .5)).normalized()
	g.bird.position = p.position + up * (p.R + (p.ground(up) if p.landable else 0.0) + alt); g.bird.stop()
	g.bird.basis = Basis.looking_at(-up, side) if down else Basis.looking_at(side, up)
	await frames(2)

func land(p: Planet, dir: Vector3) -> void:
	await fly_at(p, dir, 30)
	await tap(KEY_F)
	check(await until(func(): return g.mode == g.Mode.WALK, 10), "降りられる")

# 鳥の背に乗る。呼べない所 (張り出しの下など) でも、場面づくりのために乗せる
func boarded() -> void:
	g.call_bird()
	if g.mode == g.Mode.WALK: g.bird.carry(g.near, g.walker.pos - g.near.position, g.walker.facing); g.mode = g.Mode.FLY
	await frames(1)

# 惑星ローカルの位置へ歩行者を移す
func stand(pos: Vector3) -> void:
	var dir := pos.normalized()
	g.walker.pos = g.near.position + dir * (g.near.R + g.near.ground(dir))
	g.walker.vel = Vector3.ZERO; g.walker.rise = 0.0; g.walker.grounded = true
	await frames(1)

# 惑星ローカルの点へ視線を向ける
func look(pos: Vector3) -> void:
	var me: Vector3 = g.walker.pos - g.near.position
	var up := me.normalized()
	var to := pos - me - up * g.walker.tall
	g.walker.facing = to.slide(up).normalized()
	g.walker.pitch = clampf(asin(to.normalized().dot(up)), -1.4, 1.4)
	await frames(1)

func said(t: String) -> bool:
	return g.hud.msgs.any(func(m): return m[0].contains(t))

# 平らで乾いた街の外の場所
func meadow(p: Planet, from: Vector3) -> Vector3:
	var dir := from.normalized(); var ok := func(d: Vector3, flat: float) -> bool: return p.height(d) > p.sea + 8 and p.normal_at(d).dot(d) > flat and not p.in_city(d, 200)
	for i in 500:   # まず近くをさまよって探す(試験の立ち位置はこの結果に合わせてある)
		if ok.call(dir, .985): return dir
		dir = (dir + Vector3(sin(i * 1.7), cos(i * 2.3), sin(i * 3.1)) * .03).normalized()
	dir = from.normalized(); var u := dir.cross(Vector3(.3, .8, .5)).normalized(); var v := dir.cross(u)
	for flat in [.985, .95]:   # 見つからなければ渦を巻いて広げる。起伏の激しい星では、ゆるい斜面でもよしとする
		for i in 3000:
			var a := i * 2.39996; var d := (dir + (u * cos(a) + v * sin(a)) * 1.2 * sqrt(i / 3000.0)).normalized()
			if ok.call(d, flat): return d
	check(false, "平地がない"); return dir

func ocean(p: Planet) -> Vector3: return Planet.latlon(-16, -148)
