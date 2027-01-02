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
	eq(Array(range(1, AudioServer.bus_count)).map(func(i): return String(AudioServer.get_bus_name(i))), ["Out", "Step", "Spell", "Cast", "Music"], "出口の名")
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
	var spot := meadow(earth, Planet.latlon(50, 60))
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
		if grass == Vector3.ZERO and eco == Planet.Eco.GRASS: grass = d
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
	var s: Sound = g.sound; var sites := earth.pools.duplicate(); sites.sort_custom(func(a, b): return a.might < b.might); var big: Falls.Site = sites[-1]; var wee: Falls.Site = sites[0]
	var hear := func(q: Falls.Site, off: Vector3) -> Array:   # 霧の真ん中から off (滝の節の向き) だけ離れた、地面の上の耳
		var dir: Vector3 = (q.node.transform * (q.node.transform.affine_inverse() * q.feet[2] + off)).normalized(); var me: Vector3 = dir * (earth.R + earth.wade(dir) + 1.7)
		s._fall = null; s._cascade(earth, me, 1)
		return [want("fall_low"), want("fall_high")]
	check(sites.size() == 5 and big.might > .9 and wee.might < .2, "滝ごとに大きさが違う %s" % [sites.map(func(q): return snappedf(q.might, .01))])
	for q: Falls.Site in sites:
		var who: String = q.node.get_meta("name"); var near: Array = hear.call(q, Vector3(0, 0, 8)); var mid: Array = hear.call(q, Vector3(0, 0, 90)); var far: Array = hear.call(q, Vector3(0, 0, 200))
		check(near[0] > mid[0] and mid[0] > far[0] and far[0] > .01 and far[0] < .15 and far[1] == 0 and near[1] > .25, "%s: 遠くでは低い音だけがかすかで、足もとで高い音が重なる %s %s %s" % [who, near, mid, far]); eq(hear.call(q, Vector3(0, 0, 400)), [0.0, 0.0], who + ": 遠ければ聞こえない")
		check(near.max() * db_to_linear(Sound.AROUND) <= db_to_linear(s.voices.fall_low.player.max_db) * 1.001, who + ": 頭打ちにならない")
		var dips := 0.0; var best := 0.0
		for d in range(300, 7, -4): var v: float = hear.call(q, Vector3(0, 0, d))[0]; best = maxf(best, v); if v > 0: dips = maxf(dips, linear_to_db(best / v))
		check(dips < 1, "%s: 正面から近づく間、音が小さくなる所がない (%.2f dB)" % [who, dips])
		var back: Array = hear.call(q, Vector3(0, 0, -60)); check(back[1] < Sound.splash(60, q.might) * .5 and back[0] > .05, "%s: 崖の裏では、高い音だけがこもる %s" % [who, back])
	var tops := sites.map(func(q): return hear.call(q, Vector3(0, 0, 8))[0]); check(tops[-1] > tops.slice(0, -1).max() and tops[-1] > tops[0] * 1.2, "大きい滝ほど大きい %s" % [tops])
	hear.call(wee, Vector3(0, 0, 8)); var thin: float = s.voices.fall_low.player.pitch_scale; hear.call(big, Vector3(0, 0, 8)); check(s.voices.fall_low.player.pitch_scale < thin * .75, "大きい滝ほど低い")
	check(s.voices.fall_low.player.position.distance_to(earth.position + big.feet[2]) < 60, "霧の立つ所から聞こえる")
	var was: Array = hear.call(big, Vector3(0, 0, 30)); var w := earth.grand; w.strike(big.node.transform * (big.node.mesh.get_aabb().get_center() + Vector3.UP * 10), 60); await real(func(): w.settle(true); return w._busy.is_empty()); earth.rocks.tick(big.node.position); await frames(5)
	var now: Array = hear.call(big, Vector3(0, 0, 30)); check(absf(now[0] - was[0]) < was[0] * .55 and now[0] > 0, "崖が欠けても、滝の音は続く %s %s" % [was, now])
	for q: Falls.Site in sites: await stand(q.dir * earth.R); await frames(60); check(want("waves") < .05, "滝つぼでは、波の音がしない %s %.2f" % [q.node.get_meta("name"), want("waves")])
	await boarded(); await fly_at(earth, (big.feet[2] as Vector3).normalized(), 60); await settle(1); check(g.mode == Game.Mode.FLY and want("fall_low") > .05, "鳥の背でも、近ければ聞こえる %.3f" % want("fall_low"))
	await land(earth, meadow(earth, Planet.latlon(50, 60))); await settle(4); check(level("fall_low") < .002, "離れれば消える")

