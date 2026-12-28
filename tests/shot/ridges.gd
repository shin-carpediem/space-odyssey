extends "res://tests/shot/polish.gd"
# 地球の山なみを、昼・夕・夜の決まった山で、ふもと・中腹・高さ400m・高い空の決まったカメラから撮る。山の形を変えたとき、同じ画で見比べるために。 ARGS='QUICK=1' tests/shot/run.sh ridges
# [名前, 頂の緯度, 経度, 向き (度。東から北へ), ふもとのカメラの高さ, 中腹のカメラの高さ]
const PEAKS := [["昼", 19.8, 101.5, 45, 85, 165], ["昼2", 5.5, 22.4, 0, 165, 200], ["夕", 9.6, -9.8, 90, 95, 160], ["夜", 50.2, -104.0, 270, 145, 235],
	["北", 67.1, 119.2, 45, 80, 85], ["砂漠", 31.4, 13.4, 45, 85, 134], ["西", 39.8, -6.3, 90, 90, 136]]

func run(stage: ShotStage) -> void:
	t = stage; await t.boot(false, false); g = t.g; g.hud.visible = false; g.monsters.wait = 1e9; g.fauna.wait = 1e9
	only = t.arg("ONLY", "").split(",", false); g.set_process(false); g.ship.visible = false; g.ship.pit.visible = false
	var p := t.planet("地球")
	for q in PEAKS.filter(func(x): return t.arg("PEAK", "") in ["", x[0]]):
		var top := Planet.latlon(q[1], q[2]); var east := top.cross(Vector3.UP).normalized(); var side := east.rotated(top, deg_to_rad(q[3]))
		for c in [["ふもと", 320, q[4], 170], ["中腹", 150, q[5], 200], ["400m", 950, 400, 110], ["高空", 1500, 950, 60]]:   # [名前, 頂からの距離, 高さ, 見る高さ]
			var at: Vector3 = (top + side * float(c[1]) / p.R).normalized() * (p.R + c[2]); await frame("%s_%s" % [q[0], c[0]], p, at, (top * (p.R + c[3]) - at).normalized(), at.normalized(), c[2])
