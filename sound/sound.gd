class_name Sound extends Node
# 音。まわりの様子を毎コマ読んで、それぞれの音の大きさをゆっくり動かす。音の素は sound/make.py が作る。
# どの音も 0 から満ち、0 へ引いてから止まる。鳴りっぱなしにはせず、黙っている間を挟む。
# 出口 (default_bus_layout.tres): Out = 外の音 (船の中ではこもる)、Step = 足音 (石室では響く)、Spell = 技 (重なっても、ここで山を抑える)、Music = 閉じた場所の曲 (技が鳴る間は下がる)、Master = 全体。山は抑える

# 全体の大きさ (dB)。環境音と足音の釣り合いは、この二つだけで決める (技は spells.gd の LEVEL)。上げ下げするときは、山の抑え (default_bus_layout.tres の二つの ceiling_db) も同じだけ動かす
const AROUND := 12.0
const STEPS := 9.0

# 一つの鳴りつづける音
class Voice:
	var player := AudioStreamPlayer.new()
	var name := ""
	var level := 0.0         # 今の大きさ
	var want := 0.0          # 向かう先
	var rest := 0.0          # 黙る長さの目安 (秒)。0 なら休まない
	var awake := false
	var wait := 0.0          # 鳴く・黙るが入れ替わるまで
	func _init(bus: StringName, quiet := 0.0) -> void:
		player.bus = bus; rest = quiet; wait = randf_range(.1, .35) * quiet
	func tune(n: String) -> void:
		name = n; player.stream = Sound.loop(n)
	func tick(dt: float, pace: float) -> void:
		if rest > 0:
			wait -= dt
			if wait <= 0: awake = not awake; wait = rest * randf_range(.5, .9) if awake else rest * randf_range(.7, 1.5)
		var to := want if awake or rest == 0 else 0.0
		level = move_toward(lerpf(level, to, 1 - exp(-dt / pace)), to, dt * .002)
		if level > .0005:
			if not player.playing: player.play(1 + randf() * (player.stream.get_length() - 2.5))   # 毎回同じ所からは始めない
			player.volume_linear = level * db_to_linear(AROUND)
		elif player.playing: player.stop()

const SHARED := ["wind_low", "wind_high", "leaves", "waves", "rain", "insects", "lava"]
const FIELD := 24            # まわりの土地を見る点の数。一度に二点ずつ見る
const STEP_BUS := &"Step"
var g: Game
var spells: SpellSound       # 技の音。外から呼ぶのは hit、meteor、mend だけ
var music: Music             # 閉じた場所の曲
var voices := {}             # 名前 → Voice。own は、その星だけの音
var steps := {}              # 地面 → AudioStreamPlayer
var gain := 0.0              # 全体の大きさ
var _t := _breeze()        # 風の波の時計。音が通るまでは進まない
var _heard := false          # 音が一度でも通ったか
var _field := []             # 点ごとの [水か, 森の濃さ]
var _at := 0
var _was := Vector3.INF      # ひとコマ前の足の位置 (星の座標)
var _beat := 0               # 頭の揺れの、いくつめの底と頂か。偶数が底
var _since := 1.0            # 前の一歩からの秒数
var _air := 0.0              # 宙にいる秒数
var _hall := 0.0             # 石室の奥にいる度合い
var _deep := 0.0             # それが向かう先
var _look := 0.0             # 次にまわりを見るまで
var _open := 1.0             # 外の音の通り。船の中で 0
var _away := false           # よそ見をしている
var _hidden: JavaScriptObject

static var _loops := {}
static func loop(n: String) -> AudioStream:
	if not _loops.has(n): _loops[n] = load("res://sound/%s.%s" % [n, "wav" if n in ["cabin", "wind_low"] else "ogg"])
	return _loops[n]

