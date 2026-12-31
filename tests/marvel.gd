extends "res://tests/base.gd"
# 地球のほかの星の異物に、体も鳥も当たる。すり抜けず、回る部分に巻き込まれず、跳ね飛ばされない
const STEP := 1 / 60.0
var p: Planet
var n: MeshInstance3D
var trail := []            # 直前の足もとの [位置, 立つ面までの高さ, 手をかけた壁]。落ちた時に出す
var parts: Array            # n の、動かない形と回る部分

# 調べる異物の種類。長いので、二つずつ marvel_*.gd に分ける
func kinds() -> Array: return ["machine", "colony"]
# その異物の立つ星。星のなくなった種類は、火星の野に立ててみる。逆さの神殿は、いた星と同じ大きさと起伏の野に。火星の大きさでは、欠けた縁の薄い角を一コマだけ 17cm かすめる所がある (まだ直していない)
static func land(kind: String) -> Body:
	var all := Galaxy.bodies(); var own := all.filter(func(b): return b.theme == kind)
	return own[0] if own else all.filter(func(b): return b.name == "火星")[0].with({"odd": kind}).with({"R": 1700.0, "amp": 144.5, "seed": 40534, "sea": 0.0} if kind == "ancient" else {})

func trials() -> void: grow(); closed(); open_(); spin(); stir(); walk(); wait(); top(); ram()

func run() -> void:
	var only := OS.get_environment("ONLY")
	for kind in [only] if only else kinds():
		p = Planet.new(); p.setup(land(kind), 1); p.position = Vector3.ZERO; title = Marvels.KINDS[kind][0]
		check(p.wonders.size() > 0 and p.rocks != null, "異物があり、面を読んでいる")
		if p.wonders.is_empty(): continue
		n = p.wonders[0]; for q in p.rocks.rocks: q.read(true)
		check(p.rocks.rocks.all(func(q): return q._mesh == q.node.mesh and not q._faces.is_empty()), "同じ形を分け合っても、どれも面を持つ")
		parts = p.rocks.rocks.filter(func(q): return q.node == n or q.node.get_parent() == n)
		trials(); p.rocks.drop(); p.free()
	eq(Marvels.KINDS.size(), 6, "marvel_*.gd に分けた種類の合計")

# 見えている面に、a から b までが当たるか。いまの節の向きから、じかに調べる
func hit(a: Vector3, b: Vector3) -> bool:
	return parts.any(func(q): var inv: Transform3D = (n.transform if q.node == n else n.transform * q.node.transform).affine_inverse(); return not q._tri.intersect_segment(inv * a, inv * b).is_empty())
func turn(bodies: Array) -> void: Marvels.turn(p, STEP, bodies)
func body(w: Walker) -> Array: return [w.pos, Footing.HEAD, 0.0]
func go(w: Walker) -> float: turn([body(w)]); return n.get_meta("go", 1.0)

# 遠くから近づくと、点から育って現れる。着くころには、立つ面と同じ大きさ
func grow() -> void:
	var up := n.position.normalized(); var was := n.transform; var last := 0.0; var jump := 0.0
	for i in 121:
		Marvels.look(p, up * p.R * (6.2 - i * .01)); var size := n.scale.y if n.visible else 0.0; jump = maxf(jump, absf(size - last)); last = size
	Marvels.look(p, up * (p.R + 200)); check(jump < .05 and last > .99, "急に現れない (%.2f)" % jump); check(n.visible and n.transform.is_equal_approx(was), "近くでは元の大きさ")

# at が部品の中か。上へ数えて、出る面のほうが多ければ中 (Footing の、上から数えるやり方とは別に確かめる)
func inside(at: Vector3, up: Vector3) -> bool:
	return parts.any(func(q):
		var from := at; var out := 0
		for k in 64:
			var h: Dictionary = q.cast(from, up)
			if h.is_empty(): break
			var f: int = h.face_index * 3; out += 1 if (q._faces[f + 2] - q._faces[f]).cross(q._faces[f + 1] - q._faces[f]).dot(q.inv.basis * up) > 0 else -1; from = q.at * (h.position as Vector3) + up * .002
		return out > 0)

