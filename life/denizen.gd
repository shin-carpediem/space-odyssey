class_name Denizen extends Monsters.Foe
# 洞窟の奥など、決まった場所だけに棲む相手の、共通の形。姿と攻め方は、継いだ側が決める。ここが受け持つのは、静か → 気づく → 前ぶれ → 攻め → 隙 の流れ、傷の三つの段、部屋を出れば静かに戻ること、終わり。
# 先に襲うことはない。近づくか、技を当てると動きだす。傷は、姿の変化だけで見せる。倒しても何も残らず、しばらくすると、また静かにそこにいる (Monsters._dwell)
# 使い方: 継いだ物の _init(game, planet, cave, key) から super を呼び、Planet.dwellers に [Cave, 作る関数] を足す
const LIFE := 900.0; const PART := LIFE / 3
const AWAY := 10.0     # 部屋を出てから、静かに戻るまでの秒
var wake_sec := 4.0; var warn_sec := 2.5; var strike_sec := 2.0; var open_sec := 4.0; var rest_sec := 3.0   # 動きごとの長さ
var quiet := 1.0        # 前ぶれの間の、曲の大きさ。小さくするほど、前ぶれの音が聞こえる
var near := 12.0       # 当たる所から、これより近づくと気づく

var g: Game; var p: Planet; var cave: Cave
var wide: float        # 部屋の半径
var stage := 0         # 傷の段。3 で倒れる
var act := ""; var t := 0.0   # いまの動き "" (静か、または間) "wake" "warn" "strike" "open" と、それに入ってからの秒
var _away := 0.0; var _felt := {}; var _done := false; var _warned := 0.0   # 部屋の外にいる秒 / もう一段進めた技 / この攻めが、もう当たったか / 前ぶれに入ってからの秒。技で前ぶれがやり直しになっても続く

func _init(game: Game, planet: Planet, c: Cave, key: String) -> void:
	super(key, Vector3.ZERO, Vector3.ZERO); g = game; p = planet; cave = c; ward = key; asleep = true
	var end := c.path[-1]; wide = end.w; home = c.node.transform * Vector3(end.x, end.y, end.z); pos = home; position = pos; row[5] = LIFE; hp = LIFE; gone = 5
	var k := c.path.size() - 1; while k > 0 and (c.node.transform * c._at(k - 1)).distance_to(home) < wide + .1: k -= 1
	if k > 1: for i in k: _room += c._at(i).distance_to(c._at(i + 1))

# 初めて描く時に止まる物の見本 (kit) を渡すと、一つずつ支度する (prewarm.gd)。ふつうは、Planet.dwellers の三つめに渡した同じ見本で、もっと遠くから済んでいる (Monsters._dwell)。済むまでは prepared が偽を返すので、描かずに待つ。それまでは、そばへ寄っても気づかない。LATE 秒そばにいるか、技を当てれば、済んでいなくても起きる
const LATE := 15.0   # 冷えた状態で、何も済んでいない所から全部済むまでが 11〜15 秒
var _stock: Array = []; var _held := 0.0   # 支度 / 済むのを、そばで待たせた秒
func ready_by(kit: Callable) -> void: _stock = Prewarm.steps(kit); g.prewarm.also(_stock)
func prepared() -> bool: return not asleep or dying >= 0 or g.prewarm.ready(_stock)

# --- 継いだ側が書く ---
func bodies() -> Array[Vector4]: return [Vector4(pos.x, pos.y, pos.z, 2)]   # 当たる所 [中心, 半径]。星の座標
func soft() -> float: return 1.0                          # いま、技がどれだけ深く効くか。0 なら吸う
func enter(_what: String) -> void: pass                   # 動きが変わった
func pose(_me: Vector3, _dt: float) -> void: pass         # 毎コマの姿。眠っている間も、倒れる間も呼ぶ
func reach(_me: Vector3) -> Vector3: return Vector3.ZERO  # 攻めの間、人に当たっていれば、押す速さ
func wounded() -> void: pass                              # 傷の段が進んだ
func absorbed(_at: Vector3) -> void: pass                 # 技を吸った返事
func ending(_k: float) -> void: pass                      # 倒れてから消えるまで 0〜1

func heart() -> Vector3: var b := bodies()[0]; return Vector3(b.x, b.y, b.z)
func gap(at: Vector3) -> float: return bodies().reduce(func(a: float, b: Vector4) -> float: return minf(a, at.distance_to(Vector3(b.x, b.y, b.z)) - b.w), INF)   # いちばん近い体の面までの隔たり
func face_at(eye: Vector3, look: Vector3) -> Array[Vector3]:   # 見ている先にいちばん近い体の、こちらを向いた面
	var all := bodies(); if all.is_empty(): return [home, -look]
	var b: Vector4 = all.reduce(func(u: Vector4, v: Vector4) -> Vector4: return u if look.angle_to(Vector3(u.x, u.y, u.z) - eye) <= look.angle_to(Vector3(v.x, v.y, v.z) - eye) else v); return _skin_at(Vector3(b.x, b.y, b.z), b.w, eye)
func _skin_at(c: Vector3, r: float, eye: Vector3) -> Array[Vector3]: var d := (eye - c).normalized(); return [c + d * r, d]   # 体の一つの面の上の点。丸くない体は書きかえる
func stagger(_at: Vector3) -> void: if act == "warn": t = minf(t, 0) - .8   # 攻めの前ぶれが、初めからやり直しになる
func within(at: Vector3, r: float) -> bool: return cave.into(at) >= 0 and gap(at) < r   # 岩の外で放った技は届かない
# 静かな間と、岩ごしには、狙わず、照準の印も向きの印も出さない。岩を見る光線は、同じ部屋で起きている時だけ、最後に一度
func shown(eye: Vector3) -> bool:
	if asleep or not _inside(eye): return false
	var b := bodies()[0]; return _clear(eye, Vector3(b.x, b.y, b.z), b.w + .5)
