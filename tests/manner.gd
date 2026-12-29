extends "res://tests/calm.gd"
# 攻めない代わりのふるまい: 歩いては立ち止まって見下ろす、大きさと足の運び。しぐさと、弱って離れていくのは manner_show.gd。星の獣と番人のふるまいは manner_star.gd
func run() -> void:
	var base := await field()
	for k in ["懸層岩", "巨神"]: await strolling(k, base)
	sizes(); await planted(base)

func put(k: String, base: Vector3, far: float) -> Monsters.Foe:
	g.monsters.clear(); await stand(base); var f := g.monsters.spawn(earth, k, (base + g.walker.facing * far).normalized() * earth.R, -g.walker.facing); f.held = 0; f.born = 9; return f

func sizes() -> void:
	title = "大きさ"; var k := Monsters.KINDS.keys(); check(k.all(func(q): return Monsters.GROW[q] >= 1.1), "どれも一回り大きい")
	var out: Array = k.slice(Monsters.HUGE); for i in out: for j in out: if Monsters.KINDS[i][4] < Monsters.KINDS[j][4]: check(Monsters.KINDS[i][4] * Monsters.GROW[i] < Monsters.KINDS[j][4] * Monsters.GROW[j], "大きさの順番は変わらない %s %s" % [i, j])
	for q in k: var f := Monsters.Foe.new(q, here(), g.walker.facing); check(f.giant() == (q not in Monsters.WARDS) and f.towering() == (q in [Monsters.BOSS, Monsters.VAST]) and is_equal_approx(f.big(), Monsters.KINDS[q][4] * Monsters.GROW[q]), "倍率を変えても、巨体かどうかは変わらない " + q); f.free()

# 歩く巨神の、地に着いている足は、地面と滑らない
func planted(base: Vector3) -> void:
	title = "足の運び"; var f := await put(Monsters.BOSS, base, 230); f.mood = 1e9; f.timer = 1e9; await secs(4); var sk: Skeleton3D = f.find_children("*", "Skeleton3D", true, false)[0]; var was := []; var slid := 0.0; var went := 0.0; var from := f.pos; var low := 1e9; var high := -1e9
	var feet := func() -> Array: return ["shin_L", "shin_R"].map(func(q): var b := sk.find_bone(q); return earth.global_transform.affine_inverse() * sk.global_transform * sk.get_bone_global_pose(b) * (sk.get_bone_global_rest(b).affine_inverse() * Vector3(-.26 if q == "shin_L" else .26, 0, 0)))
	was = feet.call()
	for i in 900:
		await frames(1); var now: Array = feet.call(); var by: Array = [0, 1].map(func(j): return (now[j] - was[j]).slide(f.pos.normalized()).length()); slid += minf(by[0], by[1]); was = now
		var sole: float = minf(now[0].length(), now[1].length()) - f.pos.length(); low = minf(low, sole); high = maxf(high, sole)
	went = f.pos.distance_to(from); check(went > 50 and slid < went * .2, "着いた足は滑らない 進み %.0f m のうち滑り %.1f m" % [went, slid]); check(low > -3 and high < 3, "足は、地から浮きも埋もれもしない %.1f〜%.1f m" % [low, high])

func strolling(k: String, base: Vector3) -> void:
	title = "歩いては立ち止まる " + k; var f := await put(k, base, 95); f.mood = 1e9; f.slam = 1e9
	g.ship.position = earth.position + f.pos + f.fwd.cross(f.pos.normalized()) * 62; var parked: Vector3 = g.ship.position - earth.position   # 置いてある船にも踏み込まない
	var walked := 0.0; var paused := 0.0; var bowed := 0.0; var near := 1e9; var by := 1e9; var step := 0.0; var was := f.pos
	for i in 60 * 60:
		await frames(1); near = minf(near, (f.pos - here()).slide(here().normalized()).length()); by = minf(by, (f.pos - parked).slide(parked.normalized()).length())
		step = maxf(step, f.pos.distance_to(was)); was = f.pos; bowed = maxf(bowed, f._bow)
		if f.stride > .8: walked += 1 / 60.0
		elif f.stride < .1: paused += 1 / 60.0
	check(walked > 15 and paused > 8, "歩き、ときどき止まる 歩き %.0f 秒 止まり %.0f 秒" % [walked, paused]); check(bowed > .04, "止まって、こちらを見下ろす %.2f" % bowed)
	check(near > f.room() - 1.5 and by > f.room() - 1.5, "人にも船にも踏み込まない 人 %.1f 船 %.1f 足もと %.1f m" % [near, by, f.room()]); check(step < .5, "跳ぶようには動かない %.2f m" % step)
	await stand(f.pos + f.fwd * 3); await secs(25); check((f.pos - here()).slide(here().normalized()).length() > f.room() * .7, "足もとに立てば、向こうが身を引く %.1f m" % (f.pos - here()).slide(here().normalized()).length())
