@abstract class_name WardArts extends Ward
# 新しい形の番人に共通の、攻撃の決まり。体ごとの番人がこれを継ぎ、arts() に4つの攻撃を並べる (最後が、溜めの長い大技)。
# 選び方: 同じ攻撃を続けて3回は出さない。大技は、殻が砕けた直後に必ず1回、ほかは AGAIN 秒に1回まで。目を覚まして FIRST 秒は、自分からは出さない。
# 当たる所は、前ぶれの間ずっと床に形で出る。形の外へ歩けば当たらない。溜めの間も技は通り、大技の後は REST 秒止まる。
# 模様の拍 (beat) もここで決める。体の模様は shaders/rhythm.gdshaderinc の rung を掛けるだけでつながる
const FIRST := 20.0; const AGAIN := 30.0; const REST := 3.6; const LULL := 4.0   # 大技を出さない初めの秒 / 大技の間隔 / 大技の後に止まる秒 / 攻撃と攻撃の間
const BEAT := 2.0; const LINGER := .2   # 模様がひとめぐりする秒 / 当たった所に残る危なさの秒

# 攻撃を一つずつ: {"warn": 前ぶれの秒, "tell": [音, 強さ], "aim": 床の形を返す手順 (足もと, 人, 人への向き, 隔たり), "go": 当たり始める時の見せ方 (床の形を受け取る), "rest": 当たり終えた後に止まる秒}
@abstract func arts() -> Array[Dictionary]
func rungs() -> int: return 12   # 模様の数

var art := -1; var marks: Array = []; var since := 0.0   # いまの攻撃 / その床の形 / 前ぶれが始まってからの秒
var _past: Array[int] = []; var _awake := 0.0; var _great := -AGAIN; var _owed := false   # 出した攻撃 / 目を覚ましてからの秒 / 前に大技を出した時 / 殻が砕けて、大技を出すことになっている
var _pace := 0.0   # 拍の時計。何があっても同じ速さで進む

# --- 選び方 --- n 個の攻撃から次を選ぶ。roll は 0〜1 の抽選
static func choose(n: int, past: Array[int], ready: bool, owed: bool, roll: float) -> int:
	if owed: return n - 1
	var can := range(n if ready else n - 1); var m := past.size()
	if m > 1 and past[m - 1] == past[m - 2]: can.erase(past[m - 1])
	return can[mini(int(roll * can.size()), can.size() - 1)]

# --- 床の形 --- 場所は石室の座標、長さは m、late は当たり始めてからの遅れ、run は根もとから先まで走る秒。shade は、落ちる物の影の濃さ
static func fan(at: Vector3, dir: Vector3, r: float, half: float, run := 0.0, late := 0.0) -> Dictionary: return {"form": 0, "at": at, "dir": dir, "r": r, "b": half, "run": run, "late": late}
static func bar(at: Vector3, dir: Vector3, long: float, half: float, run := 0.0, late := 0.0) -> Dictionary: return {"form": 1, "at": at, "dir": dir, "r": long, "b": half, "run": run, "late": late}
static func disc(at: Vector3, r: float, late := 0.0, shade := 0.0) -> Dictionary: return {"form": 2, "at": at, "dir": Vector3.BACK, "r": r, "b": 0.0, "run": 0.0, "late": late, "shade": shade}
static func ring(at: Vector3, r: float, hole: float, run := 0.0, late := 0.0) -> Dictionary: return {"form": 3, "at": at, "dir": Vector3.BACK, "r": r, "b": hole, "run": run, "late": late}
static func safe(holes: Array[Vector3], late := 0.0) -> Dictionary: return {"form": 4, "at": Vector3.ZERO, "dir": Vector3.BACK, "r": Crypt.APO, "b": 0.0, "run": 0.0, "late": late, "holes": holes}   # 安全な丸 (x, z, 半径) の外は、どこも当たる。丸は8つまで

# その所に当たるのは、当たり始めてから何秒後か。当たらない所は INF。shaders/footing.gdshader と同じ形
static func touch(m: Dictionary, q: Vector3) -> float:
	var d := Vector2(q.x - m.at.x, q.z - m.at.z); var ahead := Vector2(m.dir.x, m.dir.z); var go := d.length() / float(m.r); var on := go <= 1
	match m.form:
		0: on = on and absf(ahead.angle_to(d)) <= m.b
		1: go = d.dot(ahead) / m.r; on = go >= 0 and go <= 1 and absf(ahead.cross(d)) <= m.b
		3: on = on and d.length() >= m.b
		4: go = 0.0; on = on and m.holes.all(func(h: Vector3) -> bool: return d.distance_to(Vector2(h.x, h.y)) > h.z)
	return m.late + m.run * go if on else INF
static func span(all: Array) -> float: return all.reduce(func(a: float, m: Dictionary) -> float: return maxf(a, m.late + m.run), 0.0)   # 当たり始めから、全部が当たり終わるまで

