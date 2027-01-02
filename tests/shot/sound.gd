extends "res://tests/play.gd"
# 音の録り: 場面ごとに全体の出口を録って wav に書く。画面は要らず、ブラウザも使わない (実時間で進む)。
# 使い方: SCENE=meadow OUT=/置き場 [LEN=秒] [GUST=風の時計] [ONLY=音の名] godot --headless --audio-driver CoreAudio --path . -s tests/shot/sound.gd
#   --headless だけだと音が約 0.09 秒刻みでしか出始めず、足音の間が狂って録れるので、本物の出力 (Mac は CoreAudio) を使う。スピーカーには出ない
#   GUST: 風の波のどこから録るか。前後を同じ風で比べるため、鳴っている音も決まった所から始める。13738.8 なら、14 秒後から、いちばん長い 18.5 秒の凪に入る
#   ONLY: まわりの音のうち、その一つ (wind_low など。, で並べてもよい) だけを録る。どの音が元かを探すため
#   SCENE: start (始まりから8秒を10回、start_0〜9.wav) startlong (始まりから75秒) meadow forest shore city (街の通り) rain gale step_grass step_soil step_stone step_snow step_water hall space transit falls (滝つぼを走る) loud (嵐の岸を走る。いちばんうるさい) spells (九つの技を順に) mend (森を壊して元へ戻す。見た目の節目も書く) barrage (嵐の岸を走りながら技を連発) beaten (閉じた場所の相手を倒してから、まわりの音が戻るまで。PLACE=stone や canyon など、曲の名で場所を選ぶ)
var out := OS.get_environment("OUT")
var earth: Planet
var rec := AudioEffectRecord.new()
var clock := 0

func frames(n: int) -> void:   # 実時間で待つ
	for i in n: await process_frame

func secs(s: float) -> void:
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < s * 1000: await process_frame

func tape(sec: float) -> void:
	rec.set_recording_active(true); clock = Time.get_ticks_msec(); await secs(sec)

func mark(what: String) -> void: print("MARK %.2f %s" % [(Time.get_ticks_msec() - clock) / 1000.0, what])

# 条件に合う地球の場所を、一面に散らした点から探す
func find(ok: Callable) -> Vector3:
	for i in 30000:
		var y := 1 - (i + .5) / 15000.0; var d := Vector3(cos(i * 2.39996) * sqrt(1 - y * y), y, sin(i * 2.39996) * sqrt(1 - y * y))
		if ok.call(d): return d
	check(false, "場所がない"); return Vector3.UP

func gaze() -> void:   # 130m ほど先の地面を見る
	var me: Vector3 = g.walker.pos - earth.position; var d: Vector3 = (me + g.walker.facing.slide(me.normalized()).normalized() * 130).normalized(); await look(d * (earth.R + earth.ground(d)))

func cast(n: String) -> void:
	g.magic.current = g.magic.spells.filter(func(s): return s.name == n)[0]; g.magic.cast()

func down(p: Planet, d: Vector3) -> void:   # 地面に立つ
	g.mode = g.Mode.FLY; await fly_at(p, d, 30); g.bird._go(Bird.Way.AWAY); g.mode = g.Mode.WALK; await stand(d * p.R)

