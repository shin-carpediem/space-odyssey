class_name SpellSound extends Node
# 技の音。技の振り付け (magic/) は、hit で「何が、どこで、どれだけ強く」だけを伝える。左右の位置、遠さ、同時に鳴る数、重なったときの大きさは、すべてここで決める。
# 音の素は make.py の SPELLS。出口は Spell (default_bus_layout.tres): こもり、石室の響き、山の抑え。相手の前ぶれ (warn) だけは Tell へ出て、曲の太鼓と重なる低い所を削り、技とは別に山を抑える。だから、重なっても、どちらも小さくならない。どれが鳴る間も、曲 (Music) は下げない
const LEVEL := 5.0           # 技の全体の大きさ (dB)
# 技の音と、違う形の数 (make.py の SPELLS と同じ)。1 なら一つきり
const KINDS := {"cast": 3, "stab": 6, "last_stab": 1, "burst": 3, "crumble": 2, "flurry": 1, "fall": 1, "impact": 1, "pull": 1, "collapse": 1, "gather": 1, "crush": 1, "heave": 1, "squeeze": 3, "rift": 1, "shatter": 1, "swing": 1, "mend_rise": 1, "mend_flock": 2, "mend_set": 4, "mend_end": 1, "circle": 1, "push": 1, "wing": 4, "chime": 1, "chorus": 1, "toll": 1, "quake": 1, "surge": 1, "scrape": 1, "creak": 1, "rime": 1, "strain": 1, "drip": 5}
const LIFT := 24.0           # 前ぶれを、出口 (Tell) の抑えの手前で持ち上げる大きさ (dB)。鳴らし手は +3 dB までしか出せないので、その分を下げて渡す。抑えの pre_gain_db と同じ
const MOST := 12             # 技の音が同時に鳴る数の上限
const COMING := 10.0         # 隕石の唸り (fall) の中で、地に当たる秒。あとは余韻
const SAME := 3              # 同じ音が重なる数の上限。剣だけは、余韻が短いので 5 まで
signal rang(what: String, at: Vector3)   # 技の音が鳴った。テストと録音の目印
var g: Game
var rest := 0.0             # いま鳴っている技の音が、全部終わるまでの秒。しずくと、鳥の羽音は数えない
var _made := {}              # 名前 → AudioStream
var _shots := []             # 技の音の鳴らし手 [AudioStreamPlayer3D, 乗っている物, その座標での位置, 重さ, 名前, 鳴りだした順, 満ちていく動き]
var _count := 0

func _init(game: Game) -> void:
	g = game
	for n in KINDS: var a: AudioStreamWAV = load("res://sound/spell_%s.wav" % n); _made[n] = Sound.cut(a, KINDS[n]) if KINDS[n] > 1 else a
	for i in MOST:   # 左右の位置だけを任せ、大きさと遠さは自分で決める
		var p := AudioStreamPlayer3D.new(); p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED; p.attenuation_filter_db = 0
		add_child(p); _shots.append([p, null, Vector3.ZERO, 0.0, "", 0, null])

func _process(dt: float) -> void:
	rest = maxf(rest - dt, 0)
	for s in _shots: if s[0].playing: _place(s)

func playing() -> int: return _shots.filter(func(s): return s[0].playing).size()

# まわりの様子に合わせる。airless: 空気がない、hall: 石室の奥にいる度合い
func surround(airless: bool, hall: float) -> void:
	var spell := AudioServer.get_bus_index(&"Spell"); var far: AudioEffectLowPassFilter = AudioServer.get_bus_effect(spell, 0)
	far.cutoff_hz = 2600.0 if airless else 14000.0   # 空気がなくても、足の裏から伝わる
	for n: Array in [[spell, 1], [AudioServer.get_bus_index(&"Tell"), 0]]: AudioServer.set_bus_effect_enabled(n[0], n[1], hall > .02); (AudioServer.get_bus_effect(n[0], n[1]) as AudioEffectReverb).wet = .22 * hall

# 技の音を鳴らす。at は on の座標での位置 (on がなければ世界の座標)。force は強さで、枠が足りないときは強いものを残す。
# late なら、大きな衝撃が遠くから、光より遅れて低く届く
func hit(what: String, at: Vector3, on: Node3D = null, force := 1.0, pitch := 1.0, late := false) -> void:
	var spot := on.global_transform * at if on else at; var dist := spot.distance_to(g.cam.global_position)
	if late:
		pitch *= lerpf(1, .84, smoothstep(150, 1200, dist)); var wait := clampf((dist - 150) / 1000, 0, .7)
		if wait > .02: get_tree().create_timer(wait, false).timeout.connect(func(): if on == null or is_instance_valid(on): _ring(what, at, on, force, pitch, dist)); return
	_ring(what, at, on, force, pitch, dist)

