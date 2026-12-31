extends "res://tests/base.gd"
# 壊れ方: 形を削る計算 (cut.gd) が、塊の所だけを欠けさせ、割れ口をふさぎ、残りに触れないこと

func run() -> void:
	carving()
	halves()
	overlapping()
	await hosts()
	await saved()
	await healing()
	await colliding()
	await rows()
	await slender(); propped(); await posts()
	await stumps()

static func core(m: Material) -> Material: return null if m == _leaf else _core
static var _core := StandardMaterial3D.new()
static var _leaf := StandardMaterial3D.new()
static var _skin := StandardMaterial3D.new()

func solid(parts: Array) -> Cut.Solid:
	var s := Cut.read(Shape.merge(parts), core); s.mold(); return s
func verts(q: Array) -> Array: var v: PackedVector3Array = q[0][Mesh.ARRAY_VERTEX]; return Array(q[0][Mesh.ARRAY_INDEX]).map(func(i): return v[i])
func area(q: Array) -> float:
	var v := verts(q); var sum := 0.0
	for i in range(0, v.size(), 3): sum += (v[i + 1] - v[i]).cross(v[i + 2] - v[i]).length() / 2
	return sum
# 閉じた形の体積。割れ口の向きが逆だったり、ふさがっていなかったりすると、合わない
func volume(parts: Array) -> float:
	var sum := 0.0
	for q in parts: var v := verts(q); for i in range(0, v.size(), 3): sum -= v[i].dot(v[i + 1].cross(v[i + 2])) / 6
	return sum

func carving() -> void:
	title = "くり抜く"
	var s := solid([[Shape.box(10, 10, 10), Transform3D(), _skin]])
	near_eq(volume(s.parts), 1000, .1, "もとの体積")
	check(s.inside(Vector3.ZERO) == 0 and s.inside(Vector3(0, 0, 5.1)) < 0 and s.inside(Vector3(0, -4.9, 0)) == 0, "中と外が分かる")
	near_eq(s.thick(Vector3(0, 0, 5), Vector3.FORWARD), 10, .01, "厚み")
	var pair := solid([[Shape.box(4, 4, 4), Shape.at(0), _skin], [Shape.box(4, 4, 4), Shape.at(0, 0, 4.5), _skin]])
	near_eq(pair.thick(Vector3(.1, .2, 6.5), Vector3.FORWARD, 1), 8.5, .1, "狭いすき間は、詰まっているとみなす"); near_eq(pair.thick(Vector3(.1, .2, 6.5), Vector3.FORWARD, .2), 4, .1, "広いすき間は、向こう側")
	var hit := s.first_face(Vector3(0, 0, 20), Vector3.ZERO)
	check(not hit.is_empty() and hit[0].distance_to(Vector3(0, 0, 5)) < .01 and hit[1].dot(Vector3.BACK) > .99, "表面の所と向き %s" % [hit])
	check(s.first_face(Vector3(0, 0, 20), Vector3(0, 0, 10)).is_empty(), "届かない表面は見つけない")
	var at := Vector3(0, 0, 5); var c := Cut.chunk(at, 3, 7); var out := Cut.carve(s.parts, s, c, [], .43)
	var gone := 1000 - volume(out)
	check(gone > 10 and gone < 57, "球の半分ほどが欠ける %.1f" % gone)
	check(out.size() == 2 and out[1][1] == _core and area(out[1]) > 8, "割れ口に中身の材質を張る")
	var inside := 0; var far := 0.0
	for q in out: for v: Vector3 in verts(q): inside += int(Cut.within(c, v, -.45)); far = maxf(far, 0.0 if q[1] == _skin else v.distance_to(at))
	eq(inside, 0, "塊の中に、面が残らない"); check(far < 3.05, "割れ口は半径の外へ出ない %.2f" % far)
	check(volume(s.parts) > 999.9, "もとの形は変わらない")
	var twice := Cut.carve(out, s, Cut.chunk(at + Vector3(2.5, 0, 0), 3, 9), [c], .43); var more := 1000 - volume(twice); var alone := 1000 - volume(Cut.carve(s.parts, s, Cut.chunk(at + Vector3(2.5, 0, 0), 3, 9), [], .43))
	check(more > maxf(gone, alone) + 1 and more < gone + alone - .3, "重なる所を二度削っても、足した分だけ欠ける %.1f と %.1f -> %.1f" % [gone, alone, more])
	near_eq(volume(Cut.tidy(twice)), volume(twice), .01, "使わない頂点を捨てても、同じ形")
	eq(Cut.carve(s.parts, s, Cut.chunk(Vector3(0, 0, 30), 3, 1), [], .8).size(), 1, "届かなければ、割れ口はない")
	check(Cut.mesh(out).get_surface_count() == 2, "形にできる")

