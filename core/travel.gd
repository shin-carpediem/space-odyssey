class_name Travel
# 地図で選んだ所へ、すぐに立たせる。立つ所と向きを選び、地面と街がそろうまでの短いあいだだけ、空の色で隠す
const LONG := 15000          # どんなに遅い機械でも、隠すのはここまで (ミリ秒)
const CLEAR := .25           # そろってから、隠した色が消えるまで
const REACH: Array[float] = [20, 60, 200, 1200, 600000]   # 隠した初めの数コマに描く奥行き (m)。初めて見る街を一コマで描くと、0.6 秒を超えて止まる。終わりは、ふだんの奥行き (main.gd)
var g: Game
var _till := 0               # いつまで隠すか。0 なら、移り終えている
var _look := Vector3.ZERO    # 正面に見せる所 (星の座標)。ない時は ZERO
var _seen := 99              # 隠してから描いたコマ数
var _calm := 0               # そろってから描いたコマ数。初めて描く物の支度は、隠しているあいだに済ませる

func _init(game: Game) -> void: g = game; Planet.haste = false

# to は spot などの答え: [立つ所 (星の座標), 正面の向き、(あれば) 正面に見せる所]。乗っていても、石室や洞窟の中からでも移れる
func go(p: Planet, to: Array, name := "") -> void:   # name は、隠している間に出す行き先の名
	g.hud.bound = name; g.intro.drop()
	if g.step_: g.step_.kill()
	g.bird.stop(); g.bird._go(Bird.Way.AWAY); g.fauna.clear(); g.monsters.clear(); g.monsters.wait = maxf(g.monsters.wait, 20)   # 着いてすぐには、目の前に現れない
	g.near = p; _look = to[2] if to.size() > 2 else Vector3.ZERO; _stand(p, to); g.shift_origin(g.walker.pos); g.cam.fov = 75; g.cam.transform = g.walker.eye(p)
	p.forget_ahead(); var whole := p.prepare_ground(_eye(to), 0, to[1]); if g.ahead: g.ahead.hop(p, g.cam.global_position)
	Planet.haste = not whole; g.mode = Game.Mode.WALK if whole else Game.Mode.TWEEN; _till = 0 if whole else Time.get_ticks_msec() + LONG; _calm = 0; _seen = 0; g.hud.veil = 0.0 if whole else 1.0
	if whole: _aside(p); g.cam.transform = g.walker.eye(p)

# まだ決めていない所の地面を、先に作り始める。地図で指している間に
func ready(p: Planet, to: Array) -> void: p.forget_ahead(); p.prepare_ground(_eye(to), 0, to[1], true)
static func _eye(to: Array) -> Vector3: return to[0] + to[0].normalized() * Walker.EYE

func _stand(p: Planet, to: Array) -> void: g.walker.place(p.position + to[0], to[1]); g.walker.grounded = true

func tick(dt: float) -> void:
	if _till == 0: g.hud.veil = maxf(0, g.hud.veil - dt / CLEAR); return
	if _seen < REACH.size(): g.cam.far = REACH[_seen]; _seen += 1
	var p := g.near; g.cam.transform = g.walker.eye(p); var me := g.walker.pos - p.position
	_calm = _calm + 1 if p.settled() and g.ahead._due.is_empty() and p.cities.all(func(c: City) -> bool: return c.distance(me.normalized()) > c.sight() or c._held > 0) else 0
	if _calm < 4 and Time.get_ticks_msec() < _till: return
	_till = 0; Planet.haste = false; g.mode = Game.Mode.WALK
	if p.crags(me).beside(me, 1.5) or not p.rocks.close(me) and not _firm(p, me.normalized()): var d := _near(p, me.normalized()); if d != Vector3.ZERO: _stand(p, [_on(p, d), g.walker.facing])   # 野の木と岩は、地面がそろって初めて分かる
	_aside(p)

# 正面に見せる所が、すぐ前の木に隠れていれば、少し脇へ寄る。見通しのよさは、木のほかは変えない
func _aside(p: Planet) -> void:
	var me := g.walker.pos - p.position; if _look == Vector3.ZERO or not hid(p, me, _look): return
	var d := me.normalized(); var side := d.cross(Vector3(.3, .8, .5)).normalized(); var free := _free(p, me, _look)
	for i in range(1, 80):
		var q := (me + side.rotated(d, i * 2.4) * sqrt(i) * 1.5).normalized(); if not _firm(p, q): continue
		var at := _on(p, q); if absf(at.length() - me.length()) < 3 and not hid(p, at, _look) and _free(p, at, _look) > free - 3: _stand(p, [at, (_look - at).slide(q).normalized()]); return
