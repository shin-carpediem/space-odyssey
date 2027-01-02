class_name Sound extends Node
# 音。まわりの様子を毎コマ読んで、それぞれの音の大きさをゆっくり動かす。音の素は sound/make.py が作る。
# どの音も 0 から満ち、0 へ引いてから止まる。風は強まっては凪ぐ。凪の間も、風と葉ずれをごく小さく残す (CALM)。
# 出口 (default_bus_layout.tres): Out = 外の音、Step = 足音 (石室では響く)、Spell = 技と、水晶のように場所が鳴らす音 (重なっても、ここで山を抑える)、Cast = そのうち技だけ、Music = 閉じた場所の曲 (Cast が鳴る間は下がる)、Master = 全体。山は抑える

# 全体の大きさ (dB)。環境音と足音の釣り合いは、この二つだけで決める (技は spells.gd の LEVEL)。上げ下げするときは、山の抑え (default_bus_layout.tres の二つの ceiling_db) も同じだけ動かす
const AROUND := 12.0
const STEPS := 9.0

# 一つの鳴りつづける音
class Voice:
	var player: Node         # AudioStreamPlayer。向きのある音は AudioStreamPlayer3D
	var name := ""
	var level := 0.0         # 今の大きさ
	var want := 0.0          # 向かう先
	func _init(bus: StringName, aimed := false) -> void:
		if aimed: player = AudioStreamPlayer3D.new(); player.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED; player.attenuation_filter_db = 0; player.max_db = 6   # 左右だけを任せ、遠さは自分で決める。6 dB より大きくは鳴らせない (level なら .5)
		else: player = AudioStreamPlayer.new()
		player.bus = bus
	func tune(n: String) -> void:
		name = n; player.stream = Sound.loop(n)
	func tick(dt: float, pace: float) -> void:
		level = move_toward(lerpf(level, want, 1 - exp(-dt / pace)), want, dt * .002)
		if level > .0005:
			if not player.playing: player.play(1 + randf() * (player.stream.get_length() - 2.5))   # 毎回同じ所からは始めない
			player.volume_linear = level * db_to_linear(AROUND)
		elif player.playing: player.stop()

const SHARED := ["wind_low", "wind_high", "leaves", "waves", "rain", "lava"]
const CALM := {"wind_low": .024, "wind_high": .037, "leaves": .04, "grass": .04}   # 凪の底の大きさ。wind_high は、低い音の出ないスマホのスピーカーのため。風の時より 20 dB 以上小さく、静かだが外にいると分かるくらい
const LAWN := [Planet.Eco.GRASS, Planet.Eco.EDGE, Planet.Eco.WETLAND]   # 草むらの土地
# 閉じた場所で、曲が鳴っていない間の音 (出会うまでと、倒したあと)。曲の名 → 音の名と大きさ。遺構は外の音、歯車の街はそこで回る物の音 (world/works.gd) が鳴るので、ここにはない。"way" は、棲むもののいない通り道
const ROOMS := {"way": {"cavern": .12}, "canyon": {"cavern": .17}, "void": {"lava": .18, "cavern": .1}, "crystal_hall": {"crystal": .1, "cavern": .1}, "lumen": {"glow": .13}, "sky": {"wind_low": .2, "wind_high": .1}}
const DRIPS := {"crystal_hall": 3.0, "lumen": 7.0}   # しずくの落ちる間 (秒) のめやす
const PAUSE := 3.5           # 曲も倒れる音も消えてから、足音と響きだけにしておく秒
const RETURN := 4.0          # そのあと、まわりの音が入るまでの秒
const INDOORS := .7          # 石室の中で聞く、外の音の大きさ
const FALLS := ["fall_low", "fall_high"]   # 滝の轟きと、足もとで砕ける水
const FIELD := 24            # まわりの土地を見る点の数。一度に二点ずつ見る
const STEP_BUS := &"Step"
var g: Game
var spells: SpellSound       # 技の音。外から呼ぶのは hit、meteor、mend だけ
var music: Music             # 閉じた場所の曲
var voices := {}             # 名前 → Voice
var steps := {}              # 地面 → AudioStreamPlayer
var gain := 0.0              # 全体の大きさ
var _t := _breeze()        # 風の波の時計。音が通るまでは進まない
var _heard := false          # 音が一度でも通ったか
var _field := []             # 点ごとの [水か, 森の濃さ, 草むらか]
var _at := 0
var _was := Vector3.INF      # ひとコマ前の足の位置 (星の座標)
var _beat := 0               # 頭の揺れの、いくつめの底と頂か。偶数が底
var _since := 1.0            # 前の一歩からの秒数
var _air := 0.0              # 宙にいる秒数
var _hall := 0.0             # 石室の奥にいる度合い
var _deep := 0.0             # それが向かう先
var _calm := 1.0             # 閉じた場所で、まわりの音をどれだけ出すか。倒した直後の間だけ 0 へ引く
var _room := ""              # 曲の代わりに場所の音を鳴らしている所の、曲の名。遺構は "ruin"、曲が鳴っていれば ""
var _drop := 0.0             # 次のしずくまで
var _seen := [0.0, 0.0, 0.0, 0.0, 0.0]   # 滝の足もとの五か所が、見通せるか
var _fall: Falls.Site        # いま聞いている滝
var _eye := 0                # いま見通しを調べる所
var _look := 0.0             # 次にまわりを見るまで
var _away := false           # よそ見をしている
var _hidden: JavaScriptObject