func halves() -> void:
	title = "割る"
	var s := solid([[Shape.cyl(1, 1, 10, 24), Transform3D(), _skin], [Shape.box(6, .01, 6), Shape.at(4), _leaf]]); var all := volume([s.parts[0]])
	var low: Array[Plane] = [Plane(Vector3(.2, -1, 0).normalized(), Vector3(0, -2, 0))]; var up: Array[Plane] = [Plane(-low[0].normal, Vector3(0, -2, 0))]
	var stump := Cut.carve(s.parts, s, low, [], .3); var top := Cut.carve(s.parts, s, up, [], .3)
	var body := func(p: Array) -> float: return volume(p.filter(func(q): return q[1] != _leaf))
	near_eq(body.call(stump), all * .3, .4, "切り株"); near_eq(body.call(stump) + body.call(top), all, .1, "上と下を合わせると、もとの体積")
	check(stump.filter(func(q): return q[1] == _leaf).all(func(q): return q[0][Mesh.ARRAY_INDEX].is_empty()), "葉は切り株に残らない")

func overlapping() -> void:
	title = "重なった部品"
	var s := solid([[Shape.box(4, 10, 4), Transform3D(), _skin], [Shape.ball(3, 6, 24), Transform3D(), _skin]])
	check(s.inside(Vector3(0, 0, 0)) == 0 and s.inside(Vector3(2.5, 0, 0)) == 0 and s.inside(Vector3(2.5, 4, 0)) < 0, "重なり合った部品でも、中と外が分かる")
	var moss := StandardMaterial3D.new(); check(solid([[Shape.box(4, 10, 4), Transform3D(), _skin], [Shape.ball(3, 6, 24), Shape.at(5), moss]]).inside(Vector3(0, 4, 0)) == 0, "重なる所の中身は、先に組んだ方")
	near_eq(s.thick(s.first_face(Vector3(9, .1, .2), Vector3(0, .1, .2))[0], Vector3.LEFT), 6, .1, "重なった部品の厚み")
	var out := Cut.carve(s.parts, s, Cut.chunk(Vector3(3, 0, 0), 1.2, 3), [], .3); check(out.size() == 2 and area(out[1]) > 1, "割れ口がふさがる")
	check(Cut.shard(3, _core).get_faces().size() > 60, "破片の形")
	var hue := func() -> Color: return Cut.shard(0, _core).surface_get_arrays(0)[Mesh.ARRAY_COLOR][0]
	var once: Color = hue.call(); hue.call(); eq(hue.call(), once, "破片の色は、何度作っても変わらない"); check(once.r > .05, "破片は黒くない %s" % once)
	var top := Node3D.new(); root.add_child(top); var heap := Debris._heap(top, _core); var box := AABB(Vector3.ONE * 9, Vector3.ONE); var one := heap.take(box); var two := heap.take(AABB(Vector3.ZERO, Vector3.ONE))
	check(Debris.alive(top) == 2 and heap.visible and Debris._heap(top, _core) == heap, "同じ形と材質の塊は、一つにまとめて描く"); eq(heap.custom_aabb, AABB(Vector3.ZERO, Vector3.ONE * 10), "動き回る範囲を、みな含む箱")
	heap.give(one); check(Debris.alive(top) == 1 and heap.used() == 1, "沈んだ塊は、また使える"); eq(heap.multimesh.visible_instance_count, two + 1, "使っている番号までだけを描く"); eq(heap.take(box), one, "空いた番号から、先に使う")
	heap.give(one); heap.give(two); check(not heap.visible, "空なら描かない"); heap.take(box); eq(heap.custom_aabb, box, "空になったら、箱も測り直す"); top.free()
	var rock := solid([[Shape.box(40, 40, 40), Transform3D(), _skin]]); var parts: Array = rock.parts; var old := []; var open := 0   # 重ねてくり抜いても、割れ口に向こうの見えるすき間がない
	for q in [[0, 0, 9, 1], [5, 1, 4, 2], [-4, 4, 4, 3], [-2, -6, 4, 4]]: var c := Cut.chunk(Vector3(q[0], q[1], 20), q[2], q[3]); parts = Cut.carve(parts, rock, c, old, 1.2); old.append(c)
	var neat := Cut.tidy(parts); check(parts.size() > 3 and neat.size() == 2, "割れ口は、いくつ欠けても材質ごとに一つの面にまとまる"); near_eq(volume(neat), volume(parts), 1, "まとめても、形は同じ")
	var hewn := Cut.mesh(parts).get_faces()
	for i in 500:
		var from := Vector3(sin(i * 1.7) * 14, cos(i * 2.3) * 14, 45); var to := Vector3(sin(i * 2.4) * 9, cos(i * 2.4) * 9, 14) * Vector3(sqrt(i / 500.0), sqrt(i / 500.0), 1); var seen := false
		for k in range(0, hewn.size(), 3):
			if (hewn[k + 2] - hewn[k]).cross(hewn[k + 1] - hewn[k]).dot(to - from) < 0 and Geometry3D.ray_intersects_triangle(from, to - from, hewn[k], hewn[k + 1], hewn[k + 2]) != null: seen = true; break
		open += int(not seen)
	check(open <= 2, "割れ口のつなぎ目から、向こうが見えない %d (ふちの髪の毛ほどの継ぎ目に、まれに当たる)" % open)
	var hall := solid([[Shape.box(12.6, 34, 4), Transform3D(Basis(Vector3.UP, .3), Vector3(0, 9, 38)), _skin], [Shape.cyl(47, 47, 3, 40), Shape.at(27.5), _skin], [Shape.box(4, 44, 4), Shape.at(51), _skin]]); var lost := 0   # 壁の上端に屋根が、屋根に尖塔がちょうど載る
	for i in 600: lost += int(hall.inside(Transform3D(Basis(Vector3.UP, .3), Vector3(0, 9, 38)) * Vector3(sin(i * 2.4) * 6, fmod(i * .37, 30) - 14, cos(i * 1.7) * 1.9)) < 0)
	eq(lost, 0, "ちょうど重なる面があっても、中を外と取り違えない (石室の壁に、向こうの見える穴が開く)")

