extends "res://tests/play.gd"
# 野にある大きな岩: 人も船も中へ入れず、上に立て、割れれば割れた形に当たる。草木、動物、モンスターが尋ねる地面は変わらない
const DT := 1.0 / 60
var ONLY := OS.get_environment("ONLY")
var p: Planet

func run() -> void:
	await boot(); g.fauna.wait = 1e9
	for q: Planet in g.planets.filter(func(q): return q.landable and (ONLY == "" or q.body.name in ONLY)): p = q; await field(q)
	if ONLY and not "地球" in ONLY: return
	p = planet("地球"); await ship_at(p, meadow_(p), 60); await calm_down()
	await landing(); await broken(); await saved()

func calm_down() -> void: await frames(20); await until(func(): return p.pending.is_empty() and p.done.is_empty(), 15); await frames(20)
func meadow_(q: Planet) -> Vector3:   # 街、遺構、自然遺産から離れた、ゆるい野
	for i in 4000:
		var d := Vector3(sin(i * 1.3), sin(i * 2.7) * .7, cos(i * 1.9)).normalized(); var h := q.height(d)
		if h > q.sea + 6 and not q.in_city(d, 150) and q.normal_at(d).dot(d) > .97 and (q.rocks == null or not q.rocks.near(d * (q.R + h), 200)) and not q.ruin_near(d * q.R, 200): return d
	return Vector3.UP
func all_rocks() -> Array: return p.things_near(g.ship.position - p.position, 300).filter(func(f): return f.kind == Fragile.ROCK and p.stands(f))
func solid_ones() -> Array: return all_rocks().filter(func(f): return p._stony.values().any(func(l): return f in l))
func tall(f: Fragile) -> float: return (f.mesh().get_aabb().end.y * f.at.basis.x.length() - .15)

# 体 (腰、胸、目) が、岩の中にあるか。真上へ向けた線が、面から出る数が入る数より多ければ中 (底の開いた形はあるが、上はどれも閉じている)。
# 極や継ぎ目をかすめる線があるので、少しずつ傾けた三本ともそうなら。面に触れているだけ (5cm まで) は数えない
func buried(at: Vector3) -> bool:
	var up := at.normalized(); var side := up.cross(Vector3(.3, .8, .5)).normalized(); var crags := p.crags(at)
	return [.6, 1.0, 1.7].any(func(h): var q: Vector3 = at + up * h; return crags.field.any(func(r): return range(3).all(func(i): return inside(r, q, (up + side.rotated(up, .4 + i * TAU / 3) * .06).normalized()))) and range(8).all(func(i): return crags.reach(q, side.rotated(up, i * TAU / 8), .05) >= .05))
func inside(r: Footing.Rock, at: Vector3, way: Vector3) -> bool:
	var deep := 0
	for i in 40:
		var hit := r.cast(at, way); if hit.is_empty(): break
		var f: int = hit.face_index * 3; var out := -(r._faces[f + 2] - r._faces[f]).cross(r._faces[f + 1] - r._faces[f]).dot(r.inv.basis * way)   # hit.normal は、いつも手前を向くので使えない
		deep += 1 if out < 0 else -1; at = r.at * (hit.position as Vector3) + way * .003
	return deep > 0
# at から to の向きへ sec 秒歩く。戻り値 [着いた所, 中にあったコマ数, いちばん高い所]
func walk(at: Vector3, to: Vector3, sec: float, run := false) -> Array:
	var w := Walker.new(); w.place(p.position + at, (to - at).slide(at.normalized()).normalized()); var bad := 0; var high := 0.0
	for i in int(sec * 60):
		var me := w.pos - p.position; w.facing = (to - me).slide(me.normalized()).normalized() if (to - me).slide(me.normalized()).length() > .3 else w.facing
		w.step(p, Vector2.ZERO, Vector2(0, 1) if (to - me).slide(me.normalized()).length() > .3 else Vector2.ZERO, run, false, DT); me = w.pos - p.position
		if i % 5 == 1 and buried(me): bad += 1   # 置いた所が隣の岩の中なら、はじめの一コマで外へ出る
		high = maxf(high, me.length())
		if (to - me).slide(me.normalized()).length() < .3 and w.vel.length() < .1: break
	return [w.pos - p.position, bad, high]
