extends "res://tests/save.gd"
# 前の版で、いまは無い街に居て保存した記録。立っていた所は残らないので、東京の街なかから普通に歩き始められ、無い街の壊れた物は消え、そこに開けた穴は残る
func run() -> void:
	var home := OS.get_environment("SO_TEST_HOME")
	if home == "" or not OS.get_user_data_dir().begins_with(home): check(false, "本物のセーブを守るため tests/run.sh から実行すること"); return
	title = "なくなった街の記録"; await boot(false, false); var p := planet("火星"); var gone := p.lots.slice(p.cities.size()).map(func(c): return c.center); check(gone.size() >= 2, "火星には、なくなった街の跡地がある %d" % gone.size())
	var pits := gone.map(func(c): return [c.x, c.y, c.z, 60, 15]); var broken := {"rock:1:2:3:4:1": true}
	for i in range(p.cities.size(), p.lots.size()): for k in 40: broken["%s1:%d:%d:%d" % [City.MARK, p.body.index, i, k]] = true
	write(JSON.stringify({"version": 1, "sys": 1, "visited": {"1": true, "9": true}, "broken": broken, "wards": {"1:%d:0" % p.body.index: true}, "craters": {p._crater_key(): pits}, "wrecks": {}}))
	await boot(true, false); p = planet("火星")
	eq(g.progress.scars.broken, {"rock:1:2:3:4:1": true}, "なくなった街の壊れた物の記録は消え、外のものは残る"); check(g.progress.has_visited(9) and g.progress.scars.wards.size() == 1 and p.craters.size() == pits.size() and p.dip(gone[0]) < -5, "訪れた所、扉、跡地の穴の記録は残る")
	var from := g.walker.pos - g.near.position; await hold([KEY_W], 2.0); var at := g.walker.pos - g.near.position
	check(g.mode == g.Mode.WALK and g.near.body.name == "地球" and from.distance_to(at) > 3 and absf(at.length() - g.near.R - g.near.wade(at.normalized())) < 1, "地面を普通に歩き始められる (%.1f m)" % from.distance_to(at))