static var _loops := {}
static func loop(n: String) -> AudioStream:
	if not _loops.has(n): _loops[n] = load("res://sound/%s.%s" % [n, "wav" if n in ["wind_low", "fall_low"] else "ogg"])
	return _loops[n]

func _init(game: Game) -> void:
	g = game; process_mode = PROCESS_MODE_ALWAYS   # 一時停止中も、音量を耳で確かめられるように
	for n in SHARED: _voice(n, &"Out").tune(n)
	for n in ["cavern", "glow", "crystal"]: _voice(n, &"Out").tune(n)
	for n in FALLS + ["grass"]: _voice(n, &"Out", true).tune(n)
	for s in ["grass", "soil", "stone", "snow", "water"]:
		var p := AudioStreamPlayer.new(); p.stream = cut(load("res://sound/step_%s.wav" % s)); p.bus = STEP_BUS; p.max_polyphony = 4
		add_child(p); steps[s] = p
	spells = SpellSound.new(g); add_child(spells); music = Music.new(g); add_child(music)
	for i in FIELD: _field.append([0.0, 0.0, 0.0])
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

func _voice(n: String, bus: StringName, aimed := false) -> Voice:
	var v := Voice.new(bus, aimed); voices[n] = v; add_child(v.player)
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
	_hall = lerpf(_hall, _deep, 1 - exp(-dt / .6))
	for n in voices: voices[n].tick(dt, 1.4 if n in ["wind_low", "rain"] else .8)
	_quiet(dt); _muffle(g.near.body.atmo == Color.BLACK)
	spells.surround(g.near.body.atmo == Color.BLACK, _hall)
	music.tick(g.near, g.cam.position - g.near.position, g.on_foot(), dt)
	if not get_tree().paused: _walk(dt)

