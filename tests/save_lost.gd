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
	eq(g.progress.scars.broken, {"rock:1:2:3:4:1": true}, "なくなった街の壊れた物の記録は消え、外のものは残る"); check(g.progress.scars.wards.size() == 1 and p.craters.size() == pits.size() and p.dip(gone[0]) < -5, "扉、跡地の穴の記録は残る")
	var from := g.walker.pos - g.near.position; await hold([KEY_W], 2.0); var at := g.walker.pos - g.near.position
	check(g.mode == g.Mode.WALK and g.near.body.name == "地球" and from.distance_to(at) > 3 and absf(at.length() - g.near.R - g.near.wade(at.normalized())) < 1, "地面を普通に歩き始められる (%.1f m)" % from.distance_to(at))
	title = "途中で読み込み直された時"   # 控えを取り、開き直した所へ置く。控えの出し入れ (ブラウザ) は、ここには無い
	await boot(false, false); p = planet("地球"); await boarded(); await land(p, meadow(p, Vector3(.3, .5, .8))); await stand(g.walker.pos - p.position + g.walker.facing * 60); g.walker.pitch = .3; g.clock = 777; g.magic.step(2)
	var again := func() -> Dictionary:
		var d: Dictionary = JSON.parse_string(JSON.stringify(Resume.pack(g))); await boot(false, false); check(Resume.return_to(g, d), "控えから置ける"); await frames(5); return d
	var was: Dictionary = await again.call(); p = planet("地球"); from = Vector3(was.at[0], was.at[1], was.at[2])
	check(g.on_foot() and g.near == p and (g.walker.pos - p.position).distance_to(from) < 2 and absf(g.walker.pitch - .3) < .01 and absf(g.clock - 777) < 2 and g.magic.current.name == was.spell, "歩いていた所、向き、時刻、技が続く (%.2f m)" % (g.walker.pos - p.position).distance_to(from))
	check(not was.has("ship"), "鳥のいた所は、控えに残さない")
	await boarded(); await fly_at(p, Vector3(.3, .5, .8), 900); was = await again.call(); p = planet("地球"); from = Vector3(was.at[0], was.at[1], was.at[2])
	check(g.mode == g.Mode.FLY and (g.bird.position - p.position).distance_to(from) < 60, "飛んでいた所が、鳥の背から続く (%.1f m)" % (g.bird.position - p.position).distance_to(from))
	var old := was.merged({"at": [1, 2, 3], "ship": was.at, "nose": was.face, "top": [0, 1, 0], "pit": true}, true); await boot(false, false); p = planet("地球"); check(Resume.return_to(g, old) and g.mode == g.Mode.FLY and (g.bird.position - p.position).distance_to(from) < 60, "鳥に替わる前の、飛んでいた控えも読める")
	old.walk = true; old.at = old.ship; old.ship = [0, 0, 0]; await boot(false, false); check(Resume.return_to(g, old) and g.on_foot(), "鳥に替わる前の、歩いていた控えも読める")
	p = planet("地球"); from = Vector3.ZERO   # 地球の、なくなった街の道ばたにいた記録。ならした地面はもうないので、戻った地面の上に立つ
	for c in p.lots.slice(p.cities.size()):
		var foot: Vector3 = c.at(60, 20).origin; var d := was.merged({"p": Galaxy.EARTH, "walk": true, "at": Resume._list(foot), "face": Resume._list(c.east)}, true)
		check(Resume.return_to(g, d), c.title + ": 控えから置ける"); await frames(3); at = g.walker.pos - p.position
		check(g.on_foot() and absf(at.length() - p.R - p.wade(at.normalized())) < .7 and at.normalized().distance_to(foot.normalized()) * p.R < 3, "%s: なくなった街に居た続きは、地面の上から (足 %.1f m、前から %.0f m)" % [c.title, at.length() - p.R - p.wade(at.normalized()), at.distance_to(foot)])
		from = at; await hold([KEY_W], 1.0); check(from.distance_to(g.walker.pos - p.position) > 1, c.title + ": 歩ける")
	for bad in [{}, was.merged({"sys": 0.0}, true), was.merged({"sys": 1.0, "p": 4.0}, true), was.merged({"at": [0, 9000, 0]}, true), was.merged({"at": []}, true)]: check(not Resume.return_to(g, bad), "読めない控えと、よその星や宇宙の控えでは、東京から始める")
	var r := Resume.new(); var text := JSON.stringify(was); var seen: Array = [0, 1, 2, 3, 4].map(func(n): return [not r.heed(n, text).is_empty(), Controls.light]); Controls.light = false
	eq(seen, [[true, false], [true, false], [true, true], [false, true], [false, true]], "続けて2回止められたら軽くし、3回からは控えを使わず東京から")
	check(r.heed(1, "").is_empty(), "控えが無ければ、いつもどおり始める")
