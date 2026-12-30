class_name Town extends City
# 地球のほかの星に残した、広い街。world/wide.py の道の網の上に、区ごとに役目の違う建物を建てる。
# まん中の敷地だけがならされていて、外れは元の野の起伏にそのまま建つ。だから遺構も野の扉も動かない。
# 建てる下ごしらえは裏で済ませ、升ごとに少しずつ立てる。近づいても画面が止まらない
const PLOT := 170.0          # 建物をまとめて描く升の一辺
const CLOSE := 300.0         # これより遠い升は、箱に窓だけの粗い建物で描く
const STEP := 7.0            # 高さの控えの間隔
const BIN := 40.0            # 当たりを調べる升の一辺
const TILT := .62            # 道と家を置ける、いちばん急な坂 (横に 1 m で上がる高さ)。world/wide.py は、これより少し緩い所を選ぶ
const PLINTH := 10.0         # 斜面の家が載る石積みの深さ。平らな所では地面に隠れている
static var _maps := {}
static func maps() -> Dictionary:
	if _maps.is_empty(): _maps = JSON.parse_string(FileAccess.get_file_as_string("res://world/wide.json"))
	return _maps

class Plot:   # ひと升ぶん。下ごしらえは裏の糸が埋め、立てるのは表の糸
	var mid: Vector2; var lots := {}      # 形の番号 -> [姿勢, 物] の列
	var lamps := []; var trees := []; var blocks := []   # [姿勢, 物] / 粗い建物 [x, z, 高さの足もと, 幅, 高さ, 向き, 物]
	var far: MeshInstance3D; var up := false
var land: Planet
var plots := {}
var lift := PackedFloat32Array(); var side := 0   # 街の高さから測った、野の起伏の控え
var bins := {}               # 升 -> 建物
var job := -1                # 裏の下ごしらえ
var _style := {}
var porches := []            # 建物の口と道をつなぐ、短い道筋
var steam: MultiMesh; var vents := []   # 街じゅうの湯気 [姿勢, 物]。壊れた建物からは出ない

func reach() -> float: return wide + 40
func span() -> float: return wide

# --- 守りの円のすそ --- 縁の地面に沿わせる。街を作る時に、裏で一度だけ測る
const RIM := 768             # 縁を測る数
const HEM := 4.0             # 縁の高さが、中へ向かって薄れる速さ。shaders/haven.gdshaderinc の HEM と一致させること
const LIP := 10.0            # 地面の光の輪の、縁から内と外への幅 (m)。同じく LIP と一致させること
var _rim := PackedFloat32Array(); var _strip: Image   # 縁の地面の高さ (街の高さから)。東から南へ回る順 / 描く側へ渡す同じ表
func sill(dir: Vector3) -> float:
	if brim == null:   # 絵の表は、描く側へ渡すので表の糸で作る
		if _rim.is_empty(): _measure()
		brim = ImageTexture.create_from_image(_strip)
	var u := fposmod(atan2(dir.dot(south), dir.dot(east)) / TAU, 1) * RIM; var i := int(u)
	return lerpf(_rim[i % RIM], _rim[(i + 1) % RIM], u - i) * pow(minf(distance(dir) / wide, 1), HEM)
func _ground(a: float, r: float) -> float:
	var th := 2 * asin(r / 2 / R); return land.natural_height(center * cos(th) + (east * cos(a) + south * sin(a)) * sin(th)) - h
func _measure() -> void:
	var rim := PackedFloat32Array(); rim.resize(RIM); var img := Image.create_empty(RIM, 3, false, Image.FORMAT_RH)
	for i in RIM:
		var a := i * TAU / RIM; rim[i] = snappedf(maxf(_ground(a, wide), maxf(_ground(a - PI / RIM, wide), _ground(a + PI / RIM, wide))) + .2, .125)   # 目盛りのあいだの盛り上がりにも埋もれないよう、隣との高いほうを採る
		for j in 3: img.set_pixel(i, j, Color(rim[i] if j == 1 else _ground(a, wide + (j - 1) * LIP) + .3, 0, 0))
	_strip = img; _rim = rim