static func sheet(all: Array) -> ArrayMesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for m: Dictionary in all:
		var ahead: Vector3 = m.dir; var side := Vector3(-ahead.z, 0, ahead.x); var wide: float = m.b if m.form == 1 else m.r; var back: float = 0.0 if m.form == 1 else -m.r
		for v: Vector2 in [Vector2(-1, 0), Vector2(1, 0), Vector2(1, 1), Vector2(-1, 0), Vector2(1, 1), Vector2(-1, 1)]:
			var at := Vector2(v.x * wide, lerpf(back, m.r, v.y))
			st.set_color(Color(m.form / 8.0, m.late / 8, m.run / 8, m.get("shade", 0.0))); st.set_uv(at); st.set_uv2(Vector2(m.r, m.b)); st.add_vertex(m.at + (Vector3.RIGHT if m.form == 4 else side) * at.x + ahead * at.y + Vector3.UP * .06)
	return st.commit()

# --- 模様の拍 --- [点いている所の始まり, 終わり, 明るさ]。ふだんは BEAT 秒に一度、下から順に点いて、順に消える。前ぶれでは拍が止まり、全部が点いたまま。大技の溜めは一つずつ増える。倒れる時は、最後の一つだけが残ってから消える
static func beat(pace: float, mode: String, k: float, n: int) -> Array[float]:
	var u := fposmod(pace, BEAT) / BEAT * 2
	match mode:
		"sleep": return [maxf(u - 1, 0), minf(u, 1), .16]
		"warn": return [0.0, 1.0, 1.25]
		"gather": return [0.0, minf(floorf(k * n + 1) / n, 1), 1.25]
		"fall": return [1.0 - 1.0 / n, 1.0, 1.1 * (1 - smoothstep(.75, 1, k))]
	return [maxf(u - 1, 0), minf(u, 1), .55]
func mode() -> String: return "fall" if dying >= 0 else "sleep" if asleep else ("gather" if art == arts().size() - 1 else "warn") if act == "warn" else "rest"

func _shine(_heat: float, lines: float, fall: float) -> void:
	var now := beat(_pace, mode(), clampf(dying / FALL if dying >= 0 else since / wind, 0, 1), rungs()); super(now[2], lines, fall)
	for m in _mats: m.set_shader_parameter("lit", Vector2(now[0], now[1]))

# --- 攻撃 ---
func tell() -> Array: return arts()[maxi(art, 0)].tell
func _aim(_a: Vector3, _b: Vector3, _d: Vector3, _far: float) -> Array: return []
func _thorn() -> Array: return []
func sealed() -> bool: return act == "recoil"   # 通さないのは、殻が砕けてのけぞる間だけ

func strike(dmg: float, by := -1, crush := false) -> bool:
	var was := stage; var ok := super(dmg, by, crush)
	if stage != was: _clear_sign(); marks = []; g.monsters.busy = 0; _owed = stage < 3
	return ok

func tick(q: Planet, me: Vector3, dt: float) -> void:
	_pace += dt; lull = LULL; if not asleep: _awake += dt
	since += dt; super(q, me, dt)
	if dying >= 0: return
	if _sign: _sign.material_override.set_shader_parameter("clock", since)
	if act == "open" and not _wound and g.on_foot():
		var b := ruin.basis.inverse(); var at := b * (me - home); var t := since - wind
		for m: Dictionary in marks: if at.y < Crypt.FLOOR + 7 and t >= touch(m, at) and t - dt <= touch(m, at) + LINGER: _fling(); break
	if act == "" and _sign: _clear_sign()

func _warn(me: Vector3) -> void:
	var all := arts(); var n := all.size(); art = choose(n, _past, _awake > FIRST and _awake - _great > AGAIN, _owed, randf()); _past.append(art); if art == n - 1: _great = _awake
	_owed = false; var it: Dictionary = all[art]; wind = it.warn; act = "warn"; left = wind; since = 0; held = 0; moves += 1; _clear_sign(); g.sound.spells.warn(tell()[0], heart(), p, tell()[1])
	var to := ruin.basis.inverse(); var a := to * (pos - home); a.y = Crypt.FLOOR; var b := to * (me - home); b.y = a.y; var d := b - a; var far := d.length(); marks = it.aim.call(a, b, d / far if far > .5 else Vector3.BACK, far); after = span(marks) + .5
	_sign = Fx.part(ruin, sheet(marks), "footing", Color(row[3]), {"wind": wind}); var holes := PackedVector3Array(marks.reduce(func(x: Array, m: Dictionary) -> Array: return x + m.get("holes", []), []))
	if holes: _sign.material_override.set_shader_parameter("holes", holes); _sign.material_override.set_shader_parameter("safe", holes.size())
	if moves == 1: g.hud.say("床の光る形の外へ逃げろ", 3)

func _burst() -> void:
	act = "open"; left = span(marks) + arts()[art].rest; _wound = false; g.shake = maxf(g.shake, 1.8); arts()[art].go.call(marks)