# 宙に浮く部分の下は、埋もれた所に数えない (草木が残る)
func open_() -> void:
	var under := 0; var bare := 0; var fly := 0; var side := n.basis.x.normalized(); var up := n.position.normalized()
	for i in 900:
		var d := (n.position + side.rotated(up, i * 2.4) * sqrt(i) * 2).normalized(); var at := d * (p.R + p.height(d)); var above := _first(at + d * .1, at + d * 300)   # 部品の中から始まった線は、外へ出る面に当たる
		if above and above[2] and above[0].distance_to(at) > 8 and not inside(at, d): under += 1; bare += int(p.sunken(at)); fly += int(p.rocks.under(d, at.length() + .1) > at.length() + 1)
	print("%s 浮いた下 %d か所、埋もれた扱い %d" % [title, under, bare]); check(bare == 0 and fly == 0, "浮いた部分の下は、埋もれていない (%d / %d)。鳥も人も、上の面へ飛ばされない (%d)" % [bare, under, fly])

# 真上からの光線が、入った数だけ出る。部品の面がぴったり重なっていると、一枚と数えて、中と外を取り違える
func closed() -> void:
	for q in parts:
		var bad := 0; var many := 0
		for i in 4000:
			var l := Vector3(q.box.position.x + q.box.size.x * fposmod(i * .754878, 1.0), 0, q.box.position.z + q.box.size.z * fposmod(i * .569840, 1.0)); var dir: Vector3 = (q.seat * l).normalized(); var r: float = q.high; var deep := 0; var hits := 0; var lost := false
			for k in 64:
				var h: Dictionary = q.cast(dir * r, -dir)
				if h.is_empty(): break
				r = (q.at * (h.position as Vector3)).length() - .002; var f: int = h.face_index * 3; hits += 1; deep += 1 if (q._faces[f + 2] - q._faces[f]).cross(q._faces[f + 1] - q._faces[f]).dot(q.inv.basis * dir) > 0 else -1; lost = lost or deep < 0
			if hits: many += 1; bad += int(lost or deep != 0)
		check(bad <= many / 50, "面の数え落としがない (%d / %d 本)" % [bad, many]); print("%s 数え落とし %d / %d" % [title, bad, many])

func spin() -> void:
	if parts.size() < 2: return
	var q = parts[1]; var was: Transform3D = q.node.transform; for i in 60: turn([])
	check(not q.node.transform.is_equal_approx(was), "だれもいなければ回る"); check(q.at.is_equal_approx(n.transform * q.node.transform), "立つ面も、見える向きと同じに回る")

func spot(far: float) -> Vector3: var d := (n.position + n.basis.x * far).normalized(); return d * (p.R + p.wade(d))   # 異物から far m の地面
func pace(who: Array, secs: float) -> Array:   # who がそこにいるまま secs 秒: [終わりの速さ, 一コマの変わり方の最大]
	var last: float = n.get_meta("pace", 1.0); var jump := 0.0
	for i in int(secs * 60): turn(who); var v: float = n.get_meta("pace", 1.0); jump = maxf(jump, absf(v - last)); last = v
	return [last, jump]
# 人が近づくと速さがゆっくり変わり、離れるとゆっくり戻る。変わるのは決めた星だけで、鳥には応えない
func stir() -> void:
	if parts.size() < 2: return
	var most: float = Marvels.STIR.get(p.body.odd, 1.0); var r: float = n.get_meta("r"); var up := n.position.normalized()
	var idle := pace([], 2); var fly_by := pace([[n.position + up * 400, 0.0, 4.0], [spot(r + 20) + up * 40, 0.0, 4.0]], 10); var far := pace([[spot(r * 3), Footing.HEAD, 0.0]], 10)
	var near := pace([[spot(r), Footing.HEAD, 0.0]], 20); var soon := pace([[spot(r * 3), Footing.HEAD, 0.0]], .5); var back := pace([[spot(r * 3), Footing.HEAD, 0.0]], 25)
	print("%s 応える: ふだん %.2f 鳥 %.2f 遠く %.2f そば %.2f 離れて半秒 %.2f 戻り %.2f" % [title, idle[0], fly_by[0], far[0], near[0], soon[0], back[0]])
	check(is_equal_approx(idle[0], 1) and absf(fly_by[0] - 1) < .01 and absf(far[0] - 1) < .01, "そばに人がいなければ、いつもの速さ"); check(absf(near[0] - most) < .05, "そばでは %.1f 倍の速さ (%.2f)" % [most, near[0]])
	check(maxf(near[1], back[1]) < .03 and (most == 1 or soon[0] > lerpf(1, most, .8)), "速さは、ゆっくり変わる"); check(absf(back[0] - 1) < .02, "離れると、もとの速さに戻る (%.2f)" % back[0])