func sight() -> float: return wide + 250

# 野の起伏。控えから補間する
func rise(x: float, z: float) -> float:
	if lift.is_empty(): return 0.0
	var u := clampf(x / STEP + side * .5, 0, side - 1.01); var v := clampf(z / STEP + side * .5, 0, side - 1.01); var i := int(u); var j := int(v); var k := j * side + i
	return lerpf(lerpf(lift[k], lift[k + 1], u - i), lerpf(lift[k + side], lift[k + side + 1], u - i), v - j)
func at(x: float, z: float, alt := 0.0, yaw := 0.0) -> Transform3D: return super(x, z, alt + rise(x, z), yaw)

# 道や家を置ける所か: 水の上、急な斜面、遺構と参道、野の扉の前には置かない
func open(x: float, z: float, room := 4.0) -> bool:
	var a := rise(x, z); var up := at(x, z).origin
	if h + a < land.sea + 2 or absf(rise(x + 6, z) - a) > TILT * 6 or absf(rise(x, z + 6) - a) > TILT * 6: return false
	return clear(up, room)
# 遺構と参道、野の扉の前を避けているか
func clear(up: Vector3, room: float) -> bool:
	for s in land._sites:
		var l := (up - s.origin) * s.basis   # 遺構から見た位置。+Z が参道
		if Vector2(l.x, l.z).length() < Planet.HALL + 40 + room or Vector2(l.x, l.z - clampf(l.z, 0, 125)).length() < 26 + room: return false
	return _doors.all(func(d: Vector3) -> bool: return d.distance_to(up) > 9 + room)
var _doors: Array[Vector3]   # 野の扉の場所。裏の糸からは、節の位置を読めない
# 道と家でふさがっているか (world/wide.py が 8m の升で控えている)
var _full := PackedByteArray()
func taken(dir: Vector3) -> bool:
	var q := _flat(dir); var n: int = map.cells; var i := int(q.x / 8 + n * .5); var j := int(q.y / 8 + n * .5)
	if i < 0 or j < 0 or i >= n or j >= n: return false
	return _full[(j * n + i) >> 3] >> ((j * n + i) & 7) & 1 == 1

func build(style: Dictionary, index: int, sd: int, prefix: String) -> void:
	_doors.assign(land.doors.map(func(d): return d.position)); _style = style; crowd.visible = false; add_child(crowd)
	# 目印: 遠くの空からも見分けられるよう、中心の一棟だけ大きく建てる
	var mark: Array = style.plan.centers.reduce(func(a, b): return a if a[2] > b[2] else b); var k := minf(1.8, 48.0 / mark[1])
	var rest: float = 0.0; for q in style.kinds.size(): if not style.solo[q]: rest = maxf(rest, style.size[q][1] * ZONE[0][3])   # 中心の、いちばん高い家並み
	var tall := clampf(maxf(rest * 1.15, wide * .25) / (mark[2] * k), 1, 1.7)   # 街の広さに見合う背丈まで、少し引き伸ばす
	var f := Fragile.new(Fragile.BUILDING, "%s:0" % prefix, at(0, 0).scaled_local(Vector3(k, k * tall, k)), [], 0); _attach(f, _afloat(_house(f.id, 0, 0, mark[1] * k, mark[2] * k * tall), mark[4] if mark.size() > 4 else 0.0, mark[5] if mark.size() > 4 else 0.0, k, k * tall), mark[1] * k, mark[2] * k * tall)
	_draw(Shape.merge(mark[0]), [[f.at, f]], 9000, null)
	job = WorkerThreadPool.add_task(_prepare.bind(style, index, sd, prefix))

func _house(id: String, x: float, z: float, r: float, top: float) -> Building:
	var b := Building.new(); b.city = self; b.id = id; b.x = x; b.z = z; b.radius = r; b.top = top; b.y = rise(x, z); return b