func _init(game: Game) -> void:
	g = game; process_mode = PROCESS_MODE_ALWAYS   # 一時停止中も、音量を耳で確かめられるように
	for n in SHARED: _voice(n, &"Out", 40.0 if n == "insects" else 0.0).tune(n)
	_voice("cabin", &"Master").tune("cabin")
	_voice("own", &"Out", 36.0)
	for h in Themes.INFO: if h != "earth": loop(h)   # 着いた瞬間に読み込んで画面が止まらないように
	for s in ["grass", "soil", "stone", "snow", "water"]:
		var p := AudioStreamPlayer.new(); p.stream = cut(load("res://sound/step_%s.wav" % s)); p.bus = STEP_BUS; p.max_polyphony = 4
		add_child(p); steps[s] = p
	spells = SpellSound.new(g); add_child(spells); music = Music.new(g); add_child(music)
	for i in FIELD: _field.append([0.0, 0.0])
	AudioServer.set_bus_volume_linear(0, 0)

func _ready() -> void:
	if OS.has_feature("web"):   # タブを隠すとコマが止まり、音だけが残る。止まる前に消す
		_hidden = JavaScriptBridge.create_callback(func(_a): _hush())
		JavaScriptBridge.get_interface("document").addEventListener("visibilitychange", _hidden)

func _exit_tree() -> void:
	if _hidden: JavaScriptBridge.get_interface("document").removeEventListener("visibilitychange", _hidden)

func _notification(w: int) -> void:
	if w == NOTIFICATION_APPLICATION_FOCUS_OUT: _away = true
	elif w == NOTIFICATION_APPLICATION_FOCUS_IN: _away = false

func _voice(n: String, bus: StringName, rest := 0.0) -> Voice:
	var v := Voice.new(bus, rest); voices[n] = v; add_child(v.player)
	return v

# count 個ぶん並んだ録りを切り分ける。続けて同じものは出ず、高さと強さも毎回少し違う
static func cut(all: AudioStreamWAV, count := 6) -> AudioStreamRandomizer:
	var out := AudioStreamRandomizer.new(); out.random_pitch = 1.09; out.random_volume_offset_db = 2.0
	var size := all.data.size() / count / 2 * 2
	for i in count:
		var one := AudioStreamWAV.new(); one.format = all.format; one.mix_rate = all.mix_rate; one.data = all.data.slice(i * size, (i + 1) * size)
		out.add_stream(-1, one)
	return out

func _hush() -> void:
	gain = 0; AudioServer.set_bus_volume_linear(0, 0)

func _process(dt: float) -> void:
	dt = minf(dt, .05); if _heard: _t += dt
	# ブラウザは、最初に触れられるまで音を通さない。通っていない間は 0 に留め、通ってからゆっくり満ちる
	if AudioServer.get_time_since_last_mix() > .5: _hush()
	else:
		_heard = true; var to := 0.0 if Settings.mute or _away else clampf(Settings.volume, 0, 1)
		gain = lerpf(gain, to, 1 - exp(-dt / (.25 if to < gain or gain > .1 else 1.5)))
		if absf(gain - to) < .001: gain = to
		AudioServer.set_bus_volume_linear(0, gain)
	AudioServer.set_bus_mute(0, gain <= 0)
	if g.near == null: return
	_look -= dt
	if _look <= 0: _look = 1 / 15.0; _listen()   # まわりを見るのは毎秒 15 回。大きさは毎コマなめらかに動かす
	_hall = lerpf(_hall, _deep, 1 - exp(-dt / .6)); _open = move_toward(_open, float(g.on_foot()), dt / 1.5)
	for n in voices: voices[n].tick(dt, 1.4 if n in ["wind_low", "own", "insects", "rain"] else .8)
	_muffle(g.near.body.atmo == Color.BLACK)
	spells.surround(g.near.body.atmo == Color.BLACK, _open, _hall)
	music.tick(g.near, g.cam.position - g.near.position, g.on_foot(), dt)
	if not get_tree().paused: _walk(dt)