# まっすぐ歩いて出られなければ、人がするように、ほかの向きへも歩いてみる。出られた向きの数 (はじめから出られたら 8)
func leave(at: Vector3, to: Vector3, sec: float) -> int:
	var b := walk(at, to, sec); var up := at.normalized()
	if b[0].slide(up).distance_to(to.slide(up)) < 1: return 8
	var side := up.cross(Vector3(.3, .8, .5)).normalized(); var ways := range(8).filter(func(i): var a := walk(b[0], floor_at(b[0] + side.rotated(up, i * TAU / 8) * 22), sec); return a[0].slide(up).distance_to(b[0].slide(up)) > 18).size()
	print("  %s: まっすぐは出られない。止まった所の高さ %.1f、ほかの %d/8 の向きへは出られる" % [title, b[0].length() - floor_at(b[0]).length(), ways]); return ways
# 岩の上の、体を置ける広さのある所で、いちばん高い点
func crown(f: Fragile) -> Vector3:
	var c := f.pos(); var up := c.normalized(); var x := up.cross(Vector3(.3, .8, .5)).normalized(); var z := x.cross(up); var s := f.at.basis.x.length(); var crags := p.crags(c); var best := Vector3.ZERO
	for i in range(-12, 13): for j in range(-12, 13):
		var at := c + (x * i + z * j) * s * .12; var h := crags.under(at.normalized())
		if h > best.length() and range(6).all(func(k): return absf(crags.under((at + x.rotated(up, k * TAU / 6) * .25).normalized()) - h) < .35): best = at.normalized() * h
	return best
func floor_at(at: Vector3) -> Vector3: return at.normalized() * (p.R + p.wade(at.normalized()))

func field(q: Planet) -> void:
	title = q.body.name; await ship_at(q, meadow_(q), 60); await calm_down()
	var big := solid_ones().filter(func(f): return f.at.basis.x.length() > 2 and p.normal_at(f.pos().normalized()).dot(f.pos().normalized()) > .93).slice(0, 3); var mid := solid_ones().filter(func(f): return f.at.basis.x.length() < 1.4).slice(0, 2)
	check(big.size() >= 2 and mid.size() == 2, "試す岩がある %d %d" % [big.size(), mid.size()])
	for f: Fragile in big + mid:
		var s := f.at.basis.x.length(); var c := f.pos(); var up := c.normalized(); var side := up.cross(Vector3(.3, .8, .5)).normalized(); var tops := 0; var top := crown(f); var bad := 0; var out := 0; var got := []
		for i in 6:
			var from := floor_at(c + side.rotated(up, i * TAU / 6) * (s * 3 + 3)); var far := floor_at(c - side.rotated(up, i * TAU / 6) * (s * 3 + 3))
			var a := walk(from, top, 12 + s * 6); bad += a[1]; tops += int(a[0].length() > top.length() - .5 and a[0].distance_to(top) < 1 and not buried(a[0]))
			out += int(leave(a[0], far, 12 + s * 6) > 3); got.append(snappedf(a[0].distance_to(top), .1))
			var r := walk(from, far, 4 + s, true); bad += r[1]
		check(bad == 0, "大きさ %.1f: 体は岩の中に入らない %d" % [s, bad]); check(tops >= (5 if p.body.map else 1), "大きさ %.1f: まわりから登って、いちばん上に立てる %d/6 %s" % [s, tops, got]); check(out == 6, "大きさ %.1f: そこから離れられる %d/6" % [s, out])
	var f: Fragile = big[0]; var c := crown(f); var up := c.normalized(); var base := floor_at(c)
	check(c.length() > p.R + p.ground(up) + tall(f) * .4 and absf(p.ground(up) - maxf(p.open_ground(up), p.rocks.under(up) - p.R if p.rocks else -INF)) < .001 and not p.sunken(base), "草木、動物、モンスターが尋ねる地面には、岩を足さない")
	var low := all_rocks().filter(func(q): return tall(q) < Planet.KNEE); check(low.all(func(q): return not p._stony.values().any(func(l): return q in l)), "膝より低い岩には当たらない %d" % low.size())
	check(buried(c - up * 1.4), "岩の中の体を、見分けられる"); check(not buried(c + up * .1), "岩の上の体は、外にいる")
	for w: Vector3 in [base + up * .2, base.lerp(c, .6)] + range(12).map(func(i): return floor_at(f.pos() + up.cross(Vector3(.3, .8, .5)).normalized().rotated(up, i * 2.4) * f.at.basis.x.length() * .1 * i) + up * (.1 + i % 4)):   # 岩の中で保存されていた
		var a := walk(w, w, .5); check(a[1] == 0 and not buried(a[0]), "岩の中に置かれても、外か上へ出る"); if w.distance_to(c) < c.distance_to(base) + .1: check(leave(a[0], floor_at(c + up.cross(Vector3(.3, .8, .5)).normalized() * 20), 30) > 3, "そこから歩いて離れられる")
	var hit := 0; var side := up.cross(Vector3(.3, .8, .5)).normalized()
	c = f.pos(); up = c.normalized()
	for i in 8:   # 船は、低く飛んで来ても突き抜けない
		var way := side.rotated(up, i * TAU / 8); var at := c + up * tall(f) * .5 - way * 45
		for k in 25:
			var next := p.crags(at).glide(at, at + way * 4.3, 4.0); if p.crags(next).sight(at, next, 0.0) != next: hit += 1
			at = next
	eq(hit, 0, "船は、秒速 260m でも岩を通りぬけない")