# --- 大きな物 (breakage.gd) ---
var b: Breakage
var told := []
var slow := 0   # いちばん長くかかった削りのミリ秒
var shown: Mesh
const TALL := 60.0
# 星の中心から 1000m の地面に立つ、高さ 60・幅 40 の岩山
func hill(note := {}) -> Breakage.Host:
	if b: b.free()
	told = []; shown = null; b = Breakage.new(); b.log = note; root.add_child(b)
	b.ground = func(_d): return 1000.0
	b.broke = func(at, out, r, ma): told.append([at, out, r, ma])
	var ma := Themes.mat(Color(.4, .3, .2), 0, 0, .9, 7)
	return b.add("山", Shape.merge([[Shape.box(40, TALL, 40), Shape.at(TALL / 2 - 5), ma]]), Transform3D(Basis(), Vector3(0, 1000, 0)), func(m): shown = m)
func done() -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 5000:
		if b._busy.is_empty(): slow = maxi(slow, Time.get_ticks_msec() - t0); return
		OS.delay_msec(1); await process_frame
	check(false, "削り終わらない")
func left(h: Breakage.Host) -> float: return volume(h.solid.parts if shown == null else range(shown.get_surface_count()).map(func(i): return [shown.surface_get_arrays(i)])) / volume(h.solid.parts)

