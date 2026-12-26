class_name Sfx extends Node
# 音はすべて起動時に波形合成する(音声ファイル不要)
const RATE := 22050
var s := {}
var engine := AudioStreamPlayer.new()
var players := []
var idx := 0

func _wav(sec: float, f: Callable, loop := false) -> AudioStreamWAV:
	var n := int(sec * RATE)
	var b := PackedByteArray()
	b.resize(n * 2)
	for i in n:
		b.encode_s16(i * 2, int(clampf(f.call(float(i) / RATE), -1, 1) * 32000))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS; w.mix_rate = RATE; w.data = b
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD; w.loop_end = n
	return w

func _ready() -> void:
	s.laser = _wav(.16, func(t): return sin(TAU * (900 * t - 2200 * t * t)) * exp(-t * 18) * .4)
	s.boom = _wav(.9, func(t): return randf_range(-1, 1) * exp(-t * 5) * .6 + sin(TAU * 50 * t) * exp(-t * 6) * .4)
	s.hit = _wav(.15, func(t): return randf_range(-1, 1) * exp(-t * 28) * .5)
	s.pick = _wav(.5, func(t): return (sin(TAU * 880 * t) + sin(TAU * 1320 * maxf(0, t - .08))) * exp(-t * 8) * .25)
	s.door = _wav(.4, func(t): return (randf_range(-1, 1) * .25 + sin(TAU * (110 - 60 * t) * t)) * exp(-t * 11) * .5)
	s.cry = _wav(.45, func(t): return sin(TAU * (520 + 260 * sin(TAU * 3.2 * t)) * t) * sin(PI * minf(t / .45, 1)) * .3)
	s.talk = _wav(.25, func(t): return sin(TAU * (420 + 160 * sin(TAU * 9 * t)) * t) * exp(-t * 9) * .3)
	s.relic = _wav(3.0, func(t): return (sin(TAU * 220 * t) + sin(TAU * 330 * t) + sin(TAU * 495 * t) + sin(TAU * 660 * t)) * .18 * minf(t * 4, 1) * exp(-t * 1.1))
	s.warp = _wav(3.0, func(t): return (sin(TAU * (60 * t + 70 * t * t)) * .3 + randf_range(-.15, .15)) * minf(t, 1) * minf((3 - t) * 2, 1))
	# 周波数は8秒ループで継ぎ目が出ない1/8Hz刻み
	var pad := _wav(8.0, func(t):
		var v := 0.0
		for k in [[55.0, .125], [82.5, .25], [110.125, .375], [164.75, .125], [247.5, .25]]:
			v += sin(TAU * k[0] * t) * (.6 + .4 * sin(TAU * k[1] * t))
		return v * .09, true)
	var hum := _wav(1.0, func(t): return (sin(TAU * 60 * t) + .5 * sin(TAU * 121 * t) + .3 * sin(TAU * 183 * t)) * .3, true)
	var music := AudioStreamPlayer.new()
	music.stream = pad; music.volume_db = -8
	add_child(music); music.play()
	engine.stream = hum; engine.volume_db = -60
	add_child(engine); engine.play()
	for i in 8:
		var p := AudioStreamPlayer.new()
		p.volume_db = -8
		add_child(p); players.append(p)

func play(n: String) -> void:
	idx = (idx + 1) % players.size()
	players[idx].stream = s[n]
	players[idx].play()