# どの向きから走り込んでも、突き抜けず、埋まらず、一コマで飛ばされない
func walk() -> void:
	var far := float(n.get_meta("r")) + 25; var through := 0; var sunk := 0; var leap := 0.0; var rise := 0.0; var touched := 0; var up0 := n.position.normalized()
	var deep := 0.0
	for i in 12:
		_way = []; var out := n.basis.x.rotated(up0, i * TAU / 12 + .05); var from := (n.position + out * far).normalized(); var w := Walker.new(); w.place(from * (p.R + p.wade(from)), -out); var goal := (n.position + out.cross(up0) * (i % 3 - 1) * 25).normalized()
		for f in 60 * 25:
			if f < 60 * 14: w.facing = (goal * w.pos.length() - w.pos).slide(w.pos.normalized()).normalized()   # 中心を過ぎたら、そのまま向こうへ
			var was := w.pos; var before := [w.grip != Vector3.ZERO, w.grounded, snappedf(w.rise, .1)]; go(w); w.step(p, Vector2.ZERO, Vector2(0, 1), true, f % 200 == 150, STEP); var up := w.pos.normalized(); var by := w.pos - was
			leap = maxf(leap, by.slide(up).length()); rise = maxf(rise, by.dot(up)); touched += int(w.grip != Vector3.ZERO)
			trail.append([n.transform.affine_inverse() * w.pos, snappedf(p.rocks.under(up, w.pos.length()) - w.pos.length(), .01), n.transform.basis.inverse() * w.grip]); if trail.size() > 8: trail.pop_front()
			if by.dot(up) > Footing.LIP + .05: tell("跳ね", i, f, was, w, before)
			var cut := breach(was + was.normalized() * 1.2, w.pos + up * 1.2)
			if cut > .15:
				through += 1; if through < 4: tell("突き抜け %.2f m" % cut, i, f, was, w, before)
			deep = maxf(deep, cut)
			if [Vector3.ZERO, n.basis.x * .1, n.basis.x * -.1, n.basis.z * .1, n.basis.z * -.1].all(func(e): return hit(w.pos + up * .4 + e, w.pos + up * 1.5 + e)):   # 角を 10cm 以内でかすめるのは数えない
				sunk += 1; if sunk % 60 == 1: print("  埋まり: 向き %d %d コマ 足 %s 下 %.2f 手 %s 立つ %s" % [i, f, n.transform.affine_inverse() * w.pos, p.rocks.under(up, w.pos.length()) - w.pos.length(), w.grip != Vector3.ZERO, w.grounded])
	print("%s 走る: 深さ %.2f 突き抜け %d 埋まり %d 横 %.2f 上 %.2f 壁に手 %d" % [title, deep, through, sunk, leap, rise, touched])
	check(through == 0, "突き抜けない (%d)" % through); check(sunk == 0, "埋まらない (%d)" % sunk); check(leap < 1.0 and rise < Footing.LIP + .05, "跳ね飛ばされない (横 %.2f 上 %.2f)" % [leap, rise])

# 胸が a から b へ動いた時の、面の内側の深さ。入った面から測り、外へ出たら 0 に戻る。向かい合う面を一コマで抜けた時は厚み、隣り合う面の角を切った時は、角からの深さ
var _way := []             # 入った所の [点, 外向きの法線]
func breach(a: Vector3, b: Vector3) -> float:
	if a.distance_to(b) < .001: return 0.0
	var go_ := _first(a, b); var back := _first(b, a)
	if not go_.is_empty() and go_[2] and not back.is_empty() and back[2]: _way = []; var far: float = go_[0].distance_to(back[0]); var way := a.direction_to(b); return far if go_[1].dot(back[1]) < -.5 else far * absf(go_[1].dot(way) * back[1].dot(way))
	if not go_.is_empty(): _way = [go_[0], go_[1]] if go_[2] else []
	return maxf(0, (_way[0] - b).dot(_way[1])) if _way else 0.0
func _first(a: Vector3, b: Vector3) -> Array:   # a から見て、はじめに当たる面の [点, 外向きの法線, 外から入るか]
	var best := []; var far := INF
	for q in parts:
		var h: Dictionary = q._tri.intersect_segment(q.inv * a, q.inv * b)
		if h.is_empty(): continue
		var at: Vector3 = q.at * (h.position as Vector3); if at.distance_to(a) >= far: continue
		var f: int = h.face_index * 3; var out: Vector3 = (q.at.basis * (q._faces[f + 2] - q._faces[f]).cross(q._faces[f + 1] - q._faces[f])).normalized(); far = at.distance_to(a); best = [at, out, out.dot(b - a) < 0]
	return best
