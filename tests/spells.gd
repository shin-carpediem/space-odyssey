extends "res://tests/play.gd"
# 技の音: どの技も鳴り、合図が見た目の動きと合い、いくら重ねても数と大きさに上限があること。聞こえ方の良し悪しはここでは分からない
var earth: Planet
var heard := []              # [鳴ったコマ, 名前, 世界での位置]
func now() -> int: return Engine.get_process_frames()

func run() -> void:
	await boot(); earth = planet("地球"); g.fauna.wait = 1e9
	g.sound.spells.rang.connect(func(n, at): if n != "wing": heard.append([now(), n, at]))   # 飛び去る鳥の羽音は、技ではない
	await field(); parts(); await swords(); await volley(); await blade(); await meteor(); await each(); await mending(); await pile()

func field() -> void:   # 平らな草原で、130m ほど先を見る
	await land(earth, meadow(earth, Planet.latlon(50, 60)))
	var me := g.walker.pos - earth.position; var d := (me + g.walker.facing.slide(me.normalized()).normalized() * 130).normalized(); await look(d * (earth.R + earth.ground(d)))

func cast(n: String) -> int:
	heard.clear(); g.magic.current = g.magic.spells.filter(func(s): return s.name == n)[0]; g.magic.cast(); return now()
func of(n: String) -> Array: return heard.filter(func(h): return h[1] == n)
func stage() -> Node3D: return get_nodes_in_group("spell").back()

func parts() -> void:
	title = "部品"
	for n in SpellSound.KINDS:
		var a: AudioStream = g.sound.spells._made[n]; var k: int = SpellSound.KINDS[n]
		check(a != null and (k == 1 or a.streams_count == k), n + " の音がある")
		var one: AudioStreamWAV = a if k == 1 else a.get_stream(0); check(one.get_length() > .25 and one.loop_mode == AudioStreamWAV.LOOP_DISABLED, "%s は鳴りきって終わる %.2f" % [n, one.get_length()])

func swords() -> void:
	title = "降る剣"
	cast("万剣降臨"); var s := stage(); var off := []; var known := 0
	for i in 200:
		await process_frame
		for h in heard.slice(known):
			if h[1] in ["stab", "last_stab"]:   # そのとき、どれかの剣の切っ先が、鳴った所の地面にある
				var tips := s.get_children().filter(func(b): return b is MeshInstance3D and b.mesh == Fx.sword() and b.visible).map(func(b): return (s.to_global(b.position + b.basis.y) - h[2]).length() / (s.basis * b.basis.y).length())
				off.append(tips.min())
		known = heard.size()
	var hits := heard.filter(func(h): return h[1] in ["stab", "last_stab"]); var gaps := range(1, hits.size()).map(func(i): return hits[i][0] - hits[i - 1][0])
	check(hits.size() >= 10 and hits.size() <= 22, "ひとつながりに聞こえ、団子にならない数 %d" % hits.size()); check(off.max() < .4, "切っ先が地に触れる瞬間に鳴る。ずれは剣の長さの %.2f 倍まで" % off.max())
	check(gaps.min() >= 3 and gaps.max() <= 14 and gaps.max() > gaps.min(), "間隔は少しずつ違う %s" % [gaps]); eq(hits.back()[1], "last_stab", "最後は重い一打"); eq(of("last_stab").size(), 1, "重い一打は一度だけ")

func volley() -> void:
	title = "光の矢"
	await secs(2); var t0 := cast("光矢奔流"); await secs((Volley.SPAN + .9) / Fx.PACE + .5)
	eq(of("flurry").size(), 1, "風切りは、ひとつながりに一度だけ"); check(of("flurry")[0][0] - t0 <= 3, "生まれはじめる時に鳴る"); near_eq(g.sound.spells._made.flurry.get_length(), (Volley.SPAN + .9) / Fx.PACE, .25, "矢の飛ぶ間と同じ長さ")
	var hits := of("burst"); eq(hits.size(), 2, "当たり始めと、締めの数本"); near_eq((hits[0][0] - t0) / 60.0, lerpf(.5, .8, .1) / Fx.PACE, .1, "初めの一本が届く時に鳴る")