func run() -> void:
	var scene := OS.get_environment("SCENE"); Settings.volume = float(OS.get_environment("VOL")) if OS.has_environment("VOL") else .5
	AudioServer.add_bus_effect(0, rec)   # 抑えのあとを録る。音量のつまみは録りのあとに効くので、書くときに掛ける
	var hush := AudioEffectAmplify.new(); hush.volume_db = -80; for i in 2: AudioServer.add_bus_effect(0, hush)   # 録ったあとは消して、スピーカーには出さない
	if scene.begins_with("start"):
		for i in 10 if scene == "start" else 1: await boot(false, false); tape(0); await secs(8 if scene == "start" else 75); rec.set_recording_active(false); rec.get_recording().save_to_wav("%s/%s.wav" % [out, scene + ("_%d" % i if scene == "start" else "")])
		print("SAVED ", scene); return
	await boot(); g.sound._t = 0.0; g.fauna.wait = 1e9; earth = planet("地球")
	var sun: Vector3 = (g.star.position - earth.position).normalized(); var len := float(OS.get_environment("LEN")) if OS.has_environment("LEN") else 16.0
	var flat := func(d: Vector3) -> bool: return earth.height(d) > earth.sea + 3 and not earth.in_city(d, 250) and earth.normal_at(d).dot(d) > .985
	var eco := func(e: Planet.Eco, lit: float) -> Vector3: return find(func(d): return d.dot(sun) * signf(lit) > absf(lit) and absf(d.y) < .7 and earth.ecotope(d) == e and flat.call(d))
	if scene in ["meadow", "spells"]: await down(earth, eco.call(Planet.Eco.GRASS, .4))
	elif scene in ["forest", "mend"]: await down(earth, eco.call(Planet.Eco.FOREST, .4))
	elif scene in ["shore", "loud", "barrage"]: await down(earth, find(func(d): return d.dot(sun) > .4 and absf(d.y) < .7 and earth.height(d) > earth.sea and earth.height(d) < earth.sea + 1.2 and not earth.in_city(d, 100)))
	elif scene == "city": await down(earth, find(func(d): return earth.in_city(d, -40) and earth.built(d)))
	elif scene == "rain" or scene == "gale": await down(earth, eco.call(Planet.Eco.GRASS, .4))
	elif scene == "falls": await down(earth, earth.pools[0].dir); g.walker.facing = earth.pools[0].node.basis.x
	elif scene.begins_with("step_"):
		var s := scene.trim_prefix("step_")
		var d := find(func(d): return Sound.surface(earth, d * (earth.R + earth.wade(d))) == s and Sound.surface(earth, (d + Vector3.UP.slide(d).normalized() * .006).normalized() * earth.R) == s and (s in ["water", "snow"] or flat.call(d))) if s != "stone" else earth.ruins[0].position.normalized()
		await down(earth, d)
		if s == "stone": var n: Node3D = earth.ruins[0]; await stand(n.position + n.basis.z * 78); g.walker.facing = -n.basis.z
		else: g.walker.facing = Vector3.UP.slide(d).normalized()
		AudioServer.set_bus_mute(AudioServer.get_bus_index(&"Out"), true)   # 足音だけを測る
	elif scene == "hall": var n: Node3D = earth.ruins[0]; await down(earth, n.position.normalized()); await stand(n.position + n.basis.z * 90); g.walker.facing = -n.basis.z
	elif scene == "beaten":
		var song := OS.get_environment("PLACE"); var at: Vector3; var off: Vector3; var halls := Music.GUARD.values()
		if song in halls: var n: Node3D = earth.ruins[range(3).filter(func(i: int) -> bool: return Music.GUARD[Monsters.guard(earth, i)] == song)[0]]; off = n.basis.z; at = n.position + off * 20
		else: var c: Cave = earth.dwellers.filter(func(d: Array) -> bool: return d[0].song == song)[0][0]; var all := 0.0; for k in c.path.size() - 1: all += c._at(k).distance_to(c._at(k + 1)); at = c.along(all - 12); off = c.along(all - 20) - at
		var mouth := at + off * 4; await down(earth, mouth.normalized()); await secs(2); g.walker.place(earth.position + at.normalized() * (earth.R + earth.wade(at.normalized(), at.length())), off); g.walker.grounded = true; g.walker.facing = off.slide(at.normalized()).normalized()
	elif scene == "space": await fly_at(earth, Vector3(-1, .2, .3), earth.R * 2)
	elif scene == "transit": await land(earth, eco.call(Planet.Eco.FOREST, .4))
	if scene == "rain": g.heavens.weather = false; g.heavens.rain = 1
	if scene in ["rain", "gale", "loud", "barrage"]:
		process_frame.connect(func(): for k in ["rain", "gale"]: if scene in [k, "loud", "barrage"]: g.heavens.set(k, 1.0))
	var gust := OS.get_environment("GUST"); if gust: g.sound._t = float(gust)
	var only := OS.get_environment("ONLY")
	if only: AudioServer.add_bus(); AudioServer.set_bus_name(AudioServer.bus_count - 1, &"Off"); AudioServer.set_bus_mute(AudioServer.bus_count - 1, true); for n in g.sound.voices: if not n in only.split(","): g.sound.voices[n].player.bus = &"Off"
	if scene != "transit": for i in 40: g.sound._listen(); for v in g.sound.voices.values(): v.tick(.05, 1)
	await secs(3)
	if gust:   # 混んだパソコンでコマが落ちても、風の時計と音の動きは実時間どおりに進める
		clock = Time.get_ticks_msec(); var last := [clock]
		process_frame.connect(func():
			var now := Time.get_ticks_msec(); var lost: float = (now - last[0]) / 1000.0 - .05; last[0] = now; g.sound._t = float(gust) + (now - clock) / 1000.0; g.clock = g.sound._t   # 草の揺れの時計もそろえる
			if lost > 0: for v in g.sound.voices.values(): v.tick(lost, 1))   # sound.gd は一コマを .05 秒までしか数えない
		for v in g.sound.voices.values(): if v.player.playing: v.player.play(2)
	match scene:
		"spells":   # 剣の雨と光の矢を初めに。最後に元へ戻す
			await gaze(); tape(0); g.sound.spells.rang.connect(func(n, _at): print("RANG %.3f %s" % [(Time.get_ticks_msec() - clock) / 1000.0, n]))
			for q in [["万剣降臨", 6], ["光矢奔流", 5], ["天断大刃", 4.5], ["次元断裂", 6], ["岩塊崩落", 7.5], ["暗黒太陽崩壊", 7.5], ["千樹縛鎖", 8], ["巨星隕墜", 10], ["万象再生", 16.5]]: mark(q[0]); cast(q[0]); await secs(q[1])
		"mend":
			var me: Vector3 = g.walker.pos - earth.position
			for f in earth.things_near(me, 300): earth.set_broken(f, true)
			var d: Vector3 = (me + g.walker.facing * 60).normalized(); earth.dig(d * earth.R, 30, 10); await secs(2.5); await gaze(); tape(0); g.sound.spells.rang.connect(func(n, _at): print("RANG %.2f %s" % [(Time.get_ticks_msec() - clock) / 1000.0, n]))
			cast("万象再生"); var r: Rebirth = earth.reborn; var told := {}
			while is_instance_valid(r) and earth.reborn == r:
				var near := r.held.values().filter(func(it): return it.close)
				for q in [["穴が埋まりはじめる", r.now > .1 and earth.dip(d) > -9.9], ["穴が埋まる", earth.still()], ["目の前の木が組み上がりはじめる", near.any(func(it): return r.now >= it.start)], ["残りの木もそろう", r.now > Rebirth.BUILD and r.held.is_empty()]]: if q[1] and not told.has(q[0]): told[q[0]] = true; mark(q[0])
				await process_frame
			mark("すべて済む"); await secs(3)
		"barrage":
			await gaze(); tape(0); press(KEY_W, true); press(KEY_SHIFT, true)
			for i in 32: cast(["万剣降臨", "光矢奔流", "暗黒太陽崩壊", "次元断裂", "天断大刃", "千樹縛鎖", "岩塊崩落", "巨星隕墜"][i % 8]); await secs(.5)
		"beaten":
			var all := func() -> Array: return g.monsters.list.filter(func(q: Monsters.Foe) -> bool: return q.ward != "" and q.pos.distance_to(g.walker.pos - earth.position) < 90)
			while all.call().is_empty() or g.sound.music.level < .9: await process_frame
			var f: Monsters.Foe = all.call()[0]; var hall := f is Ward; f.asleep = false
			if f is Ward: f.slam = 1e9; f.moves = 1
			else: f.act = ""; f.rest_sec = 1e9   # 攻めずに、戦いの曲だけを鳴らす
			await secs(6); g.sound._t = 13; tape(0); mark("戦い"); await secs(6); mark("倒す")
			if f is Ward: f._die()
			else: f.stage = 3; f.hp = 0; f.dying = 0; f.wounded()
			while g.sound.music.still() < 0: await process_frame
			mark("曲が消える"); press(KEY_W, true); await secs(1.2); press(KEY_W, false); while g.sound.music.still() < Sound.PAUSE: await process_frame
			mark("音が戻りはじめる"); while g.sound.music.still() < Sound.PAUSE + Sound.RETURN: await process_frame
			mark("戻りきる"); await secs(7)
			if hall: mark("外へ歩く"); press(KEY_W, true); await secs(9); press(KEY_W, false); await secs(3)
		"hall":
			tape(0); mark("参道を歩く"); press(KEY_W, true); await secs(8.5); mark("石室の中"); await secs(3); press(KEY_W, false); mark("立ち止まる"); await secs(4)
		"transit":
			tape(0); mark("森に立つ"); await secs(6); mark("鳥に乗る"); await boarded(); await secs(6)
			mark("高く飛ぶ"); await fly_at(earth, (g.bird.position - earth.position).normalized(), 900); await secs(6)
			mark("森へ降りる"); await land(earth, eco.call(Planet.Eco.FOREST, .4)); await secs(8)
		_:
			tape(0); if scene.begins_with("step_") or scene in ["falls", "loud"]: press(KEY_W, true); if scene in ["falls", "loud"]: press(KEY_SHIFT, true)
			await secs(8 if scene.begins_with("step_") else len)
			if scene.begins_with("step_"): mark("走る"); press(KEY_SHIFT, true); await secs(6)
	rec.set_recording_active(false)
	rec.get_recording().save_to_wav("%s/%s.wav" % [out, scene]); print("SAVED ", scene)