# 浮く塔: 岩の半径と、塔の底の高さ
func _afloat(b: Building, stem: float, base: float, fit: float, tall: float, sunk := 0.0, yaw := 0.0) -> Building:
	b.foot = stem * fit; b.under = base * tall + sunk
	if b.foot > 0: b.mouth = Vector2(sin(yaw), cos(yaw)); b.fit = fit
	return b
# 口の両脇の岩 (Themes._mouth) に当たったときの、押し出す向きと長さ。口の中へは歩いて入れる
static func _jamb(b: Building, d: Vector2, margin: float) -> Vector2:
	var u := d.dot(b.mouth); var side := b.mouth.orthogonal(); var s := d.dot(side); var a := absf(s); var front := b.foot * .933 + 3.5 * b.fit + margin
	if u < b.foot * .5 or u > front or a < 1.2 * b.fit - margin or a > 2.75 * b.fit + margin: return Vector2.ZERO
	var out := 2.75 * b.fit + margin - a; var inner := a - (1.2 * b.fit - margin); if 1.2 * b.fit < margin: inner = 1e9   # 小さな家の口には入れない
	if front - u < minf(out, inner): return b.mouth * (front - u + .01)
	return side * signf(s) * ((out + .01) if out < inner else -(inner + .01))

# 区ごとに建てる形: [高さの順位の下限, 上限, 高さの倍率の下限, 上限, 一つきりの形か, 升ごとに混ぜる形の数]
const ZONE := [[.66, 1.0, 1.15, 1.7, false, 4], [.30, .80, .75, 1.25, false, 4], [0.0, .38, .6, .95, false, 3], [.0, 1.0, .7, 1.0, true, 3], [0.0, .30, .5, .85, false, 2], [.0, 1.0, .8, 1.1, true, 2]]
# 裏の糸で、街ふたつぶんが同時に走ることがある。型の決まらない演算を二本の糸が同時に初めて行うとエンジンごと落ちるので、演算と比較に使う値は、必ず型を付けた変数に受ける
func _prepare(style: Dictionary, index: int, sd: int, prefix: String) -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = sd + index * 31 + 9; var n := int(wide * 2 / STEP) + 4; var tall := PackedFloat32Array(); tall.resize(n * n)
	for j in n: for i in n:
		var x := (i - n * .5) * STEP; var z := (j - n * .5) * STEP
		if x * x + z * z < pow(wide + 25, 2): tall[j * n + i] = land.natural_height((center + (east * x + south * z) / R).normalized()) - h
	side = n; lift = tall; _measure()
	var count: int = style.kinds.size(); var girth: Array[float] = []; var tops: Array[float] = []; for q in count: girth.append(style.size[q][0]); tops.append(style.size[q][1])
	var plain: Array[int] = []; var solo: Array[int] = []
	for q in count:
		var alone: bool = style.solo[q]
		if not alone: plain.append(q)
		elif girth[q] > 0: solo.append(q)
	plain.sort_custom(func(a: int, b: int) -> bool: return tops[a] < tops[b]); var taste := {}   # 升と区ごとに、少ない種類の形だけを混ぜる。通りごとに表情がまとまり、描く回数も減る
	var lots: Array = map.lots; var no := 0
	for q in range(0, lots.size(), 5):
		no += 1   # 建てない空き地も数える。番号は道の地図だけで決まる
		var x: float = lots[q]; var z: float = lots[q + 1]; var room: float = lots[q + 2]; var zone: Array = ZONE[int(lots[q + 4])]; var tone := rng.randf(); rng.randf(); var luck := rng.randi(); var special: bool = zone[4]
		if not open(x, z, room): continue
		var c := Vector2i((Vector2(x, z) / PLOT).round()); var key := Vector3i(c.x, c.y, int(lots[q + 4]))
		if not taste.has(key):
			var least: float = zone[0]; var most: float = zone[1]; var mix: int = zone[5]; var from: Array[int] = solo if special else plain.slice(int(least * plain.size()), maxi(int(most * plain.size()), 3))
			var picked: Array[int] = []; for i in mix: picked.append(from[posmod(rng.randi(), from.size())])
			taste[key] = picked
		var choice: Array[int] = taste[key]; var fits: Array[int] = choice.filter(func(o: int) -> bool: return room >= girth[o] * .5)
		if fits.is_empty():
			var thin := choice[0]
			for o in choice: if not girth[thin] < girth[o]: thin = o
			fits.append(thin)
		var kind := fits[posmod(luck, fits.size())]; var fit := clampf(room / girth[kind], .35, 1.25); var sc := lerpf(zone[2], zone[3], tone) * (1.0 if not special else fit)
		if not special: sc = minf(sc, fit * 2.2)   # 細いのに高すぎる家を作らない
		var r := girth[kind] * fit; var turn: float = lots[q + 3]; var float_: Array = style.lift[kind]; var stem: float = float_[0]; var base: float = float_[1]; var yaw := turn + (0.0 if stem > 0 else (luck >> 8 & 3) * PI / 2)   # 岩の口は道を向く
		var low := rise(x, z); var peak := low; var brim := stem * fit * 1.1 if stem > 0 else r * .8
		for e in 4: var y := rise(x + cos(e * PI / 2 + yaw) * brim, z + sin(e * PI / 2 + yaw) * brim); low = minf(low, y); peak = maxf(peak, y)
		var level := peak
		if stem > 0:   # 岩の口の床を、口の四隅のいちばん低い地面に合わせる。奥へは地面そのものが上がるので、斜面でも口は宙に浮かず、歩いて入れる
			var out := Vector2(sin(yaw), cos(yaw)); var lip := Vector2(x, z) + out * (stem * .933 + 4.5) * fit; var wing := out.orthogonal() * 1.2 * fit; level = 1e9
			for e in 4: var spot := lip + wing * (1.0 if e & 1 else -1.0) - out * (3.5 * fit if e & 2 else 0.0); level = minf(level, rise(spot.x, spot.y))
			var back := lip - out * 3.5 * fit; sc = maxf(sc, (rise(back.x, back.y) - level + 1.8) / 2.95)   # 口の高さは塔の縦の倍率で決まる。奥の土から天井まで、背丈が残るだけ伸ばす
		var top := tops[kind] * sc; var sunk := minf(level, low + PLINTH * sc - .5) - rise(x, z); var f := Fragile.new(Fragile.BUILDING, "%s:%d" % [prefix, no], at(x, z, sunk, yaw).scaled_local(Vector3(fit, sc, fit)), [], 0)   # 斜面では、いちばん高い角に足もとを合わせ、低い側は石積みで受ける。坂に、家が段々に積み上がる
		_attach(f, _afloat(_house(f.id, x, z, r, top + sunk), stem, base, fit, sc, sunk, yaw), r, top)
		var p := _plot(c); p.lots.get_or_add(kind, []).append([f.at, f]); for v: Vector3 in style.vents[kind]: vents.append([Transform3D(at(x, z).basis, f.at * v), f])
		p.blocks.append([at(x, z, sunk, yaw), r * (1.0 if special else 1.4), top, f, stem * fit * 2, base * sc])
		if stem > 0:   # 岩の口から道まで、住人が行き来する
			var way := Vector2(sin(yaw), cos(yaw)); var a := Vector2(x, z) + way * (stem * fit * .8 + 1.0 * fit); var b := Vector2(x, z) + way * (room + 3)
			if a.distance_to(b) > 3: porches.append([PackedVector2Array([a, b]), PackedFloat32Array([0, a.distance_to(b)]), PackedFloat32Array([-.8, -.8])])
	var lamps: Array = map.lamps
	for q in range(0, lamps.size(), 3):
		if not open(lamps[q], lamps[q + 1], 1): continue
		var xf := at(lamps[q], lamps[q + 1], 0, lamps[q + 2]); _plot(Vector2i((Vector2(lamps[q], lamps[q + 1]) / PLOT).round())).lamps.append([xf, Fragile.new(Fragile.LAMP, "%s:l%d" % [prefix, floori(q / 3.0)], xf, [], 0)])
	var trees: Array = map.trees if style.has("tree") else []
	for q in range(0, trees.size(), 2):
		var s := rng.randf_range(.3, .55); var a := rng.randf() * TAU
		if not open(trees[q], trees[q + 1], 1): continue
		var xf := at(trees[q], trees[q + 1], 0, a).scaled_local(Vector3.ONE * s); _plot(Vector2i((Vector2(trees[q], trees[q + 1]) / PLOT).round())).trees.append([xf, Fragile.new(Fragile.TREE, "%s:t%d" % [prefix, floori(q / 2.0)], xf, [], 0)])

