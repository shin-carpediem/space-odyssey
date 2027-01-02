extends "res://tests/base.gd"
# 渦巻きの大陸の設計図 (world/whorl.gd): 置き場所、近道、広い野が陸に載り、互いに重ならず、極が海に来る
func run() -> void:
	title = "渦"; var far := func(a: Vector3, b: Vector3) -> float: return a.angle_to(b) * Whorl.R
	for d: Vector3 in [Vector3(.3, .5, -.8).normalized(), Whorl.spot("東京"), Vector3(-.9, -.2, .1).normalized()]: var q := Whorl.polar(d); check(Whorl.dir(q.x, q.y).distance_to(d) < 1e-3, "道のりと向きは、行って戻る")
	check(Whorl.arm(Vector3.UP).z < -120 and Whorl.arm(Vector3.DOWN).z < -200, "どちらの極も、岸から離れた海 %.0f %.0f" % [Whorl.arm(Vector3.UP).z, Whorl.arm(Vector3.DOWN).z])
	var names := Whorl.PLACES.keys(); var near := []; var wet := []
	for n: String in names: var a := Whorl.arm(Whorl.spot(n)); if a.z < (60.0 if n in ["ハロン湾", "グレートバリアリーフ"] else 300.0) or absf(a.x - Whorl.PLACES[n][0]) > .01: wet.append([n, a]); print("%s %s %d 段目 岸まで %.0f m" % [n, Whorl.latlon(Whorl.spot(n)), Whorl.step(a.x) + 1, a.z])
	check(wet.is_empty(), "どこも陸の上で、岸から離れている %s" % [wet])
	for i in names.size(): for j in i: var m: float = far.call(Whorl.spot(names[i]), Whorl.spot(names[j])); if m < 700: near.append([names[j], names[i], roundi(m)])
	check(near.is_empty(), "見どころどうしは、重ならない %s" % [near])
	check(names.all(func(n: String) -> bool: return far.call(Whorl.spot(n), Whorl.heart()) > Whorl.CALM + 400) and Whorl.DISC > Whorl.CALM, "山の巨体の野には、何も置かない")
	for i in Whorl.BRIDGES.size():
		var e := Whorl.ends(i); var t: float = Whorl.BRIDGES[i][0]; check(absf(far.call(e[0], e[1]) - Whorl.STRAIT) < 5 and Whorl.arm(e[0].slerp(e[1], .5)).z < -100 and minf(far.call(e[0], Whorl.heart()), far.call(e[1], Whorl.heart())) > Whorl.CALM + 300, "近道 %d は内海だけを渡る %.0f m、%d → %d 段目" % [i, far.call(e[0], e[1]), Whorl.step(t) + 1, Whorl.step(t - 1) + 1])
	for i in Whorl.PLAINS.size():
		var d := Whorl.at(Whorl.PLAINS[i][0], Whorl.PLAINS[i][1]); var a := Whorl.arm(d); var edge: float = Whorl.EDGES.map(func(x: float) -> float: return absf(x - a.x) * TAU * sin(Whorl.polar(d).x / Whorl.R) * Whorl.R).min(); var gap: float = names.map(func(n: String) -> float: return far.call(d, Whorl.spot(n))).min()
		check(Whorl.step(a.x) == i + 1 and a.z > 400 and edge > 400 and gap > 600, "広い野 %d: %d 段目、岸まで %.0f m、段の境まで %.0f m、見どころまで %.0f m" % [i, Whorl.step(a.x) + 1, a.z, edge, gap])
	check(range(Whorl.EDGES.size()).all(func(i: int) -> bool: return Whorl.SLOPES.filter(func(s: Array) -> bool: return s[0] == Whorl.EDGES[i]).size() == 2), "どの段にも、坂が二つ"); check(Whorl.climate(1.332) == Vector2(.15, -1) and Whorl.climate(.56).x > .85, "気候の表")
