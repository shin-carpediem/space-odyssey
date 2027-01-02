extends "res://tests/play.gd"
# 音: 場面ごとに何が鳴り何が黙るか、急に大きくならないか、設定と保存。聞こえ方の良し悪しはここでは分からない

var earth: Planet

func run() -> void:
	outlet()
	await breeze()
	await boot()
	earth = planet("地球")
	await sky()
	await outside()
	await falls()
	await hall()
	await music(); await opening()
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
	title = "夜の音"
	eq(Sound.SHARED, ["wind_low", "wind_high", "leaves", "waves", "rain", "lava"], "まわりの音は、昼のものだけ"); check(not ResourceLoader.exists("res://sound/insects.ogg"), "夜の虫の音は作らない")
	title = "出口"
	var cap := AudioServer.get_bus_effect(0, 0) as AudioEffectHardLimiter; check(cap != null and cap.ceiling_db <= -3, "全体の山を、割れる手前で抑える")
	eq([Sound.AROUND - Sound.STEPS, Sound.AROUND + cap.ceiling_db], [3.0, 7.0], "環境音と足音の釣り合いと、抑えの効き始める所は、音量を変えても同じ")
	eq(Array(range(1, AudioServer.bus_count)).map(func(i): return String(AudioServer.get_bus_name(i))), ["Out", "Step", "Spell", "Tell", "Music"], "出口の名")
	eq(ProjectSettings.get_setting("audio/general/default_playback_type.web"), 0, "ブラウザでも、響きと抑えが効く鳴らし方")
	for n in Sound.SHARED + Sound.FALLS + ["grass"]:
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

func sky() -> void:
	title = "高い空"
	await fly_at(earth, Vector3(-1, .2, .3), 900)
	await settle(12)
	for n in ["waves", "leaves"]: check(not g.sound.voices[n].player.playing, n + " は聞こえない")
	var calm := want("wind_high"); g.bird.speed = 400; g.sound._listen(); check(want("wind_high") > calm + .1, "速く飛ぶほど、風を切る音が増す %.2f %.2f" % [calm, want("wind_high")])

func outside() -> void:
	title = "地上"
	var spot := meadow(earth, Whorl.field(0))
	await land(earth, spot)
	var jump := await settle(10)
	check(jump < .03, "降り立っても急に大きくならない %.3f" % jump)
	g.heavens.rain = 1; await frames(5); check(want("rain") > .2, "雨"); g.heavens.rain = 0
	var low := 0.0; var high := 0.0; var calm := 1.0; var thin := 1.0
	for i in 60: g.sound._t = i * 7.3; await frames(5); low += want("wind_low"); calm = minf(calm, want("wind_low")); thin = minf(thin, maxf(want("wind_high"), want("grass")))
	g.walker.pos += (g.walker.pos - earth.position).normalized() * 250; g.walker.grounded = false
	for i in 60: g.sound._t = i * 7.3; g.walker.rise = 0; await frames(5); high += want("wind_low")
	check(high > low * 1.5, "高い所ほど風が強い %.2f %.2f" % [low, high]); check(calm > Sound.CALM.wind_low * .5 and calm < low / 60 * .2, "風の止む間も、ごく小さく残る %.3f、ふだん %.3f" % [calm, low / 60]); check(thin > Sound.CALM.wind_high * .25, "スマホで聞こえる高さの風か草の音も残る %.3f" % thin)
	var wood := Vector3.ZERO; var shore := Vector3.ZERO; var grass := Vector3.ZERO
	for i in 40000:
		var y := 1 - (i + .5) / 20000.0; var d := Vector3(cos(i * 2.39996) * sqrt(1 - y * y), y, sin(i * 2.39996) * sqrt(1 - y * y))
		if absf(y) > .7 or wood != Vector3.ZERO and shore != Vector3.ZERO and grass != Vector3.ZERO: continue
		var h := earth.height(d); if h < earth.sea or earth.in_city(d, 100): continue
		var eco := earth.ecotope(d)
		if wood == Vector3.ZERO and eco == Planet.Eco.FOREST: wood = d
		if shore == Vector3.ZERO and h < earth.sea + 1.2: shore = d
		if grass == Vector3.ZERO and eco == Planet.Eco.GRASS and range(24).all(func(k: int) -> bool: return earth.ecotope((d + d.cross(Vector3(.3, .8, .5)).normalized().rotated(d, k * TAU / 8) * [12, 35, 80][k / 8] / earth.R).normalized()) in Sound.LAWN): grass = d   # まわりの 80 m も草むら
	await stand(wood * earth.R); await frames(60); g.sound._t = 0
	var leaf := 0.0; var lull := 1.0
	for i in 60: g.sound._t = i * 7.3; await frames(5); leaf = maxf(leaf, want("leaves")); lull = minf(lull, want("leaves"))
	earth.wreck(wood * earth.R, 60); await frames(60); var bare := 0.0
	for i in 60: g.sound._t = i * 7.3; await frames(5); bare = maxf(bare, want("leaves"))
	check(bare < leaf * .55, "木をなぎ倒した跡では、葉ずれが減る %.3f → %.3f" % [leaf, bare]); earth.mend(wood * earth.R, 60)
	check(leaf > .05, "森で葉が鳴る %.3f" % leaf); check(lull > .003 and lull < leaf * .2, "風の止む間も、葉ずれがごく小さく残る %.3f" % lull)
	jump = 0.0
	await stand(shore * earth.R); jump = await settle(3)
	check(want("waves") > .03, "岸で波が寄せる %.3f" % want("waves")); check(jump < .03, "遠くへ移っても急に変わらない %.3f" % jump)
	await stand(grass * earth.R); await frames(60); var on: Array = g.sound.voices.keys().filter(func(n): return want(n) > 0)
	check(on.all(func(n): return n in ["wind_low", "wind_high", "leaves", "waves", "grass"]), "昼の草原では、風と草と葉ずれと波のほかは鳴らない %s" % [on])
	await turf(grass)

