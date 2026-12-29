class_name Haven
# 守りの円: 技を使うとき、先に街を囲み、閉じきるまで技を待たせる。どの街を囲むか、いつ閉じ、いつ消えるかは、ここだけで決める。
# 描くのは dome.gd、届いた力を止めるのは force.gd、敷地の内か外かは City.holds。

# 円の時刻 (秒)。音もここを読む。run: 光の円が縁を走りきる / rise: そこから膜が立ち上がり、頂で閉じる / linger: 力がおさまってから消えはじめるまで / fade: 消えきるまで
const BEAT := {"run": .34, "rise": .40, "linger": 1.5, "fade": 2.6}
# その時が来た。what は "run" 走りだす、"join" つながる、"close" 閉じる、"take" 力を受ける、"fade" 消えはじめる、"gone" 消えた。at は星の座標、power は受けた力の大きさ (0〜1.5)
signal beat(what: String, city: City, at: Vector3, power: float)

const SIGHT := 600.0         # 縁までがこれより近く、地平の上に見えている街も囲む
const STAGGER := .12         # 待つあいだに続けて唱えた技を、放つ間

class Ring:
	var city: City; var dome: Dome
	var t := 0.0             # 走りだしてからの秒
	var calm := 0.0          # 力がおさまってからの秒
	func close() -> float: return BEAT.run + BEAT.rise
	func closed() -> bool: return t >= close()

var _rings: Array[Ring] = []
var _live: Array[Force] = []   # まだおさまっていない、街を避けている技
var _queue := []               # 円を待つ技: [術者の所, 囲むべき街を返す関数, 放つ関数]
var _gap := 0.0

# --- どの街を囲むか ---
# eye から放つ技の力が、from から to までの道すじの r 以内に届くとき、囲むべき街。待つあいだに術者が入った街も囲む
func around(p: Planet, eye: Vector3, from: Vector3, to: Vector3, r: float) -> Array[City]:
	var up := eye.normalized(); var see := minf(SIGHT, sqrt(2 * p.R * maxf(eye.length() - p.R - p.ground(up), 2)) + sqrt(2 * p.R * 40))   # 地平までの隔たりに、高さ 40m の街並みが頭を出す分を足す
	return p.cities.filter(func(c): return c.distance(up) < c.span() + see or Geometry3D.get_closest_point_to_segment(c.origin(), from, to).distance_to(c.origin()) < c.span() + r)

# --- 技を待たせる ---
# need() が返す街を囲み、閉じきってから go(囲んだ街, 待ったか) を呼ぶ。囲む街がないか、もう閉じていれば、その場で呼ぶ。from は術者の所。待たせたら true
func hold(from: Vector3, need: Callable, go: Callable) -> bool:
	var cities: Array[City] = need.call(); _raise(cities, from)
	if _queue.is_empty() and _shut(cities): go.call(cities, false); return false
	_queue.append([from, need, go]); return true

func forget() -> void: _queue.clear()
func _shut(cities: Array[City]) -> bool: return cities.all(func(c): return _ring(c).closed())

# 待つあいだに狙いが動いても、放つ時に届く街がみな閉じているように、放つ直前に囲む街を決め直す
func _serve() -> void:
	while not _queue.is_empty() and _gap <= 0 and _rings.all(func(r): return r.closed()):
		var q: Array = _queue[0]; var cities: Array[City] = q[1].call(); _raise(cities, q[0])
		if not _shut(cities): return
		_queue.pop_front(); _gap = STAGGER; q[2].call(cities, true)

# 技が放たれた。避けた街の円は、おさまるまで保つ
func keep(f: Force) -> void: if not f.kept.is_empty(): _live.append(f)

func _ring(c: City) -> Ring:
	for r in _rings: if r.city == c: return r
	return null

