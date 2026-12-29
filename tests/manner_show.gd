extends "res://tests/manner.gd"
# 攻めない代わりのふるまい: だれにも向けない静かなしぐさ、弱ると背を向けて離れていく
func run() -> void:
	var base := await field(); await gestures(base); await leaving(base)

func gestures(base: Vector3) -> void:
	for k in Gesture.LENGTH.keys().map(func(q): return Monsters.KINDS.keys().filter(func(n): return Monsters.KINDS[n][1] == q)[0]):
		title = "静かなしぐさ " + k; var f := await put(k, base, 600 if k == Monsters.VAST else 90); f.rise = 0; var n0 := f.get_child_count(); f.mood = 0; await secs(1)
		check(f.get_child_count() > n0 and f.mood > 10, "ときどき、光が体からもれる"); await still(9); calm("しぐさのあいだも"); eq(f.get_child_count(), n0, "しぐさが済めば、何も残らない")

func leaving(base: Vector3) -> void:
	for k in ["懸層岩", "巨神", "氷星嵐"]:
		title = "弱ると離れていく " + k; var f := await put(k, base, 60); f.shy = false; f.hp = f.row[5] * .4; g.monsters._hit(f, 1); f.poise = -1e9; await secs(1); var d0 := f.pos.distance_to(here()); check(f.leaving and said("離れていく"), "怒らずに離れていく"); await secs(14)
		check(f.pos.distance_to(here()) > d0 + 15 and f.fwd.dot((here() - f.pos).normalized()) < -.8, "背を向けて遠ざかる %.0f → %.0f m" % [d0, f.pos.distance_to(here())])