# 草むらの音: 見えている草の揺れ (leaf.gdshader) と同じ風の波で強まり、凪でも少し残り、草のない所では鳴らない
func turf(at: Vector3) -> void:
	title = "草むら"; var s: Sound = g.sound; var skin := earth.grass_mesh.surface_get_material(0) as ShaderMaterial; var heard := []; var calm := []; var bend := []
	s._t = 0; while Sound._gust(s._t) < .98: s._t += .1
	var t := s._t
	for i in 40: s._t = t; g.clock = i * 1.3; s._listen(); heard.append([Sound.lean(g.cam.position, g.clock), want("grass")])
	bend.append(skin.get_shader_parameter("wind")); heard.sort_custom(func(a, b): return a[0] < b[0]); var mean := func(l: Array) -> float: return l.reduce(func(sum, q): return sum + q[1], 0.0) / l.size()
	var weak: float = mean.call(heard.slice(0, 10)); var full: float = mean.call(heard.slice(-10)); check(full > weak * 1.8 and full > .15, "草が大きく傾くほど、大きくすれる %.3f → %.3f" % [weak, full])
	while Sound._gust(s._t) > .02: s._t += .1
	t = s._t; for i in 40: s._t = t; g.clock = i * 1.3; s._listen(); calm.append(want("grass"))
	bend.append(skin.get_shader_parameter("wind")); check(calm.min() > Sound.CALM.grass * .2 and calm.max() < full * .3, "風の止む間も、小さく残る %.3f〜%.3f" % [calm.min(), calm.max()]); check(bend[0] > bend[1] * 2, "草の揺れも、同じ風で強まり、凪で静まる %s" % [bend])
	earth.wreck(at * earth.R, 120); await frames(60); check(want("grass") == 0, "草のない焼け跡では鳴らない %.3f" % want("grass")); earth.mend(at * earth.R, 120); await frames(60)