func hall() -> void:
	title = "石室"
	var n: Node3D = earth.ruins[0]; await stand(n.position + n.basis.z * 14); await settle(8)
	for v in g.sound.voices: check(level(v) < .002, "外の音が消える " + v)
	var echo: AudioEffectReverb = AudioServer.get_bus_effect(AudioServer.get_bus_index(&"Step"), 1)
	check(echo.wet > .25, "足音が響く %.2f" % echo.wet); eq(Sound.surface(earth, g.walker.pos - earth.position), "stone", "石の床")
	await stand(meadow(earth, Planet.latlon(50, 60))); await settle(5); check(echo.wet < .01, "外へ出れば響かない")

# 裏の糸が読む曲や、音の糸が放す曲は、早回しのコマの数でなく、実際の時間で待つ (最長 60 秒)。step が偽なら、ゲームは進めない
func real(ok: Callable, step := true) -> bool:
	var end := Time.get_ticks_msec() + 60000
	while Time.get_ticks_msec() < end:
		if ok.call(): return true
		OS.delay_msec(2); if step: await process_frame
	return false

func music() -> void:
	title = "遺構の曲"; for k in Monsters.WARDS: check(Music.GUARD.has(k) and Music.LAYERS.all(func(l): return ResourceLoader.exists("res://sound/%s_%s.ogg" % [Music.GUARD[k], l])), k + " の石室に曲がある")
	title = "石室の曲"; var m: Music = g.sound.music; var i := range(3).filter(func(q): return Monsters.guard(earth, q) == "石番兵")[0] as int; var n: Node3D = earth.ruins[i]
	var field := meadow(earth, Planet.latlon(50, 60)); var inside := n.position + n.basis.z * 27;   # 24m まで寄ると、番人が起きる
	m._drop(); var door := n.position + n.basis.z * (Planet.HALL + 34)
	var jump := [0.0]; var last := [0.0]
	var pass_time := func(sec: float) -> void: last[0] = m.level; for q in int(sec * 60): await process_frame; jump[0] = maxf(jump[0], absf(m.level - last[0])); last[0] = m.level
	var deaf := func() -> bool: return not m.player.playing or m.player.stream_paused
	g.monsters._back.clear(); g.monsters.clear(); await stand(field); await pass_time.call(2); check(m.song != "stone" and m.level == 0 and deaf.call(), "野では鳴らない")
	await stand(door); check(await real(func(): return m.player.stream != null), "入口のそばで読んでおく"); eq([m.song, m.level], ["stone", 0.0], "まだ鳴らない")
	eq((m.player.stream as AudioStreamSynchronized).stream_count, 3, "三つの層")
	var size := {}; for q in 3: var o: AudioStreamOggVorbis = (m.player.stream as AudioStreamSynchronized).get_sync_stream(q); check(o.loop and o.loop_offset == 1, "繰り返す"); size[o.beat_count] = 1
	eq(size.size(), 1, "層の長さはどれも同じ")
	await stand(n.position + n.basis.z * (Planet.HALL + 6)); await pass_time.call(12); check(m.level > .15 and m.level < .35, "入口の手前から、小さく聞こえる %.2f" % m.level); check(Music.place(earth, n.position - n.basis.z * (Planet.HALL + 6))[1] == 0, "裏手では聞こえない"); await stand(door); await pass_time.call(10); check(m.level == 0, "離れれば消える")
	var t0 := Time.get_ticks_msec(); await stand(inside); await pass_time.call(.5); check(m.level > .95 and not deaf.call() and m.player.get_playback_position() < 1.3 + (Time.get_ticks_msec() - t0) / 1000.0, "入ると、頭からすぐ、ふつうの大きさで鳴る %.2f (%.1f 秒の所)" % [m.level, m.player.get_playback_position()]); await pass_time.call(12); check(m.level > .5 and not deaf.call() and m.heat < .01, "奥で鳴る。番人が眠っている間は静か %.2f" % m.level)
	# 戸口を行き来しても、頭から鳴り直さない
	var play: AudioStreamPlayback = m.player.get_stream_playback(); jump[0] = 0.0
	for q in 4: await stand(door); await pass_time.call(1.5); await stand(inside); await pass_time.call(1.5)
	check(m.player.get_stream_playback() == play and m.level > .1, "戸口の行き来で途切れない"); check(jump[0] < .06, "急に変わらない %.3f" % jump[0])
	await stand(door); await pass_time.call(14); check(m.level == 0 and m.player.stream_paused, "出れば止まる"); await stand(inside); await pass_time.call(8); check(m.player.get_stream_playback() != play and not deaf.call() and m.level > .95, "長く離れて戻れば、また頭から"); jump[0] = 0.0
	var w: Ward = g.monsters.list.filter(func(f): return f.ward != "" and f.home == n.position)[0]
	w.asleep = false; w.slam = 1e9; await pass_time.call(6); check(m.heat > .4 and m.heat < .5, "目を覚ますと、拍が重なる %.2f" % m.heat)
	w.moves = 1; await pass_time.call(6); check(m.heat > .95, "攻めてくると、戦いの曲になる %.2f" % m.heat)
	var loud: float = m.player.volume_linear; m.hush(.8, .25); await pass_time.call(.5); near_eq(m.player.volume_linear / loud, .25, .03, "止まりの間は薄くなる"); await pass_time.call(2); near_eq(m.player.volume_linear / loud, 1, .03, "過ぎれば戻る")
	m.hush(4, 0, .03); await pass_time.call(.1); check(m.player.volume_linear == 0 and not deaf.call(), "倒れた瞬間に切る。曲は止めずに回しておく"); await pass_time.call(6); near_eq(m.player.volume_linear / loud, 1, .03, "切っても、また戻る")
	m.hush(6, 0, 1.5, 3); await pass_time.call(.75); check(m.dip > .4 and m.dip < .6, "ゆっくり引く %.2f" % m.dip); await pass_time.call(9)
	check(jump[0] < .02, "つなぎ目がない %.3f" % jump[0]); eq(m.still(), -1.0, "戦う間は、曲が鳴っている")
	# 倒すと、最後の一打を残して消え、鳴らないまま。still は、消えてからの秒
	var won := func(what: String) -> void: check(m.level == 0 and deaf.call() and m.still() > 90, what + " %.1f" % m.still())
	t0 = Time.get_ticks_msec(); w._die(); await frames(3); check(m._ring and not deaf.call() and absf(m.player.get_playback_position() - 1 - Music.LAST.stone) < .3 + (Time.get_ticks_msec() - t0) / 1000.0, "倒すと、最後の一打へ飛ぶ %.1f" % m.player.get_playback_position()); eq(m.still(), -1.0, "引いている途中"); await pass_time.call(Music.RING + .5)
	check(m.level == 0 and deaf.call() and m.still() > 0 and m.still() < 1, "一打のあと消える %.2f" % m.still()); await pass_time.call(10); check(m.level == 0 and m.still() > 10 and m.still() < 12, "鳴らないまま、秒を数える %.1f" % m.still())
	await stand(door); await pass_time.call(1); check(m.still() > 11, "戸口でも、外へ漏れない"); await stand(field); await pass_time.call(1); eq(m.still(), -1.0, "離れた野では数えない"); await stand(inside); await pass_time.call(1); check(m.level == 0 and deaf.call() and m.still() > 12, "入り直しても鳴らない")
	var other: Node3D = earth.ruins[range(3).filter(func(q): return q != i)[0]]; await stand(other.position + other.basis.z * 27); await pass_time.call(1); eq(m.still(), -1.0, "ほかの石室は、今までどおり"); check(m.song != "stone" and await real(func(): return m.level > .9), "ほかの石室の曲は鳴る")
	await stand(inside); await pass_time.call(9); won.call("ほかへ行って戻っても、倒されている間は鳴らない")
	# 中にいる間に戻れば、頭から
	t0 = Time.get_ticks_msec(); g.monsters._back.clear(); g.monsters.clear(); check(await real(func(): return m.level > .9) and m.song == "stone" and m.player.get_playback_position() < 1.3 + (Time.get_ticks_msec() - t0) / 1000.0, "戻って来れば、また頭から鳴る %.1f" % m.player.get_playback_position()); eq(m.still(), -1.0)
	# 倒した直後に、外へ移っても、残らない
	g.monsters.list.filter(func(f): return f.ward != "" and f.home == n.position)[0]._die(); await frames(2); await stand(field); await pass_time.call(Music.RING + .5); check(m.level == 0 and deaf.call() and m.still() == -1, "倒してすぐ離れても、消える")
	# セーブを開き直すと、相手は戻っている
	g.monsters._back.clear(); g.monsters.clear(); await stand(inside); check(await real(func(): return m.level > .9), "また鳴る")
	w = g.monsters.list.filter(func(f): return f.ward != "" and f.home == n.position)[0]; w.asleep = false; w.slam = 1e9; w.moves = 1; await pass_time.call(8); check(m.heat > .9, "ふたたび戦う")
	await stand(field); await pass_time.call(14); check(m.level == 0 and m.heat < .05, "離れると静まる"); check(m.song == "stone", "しばらくは持っておく"); m._away = Music.KEEP; await frames(2); play = null; check(m.song == "" and m.player.stream == null, "離れたままなら放す"); check(await real(func(): return not ResourceLoader.has_cached("res://sound/stone_calm.ogg")), "メモリからも消える")
	title = "倒した一打"; for k in Music.LAST: var o: AudioStreamOggVorbis = load("res://sound/%s_fight.ogg" % k); check(Music.LAST[k] + Music.RING < o.beat_count - 1, "繰り返す前に消える " + k); check(k in Music.GUARD.values() or earth.dwellers.any(func(d): return d[0].song == k), "相手の棲む場所 " + k)
	title = "洞窟の曲"; var u: Node3D = earth.wonders.filter(func(q): return q.get_meta("name") == "ウルル")[0]; var c := Cave.new(u, [Vector4(0, 3, 40, 4), Vector4(0, 3, 0, 4)] as Array[Vector4]); var mid := u.transform * Vector3(0, 3, 10)
	earth.caves.append(c); eq(Music.place(earth, mid)[0], "", "名のない洞窟は鳴らない"); c.song = "stone"; eq(Music.place(earth, mid), ["stone", 1.0], "名を書けば鳴る")
	check(await real(func(): m.tick(earth, mid, true, 0); return m.player.stream != null, false), "洞窟の曲を読み終わる")
	for q in 60 * 8: m.tick(earth, mid, true, 1 / 60.0)
	check(m.song == "stone" and m.level > .8, "洞窟の曲が立ち上がる %.2f" % m.level);
	earth.caves.erase(c); g.monsters._back.clear(); g.monsters.clear(); await stand(field); await pass_time.call(14)

