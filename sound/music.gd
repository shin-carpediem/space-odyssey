class_name Music extends Node
# 閉じた場所 (遺構の石室、洞窟、別世界) だけの曲。野では鳴らさない。曲は sound/songs.py が作る。
# 一曲は、同じ長さの三つの層 (静か・動きだす・戦い)。いつも一緒に回しておき、重ねる大きさだけを変えるので、つなぎ目がない。
# 中へ入った境で頭から鳴り、一拍目からふつうの大きさ。入口の外へ小さく漏れていた分は、その前に短く引く。外へ出ると小さくなって止まる。AGAIN 秒のうちに戻れば続きから鳴る。曲は、入口へ近づいた時に裏の糸で読み、離れたら放す
# 中へ入った時に opening(曲の名) を呼ぶと、専用の開始用の曲が頭から鳴り、終わりか join() で、ふつうの曲へ拍の頭でつながる。呼ぶかどうかは、登場の場面の側が決める
# 場所を足すには: 洞窟なら Cave.song に、遺構なら GUARD に、曲の名を書く。どれだけ盛り上がるかは、敵の roused() で決まる
const LAYERS := ["calm", "stir", "fight"]
const GUARD := {"石番兵": "stone", "氷晶兵": "ice", "鋼球兵": "steel"}   # 遺構の番人と、その石室の曲
const LEVEL := 3.0           # 曲全体の大きさ (dB)。静かな時は足音より小さく、戦いでも技より小さい。技が鳴る間は、出口 (Music) がさらに下げる
const KEEP := 60.0           # 外へ出てから、曲と続きの位置を持っておく秒
const AGAIN := 4.0          # 外にこれより長くいたら、次に入った時は頭から (秒)
const CUT := .15             # 入った時に、漏れていた音を引く秒
const LAST := {"stone": 57.5, "ice": 58.5, "steel": 57.5, "crystal_hall": 54.25, "canyon": 52.5, "void": 53.625, "gears": 58.5, "sky": 58.0, "lumen": 54.25}   # 全部で一度打って黙る小節の頭 (秒)。songs.py の型の、最後の x
const RING := 1.2            # 倒した時、その一打から消えるまでの秒。次の音が入る前に消える
const OPENING := {"ice": [12.0, 6.0, .375]}   # 開始用の曲のある場所: [曲の中で始まる所, 長さ, 一拍] (秒)。層と同じ長さの目盛りに置いてあるので、いつでも拍がそろう
const NEAR := 45.0           # 入口からこの近さで読み始める (m)
var g: Game
var player := AudioStreamPlayer.new()
var song := ""               # いま持っている曲。読み込み中も含む
var level := 0.0             # 今の大きさ
var heat := 0.0              # 盛り上がり。0 静か 〜 1 戦い
var dip := 1.0               # hush で下げている度合い。1 なら下げていない
var _hush := [0.0, 0.0, 1.0, 1.0]   # 下げておく残り秒、下げる先、下げきるまでの秒、戻るまでの秒
var _away := 0.0             # 聞こえなくなってからの秒
var _out := INF              # 中にいなくなってからの秒
var _start := false          # 頭から鳴らし直すところ
var _full := false           # 入ってから奥へ着くまで。浅い所でも、ふつうの大きさで鳴らす
var _here := false           # 相手の棲む場所の、中か入口のそばにいる
var _key := ""               # いちばん近い場所の相手の鍵 (Monsters.fallen)
var _beaten := false         # その相手は倒されている
var _ring := false           # 最後の一打を鳴らして、消えていくところ
var _still := 99.0           # 倒して曲が消えてからの秒
var _asked := 0.0            # 開始用の曲を頼まれている。外にいるまま過ぎたら取りやめる (秒)
var _want := ""              # 頼まれた曲
var _end := 0.0              # 開始用の曲から、ふつうの曲へ移る所 (秒)。0 なら、開始用の曲は鳴っていない
var _lead := 0.0             # 開始用の層の大きさ。1 の間は、ほかの層を黙らせる
var _waiting := []           # 裏で読んでいる層

func _init(game: Game) -> void: g = game; player.bus = &"Music"; add_child(player)
func _exit_tree() -> void: _drop()

# 盛り上がりから、三つの層の大きさ。songs.py の mix と同じ
static func mix(h: float) -> Array: return [1 - .5 * smoothstep(.4, 1, h), smoothstep(0, .45, h), smoothstep(.4, 1, h)]