func falls() -> void:
	title = "滝"
	var s: Sound = g.sound; var big: Falls.Site = earth.pools[0]; var own := big.might; var sizes := [own * .2, own]   # 滝は一つ。小さい滝の音も、大きさの数字だけを変えて確かめる
	var hear := func(q: Falls.Site, off: Vector3) -> Array:   # 霧の真ん中から off (滝の節の向き) だけ離れた、地面の上の耳
		var dir: Vector3 = (q.node.transform * (q.node.transform.affine_inverse() * q.feet[2] + off)).normalized(); var me: Vector3 = dir * (earth.R + earth.wade(dir) + 1.7)
		s._fall = null; s._cascade(earth, me, 1)
		return [want("fall_low"), want("fall_high")]
	check(earth.pools.size() == 1 and own > .5, "大きな滝 %.2f" % own)
	for size: float in sizes:
		var q := big; q.might = size; var who := "大きさ %.2f" % size; var near: Array = hear.call(q, Vector3(0, 0, 8)); var mid: Array = hear.call(q, Vector3(0, 0, 90)); var far: Array = hear.call(q, Vector3(0, 0, 200))
		check(near[0] > mid[0] and mid[0] > far[0] and far[0] > .01 and far[0] < .15 and far[1] == 0 and near[1] > .25, "%s: 遠くでは低い音だけがかすかで、足もとで高い音が重なる %s %s %s" % [who, near, mid, far]); eq(hear.call(q, Vector3(0, 0, 400)), [0.0, 0.0], who + ": 遠ければ聞こえない")
		check(near.max() * db_to_linear(Sound.AROUND) <= db_to_linear(s.voices.fall_low.player.max_db) * 1.001, who + ": 頭打ちにならない")
		var dips := 0.0; var best := 0.0
		for d in range(300, 7, -4): var v: float = hear.call(q, Vector3(0, 0, d))[0]; best = maxf(best, v); if v > 0: dips = maxf(dips, linear_to_db(best / v))
		check(dips < 1, "%s: 正面から近づく間、音が小さくなる所がない (%.2f dB)" % [who, dips])
		var back: Array = hear.call(q, Vector3(0, 0, -60)); check(back[1] < Sound.splash(60, q.might) * .5 and back[0] > .05, "%s: 崖の裏では、高い音だけがこもる %s" % [who, back])
	var tops := sizes.map(func(size): big.might = size; return hear.call(big, Vector3(0, 0, 8))[0]); check(tops[1] > tops[0] * 1.2, "大きい滝ほど大きい %s" % [tops])
	big.might = sizes[0]; hear.call(big, Vector3(0, 0, 8)); var thin: float = s.voices.fall_low.player.pitch_scale; big.might = own; hear.call(big, Vector3(0, 0, 8)); check(s.voices.fall_low.player.pitch_scale < thin * .75, "大きい滝ほど低い")
	check(s.voices.fall_low.player.position.distance_to(earth.position + big.feet[2]) < 60, "霧の立つ所から聞こえる")
	var was: Array = hear.call(big, Vector3(0, 0, 30)); var w := earth.grand; w.strike(big.node.transform * (big.node.mesh.get_aabb().get_center() + Vector3.UP * 10), 60); await real(func(): w.settle(true); return w._busy.is_empty()); earth.rocks.tick(big.node.position); await frames(5)
	var now: Array = hear.call(big, Vector3(0, 0, 30)); check(absf(now[0] - was[0]) < was[0] * .55 and now[0] > 0, "崖が欠けても、滝の音は続く %s %s" % [was, now])
	await stand(big.dir * earth.R); await frames(60); check(want("waves") < .05, "滝つぼでは、波の音がしない %.2f" % want("waves"))
	await boarded(); await fly_at(earth, (big.feet[2] as Vector3).normalized(), 60); await settle(1); check(g.mode == Game.Mode.FLY and want("fall_low") > .05, "鳥の背でも、近ければ聞こえる %.3f" % want("fall_low"))
	await land(earth, meadow(earth, Whorl.field(0))); await settle(4); check(level("fall_low") < .002, "離れれば消える")

func hall() -> void:
	title = "石室"
	var n: Node3D = earth.ruins[0]; var m := g.sound.music; await stand(n.position + n.basis.z * 33); var jump := await settle(8)
	check(m.level == 0 and m.still() >= 99 and g.sound._hall > .2, "出会うまで、曲は鳴らない"); check(Sound.SHARED.any(func(v: String) -> bool: return level(v) > .01) and jump < .03, "外の音が聞こえる")
	await stand(n.position + n.basis.z * 14); check(await real(func(): return m.level == 1), "番人に出会えば、曲が鳴る"); await settle(10)
	for v in g.sound.voices: check(level(v) < .002, "曲の間は、外の音が消える " + v)
	var echo: AudioEffectReverb = AudioServer.get_bus_effect(AudioServer.get_bus_index(&"Step"), 1)
	check(echo.wet > .25, "足音が響く %.2f" % echo.wet); eq(Sound.surface(earth, g.walker.pos - earth.position), "stone", "石の床")
	await stand(meadow(earth, Whorl.field(0))); await settle(5); check(echo.wet < .01, "外へ出れば響かない")

