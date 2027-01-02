extends "res://tests/manner.gd"
# 攻めない代わりのふるまい: 弱ると背を向けて離れていく
func run() -> void:
	var base := await field(); await leaving(base)

func leaving(base: Vector3) -> void:
	for k in ["巨神"]:
		title = "弱ると離れていく " + k; var f := await put(k, base, 60); f.hp = f.row[5] * .4; g.monsters._hit(f, 1); f.poise = -1e9; await secs(1); var d0 := f.pos.distance_to(here()); check(f.leaving and said("離れていく"), "怒らずに離れていく"); await secs(14)
		check(f.pos.distance_to(here()) > d0 + 15 and f.fwd.dot((here() - f.pos).normalized()) < -.8, "背を向けて遠ざかる %.0f → %.0f m" % [d0, f.pos.distance_to(here())])
