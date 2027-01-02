class_name Music extends Node
# 閉じた場所 (遺構の石室、洞窟、別世界) の、戦いの曲。野と、入っただけの時は鳴らさない。曲は sound/songs.py が作る
# 相手に出会うと (Monsters.facing)、頭から、いっぱいの大きさで始まる。倒さずに部屋を離れると AWAY 秒で引き、AGAIN 秒のうちにまた会えば続きから鳴る。倒すと、全部で一度打って黙る所へ飛び、響きだけを残して消える
# 頭から始まる時、開始用の曲 (OPENING) のある場所では、それが先に鳴り、終わりか join() で、戦いの曲の小節の頭へつながる
# 曲は、相手に近づいた時に裏の糸で読み、離れたら放す。場所を足すには: 洞窟なら Cave.song に、遺構なら GUARD に、曲の名を書く
const GUARD := {"石番兵": "stone", "氷晶兵": "ice", "鋼球兵": "steel"}   # 遺構の番人と、その石室の曲
const LEVEL := 3.0           # 曲全体の大きさ (dB)。戦いでも技より小さい。相手が攻める間も、人が技を使う間も、下げない
const KEEP := 60.0           # 離れてから、曲と続きの位置を持っておく秒
const AGAIN := 30.0          # 離れてからこれより長くたてば、次に会った時は頭から (秒)
const AWAY := 3.0            # 離れた時に、引いていく秒
const BACK := .5             # 続きから鳴らす時に、戻る秒
const LAST := {"stone": 57.5, "ice": 58.5, "steel": 57.5, "crystal_hall": 54.25, "canyon": 52.5, "void": 53.625, "gears": 58.5, "sky": 58.0, "lumen": 54.25}   # 全部で一度打って黙る小節の頭 (秒)。songs.py の型の、最後の x
const OPENING := {"ice": [12.0, 6.0, .375], "stone": [22.5, 7.5, .625], "steel": [12.5, 7.5, .5], "canyon": [3.5, 6.5, .5], "void": [4.5, 6.5, .25], "crystal_hall": [7.0, 7.0, .25], "gears": [4.5, 7.5, .5], "sky": [10.0, 6.0, .5], "lumen": [7.0, 7.0, .25]}   # 開始用の曲のある場所: [戦いの曲の目盛りの上で始まる所, 長さ, 一拍] (秒)。足すと、つなぐ先の小節の頭
const RING := 1.2            # 倒した時、その一打から消えるまでの秒。次の音が入る前に消える
const NEAR := 150.0          # 相手にこの近さで読み始める (m)
var g: Game
var player := AudioStreamPlayer.new()
var song := ""               # いま持っている曲。読み込み中も含む
var level := 0.0             # 今の大きさ
var dip := 1.0               # hush で下げている度合い。1 なら下げていない
var _hush := [0.0, 0.0, 1.0, 1.0]   # 下げておく残り秒、下げる先、下げきるまでの秒、戻るまでの秒
var _key := ""               # いま戦っている相手の鍵 (Foe.ward)。曲を鳴らしている間だけ入る
var _out := INF              # 離れてからの秒。INF なら、次は頭から
var _ring := false           # 最後の一打を鳴らして、消えていくところ
var _still := 99.0           # 倒して、曲も倒れる音も消えてからの秒。離れて引いた後は 99 から
var _body: Denizen           # 倒れていく相手。番人は、音を立てずに崩れるので入れない
var _tail := 0.0             # 倒れる音の残り秒
var _away := 0.0             # 曲の要らない所にいる秒
var _paths := []             # 裏で読んでいる、曲と開始用の曲
var _end := 0.0              # 開始用の曲から、戦いの曲へ移る所 (秒)。0 なら、開始用の曲は鳴っていない
var _lead := 0.0             # 開始用の曲の大きさ。移ったあと、響きだけを残して消える

func _init(game: Game) -> void: g = game; player.bus = &"Music"; add_child(player)
func _exit_tree() -> void: _drop()

# 相手の曲の名。なければ ""
static func of(f: Monsters.Foe) -> String: return f.cave.song if f is Denizen else GUARD.get(f.kind, "")

# 倒した時に、曲を引く。sec 秒のあいだ to (0〜1) にとどめ、fall 秒で下がり、back 秒で戻る。敵の側から g.sound.music.hush(…) と呼ぶ。攻めや技の間には使わない
#   倒れた瞬間に切る: hush(4, 0, .03)    引いて、残る音を聞かせる: hush(6, 0, 1.5, 3)
func hush(sec: float, to := 0.0, fall := .15, back := 1.5) -> void: _hush = [sec, to, maxf(fall, .01), maxf(back, .01)]

# 曲が鳴っていない秒。倒した時は、曲が消え、倒れる音も終わってから数える (それまでは 0)。まだ出会っていない時と、離れて曲が引いた後は 99 以上。鳴っている間と、引いている途中は -1
func still() -> float: return -1.0 if level > 0 else _still

# 開始用の曲の長さ (秒)。ない場所では 0。鳴らすのは曲の側で、出会った時に自分で始まる
static func opening(name: String) -> float: return OPENING[name][1] if OPENING.has(name) else 0.0