func blade() -> void:
	title = "大刃"
	var ways := []
	for turn in 2:   # 続けて放つと返す刀になる。音も、刃が通る側へ動く
		cast("天断大刃"); var b: Node3D = get_nodes_in_group("blade").back(); var up := (g.walker.pos - earth.position).normalized(); var off := []; var known := 0; var path := []; var gust := []
		var side := func(at: Vector3) -> float: return (at - g.cam.global_position).normalized().dot(g.cam.global_basis.x)   # 画面の右が正
		var voice: Array = g.sound.spells._shots.filter(func(q): return q[0].playing and q[4] == "swing").reduce(func(a, c): return a if a[5] > c[5] else c)
		for i in 130:
			await process_frame
			for h in heard.slice(known): if h[1] == "burst": off.append(b.global_basis.y.slide(up).angle_to((h[2] - b.global_position).slide(up))); path.append(side.call(h[2]))
			known = heard.size()
			if i in [25, 100]: gust.append(side.call(voice[0].global_position))
		var to := signf(path[2] - path[0]); ways.append(to); check((path[1] - path[0]) * to > .02 and (path[2] - path[1]) * to > .02, "当たりは一方へ動く %s" % [path]); check((gust[1] - gust[0]) * to > .1, "風切りも同じ向きへ動く %s" % [gust])
		eq(off.size(), 3, "三度えぐる"); check(off.max() < .25, "刃の向いている先で鳴る。ずれ %.2f" % off.max())
	eq(ways[0], -ways[1], "返す刀では、音も逆へ動く")

func meteor() -> void:
	title = "隕石"
	cast("巨星隕墜")
	while not g.magic.haven._queue.is_empty(): await process_frame   # 近くの街を円で囲むあいだ、隕石は待つ
	var t := now(); var hit := -1; var zone: Array = earth.falling.back(); var rock: Node3D = get_nodes_in_group("meteor").back(); var out := -1
	for i in 420:
		await process_frame
		if out < 0 and rock.visible: out = now()
		if hit < 0 and not earth.falling.has(zone): hit = now()
	eq(heard.map(func(h): return h[1]), ["circle", "push", "fall", "impact"], "陣が開き、押し出され、落ちて、当たる"); near_eq((heard[0][0] - t) / 60.0, 0.0, .05, "陣と同時に")
	near_eq((heard[1][0] - out) / 60.0, 0.0, .06, "岩が出はじめる時にきしむ"); near_eq((heard[2][0] - t) / 60.0, Magic.METEOR.clear, .06, "抜けきって落ちる時に轟く")
	var late: float = (heard[3][0] - hit) / 60.0; check(late > .1 and late < .8, "遠い衝撃は、光より少し遅れて届く %.2f 秒" % late)
	var tail: float = g.sound.spells._made.fall.get_length() - SpellSound.COMING; check(tail > late, "唸りは、衝撃が届くまで続く %.2f" % tail)
	for sec in [4.0, 13.0]:   # 陣が開き、押し出され、落ちて、当たる。落ちる長さが変わっても、轟きは当たる時刻に合う
		heard.clear(); var t0 := now(); g.sound.spells.meteor(g.walker.pos - earth.position, earth, {"circle": 0.0, "push": .5, "fall": 1.0, "hit": 1 + sec}); await secs(1.2 + maxf(sec - SpellSound.COMING, 0))
		eq(heard.map(func(h): return h[1]), ["circle", "push", "fall"], "順に一度ずつ鳴る"); var s: Array = g.sound.spells._shots.filter(func(q): return q[0].playing and q[4] == "fall").reduce(func(a, b): return a if a[5] > b[5] else b)
		near_eq((heard[1][0] - t0) / 60.0, .5, .06); near_eq((of("fall")[0][0] - t0) / 60.0, 1 + maxf(sec - SpellSound.COMING, 0), .06, "%d 秒の落下で、鳴りだす時刻" % sec); check((s[6] != null) == (sec < SpellSound.COMING), "途中から鳴るときは、満ちてくる")

func each() -> void:
	title = "どの技も"
	var own := {"天断大刃": "swing", "次元断裂": "shatter", "岩塊崩落": "crush", "暗黒太陽崩壊": "collapse", "千樹縛鎖": "squeeze"}
	for n in own:
		cast(n); await secs(6.5); check(of(own[n]).size() > 0, n + " だけの音がある"); check(of("flurry").is_empty(), n + " に矢の音は混じらない")
	eq(own.size() + 4, g.magic.spells.size(), "調べていない技がない")