# 閉じた場所の相手の、攻めの前ぶれ。曲は下がらないので、force は、音の中心の帯で曲より大きくなるところまで上げておく
func warn(what: String, at: Vector3, on: Node3D, force := 1.0, pitch := 1.0) -> void: _ring(what, at, on, force, pitch, (on.global_transform * at).distance_to(g.cam.global_position), 0, &"Tell")

# from: 音の途中から鳴らすなら、その秒。いきなり始まらないよう、短く満ちてくる
func _ring(what: String, at: Vector3, on: Node3D, force: float, pitch: float, dist: float, from := 0.0, bus := &"Spell") -> void:
	var tell := bus == &"Tell"; var weight := INF if tell else force   # 前ぶれは、技に押しのけられない
	var same := _shots.filter(func(s): return s[0].playing and s[4] == what); var slot: Array
	if same.size() >= (5 if what == "stab" else SAME): slot = same.reduce(func(a, b): return a if a[5] < b[5] else b)   # 同じ音が重なりすぎたら、いちばん古いものと入れ替える
	else:
		var free := _shots.filter(func(s): return not s[0].playing)
		slot = free[0] if free else _shots.reduce(func(a, b): return a if a[3] < b[3] or a[3] == b[3] and a[5] < b[5] else b)
		if not free and slot[3] > weight: return
	_count += 1; slot[1] = on; slot[2] = at; slot[3] = weight; slot[4] = what; slot[5] = _count; _place(slot)
	var p: AudioStreamPlayer3D = slot[0]; p.stop(); p.stream = _made[what]; p.pitch_scale = pitch; p.bus = bus; p.panning_strength = .8 if tell else 2.4   # 前ぶれは、片側へ寄せきると弱くなる
	p.volume_db = LEVEL - (LIFT if tell else 0.0) + linear_to_db(force * lerpf(1, .5, smoothstep(40, 900, dist)) / sqrt(1 + same.size() * .6))   # 続けて放っても積み上がらない
	if slot[6]: slot[6].kill(); slot[6] = null
	if from > 0: var full := db_to_linear(p.volume_db); p.volume_linear = 0; slot[6] = p.create_tween(); slot[6].tween_property(p, "volume_linear", full, minf(.8, (COMING - from) * .4))
	if what not in ["drip", "wing"]: var one: AudioStream = p.stream.get_stream(0) if KINDS[what] > 1 else p.stream; rest = maxf(rest, (one.get_length() - from) / pitch)   # 形がいくつもある音は、まとめての長さを持たない
	p.play(from); rang.emit(what, p.global_position)

func _place(s: Array) -> void:   # 星は動いているので、鳴っている間も乗せて運ぶ
	if s[1] == null: s[0].global_position = s[2]
	elif is_instance_valid(s[1]) and s[1].is_inside_tree(): s[0].global_position = s[1].global_transform * s[2]

# 隕石の技の音。plan は、始まってからの秒: circle 空に陣が開く、push 押し出される、fall 落ちはじめる、hit 地に当たる。circle と push はなくてもよい。
# 落ちる轟きは、当たる時刻から逆に数える。落ちる間が短ければ途中から満ちてきて、長ければ待ってから鳴る。当たる音は、当たったその時に hit("impact") で鳴らす
func meteor(at: Vector3, on: Node3D, plan: Dictionary) -> void:
	for n in ["circle", "push"]: if plan.has(n): _after(on, plan[n], hit.bind(n, at, on, .7))
	var from := maxf(COMING - (plan.hit - plan.fall), 0)
	_after(on, plan.hit - COMING + from, func(): _ring("fall", at, on, 1.0, 1.0, (on.global_transform * at).distance_to(g.cam.global_position), from))

static func _after(on: Node3D, sec: float, what: Callable) -> void:   # 星の上の時計で待つ。星が消えれば一緒に止まる
	if sec > 0: on.create_tween().tween_callback(what).set_delay(sec)
	else: what.call()

# 元へ戻す技の音。plan は、その技が始まってからの秒: rise 塵が浮く、flock 集まる、build 組み上がる、end 終わる。長さが変わっても、間を埋める
func mend(at: Vector3, on: Node3D, plan: Dictionary) -> void:
	var cues := [[plan.rise, "mend_rise", .3, 1.0, Vector3.ZERO]]; var up := at.normalized(); var side := up.cross(Vector3(.3, .8, .5)).normalized()
	var k: float = plan.flock
	while k < plan.end - 1.2: cues.append([k, "mend_flock", .28, randf_range(.92, 1.06), Vector3.ZERO]); k += 1.6
	k = plan.build
	while k < plan.end - .3: cues.append([k, "mend_set", lerpf(.25, .42, inverse_lerp(plan.build, plan.end, k)), randf_range(.88, 1.12), side.rotated(up, randf() * TAU) * randf_range(10, 60)]); k += randf_range(.35, .75)
	cues.append([plan.end, "mend_end", .55, 1.0, Vector3.ZERO])
	for c in cues: _after(on, c[0], hit.bind(c[1], at + c[4], on, c[2], c[3]))