static func _free(p: Planet, at: Vector3, look: Vector3) -> float: var eye := at + at.normalized() * Walker.EYE; return p.crags(at, 80).reach(eye, (look - eye).normalized(), minf(eye.distance_to(look), 80))
# at に立って look を見る時、26 m までの木が、枝葉でまん中をふさぐか
static func hid(p: Planet, at: Vector3, look: Vector3) -> bool:
	var d := at.normalized(); var way := (look - at).slide(d); var far := minf(way.length() - 3, 26); way = way.normalized()
	return p.things_near(at + way * 13, 16).any(func(f: Fragile) -> bool: var v := (f.pos() - at).slide(d); var on := v.dot(way); return f.shown and f.kind == Fragile.TREE and f.top > 3 and on > 0 and on < far and v.distance_to(way * on) < 3.5)   # 枝葉の広がり

# --- 立つ所 ---
static func _on(p: Planet, d: Vector3) -> Vector3: return d * (p.R + p.ground(d))
# 人がそのまま立っていられるか: 乾いた、ゆるい地面で、崖の縁でも、深い穴でも、岩や家や石室の中でもない
static func _firm(p: Planet, d: Vector3, room := 1.5) -> bool:
	var h := p.height(d); if h < p.sea + 1.2 or p.water(d) > h or p.dip(d) < -3: return false
	var at := d * (p.R + h); var head := at + d; var side := d.cross(Vector3(.3, .8, .5)).normalized()
	for i in 4: if absf(p.height((at + side.rotated(d, i * TAU / 4) * 3).normalized()) - h) > 1.3: return false
	for i in 8: if h - p.height((at + side.rotated(d, i * TAU / 8) * 5).normalized()) > 2.4: return false   # 崖の縁
	if absf(p.solid(d) - h) > .3 or p.push_out(head, room) != head or p.ruin_near(at, Planet.HALL + 18) or p.cave_at(head) or p.danger(at) != Vector3.ZERO or p.crags(at, 60).beside(at, 1.5): return false
	return p.things_near(at, 8).all(func(f: Fragile) -> bool: return not f.shown or f.pos().distance_to(at) > 2.5 + f.at.basis.x.length())
# d のいちばん近くで立てる所。なければ ZERO
static func _near(p: Planet, d: Vector3, step := 3.0, many := 1500) -> Vector3:
	var side := d.cross(Vector3(.3, .8, .5)).normalized()
	for i in many: var q := (d + side.rotated(d, i * 2.4) * sqrt(i) * step / p.R).normalized(); if _firm(p, q): return q
	return Vector3.ZERO
# way の先が、家にも高まりにもふさがれずに、どこまで開けているか
static func _clear(p: Planet, d: Vector3, way: Vector3) -> float:
	var far := 0.0
	for s: float in [6.0, 14.0, 24.0, 36.0, 50.0, 70.0, 95.0, 130.0]:
		var q := _on(p, d) + way * s + d * Walker.EYE; if p.push_out(q, .5) != q or p.R + p.ground(q.normalized()) > q.length(): break
		far = s
	return far
# いちばん開けた向き
static func _open(p: Planet, d: Vector3) -> Vector3:
	var fore := d.cross(Vector3(.3, .8, .5)).normalized(); var ways := range(12).map(func(i: int) -> Vector3: return fore.rotated(d, i * TAU / 12)); var far := ways.map(func(w: Vector3) -> float: return _clear(p, d, w))
	return ways[far.find(far.max())]

# どこでも。海なら、いちばん近い岸
static func spot(p: Planet, d: Vector3) -> Array:
	var at := d if p.natural_height(d) >= p.sea + 1.2 else _shore(p, d); var q := _near(p, at)
	if q == Vector3.ZERO: q = _near(p, at, 20.0, 4000)   # 急な山の中や、広くえぐれた跡の中
	if q == Vector3.ZERO: q = at
	return [_on(p, q), _open(p, q)]
static func _shore(p: Planet, d: Vector3) -> Vector3:
	var side := d.cross(Vector3(.3, .8, .5)).normalized(); var r := 30.0
	while r < p.R * PI:   # 輪を広げて、陸を探す
		for i in 48:
			var way := side.rotated(d, i * TAU / 48); var q := d.rotated(d.cross(way), r / p.R); if p.natural_height(q) < p.sea + 2: continue
			var s := r; while s > r / 1.12 and p.natural_height(d.rotated(d.cross(way), s / p.R)) > p.sea + 1.5: q = d.rotated(d.cross(way), s / p.R); s -= 4   # 岸まで戻る
			return q
		r *= 1.12
	return d