# 入口のそばの大きさ。外から近づくと、小さく聞こえてくる
static func _door(far: float) -> float: return .3 * smoothstep(28, 4, far)

# me (星の座標) の場所の [曲の名, 大きさ]。大きさは奥へ入るほど 1 に近づく。まだ遠い入口では、0 のまま名だけが出る。曲のない所は ""
static func place(p: Planet, me: Vector3) -> Array: return _spot(p, me).slice(0, 2)
# その続きに、そこに棲む相手の鍵 (いなければ "") と、相手の戻らない近さにいるか (Monsters の _wards と _dwell と同じ)
static func _spot(p: Planet, me: Vector3) -> Array:
	for c in p.caves:
		if c.song == "" or c.into(me) < 0 and c.mouth.distance_to(me) >= NEAR: continue
		var i := p.dwellers.find_custom(func(d: Array) -> bool: return d[0].song == c.song); return [c.song, maxf(c.gloom(me), _door(c.mouth.distance_to(me))), "" if i < 0 else "cave:%d" % i, c.into(me) >= 0]
	for i in p.ruins.size():
		var n := p.ruins[i]; var name: String = GUARD.get(Monsters.guard(p, i), ""); var far := n.position.distance_to(me)
		if name != "" and far < Planet.HALL + NEAR: return [name, maxf(p.gloom_at(me), _door((n.position + n.basis.z * Planet.HALL).distance_to(me))), "%d:%d:%d" % [p.sys_id, p.body.index, i], far < 60]
	return ["", 0.0, "", false]

# 同じ場所の中にいる敵で、いちばん激しいもの。起きて動いていれば .45、戦っていれば 1
func _stirred(p: Planet, me: Vector3) -> float:
	var out := 0.0
	for f: Monsters.Foe in g.monsters.list if g.monsters.planet == p else []:
		if f.dying < 0 and not f.asleep and not f.leaving and f.pos.distance_to(me) < 150 and p.gloom_at(f.pos) > 0: out = maxf(out, 1.0 if f.roused() else .45)
	return out

# 曲をひととき下げる。sec 秒のあいだ to (0〜1) にとどめ、fall 秒で下がり、back 秒で戻る。場所や敵の側から g.sound.music.hush(…) と呼ぶ
#   攻めの前の止まり: hush(.8, .25)    倒れた瞬間に切る: hush(4, 0, .03)    倒した時に引いて、残る音を聞かせる: hush(6, 0, 1.5, 3)
func hush(sec: float, to := 0.0, fall := .15, back := 1.5) -> void: _hush = [sec, to, maxf(fall, .01), maxf(back, .01)]

# 相手を倒して、曲が消えてからの秒。曲が鳴っている間、引いている途中、倒した場所にいない時は -1。倒されている間に入り直した時は、初めから 99 より大きい
func still() -> float: return _still if _beaten and _here and not _ring else -1.0

# 倒されたか、戻ったかを見る。倒した時は、全部で一度打って黙る所へ飛び、響きだけを残して消える
func _watch(at: Array, dt: float) -> void:
	_still += dt; _here = at[2] != ""
	if not _here: return
	var was := _beaten; var same: bool = at[2] == _key; _key = at[2]; _beaten = g.monsters.fallen(_key, at[3])
	if _beaten and not (was and same): _still = 0.0 if same else 99.0; if same and level > 0: _ring = true; _end = 0; _lead = 0; player.play(1 + LAST[song])
	if was and not _beaten: _out = INF   # 戻って来たあとは、頭から

# 開始用の曲を、頭から鳴らす。長さの秒を返す。ない場所では 0。中へ入る 1 秒前から呼べる。まだ読み終わっていなければ、読めてから鳴る
func opening(name: String) -> float:
	if not OPENING.has(name): return 0.0
	_asked = 1; _want = name; return OPENING[name][1]

# 次の拍の頭で、ふつうの曲へつなぐ。最後まで鳴った時は、呼ばなくてもつながる
func join() -> void:
	_asked = 0
	if _end > 0: var beat: float = OPENING[song][2]; _end = minf(_end, ceilf((opened() + .06) / beat) * beat)

# 開始用の曲の、いま鳴っている所 (秒)。鳴っていなければ -1。場面の動きは、これに合わせる
func opened() -> float: return -1.0 if _end == 0 else maxf(player.get_playback_position() + AudioServer.get_time_since_last_mix() - 1 - OPENING[song][0], 0)

