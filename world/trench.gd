class_name Trench extends Planet.Crater
# 地面を一直線にえぐった溝。底は丸く深く、縁は盛り上がる。穴 (Planet.Crater) と同じ列に並び、同じ時計で深くなり、復活の魔法で埋まり、記録に残る。
# 使い方: var line := Trench.fit(p, 始点, 終点, 半幅) で、街・遺構・自然遺産・水晶の柱の手前までに縮め、空でなければ Trench.carve(p, line, 半幅, 深さ)。始点と終点は、星の中心からの向き
# 式は shaders/trench.gdshaderinc と同じ。片方だけを変えると、見える地面と立つ高さが食い違う
const SHOWN := 8             # 一度に描ける数。shaders/trench.gdshaderinc の配列の長さと一致させること
const CLEAR := 2.25          # 半幅のこの倍より離れれば、上げ下げも焼け跡もない (幅の揺らぎ 1.19 × 焼け跡の縁 1.85)
const COOL := 5.0            # 底に残る赤い熱が、冷めて消えるまでの秒
const RUN := .55             # 溝が端まで走りきるのは、深くなりきるまで (Planet.SINK) のこの割合

var a: Vector3; var b: Vector3; var span := 0.0; var heat := 0.0   # dir は真ん中、r は半幅、span は長さの半分

func _init(q: Array) -> void:
	a = Vector3(q[0], q[1], q[2]).normalized(); b = Vector3(q[3], q[4], q[5]).normalized(); r = q[6]; dir = (a + b).normalized()

# --- 刻む ---
static func fit(p: Planet, from: Vector3, to: Vector3, half: float) -> Array[Vector3]:
	var n := int(from.distance_to(to) * p.R / half * 2) + 1; var out: Array[Vector3] = []; var mid := from.slerp(to, .5) * p.R; var far := from.distance_to(to) * p.R / 2 + half * 2
	var posts: Array = p.gem.pillars.filter(func(q): return q.foot.distance_to(mid) < far + q.foot.length() - p.R + q.w) if p.gem else []   # 水晶の星の、壊れない大きな柱
	for i in n + 1:
		var d := from.slerp(to, float(i) / n)
		if _free(p, d, half * 1.7) and posts.all(func(q): return q.foot.normalized().distance_to(d) * p.R > half * 1.3 + q.w): out.append(d)
		elif not out.is_empty(): break
	var line: Array[Vector3] = []; if out.size() > 6: line.assign([out[0], out[-1]])
	return line   # 短い切れはしになるなら、刻まない

# そこを中心に r まで崩れても、街にも、遺構と参道にも、自然遺産にも届かないか
static func _free(p: Planet, d: Vector3, r: float) -> bool:
	return not p.in_city(d, r + 15) and not p.ruin_near(d * p.R, r + 130) and p.wonders.all(func(n): return n.position.normalized().distance_to(d) * p.R > n.get_meta("r") + r + 10)

static func carve(p: Planet, line: Array[Vector3], half: float, depth: float, hot := true) -> void:   # hot: 底に赤い熱が残る
	var list: Array = p.scars.trenches.get_or_add(p._crater_key(), []); var u := line[0]; var v := line[1]
	list.append([u.x, u.y, u.z, v.x, v.y, v.z, half, depth])
	if list.size() > Scars.MAX_TRENCHES: list.pop_front()   # 古いものから風化する
	p._reshape(); var made: Array = p.craters.filter(func(c): return c is Trench and c.goal > 0 and c.a.is_equal_approx(u) and c.b.is_equal_approx(v))
	if p.stumps: for c: Trench in made: p.stumps.hurl(c, p.R)
	if not hot: return
	for c: Trench in made: p.create_tween().tween_method(func(q: float): c.heat = 1 - q * q; _glow([p.mat], _some(p.craters)), 0.0, 1.0, COOL)

# --- 穴の仕組み (Planet) から呼ばれる ---
# 記録を読む。old にある同じ溝は使い回し、見つかったものを old から抜く
static func read(p: Planet, old: Array) -> Array[Planet.Crater]:
	var out: Array[Planet.Crater] = []
	for q in p.scars.trenches.get(p._crater_key(), []):
		var t := Trench.new(q); t.span = t.a.distance_to(t.b) * p.R / 2; var i := old.find_custom(func(c): return c is Trench and c.a.is_equal_approx(t.a) and c.b.is_equal_approx(t.b))
		if i >= 0: t = old.pop_at(i)
		t.aim(q[7]); out.append(t)
	return out