# 開始用の曲: どこで切れても、二重に鳴らず、止まったままにもならない
func opening() -> void:
	title = "開始用の曲"; var m: Music = g.sound.music; eq(m.opening("stone"), 0.0, "ない場所では 0"); eq(m.opened(), -1.0)
	var n: Node3D = earth.ruins[range(3).filter(func(q): return Monsters.guard(earth, q) == "氷晶兵")[0]]; var inside := n.position + n.basis.z * 27; var field := meadow(earth, Planet.latlon(50, 60)); var door := n.position + n.basis.z * (Planet.HALL + 34)
	var o: Array = Music.OPENING.ice; var vol := func(i: int) -> float: return db_to_linear((m.player.stream as AudioStreamSynchronized).get_sync_stream_volume(i))
	var alone := func() -> bool: return m.opened() >= 0 and vol.call(3) > .9 and range(3).all(func(i): return vol.call(i) < .01) and not m.player.stream_paused
	var normal := func() -> bool: return m.opened() < 0 and m.player.playing and not m.player.stream_paused and m.level > .9 and vol.call(3) < .01 and vol.call(0) > .4
	var fresh := func() -> void: g.monsters._back.clear(); g.monsters.clear(); m._drop(); m._asked = 0; await stand(field); await frames(3)
	var file: AudioStreamOggVorbis = load("res://sound/ice_open.ogg"); check(not file.loop and file.get_length() > 1 + o[0] + o[1] + .5, "ふつうの曲と重なる所まである %.2f" % file.get_length()); check(fmod(o[1], o[2]) == 0 and fmod(o[0], o[2]) == 0, "拍で始まり、拍で終わる")
	# 最後まで鳴れば、自動でつながる。同じ目盛りの上なので、鳴っている所は飛ばない
	await fresh.call(); eq(m.opening("ice"), o[1], "長さを返す"); await stand(inside); check(await real(func(): return m.opened() > .3), "頭から鳴る"); check(alone.call(), "開始用の曲だけが鳴る %s" % [range(4).map(vol)]); var play := m.player.get_stream_playback()
	var late := [0.0]; check(await real(func(): late[0] = maxf(late[0], m.opened()); return m.opened() < 0), "終わる"); check(late[0] > o[1] - .5, "終わりまで鳴る %.2f" % late[0]); check(await real(normal), "ふつうの曲へつながる"); check(m.player.get_stream_playback() == play and m.player.get_playback_position() > 1 + o[0] + o[1] - .05, "鳴らし直さずに続く")
	# 途中で飛ばす
	await fresh.call(); m.opening("ice"); await stand(inside); await real(func(): return m.opened() > .5); m.join(); var end := m._end; check(end < 2.5 and absf(fmod(end + .001, o[2])) < .01 and end > m.opened(), "次の拍の頭で移る %.3f" % end); m.join(); check(m._end <= end + o[2], "二度呼んでもよい"); check(await real(normal), "飛ばしても、ふつうの曲が鳴る"); m.join(); check(normal.call(), "終わったあとに呼んでも変わらない")
	# 頼んだ直後、鳴る前に飛ばす
	await fresh.call(); m.opening("ice"); m.join(); await stand(inside); check(await real(normal), "鳴る前に飛ばせば、ふつうの曲"); check(m.player.get_playback_position() < o[0], "頭から")
	# 鳴っているうちに、もう一度頼む
	m.opening("ice"); check(await real(alone), "ふつうの曲の途中からでも、開始用の曲だけになる"); m.opening("ice"); await frames(30); check(await real(func(): return alone.call() or normal.call()), "重ねて頼んでも一つ")
	# 入ってすぐ出る。戻れば、ふつうに鳴る
	await fresh.call(); m.opening("ice"); await stand(inside); await real(alone); await stand(door); await secs(10); check(m.level == 0 and m.player.stream_paused and m.opened() < 0, "すぐ出れば消える"); await stand(inside); check(await real(normal), "戻れば、ふつうの曲")
	# 一時停止は、場面と一緒に止まり、続きから鳴る
	await fresh.call(); m.opening("ice"); await stand(inside); await real(func(): return m.opened() > .3); paused = true; await frames(3); var at := m.player.get_playback_position(); check(m.player.stream_paused, "一時停止で止まる"); OS.delay_msec(300); await frames(5); near_eq(m.player.get_playback_position(), at, .05, "進まない"); paused = false; await frames(3); check(not m.player.stream_paused and m.opened() >= 0, "続きから"); check(await real(normal), "そのあと、ふつうの曲へ")
	# 瞬間移動で着く: まだ読み終わっていない所から。鳴っている間に、ほかへ移る
	await fresh.call(); m._drop(); await stand(inside); m.opening("ice"); check(await real(func(): return m.opened() >= 0), "読めてから鳴る"); check(alone.call(), "開始用の曲だけ"); await stand(field); await secs(10); check(m.level == 0 and m.opened() < 0 and m.player.stream_paused, "野へ移れば消える")
	# 中へ入らなければ、取りやめる。場面の間は、歩いていなくても鳴る。倒せば、最後の一打へ
	await fresh.call(); m.opening("ice"); await secs(2); await stand(inside); check(await real(normal), "入らないまま過ぎた頼みは、残らない")
	await fresh.call(); m.opening("ice"); await stand(inside); await real(alone); g.mode = g.Mode.TWEEN; g.set_process(false); await secs(1); check(m.opened() >= 0 or normal.call(), "歩いていない場面の間も鳴る"); g.set_process(true); g.mode = g.Mode.WALK
	await fresh.call(); m.opening("ice"); await stand(inside); await real(alone); g.monsters.list.filter(func(f): return f.ward != "" and f.home == n.position)[0]._die(); await frames(3); check(m.opened() < 0 and m._ring, "途中で倒せば、最後の一打"); await secs(2); check(m.level == 0 and m.still() > 0, "消えて数えはじめる")
	m.opening("ice"); await secs(2); check(m.level == 0, "倒されている間は、頼んでも鳴らない"); await fresh.call(); await secs(12)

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
	await boarded(); await land(earth, meadow(earth, Planet.latlon(50, 60)))
	var spot := meadow(earth, Planet.latlon(50, 60)); var way := lane(spot); var off := []   # 足の着く所 (揺れの底か頂) からのずれ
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
