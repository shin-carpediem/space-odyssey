extends "res://tests/calm.gd"
# 攻めない代わりのふるまい: 歩いては立ち止まって見下ろす、大きさ。弱って離れていくのは manner_show.gd。番人のふるまいは manner_ward.gd
func run() -> void:
	var base := await field()
	for k in ["懸層岩", "巨神"]: await strolling(k, base)
	sizes()

func put(k: String, base: Vector3, far: float) -> Monsters.Foe:
	g.monsters.clear(); await stand(base); var f := g.monsters.spawn(earth, k, (base + g.walker.facing * far).normalized() * earth.R, -g.walker.facing); f.held = 0; f.born = 9; return f

func sizes() -> void:
	title = "大きさ"; var k := Monsters.KINDS.keys(); check(k.all(func(q): return Monsters.GROW[q] >= 1.1), "どれも一回り大きい")
	var out: Array = k.slice(Monsters.HUGE); for i in out: for j in out: if Monsters.KINDS[i][4] < Monsters.KINDS[j][4]: check(Monsters.KINDS[i][4] * Monsters.GROW[i] < Monsters.KINDS[j][4] * Monsters.GROW[j], "大きさの順番は変わらない %s %s" % [i, j])
	for q in k: var f := Beasts.body(q, here(), g.walker.facing); check(f.giant() == (q not in Monsters.WARDS) and f.towering() == (q in [Monsters.BOSS, Monsters.VAST]) and is_equal_approx(f.big(), Monsters.KINDS[q][4] * Monsters.GROW[q]), "倍率を変えても、巨体かどうかは変わらない " + q); f.free()

func strolling(k: String, base: Vector3) -> void:
	title = "歩いては立ち止まる " + k; var f := await put(k, base, 95); f.mood = 1e9; f.slam = 1e9
	var walked := 0.0; var paused := 0.0; var bowed := 0.0; var near := 1e9; var step := 0.0; var was := f.pos
	for i in 60 * 60:
		await frames(1); near = minf(near, (f.pos - here()).slide(here().normalized()).length())
		step = maxf(step, f.pos.distance_to(was)); was = f.pos; bowed = maxf(bowed, f._bow)
		if f.stride > .8: walked += 1 / 60.0
		elif f.stride < .1: paused += 1 / 60.0
	check(walked > 15 and paused > 8, "歩き、ときどき止まる 歩き %.0f 秒 止まり %.0f 秒" % [walked, paused]); check(bowed > .04, "止まって、こちらを見下ろす %.2f" % bowed)
	check(near > f.room() - 1.5, "人に踏み込まない 人 %.1f 足もと %.1f m" % [near, f.room()]); check(step < .5, "跳ぶようには動かない %.2f m" % step)
	await stand(f.pos + f.fwd * 3); await secs(25); check((f.pos - here()).slide(here().normalized()).length() > f.room() * .7, "足もとに立てば、向こうが身を引く %.1f m" % (f.pos - here()).slide(here().normalized()).length())
