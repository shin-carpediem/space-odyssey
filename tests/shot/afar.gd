extends RefCounted
# 野に無作為に立ち、ぐるりと見回す。遠くに気になるものが見えるかを数えるため。 ARGS='ON=地球&N=10' tests/shot/run.sh afar 600   SKIP=5 なら6か所目から。場所はいつも同じ
# 一か所に四枚 (北から右回り)。巨体は出さない (たまにしか出ないので、当てにできない)。AT=緯度,経度;… なら、その所だけ
var t: ShotStage; var g: Game

func run(stage: ShotStage) -> void:
	t = stage; await t.boot(false, true); g = t.g; g.hud.visible = false; g.monsters.wait = 1e9
	if t.arg("GLIMPSE") != "":   # GLIMPSE=富士山,... 名所を、鳥の背の高さ (60 m) と野に立つ目から、遠く (FAR、書かなければ 700,1500 m) から見る
		for who in t.arg("GLIMPSE").uri_decode().split(","):
			var p := t.planet("地球"); var w: Node3D = p.wonders.filter(func(q): return q.get_meta("name") == who)[0]; var goal := w.position.normalized(); var side := goal.cross(Vector3(.3, .8, .5)).normalized()
			for far in t.arg("FAR", "700,1500").split_floats(","):
				var d := goal
				for k in 48:   # 陸で、名所とのあいだに山も街もない所
					d = (goal + side.rotated(goal, k * TAU / 48) * far / p.R).normalized(); var eye := d * (p.R + p.ground(d) + 60); var top := w.position + goal * 40
					if p.height(d) > p.sea + 3 and range(1, 30).all(func(i: int) -> bool: var q := eye.lerp(top, i / 30.0); return q.length() > p.R + p.ground(q.normalized()) and not p.in_city(q.normalized(), 40)): break
				await gaze(p, d, "%s_%04.0f_地" % [who, far], w)
				g.set_process(false); var up := d; g.cam.global_position = p.position + d * (p.R + p.ground(d) + 60); g.cam.look_at(p.position + w.position + goal * 120, up); await t.secs(.5); await t.shot("%s_%04.0f_空" % [who, far])
				if who == "イエローストーン": RenderingServer.global_shader_parameter_set("game_time", 18.0); await t.secs(.3); await t.shot("%s_%04.0f_空_噴" % [who, far])   # 湯気が高く上がった時
				g.set_process(true)
		return
	for n in t.arg("ON", "地球").split(","):
		var p := t.planet(n); var spots := wild(p, int(t.arg("N", "2")))
		if t.arg("AT") != "": spots.assign(Array(t.arg("AT").uri_decode().split(";")).map(func(q: String) -> Vector3: var at := q.split_floats(","); return Planet.latlon(at[0], at[1])))
		if t.arg("TO") != "":   # 名所 TO へ向かう道すがら: 一つ目の場所から見て、残りが 300m、130m の所。どれも名所の空を向く
			var w: Node3D = p.wonders.filter(func(q): return q.get_meta("name") == t.arg("TO"))[0]; var goal := w.position.normalized(); var from: Vector3 = spots[int(t.arg("SKIP", "0"))]; var far := from.angle_to(goal) * p.R
			for m in [far, 300.0, 130.0]:
				var d := goal.slerp(from, m / far)
				for k in 24: var e := d.rotated(goal, k * TAU / 24); if p.height(e) > p.sea + 3 and not p.in_city(e, 20): d = e; break   # 水と街の外
				await gaze(p, d, "%s_%04.0f" % [t.arg("TO"), m], w)
			continue
		for i in range(int(t.arg("SKIP", "0")), spots.size()): await gaze(p, spots[i], "%s%02d" % [n, i + 1])

# 街、遺構、水を除いた、星じゅうの無作為な場所
static func wild(p: Planet, n: int) -> Array[Vector3]:
	var rng := RandomNumberGenerator.new(); rng.seed = 20261231 + p.body.index; var out: Array[Vector3] = []
	while out.size() < n:
		var d := Vector3(rng.randfn(), rng.randfn(), rng.randfn()).normalized(); var h := p.height(d)
		if h > p.sea + 2 and not p.in_city(d, 150) and not p.ruin_near(d * (p.R + h), 150): out.append(d)
	return out

func gaze(p: Planet, d: Vector3, n: String, to: Node3D = null) -> void:
	if g.mode == g.Mode.WALK: await t.boarded()
	var side := d.cross(Vector3(.3, .8, .5)).normalized(); if to: side = -(to.position.normalized() - d).slide(d).normalized().rotated(d, .5)   # 名所を見る時は、日を斜め後ろに
	g.star.position = p.position + (d * float(t.arg("SUN", ".62")) + side * .78).normalized() * g.star.position.distance_to(p.position)   # 日は、いつも高さ 38 度
	await t.land(p, d); await t.stand(d * p.R); await t.secs(2)
	await t.until(func(): return p.pending.is_empty() and p.done.is_empty(), 20); await t.secs(3); await t.stand(d * p.R)
	var ll := "緯度 %.0f 経度 %.0f" % [rad_to_deg(asin(d.y)), rad_to_deg(atan2(-d.z, d.x))]; print("AFAR %s %s 半径 %.0f 高さ %.0f / %s / 計 0 秒" % [n, ll, p.R, p.height(d) - maxf(p.sea, 0), " / ".join(near(p, d))])
	if to: await t.look(to.position + to.position.normalized() * minf(260, d.distance_to(to.position.normalized()) * p.R * .5)); await t.secs(.5); await t.shot(n); return
	var north := Vector3.UP.slide(d).normalized()
	for i in 4: g.walker.facing = north.rotated(d, -i * PI / 2); g.walker.pitch = .10; await t.secs(.4); await t.shot("%s_%d" % [n, i])

# いちばん近い自然遺産か異物、街、遺構の、[距離 m, 頂が地形に隠れず見えるか, 見かけの高さ 度]
func near(p: Planet, d: Vector3) -> Array:
	var eye := d * (p.R + p.ground(d) + Walker.EYE); var all := []
	for w in p.wonders: all.append([w.get_meta("name"), w.position, float(w.get_meta("top"))])
	for c in p.cities: all.append(["街", c.origin(), 60.0])
	for r in p.ruins: all.append(["遺構", r.position, 45.0])
	var got := []; all.sort_custom(func(a, b): return a[1].distance_to(eye) < b[1].distance_to(eye))
	for a in all.slice(0, 5):
		var top: Vector3 = a[1] + a[1].normalized() * a[2]; var clear := true
		for i in range(1, 40): var q := eye.lerp(top, i / 41.0); if q.length() < p.R + p.ground(q.normalized()): clear = false; break
		got.append("%s %.0fm %s %.1f度" % [a[0], a[1].distance_to(eye), "見える" if clear else "隠れる", rad_to_deg(a[2] / a[1].distance_to(eye))])
	return got