# --- まわりの音 ---
func _listen() -> void:
	var p := g.near; var foot := g.on_foot(); var me := g.cam.position - p.position; var up := me.normalized()
	var tall := me.length() - p.R - maxf(p.sea, 0)       # 海面からの高さ
	var thick := smoothstep(p.air * .3, p.air * .06, tall) if p.landable and p.body.atmo != Color.BLACK else 0.0   # 空気の濃さ
	var ear := up
	if _room == "ruin": for n in p.ruins: if n.position.distance_to(me) < Planet.HALL + 2: ear = (n.position + n.basis.z * (Planet.HALL + 45)).normalized()   # 石室では、戸口の先の土地の音が届く
	for i in 2: _probe(p, ear)
	_deep = p.gloom_at(me) if foot and p.landable else 0.0
	var c := p.cave_at(me) if _deep > 0 else null; var where := "" if _deep == 0 else "ruin" if c == null else c.song if c.song else "way"
	_room = where if where == "way" or music.still() > PAUSE * .5 else ""   # 倒したあとは、曲が消えきって、間に入ってから用意する。満ちるのは _quiet が決める
	var out := thick * (lerpf(1, INDOORS, _hall) if _room == "ruin" else 1 - _hall)
	var gust := _gust(_t); var storm := maxf(g.heavens.gale, g.heavens.rain * .5)
	var high := smoothstep(25, 260, tall if foot else tall * .7)
	var rush := 0.0 if foot else smoothstep(20, 420, g.bird.speed)   # 飛ぶ速さで切る風
	var blow := clampf(.1 + .5 * high + .7 * storm + .8 * rush, 0, 1)   # 風の強さ
	var sea := 0.0; var wood := 0.0; var lawn := 0.0
	for f in _field: sea += f[0] / FIELD; wood += f[1] / FIELD; lawn += f[2] / FIELD
	var low := smoothstep(90, 10, me.length() - p.R - (p.ground(up) if p.landable else 0.0))   # 地面の近さ
	var rain := smoothstep(.05, .8, g.heavens.rain)
	var turf := low * lawn; var breeze := maxf(smoothstep(.1, .9, gust), storm); p.sway(breeze)   # 草の揺れと葉のすれる音は、同じ風で強まる
	_aim("wind_low", out * maxf(lerpf(.4, 1, blow) * smoothstep(.15 - blow * .4, .9, gust) * .75 * lerpf(1, .6, turf * (1 - blow)), CALM.wind_low * _breath(_t)))
	_aim("wind_high", out * maxf(smoothstep(.3, 1, blow) * lerpf(lerpf(.35, 1, gust), 1, rush) * (.65 + .5 * rush), CALM.wind_high * _breath(_t) * (1 - maxf(maxf(wood, sea), turf))))   # 森と岸と草むらには、葉と波の高い音がある
	_aim("leaves", out * low * wood * maxf(lerpf(smoothstep(.25, 1, gust), 1, storm) * lerpf(.55, .8, blow), CALM.leaves * _breath(_t + 40)))
	_rustle(up, out * turf, breeze)
	_aim("waves", out * low * smoothstep(0, .35, sea) * lerpf(1, .35, smoothstep(.7, 1, sea)) * .5)
	_aim("rain", out * rain * .55)
	var fire := 0.0; for n in p.wonders: if n.has_meta("lava"): fire = maxf(fire, smoothstep(230, 60, me.distance_to(n.position + n.basis.y * clampf((me - n.position).dot(n.basis.y), 0, 150))))   # 火山の軸からの近さ
	_aim("lava", out * fire * .5)
	_cascade(p, me, out)
	var here: Dictionary = ROOMS.get(_room, {}); for n in ["cavern", "glow", "crystal"]: _aim(n, 0)
	for n: String in here: voices[n].want = maxf(voices[n].want if n in SHARED else 0.0, here[n] * _hall * lerpf(.45, 1, _gust(_t * .7 + n.length() * 40)))   # 音ごとに違う波で、ゆっくり満ち引きする。くり返しが耳につかないように

# 倒したあとの間と、まわりの音の戻り。曲が消えたら 1 秒で引き、倒れる音が終わってから PAUSE 秒黙って、RETURN 秒で満ちる。外では、いつも出す
func _quiet(dt: float) -> void:
	var still := music.still(); var to := 1.0 if still < 0 else smoothstep(PAUSE, PAUSE + RETURN, still)
	_calm = move_toward(_calm, lerpf(1, to, _hall), dt / (1.0 if still >= 0 and still < PAUSE else 2.0))
	var bus := AudioServer.get_bus_index(&"Out"); AudioServer.set_bus_volume_linear(bus, _calm)
	var shut := _hall if _room == "ruin" else 0.0; AudioServer.set_bus_effect_enabled(bus, 0, shut > .01)   # 石室の厚い壁ごしに、外の音がこもる
	(AudioServer.get_bus_effect(bus, 0) as AudioEffectLowPassFilter).cutoff_hz = 14000 * pow(4200.0 / 14000, shut)
	_drop -= dt
	if _drop > 0 or not DRIPS.has(_room) or _calm < .5 or _hall < .5 or get_tree().paused: return
	_drop = DRIPS[_room] * randf_range(.35, 1.9); var me := g.cam.position - g.near.position; var up := me.normalized()
	spells.hit("drip", me + up.cross(Vector3(.3, .8, .5)).normalized().rotated(up, randf() * TAU) * randf_range(8, 30), g.near, randf_range(.03, .09), randf_range(.8, 1.25))

# 草むらの音。風の波 (leaf.gdshader の gust) が通って、草が大きく傾いた時に鳴る。左右の耳の側を別々に見るので、波と一緒に草むらを渡っていく
func _rustle(up: Vector3, amount: float, breeze: float) -> void:
	var eye := g.cam.position; var right := g.cam.basis.x; var l := lean(eye - right * 15, g.clock); var r := lean(eye + right * 15, g.clock)
	_aim("grass", amount * maxf(minf(breeze * (l + r) * .4, .5), CALM.grass * _breath(_t + 80)))
	voices.grass.player.position = eye + (right.cross(up) + right * clampf((r - l) / (l + r) * 2, -.8, .8)) * 200
