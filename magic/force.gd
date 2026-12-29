class_name Force
# 一つの技の力が、大地と、その上のものへ届く、ただ一つの出口。壊す・えぐる・追い散らす・火を放つのは、みなここを通す。
# 守りの円 (haven.gd) に囲まれた街には、何も通さない。どの街を避けるかは放つ時に決まり、あとから変わらない。
const EDGE := 1.6            # 穴の縁の盛り上がりが終わる所の、半径に対する割合 (Planet.dip)
const TAIL := 4.0            # 技が終わってから、飛び散ったものが落ちきるまでの秒

var p: Planet
var kept: Array[City]        # この技から守られている街
var _from: Vector3           # 術者の所 (星の座標)
var _felt: Callable          # 円に力が当たったと知らせる先: (街, 所, 強さ)
var _left := 30.0            # おさまるまでの秒。技が終われば TAIL に縮む。どの技もこれより短い

func _init(planet: Planet, cities: Array[City] = [], from := Vector3.ZERO, felt := Callable()) -> void:
	p = planet; kept = cities; _from = from; _felt = felt

# --- おさまるまで ---
func rest() -> void: _left = minf(_left, TAIL)
func tick(dt: float) -> void: _left -= dt
func over() -> bool: return not is_instance_valid(p) or (_left <= 0 and p.still())

# --- 街に効くか --- 尋ねるのはここだけ。dir は星の中心からの向き
func spares(dir: Vector3) -> bool: return _over(dir) != null
func _over(dir: Vector3) -> City:
	for c in kept: if c.covers(dir): return c
	return null
func _within(c: City, pos: Vector3) -> bool: return c.covers(pos.normalized()) and pos.length() - c.R - c.h < c.film(pos.normalized())

# --- 大地とその上のものへ ---
# at から r 以内の、まだ壊れていないもの
func targets(at: Vector3, r: float) -> Array: return p.things_near(at, r).filter(func(f): return not p.scars.has(f.id) and not spares(f.pos().normalized()))

# えぐる。自然遺産の足もとまでは広げない。地面だけが下がると、岩が宙に浮く
func dig(at: Vector3, r: float, depth: float) -> void:
	var fit := r
	for n in p.wonders: fit = minf(fit, (at.normalized().distance_to(n.position.normalized()) * p.R - n.get_meta("r")) / EDGE)
	if fit >= minf(r, 6.0): p.dig(at, fit, depth * fit / r, kept)
# 自然遺産のような大きな物を、かかった所だけ欠けさせる
func chip(at: Vector3, r: float) -> void: if p.grand: p.grand.strike(at, r, spares)
func wreck(at: Vector3, r: float) -> void: p.wreck(at, r, kept)

# 逃げるべき所を告げる。戻り値を calm に渡すと、取り消す
func warn(up: Vector3, r: float) -> Array:
	var zone := [up, r, kept]; p.falling.append(zone); return zone
func calm(zone: Array) -> void: p.falling.erase(zone)
func scatter(fauna: Fauna, at: Vector3, r: float) -> void: fauna.scatter(at, r, spares)

func fire(at: Vector3, size: float, sec: float, wait := 0.0) -> void: if not spares(at.normalized()) and not p.sunk(at): Fx.fire(p, at, size, sec, wait)

# --- 円に当たる ---
# 力が当たって止まる面: 地面か、守られた街の上では円の膜
func floor_at(dir: Vector3) -> Vector3:
	var c := _over(dir); return dir * (p.R + p.ground(dir) if c == null else c.R + c.h + c.film(dir))

# 飛び散ったものは、円の中へ入らず、膜の上をすべる
func outside(pos: Vector3) -> Vector3:
	for c in kept: if _within(c, pos): return pos.normalized() * (c.R + c.h + c.film(pos.normalized()))
	return pos

# 技の中心が守られた街の中なら、縁の手前の地面へ引き出す。真上からなら膜の上。縁がすぐ目の前なら、そのまま (見た目は円の縁で切れる)
func aim(at: Vector3) -> Vector3:
	var c := _over(at.normalized())
	if c == null: return at
	if c.covers(_from.normalized()): return floor_at(at.normalized())
	var edge := _cross(_from, at, func(q): return c.covers(q.normalized())).normalized(); var gap := edge.distance_to(_from.normalized()) * p.R
	return at if gap < 45 else floor_at(edge.move_toward(_from.normalized(), minf(40, gap * .35) / p.R).normalized())

const SHIVER := 2.4          # 届かなくても、力の及ぶ半径のこの倍までなら、膜はかすかに揺れる
# at を中心に r まで届く力が、円に当たる。from は力の来る所
func press(at: Vector3, r: float, from := _from) -> void:
	for c in kept:
		var dir := at.normalized(); var gap := c.distance(dir) - c.span()
		if gap >= r * SHIVER or not _felt: continue
		var spot := dir * (c.R + c.h + c.film(dir))
		if gap >= 0: spot = (c.center + (dir - c.center).normalized() * c.span() / c.R).normalized() * (c.R + c.h + c.sill(dir) + maxf(r - gap, r * .3) * .25)
		elif not _within(c, from): spot = _cross(from, dir * (c.R + c.h + c.sill(dir)), func(q): return _within(c, q))
		_felt.call(c, spot, clampf(r / 90, .4, 1.5) * (1 - .6 * clampf(gap / r / SHIVER, 0, 1)))

# a から b へ進んで、within が初めて真になる所
static func _cross(a: Vector3, b: Vector3, within: Callable) -> Vector3:
	var lo := 0.0; var hi := 1.0
	for i in 48: if within.call(a.lerp(b, (i + 1) / 48.0)): lo = i / 48.0; hi = (i + 1) / 48.0; break
	for i in 10:
		var q := (lo + hi) / 2
		if within.call(a.lerp(b, q)): hi = q
		else: lo = q
	return a.lerp(b, hi)