func _clear(eye: Vector3, at: Vector3, slack: float) -> bool: var to := at - eye; var far := to.length() - slack; return far < .5 or p.rocks.reach(eye, to.normalized(), far) >= far   # eye から at の slack 手前まで、岩にさえぎられないか
# 閉じた場所の矢印。継いだ側は何も書かなくても、同じ空洞にいる人へ heart() を教える。体の真ん中が別にあるか、いる所を伏せておきたい時だけ core() を書きかえる
func core() -> Vector3: return heart()
const TURN := 9.0      # 曲がった通路では、道なりにこれだけ先を指す (m)。遠いと、曲がり角で壁を指す
var _room := 0.0        # 入口から部屋の口までの奥行き。道が部屋の中で折り返していても、ここより奥は部屋。曲がる所のない場所では 0
var _open := false; var _stood := Vector3.INF   # 人の所から core() が見通せるか。10 コマごとか、1 m 動いた時に調べる
func lead(me: Vector3) -> Vector3:
	var deep := cave.into(me); if deep < 0: return Vector3.ZERO
	if Engine.get_process_frames() % 10 == 0 or me.distance_to(_stood) > 1: _stood = me; _open = _room - deep < me.distance_to(home) and _clear(me + me.normalized() * 1.7, core(), 4)   # 残りの道のりのほうが長い間は、通路の横の窓から見えただけで、そちらへは行けない。4: 壁に埋まった体の分
	return core() if _open or deep >= _room else cave.along(deep + TURN)   # 部屋が見えるまでは、通路の先
func in_sight(eye: Vector3, _to: Vector3) -> bool: return _open and cave.into(eye) >= 0
func open_to(from: Vector3) -> bool: return bodies().any(func(b: Vector4) -> bool: return _clear(from, Vector3(b.x, b.y, b.z), b.w + .5))
func beside(eye: Vector3) -> bool: return _inside(eye)
func _inside(at: Vector3) -> bool: return cave.into(at) >= 0 and at.distance_to(home) < wide
func meets(me: Vector3) -> bool: return _inside(me) and (not asleep or gap(me) < near + Monsters.EARLY and prepared() and open_to(me + me.normalized() * 1.7))
func faces(me: Vector3) -> bool: return cave.into(me) >= 0 and me.distance_to(home) < wide + 3
func _do(what: String) -> void:
	if act == "warn" and what == "strike" and quiet < 1: g.sound.music.hush(0, 1, .2, .05)   # 攻めが出た瞬間に、曲が戻る
	act = what; t = 0; _warned = 0; _done = false; enter(what)

# 人を v (m/s) で流す。歩けば逆らえる。毎コマ呼ぶ。姿勢も画面も揺らさない
func drift(v: Vector3, dt: float) -> void: if g.on_foot(): g.walker.vel += v * (10.0 if g.walker.grounded else 2.5) * dt   # 足が止めようとする速さ (walker.gd) と釣り合う

func tick(_p: Planet, me: Vector3, dt: float) -> void:
	born += dt; t += dt; reeling -= dt
	if dying >= 0: dying += dt; pose(me, dt); ending(clampf(dying / gone, 0, 1)); return
	var inside := _inside(me)
	_away = 0.0 if inside else _away + dt
	if asleep:
		if inside and not debut and gap(me) < near:
			_held += dt; if prepared() or _held > LATE: wake()
	elif _away > AWAY: asleep = true; _do("")
	elif _away > 0 and act in ["warn", "strike"]: _do("")   # 部屋を出た人は攻めない
	else: match act:
		"wake": if t > wake_sec: _do("warn" if inside else "")
		"warn": if t > warn_sec: _do("strike")
		"strike": if t > strike_sec: _do("open")
		"open": if t > open_sec: _do("")
		"": if t > rest_sec and inside: _do("warn")
	if act == "warn" and quiet < 1 and _warned < warn_sec + 1: _warned += dt; g.sound.music.hush(.2, quiet, .2)   # 前ぶれの間は、曲が引く。やり直しが続いても、引いたままにはしない
	if act == "strike" and not _done: _push(reach(me))
	pose(me, dt)

func wake() -> void: asleep = false; _do("wake")

func _push(v: Vector3) -> void:   # 倒れはしない。押されるだけ
	if v == Vector3.ZERO or not g.on_foot(): return
	_done = true; var w := g.walker
	w.vel = v; w.rise = 2; w.grounded = false; g.shake = maxf(g.shake, 1.2)

# 技が当たった (Monsters._hit)。by は何回目に唱えた技か (技でなければ -1)。一度の技で進む傷は、一段まで。効いたら真
func strike(dmg: float, by := -1) -> bool:
	if dying >= 0 or _felt.has(by): return false
	if asleep: wake()
	var k := soft(); if k <= 0: absorbed(heart()); return false
	var least := PART * (2 - stage); hp = maxf(hp - (maxf(dmg, PART * .15) if by >= 0 else dmg) * k, least); hurt = .1; _away = 0
	if hp > least: return true
	stage += 1; if by >= 0: _felt[by] = true
	wounded()
	if stage == 3: act = ""; dying = 0
	return true
