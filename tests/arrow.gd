extends "res://tests/play.gd"
# 道筋のどこで、9 m 先が見えないか。大歯車の北の床の形
func run() -> void:
	await boot(); var p := planet("地球"); var c: Cave = p.caves.filter(func(q): return q.song == "gears")[0]; p.works.make(true); var inv := c.node.transform.affine_inverse(); var far := 0.0; for i in c.path.size() - 1: far += c._at(i).distance_to(c._at(i + 1))
	var s := 3.0
	while s < far - 1:
		var at := c.along(s); var to := c.along(s + 9); var gap := p.rocks.reach(at, at.direction_to(to), at.distance_to(to)); var skew := rad_to_deg((to - at).angle_to(c.along(s + 4) - at))
		if gap < at.distance_to(to) - .5 or c.into(to) < c.into(at) - 1 or skew > 30: print("%.1f " % s, (inv * at).snappedf(.1), " → ", (inv * to).snappedf(.1), " 当たる %.1f 角 %.0f 奥 %.1f %.1f" % [gap, skew, c.into(at), c.into(to)])
		s += 1.5
	for z in range(-22, 48, 1):
		var row := []
		for x in range(-18, 32): var q := c.node.transform * Vector3(x, -18.6, z); row.append("%3d" % roundi((inv * (q.normalized() * p.rocks.under(q.normalized(), q.length()))).y))
		print("%4d " % z, "".join(row))