# 裏の糸が読む曲や、音の糸が放す曲は、早回しのコマの数でなく、実際の時間で待つ (最長 60 秒)。step が偽なら、ゲームは進めない
func real(ok: Callable, step := true) -> bool:
	var end := Time.get_ticks_msec() + 60000
	while Time.get_ticks_msec() < end:
		if ok.call(): return true
		OS.delay_msec(2); if step: await process_frame
	return false

func music() -> void:
	title = "曲"; for k in Monsters.WARDS: check(Music.GUARD.has(k), k + " の石室に曲がある")
	for d: Array in earth.dwellers: check(d[0].song in Music.LAST, "相手の棲む洞窟に曲がある " + d[0].song)
	eq(Music.OPENING.size(), Music.LAST.size(), "どの曲にも、開始用の曲がある")
	for k in Music.LAST:
		var o: AudioStreamOggVorbis = load("res://sound/song_%s.ogg" % k); check(o.loop and o.loop_offset == 1, "繰り返す " + k); check(Music.LAST[k] + Music.RING < o.beat_count - 1, "最後の一打は、繰り返す前に消える " + k)
		check(k in Music.GUARD.values() or earth.dwellers.any(func(d): return d[0].song == k), "相手の棲む場所 " + k)
	title = "石室の曲"; var m: Music = g.sound.music; var i := range(3).filter(func(q): return Monsters.guard(earth, q) == "石番兵")[0] as int; var n: Node3D = earth.ruins[i]; var mo := g.monsters
	var field := meadow(earth, Whorl.field(0)); var spot := func(z: float) -> Vector3: return n.position + n.basis.z * z
	var door: Vector3 = spot.call(Planet.HALL + 34); var sill: Vector3 = spot.call(Planet.HALL - 2); var hall: Vector3 = spot.call(27)   # 24 m まで寄ると、番人が起きる
	var jump := [0.0]; var last := [0.0]; var met := []; mo.met.connect(func(f: Monsters.Foe, first: bool) -> void: met.append([f.home == n.position, first, f.asleep]))
	var pass_time := func(sec: float) -> void: last[0] = m.level; for q in int(sec * 60): await process_frame; jump[0] = maxf(jump[0], absf(m.level - last[0])); last[0] = m.level
	var quiet := func() -> bool: return m.level == 0 and (not m.player.playing or m.player.stream_paused) and m.still() >= 99
	var at := func() -> float: return m.player.get_playback_position() - 1
	var ward := func() -> Ward: return mo.list.filter(func(f): return f.ward != "" and f.home == n.position)[0]
	m._drop(); mo._back.clear(); mo._known.clear(); mo.clear(); await stand(field); await pass_time.call(2); check(m.song != "stone" and quiet.call(), "野では鳴らない")
	await stand(door); check(await real(func(): return m.song == "stone" and m.player.stream != null), "番人に近づくと読んでおく"); await pass_time.call(2); check(quiet.call(), "入口から見通せても、鳴らない")
	await stand(sill); await pass_time.call(3); check(quiet.call() and met.is_empty() and mo.facing == null and earth.gloom_at(sill) > 0, "入っただけでは鳴らない"); check(ward.call().meets(hall) and not ward.call().meets(sill), "出会うのは、部屋の中ほど")
	await stand(field); await pass_time.call(1); check(quiet.call(), "すぐ出ても鳴らない")
	var t0 := Time.get_ticks_msec(); var since := func() -> float: return (Time.get_ticks_msec() - t0) / 1000.0
	await stand(hall); await pass_time.call(.2); check(m.level == 1 and not quiet.call() and at.call() - Music.OPENING.stone[0] < .5 + since.call(), "瞬間移動で着いても、出会えば、頭からいっぱいに鳴る %.2f (%.1f 秒)" % [m.level, at.call()]); eq(met, [[true, true, true]], "番人が気づく前"); eq(m.still(), -1.0, "鳴っている間")
	# 部屋の境を行き来しても、鳴り直さない
	var play: AudioStreamPlayback = m.player.get_stream_playback(); jump[0] = 0.0
	for q in 4: await stand(sill); await pass_time.call(.5); await stand(hall); await pass_time.call(.5)
	check(m.level == 1 and m.player.get_stream_playback() == play, "部屋の中では途切れない"); for q in 4: await stand(door); await pass_time.call(1); await stand(hall); await pass_time.call(1)
	check(m.player.get_stream_playback() == play and m.level == 1, "境の行き来でも、続きから"); check(jump[0] < .05, "急に変わらない %.3f" % jump[0]); check(met.slice(1).all(func(q): return not q[1]), "初めてなのは一度だけ")
	# 離れると引く。30 秒のうちなら続きから、あとなら頭から
	await stand(door); await pass_time.call(1); eq(m.still(), -1.0, "引いている途中"); await pass_time.call(Music.AWAY); check(quiet.call(), "離れると、数秒で引く"); var kept: float = at.call()
	await pass_time.call(20); await stand(hall); await pass_time.call(1); check(m.player.get_stream_playback() == play and m.level == 1 and at.call() >= kept, "30 秒のうちに戻れば続きから"); await stand(field); await pass_time.call(Music.AGAIN + 2); check(quiet.call(), "離れれば引く"); t0 = Time.get_ticks_msec()
	await stand(hall); await pass_time.call(.2); check(m.player.get_stream_playback() != play and m.level == 1 and at.call() - Music.OPENING.stone[0] < .5 + since.call(), "長く離れて戻れば、頭から %.1f" % at.call()); eq(met[-1], [true, false, true])
	g.mode = g.Mode.FLY; await pass_time.call(.1); check(m.level < 1, "飛び立てば引く"); g.mode = g.Mode.WALK; await pass_time.call(1); eq(m.level, 1.0)
	var w: Ward = ward.call(); w.asleep = false; w.slam = 1e9; w.moves = 1; await pass_time.call(1); jump[0] = 0.0
	var loud: float = m.player.volume_linear; m.hush(4, 0, .03); await pass_time.call(.1); check(m.player.volume_linear == 0 and not m.player.stream_paused, "倒れた瞬間に切る。曲は止めずに回しておく"); await pass_time.call(6); near_eq(m.player.volume_linear / loud, 1, .03, "切っても、また戻る")
	m.hush(6, 0, 1.5, 3); await pass_time.call(.75); check(m.dip > .4 and m.dip < .6, "ゆっくり引く %.2f" % m.dip); await pass_time.call(9); eq(jump[0], 0.0, "戦う間は、そのまま鳴りつづける")
	# 倒すと、最後の一打を残して消え、鳴らないまま。still は、消えてからの秒
	t0 = Time.get_ticks_msec(); w._die(); await frames(3); check(m._ring and absf(at.call() - Music.LAST.stone) < .3 + since.call(), "倒すと、最後の一打へ飛ぶ %.1f" % at.call()); eq(m.still(), -1.0, "引いている途中"); await pass_time.call(Music.RING + .5)
	check(m.level == 0 and m.player.stream_paused and m.still() > 0 and m.still() < 1, "一打のあと消える %.2f" % m.still()); await pass_time.call(10); check(m.level == 0 and m.still() > 10 and m.still() < 12, "鳴らないまま、秒を数える %.1f" % m.still())
	await stand(field); await pass_time.call(1); await stand(hall); await pass_time.call(1); check(m.level == 0 and m.still() > 12, "入り直しても鳴らない")
	var other: Node3D = earth.ruins[range(3).filter(func(q): return q != i)[0]]; await stand(other.position + other.basis.z * 27); check(await real(func(): return m.level == 1) and m.song != "stone", "ほかの石室の曲は鳴る")
	await stand(hall); await pass_time.call(Music.AWAY + 1); check(quiet.call(), "ほかへ行って戻っても、倒されている間は鳴らない")
	# 中にいる間に戻れば、初めてと同じに、頭から
	t0 = Time.get_ticks_msec(); mo._back.clear(); mo.clear(); check(await real(func(): return m.level == 1) and m.song == "stone" and at.call() - Music.OPENING.stone[0] < .5 + since.call(), "戻って来れば、また頭から鳴る %.1f" % at.call()); eq(met[-1], [true, true, true], "復活したあとは、初めてと同じ")
	# 倒した直後に、外へ移っても、残らない
	ward.call()._die(); await frames(2); await stand(field); await pass_time.call(Music.RING + .5); check(m.level == 0 and m.still() < 1 and m.still() >= 0, "倒してすぐ離れても、消える %.1f" % m.still())
	mo._back.clear(); mo.clear(); await stand(hall); check(await real(func(): return m.level == 1), "セーブを開き直すと、また鳴る")
	await stand(field); await pass_time.call(Music.AWAY + 1); check(quiet.call() and m.song == "stone", "しばらくは持っておく"); m._away = Music.KEEP; await frames(2); play = null; check(m.song == "" and m.player.stream == null, "離れたままなら放す"); check(await real(func(): return not ResourceLoader.has_cached("res://sound/song_stone.ogg")), "メモリからも消える")
	mo._back.clear(); mo.clear()