func _plot(c: Vector2i) -> Plot:
	if not plots.has(c): var p := Plot.new(); p.mid = Vector2(c) * PLOT; plots[c] = p
	return plots[c]

func _draw(mesh: Mesh, list: Array, far: float, box) -> void:
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = mesh; mm.instance_count = list.size()
	for i in list.size():
		mm.set_instance_transform(i, list[i][0]); var f: Fragile = list[i][1]; f.slots = [mm]; f.index = i; things.append(f)
		if f.building:
			buildings.append(f.building); var b := f.building
			for x in range(floori((b.x - b.radius - 3) / BIN), floori((b.x + b.radius + 3) / BIN) + 1): for z in range(floori((b.z - b.radius - 3) / BIN), floori((b.z + b.radius + 3) / BIN) + 1): bins.get_or_add(Vector2i(x, z), []).append(b)
	var n := MultiMeshInstance3D.new(); n.multimesh = mm; n.visibility_range_end = far
	if box is AABB: mm.custom_aabb = box
	add_child(n)

# 立てる仕事を小さく分けた列。一コマに SLICE だけ進めるので、近づいても画面が止まらない
const SLICE := 5000          # 一コマに使う時間 (マイクロ秒)
var _todo: Array[Callable] = []
# 裏の下ごしらえが済んでいたら、近い升から立てる。all なら終わりまで一度に。戻り値: まだ仕事が残っているか
func raise(near: Vector2, all := false) -> bool:
	var t0 := Time.get_ticks_usec()
	if job >= 0:
		if not all and not WorkerThreadPool.is_task_completed(job): return true
		WorkerThreadPool.wait_for_task_completion(job); job = -1
		var rng := RandomNumberGenerator.new(); rng.seed = int(center.x * 1e6) + 3
		_todo = [_plan_routes.bind(rng), _gates, _fleet.bind(rng), _steam]
		for i in 15: _todo.append(_people.bind(_style, rng, 4))
		for i in 11: _todo.append(_traffic.bind(_style, 0, rng, i * 2, i * 2 + 2))
	while all or Time.get_ticks_usec() - t0 < SLICE:
		if _todo.is_empty():
			var left := plots.values().filter(func(p): return not p.up); if left.is_empty(): return false
			_plan_plot(left.reduce(func(a, b): return b if b.mid.distance_squared_to(near) < a.mid.distance_squared_to(near) else a))
		_todo.pop_front().call()
	return true

