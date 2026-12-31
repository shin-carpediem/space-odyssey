extends "res://tests/base.gd"
# 文明の音: それぞれ違い、静けさからゆるやかに鳴り出す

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
	title = "文明の音"; var seen := {}
	for h in ["steam", "machine", "crystal"]:
		var a := Sound.loop(h); check(a != null and a.loop, h + " の音がある"); check(not seen.has(a), h + " はほかと同じでない"); seen[a] = 1
	var up := rise(Sound.loop("steam")); check(up < 14, "steam は静けさからゆるやかに鳴り出す (0.5 秒で %.1f dB)" % up)   # やわらげる前は 31 dB