# 開始用の曲: 出会うと鳴り、どこで切れても、二重に鳴らず、止まったままにもならず、戦いの曲の小節の頭へつながる
func opening() -> void:
	title = "開始用の曲"; var m: Music = g.sound.music; eq(Music.opening(""), 0.0, "ない場所では 0"); eq(m.opened(), -1.0); m.join(); eq(m.opened(), -1.0, "鳴っていない時に呼んでも変わらない"); var mo := g.monsters
	var clock := Music.clock; eq([.02, 1.8e13, -.001, 3.0].map(func(v: float) -> float: Music.clock = (func() -> float: return v); return Music.since()), [.02, 0.0, 0.0, 3.0], "ブラウザがまれに返す、あり得ない秒は数えない"); Music.clock = clock
	var n: Node3D = earth.ruins[range(3).filter(func(q): return Monsters.guard(earth, q) == "氷晶兵")[0]]; var hall := n.position + n.basis.z * 27; var door := n.position + n.basis.z * (Planet.HALL + 34); var field := meadow(earth, Planet.latlon(50, 60))
	for k in Music.OPENING: var q: Array = Music.OPENING[k]; var file: AudioStreamOggVorbis = load("res://sound/song_%s_open.ogg" % k); check(not file.loop and file.get_length() > 1 + q[0] + q[1] + .5, "戦いの曲と重なる所まである %.2f" % file.get_length()); check(fmod(q[1], q[2]) == 0 and fmod(q[0], q[2]) == 0, "拍で始まり、拍で終わる")
	var o: Array = Music.OPENING.ice; var head: float = 1 + o[0] + o[1]; var vol := func(i: int) -> float: return db_to_linear((m.player.stream as AudioStreamSynchronized).get_sync_stream_volume(i))
	var alone := func() -> bool: return m.opened() >= 0 and vol.call(1) > .9 and vol.call(0) < .01 and not m.player.stream_paused
	var fight := func() -> bool: return m.opened() < 0 and m.player.playing and not m.player.stream_paused and m.level == 1 and vol.call(1) < .01 and vol.call(0) == 1
	var fresh := func() -> void: mo._back.clear(); mo._known.clear(); mo.clear(); m._drop(); await stand(field); await frames(3)
	# 最後まで鳴れば、自動でつながる。同じ目盛りの上なので、鳴っている所は飛ばない
	await fresh.call(); await stand(door); check(await real(func(): return m.player.stream != null), "近づくと読んでおく"); await stand(hall); await frames(3); check(alone.call() and m.opened() < .6, "出会うと、開始用の曲だけが頭から鳴る %.2f" % m.opened()); var play := m.player.get_stream_playback()
	var late := [0.0]; check(await real(func(): late[0] = maxf(late[0], m.opened()); return m.opened() < 0), "終わる"); check(late[0] > o[1] - .5, "終わりまで鳴る %.2f" % late[0]); check(await real(fight), "戦いの曲へつながる"); check(m.player.get_stream_playback() == play and m.player.get_playback_position() > head - .05, "鳴らし直さずに続く")
	# 出会ってからずっと、桁のあふれた秒が返っても、開始用の曲は切れない
	await fresh.call(); await stand(door); await real(func(): return m.player.stream != null); Music.clock = func() -> float: return 1.8e13
	await stand(hall); await frames(3); check(alone.call() and m.opened() < .6, "桁があふれても、開始用の曲から鳴る %.2f" % m.opened()); await real(func(): return m.opened() > 1 or m.opened() < 0); check(alone.call(), "途中で戦いの曲へ飛ばない %.2f" % m.opened()); Music.clock = clock
	# 途中で飛ばす
	await fresh.call(); await stand(hall); await real(func(): return m.opened() > .5)
	m.join(); var end := m._end; check(end < 2.5 and absf(fmod(end + .001, o[2])) < .01 and end > m.opened(), "次の拍で移る %.3f" % end); m.join(); check(m._end <= end + o[2], "二度呼んでもよい")
	check(await real(func(): return m.opened() < 0), "移る"); near_eq(m.player.get_playback_position(), head, .3, "小節の頭へ跳ぶ"); check(await real(fight), "飛ばしても、戦いの曲が鳴る"); m.join(); check(fight.call(), "終わったあとに呼んでも変わらない")
	# 倒さずに離れて、すぐ戻れば、鳴らし直さない。長く離れれば、場面なしでも、開始用の曲から
	await stand(door); await secs(Music.AWAY + 1); await stand(hall); await frames(3); check(m.opened() < 0 and vol.call(0) == 1, "すぐ戻れば、戦いの曲の続き"); await stand(field); await secs(Music.AGAIN + 1); await stand(hall); await frames(3); check(alone.call(), "長く離れて戻れば、開始用の曲から")
	# 鳴っている途中で出る
	await fresh.call(); await stand(hall); await real(alone); await stand(door); await secs(Music.AWAY + 1); check(m.level == 0 and m.player.stream_paused and m.still() >= 99, "すぐ出れば消える"); await stand(hall); await frames(3); check(m.level > 0 and not m.player.stream_paused, "戻れば続きから"); check(await real(fight), "そのまま戦いの曲へ")
	# 一時停止は、場面と一緒に止まり、続きから鳴る
	await fresh.call(); await stand(hall); await real(func(): return m.opened() > .3); paused = true; await frames(3); var at := m.player.get_playback_position(); check(m.player.stream_paused, "一時停止で止まる"); OS.delay_msec(300); await frames(5); near_eq(m.player.get_playback_position(), at, .05, "進まない"); paused = false; await frames(3); check(not m.player.stream_paused and m.opened() >= 0, "続きから"); check(await real(fight), "そのあと、戦いの曲へ")
	# 瞬間移動で着く: まだ読み終わっていない所から
	await fresh.call(); await stand(hall); check(await real(func(): return m.opened() >= 0), "読めてから鳴る"); check(alone.call(), "開始用の曲だけ"); g.mode = g.Mode.TWEEN; g.set_process(false); await secs(1); check(m.level == 1, "歩いていない場面の間も鳴る"); g.set_process(true); g.mode = g.Mode.WALK
	# 途中で倒せば、最後の一打へ
	await fresh.call(); await stand(hall); await real(alone); mo.list.filter(func(f): return f.ward != "" and f.home == n.position)[0]._die(); await frames(3); check(m.opened() < 0 and m._ring, "途中で倒せば、最後の一打"); await secs(2); check(m.level == 0 and m.still() > 0 and m.still() < 2, "消えて数えはじめる")
	await fresh.call(); mo.clear()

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

