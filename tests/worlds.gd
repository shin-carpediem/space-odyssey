extends "res://tests/play.gd"
# 地球でない星の音: 星ごとに一つずつあり、ほかの星と違い、鳴りっぱなしではない

const ROUSE := {"ancient": 21, "candy": 27, "colony": 13, "cyber": 27, "future": 13, "machine": 16, "steam": 14}   # 0.5 秒に許す上がり (dB)。やわらげる前は 16〜31

# ひと回りの中で、0.4 秒の強さが 0.5 秒のうちに上がるいちばん大きな幅 (dB)。聞こえない小ささより下は数えない
func rise(a: AudioStream) -> float:
	var p := a.instantiate_playback(); p.start(1.0); var bins := []; var most := 0.0
	for i in int(a.get_length() * 10):
		var e := 0.0
		for v in p.mix_audio(1.0, int(AudioServer.get_mix_rate() / 10)): e += v.length_squared() / 2
		bins.append(e / int(AudioServer.get_mix_rate() / 10))
	var loud := range(bins.size() - 3).map(func(i): return maxf(10 * log((bins[i] + bins[i + 1] + bins[i + 2] + bins[i + 3]) / 4 + 1e-12) / log(10), -56))
	for i in loud.size() - 5: most = maxf(most, loud[i + 5] - loud[i])
	return most

func run() -> void:
	title = "星だけの音"
	var seen := {}
	for h in Themes.INFO.keys() + Body.LANDABLE:
		if h == "earth": continue
		var a := Sound.loop(h); check(a != null and a.loop, h + " の音がある"); check(not seen.has(a), h + " はほかと同じでない"); seen[a] = 1
	for h in ROUSE: var up := rise(Sound.loop(h)); check(up < ROUSE[h], "%s は静けさからゆるやかに鳴り出す (0.5 秒で %.1f dB)" % [h, up])
	await boot()
	var v: Sound.Voice = g.sound.voices.own
	for p: Planet in g.planets.filter(func(q): return q.landable and q.body.theme != "earth"):
		var d := Vector3(.3, .4, .8).normalized()   # 歩く場所は問わない。船から降ろして地面に立たせる
		g.mode = g.Mode.FLY; await ship_at(p, d, 30); g.ship.show_outside(); g.mode = g.Mode.WALK; await stand(d * p.R)
		v.level = 0; await secs(2); check(v.name == p.body.theme, "%s で選ばれる音 %s" % [p.body.name, v.name])
		v.awake = true; v.wait = 99; await secs(2); check(v.level > .1, "%s で鳴る %.2f" % [p.body.name, v.level])
		if p.body.atmo == Color.BLACK: check(g.sound.voices.wind_low.want + g.sound.voices.wind_high.want == 0, p.body.name + " に風はない")
	v.wait = 0; await secs(12); check(not v.player.playing, "黙る間がある")
