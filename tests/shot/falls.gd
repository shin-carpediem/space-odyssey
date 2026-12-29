extends "res://tests/shot/polish.gd"
# 地球の滝。同じカメラで、遠く・岸・真下・真上を、昼と夕と夜に。 ARGS='SET=falls&QUICK=1' tests/shot/run.sh falls   (AT=ナイアガラの滝 で滝を選ぶ。ALL=1 なら五つすべてか、AT に並べたものを。WHEN=昼,夜 VIEW=岸,真上,川 で時刻と場所を選ぶ)
func earth() -> void:
	var p := t.planet("地球"); var all := p.wonders.filter(func(n): return Wonders.SITES.any(func(s): return s[0] == n.get_meta("name") and s[3] == "滝"))
	if t.arg("ALL") != "":
		for n in all.filter(func(q): return t.arg("AT") == "" or q.get_meta("name") in t.arg("AT").split(",")): for h in t.arg("WHEN", "昼").split(","): for v in t.arg("VIEW", "遠く,岸").split(","): await one(p, n, n.get_meta("name") + h + v, v, h)
		return
	var n: Node3D = all.filter(func(q): return q.get_meta("name") == t.arg("AT", "グトルフォス"))[0]
	for h in ["昼", "夕", "夜"]: for v in ["遠く", "岸", "真下", "真上"]: await one(p, n, h + v, v, h)

func one(p: Planet, n: Node3D, title: String, v: String, h: String) -> void:
	if not only.is_empty() and not Array(only).any(func(o): return title.contains(o)): return
	var up := n.basis.y; var sun: Array = {"昼": [50, 40], "夕": [9, 60], "夜": [-40, 40]}[h]; var f := n.basis.z.rotated(up, deg_to_rad(sun[1]))
	g.star.position = p.position + (f * cos(deg_to_rad(sun[0])) + up * sin(deg_to_rad(sun[0]))) * 60000; relight(p)
	var form := Falls.of(n.get_meta("name")); var brow := form.front(); var tall := form.lip
	var at: Array = {"遠く": [Vector3(-70, 45, 270), Vector3(0, 22, 0)], "岸": [Vector3(26, 2.2, 100), Vector3(-4, 16, 22)], "真下": [Vector3(4, 1.8, brow + 22), Vector3(0, tall * .83, brow + 2)], "真上": [Vector3(30, 150, 120), Vector3(0, 10, 35)], "空": [Vector3(-230, 240 + tall, 380), Vector3(0, tall * .5, -90)], "扉": [Vector3.ZERO, Vector3.ZERO], "街": [Vector3.ZERO, Vector3.ZERO], "川": [Vector3(70, 90, -200), Vector3(10, tall, -50)], "後ろ": [Vector3(130, tall + 40, -430), Vector3(0, tall, 0)]}[v]
	var d: Vector3 = (n.transform * Vector3(at[0].x, 0, at[0].z)).normalized(); if v in ["扉", "街"]: at = [Vector3(0, 1.75, 0), Vector3(0, tall * .5, 0)]; d = _stand(p, n, v)
	var eye: Vector3 = d * (p.R + p.ground(d) + at[0].y)
	await frame(title, p, eye, (n.position + n.basis * at[1] - eye).normalized(), up, at[0].y)

# いちばん近い扉の前か、街の外れで、滝にいちばん近い所
func _stand(p: Planet, n: Node3D, v: String) -> Vector3:
	var gap := func(q: Vector3) -> float: return q.distance_to(n.position)
	if v == "扉": var door: Node3D = p.doors.reduce(func(a, b): return a if gap.call(a.position) < gap.call(b.position) else b); return (door.position + door.basis.z * 5).normalized()
	var c = p.cities.reduce(func(a, b): return a if gap.call(a.center * p.R) - a.radius < gap.call(b.center * p.R) - b.radius else b); var o: Vector3 = c.center * p.R
	return (o + (n.position - o).normalized() * c.radius).normalized()