# --- まわりの音 ---
func _listen() -> void:
	var p := g.near; var foot := g.on_foot(); var me := g.cam.position - p.position; var up := me.normalized()
	var tall := me.length() - p.R - maxf(p.sea, 0)       # 海面からの高さ
	var thick := smoothstep(p.R * .3, p.R * .06, tall) if p.landable and p.body.atmo != Color.BLACK else 0.0   # 空気の濃さ
	for i in 2: _probe(p, up)
	_deep = p.gloom_at(me) if foot and p.landable else 0.0
	var out := thick * (1 - _hall)
	var gust := _gust(_t); var storm := maxf(g.heavens.gale, g.heavens.rain * .5)
	var high := smoothstep(25, 260, tall if foot else tall * .7)
	var blow := clampf(.1 + .5 * high + .7 * storm, 0, 1)   # 風の強さ
	var sea := 0.0; var wood := 0.0
	for f in _field: sea += f[0] / FIELD; wood += f[1] / FIELD
	var low := smoothstep(90, 10, me.length() - p.R - (p.ground(up) if p.landable else 0.0))   # 地面の近さ
	var rain := smoothstep(.05, .8, g.heavens.rain)
	_aim("wind_low", out * lerpf(.4, 1, blow) * smoothstep(.15 - blow * .4, .9, gust) * .75)
	_aim("wind_high", out * smoothstep(.3, 1, blow) * lerpf(.35, 1, gust) * .65)
	_aim("leaves", out * low * wood * lerpf(smoothstep(.25, 1, gust), 1, storm) * lerpf(.55, .8, blow))
	_aim("waves", out * low * smoothstep(0, .35, sea) * lerpf(1, .35, smoothstep(.7, 1, sea)) * .5)
	_aim("rain", out * rain * .55)
	var night := smoothstep(.02, -.15, up.dot((g.star.position - g.cam.position).normalized())) if g.star else 0.0
	var alive := p.body.type == "terra" and p.body.tree >= 0 and absf(up.y) < .8
	_aim("insects", out * low * night * float(alive) * (1 - rain) * (1 - p.dusk_at(me)) * (1 - sea) * .28)
	var fire := 0.0; for n in p.wonders: if n.has_meta("lava"): fire = maxf(fire, smoothstep(230, 60, me.distance_to(n.position + n.basis.y * clampf((me - n.position).dot(n.basis.y), 0, 150))))   # 火山の軸からの近さ
	_aim("lava", out * fire * .5)
	# その星だけの音。空気のない星では、足の裏から伝わる
	var own: Voice = voices.own; var key := p.body.theme if p.landable and not p.body.map else ""
	if own.name != key and own.level < .0005:
		own.name = key
		if key != "": own.tune(key); own.player.pitch_scale = lerpf(.9, 1.1, fposmod(p.body.seed * .618, 1))   # 同じ文明の星でも、星ごとに高さが違う
	var reach := thick if p.body.atmo != Color.BLACK else float(foot)
	_aim("own", reach * low * (1 - _hall) * .32 if key != "" and own.name == key else 0.0)
	_aim("cabin", (1 - _open) * lerpf(.2, .3, clampf(g.ship.speed / 2000, 0, 1)))

# 風の強まりと凪の波。0〜1
static func _gust(t: float) -> float: return .5 + .5 * sin(t * .23 + 2 * sin(t * .071))
# 旅は風の吹いている時に始まる: これから 20 秒は凪にならない時を、波の中から選ぶ。そのあとは、いつもの波のまま凪も来る
static func _breeze() -> float:
	var t := randf() * 2000
	while range(21).any(func(s): return _gust(t + s) < .6): t = randf() * 2000
	return t

func _aim(n: String, v: float) -> void: voices[n].want = v

func _muffle(airless: bool) -> void:   # 船の中と、空気のない星では、高い音が届かない
	var out: AudioEffectLowPassFilter = AudioServer.get_bus_effect(AudioServer.get_bus_index(&"Out"), 0)
	out.cutoff_hz = 420 * pow(14000.0 / 420, _open)
	var bus := AudioServer.get_bus_index(STEP_BUS)
	var step: AudioEffectLowPassFilter = AudioServer.get_bus_effect(bus, 0); step.cutoff_hz = 500.0 if airless else 14000.0
	var echo: AudioEffectReverb = AudioServer.get_bus_effect(bus, 1); echo.wet = .3 * _hall

