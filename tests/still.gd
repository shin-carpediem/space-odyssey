extends "res://tests/play.gd"
# 閉じた場所の、場所の音: 入ってから出会うまでと、離れて曲が引いたあとは、いつも鳴る。倒せば、曲と倒れる音が消えてから黙り、少しして戻る。遺構では外と同じ音、洞窟と別世界ではその場所の音。
# 出入り、瞬間移動、相手の戻り、セーブの開き直しでも、曲が残ったり、無音のままになったりしない。聞こえ方の良し悪しはここでは分からない
# 石番兵の遺構と洞窟はここ、氷晶兵と鋼球兵の遺構は still_ruin.gd、水晶の大空洞と別世界は still_far.gd。PLACE=void などで一か所だけ
var p: Planet; var s: Sound; var m: Music; var field: Vector3

func places() -> Array: return ["stone", "canyon", "void"]
func run() -> void:
	var only := OS.get_environment("PLACE")
	for q: String in [only] if only else places():
		await fresh(); await one(q)
	if not only or only == "stone": await saved()

func fresh(saving := false) -> void:
	_pin = Vector3.INF; await boot(saving); if not process_frame.is_connected(hold_here): process_frame.connect(hold_here)
	g.fauna.wait = 1e9; p = planet("地球"); s = g.sound; m = s.music; field = meadow(p, Planet.latlon(50, 60)); await land(p, field)

# 外の音と場所の音が、出口でどれだけ鳴っているか
func out_bus() -> float: return AudioServer.get_bus_volume_linear(AudioServer.get_bus_index(&"Out"))
func loudest(names: Array) -> float: return names.map(func(n): return s.voices[n].level).max() * out_bus()
func outside() -> float: return loudest(["wind_low", "wind_high", "leaves", "grass", "waves", "rain"])
func wind() -> float: return loudest(["wind_low"])   # 比べる時は、場所と時刻で揺れる草や葉でなく、同じ風を見る
func real(ok: Callable) -> bool: return await built(ok)
func windy() -> void: s._t = 0.0; while Sound._gust(s._t) < .8: s._t += .5   # 風の吹いている時をそろえて比べる
func steady(sec: float) -> void: for i in int(sec * 60): windy(); await process_frame   # 同じ風のまま待つ

func cave(song: String) -> Cave: return p.dwellers.filter(func(d: Array) -> bool: return d[0].song == song)[0][0]
func ruin(song: String) -> int: return range(3).filter(func(i: int) -> bool: return Music.GUARD[Monsters.guard(p, i)] == song)[0]

# その場所の奥に留まる。相手が起きて攻めても、動かされない
func enter(song: String) -> void:
	if song in Music.GUARD.values(): var d := (p.ruins[ruin(song)].position + p.ruins[ruin(song)].basis.z * 18).normalized(); await spot(d * (p.R + p.ground(d))); return
	if song == "lumen": p.lumen.make(); p.lumen.show_(g, true); await spot(p.lumen.transform * p.lumen.in_town(Lumen.FIELD + Vector3(0, 0, 14)).origin); return
	if song == "sky": p.aloft.sky.on = true; await spot(p.aloft.transform * Aloft.on(Aloft.FIELD + Vector3(-18, 0, 0)).origin); return
	if song == "gears": p.works.make(true)
	var c := cave(song); var all := 0.0; for k in c.path.size() - 1: all += c._at(k).distance_to(c._at(k + 1))
	var at := c.along(all - 6)
	if _pin == Vector3.INF or c.into(_pin) < 0: await edge(song); await secs(1)   # 相手の支度は、近づいてから始まる
	var f := foe(song) as Denizen; if f and await real(f.prepared): for i in int(all - 18): if f.meets(c.along(18 + i)): at = c.along(18 + i); break   # 出会う所まで
	await spot(at)
# 中に入ったが、まだ相手に出会わない所
func edge(song: String) -> void:
	if song in Music.GUARD.values(): var d := (p.ruins[ruin(song)].position + p.ruins[ruin(song)].basis.z * 33).normalized(); await spot(d * (p.R + p.ground(d)))
	elif song == "lumen": p.lumen.make(); p.lumen.show_(g, true); await spot(p.lumen.transform * p.lumen.in_town(Vector3(0, 1, Lumen.FAR - 30)).origin)
	elif song == "sky": p.aloft.sky.on = true; await spot(p.aloft.transform * Aloft.on(Vector3(15, Aloft.TOP, 0)).origin)   # 昇る石の上には立たない。下へ運ばれる
	else:
		if song == "gears": p.works.make(true)
		await spot(cave(song).along(18))