func _fleet(rng: RandomNumberGenerator) -> void:
	_movers(_style, rng); for v in vehicles: v.radius *= rng.randf_range(.8, wide / 270)
func _crumble(f: Fragile) -> void: f.draw(false); super.set_broken(f, true); land.settle_rubble(self, f)
func _plan_plot(p: Plot) -> void:
	var flat := super.at(p.mid.x, p.mid.y); var o := flat.origin; var half := Vector3.ONE * PLOT * .75; var box := AABB(o - half, half * 2)   # 近景と遠景に同じ箱を持たせる (Planet.same_box と同じ理由)
	for l in p.lots.values(): for q in l: box = box.expand(q[0].origin + q[0].origin.normalized() * q[1].top)
	for k in p.lots: _todo.append(func(): _draw(mesh_of(_style, k), p.lots[k], CLOSE, box))
	if not p.lamps.is_empty(): _todo.append(func(): _draw(_style.street, p.lamps, 240, null))
	if not p.trees.is_empty(): _todo.append(func(): _draw(_style.tree, p.trees, 300, null))
	_todo.append(func():
		p.far = MeshInstance3D.new(); p.far.transform = flat; p.far.visibility_range_begin = CLOSE; p.far.visibility_range_end = 5000; p.far.custom_aabb = p.far.transform.affine_inverse() * box; p.far.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		p.far.material_override = _style.plan.kinds[0][0][0][2]; add_child(p.far)
		for f: Fragile in p.lots.values().reduce(func(a, l): return a + l, p.lamps + p.trees).map(func(q): return q[1]):
			if land.scars.has(f.id): _crumble(f)
		_block(p); p.up = true)

