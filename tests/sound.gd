extends "res://tests/play.gd"
# 音: 場面ごとに何が鳴り何が黙るか、急に大きくならないか、設定と保存。聞こえ方の良し悪しはここでは分からない

var earth: Planet

func run() -> void:
	outlet()
	await breeze()
	await boot()
	earth = planet("地球")
	await space()
	await outside()
	await hall()
	grounds()
	await pacing()
	await settings()

func want(n: String) -> float: return g.sound.voices[n].want
func level(n: String) -> float: return g.sound.voices[n].level

# その場所の様子が行き渡るまで進め、その間に一コマでどれだけ大きくなったかの最大を返す
func settle(sec := 4.0) -> float:
	var jump := 0.0; var was := {}
	for i in int(sec * 60):
		for n in g.sound.voices: was[n] = level(n)
		await process_frame
		for n in was: jump = maxf(jump, absf(level(n) - was[n]))
	return jump

func outlet() -> void:
	title = "出口"
	var cap := AudioServer.get_bus_effect(0, 0) as AudioEffectHardLimiter; check(cap != null and cap.ceiling_db <= -3, "全体の山を、割れる手前で抑える")
	eq([Sound.AROUND - Sound.STEPS, Sound.AROUND + cap.ceiling_db], [3.0, 7.0], "環境音と足音の釣り合いと、抑えの効き始める所は、音量を変えても同じ")
	eq(Array(range(1, AudioServer.bus_count)).map(func(i): return String(AudioServer.get_bus_name(i))), ["Out", "Step", "Spell"], "出口の名")
	eq(ProjectSettings.get_setting("audio/general/default_playback_type.web"), 0, "ブラウザでも、響きと抑えが効く鳴らし方")
	for n in Sound.SHARED + ["cabin"]:
		var a := Sound.loop(n); check(a.loop_mode == AudioStreamWAV.LOOP_FORWARD and a.loop_begin % 5120 != 0 and a.loop_end < a.get_length() * a.mix_rate - 1 if a is AudioStreamWAV else a.loop and a.beat_count > 0, n + " は繰り返す")

func breeze() -> void:
	title = "始まりの風"
	var soft := 1.0; var hush := 0.0   # 始まりの 20 秒の弱い所と、そのあと 60 秒で凪がいちばん遅く来る時刻
	for i in 200:
		var t := Sound._breeze(); soft = minf(soft, range(41).map(func(s): return Sound._gust(t + s * .5)).min())
		var still := range(20, 81).filter(func(s): return Sound._gust(t + s) < .05); hush = maxf(hush, still[0] if still else 99.0)
	check(soft > .55, "いつ始めても、20 秒は風が吹いている %.2f" % soft); check(hush < 60, "そのあとは、今までどおり凪が来る %.0f 秒" % hush)
	await boot(false, false); check(g.sound._heard and Sound._gust(g.sound._t) > .55, "始まった時に吹いている %.2f" % Sound._gust(g.sound._t))
	var was: float = g.sound._t; g.sound._heard = false; await frames(1); check(g.sound._t - was < .06, "音が通るまで、風の時計は待つ")

func space() -> void:
	title = "宇宙"
	await ship_at(earth, Vector3(-1, .2, .3), earth.R * 2)
	await settle(12)
	for n in g.sound.voices: if n != "cabin": check(not g.sound.voices[n].player.playing, n + " は聞こえない")
	check(g.sound.voices.cabin.player.playing, "船の中のこもった音だけが残る")