func hosts() -> void:
	title = "大きな物"
	var h := hill(); var at := Vector3(24, 1012, 0)
	b.hit(Vector3(400, 1012, 0), 40); check(b._busy.is_empty(), "届かない技では何も起きない")
	b.hit(at, 30, func(_d): return true); check(b._busy.is_empty(), "守られた所は欠けない")
	b.hit(at, 30); await done()
	check(shown != null and not told.is_empty() and h.bites.size() <= Breakage.SPOTS, "かかった所が欠ける %d" % h.bites.size())
	check(told.all(func(q): return q[0].distance_to(at) <= 30.1 and q[0].length() >= 999 and q[2] <= 30 * Breakage.BITE * 1.1 + .01), "欠けは技の範囲の中で、大きさは範囲に見合う")
	check(told.all(func(q): return q[3] is ShaderMaterial and q[3].get_shader_parameter("base").get_luminance() > .33), "割れ口は、風にさらされた面より明るい岩")
	var one := left(h); check(one < .999 and one > .8, "一度では、ほんの一部 %.3f" % one)
	var n := h.bites.size()
	for i in 25: b.hit(Vector3(sin(i * 2.4) * 24, 1000 + i * 7 % 55, cos(i * 2.4) * 24), 300); await done()
	check(h.bites.size() > n and h.bites.size() <= h.limit, "欠けの数に上限がある %d" % h.bites.size())
	check(h.bites.all(func(q): return q[1] * q[3].length() <= 60 * Breakage.SHARE + .1), "欠けの深さは、その場所の厚みに見合う上限まで")
	var full := h.bites.size(); told = []; b.hit(h.bites[0][0], 30); await done(); check(h.bites.size() == full and not told.is_empty(), "もう欠けない所でも、当たれば表面が散る")
	var core := range(20).all(func(i): return h.chunks.all(func(c): return not Cut.within(c, Vector3(0, 1000 + i * 1.8, 0))))
	print("削り一回の最長 %d ms、残り %.3f" % [slow, left(h)])
	check(left(h) > .45 and core, "何度当てても、芯と元の姿が残る %.3f" % left(h))

# 太い塊の欠けが、すぐ隣の細い柱を断ち切って、上を宙に残さないこと
func slender() -> void:
	title = "細い隣"; b = Breakage.new(); root.add_child(b); var ma := Themes.mat(Color(.5, .48, .4), 0, 0, .9, 7); var h := b.add("塔", Shape.merge([[Shape.box(40, 40, 40), Shape.at(20), ma], [Shape.box(3, 60, 3), Shape.at(30, 23), ma]]), Transform3D(Basis(), Vector3(0, 1000, 0)), func(_m): pass)
	for i in 10: b.hit(Vector3(24, 1005 + i * 4, sin(i * 2.4) * 8), 30); await done()
	var cut := range(2, 58).filter(func(y): return range(25).all(func(k): var p := Vector3(21.8 + (k % 5) * .6, 1000.0 + y, -1.2 + floori(k / 5.0) * .6); return h.chunks.any(func(c): return Cut.within(c, p))))
	check(h.bites.size() > 3 and (cut.is_empty() or cut[-1] == 57), "隣の細い柱は、胴を断ち切られない 欠け %d、切れた高さ %s" % [h.bites.size(), cut]); b.free(); b = null

func propped() -> void:
	title = "支え"; b = Breakage.new(); root.add_child(b); var stone := Themes.mat(Color(.5, .48, .4), 0, 0, .9, 7); var wall := b.add("壁", Shape.merge([[Shape.box(60, 12, 3), Shape.at(6), stone]]), Transform3D(Basis(), Vector3(0, 1000, 0)), func(_m): pass)
	wall.solid = Cut.read(wall.mesh, Breakage.core_of); wall.solid.mold(); var out := Vector3(0, 0, 1); var under := []
	for x in [-9, -6, -3, 3, 6, 9]: under.append([Vector3(x, 1004, 0), 5.0, 3, out])
	for x in [-10, 10]: under.append([Vector3(x, 1010, 0), 5.0, 5, out])
	check(b._severs(wall, [Vector3(0, 1004, 0), 6.0, 5, out], under), "下と両脇が欠けた、壁の上の端は、宙に残ると分かる")
	check(not b._severs(wall, [Vector3(0, 1010, 1.5), 5.0, 5, out], []), "上の端の欠け一つでは、何も宙に残らない"); b.free(); b = null

func saved() -> void:
	title = "記録"
	var h := hill(); b.hit(Vector3(24, 1012, 0), 30); await done(); var was := left(h); var note = JSON.parse_string(JSON.stringify(b.log)); var n := h.bites.size()
	h = hill(note); await done(); eq(h.bites.size(), n, "読み直しても同じ数だけ欠けている"); near_eq(left(h), was, .002, "同じ形"); check(told.is_empty(), "読み直しでは、破片も土煙も出ない")

