extends "res://tests/play.gd"
# 地球でない星の音: 星ごとに一つずつあり、ほかの星と違い、鳴りっぱなしではない

func run() -> void:
	title = "星だけの音"
	var seen := {}
	for h in Themes.INFO.keys() + Body.LANDABLE:
		if h == "earth": continue
		var a := Sound.loop(h); check(a != null and a.loop, h + " の音がある"); check(not seen.has(a), h + " はほかと同じでない"); seen[a] = 1
	await boot()
	var v: Sound.Voice = g.sound.voices.own
	for p: Planet in g.planets.filter(func(q): return q.landable and q.body.theme != "earth"):
		var d := Vector3(.3, .4, .8).normalized()   # 歩く場所は問わない。船から降ろして地面に立たせる
		g.mode = g.Mode.FLY; await ship_at(p, d, 30); g.ship.show_outside(); g.mode = g.Mode.WALK; await stand(d * p.R)
		v.level = 0; await secs(2); check(v.name == p.body.theme, "%s で選ばれる音 %s" % [p.body.name, v.name])
		v.awake = true; v.wait = 99; await secs(2); check(v.level > .1, "%s で鳴る %.2f" % [p.body.name, v.level])
		if p.body.atmo == Color.BLACK: check(g.sound.voices.wind_low.want + g.sound.voices.wind_high.want == 0, p.body.name + " に風はない")
	v.wait = 0; await secs(12); check(not v.player.playing, "黙る間がある")