# 湯気は、街ぶんを一度に描く
func _steam() -> void:
	if vents.is_empty(): return
	var n := _puffs(vents.size()); steam = n.multimesh
	for i in vents.size(): steam.set_instance_transform(i, vents[i][0] if not land.scars.has(vents[i][1].id) else vents[i][0].scaled_local(Vector3.ONE * .01))
	n.visibility_range_end = wide + 900; add_child(n)
static func _puffs(many: int) -> MultiMeshInstance3D:
	var q := QuadMesh.new(); q.size = Vector2(2, 1); q.center_offset = Vector3(0, .5, 0); q.subdivide_depth = 5; q.material = Shape.shader("steam")
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = q; mm.instance_count = many
	var n := MultiMeshInstance3D.new(); n.multimesh = mm; n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; return n
# 描き方の支度 (Fx.glimpse)。初めて蒸気の街へ近づく時に、画面が止まらないようにする
static func warm(cam: Node3D) -> void: var n := _puffs(1); n.multimesh.set_instance_transform(0, Transform3D(Basis.from_scale(Vector3.ONE * 1e-5), Vector3.ZERO)); Fx.glimpse(cam).add_child(n)

# 遠くの升: 一棟を箱一つか二つで描いた、一枚の形
func _block(p: Plot) -> void:
	var v := PackedVector3Array(); var col := PackedColorArray(); var uv := PackedVector2Array(); var nor := PackedVector3Array(); var back: Transform3D = p.far.transform.affine_inverse()
	for q in p.blocks:
		if not q[3].shown: continue
		var t: Transform3D = back * q[0]; var w: float = q[1] * .5; var top: float = q[2]
		var boxes: Array = [[w, -6.0, top * .62], [w * .64, top * .62, top]] if top > 30 else [[w, -6.0, top]]
		if q[4] > 0: boxes = [[q[4] * .5, -6.0, q[5] * .28, 0.0], [w * .85, q[5], lerpf(q[5], top, .5), 1.0, .5], [w * .6, lerpf(q[5], top, .58), top, 1.0, .5]]   # 浮く塔: 裾の岩と、宙の殻を分けて描く。殻は下がすぼまる
		for s in boxes:
			for e in 4:
				var a: Vector3 = Vector3(cos(e * PI / 2 + PI / 4), 0, sin(e * PI / 2 + PI / 4)) * s[0] * 1.4142; var b: Vector3 = Vector3(cos(e * PI / 2 - PI / 4), 0, sin(e * PI / 2 - PI / 4)) * s[0] * 1.4142; var lo: Vector3 = Vector3.UP * s[1]; var hi: Vector3 = Vector3.UP * s[2]; var slim: float = s[4] if s.size() > 4 else 1.0; var face := t.basis * Vector3(cos(e * PI / 2), (slim - 1) * .8, sin(e * PI / 2)).normalized()
				for x in [a * slim + lo, a + hi, b + hi, a * slim + lo, b + hi, b * slim + lo]: v.append(t * x); nor.append(face); uv.append(Vector2(.5, .5 if x.y < (s[1] + s[2]) * .5 else 0.0)); col.append(Color(s[3] if s.size() > 3 else 1.0, .5 + .5 * cos(e * PI / 2 + (.8 if x.dot(a) > x.dot(b) else -.8)), .5 + .5 * sin(e * PI / 2 + (.8 if x.dot(a) > x.dot(b) else -.8))))
				for x in [a + hi, hi, b + hi]: v.append(t * x); nor.append(t.basis * Vector3.UP); uv.append(Vector2.ZERO); col.append(Color(s[3] if s.size() > 3 else 1.0, 0, 0))
	if v.is_empty(): p.far.mesh = null; return
	var arr := []; arr.resize(Mesh.ARRAY_MAX); arr[Mesh.ARRAY_VERTEX] = v; arr[Mesh.ARRAY_NORMAL] = nor; arr[Mesh.ARRAY_COLOR] = col; arr[Mesh.ARRAY_TEX_UV] = uv; var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr); p.far.mesh = m