# まわりの土地: 12・35・80m の輪に並ぶ 24 点を、一度に二点ずつ見る
func _probe(p: Planet, up: Vector3) -> void:
	_at = (_at + 1) % FIELD
	if not p.landable: _field[_at] = [0.0, 0.0]; return
	var side := up.cross(Vector3(.3, .8, .5)).normalized().rotated(up, _at * TAU / 8 + _at / 8 * .26)
	var d: Vector3 = (up + side * float([12, 35, 80][_at / 8]) / p.R).normalized(); var h := p.height(d); var trees := 0.0
	if p.body.gem: _field[_at] = [0.0, 0.0]; return   # 波も葉もない
	if p.body.tree >= 0 and not p.in_city(d, 0) and not p.razed(d): trees = {Planet.Eco.FOREST: 1.0, Planet.Eco.EDGE: .5, Planet.Eco.WETLAND: .2}.get(p.ecotope(d), 0.0)
	_field[_at] = [float(p.body.has_sea() and h < p.sea), trees]

# --- 足音 ---
func _walk(dt: float) -> void:
	if g.mode != Game.Mode.WALK or not g.near.landable: _was = Vector3.INF; return
	var w := g.walker; var at := w.pos - g.near.position; var moved := at.distance_to(_was); _was = at
	_since += dt
	var pace := minf(moved / maxf(dt, .001), w.vel.length())   # 地面が沈んだり盛り上がったりして動かされるだけなら、足音はしない
	# 頭の揺れ (約 0.57 秒で一往復) の底で足が着く。歩幅は約 4m なので、走る速さでは昇りきった所でも、もう一方の足が着く
	var beat := floori((Walker.sway() + PI / 2) / PI); var lands := beat != _beat if pace > 10 else beat >> 1 != _beat >> 1; _beat = beat
	if moved > 4: _air = 0; return   # 扉をくぐったなど
	if not w.grounded: _air += dt; return
	if _air > .2: _air = 0; _step(at, 1.4); return   # 着地
	_air = 0
	if lands and pace > 1 and w.dodging <= 0 and _since > .1: _step(at, lerpf(.75, 1.15, clampf((pace - 4) / 11, 0, 1)))

func _step(at: Vector3, force: float) -> void:
	_since = 0
	var p: AudioStreamPlayer = steps[surface(g.near, at)]
	p.volume_linear = .3 * force * db_to_linear(STEPS); p.play()

# 足もとの地面: grass / soil / stone / snow / water。at は星の座標
static func surface(p: Planet, at: Vector3) -> String:
	var up := at.normalized(); var r := at.length() - p.R
	for n in p.ruins:   # 遺構の床・基壇・参道
		if n.position.distance_to(at) > 100: continue
		var l: Vector3 = n.basis.inverse() * (at - n.position)
		if Vector2(l.x, l.z).length() < Planet.HALL + 15 or absf(l.x) < 7.5 and l.z > 0 and l.z < Planet.HALL + 45: return "stone"
	if p.body.gem: return "stone"   # 海まで固まった結晶
	var rock := p.crags(at).tread(at)
	if rock != "": return "water" if r < p.water(up) - .05 else rock   # 自然遺産と野の岩の上
	var h := p.height(up)
	if p.body.has_sea() and h < p.water(up) - .05 and r < p.water(up) + .5: return "water"
	if p.in_city(up, 0) or p.body.theme == "machine": return "stone"
	var eco := p.ecotope(up)
	var top: Color = p.body.cols[2]
	if eco == Planet.Eco.SNOW and minf(top.r, minf(top.g, top.b)) > .8: return "snow"
	if eco in [Planet.Eco.SNOW, Planet.Eco.ALPINE] or p.normal_at(up).dot(up) < .82: return "stone"
	return "grass" if p.body.type in ["terra", "exotic"] and eco in [Planet.Eco.GRASS, Planet.Eco.EDGE, Planet.Eco.WETLAND] else "soil"
