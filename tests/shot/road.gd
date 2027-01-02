extends RefCounted
# 陸の道筋 (world/whorl.gd) を、歩く目の高さで 30 秒 (210 m) ごとに見る。そのあと、鳥から見た奥地と、高い所からの全体。 ARGS='WAY=東京,富士山,武陵源;東京,遺構1' tests/shot/run.sh road 900
# WAY: 通る場所を , で、別の道を ; で区切る。UP=緯度,経度,高さ;… なら、そこの空から見下ろす
const STEP := 210.0
func run(t: ShotStage) -> void:
	await t.boot(false, true); var g := t.g; g.hud.visible = false; g.monsters.wait = 1e9; g.fauna.wait = 1e9; var p := t.planet("地球"); var afar = load("res://tests/shot/afar.gd").new(); afar.t = t; afar.g = g
	for way in t.arg("WAY", "東京,富士山,武陵源;東京,遺構1;キリマンジャロ,ナミブ砂海").uri_decode().split(";", false):
		var stops := way.split(","); var k := 0
		for i in stops.size() - 1:
			var a := at(p, stops[i]); var b := at(p, stops[i + 1]); var far := a.angle_to(b) * p.R; var s := 210.0 if i else 290.0   # 街や山のすそを出た所から
			while s < far - 60:
				var d := a.slerp(b, s / far); var side := a.cross(b).normalized(); for o: float in [0, 40, -40, 80, -80, 120, -120, 160, -160]: if p.height((d + side * o / p.R).normalized()) > p.sea + 1.5: d = (d + side * o / p.R).normalized(); break   # 水の上なら、脇の岸から
				var to := Node3D.new(); to.position = b * (p.R + maxf(p.height(b), 0)); g.hud.visible = false
				await afar.gaze(p, d, "%s-%s_%02d_%04.0fm" % [stops[0], stops[-1], k, s], to); to.free(); k += 1; s += STEP
	var line := t.arg("LINE", "").uri_decode().split(",", false)   # 緯度/経度 の並び: 曲がった道の、一点ごとに、次の次の点へ向いて見る
	for i in line.size() - 1:
		var d := at(p, line[i]); var b := at(p, line[mini(i + 2, line.size() - 1)]); var to := Node3D.new(); to.position = b * (p.R + maxf(p.height(b), 0)); await afar.gaze(p, d, "道_%02d" % i, to); to.free()
	for q in t.arg("EYE", "").uri_decode().split(";", false):   # 出発,行く先,道のり: 尾根の上のような、見せ場の一点から行く先を見る
		var v := q.split(","); var a := at(p, v[0]); var b := at(p, v[1]); var to := Node3D.new(); to.position = b * (p.R + maxf(p.height(b), 0)); await afar.gaze(p, a.slerp(b, float(v[2]) / (a.angle_to(b) * p.R)), "見せ場_%s-%s_%sm" % [v[0].replace("/", "_"), v[1].replace("/", "_"), v[2]], to); to.free()
	for q in t.arg("UP", "").split(";", false):
		var v := q.split_floats(","); var d := Planet.latlon(v[0], v[1]); if g.mode == g.Mode.WALK: await t.boarded()
		g.star.position = p.position + (d * .62 + d.cross(Vector3.UP).normalized() * .78) * g.star.position.distance_to(p.position); await t.fly_at(p, d, minf(v[2], 900)); await t.secs(4); await t.until(func(): return p.pending.is_empty() and p.done.is_empty(), 20)
		g.set_process(false); var north := Vector3.UP.slide(d).normalized(); g.cam.global_position = p.position + d * (p.R + maxf(p.height(d), 0) + v[2]); g.cam.look_at(g.cam.global_position + north - d * (.25 if v[2] < 500 else .8 if v[2] < 3000 else 40.0), north); await t.secs(1); await t.shot("空_%.0f_%.0f_%.0fm" % [v[0], v[1], v[2]]); g.set_process(true)
static func at(p: Planet, who: String) -> Vector3:   # 緯度/経度 でもよい
	if "/" in who: var q := who.split_floats("/"); return Planet.latlon(q[0], q[1])
	for n in p.wonders: if n.get_meta("name") == who: return n.position.normalized()
	for c in p.cities: if c.title == who: return c.center
	return p.ruins[int(who.right(1)) - 1].position.normalized()