# pos から r 以内にかかる溝を、記録から消す
static func fill(p: Planet, pos: Vector3, r: float) -> bool:
	var list: Array = p.scars.trenches.get(p._crater_key(), []); var d := pos.normalized()
	var left := list.filter(func(q): return Trench.new(q)._off(d, 1.0) * p.R > r + q[6])
	if left.size() == list.size(): return false
	p.scars.trenches[p._crater_key()] = left; return true

# 向き d に、溝がかかっているか。かかっていれば、そこにいちばん近い溝の芯 (逃げる元になる所)。なければ ZERO
static func under(list: Array, d: Vector3, R: float) -> Vector3:
	for c in list: if c is Trench and c.goal > 0 and c._q(d, R, 1.0) < 1.15: return c._core(d, 1.0)
	return Vector3.ZERO

# 溝だけを描く側へ伝え、残りの丸い穴を返す
static func _some(list: Array) -> Array: return list.filter(func(c): return c is Trench).slice(0, SHOWN)
static func _glow(to: Array, some: Array) -> void: for m in to: m.set_shader_parameter("trench_hot", PackedFloat32Array(some.map(func(c): return c.heat)))
static func tell(to: Array, list: Array) -> Array:
	var some := _some(list); _glow(to, some)   # 並びが変われば、熱の並びも変わる
	var c := PackedVector4Array(some.map(func(q): var n: Vector3 = q.a.cross(q.b).normalized(); return Vector4(n.x, n.y, n.z, pow(q.r * CLEAR, 2))))
	for m in to: m.set_shader_parameter("trench_n", some.size()); if c: m.set_shader_parameter("trench_c", c)
	_send(to, some); return list.filter(func(c): return not c is Trench)
static func tell_depth(to: Array, list: Array) -> Array:
	var some := _some(list)
	if not some.is_empty(): _send_tip(to, some)   # 始点と幅は変わらない。毎コマ、草木の材質の数だけ送るので、動く分だけにする
	return list.filter(func(c): return not c is Trench)
static func _send(to: Array, some: Array) -> void:
	if some.is_empty(): return
	var u := PackedVector4Array(some.map(func(c): return Vector4(c.a.x, c.a.y, c.a.z, c.r)))
	for m in to: m.set_shader_parameter("trench_a", u)
	_send_tip(to, some)
static func _send_tip(to: Array, some: Array) -> void:
	var v := PackedVector4Array(some.map(func(c): var e: Vector3 = c._tip(c._run()); return Vector4(e.x, e.y, e.z, c.depth)))
	for m in to: m.set_shader_parameter("trench_b", v)

# --- 形 ---
func _run() -> float: return 1.0 if goal <= 0 or from > 0 else clampf(t / RUN, .01, 1)   # 刻まれるときは、始点から終点へ走る。埋まるときと、浅くなるときは、全体が一度に動く
func _tip(run: float) -> Vector3: return a.lerp(b, run).normalized()
func _core(d: Vector3, run: float) -> Vector3:
	var ab := _tip(run) - a; return (a + ab * clampf((d - a).dot(ab) / maxf(ab.length_squared(), 1e-12), 0, 1)).normalized()
func core(d: Vector3) -> Vector3: return _core(d, 1.0)
func away(d: Vector3) -> float: return _off(d, 1.0) / 1.19   # 1.19 は、下の _q で幅がいちばん広がる所
func _off(d: Vector3, run: float) -> float: return d.distance_to(_core(d, run))
func _q(d: Vector3, R: float, run: float) -> float:   # 芯からの隔たりが、その場所の半幅の何倍か。幅はまっすぐに揃えず、ゆっくり広がり狭まる
	var c := _core(d, run); var s := a.distance_to(c) * R / r; return d.distance_to(c) * R / (r * (1 + .12 * sin(s * 1.7) + .07 * sin(s * 4.3 + 1)))
func far(d: Vector3, R: float) -> float: return _q(d, R, _run())
func lift(d: Vector3, R: float) -> float:
	if d.distance_to(dir) * R > span + r * 2.1: return 0.0
	return rim(_q(d, R, _run()))