# その所の草が、風の波でどれだけ強くすれるか。.08〜1。波は leaf.gdshader の gust と同じ式で、見えている草が傾くほど大きい
static func lean(at: Vector3, clock: float) -> float:
	var t := fmod(clock, 3600) * .25; return pow(.6 + .8 * _vnoise(Vector3(at.x * .02 + t, at.z * .02 + t, at.y * .02)), 3) / 2.744
static func _vnoise(p: Vector3) -> float:   # noise.gdshaderinc と同じ
	var i := p.floor(); var f := p - i; f = f * f * (Vector3.ONE * 3 - 2 * f); var out := 0.0
	for k in 8:
		var c := Vector3(k & 1, k >> 1 & 1, k >> 2); var w := (Vector3.ONE - c) + (2 * c - Vector3.ONE) * f
		var h := (i + c) * .1031; h -= h.floor(); h += Vector3.ONE * h.dot(Vector3(h.z, h.y, h.x) + Vector3.ONE * 31.32); out += fposmod((h.x + h.y) * h.z, 1) * w.x * w.y * w.z
	return out

# 滝の音。霧の立つ所 (cascade.gd の veil) から聞こえる。低い轟きは遠くまで届き、砕ける高い音は足もとだけ。崖が欠けても、水と霧の立つ所は動かない
func _cascade(p: Planet, me: Vector3, out: float) -> void:
	var site: Falls.Site = null; var far := 420.0   # 崖の上や、幅の広い滝の端からでも、足もとまで 300 m を取りこぼさない
	for s in p.pools: var d: float = me.distance_to(s.dir * (p.R + s.level)); if d < far: far = d; site = s
	if site == null: for n in FALLS: _aim(n, 0)
	if site == null: return
	var n := site.node; var feet := site.feet; var mid := Vector3.ZERO; var sum := 0.0; var clear := 0.0; far = INF
	for i in feet.size() if site != _fall else 1:
		_eye = (_eye + 1) % feet.size(); var open := float(_hears(p, me, feet[_eye] + n.basis.y * minf(site.form.lip * .35, 20)))
		_seen[_eye] = open if site != _fall else move_toward(_seen[_eye], open, feet.size() / 15.0 / 2.5)   # 隠れる、出るは、2.5 秒かけて移る
	_fall = site   # 光線は、一度に一本。落ちる水の中ほどを見る。足もとだけを見ると、滝つぼの低い岸にも隠れてしまう
	for i in feet.size():   # 近い所ほど重く数える。一本の線でつないで、その線までの近さを測る
		var at: Vector3 = feet[i]; var near := 1 / (at.distance_squared_to(me) + 400); mid += at * near; sum += near; clear += _seen[i] * near
		if i: far = minf(far, me.distance_to(Geometry3D.get_closest_point_to_segment(me, feet[i - 1], at)))
	clear /= sum; var big := site.might; var l := n.transform.affine_inverse() * me; var off := Vector2(l.x, l.z) - site.form.heart
	if l.y < site.form.lip and off.length() < site.form.edge(atan2(off.x, off.y)) + 8: clear *= .5   # 落ちる水の幕の裏
	var ahead := smoothstep(-.3, .5, off.normalized().y)   # 1 なら崖の正面の側、0 なら裏
	_aim("fall_low", out * loud(far, big) * lerpf(.9, 1, clear) * lerpf(.78, 1, ahead)); _aim("fall_high", out * splash(far, big) * lerpf(.12, 1, clear))
	for k in 2: var v: AudioStreamPlayer3D = voices[FALLS[k]].player; v.position = p.position + mid / sum; v.pitch_scale = lerpf([1.25, 1.12][k], [.8, .9][k], big); v.panning_strength = smoothstep(8, 90, far)   # 大きい滝ほど低い。足もとでは、まわりじゅうから聞こえる
# 足もとから far m での大きさ。big は滝の大きさ 0〜1
static func loud(far: float, big: float) -> float: return lerpf(.42, .6, big) * 35 / (35 + far) * smoothstep(lerpf(300, 380, big), lerpf(130, 200, big), far)
static func splash(far: float, big: float) -> float: return lerpf(.36, .5, big) * smoothstep(lerpf(90, 130, big), 0, far) ** 2
func _hears(p: Planet, me: Vector3, at: Vector3) -> bool:
	var far := me.distance_to(at); if p.rocks.reach(me, me.direction_to(at), far) < far - 3: return false
	return [.2, .4, .6, .8].all(func(k: float) -> bool: var q := me.lerp(at, k); return q.length() > p.R + p.ground(q.normalized()) - 1)   # 土地のかげ