func outside() -> void:
	title = "地上"
	var spot := meadow(earth, Planet.latlon(50, 60))
	await land(earth, spot)
	var jump := await settle(10)
	check(jump < .03, "降り立っても急に大きくならない %.3f" % jump)
	check(not g.sound.voices.cabin.player.playing, "船の音は消える")
	eq(want("own"), 0.0, "地球に、よその星の音はない")
	g.heavens.rain = 1; await frames(5); check(want("rain") > .2, "雨"); eq(want("insects"), 0.0, "雨に虫は鳴かない"); g.heavens.rain = 0
	var low := 0.0; var high := 0.0; var calm := 1.0
	for i in 60: g.sound._t = i * 7.3; await frames(5); low += want("wind_low"); calm = minf(calm, want("wind_low"))
	g.walker.pos += (g.walker.pos - earth.position).normalized() * 250; g.walker.grounded = false
	for i in 60: g.sound._t = i * 7.3; g.walker.rise = 0; await frames(5); high += want("wind_low")
	check(high > low * 1.5, "高い所ほど風が強い %.2f %.2f" % [low, high]); check(calm < .01, "風の止む間がある %.3f" % calm)
	var sun: Vector3 = (g.star.position - earth.position).normalized(); var wood := Vector3.ZERO; var shore := Vector3.ZERO; var dark := Vector3.ZERO
	for i in 40000:
		var y := 1 - (i + .5) / 20000.0; var d := Vector3(cos(i * 2.39996) * sqrt(1 - y * y), y, sin(i * 2.39996) * sqrt(1 - y * y))
		if absf(y) > .7 or wood != Vector3.ZERO and shore != Vector3.ZERO and dark != Vector3.ZERO: continue
		var h := earth.height(d); if h < earth.sea or earth.in_city(d, 100): continue
		var eco := earth.ecotope(d)
		if wood == Vector3.ZERO and eco == Planet.Eco.FOREST and d.dot(sun) > .4: wood = d
		if shore == Vector3.ZERO and h < earth.sea + 1.2 and d.dot(sun) > .3: shore = d
		if dark == Vector3.ZERO and eco == Planet.Eco.GRASS and d.dot(sun) < -.4: dark = d
	await stand(wood * earth.R); await frames(60); g.sound._t = 0
	var leaf := 0.0
	for i in 60: g.sound._t = i * 7.3; await frames(5); leaf = maxf(leaf, want("leaves"))
	earth.wreck(wood * earth.R, 60); await frames(60); var bare := 0.0
	for i in 60: g.sound._t = i * 7.3; await frames(5); bare = maxf(bare, want("leaves"))
	check(bare < leaf * .55, "木をなぎ倒した跡では、葉ずれが減る %.3f → %.3f" % [leaf, bare]); earth.mend(wood * earth.R, 60)
	check(leaf > .05, "森で葉が鳴る %.3f" % leaf); check(want("insects") < .001, "昼に虫は鳴かない")
	jump = 0.0
	await stand(shore * earth.R); jump = await settle(3)
	check(want("waves") > .03, "岸で波が寄せる %.3f" % want("waves")); check(jump < .03, "遠くへ移っても急に変わらない %.3f" % jump)
	await stand(dark * earth.R); await frames(60); check(want("insects") > .03, "夜の草原で虫が鳴く %.3f" % want("insects"))

func hall() -> void:
	title = "石室"
	var n: Node3D = earth.ruins[0]; await stand(n.position + n.basis.z * 14); await settle(8)
	for v in g.sound.voices: check(level(v) < .002, "外の音が消える " + v)
	var echo: AudioEffectReverb = AudioServer.get_bus_effect(AudioServer.get_bus_index(&"Step"), 1)
	check(echo.wet > .25, "足音が響く %.2f" % echo.wet); eq(Sound.surface(earth, g.walker.pos - earth.position), "stone", "石の床")
	await stand(meadow(earth, Planet.latlon(50, 60))); await settle(5); check(echo.wet < .01, "外へ出れば響かない")