func leave(song: String) -> void:
	if song == "lumen": p.lumen.show_(g, false)
	if song == "sky": p.aloft.sky.on = false
	await stand(field)
# 入口の外の、相手の戻る所。遠くへ行っていただけでは、中へ着いた時に相手はいない
func near_door(song: String) -> void:
	var at: Vector3; var out: Vector3
	if song in Music.GUARD.values(): var n: Node3D = p.ruins[ruin(song)]; at = n.position; out = n.basis.z
	else: at = cave(song).mouth; out = cave(song).out
	await stand(at + out.slide(at.normalized()).normalized() * (Planet.HALL + 45)); await secs(1)
# 床の当たりに頼らず、その所に留める
var _pin := Vector3.INF
func spot(at: Vector3) -> void: _pin = at; hold_here(); await frames(2)   # 別世界は、そこにいないと見ると、すぐ閉じる
func hold_here() -> void: if _pin != Vector3.INF: g.walker.pos = p.position + _pin; g.walker.vel = Vector3.ZERO; g.walker.rise = 0; g.walker.grounded = true
func stand(pos: Vector3) -> void: _pin = Vector3.INF; await super(pos)

func foe(song: String) -> Monsters.Foe:
	var key := "%d:%d:%d" % [p.sys_id, p.body.index, ruin(song)] if song in Music.GUARD.values() else "cave:%d" % p.dwellers.find_custom(func(d: Array) -> bool: return d[0].song == song)
	var got := g.monsters.list.filter(func(f: Monsters.Foe) -> bool: return f.ward == key and f.dying < 0); return got[0] if got else null

func slay(f: Monsters.Foe) -> void:
	if f is Ward: f._die()
	else: f.stage = 3; f.act = ""; f.hp = 0; f.dying = 0; (f as Denizen).wounded()

func one(song: String) -> void:
	var old := song in Music.GUARD.values(); title = "場所の音 " + song
	if old: await near_door(song)   # 遺構では、すぐ外と比べる
	await secs(3); await steady(8); var free := wind()
	check(free > .05, "野では風が聞こえる %.3f" % free); eq(out_bus(), 1.0, "外では、出口を絞らない")
	# 入ってから出会うまで: 場所の音だけ
	var mine: Array = Sound.ROOMS.get(song, {}).keys(); var hush := func() -> bool: return m.level == 0 and g.monsters.facing == null and m.still() >= 99
	await edge(song); await steady(10); check(hush.call() and out_bus() > .99, "入っただけでは、曲は鳴らない"); await back(song, free, mine, 1.05)
	await enter(song); check(await real(func(): return foe(song) != null and m.level > .9), "出会えば、曲が鳴る %.2f" % m.level); await secs(8)
	check(s._hall > .95, "奥にいる %.2f" % s._hall); check(outside() < .01 and s._room == "", "曲の間、外の音は聞こえない %.3f" % outside())
	# 倒さずに離れる: 曲が引けば、場所の音に戻る
	await leave(song); await frames(5); await edge(song); await secs(Music.AWAY + 1); await steady(8); check(hush.call(), "離れると、曲が引く"); await back(song, free, mine, 1.05); await enter(song); check(await real(func(): return m.level > .9), "また出会えば鳴る"); await secs(8); check(s._room == "", "場所の音は引く")
	# 倒してから、音が戻るまで
	await down_(song, old); await secs(1.5)
	var hushed := 0.0; var jump := 0.0; var was := out_bus()
	for i in 300: if m.still() < Sound.PAUSE: await frames(1); hushed = maxf(hushed, out_bus())
	check(hushed < .01, "間は、足音と響きだけ %.3f" % hushed); check(s._hall > .95, "部屋の響きは残る")
	windy(); for i in 600: if m.still() < Sound.PAUSE + Sound.RETURN + 3: await frames(1); jump = maxf(jump, absf(out_bus() - was)); was = out_bus()
	check(out_bus() > .99 and jump < .02, "ゆっくり戻る %.2f、一コマでは %.3f まで" % [out_bus(), jump]); eq(m.level, 0.0, "曲は鳴らない"); await steady(6)
	await back(song, free, mine)
	# 入口から出る。跳ねずに外の音へつながる
	if old:
		var n: Node3D = p.ruins[ruin(song)]; jump = 0; var last := outside()
		for i in 240: windy(); await stand(n.position + n.basis.z * lerpf(18, Planet.HALL + 30, i / 240.0)); jump = maxf(jump, absf(outside() - last)); last = outside()
		await secs(2); check(jump < .02, "戸口を跳ねずに抜ける %.3f" % jump); check(not AudioServer.is_bus_effect_enabled(AudioServer.get_bus_index(&"Out"), 0), "外では、こもらない")
	# 入り直す: 黙らず、すぐ場所の音
	await leave(song); await secs(6); eq(s._room, "", "離れれば、場所の音はない"); check(out_bus() > .99, "外の音が出る"); await enter(song); var low := 1.0
	for i in 180: await frames(1); low = minf(low, out_bus())
	check(low > .99 and m.still() > Sound.PAUSE and m.level == 0, "入り直しても黙らず、曲も鳴らない %.2f" % low); await steady(6); await back(song, free, mine)
	# 中にいる間に時がたっても、そのまま。出て戻れば、相手がいて、曲が頭から鳴り、場所の音は引く
	g.monsters._clock += Monsters.AGAIN + 1; await secs(2); check(foe(song) == null and m.level == 0 and s._room != "", "中にいる間は戻らず、場所の音のまま")
	await leave(song); await secs(6); await near_door(song); await enter(song); check(await real(func(): return foe(song) != null and m.level > .9), "戻ったあとに入ると、曲が鳴る"); await secs(8); check(s._room == "" and outside() < .01 and mine.all(func(n: String) -> bool: return s.voices[n].level < .01), "場所の音は引いている")
	# 倒した直後に離れる: 黙ったままにも、曲が残りもしない
	slay(foe(song)); await frames(20); await leave(song); windy(); await secs(7); check(m.level == 0 and out_bus() > .99 and outside() > .05, "倒してすぐ離れれば、外の音 %.3f" % outside())
	await enter(song); await until(func(): return m.still() > 9, 40); check(out_bus() > .99 and s._room != "" and m.level == 0, "戻れば、場所の音")
	await leave(song)
	# 開始用の曲の途中で倒しても、静かな間に入るのは、倒れる音のあと
	if old: return   # 番人は、音を立てずに崩れる
	g.monsters._clock += Monsters.AGAIN + 1; await secs(6); await near_door(song); await enter(song); check(await real(func(): return foe(song) != null and m.opened() >= 0), "開始用の曲から始まる")
	await down_(song, false); check(m.opened() < 0, "戦いの曲へは移らない"); await leave(song)