func healing() -> void:
	title = "戻す"
	var h := hill(); check(not b.heal(Vector3(0, 1000, 0), 500, 0), "無傷なら、戻す物はない")
	b.hit(Vector3(24, 1012, 0), 30); await done(); var was := left(h)
	check(not b.heal(Vector3(0, -1000, 0), 500, 0), "遠くの物は戻さない")
	check(b.heal(Vector3(0, 1000, 0), 500, 0) and b.log.is_empty(), "唱えた瞬間に、記録から消える")
	b.heal(Vector3(0, 1000, 0), 500, .55); await done(); var half := left(h); check(half > was and half < 1, "少しずつ戻る %.4f -> %.4f" % [was, half])
	b.heal(Vector3(0, 1000, 0), 500, .8); b.heal(Vector3(0, 1000, 0), 500, 1); await done()
	check(shown == null and h.bites.is_empty() and h.chunks.is_empty(), "最後は、無傷の形そのものに戻る")
	b.hit(Vector3(24, 1012, 0), 30); await done(); check(shown != null, "戻った物は、また欠ける")
	title = "計算が、戻る速さに追いつかない時"
	var up := Vector3(0, 1000, 0); h = hill(); b.hit(Vector3(24, 1012, 0), 30); await done(); var first := shown; b.heal(up, 500, 0); b.heal(up, 500, .3); b.heal(up, 500, .55); b.settle(true)
	check(shown != first and h.task >= 0, "削り直しの途中で段が進んでも、出来た形は見せる"); await done(); check(h.bites[0][1] < h.full[0][1] * .6, "そのあと、進んだ段に追いつく")
	b.heal(up, 500, .8); b.heal(up, 500, 1); check(h.task >= 0, "戻り終わる時も、裏の計算を待って画面を止めない"); await done(); check(shown == null and h.bites.is_empty() and not h in b._healing, "計算が済んだら、無傷に戻る")
	for last: float in [.8, 1.0]:   # 当たりを計算している間に、段が進む、戻り終わる
		h = hill(); b.hit(Vector3(24, 1012, 0), 30); await done(); b.heal(up, 500, 0); b.hit(Vector3(-24, 1012, 0), 30); b.heal(up, 500, last); await done()
		check(b.log.has(h.id) and shown != null and not h in b._healing and h.bites.size() == b.log[h.id].size(), "その間に当たった技は、消えない %.1f" % last)

func colliding() -> void:
	title = "当たり"
	var h := hill(); h.most = 12; b.hit(Vector3(24, 1002, 0), 40); await done()
	var c: Array = h.bites[0]; var mid: Vector3 = c[0]; var wall := func(p: Vector3) -> Vector3: return Vector3(20.6, p.y, p.z) if p.x < 20.6 and p.x > 0 else p   # 山の +x の壁
	check(b.slip(mid, wall.call(mid), .6) == mid, "欠けた所には入れる")
	var deep := mid - Vector3(c[1] * 1.3, 0, 0); var out := b.slip(deep, wall.call(deep), .6)
	check(out.distance_to(deep) < wall.call(deep).distance_to(deep) and absf(out.length() - deep.length()) < .01, "奥の壁からは、欠けた所へ押し出される")
	var aside := Vector3(10, 1002, 19.0 if mid.z < 0 else -19.0); eq(b.slip(aside, Vector3(20.6, 1002, aside.z), .6), Vector3(20.6, 1002, aside.z), "欠けていない壁は、今までどおり押し返す")
	var from := Vector3(100, mid.y, mid.z); var seen := b.ray(from, Vector3.LEFT, 300); check(seen.x < 19.5 and seen.x > 0, "狙いの線は、欠けた奥の割れ口に当たる %s" % seen)
	check(b.ray(from, Vector3.RIGHT, 300) == Vector3.INF, "何もない向き"); b.free(); b = null

