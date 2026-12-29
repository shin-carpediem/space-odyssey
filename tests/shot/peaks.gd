extends "res://tests/shot/polish.gd"
# 名のある火山・高峰・一枚岩を、同じ日ざしと決まったカメラ (中腹の高さ・高さ400m) から撮り、始まりの街から見た富士山も撮る。形を変えたとき、同じ画で見比べるために。 ARGS='QUICK=1' tests/shot/run.sh peaks 400
const WHO := ["富士山", "キリマンジャロ", "ハワイの火山", "カムチャツカの火山群", "トンガリロ", "テイデ", "エトナ山", "サンガイ", "ガラパゴス諸島", "ケニア山", "サガルマータ", "デナリ", "アコンカグア", "アオラキ", "ユングフラウ", "ナンダ・デヴィ", "ウルル", "ヨセミテ", "シュガーローフ"]

func run(stage: ShotStage) -> void:
	t = stage; await t.boot(false, false); g = t.g; g.hud.visible = false; g.monsters.wait = 1e9; g.fauna.wait = 1e9
	only = t.arg("ONLY", "").split(",", false); g.set_process(false); g.ship.visible = false; g.ship.pit.visible = false
	var p := t.planet("地球"); var fuji: Node3D = p.wonders.filter(func(n): return n.get_meta("name") == "富士山")[0]; var c: City = p.cities[0]
	var to := (fuji.position - c.center * fuji.position.dot(c.center)).normalized(); print("PERF 街の中心から富士山まで %.0f m、街の半径 %.0f m / 計 1 秒" % [fuji.position.distance_to(c.center * (p.R + c.h)), c.radius])
	hour(p, c.center, 0, 38, 70)
	for q in [["街の中", 0.0, 30.0], ["街の外れ", .97, 1.75]]:   # [名前, 中心からの割合, 高さ]
		var d: Vector3 = (c.center + to * c.radius * q[1] / p.R).normalized() if q[1] > 0 else c.at(0, Themes.CELL * 1.5).origin.normalized(); var at: Vector3 = d * (p.R + p.ground(d) + q[2])
		await frame("富士山_" + q[0], p, at, (fuji.position + fuji.basis.y * 55 - at).normalized(), d, q[2], 55)
	for who: String in WHO:
		var n: Node3D = p.wonders.filter(func(w): return w.get_meta("name") == who)[0]; var up := n.position.normalized(); var low: bool = n.get_meta("top") < 100; var turn := 5.3 if low else 2.2; var side := up.cross(Vector3.UP).normalized().rotated(up, turn)
		hour(p, up, rad_to_deg(turn), 34, 62)
		for v in [["中腹", 190 if low else 260, 55 if low else 80, .42], ["400m", 420 if low else 620, 400, .3]]:   # [名前, 中心からの距離, 高さ, 見る高さの割合]
			var d: Vector3 = (n.position + side * v[1]).normalized(); var at: Vector3 = d * maxf(p.R + p.ground(d) + 12, n.position.length() + v[2]); await frame("%s_%s" % [who, v[0]], p, at, (n.position + up * n.get_meta("top") * v[3] - at).normalized(), d, v[2], 60)