# 岩や急な坂で足が宙に浮かない道の向き。歩数を数える間、まっすぐ走り抜けられる所を選ぶ
func lane(at: Vector3) -> Vector3:
	for i in 48:
		var side := at.cross(Vector3.UP).normalized().rotated(at, i * TAU / 48)
		if range(0, 84, 2).all(func(m: int) -> bool:
			var d := (at + side * (m / earth.R)).normalized(); var q := d * (earth.R + earth.ground(d))
			return earth.height(d) > earth.sea + 2 and earth.normal_at(d).dot(d) > .96 and not earth.crags(q).close(q) and earth.push_out(q, .6).distance_to(q) < .01): return side
	check(false, "走り抜けられる道がない"); return at.cross(Vector3.UP).normalized()

func pacing() -> void:   # 揺れの時計をコマ数で進め、混んだパソコンでも同じ結果にする
	title = "歩調"; Walker.clock = func() -> float: return Engine.get_process_frames() * 1000 / 60.0
	await boarded(); await land(earth, meadow(earth, Whorl.field(0)))
	var spot := meadow(earth, Whorl.field(0)); var way := lane(spot); var off := []   # 足の着く所 (揺れの底か頂) からのずれ
	var count := func(keys: Array) -> int:
		await stand(spot); var n := 0; g.walker.facing = way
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