# 開始用の曲の、いま鳴っている所 (秒)。鳴っていなければ -1。場面の動きは、これに合わせる
func opened() -> float: return -1.0 if _end == 0 else maxf(player.get_playback_position() + minf(since(), .5) - 1 - OPENING[song][0], 0)

# 前に音を混ぜてからの秒。ふつうは 0.1 秒もなく、音の止まっている間は増えていく。ブラウザでは、わずかに負になる所で桁があふれて、まれに 1.8e13 のような値が返るので、その時は 0
static func since() -> float: var v: float = clock.call(); return v if v >= 0 and v < 1e9 else 0.0
static var clock: Callable = AudioServer.get_time_since_last_mix   # テストで差し替える

# 次の拍で、戦いの曲へつなぐ。最後まで鳴った時は、呼ばなくてもつながる
func join() -> void: if _end > 0: var beat: float = OPENING[song][2]; _end = minf(_end, ceilf((opened() + .06) / beat) * beat)

func tick(p: Planet, me: Vector3, on_foot: bool, dt: float) -> void:
	if _end > 0 and get_tree().paused: player.stream_paused = true; return   # 場面と一緒に止まる
	var f: Monsters.Foe = g.monsters.facing if is_instance_valid(g.monsters.facing) and g.mode != Game.Mode.FLY else null
	if f and g.mode == Game.Mode.TWEEN and not f.faces(g.walker.pos - p.position): f = null   # 瞬間移動の途中で、敵の動きが止まっていても、離れたことにする
	var near := of(f) if f else _near(p, me) if on_foot else ""
	if near != "" and near != song and level == 0: _drop(); _fetch(near)
	if not _paths.is_empty() and not _paths.any(func(q): return ResourceLoader.load_threaded_get_status(q) == ResourceLoader.THREAD_LOAD_IN_PROGRESS): _ready_up()
	_still += dt; _out += dt
	if _key != "" and g.monsters.fallen(_key, true): _body = _falling(_key); _key = ""; _ring = true; _end = 0; _lead = 0; player.play(1 + LAST[song])
	_tail = g.sound.spells.rest if is_instance_valid(_body) and _body.dying <= _body.gone else _tail - dt   # 倒れきったあとに人が放つ技は、待たない
	var o: Array = OPENING.get(song, [0.0, 0.0])
	if _ring:
		level = move_toward(level, 0, dt / RING)
		if level == 0: _ring = false; _still = 0; _out = INF
	elif f and near == song and player.stream:
		if _out > AGAIN: _end = o[1]; _lead = signf(_end); player.stream_paused = false; player.play(1 + o[0]); level = 1   # 頭の 1 秒は、圧縮の余白
		_key = f.ward; _out = 0; level = move_toward(level, 1, dt / BACK)
	else:
		_key = ""
		if level > 0: level = move_toward(level, 0, dt / AWAY); _still = 99
		elif is_instance_valid(_body) or _tail > 0: _still = 0
	if _end > 0 and opened() >= _end - (.02 if _end == o[1] else dt / 2):
		if _end < o[1]: player.play(1 + o[0] + o[1])   # 飛ばした時は、つなぐ先へ跳ぶ。最後まで鳴った時は、もうそこにいる
		_end = 0
	if _end == 0: _lead = move_toward(_lead, 0, dt / .3)
	_hush[0] -= dt; dip = move_toward(dip, _hush[1], dt / _hush[2]) if _hush[0] > 0 else move_toward(dip, 1, dt / _hush[3])
	if level > 0: player.stream_paused = false; player.volume_linear = level * dip * db_to_linear(LEVEL); _blend()
	elif song != "":
		if player.playing: player.stream_paused = true
		if near == song: _away = 0
		_away += dt
		if _away > KEEP: _drop()

func _falling(key: String) -> Denizen:
	for f: Monsters.Foe in g.monsters.list: if f is Denizen and f.ward == key and f.dying >= 0: return f
	return null

# そばにいる相手の曲
func _near(p: Planet, me: Vector3) -> String:
	for f: Monsters.Foe in g.monsters.list if g.monsters.planet == p else []: if f.ward != "" and f.dying < 0 and f.home.distance_to(me) < NEAR: return of(f)
	return ""

func _fetch(name: String) -> void:
	song = name; _out = INF; _away = 0; _paths = ["res://sound/song_%s.ogg" % name] + (["res://sound/song_%s_open.ogg" % name] if OPENING.has(name) else [])
	for q in _paths: ResourceLoader.load_threaded_request(q)

func _ready_up() -> void:
	var s := AudioStreamSynchronized.new(); s.stream_count = _paths.size(); for i in _paths.size(): s.set_sync_stream(i, ResourceLoader.load_threaded_get(_paths[i]))
	_paths = []; player.stream = s

func _blend() -> void:
	var s: AudioStreamSynchronized = player.stream; s.set_sync_stream_volume(0, 0.0 if _end == 0 else -60.0); if s.stream_count > 1: s.set_sync_stream_volume(1, linear_to_db(maxf(_lead, .001)))   # 聞こえない間も回しておくので、つなぎ目がずれない

func _drop() -> void:
	for q in _paths: ResourceLoader.load_threaded_get(q)   # 読みかけは、受け取ってから捨てる
	player.stream_paused = false; player.stop(); player.stream = null; song = ""; _paths = []; _key = ""; level = 0; _ring = false; _end = 0; _lead = 0