func mending() -> void:
	title = "元へ戻す"
	cast("万象再生"); var t0 := now(); await secs(Magic.MEND.end + .3); near_eq((of("mend_end")[0][0] - t0) / 60.0, Magic.MEND.end, .1, "大地が戻る時に終わる")
	heard.clear(); t0 = now(); var plan := {"rise": 0.0, "flock": 2.0, "build": 5.0, "end": 14.0}   # 長さが変わっても、間が空かず、終わりが合う
	g.sound.spells.mend(g.walker.pos - earth.position, earth, plan); await secs(14.5)
	var gaps := range(1, heard.size()).map(func(i): return heard[i][0] - heard[i - 1][0]); check(gaps.max() <= 125, "長くしても途切れない %.1f 秒" % (gaps.max() / 60.0))
	near_eq((heard.back()[0] - t0) / 60.0, 14.0, .1, "長くしても終わりが合う"); eq(heard.back()[1], "mend_end"); check((of("mend_set")[0][0] - t0) / 60.0 >= 4.9, "組み上がるまで、塊の音はしない")

func pile() -> void:
	title = "重ねる"
	var cap := AudioServer.get_bus_effect(AudioServer.get_bus_index(&"Spell"), 2) as AudioEffectHardLimiter; check(cap != null and cap.ceiling_db <= -6, "技だけで山を抑える")
	var at: Vector3 = g.walker.pos - earth.position; var song := AudioServer.get_bus_index(&"Music"); var exits := range(AudioServer.bus_count).map(func(i): return AudioServer.get_bus_name(AudioServer.get_bus_index(AudioServer.get_bus_send(i))) if i else "")
	eq([AudioServer.get_bus_effect_count(song), AudioServer.get_bus_volume_db(song), exits[song]], [0, 0.0, "Master"], "技が鳴っても、曲の出口は下がらない"); check(g.sound.spells._shots.all(func(s): return s[0].bus == &"Spell"), "技は、みな同じ出口")
	g.sound.spells.warn("creak", at, earth, 4.0); var tell: Array = g.sound.spells._shots.filter(func(s): return s[0].bus == &"Tell"); var lift := AudioServer.get_bus_effect(AudioServer.get_bus_index(&"Tell"), 2) as AudioEffectHardLimiter
	check(tell.size() == 1 and tell[0][0].volume_db <= 3, "前ぶれは別の出口。鳴らし手の上限 (+3 dB) で頭打ちにならない"); eq(lift.pre_gain_db, SpellSound.LIFT, "下げて渡した分を、出口で持ち上げる")
	var vol := Settings.volume; Settings.volume = 1; g.heavens.rain = 1; await secs(2); var most := 0; var same := 0; var peak := -99.0
	for i in 600:
		if i % 12 == 0: cast(["万剣降臨", "光矢奔流", "暗黒太陽崩壊", "次元断裂", "天断大刃", "千樹縛鎖", "岩塊崩落"][i / 12 % 7])
		await process_frame; most = maxi(most, g.sound.spells.playing()); same = maxi(same, g.sound.spells._shots.filter(func(s): return s[0].playing and s[4] == "flurry").size())
		peak = maxf(peak, maxf(AudioServer.get_bus_peak_volume_left_db(0, 0), AudioServer.get_bus_peak_volume_right_db(0, 0)))
	check(most > 6 and most <= SpellSound.MOST, "同時に鳴る数に上限がある %d" % most); check(same <= SpellSound.SAME, "同じ音は重なりすぎない %d" % same)
	check(peak < -4, "雨の中で連発しても割れない。山 %.1f dB" % peak); Settings.volume = vol; g.heavens.rain = 0
	for i in 40: g.sound.spells.hit("squeeze" if i % 2 else "cast", g.cam.global_position, null, .3)
	var n0 := heard.size(); g.sound.spells.hit("impact", g.cam.global_position, null, 2.0); eq(heard.size(), n0 + 1, "枠が埋まっていても、大きな衝撃は鳴る")
	Settings.mute = true; await secs(3); check(AudioServer.is_bus_mute(0), "消音なら技も鳴らない"); Settings.mute = false