func tell(what: String, i: int, f: int, was: Vector3, w: Walker, before: Array) -> void:
	var inv := n.transform.affine_inverse(); var over := func(at: Vector3) -> float: return p.rocks.under(at.normalized(), at.length()) - at.length()
	print("  直前 %s\n  %s: 向き %d %d コマ %s -> %s 下 %.2f -> %.2f 前 [手, 立つ, 上下] %s 後 %s %s 地面 %.2f" % [trail, what, i, f, inv * was, inv * w.pos, over.call(was), over.call(w.pos), before, w.grip != Vector3.ZERO, w.grounded, p.R + p.wade(w.pos.normalized()) - w.pos.length()])

# 立ったままの人のそばを回り続けても、押されも、埋まりもしない。三分
func wait() -> void:
	if parts.size() < 2: return
	var moved := 0.0; var sunk := 0; var held := 0; var up0 := n.position.normalized()
	for i in 40:
		var d := (n.position + n.basis.x.rotated(up0, i * 2.4) * (4 + i * 2.6)).normalized(); var w := Walker.new(); w.place(d * (p.R + p.wade(d)), n.basis.x); if hit(w.pos + d * .3, w.pos + d * 1.8): continue
		w.grounded = true; for f in 5: w.step(p, Vector2.ZERO, Vector2.ZERO, false, false, STEP)
		var at := w.pos
		for f in 60 * 180:
			if go(w) == 0: held += 1; break   # 触れる手前で止まった。ここからは動かない
			if f % 6: continue
			w.step(p, Vector2.ZERO, Vector2.ZERO, false, false, STEP); moved = maxf(moved, w.pos.distance_to(at)); sunk += int(hit(w.pos + d * .3, w.pos + d * 1.8))
		w.step(p, Vector2.ZERO, Vector2.ZERO, false, false, STEP); moved = maxf(moved, w.pos.distance_to(at)); sunk += int(hit(w.pos + d * .3, w.pos + d * 1.8))
		for f in 60: turn([])   # 離れれば、また回る
		check(n.get_meta("go") == 1.0, "離れると、また回る")
	print("%s 待つ: 動いた %.2f 埋まり %d 止まった %d / 40" % [title, moved, sunk, held]); check(moved < .1 and sunk == 0, "立つ人は押されない (%.2f m、埋まり %d)" % [moved, sunk])

# 上に乗ると、止まって支える。落とされも、運ばれもしない
func top() -> void:
	var worst := 0.0; var stood := 0
	for q in parts:
		var faces: PackedVector3Array = q._faces; var c := 0
		for i in range(0, faces.size(), 3):   # 上を向いた平らな面の真ん中
			var a: Vector3 = q.at * faces[i]; var b: Vector3 = q.at * faces[i + 1]; var e: Vector3 = q.at * faces[i + 2]; var mid := (a + b + e) / 3; var up := mid.normalized(); var nor := (e - a).cross(b - a)
			if nor.length() < 2 or nor.normalized().dot(up) < .97 or mid.length() < p.R + p.height(up) + 1 or absf(p.rocks.under(up, mid.length() + .2) - mid.length()) > .1: continue
			var w := Walker.new(); w.place(mid, n.basis.x); w.grounded = true; for f in 120: go(w); w.step(p, Vector2.ZERO, Vector2.ZERO, false, false, STEP)
			worst = maxf(worst, w.pos.distance_to(mid)); stood += 1; c += 1; if c >= 8: break
	print("%s 乗る: %d か所 ずれ %.2f" % [title, stood, worst]); check(stood == 0 or worst < .5, "乗ったまま動かない (%.2f m)" % worst)

# 鳥は、どこから当たっても中へ入らない
func ram() -> void:
	var through := 0; var hits := 0; var high: float = n.get_meta("top"); var up := n.basis.y
	for i in 60:
		var side := n.basis.x.rotated(up, i * TAU / 60); var at := n.position + side * 260 + up * high * (.05 + .95 * (i % 7) / 7.0); var way := (n.position + up * high * (.1 + .8 * (i % 5) / 5.0) - at).normalized()
		for f in 100:
			turn([[at, 0.0, 4.0]]); var to := p.rocks.glide(at, at + way * 5, 4)   # 秒速 300m
			if to.distance_to(at + way * 5) > .01: hits += 1
			if hit(at, to): through += 1
			at = to
	print("%s 鳥: 当たり %d 突き抜け %d" % [title, hits, through]); check(hits > 0, "鳥が当たる"); check(through == 0, "鳥は突き抜けない (%d)" % through)