# 風の強まりと凪の波。0〜1
static func _gust(t: float) -> float: return .5 + .5 * sin(t * .23 + 2 * sin(t * .071))
# 凪の底の、ゆっくりした揺れ。.55〜1。一定の雑音に聞こえないように
static func _breath(t: float) -> float: return .775 + .225 * sin(t * .8 + 2 * sin(t * .19))
# 旅は風の吹いている時に始まる: これから 20 秒は凪にならない時を、波の中から選ぶ。そのあとは、いつもの波のまま凪も来る
static func _breeze() -> float:
	var t := randf() * 2000
	while range(21).any(func(s): return _gust(t + s) < .6): t = randf() * 2000
	return t

func _aim(n: String, v: float) -> void: voices[n].want = v

func _muffle(airless: bool) -> void:   # 空気のない星では、足音の高い所が届かない
	var bus := AudioServer.get_bus_index(STEP_BUS)
	var step: AudioEffectLowPassFilter = AudioServer.get_bus_effect(bus, 0); step.cutoff_hz = 500.0 if airless else 14000.0
	var echo: AudioEffectReverb = AudioServer.get_bus_effect(bus, 1); echo.wet = .3 * _hall

# まわりの土地: 12・35・80m の輪に並ぶ 24 点を、一度に二点ずつ見る
func _probe(p: Planet, up: Vector3) -> void:
	_at = (_at + 1) % FIELD
	if not p.landable: _field[_at] = [0.0, 0.0, 0.0]; return
	var side := up.cross(Vector3(.3, .8, .5)).normalized().rotated(up, _at * TAU / 8 + _at / 8 * .26)
	var d: Vector3 = (up + side * float([12, 35, 80][_at / 8]) / p.R).normalized(); var h := p.height(d); var trees := 0.0; var turf := 0.0
	if p.body.gem: _field[_at] = [0.0, 0.0, 0.0]; return   # 波も葉もない
	if not p.built(d) and not p.razed(d):
		var eco := p.ecotope(d)
		if p.body.tree >= 0: trees = {Planet.Eco.FOREST: 1.0, Planet.Eco.EDGE: .5, Planet.Eco.WETLAND: .2}.get(eco, 0.0)
		turf = float(_grassy(p, eco))
	_field[_at] = [float(p.body.has_sea() and h < p.sea and Falls.pool_at(p, d).is_empty()), trees, turf]   # 滝つぼの底は海より低いことがあるが、波は寄せない

# --- 足音 ---
func _walk(dt: float) -> void:
	if g.mode != Game.Mode.WALK or not g.near.landable: _was = Vector3.INF; return
	var w := g.walker; var at := w.pos - g.near.position; var moved := at.distance_to(_was); _was = at
	_since += dt
	var pace := minf(moved / maxf(dt, .001), w.vel.length())   # 地面が沈んだり盛り上がったりして動かされるだけなら、足音はしない
	# 頭の揺れ (約 0.57 秒で一往復) の底で足が着く。歩幅は約 4m なので、走る速さでは昇りきった所でも、もう一方の足が着く
	var beat := floori((Walker.sway() + PI / 2) / PI); var lands := beat != _beat if pace > 10 else beat >> 1 != _beat >> 1; _beat = beat
	if moved > 4: _air = 0; return   # 地図から移ったなど
	if not w.grounded: _air += dt; return
	if _air > .2: _air = 0; _step(at, 1.4); return   # 着地
	_air = 0
	if lands and pace > 1 and _since > .1: _step(at, lerpf(.75, 1.15, clampf((pace - 4) / 11, 0, 1)))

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
	if p.built(up): return "stone"
	var eco := p.ecotope(up)
	var top: Color = p.body.cols[2]
	if eco == Planet.Eco.SNOW and minf(top.r, minf(top.g, top.b)) > .8: return "snow"
	if eco in [Planet.Eco.SNOW, Planet.Eco.ALPINE] or p.normal_at(up).dot(up) < .82: return "stone"
	return "grass" if _grassy(p, eco) else "soil"
static func _grassy(p: Planet, eco: int) -> bool: return p.body.type in ["terra", "exotic"] and eco in LAWN