# 街: 広い通りで、まん中の目印の側が開けていて、見上げられる所。並木と街灯のすぐそばは避ける
# 1 か所に 0.1 秒かかることがある。till (us) を過ぎたら空を返し、同じ memo で呼べば、続きから探す
static func city(p: Planet, c: City, memo := {}, till := INF) -> Array:
	if memo.is_empty(): memo.i = 300; memo.first = []; memo.posts = c.things.filter(func(f: Fragile) -> bool: return f.kind == Fragile.TREE or f.kind == Fragile.LAMP).map(func(f: Fragile) -> Vector3: return f.at.origin)
	var posts: Array = memo.posts; var first: Array = memo.first
	while memo.i < 3000:
		if Time.get_ticks_usec() > till: return []
		var i: int = memo.i; memo.i += 1
		var o := Vector2.RIGHT.rotated(i * 2.4) * sqrt(i) * 3; var d := c.at(o.x, o.y).origin.normalized(); var at := _on(p, d); var way := (c.origin() - at).slide(d).normalized()
		if not c.open(o.x, o.y) or first and _clear(p, d, way) < 36 or not _firm(p, d, 4) or posts.any(func(q: Vector3) -> bool: return q.distance_squared_to(at) < 49): continue   # 手間の軽い順に
		if _clear(p, d, way) >= 36: return [at, way]
		if first.is_empty(): first.append_array([at, _open(p, d)])
	return first if first else spot(p, c.center)
# 遺構: 入口の外で、入口が正面
static func ruin(p: Planet, n: Node3D) -> Array: return _before(p, n.position, n.basis.z, Planet.HALL + 24, n.position + n.basis.y * 6)   # 床を目がけると、見通しが地面にもぐる
# 洞窟と別世界: 入口の外。岩の上に開いていることもあるので、入口の高さの足場に立つ
static func cave(p: Planet, c: Cave) -> Array:
	var up := c.mouth.normalized(); var out := c.out.slide(up).normalized(); var crags := p.crags(c.mouth, 80)
	for turn: float in [0.0, .25, -.25, .5, -.5, .8, -.8]: for far: float in [22.0, 18.0, 26.0, 31.0, 14.0, 37.0, 10.0]:
		var d := (c.mouth + out.rotated(up, turn) * far).normalized(); var at := d * (p.R + p.deck(d, c.mouth.length() + 2)); var eye := at + d * Walker.EYE; var to := c.mouth - eye
		if at.length() - p.R < p.sea + .5 or absf(at.length() - c.mouth.length()) > 9 or p.gloom_at(eye) > 0 or p.push_out(eye, 1) != eye or crags.reach(eye, to.normalized(), to.length() - 1) < to.length() - 1 or crags.reach(eye, d, 6) < 6: continue
		if range(4).all(func(i: int) -> bool: var q := (at + out.rotated(up, i * TAU / 4) * 1.5).normalized(); return absf(p.R + p.deck(q, at.length() + 2) - at.length()) < 1.6): return [at, to.slide(d).normalized(), c.mouth]
	return _before(p, c.mouth, out, 24, c.mouth)
# 自然遺産: 全体が見える所。日を背にする。滝は、落ち口の正面
static func site(p: Planet, n: Node3D, sun: Vector3) -> Array:
	var fore := n.basis.z if p.pools.any(func(q: Falls.Site) -> bool: return q.node == n) else sun
	return _before(p, n.position, fore, maxf(n.get_meta("r") + 16, n.get_meta("top") * 1.5), n.position + n.basis.y * n.get_meta("top") * .6)
# at から fore の側へ far m ほど離れ、look がさえぎられずに見える所
static func _before(p: Planet, at: Vector3, fore: Vector3, far: float, look: Vector3) -> Array:
	var up := at.normalized(); fore = fore.slide(up).normalized()
	for k: float in [1.0, 1.15, 1.3, .9, 1.6]: for i in 24:
		var d := (at + fore.rotated(up, ceilf(i / 2.0) * (1 - 2 * (i % 2)) * TAU / 24) * far * k).normalized(); if not _firm(p, d): continue
		var eye := _on(p, d) + d * Walker.EYE; if range(1, 9).any(func(s: int) -> bool: var q := eye.lerp(look, s / 12.0); return p.R + p.height(q.normalized()) > q.length() or p.push_out(q, .5) != q and not p.ruin_near(q, Planet.HALL + 10)): continue
		return [_on(p, d), (at - eye).slide(d).normalized(), look]
	var top := at.length() + 400; p.crags(at, 200)   # 海の中の岩では、水ぎわに近い裾。切り立っていて立てなければ、いちばん近い岸から眺める
	for i in 24:
		var way := fore.rotated(up, ceilf(i / 2.0) * (1 - 2 * (i % 2)) * TAU / 24); var s := far * 1.3
		while s > 20:
			var d := (at + way * s).normalized(); var h := p.deck(d, top); s -= 5; if h < p.sea + 1: continue
			if h > p.sea + 25: break
			var foot := d * (p.R + h); var side := d.cross(up).normalized(); var head := foot + d * Walker.EYE; if p.danger(foot) != Vector3.ZERO or p.push_out(head, .8) != head or not range(4).all(func(q: int) -> bool: return absf(p.deck((d + side.rotated(d, q * TAU / 4) * 1.5 / p.R).normalized(), top) - h) < 1.2): continue
			return [foot, (at - foot).slide(d).normalized()]
	var q := spot(p, up); return [q[0], (at - q[0]).slide(q[0].normalized()).normalized()]