func landing() -> void:
	title = "着陸"; var f: Fragile = solid_ones().filter(func(q): return q.at.basis.x.length() > 2)[0]; var up := f.pos().normalized()
	await ship_at(p, up, 30); await tap(KEY_F); check(await until(func(): return g.mode == g.Mode.WALK, 5), "岩の真上でも着陸できる")
	var ship: Vector3 = g.ship.position - p.position; var me: Vector3 = g.walker.pos - p.position
	check(not p.crags(ship).beside(ship, 4) and ship.distance_to(f.pos()) < 60 and absf(ship.length() - p.R - p.ground(ship.normalized()) - 1.5) < .1, "岩に触れず、すぐ脇の地面に降りる %.0f m" % ship.distance_to(f.pos()))
	check(not buried(me), "降りた人も、岩の外にいる"); await boarded()
	var at := up * (f.pos().length() + tall(f) * .5); var way := up.cross(Vector3(.3, .8, .5)).normalized(); g.ship.position = p.position + at - way * 40; g.ship.vel = way * 90; g.ship.speed = 90; var near := INF
	for i in 60: var was: Vector3 = g.ship.position; g.ship.position += way * 1.5; g._bump(was); near = minf(near, p.crags(at).reach(g.ship.position - p.position, way, 60.0))
	check(near > 1, "飛んで来た船は、岩の手前で止まるか、越える %.1f m" % near)

func broken() -> void:
	title = "割れた岩"; var all := solid_ones().filter(func(q): return q.at.basis.x.length() > 2); var f: Fragile = all[0]; var up := f.pos().normalized(); var rock := func() -> Array: return p.crags(f.pos()).field.filter(func(q): return q.at.origin.distance_to(f.pos()) < .01)
	eq(rock.call().map(func(q): return q.node.mesh), [f.mesh()], "はじめは、見えている形")
	p.set_broken(f, true); check(await until(func(): return rock.call().map(func(q): return q.node.mesh) == [p.stumps.form(f.mesh()).low], 10), "割れると、残った下の形に当たる")
	check(p.crags(f.pos()).under(up) < f.pos().length() + tall(f) * .8, "割れ目では、低い所に立つ"); var a := walk(floor_at(f.pos() + up.cross(Vector3(.3, .8, .5)).normalized() * 16), f.pos(), 20); check(a[1] == 0, "割れた岩の中にも入らない %d" % a[1]); var b := walk(a[0], floor_at(f.pos() - up.cross(Vector3(.3, .8, .5)).normalized() * 20), 20); check(b[0].distance_to(f.pos()) > 14, "割れ目に挟まれない %.1f" % b[0].distance_to(f.pos()))
	p.set_broken(f, false); await frames(8); eq(rock.call().map(func(q): return q.node.mesh), [f.mesh()], "戻れば、元の形")
	var gone: Fragile = all[1]; gone.draw(false); await frames(8); check(p.crags(gone.pos()).field.all(func(q): return q.at.origin.distance_to(gone.pos()) > .01), "見えなくなった岩には、当たらない"); gone.draw(true)

func saved() -> void:
	title = "岩の間"; var all := solid_ones(); var pairs := []
	for a: Fragile in all: for b: Fragile in all: if a.id < b.id and a.pos().distance_to(b.pos()) < (a.at.basis.x.length() + b.at.basis.x.length()) * 1.9: pairs.append([a, b])
	check(pairs.size() > 0, "すき間の狭い二つの岩がある %d" % pairs.size())
	for q in pairs.slice(0, 6):
		var mid: Vector3 = (q[0].pos() + q[1].pos()) / 2; var up := mid.normalized(); var free := 0; var bad := 0
		for i in 6: var to := floor_at(mid + up.cross(Vector3(.3, .8, .5)).normalized().rotated(up, i * TAU / 6) * 18); var a := walk(floor_at(mid), to, 22); bad += a[1]; free += int(a[0].distance_to(mid) > 13)
		check(free == 6 and bad == 0, "岩の間に立っても、どの向きへも出られる %d/6 中 %d" % [free, bad])