func rows() -> void:
	title = "まとめて描く物"
	var bush: Color = Breakage.core_of(Themes.mat(Color(.1, .4, .12))).get_shader_parameter("base"); check(bush.g > bush.r * 2, "茂みの割れ口は、中まで緑")
	var ice := Shape.shader("ice", {"base": Color(.74, .86, .94)}); var deep := Breakage.core_of(ice); check(not is_same(deep, ice) and deep.get_shader_parameter("base").b > deep.get_shader_parameter("base").r, "氷河の割れ口は、土砂の色ではなく、青い氷")
	var lava := Shape.shader("lava"); var under := Breakage.core_of(lava); check(not is_same(under, lava) and under.shader != lava.shader, "溶岩の割れ口は、光らない黒い岩")
	var bark := func(vivid: bool) -> Material: var o := Themes.mat(Color(.36, .3, .25), 0, 0, .9, 1); o.set_shader_parameter("vivid", vivid); return Breakage.core_of(o)
	check(bark.call(false) == bark.call(false) and bark.call(true) != bark.call(false) and bark.call(true) != bark.call(true), "木の芯の材質は分け合う。色を頂点が持つ木だけは分ける")
	var ball := SphereMesh.new(); ball.radius = 10; ball.height = 20; var a := ball.get_mesh_arrays(); var of := Cut.Solid._clumps(a); var full: int = a[Mesh.ARRAY_INDEX].size()
	var shed := func(r: float) -> int: var o := Vector3.ONE * r * 2; return Cut._shed(a, of, Cut.chunk(Vector3(10, 0, 0), r, 3), Vector3(10, 0, 0) - o, Vector3(10, 0, 0) + o)[Mesh.ARRAY_INDEX].size()
	var few: int = shed.call(4.0); check(few < full and few > full * .7, "緑は、かかった所だけが欠ける %d / %d" % [few, full]); eq(shed.call(24.0), 0, "大きくかかれば、塊ごと落ちる")
	if b: b.free()
	b = Breakage.new(); root.add_child(b); told = []; b.ground = func(_d): return 1000.0
	b.broke = func(at, out, r, ma): told.append([at, out, r, ma])
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = Shape.merge([[Shape.box(.3, 1.2, .3), Shape.at(.5), Themes.mat(Color(.4, .3, .2), 0, 0, .9, 7)]]); mm.instance_count = 3
	var at := range(3).map(func(i): return Transform3D(Basis.from_scale(Vector3(60, 80, 40)), Vector3(i * 60, 1000, 0)))   # 画面のない試験では、MultiMesh に置いた場所を読み戻せない。元の一つが隠れることは、撮影で見る
	var all := range(3).map(func(i): return b.add_one("柱%d" % i, mm, i, at[i]))
	b.hit(Vector3(69, 1030, 0), 24); await done()
	check(not all[1].bites.is_empty() and all[0].bites.is_empty() and all[2].bites.is_empty(), "かかった一本だけが欠ける")
	check(b.get_child_count() == 1 and b.get_child(0).mesh != mm.mesh, "欠けた一本だけを、抜き出して描く")
	check(all[1].bites.all(func(q): return q[1] * q[3].length() <= 18 * Breakage.SHARE + .2) and not told.is_empty(), "縦横で伸ばし方の違う形でも、欠けは厚みに見合う %s" % [all[1].bites.map(func(q): return q[1] * q[3].length())])
	b.hit(Vector3(120, 1030, 6), 24); await done(); check(all[2].solid == all[1].solid and not all[2].bites.is_empty(), "同じ形の支度は、一度だけ")
	b.heal(Vector3(60, 1000, 0), 500, 0); b.heal(Vector3(60, 1000, 0), 500, 1); await done(); await process_frame
	check(b.get_child_count() == 0 and b._open.is_empty() and all.all(func(h): return h.bites.is_empty()), "戻すと、もとの並びに帰る"); b.free(); b = null