func set_broken(f: Fragile, on: bool) -> void:
	super(f, on)
	if steam: for i in vents.size(): if vents[i][1] == f: steam.set_instance_transform(i, vents[i][0].scaled_local(Vector3.ONE * (.01 if on else 1.0)))
	if f.building:
		var c := Vector2i((Vector2(f.building.x, f.building.z) / PLOT).round())
		if plots.has(c) and plots[c].far: _block.call_deferred(plots[c])

func animate(cam: Vector3, t: float, ground: Callable, dip: Callable, zones: Array) -> void:
	var me := _flat(cam.normalized()) if cam.normalized().dot(center) > .2 else Vector2.INF
	raise(me if me != Vector2.INF else Vector2.ZERO)
	if not people.is_empty() and me.length() < wide + 200: _gather(me)
	_now = t; super(cam, t, ground, dip, zones)

# 広い街のどこにいてもにぎわうよう、遠く離れた住人と乗り物を、一コマに一つずつ、近くの道へ移す
var _next := 0; var _now := 0.0
func _gather(me: Vector2) -> void:
	if routes.is_empty(): return
	_next += 1; var list: Array = people if _next % 2 else rides; if list.is_empty(): return
	var one = list[(_next / 2) % list.size()]
	if one.run > 0 or one.at != Vector2.INF and one.at.distance_to(me) < 230: return
	if one is Passerby and _next % 3 and not porches.is_empty():   # 近くの岩の口から、歩き出てくる
		for i in 12:
			var out: Array = porches[randi() % porches.size()]; var gap: float = out[0][0].distance_to(me)
			if gap > 14 and gap < 130: one.route = out; one.span = out[1][-1] * .5; one.z = one.span; one.beat = -PI / 2 - _now / one.span; return
		return
	var rt: Array = routes[randi() % routes.size()]; var s := randf() * float(rt[1][-1]); var spot: Vector2 = _on(rt, s)[0]; var d := spot.distance_to(me)
	if d < 110 or d > 210: return
	one.route = rt
	if one is Ride: one.s = s
	else: one.span = minf(randf_range(8, 40), rt[1][-1] * .45); one.z = clampf(s, one.span, rt[1][-1] - one.span)

func push_out(pos: Vector3, margin: float) -> Vector3:
	var up := pos.normalized()
	if distance(up) > reach(): return pos
	var k: float = R / up.dot(center); var x: float = up.dot(east) * k; var z: float = up.dot(south) * k; var alt: float = pos.length() - R - h
	for b: Building in bins.get(Vector2i(floori(x / BIN), floori(z / BIN)), []):
		if b.broken or alt > b.y + b.top: continue
		var dx := x - b.x; var dz := z - b.z; var q := dx * dx + dz * dz; var r := (b.foot if b.under > 0 and alt < b.y + b.under - 2 else b.radius) + margin   # 浮く塔の下は、歩いて通れる
		if b.fit > 0 and alt < b.y + 4.6 * b.fit:
			var off := _jamb(b, Vector2(dx, dz), margin); if off: return (center + (east * (x + off.x) + south * (z + off.y)) / R).normalized() * pos.length()
		if q < r * r: var l := maxf(sqrt(q), .01); return (center + (east * (b.x + dx / l * r) + south * (b.z + dz / l * r)) / R).normalized() * pos.length()
	return _off_rides(pos, x, z, alt - rise(x, z), margin)

func _exit_tree() -> void:
	if job >= 0: WorkerThreadPool.wait_for_task_completion(job); job = -1
