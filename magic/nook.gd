class_name Nook
# 人がいまいる、閉じた場所 (自然遺産の中の空洞か、遺構の石室)。中だけの技 (close.gd) は、床の材も、壁や柱までの隔たりも、ここへ尋ねる
var p: Planet; var cave: Cave; var hall: Node3D; var stuff: Stuff

# pos (星の座標) が閉じた場所の中なら、その場所。外なら null
static func at(planet: Planet, pos: Vector3) -> Nook:
	if planet == null or not planet.landable or not planet.shut(pos): return null
	var n := Nook.new(); n.p = planet; n.cave = planet.cave_at(pos)
	if n.cave: n.stuff = n.cave.stuff
	else: n.hall = planet._in_hall(pos)[0]; n.stuff = Crypt.stuff
	return n

# from から way の向きへ、岩や壁に当たるまでの隔たり。far まで何もなければ far
func reach(from: Vector3, way: Vector3, far: float) -> float:
	if cave: return p.rocks.reach(from, way, far)
	var b := hall.basis.inverse(); return Crypt.reach(b * (from - hall.position), b * way, far)
func clear(from: Vector3, to: Vector3, slack := .3) -> bool: var d := to - from; var far := d.length() - slack; return far <= 0 or reach(from, d.normalized(), far) >= far

# from から to へ、柱や角をよけて行く道。eye から見えなければ、さえぎる物が切れる所を横と上へ探し、その脇を一度だけ回る:
# [回る所, さえぎる物の縁]。縁は eye から必ず見え、回る所からは to が見える。eye から見えているか、回れなければ空
func around(from: Vector3, to: Vector3, eye: Vector3) -> Array:
	if clear(eye, to): return []
	var d := (to - eye).normalized(); var x := d.cross(eye.normalized()).normalized(); var y := x.cross(d); var all := eye.distance_to(to); var edge := {}
	for k in 15: for a: float in [0.0, PI, PI / 4, PI * .75, PI / 2]:
		var way := d.rotated((x * cos(a) + y * sin(a)).cross(d).normalized(), -k * .05); var far := reach(eye, way, all)
		if not edge.has(a) or far < lerpf(eye.distance_to(edge[a]), all, .4): edge[a] = eye + way * far; continue   # まだ、さえぎる物の面の上。奥の壁まで大きく跳んだら、そこが縁
		var q := eye + way * lerpf(eye.distance_to(edge[a]), all, .3); if clear(from, q) and clear(q, to, 1.5): return [q, edge[a]]   # to のすぐ手前の小さな結晶は、水がよける
	return []