func posts() -> void:
	title = "折れる柱"
	if b: b.free()
	told = []; shown = null; b = Breakage.new(); root.add_child(b); b.ground = func(_d): return 1000.0
	b.broke = func(at, out, r, ma): told.append([at, out, r, ma])
	var ma := Themes.mat(Color(.5, .48, .4), 0, 0, .9, 7); var h := b.add("列", Shape.merge(range(6).map(func(i): return [Shape.box(2, 14, 2), Shape.at(6, i * 10), ma])), Transform3D(Basis(), Vector3(0, 1000, 0)), func(m): shown = m, INF, 4, range(6).map(func(i): return [Vector3(i * 10, 0, 0), Vector3(i * 10, 13, 0), 1.0]), 3)
	var snapped := func() -> Array: return h.bites.filter(func(q): return q[2] < 0)
	b.hit(Vector3(10, 1005, 1), .9); await done(); eq(snapped.call().size(), 0, "幹より小さな技では折れない")
	told = []; b.hit(Vector3(10, 1005, 4), 7); await done(); eq(snapped.call().size(), 1, "かかった柱だけが折れる"); check(told.size() >= 3, "折れた胴が砕け落ちる")
	check(b.slip(Vector3(10, 1011, 0), Vector3(12, 1011, 0), .3) == Vector3(10, 1011, 0) and b.slip(Vector3(10, 1000.6, 0), Vector3(12, 1000.6, 0), .3) != Vector3(10, 1000.6, 0), "折れた上は通れて、根もとは残る")
	for i in 12: b.hit(Vector3(i % 6 * 10, 1006, 3), 30); await done()
	eq(snapped.call().size(), 3, "何度当てても、半分は立っている"); var was := left(h); check(was > .5 and was < .85, "残りの体積 %.3f" % was)
	var note = JSON.parse_string(JSON.stringify(b.log)); check(note["列"].filter(func(q): return q[4] < 0).size() == 3, "折れた柱も記録に残る")
	b.heal(Vector3(0, 1000, 0), 500, 0); b.heal(Vector3(0, 1000, 0), 500, .6); await done(); check(left(h) > was, "柱は下から伸びて戻る"); b.heal(Vector3(0, 1000, 0), 500, 1); await done(); check(shown == null, "もとどおり"); b.free(); b = null

func stumps() -> void:
	title = "切り株と割れ岩"
	var st := Stumps.new(); root.add_child(st); var kinds := [Flora.grown(Color(.2, .4, .1), 3, Flora.FORMS[1]), Flora.rock(Color(.4, .4, .4), 3)]
	for k in kinds.size():
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = kinds[k]; mm.instance_count = 5
		var f := Fragile.new(Fragile.ROCK if k == 1 else Fragile.TREE, "t%d" % k, Transform3D(Basis(), Vector3(k * 20, 1000, 0)), [mm], 2)
		var t0 := Time.get_ticks_msec(); st.show_at(f, true); st.show_at(f, true); check(st._late.size() == 1, "待つ間に重ねて呼んでも、一度だけ"); var main := Time.get_ticks_msec() - t0
		while st.form(kinds[k]) == null and Time.get_ticks_msec() - t0 < 8000: OS.delay_msec(1); await process_frame
		await process_frame; await process_frame
		var made := st.form(kinds[k]); check(made != null, "形が出来る")
		if made == null: continue
		print("形 %d: 表の糸 %d ms、出来るまで %d ms、面 %d -> %d" % [k, main, Time.get_ticks_msec() - t0, kinds[k].get_faces().size() / 3, made.low.get_faces().size() / 3])
		check(st._rows.size() > 0 and st._late.is_empty(), "出来しだい、根もとが見える")
		if k != 1:
			check(made.low.get_aabb().end.y < kinds[k].get_aabb().end.y * .3 and made.low.get_aabb().end.y > .3, "残るのは低い根もとだけ %s" % made.low.get_aabb())
			check(made.top.get_aabb().position.y > .1 and st.fell(f, Vector3.RIGHT), "上の部分は倒れて横たわる")
			var lies: Stumps.Fallen = st._lying.back(); check(lies.heap.used() == 1 and lies.heap.custom_aabb.has_point(f.pos()), "同じ形の木は、一つにまとめて描く"); st.clear_near(f.pos(), 5); check(lies.sinking, "戻すときは、土へ沈む"); st._gone(lies); check(lies.heap.used() == 0 and st._lying.is_empty(), "沈みきれば、場所が空く")
			for i in Stumps.LYING + 2: st.fell(f, Vector3.RIGHT)
			eq(lies.heap.used(), Stumps.LYING, "横たわる数の上限"); while not st._lying.is_empty(): st._gone(st._lying[0])
		else: check(made.low.get_aabb().size.y < kinds[k].get_aabb().size.y * .95 and made.low.get_faces().size() > 300, "岩は割れて残る")
		var row: Stumps.Row = st._rows.values().back(); st._fill(row); check(row.node.visible and row.node.multimesh.visible_instance_count == 1, "折れた分の根もとだけを描く"); st.show_at(f, true); st._fill(row); eq(row.node.multimesh.visible_instance_count, 1, "二度見せても、増えない")
		st.show_at(f, false); st._fill(row); check(not row.node.visible, "戻れば、根もとは消える")
	st.free()
