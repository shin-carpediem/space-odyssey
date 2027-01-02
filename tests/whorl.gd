extends "res://tests/base.gd"
# 渦巻きの大陸の設計図 (world/whorl.gd): 置き場所、近道、広い野が陸に載り、互いに重ならず、極が海に来る
func run() -> void:
	title = "渦"; var far := func(a: Vector3, b: Vector3) -> float: return a.angle_to(b) * Whorl.R
	for d: Vector3 in [Vector3(.3, .5, -.8).normalized(), Whorl.spot("東京"), Vector3(-.9, -.2, .1).normalized()]: var q := Whorl.polar(d); check(Whorl.dir(q.x, q.y).distance_to(d) < 1e-3, "道のりと向きは、行って戻る")
	check(Whorl.arm(Vector3.UP).z < -120 and Whorl.arm(Vector3.DOWN).z < -200, "どちらの極も、岸から離れた海 %.0f %.0f" % [Whorl.arm(Vector3.UP).z, Whorl.arm(Vector3.DOWN).z])
	var names := Whorl.PLACES.keys(); var near := []; var wet := []
	for n: String in names: var a := Whorl.arm(Whorl.spot(n)); if a.z < (60.0 if n in ["ハロン湾", "グレートバリアリーフ"] else 300.0) or absf(a.x - Whorl.PLACES[n][0]) > .01: wet.append([n, a]); print("%s %s 高さ %d 岸まで %.0f m" % [n, Whorl.latlon(Whorl.spot(n)), Whorl.HIGH[n], a.z])
	check(wet.is_empty(), "どこも陸の上で、岸から離れている %s" % [wet])
	for i in names.size(): for j in i: var m: float = far.call(Whorl.spot(names[i]), Whorl.spot(names[j])); if m < 700: near.append([names[j], names[i], roundi(m)])
	check(near.is_empty(), "見どころどうしは、重ならない %s" % [near])
	check(names.all(func(n: String) -> bool: return far.call(Whorl.spot(n), Whorl.heart()) > Whorl.CALM + 400) and Whorl.DISC > Whorl.CALM, "山の巨体の野には、何も置かない")
	for i in Whorl.BRIDGES.size():
		var e := Whorl.ends(i); var t: float = Whorl.BRIDGES[i][0]; check(absf(far.call(e[0], e[1]) - Whorl.STRAIT) < 5 and Whorl.arm(e[0].slerp(e[1], .5)).z < -100 and minf(far.call(e[0], Whorl.heart()), far.call(e[1], Whorl.heart())) > Whorl.CALM + 300, "近道 %d は内海だけを渡る %.0f m" % [i, far.call(e[0], e[1])])
	for i in Whorl.PLAINS.size():
		var d := Whorl.field(i); var a := Whorl.arm(d); var gap: float = names.map(func(n: String) -> float: return far.call(d, Whorl.spot(n))).min(); check(a.z > 400 and gap > 600, "広い野 %d: 岸まで %.0f m、見どころまで %.0f m" % [i, a.z, gap])
	check(Whorl.HIGH.keys() == names and Whorl.climate(1.332) == Vector2(.15, -1) and Whorl.climate(Whorl.PLACES["サガルマータ"][0]).x == 1 and Whorl.PLACES.keys().all(func(n: String) -> bool: return n == "サガルマータ" or Whorl.climate(Whorl.PLACES[n][0]).x < .8), "高さと気候の表。雪が残るのは、サガルマータのまわりだけ")
	var line: Array = names.map(func(n: String) -> float: return Whorl.HIGH[n]); check(range(1, line.size()).filter(func(i: int) -> bool: return line[i] < line[i - 1]).size() >= 6 and Whorl.FLOOR < Whorl.SADDLE and Whorl.SADDLE < Whorl.RIM[1] and Whorl.RIM[1] < Whorl.LIP[1], "進む先は、登りとは限らない。中心は、尾根に囲まれたくぼ地")