# 倒す。曲、倒れる音、静かな間の順になるか
func down_(song: String, old: bool) -> void:
	var dead := foe(song); slay(dead); check(await until(func(): return m.still() >= 0, 4), "曲が消える")
	var early := false
	for i in 1800:
		if m.still() > 0: early = not old and (is_instance_valid(dead) or s.spells.rest > .05); break
		await frames(1)
	check(m.still() > 0 and not early, "倒れる音が終わってから、静かな間を数える")

func back(song: String, free: float, mine: Array, most := .95) -> void:
	if song in Music.GUARD.values():
		check(wind() > free * .6 and wind() < free * most, "外と同じ音が、少し小さく聞こえる %.3f、外では %.3f" % [wind(), free]); check(AudioServer.is_bus_effect_enabled(AudioServer.get_bus_index(&"Out"), 0), "少しこもる")
	elif song == "gears": check(out_bus() > .99 and p.works.get_children().any(func(n): return n is AudioStreamPlayer3D and n.playing), "歯車と湯気の音が戻る")
	else: check(mine.any(func(n: String) -> bool: return s.voices[n].player.playing) and loudest(mine) > .04, "場所の音が鳴る %.3f" % loudest(mine)); check(loudest(["leaves", "grass", "waves", "rain"]) < .01, "外の音は入らない")

# 倒して保存し、開き直す。倒した記録はセーブに残らないので、相手は戻っていて、曲が頭から鳴る
func saved() -> void:
	title = "開き直す"; var home := OS.get_environment("SO_TEST_HOME"); if home == "" or not OS.get_user_data_dir().begins_with(home): check(false, "本物のセーブを守るため tests/run.sh から実行すること"); return
	await fresh(true); await enter("stone"); check(await real(func(): return foe("stone") != null and m.level > .9), "曲が鳴る"); slay(foe("stone")); await until(func(): return m.still() > 2, 6); check(out_bus() < .01, "間の途中で"); g.progress.save(); check(FileAccess.file_exists(Progress.SAVE), "保存する")
	await fresh(true); await frames(5); check(out_bus() > .99 and m.still() >= 99 and m.level == 0, "開き直すと、間も曲も残っていない"); windy(); await secs(6); check(outside() > .05, "外の音が聞こえる %.3f" % outside())
	await enter("stone"); check(await real(func(): return foe("stone") != null and m.level > .9 and m.song == "stone"), "相手が戻っていて、曲が頭から鳴る"); await secs(3); eq(s._room, "", "場所の音は重ならない")
