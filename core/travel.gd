class_name Travel
# 地図で選んだ所へ、すぐに立たせる。立つ所と向きを選び、地面と街がそろうまでの短いあいだだけ、空の色で隠す
const LONG := 5.0            # どんなに遅い機械でも、隠すのはここまで (秒)
const CLEAR := .25           # そろってから、隠した色が消えるまで
var g: Game
var _left := 0.0             # 隠している残り。0 なら、移り終えている
var _calm := 0               # そろってから描いたコマ数。初めて描く物の支度は、隠しているあいだに済ませる

func _init(game: Game) -> void: g = game

# to は spot などの答え: [立つ所 (星の座標), 正面の向き]。乗っていても、跳んでいても、石室や洞窟の中からでも移れる
func go(p: Planet, to: Array) -> void:
	if g.step_: g.step_.kill()
	g.bird.stop(); g.bird._go(Bird.Way.AWAY); g.fauna.clear(); g.monsters.clear(); g.monsters.wait = maxf(g.monsters.wait, 20)   # 着いてすぐには、目の前に現れない
	g.near = p; _stand(p, to); g.shift_origin(g.walker.pos); g.cam.fov = 75; g.cam.transform = g.walker.eye(p)
	var whole := p.prepare_ground(g.cam.position - p.position, 0); if g.ahead: g.ahead.hop()
	g.mode = Game.Mode.WALK if whole else Game.Mode.TWEEN; _left = 0.0 if whole else LONG; _calm = 0; g.hud.veil = 0.0 if whole else 1.0

func _stand(p: Planet, to: Array) -> void: g.walker.place(p.position + to[0], to[1]); g.walker.grounded = true

func tick(dt: float) -> void:
	if _left <= 0: g.hud.veil = maxf(0, g.hud.veil - dt / CLEAR); return
	var p := g.near; _left -= dt; g.cam.transform = g.walker.eye(p); var me := g.walker.pos - p.position
	_calm = _calm + 1 if p.settled() and g.ahead._due.is_empty() and p.cities.all(func(c: City) -> bool: return c.distance(me.normalized()) > c.sight() or c._held > 0) else 0
	if _calm < 4 and _left > 0: return
	_left = 0; g.mode = Game.Mode.WALK
	if not _firm(p, me.normalized()) and not g.near.rocks.close(me): var d := _near(p, me.normalized()); if d != Vector3.ZERO: _stand(p, [_on(p, d), g.walker.facing])   # 野の木と岩は、地面がそろって初めて分かる

# --- 立つ所 ---
static func _on(p: Planet, d: Vector3) -> Vector3: return d * (p.R + p.ground(d))
# 人がそのまま立っていられるか: 乾いた、ゆるい地面で、深い穴でも、岩や家や石室の中でもない
static func _firm(p: Planet, d: Vector3, room := 1.5) -> bool:
	var h := p.height(d); if h < p.sea + 1.2 or p.water(d) > h or p.dip(d) < -3: return false
	var at := d * (p.R + h); var head := at + d; var side := d.cross(Vector3(.3, .8, .5)).normalized()
	for i in 4: if absf(p.height((at + side.rotated(d, i * TAU / 4) * 3).normalized()) - h) > 1.3: return false
	if absf(p.solid(d) - h) > .3 or p.push_out(head, room) != head or p.ruin_near(at, Planet.HALL + 18) or p.cave_at(head) or p.danger(at) != Vector3.ZERO: return false
	return p.things_near(at, 8).all(func(f: Fragile) -> bool: return not f.shown or f.pos().distance_to(at) > 2.5 + f.at.basis.x.length())
# d のいちばん近くで立てる所。なければ ZERO
static func _near(p: Planet, d: Vector3, step := 3.0, many := 1500) -> Vector3:
	var side := d.cross(Vector3(.3, .8, .5)).normalized()
	for i in many: var q := (d + side.rotated(d, i * 2.4) * sqrt(i) * step / p.R).normalized(); if _firm(p, q): return q
	return Vector3.ZERO
# いちばん開けた向き: 家にも高まりにも、先をふさがれない
static func _open(p: Planet, d: Vector3, first := Vector3.ZERO) -> Vector3:
	var at := _on(p, d); var fore := first.slide(d).normalized() if first.slide(d).length() > .01 else d.cross(Vector3(.3, .8, .5)).normalized(); var best := fore; var top := -INF
	for i in 12:
		var way := fore.rotated(d, i * TAU / 12); var far := 0.0
		for s: float in [6.0, 14.0, 24.0, 36.0, 50.0, 70.0, 95.0, 130.0]:
			var q := at + way * s + d * Walker.EYE; if p.push_out(q, .5) != q or p.R + p.ground(q.normalized()) > q.length(): break
			far = s
		if far > top: top = far; best = way
	return best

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
# 街: まん中にいちばん近い、広い通り
static func city(p: Planet, c: City) -> Array:
	for i in 900:
		var o := Vector2.RIGHT.rotated(i * 2.4) * sqrt(i) * 3; var d := c.at(o.x, o.y).origin.normalized(); if c.open(o.x, o.y) and _firm(p, d, 4): return [_on(p, d), _open(p, d, c.origin() - _on(p, d))]
	return spot(p, c.center)
# 遺構: 入口の外で、入口が正面
static func ruin(p: Planet, n: Node3D) -> Array: return _before(p, n.position, n.basis.z, Planet.HALL + 24, n.position)
# 洞窟と別世界: 入口の外。岩の上に開いていることもあるので、入口の高さの足場に立つ
static func cave(p: Planet, c: Cave) -> Array:
	var up := c.mouth.normalized(); var out := c.out.slide(up).normalized(); var crags := p.crags(c.mouth, 80)
	for turn: float in [0.0, .25, -.25, .5, -.5, .8, -.8]: for far: float in [22.0, 18.0, 26.0, 31.0, 14.0, 37.0, 10.0]:
		var d := (c.mouth + out.rotated(up, turn) * far).normalized(); var at := d * (p.R + p.deck(d, c.mouth.length() + 2)); var eye := at + d * Walker.EYE; var to := c.mouth - eye
		if at.length() - p.R < p.sea + .5 or absf(at.length() - c.mouth.length()) > 9 or p.gloom_at(eye) > 0 or p.push_out(eye, 1) != eye or crags.reach(eye, to.normalized(), to.length() - 1) < to.length() - 1 or crags.reach(eye, d, 6) < 6: continue
		if range(4).all(func(i: int) -> bool: var q := (at + out.rotated(up, i * TAU / 4) * 1.5).normalized(); return absf(p.R + p.deck(q, at.length() + 2) - at.length()) < 1.6): return [at, to.slide(d).normalized()]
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
		return [_on(p, d), (at - eye).slide(d).normalized()]
	var flat := p.crags(at, 200).flat(p, up * (at.length() + 300))   # 海の中の岩では、岩の上の平らな所
	if flat != Vector3.ZERO and p.deck(flat, at.length() + 400) > p.sea + 1: return [flat * (p.R + p.deck(flat, at.length() + 400)), _open(p, flat)]
	var q := spot(p, up); return [q[0], (at - q[0]).slide(q[0].normalized()).normalized()]