func _raise(cities: Array[City], from: Vector3) -> void:
	for c in cities:
		var r := _ring(c)
		if r: r.calm = 0.0; continue   # 張ったままの円も、消えかけた円も、そのまま使う。膜は閉じている
		var p: Planet = c.get_parent()
		r = Ring.new(); r.city = c; r.dome = Dome.new(c, p.body.theme, from); p.add_child(r.dome); _rings.append(r); beat.emit("run", c, c.origin(), 0.0)

# 円に力が当たった (Force が知らせる)
func take(c: City, at: Vector3, power: float) -> void:
	var r := _ring(c)
	if r: r.dome.ripple(at, power); beat.emit("take", c, at, power)

# --- 毎フレーム --- lum は空の明るさ、eye はカメラ (世界の座標)
func tick(dt: float, lum: float, eye: Vector3) -> void:
	_gap = maxf(0, _gap - dt)
	_rings = _rings.filter(func(r): return is_instance_valid(r.dome) and is_instance_valid(r.city))   # 星系を移ると、星ごと消える
	for f in _live: f.tick(dt)
	_live = _live.filter(func(f): return not f.over())
	for r: Ring in _rings.duplicate():
		var was := r.t; r.t += dt
		for q in [["join", BEAT.run], ["close", r.close()]]: if was < q[1] and r.t >= q[1]: beat.emit(q[0], r.city, r.city.origin(), 0.0)
		var busy := not r.closed() or not _queue.is_empty() or _live.any(func(f): return r.city in f.kept) or _burning(r.city)
		was = r.calm; r.calm = 0.0 if busy else r.calm + dt
		if was < BEAT.linger and r.calm >= BEAT.linger: beat.emit("fade", r.city, r.city.origin(), 0.0)
		var show := 1 - smoothstep(0, 1, (r.calm - BEAT.linger) / BEAT.fade)
		r.dome.pose(dt, minf(r.t / BEAT.run, 1), clampf((r.t - BEAT.run) / BEAT.rise, 0, 1), r.t - r.close(), show, lum)
		r.city.marvel(clampf((r.t - BEAT.run) * 1.5, 0, 1) * show)
		if show <= 0: r.dome.queue_free(); _rings.erase(r); r.city.marvel(0); beat.emit("gone", r.city, r.city.origin(), 0.0)
	_tell(eye); _serve()

# 縁のすぐ外で、まだ火が燃えているか
func _burning(c: City) -> bool:
	return c.get_tree().get_nodes_in_group("fire").any(func(n): var d := c.distance(n.position.normalized()) - c.span(); return n.get_parent() == c.get_parent() and d >= 0 and d < 80)

# 技の見た目を円の縁で切るための値 (shaders/haven.gdshaderinc)。カメラに近い二つまで
var _brims := [null, null]
func _tell(eye: Vector3) -> void:
	var near := _rings.filter(func(r): return r.closed())
	near.sort_custom(func(a, b): return a.dome.global_position.distance_squared_to(eye) < b.dome.global_position.distance_squared_to(eye))
	for i in 2:
		var a := Vector4.ZERO; var b := Vector4.ZERO
		if i < near.size(): var c: City = near[i].city; var o: Vector3 = c.get_parent().global_position; var up := c.center * c.roof(); a = Vector4(o.x, o.y, o.z, c.R + c.h); b = Vector4(up.x, up.y, up.z, c.span() / c.R)
		RenderingServer.global_shader_parameter_set("haven_a%d" % i, a); RenderingServer.global_shader_parameter_set("haven_b%d" % i, b)
		var brim: ImageTexture = near[i].city.brim if i < near.size() else null; if brim == _brims[i]: continue   # 縁の起伏の表は、街が替わった時だけ渡す
		_brims[i] = brim; var e: Vector3 = near[i].city.east if brim else Vector3.ZERO
		RenderingServer.global_shader_parameter_set("haven_c%d" % i, Vector4(e.x, e.y, e.z, 1 if brim else 0)); if brim: RenderingServer.global_shader_parameter_set("haven_e%d" % i, brim)
