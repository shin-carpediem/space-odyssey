class_name Sfx extends Node
# 効果音はすべて起動時に波形合成する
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
	s.blade = _wav(.35, func(t): return randf_range(-1, 1) * sin(PI * minf(t / .35, 1)) * sin(TAU * (500 - 900 * t) * t) * .6)
	s.blink = _wav(.45, func(t): return sin(TAU * (300 * t + 1500 * t * t)) * exp(-t * 6) * .35)
	s.fall = _wav(1.7, func(t): return (sin(TAU * (900 * t - 200 * t * t)) * .15 + randf_range(-.3, .3)) * t / 1.7)
	s.quake = _wav(2.6, func(t): return (randf_range(-1, 1) * .5 + sin(TAU * (48 - 8 * t) * t) * .7) * exp(-t * 1.7))
	s.doom = _wav(2.2, func(t): return (sin(TAU * 41 * t) + sin(TAU * 61.5 * t) * .6 + randf_range(-.4, .4)) * .4 * minf(t / 1.8, 1))
	s.stop = _wav(1.2, func(t): return sin(TAU * (700 * t - 260 * t * t)) * (.6 + .4 * sin(TAU * 9 * t)) * exp(-t * 2.5) * .35)
	s.unstop = _wav(.9, func(t): return sin(TAU * (120 * t + 420 * t * t)) * sin(PI * minf(t / .9, 1)) * .35)
	s.sigil = _wav(1.3, func(t): return (sin(TAU * 523 * t) + sin(TAU * 784 * t) * minf(t * 4, 1) + sin(TAU * 1175 * t) * minf(t * 2, 1) * .7) * (.7 + .3 * sin(TAU * 13 * t)) * minf(t * 9, 1) * exp(-t * 2.2) * .22)
	s.charge = _wav(1.1, func(t): return (sin(TAU * (90 * t + 330 * t * t)) * .35 + sin(TAU * (180 * t + 680 * t * t)) * .15 + randf_range(-.12, .12)) * minf(t * 1.6, 1) * minf((1.1 - t) * 12, 1))
	s.beam = _wav(1.8, func(t): return (randf_range(-1, 1) * .32 + sin(TAU * 58 * t + 3 * sin(TAU * 31 * t)) * .42 + sin(TAU * 233 * t + 2 * sin(TAU * 47 * t)) * .14) * minf(t * 30, 1) * minf((1.8 - t) * 1.4, 1))
	s.slash = _wav(.5, func(t): return randf_range(-1, 1) * sin(PI * minf(t * 7, 1)) * .4 + (sin(TAU * 2350 * t) + sin(TAU * 3170 * t) + sin(TAU * 4410 * t)) * exp(-t * 11) * .09)
	s.thunder = _wav(1.3, func(t): return randf_range(-1, 1) * (exp(-t * 22) * .9 + exp(-t * 3.2) * .35 * (.6 + .4 * sin(TAU * 11 * t))) + sin(TAU * 43 * t) * exp(-t * 3) * .35)
	s.spark = _wav(.4, func(t): return randf_range(-1, 1) * exp(-t * 13) * .4 + sin(TAU * (300 - 330 * t) * t) * exp(-t * 9) * .3)
	s.shot = _wav(.22, func(t): return sin(TAU * (1250 * t - 1900 * t * t)) * exp(-t * 14) * .22)
	s.cutin = _wav(1.0, func(t): return randf_range(-1, 1) * exp(-t * 9) * .35 + sin(TAU * 62 * t) * exp(-t * 5) * .5 + (sin(TAU * 1568 * t) + sin(TAU * 2093 * t)) * exp(-t * 4) * .1)
	s.impact = _wav(1.2, func(t): return randf_range(-1, 1) * exp(-t * 6) * .5 + sin(TAU * (70 - 22 * t) * t) * exp(-t * 3.5) * .6)
	var hum := _wav(1.0, func(t): return (sin(TAU * 60 * t) + .5 * sin(TAU * 121 * t) + .3 * sin(TAU * 183 * t)) * .3, true)
	process_mode = PROCESS_MODE_ALWAYS
	engine.process_mode = PROCESS_MODE_PAUSABLE; engine.bus = &"SFX"
	engine.stream = hum; engine.volume_db = -60
	add_child(engine); engine.play()
	for i in 14:   # 連続する魔法の音が途中で切れない数
		var p := AudioStreamPlayer.new()
		p.volume_db = -8; p.bus = &"SFX"
		add_child(p); players.append(p)

func play(n: String) -> void:
	idx = (idx + 1) % players.size()
	players[idx].stream = s[n]
	players[idx].play()
