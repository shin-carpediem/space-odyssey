class_name Music extends Node
# 閉じた場所 (遺構の石室、洞窟、別世界) だけの曲。野では鳴らさない。曲は sound/songs.py が作る。
# 一曲は、同じ長さの三つの層 (静か・動きだす・戦い)。いつも一緒に回しておき、重ねる大きさだけを変えるので、つなぎ目がない。
# 中へ入った境で頭から鳴り、一拍目からふつうの大きさ。入口の外へ小さく漏れていた分は、その前に短く引く。外へ出ると小さくなって止まる。AGAIN 秒のうちに戻れば続きから鳴る。曲は、入口へ近づいた時に裏の糸で読み、離れたら放す
# 場所を足すには: 洞窟なら Cave.song に、遺構なら GUARD に、曲の名を書く。どれだけ盛り上がるかは、敵の roused() で決まる
const LAYERS := ["calm", "stir", "fight"]
const GUARD := {"石番兵": "stone", "氷晶兵": "ice", "鋼球兵": "steel"}   # 遺構の番人と、その石室の曲
const LEVEL := 3.0           # 曲全体の大きさ (dB)。静かな時は足音より小さく、戦いでも技より小さい。技が鳴る間は、出口 (Music) がさらに下げる
const KEEP := 60.0           # 外へ出てから、曲と続きの位置を持っておく秒
const AGAIN := 4.0          # 外にこれより長くいたら、次に入った時は頭から (秒)
const CUT := .15             # 入った時に、漏れていた音を引く秒
const HEAD := {"stone": 3.7, "canyon": 3.5, "void": 4.4, "crystal_hall": 3.5}   # 鳴りはじめる所 (秒)。頭が静かに満ちてくる曲は、もう聞こえている所から。ほかは 1 (圧縮の余白のすぐあと)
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
var _waiting := []           # 裏で読んでいる層

func _init(game: Game) -> void: g = game; player.bus = &"Music"; add_child(player)
func _exit_tree() -> void: _drop()

# 盛り上がりから、三つの層の大きさ。songs.py の mix と同じ
static func mix(h: float) -> Array: return [1 - .5 * smoothstep(.4, 1, h), smoothstep(0, .45, h), smoothstep(.4, 1, h)]

# 入口のそばの大きさ。外から近づくと、小さく聞こえてくる
static func _door(far: float) -> float: return .3 * smoothstep(28, 4, far)

# me (星の座標) の場所の [曲の名, 大きさ]。大きさは奥へ入るほど 1 に近づく。まだ遠い入口では、0 のまま名だけが出る。曲のない所は ""
static func place(p: Planet, me: Vector3) -> Array:
	for c in p.caves: if c.song != "" and (c.into(me) >= 0 or c.mouth.distance_to(me) < NEAR): return [c.song, maxf(c.gloom(me), _door(c.mouth.distance_to(me)))]
	for i in p.ruins.size():
		var n := p.ruins[i]; var name: String = GUARD.get(Monsters.guard(p, i), "")
		if name != "" and n.position.distance_to(me) < Planet.HALL + NEAR: return [name, maxf(p.gloom_at(me), _door((n.position + n.basis.z * Planet.HALL).distance_to(me)))]
	return ["", 0.0]

# 同じ場所の中にいる敵で、いちばん激しいもの。起きて動いていれば .45、戦っていれば 1
func _stirred(p: Planet, me: Vector3) -> float:
	var out := 0.0
	for f: Monsters.Foe in g.monsters.list if g.monsters.planet == p else []:
		if f.dying < 0 and not f.asleep and not f.leaving and f.pos.distance_to(me) < 150 and p.gloom_at(f.pos) > 0: out = maxf(out, 1.0 if f.roused() else .45)
	return out

# 曲をひととき下げる。sec 秒のあいだ to (0〜1) にとどめ、fall 秒で下がり、back 秒で戻る。場所や敵の側から g.sound.music.hush(…) と呼ぶ
#   攻めの前の止まり: hush(.8, .25)    倒れた瞬間に切る: hush(4, 0, .03)    倒した時に引いて、残る音を聞かせる: hush(6, 0, 1.5, 3)
func hush(sec: float, to := 0.0, fall := .15, back := 1.5) -> void: _hush = [sec, to, maxf(fall, .01), maxf(back, .01)]

func tick(p: Planet, me: Vector3, on_foot: bool, dt: float) -> void:
	var at := place(p, me) if on_foot and p.landable else ["", 0.0]; var deep: float = at[1]
	if at[0] != song and level == 0 and at[0] != "": _drop(); _fetch(at[0])
	if not _waiting.is_empty(): _ready_up()
	var here: bool = at[0] == song and deep > 0; var inside := here and p.gloom_at(me) > 0
	if inside and _out > 0: _full = true; _start = _start or _out > AGAIN
	_out = 0.0 if inside else _out + dt
	if not inside: _full = false; _start = false
	elif deep > .98: _full = false
	var to := (1.0 if _full else deep) if here and player.stream else 0.0
	if _start and player.stream:
		level = move_toward(level, 0, dt / CUT * .3)   # 漏れる音は .3 まで
		if level == 0: _start = false; heat = 0; player.stream_paused = false; player.play(HEAD.get(song, 1.0)); level = 1
	else: level = move_toward(lerpf(level, to, 1 - exp(-dt / (1.3 if to < level else .3 if _full else 2.5))), to, dt * .004)
	var hot := _stirred(p, me) if here and p.gloom_at(me) > 0 else 0.0
	heat = lerpf(heat, hot, 1 - exp(-dt / (1.2 if hot > heat else 2.2)))
	_hush[0] -= dt; dip = move_toward(dip, _hush[1], dt / _hush[2]) if _hush[0] > 0 else move_toward(dip, 1, dt / _hush[3])
	if level > 0:
		_away = 0
		if not player.playing and not player.stream_paused: player.play(HEAD.get(song, 1.0))   # 頭の 1 秒は、圧縮の余白
		player.stream_paused = false; player.volume_linear = level * dip * db_to_linear(LEVEL); _blend()
	elif song != "":
		if player.playing: player.stream_paused = true
		_away += dt; if _away > KEEP and at[0] != song: _drop()

func _blend() -> void:
	var m := mix(heat); var s: AudioStreamSynchronized = player.stream
	for i in m.size(): s.set_sync_stream_volume(i, linear_to_db(maxf(m[i], .001)))   # 聞こえない層も回しておく

func _fetch(name: String) -> void:
	song = name; heat = 0; _away = 0; _waiting = LAYERS.map(func(l): return "res://sound/%s_%s.ogg" % [name, l])
	for f in _waiting: ResourceLoader.load_threaded_request(f)

func _ready_up() -> void:
	if _waiting.any(func(f): return ResourceLoader.load_threaded_get_status(f) == ResourceLoader.THREAD_LOAD_IN_PROGRESS): return
	var s := AudioStreamSynchronized.new(); s.stream_count = _waiting.size()
	for i in _waiting.size(): s.set_sync_stream(i, ResourceLoader.load_threaded_get(_waiting[i]))
	_waiting = []; player.stream = s; _blend()

func _drop() -> void:
	for f in _waiting: ResourceLoader.load_threaded_get(f)   # 読みかけは、受け取ってから捨てる
	player.stream_paused = false; player.stop(); player.stream = null; song = ""; _waiting = []; level = 0