func grounds() -> void:
	title = "足もと"
	var seen := {}
	for i in 3000:
		var y := 1 - (i + .5) / 1500.0; var d := Vector3(cos(i * 2.39996) * sqrt(1 - y * y), y, sin(i * 2.39996) * sqrt(1 - y * y))
		seen[Sound.surface(earth, d * (earth.R + earth.wade(d)))] = d
	for q in earth.pools: var d: Vector3 = q.dir; eq(Sound.surface(earth, d * (earth.R + earth.wade(d))), "water", "滝つぼは水 " + q.node.get_meta("name"))
	for s in g.sound.steps: check(seen.has(s), "地球に %s がある" % s)
	eq(Sound.surface(earth, earth.cities[0].center * (earth.R + earth.ground(earth.cities[0].center))), "stone", "街は舗装")
	eq(Sound.surface(earth, Vector3.UP * (earth.R + earth.ground(Vector3.UP))), "water" if earth.height(Vector3.UP) < earth.sea else "snow", "極地")
	for s in g.sound.steps:
		var r: AudioStreamRandomizer = g.sound.steps[s].stream; var all := {}
		for i in r.streams_count: all[hash((r.get_stream(i) as AudioStreamWAV).data)] = 1
		eq([all.size(), r.playback_mode], [6, AudioStreamRandomizer.PLAYBACK_RANDOM_NO_REPEATS], s + " は 6 通りで、続けて同じものは出ない")

func pacing() -> void:   # 揺れの時計をコマ数で進め、混んだパソコンでも同じ結果にする
	title = "歩調"; Walker.clock = func() -> float: return Engine.get_process_frames() * 1000 / 60.0
	await boarded(); await land(earth, meadow(earth, Planet.latlon(50, 60)))
	var off := []   # 足の着く所 (揺れの底か頂) からのずれ
	var count := func(keys: Array) -> int:
		await stand(meadow(earth, Planet.latlon(50, 60))); var n := 0; g.walker.facing = Vector3.UP.slide((g.walker.pos - earth.position).normalized()).normalized()
		for k in keys: press(k, true)
		await secs(.5); var was: float = g.sound._since
		for i in 240:
			await process_frame
			if g.sound._since < was and g.sound._since == 0: n += 1; off.append(absf(cos(Walker.sway())) if keys.size() > 1 else 1 + sin(Walker.sway()))
			was = g.sound._since
		for k in keys: press(k, false)
		return n
	var walk: int = await count.call([KEY_W]); off.sort(); var gap: float = off[off.size() / 2]; off.clear(); var run: int = await count.call([KEY_W, KEY_SHIFT]); var still: int = await count.call([])
	check(walk >= 5 and walk <= 8, "歩けば 4 秒に 7 歩ほど %d" % walk); check(run >= 11 and run <= 15, "走れば 14 歩ほど %d" % run); eq(still, 0, "立っていれば鳴らない")
	var n0: float = g.sound._since; for i in 90: g.walker.pos += g.walker.facing * .12; await process_frame
	check(g.sound._since > n0 + 1, "地面に運ばれるだけなら鳴らない"); Walker.clock = Time.get_ticks_msec
	off.sort(); check(gap < .15 and off[off.size() / 2] < .4, "頭の揺れの底で足が着く %.2f %.2f" % [gap, off[off.size() / 2]])

func settings() -> void:
	title = "音の設定"
	var was := [Settings.volume, Settings.mute]
	check(was[0] <= .5 and not was[1], "はじめは控えめ")
	Settings.volume = .3; Settings.mute = true; Settings.save(); Settings.volume = 1; Settings.mute = false; Settings.restore()
	eq([Settings.volume, Settings.mute], [.3, true], "設定に残る")
	check(not FileAccess.get_file_as_string("user://save.json").contains("volume"), "旅の記録には入らない")
	await secs(3); check(AudioServer.is_bus_mute(0), "消音")
	Settings.mute = false; var jump := 0.0; var last := 0.0
	for i in 600:
		await process_frame; jump = maxf(jump, g.sound.gain - last); last = g.sound.gain
	near_eq(last, .3, .02, "音量に従う"); check(jump < .05, "音が戻るときも、ゆっくり %.3f" % jump)
	Settings.volume = was[0]; Settings.save()