func tick(p: Planet, me: Vector3, on_foot: bool, dt: float) -> void:
	if _end > 0 and get_tree().paused: player.stream_paused = true; return   # 場面と一緒に止まる
	var at := _spot(p, me) if on_foot and p.landable else [_want, 1.0, "", false] if (_end > 0 or _asked > 0) and p.gloom_at(me) > 0 else ["", 0.0, "", false]   # 場面の間は、歩いていなくても、中を映している間は中にいる
	_watch(at, dt); if _beaten and _here: at[0] = ""   # 倒した場所では、入り直しても、入口の外でも鳴らさない
	var deep: float = at[1]
	if at[0] != song and level == 0 and at[0] != "": _drop(); _fetch(at[0])
	if not _waiting.is_empty(): _ready_up()
	var here: bool = at[0] == song and deep > 0; var inside := here and p.gloom_at(me) > 0
	if not inside: _asked = maxf(_asked - dt, 0)
	elif _asked > 0 and _want == song: _start = true
	if inside and _out > 0: _full = true; _start = _start or _out > AGAIN
	_out = 0.0 if inside else _out + dt
	if not inside: _full = false; _start = false
	elif deep > .98: _full = false
	var to := (1.0 if _full else deep) if here and player.stream else 0.0
	if _ring:
		level = move_toward(level, 0, dt / RING); if level == 0: _ring = false; _still = 0
	elif _start and player.stream:
		level = move_toward(level, 0, dt / CUT * (1.0 if _asked > 0 else .3))   # 漏れる音は .3 まで
		if level == 0:
			var o: Array = OPENING.get(song, [0.0, 0.0]) if _asked > 0 else [0.0, 0.0]; _asked = 0; _end = o[1]; _lead = signf(_end)
			_start = false; heat = 0; player.stream_paused = false; player.play(1 + o[0]); level = 1
	else: level = move_toward(lerpf(level, to, 1 - exp(-dt / (1.3 if to < level else .3 if _full else 2.5))), to, dt * .004)
	var hot := _stirred(p, me) if here and p.gloom_at(me) > 0 else 0.0
	if not _ring: heat = lerpf(heat, hot, 1 - exp(-dt / (1.2 if hot > heat else 2.2)))
	_hush[0] -= dt; dip = move_toward(dip, _hush[1], dt / _hush[2]) if _hush[0] > 0 else move_toward(dip, 1, dt / _hush[3])
	if _end > 0 and (opened() > _end - .02 or level == 0): _end = 0
	if _end == 0: _lead = move_toward(_lead, 0, dt / .3)
	if level > 0:
		_away = 0
		if not player.playing and not player.stream_paused: player.play(1)   # 頭の 1 秒は、圧縮の余白
		player.stream_paused = false; player.volume_linear = level * dip * db_to_linear(LEVEL); _blend()
	elif song != "":
		if player.playing: player.stream_paused = true
		_away += dt; if _away > KEEP and at[0] != song: _drop()

func _blend() -> void:
	var m := mix(heat); var s: AudioStreamSynchronized = player.stream
	for i in m.size(): s.set_sync_stream_volume(i, linear_to_db(maxf(m[i] if _end == 0 else 0.0, .001)))   # 聞こえない層も回しておく
	if s.stream_count > m.size(): s.set_sync_stream_volume(m.size(), linear_to_db(maxf(_lead, .001)))

func _fetch(name: String) -> void:
	song = name; heat = 0; _away = 0; _waiting = (LAYERS + (["open"] if OPENING.has(name) else [])).map(func(l): return "res://sound/%s_%s.ogg" % [name, l])
	for f in _waiting: ResourceLoader.load_threaded_request(f)

func _ready_up() -> void:
	if _waiting.any(func(f): return ResourceLoader.load_threaded_get_status(f) == ResourceLoader.THREAD_LOAD_IN_PROGRESS): return
	var s := AudioStreamSynchronized.new(); s.stream_count = _waiting.size()
	for i in _waiting.size(): s.set_sync_stream(i, ResourceLoader.load_threaded_get(_waiting[i]))
	_waiting = []; player.stream = s; _blend()

func _drop() -> void:
	for f in _waiting: ResourceLoader.load_threaded_get(f)   # 読みかけは、受け取ってから捨てる
	player.stream_paused = false; player.stop(); player.stream = null; song = ""; _waiting = []; level = 0; _end = 0; _lead = 0; _ring = false
