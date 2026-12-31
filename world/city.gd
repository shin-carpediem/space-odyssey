class_name City extends Isle
# 都市。惑星の子として原点に置き、中心の接平面座標 (x, z) で街並みを並べる。
const REACH := 300.0         # 建物の当たり判定を調べる範囲
const WRAP := Themes.CELL * 2   # 住人を寄せる範囲の半分
const MODERN := ["earth", "future", "cyber", "steam", "colony", "machine"]   # 車が走る文明。ほかは荷車

class Building:
	var city: City
	var id: String
	var x: float; var z: float
	var radius: float; var top: float   # 円柱とみなした当たり判定
	var foot := 0.0; var under := 0.0   # 浮く塔だけ: 地面の岩の半径と、塔の底の高さ。底より下では、岩にだけ当たる
	var mouth := Vector2.ZERO; var fit := 0.0   # 岩の口の向きと大きさ。口の両脇の岩にも当たる
	var y := 0.0                # 足もとの高さ (街の敷地から)。広い街の外れだけ 0 でない
	var broken := false

class Passerby extends Person:
	var x: float; var z: float
	var span: float; var beat: float   # 往復の幅と、時間のずれ
	var swap: bool           # 東西に歩く
	var stopped := false
	var at := Vector2.INF     # いまいる所(街の平面座標)
	var run := 0.0            # 技や隕石から逃げて走った距離
	var away := Vector2.ZERO  # 逃げた向き
	var route: Array = []     # 実在の道の街では、道筋に沿って歩く (z が道のり、x が道の中心からのずれ)

class Vehicle:
	var node := MeshInstance3D.new()
	var radius: float; var alt: float; var speed: float; var angle: float
	var run := 0.0            # 隕石から逃げて離れた距離

class Ride:   # 通りを走る車や自転車
	var node := Node3D.new()
	var lane: float; var side: float; var s: float; var speed: float; var swap: bool
	var at := Vector2.INF     # いまいる所(街の平面座標)。見えていなければ INF
	var route: Array = []     # 実在の道の街では、道筋に沿って走る (s が道のり、side が中心からのずれ)
	var who: Person           # 自転車の乗り手、または荷車を引く生き物
	var size := 1.6           # 当たりの半径
	var held := 0.0           # 住人に道をふさがれて待っている秒数
	var run := 0.0            # 技や隕石から逃げて走った距離
	var away := Vector2.ZERO  # 逃げた向き

var rides: Array[Ride] = []
var map := {}                # 実在の街の道 (world/streets.json の一項目)。空なら碁盤の目
var tile := -1               # world/streets.png の何番目の地図か
var routes: Array = []       # 道の網をたどる道筋 [点の列, 道のり, 道の半分の幅]
static var _streets := {}
static func streets() -> Dictionary:
	if _streets.is_empty(): _streets = JSON.parse_string(FileAccess.get_file_as_string("res://world/streets.json"))
	return _streets
var crowd := Node3D.new()   # 住人と乗り物。近くにいるときだけ描く
var gates: Array[Vector2] = []   # ほかの街へつながる扉(街の平面座標)。番号ごとに行き先が違う
const GATE := Vector2(55.6, 21.6)   # 中心を囲む交差点の角の歩道
var _t := 0.0
var title := ""
var no := 0                  # 敷地の計画 (Planet.lots) を立てた時の番号。建物の並びと記録の鍵に使うので、街が減っても変えない
var east: Vector3; var south: Vector3
var h: float                 # 敷地の高さ
var wide := 250.0          # 街の広さ: 家がみな収まる円。守りの円もこれ。地球では敷地より小さく、広い街 (Town) では敷地より大きい
var skirt := 250.0         # 道と畑が、野へ伸びている所まで
var land: Planet            # 縁の地面が起伏する街だけ: のっている星
var job := -1                # 裏の下ごしらえ
func span() -> float: return wide
# ならした土の台の縁までの隔たり。街並みの引っ込んだ向きでは、台も引っ込む (world/fringe.py の brink)
var _brink := PackedFloat32Array()
func brink(dir: Vector3) -> float:
	if _brink.is_empty(): return radius + 10
	var u := fposmod(atan2(dir.dot(south), dir.dot(east)) / TAU, 1) * _brink.size(); var i := int(u); return lerpf(_brink[posmod(i, _brink.size())], _brink[posmod(i + 1, _brink.size())], u - i)
var begun := false         # 建て始めたか
func reach() -> float: return REACH   # 建物の当たりを調べる範囲
# この向きが、道と家と畑でふさがっているか (world/fringe.py と world/wide.py が 8m の升で控えている)
var _full := PackedByteArray()
func taken(dir: Vector3) -> bool:
	var q := _flat(dir); var n: int = map.cells; var i := int(q.x / 8 + n * .5); var j := int(q.y / 8 + n * .5)
	if i < 0 or j < 0 or i >= n or j >= n: return false
	return _full[(j * n + i) >> 3] >> ((j * n + i) & 7) & 1 == 1
# 街らしさ: 1 街なか 〜 0 野。外れの形は、街ごとに違う (world/fringe.py)
const GRID := 64             # 街らしさの地図の一辺の升
var fringe := PackedByteArray()
func cover(x: float, z: float) -> float:
	var u := clampf((x / map.across + .5) * GRID - .5, 0, GRID - 1.01); var v := clampf((z / map.across + .5) * GRID - .5, 0, GRID - 1.01); var k := int(v) * GRID + int(u); var f := u - int(u)
	return lerpf(lerpf(fringe[k], fringe[k + 1], f), lerpf(fringe[k + GRID], fringe[k + GRID + 1], f), v - int(v)) / 255
func sight() -> float: return 500.0   # 住人と乗り物を描く距離
var buildings: Array[Building] = []
var people: Array[Passerby] = []
var vehicles: Array[Vehicle] = []
var things: Array[Fragile] = []
var _rubble := {}            # 壊れた建物の id -> 瓦礫
static var _rubble_mesh: Mesh

func _init(dir: Vector3, height: float, planet_r: float, size := 250.0, turn := 0.0) -> void:
	center = dir; h = height; R = planet_r; radius = size; wide = size; skirt = size
	east = Vector3.UP.cross(dir).normalized().rotated(dir, turn); south = east.cross(dir)

func origin() -> Vector3: return center * (R + h)

# --- 敷地の内と外 --- 守りの円も、技が街に効くかも、みなここで決める
# 街の広さは span。円も、穴や汚れの止まる縁も、これだけを読む
# 縁から gap m 外の向き。turn は東から測った角度
func beside(turn: float, gap: float) -> Vector3: return at(cos(turn) * (span() + gap), -sin(turn) * (span() + gap)).origin.normalized()
# pos (星の座標) にいる者は、街の中にいるか。円の頂より高い空は、敷地の上でも街の外
func holds(pos: Vector3) -> bool: return covers(pos.normalized()) and pos.length() - R - h - sill(pos.normalized()) < roof()
var brim: ImageTexture        # 縁の地面の高さを、東からの向きの順に並べた表
# --- 守りの円のすそ --- 縁の地面に沿わせる。街を作る時に、裏で一度だけ測る。平らな敷地のまん中では 0
const RIM := 768             # 縁を測る数
const HEM := 4.0             # 縁の高さが、中へ向かって薄れる速さ。shaders/haven.gdshaderinc の HEM と一致させること
const LIP := 10.0            # 地面の光の輪の、縁から内と外への幅 (m)。同じく LIP と一致させること
var _rim := PackedFloat32Array(); var _strip: Image   # 縁の地面の高さ (街の高さから)。東から南へ回る順 / 描く側へ渡す同じ表
func sill(dir: Vector3) -> float:
	if land == null: return 0.0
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
# 守りの円が受けているあいだ、近くの住人は空を見上げる。k は 0〜1
var _awe := 0.0
func marvel(k: float) -> void: _awe = k
# 街全体をおさめる円い屋根の、頂の高さと、dir での高さ (敷地の外では 0)
var _roof := [-1, 0.0]       # 測ったときの建物の数と、頂の高さ
func roof() -> float:
	if _roof[0] != buildings.size():
		_roof = [buildings.size(), span() * .55]
		for b in buildings: _roof[1] = maxf(_roof[1], minf((b.y + b.top + 6 - sill(at(b.x, b.z).origin.normalized())) / _swell(minf((Vector2(b.x, b.z).length() + b.radius) / span(), .97)), span() * (1.25 if brim == null else 2.0)))
	return _roof[1]
func film(dir: Vector3) -> float: return sill(dir) + roof() * _swell(minf(distance(dir) / span(), 1))
# 半球より少しふくらませて、縁に近い塔もおさめる。2.5 は haven.gdshaderinc の SWELL と一致させること
static func _swell(q: float) -> float: return pow(1 - pow(q, 2.5), 1 / 2.5)

# 接平面座標と高度から、惑星ローカルの姿勢を作る
func at(x: float, z: float, alt := 0.0, yaw := 0.0) -> Transform3D:
	var dir: Vector3 = (center + (east * x + south * z) / R).normalized()
	var tx: Vector3 = east.slide(dir).normalized()
	return Transform3D(Basis(tx, dir, tx.cross(dir)) * Basis(Vector3.UP, yaw), dir * (R + h + alt))

func _flat(up: Vector3) -> Vector2:
	var k: float = R / up.dot(center)
	return Vector2(up.dot(east) * k, up.dot(south) * k)

func _add_building(prefix: String, x: float, z: float, radius: float, top: float) -> Building:
	if radius <= 0: return null
	var b := Building.new()
	b.city = self; b.id = "%s:%d" % [prefix, buildings.size()]
	b.x = x; b.z = z; b.radius = radius; b.top = top
	buildings.append(b)
	return b

const MARK := "x"           # 街のものの id の頭。ほかの壊せるもの (tree: rock:) と見分ける
var _ids := 0               # 次に置くものの番号
# 同じ形を並べて描く。壊せるように1つずつ Fragile を付ける。null は、野へ戻した家や街灯: 建てないが、番号だけは進める。残るものの番号がずれると、壊した記録と合わなくなる
func _place(mesh: Mesh, places: Array, kind: int, prefix: String) -> Array[Fragile]:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh; mm.instance_count = places.size() - places.count(null)
	var out: Array[Fragile] = []
	for i in places.size():
		if places[i] == null: continue
		mm.set_instance_transform(out.size(), places[i])
		out.append(Fragile.new(kind, "%s%s:%d" % [MARK, prefix, _ids + i], places[i], [mm], out.size()))
	things.append_array(out); _ids += places.size()
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm; mi.visibility_range_end = 2500   # 宇宙からは建物の粒が点々の網に見えるので、遠くでは描かない(地面の色が街の跡を残す)
	add_child(mi)
	return out

static func _attach(f: Fragile, b: Building, radius: float, top: float) -> void:
	f.building = b; f.size = radius; f.top = top

# 壊れた建物は通り抜けられ、跡に瓦礫が残る
func set_broken(f: Fragile, on: bool) -> void:
	if f.building: f.building.broken = on
	if f.kind != Fragile.BUILDING or on == _rubble.has(f.id): return
	if not on:
		_rubble[f.id].queue_free(); _rubble.erase(f.id)
		return
	if not _rubble_mesh:
		var rock := Flora.rock(Color(.42, .4, .37), 3)
		var parts := []
		for i in 7: parts.append([rock, Transform3D(Basis(Vector3(.3, 1, .2).normalized(), i * 1.9).scaled(Vector3.ONE * (.34 - i * .03)), Vector3(cos(i * 2.4), .02, sin(i * 2.4)) * .11 * i), rock.surface_get_material(0)])
		_rubble_mesh = Shape.merge(parts)
	var n := MeshInstance3D.new()
	n.mesh = _rubble_mesh
	n.transform = f.xf.scaled_local(Vector3.ONE * maxf(f.size, 4))
	add_child(n); _rubble[f.id] = n

# 街を建てる。style は meshes() の結果、index は惑星内の都市番号、prefix は建物IDの前半
func build(style: Dictionary, index: int, sd: int, prefix: String) -> void:
	var plan: Dictionary = style.plan
	crowd.visible = false; add_child(crowd)
	var rng := RandomNumberGenerator.new()
	rng.seed = sd + index * 31
	var landmark: Array = plan.centers[index % plan.centers.size()]
	_attach(_place(Shape.merge(landmark[0]), [at(0, 0)], Fragile.BUILDING, prefix)[0], _add_building(prefix, 0, 0, landmark[1], landmark[2]), landmark[1], landmark[2])
	var place := []; var owner := []
	for k in style.kinds.size(): place.append([]); owner.append([])
	var pick := func() -> int:   # 駅や灯台のような一つきりの形は、たまにだけ。街が名所だらけにならない
		var k := rng.randi() % place.size()
		return rng.randi() % place.size() if style.solo[k] and rng.randf() < .8 else k
	var n := int(radius / Themes.CELL) + 1
	var low := RandomNumberGenerator.new(); low.seed = sd + index * 53   # 外れの低い家を選ぶ乱数。街なかの家並みを決める乱数とは分ける
	var lots: Array = map.get("lots", [])   # 実在の道の街では、道のあいだの空き地に、道の向きにそろえて建てる
	for j in range(0, lots.size(), 4):
		var x: float = lots[j]; var z: float = lots[j + 1]
		if Vector2(x, z).length() > radius - 18 or rng.randf() < .12: continue
		var k: int = pick.call(); var k2: int = pick.call()
		if (style.size[k2][1] > style.size[k][1]) == (Vector2(x, z).length() < radius * .55): k = k2
		for tries in 4:   # 空き地に収まる形を引き直す。少し大きいだけなら、幅を詰めて建てる
			if absf(lots[j + 2]) >= style.size[k][0] * .55: break
			k = pick.call()
		var fit := minf(1.0, absf(lots[j + 2]) / style.size[k][0])
		if fit < .55: continue
		var sc := rng.randf_range(.7, 1.4); var turn := rng.randi() % 4; var rim := smoothstep(.75, .3, cover(x, z))
		if lots[j + 2] < 0: place[k].append(null); owner[k].append(null); continue   # 野へ戻した空き地
		if rim > 0: for tries in 6:   # 外れへ行くほど、低い家になる
			var q: int = low.randi() % int(style.kinds.size()); var slim: float = lots[j + 2] / style.size[q][0]
			if low.randf() < rim and not style.solo[q] and slim >= .55 and style.size[q][1] < style.size[k][1]: k = q; fit = minf(1, slim)
		sc = lerpf(sc, minf(sc, .85), rim); var top: float = style.size[k][1] * sc
		place[k].append(at(x, z, 0, lots[j + 3] + turn * PI / 2).scaled_local(Vector3(fit, sc, fit)))
		owner[k].append([_add_building(prefix, x, z, style.size[k][0] * fit, top), style.size[k][0] * fit, top])
	for ix in range(-n, n + 1):
		for iz in range(-n, n + 1):
			var x := ix * Themes.CELL; var z := iz * Themes.CELL
			if not map.is_empty() or maxi(absi(ix), absi(iz)) <= 1 or Vector2(x, z).length() > radius - 18 or rng.randf() < .12: continue
			var k: int = pick.call(); var k2: int = pick.call()   # 二つ引いて、中心に近ければ高いほう、外れなら低いほう。街の輪郭が中心で高くなる
			if (style.size[k2][1] > style.size[k][1]) == (Vector2(x, z).length() < radius * .55): k = k2
			var sc := rng.randf_range(.7, 1.4); var top: float = style.size[k][1] * sc
			place[k].append(at(x, z, 0, (rng.randi() % 4) * PI / 2).scaled_local(Vector3(1, sc, 1)))
			owner[k].append([_add_building(prefix, x, z, style.size[k][0], top), style.size[k][0], top])
	for k in place.size():
		var made := _place(mesh_of(style, k), place[k], Fragile.BUILDING, prefix)
		var own: Array = owner[k].filter(func(q): return q != null)
		for i in made.size(): _attach(made[i], own[i][0], own[i][1], own[i][2])
	# 街灯など: 交差点の角
	var spots := []
	for ix in range(-n, n):
		for iz in range(-n, n):
			var x := (ix + .5) * Themes.CELL + 4.3; var z := (iz + .5) * Themes.CELL + 6.5
			if map.is_empty() and Vector2(x, z).length() < radius - 14: spots.append(at(x, z, 0, -PI / 2 if (ix + iz) % 2 else PI))
	var lamps: Array = map.get("lamps", [])
	for j in range(0, lamps.size(), 3):
		if lamps[j] == null: spots.append(null)
		elif Vector2(lamps[j], lamps[j + 1]).length() < radius - 14: spots.append(at(lamps[j], lamps[j + 1], 0, lamps[j + 2]))
	_place(style.street, spots, Fragile.LAMP, prefix)
	if style.has("tree"):   # 並木: 通りの縁に、ところどころ若木が立つ
		var tr := RandomNumberGenerator.new(); tr.seed = sd + index * 77; var rows := []
		for ix in range(-n, n):
			for iz in range(-n, n + 1):
				var x := (ix + .5) * Themes.CELL - 4.8; var z := iz * Themes.CELL + tr.randf_range(-9, 9)
				if map.is_empty() and Vector2(x, z).length() < radius - 16 and tr.randf() < .55: rows.append(at(x, z, 0, tr.randf() * TAU).scaled_local(Vector3.ONE * tr.randf_range(.3, .5)))
		var green: Array = map.get("trees", [])
		for j in range(0, green.size(), 2):
			if green[j] == null: rows.append(null)
			elif Vector2(green[j], green[j + 1]).length() < radius - 16: rows.append(at(green[j], green[j + 1], 0, tr.randf() * TAU).scaled_local(Vector3.ONE * tr.randf_range(.3, .5)))
		_place(style.tree, rows, Fragile.TREE, prefix)
	if not map.is_empty(): _plan_routes(rng)
	_people(style, rng, 60); _gates(); _traffic(style, index, rng, 0, 22); _movers(style, rng)
	if land: job = WorkerThreadPool.add_task(_measure)

# 通りを、その土地の生き物が行き交う
func _people(style: Dictionary, rng: RandomNumberGenerator, count: int) -> void:
	for i in count:
		var p := Passerby.new(style.theme, rng.randi())
		p.x = (rng.randi_range(-6, 5) + .5) * Themes.CELL + rng.randf_range(-3, 3); p.z = rng.randf_range(-170, 170)
		p.span = rng.randf_range(8, 40); p.beat = rng.randf() * TAU; p.swap = rng.randf() < .5; p.line = rng.randi()
		if not routes.is_empty(): p.route = routes[rng.randi() % routes.size()]; p.span = minf(p.span, p.route[1][-1] * .45); p.z = rng.randf_range(p.span, p.route[1][-1] - p.span)   # 道筋の端を越えない (端で立ち止まると、そこが交差点なら車をふさぐ)
		crowd.add_child(p.node); people.append(p)
# ほかの街へつながる扉: 石の門に光の幕。中心を囲む四つ角に立つ
func _gates() -> void:
	var door := door_mesh(Color(.35, .8, 1))
	for i in 4:
		var q := GATE * Vector2(1 if i & 1 else -1, 1 if i & 2 else -1); var turn := PI / 2 if i & 1 else -PI / 2
		if not map.is_empty(): q = Vector2(map.gates[i * 3], map.gates[i * 3 + 1]); turn = map.gates[i * 3 + 2] + PI / 2
		gates.append(q)
		var mi := MeshInstance3D.new(); mi.mesh = door; mi.transform = at(q.x, q.y, 0, turn); add_child(mi)
# 通りを走る車(古い文明では荷車)と、住人がこぐ自転車。車は道の片側、自転車は端を行く
func _traffic(style: Dictionary, index: int, rng: RandomNumberGenerator, from: int, to: int) -> void:
	var wheels: Array = traffic(style.theme)
	for i in range(from, to):
		var r := Ride.new(); var bike := i >= 12; var way := 1.0 if rng.randf() < .5 else -1.0
		var mi := MeshInstance3D.new(); mi.mesh = wheels[-1] if bike else wheels[(i + index * 5) % (wheels.size() - 1)]; r.node.add_child(mi)
		if bike:   # 乗り手は腰を落として前を起こし、脚でこぐ
			r.who = Person.new(style.theme, rng.randi()); r.who.node.scale = Vector3.ONE * .6; r.size = .7
			var s: float = .6 * r.who.sc
			if r.who.species.plan in ["crane", "hopper"]: r.who.node.position = Vector3(0, 1.05 - .62 * s, .28)   # 二本足は、そのままサドルにまたがる
			else: r.who.node.rotation.x = 1.0; r.who.node.position = Vector3(0, 1.05 - .08 * s, .32 - .96 * s)   # 四つ足は体を起こし、腰をサドルに、前脚をハンドルに、後ろ脚をペダルへ
		elif not style.theme in MODERN:   # 荷車は、その土地の生き物が引く
			r.who = Person.new(style.theme, rng.randi()); r.who.node.position.z = -3.4
		if r.who: r.node.add_child(r.who.node)
		if not bike: r.size = maxf(1.6, mi.mesh.get_aabb().size.z * .36)   # 長い車は、長さに見合う間合いを取る
		r.lane = (rng.randi_range(-6, 5) + .5) * Themes.CELL; r.side = way * (3.0 if bike else 1.8); r.s = rng.randf_range(-200, 200)
		r.speed = way * (rng.randf_range(2.5, 4) if bike else rng.randf_range(5, 8)); r.swap = rng.randf() < .5
		if not routes.is_empty(): r.route = routes[rng.randi() % routes.size()]; r.speed = absf(r.speed); r.side = 2.3 if bike else 1.7; r.s = rng.randf() * r.route[1][-1] * 2
		crowd.add_child(r.node); rides.append(r)

# 街を巡る大きな乗り物
func _movers(style: Dictionary, rng: RandomNumberGenerator) -> void:
	for mk in style.plan.movers.size():
		var m: Array = style.plan.movers[mk]
		for i in m[1]:
			var v := Vehicle.new()
			v.node.mesh = style.movers[mk]
			v.radius = rng.randf_range(m[2], m[3]); v.alt = m[4] * rng.randf_range(.7, 1.3)
			v.speed = m[5] * rng.randf_range(.7, 1.2) * (1 if rng.randf() < .5 else -1); v.angle = rng.randf() * TAU
			add_child(v.node); vehicles.append(v)

# 道や家を置ける所か (広い街の外れだけ、野の起伏や水を避ける)
func open(_x: float, _z: float, _room := 4.0) -> bool: return true

# 道の網を、行き止まりや街の縁から、なるべくまっすぐにたどって道筋にする
func _plan_routes(rng: RandomNumberGenerator) -> void:
	var N: Array = map.n; var E: Array = map.e; var adj := {}; var width := {}
	var pos := func(k: int) -> Vector2: return Vector2(N[k * 2], N[k * 2 + 1])
	for j in range(0, E.size(), 3):
		var a := int(E[j]); var b := int(E[j + 1])
		if maxf(pos.call(a).length(), pos.call(b).length()) > wide - 14 or not open(pos.call(a).x, pos.call(a).y) or not open(pos.call(b).x, pos.call(b).y): continue
		for pair in [[a, b], [b, a]]:
			if not adj.has(pair[0]): adj[pair[0]] = []
			adj[pair[0]].append(pair[1]); width[pair] = E[j + 2]
	if adj.is_empty(): return
	var ends: Array = adj.keys().filter(func(k): return adj[k].size() == 1)
	if ends.is_empty(): ends = adj.keys()
	for tries in 300:
		if routes.size() >= (120 if self is Town else 40): break
		var cur: int = ends[rng.randi() % ends.size()]; var prev := -1; var seen := {cur: true}
		var pts := PackedVector2Array([pos.call(cur)]); var cum := PackedFloat32Array([0.0]); var half := PackedFloat32Array()
		while cum[-1] < 700:
			var nx: Array = adj[cur].filter(func(k): return not seen.has(k))
			if nx.is_empty(): break
			var pick: int = nx[rng.randi() % nx.size()]
			if prev >= 0 and rng.randf() < .7:
				var dir: Vector2 = (pos.call(cur) - pos.call(prev)).normalized(); var best := -2.0
				for k in nx:
					var d: float = dir.dot((pos.call(k) - pos.call(cur)).normalized())
					if d > best: best = d; pick = k
			half.append(width[[cur, pick]]); prev = cur; cur = pick; seen[cur] = true
			pts.append(pos.call(cur)); cum.append(cum[-1] + pts[-1].distance_to(pts[-2]))
		if cum[-1] < 60: continue
		half.append(half[-1]); routes.append([pts, cum, half])

# 道筋の、道のり s の所: [位置, 進む向き, 道の半分の幅]
static func _on(rt: Array, s: float) -> Array:
	var cum: PackedFloat32Array = rt[1]; var i := clampi(cum.bsearch(s), 1, cum.size() - 1)
	var a: Vector2 = rt[0][i - 1]; var b: Vector2 = rt[0][i]
	return [a.lerp(b, clampf((s - cum[i - 1]) / maxf(cum[i] - cum[i - 1], .001), 0, 1)), (b - a).normalized(), rt[2][i - 1]]

# 同じ文明の都市で使い回すメッシュ
# 形は部品のまま持っておき、初めて建てる時に一つにまとめる
static func mesh_of(style: Dictionary, k: int) -> ArrayMesh:
	if style.kinds[k] is Array: style.kinds[k] = Shape.merge(style.kinds[k])
	return style.kinds[k]
static func meshes(theme: String) -> Dictionary:
	var plan := Themes.build(theme)
	var merged := func(k): return Shape.merge(k[0])
	# 入れる建物には、同じ部品を組み替えた形を足す: 段つき、双子、別棟つき、三段の塔、L字、四棟の群れ、低い基壇つき
	var kinds := []; var size := []; var solo := []; var vents := []; var lift := []   # lift: 浮く塔の [岩の半径, 塔の底の高さ]。 vents: 形ごとの、湯気の出る所
	var moved := func(parts: Array, t: Transform3D) -> Array: return parts.map(func(p): return [p[0], t * p[1], p[2]])
	for k in plan.kinds:
		var r: float = k[1]; var top: float = k[2]
		var forms := [k[0]]; var tops := [top]
		if k.size() > 3: pass   # 駅や橋のような一つきりの形は、組み替えない
		elif r > 4 and top >= 12:   # 低い家は積み重ねない(屋根から次の家が生える)
			forms.append(k[0] + moved.call(k[0], Transform3D(Basis.from_scale(Vector3(.62, .6, .62)), Vector3(0, top * .92, 0)))); tops.append(top * 1.5)
			forms.append(moved.call(k[0], Transform3D(Basis.from_scale(Vector3(.5, .85, .9)), Vector3(-r * .42, 0, 0))) + moved.call(k[0], Transform3D(Basis.from_scale(Vector3(.5, 1.1, .9)), Vector3(r * .42, 0, 0)))); tops.append(top * 1.1)
			forms.append(moved.call(k[0], Transform3D(Basis.from_scale(Vector3(.7, 1, .7)), Vector3(-r * .2, 0, -r * .2))) + moved.call(k[0], Transform3D(Basis(Vector3.UP, PI / 2).scaled(Vector3(.6, .4, .6)), Vector3(r * .3, 0, r * .3)))); tops.append(top)
			var sq := func(sx: float, sy: float, x: float, z: float, y := 0.0, yaw := 0.0) -> Array: return moved.call(k[0], Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(sx, sy, sx)), Vector3(x * r, y * top, z * r)))
			forms.append(k[0] + sq.call(.7, .7, 0, 0, .92) + sq.call(.45, .6, 0, 0, 1.55)); tops.append(top * 2.1)
			forms.append(sq.call(.6, 1.2, -.3, -.3) + sq.call(.6, .7, .3, -.3, 0, PI / 2) + sq.call(.6, .5, -.3, .3, 0, PI)); tops.append(top * 1.2)
			forms.append(sq.call(.45, 1.3, -.4, -.4) + sq.call(.45, .9, .4, -.4, 0, PI / 2) + sq.call(.45, .7, -.4, .4, 0, PI) + sq.call(.45, 1.05, .4, .4, 0, -PI / 2)); tops.append(top * 1.3)
			forms.append(sq.call(1, .35, 0, 0) + sq.call(.55, 1.1, .2, -.2, .3)); tops.append(top * 1.4)
			forms.append(sq.call(.55, 1.9, 0, 0)); tops.append(top * 1.9)   # 細く高い塔
			forms.append(sq.call(1, .3, 0, 0) + sq.call(.8, .3, 0, 0, .28) + sq.call(.6, .3, 0, 0, .56) + sq.call(.4, .5, 0, 0, .84)); tops.append(top * 1.34)   # 四段に細る
			forms.append(sq.call(1, .25, 0, 0) + sq.call(.6, 1.5, 0, 0, .22, PI / 4)); tops.append(top * 1.72)   # 基壇の上に、斜めに据えた塔
			forms.append(sq.call(.42, .6, -.5, 0) + sq.call(.42, 1.0, 0, 0) + sq.call(.42, 1.45, .5, 0)); tops.append(top * 1.45)   # 階段のように並ぶ三棟
			forms.append(sq.call(.4, .8, -.5, 0) + sq.call(.4, .8, .5, 0) + sq.call(.4, .55, 0, .5, 0, PI / 2) + sq.call(.3, .25, 0, -.1, .5)); tops.append(top * .8)   # 中庭を囲む
			forms.append(sq.call(.5, 1.6, -.38, 0) + sq.call(.5, 1.6, .38, 0) + sq.call(.3, .2, 0, 0, 1.0)); tops.append(top * 1.6)   # 渡りでつながる双塔
		elif r > 4:   # 低い家は積まずに、寄せて並べる
			var sq := func(sx: float, sy: float, x: float, z: float, yaw := 0.0) -> Array: return moved.call(k[0], Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(sx, sy, sx)), Vector3(x * r, 0, z * r)))
			forms.append(sq.call(.55, 1, -.42, 0) + sq.call(.55, .9, .42, 0, PI / 2)); tops.append(top)
			forms.append(sq.call(.5, 1, -.42, -.4) + sq.call(.5, .85, .42, -.4, PI / 2) + sq.call(.5, .9, 0, .45, PI)); tops.append(top)
			forms.append(sq.call(.8, 1, -.1, 0) + sq.call(.4, .7, .62, .5, PI / 2)); tops.append(top)
		var base := []   # 地球のほかの星の広い街では、斜面に建つ家を石積みで受ける (Town)。材質は家と同じなので、描く回数は増えない
		if theme != "earth" and r > 3 and k.size() < 5: var skin: Array = k[0].filter(func(p): return p[2] is ShaderMaterial); base = [Themes.B(r * 1.5, Town.PLINTH, r * 1.5, 0, .1 - Town.PLINTH, 0, skin[0][2])]
		for i in forms.size():
			var puffs: Array = forms[i].filter(func(p): return p[2] is ShaderMaterial and p[2].shader.resource_path.ends_with("steam.gdshader")); vents.append(puffs.map(func(p): return p[1].origin))
			kinds.append(forms[i].filter(func(p): return not p in puffs) + base); size.append([r, tops[i]]); solo.append(k.size() > 3 and k[3]); lift.append(k.slice(4) if k.size() > 4 else [0.0, 0.0])
	return {"theme": theme, "plan": plan, "kinds": kinds, "size": size, "solo": solo, "vents": vents, "lift": lift, "movers": plan.movers.map(merged), "street": Themes.street(theme)}

# 通りの乗り物の形: [車…, 自転車]。地球は見慣れた車、ほかの星の進んだ文明は浮く乗り物や一輪の車、古い文明は生き物が引く荷車
static func traffic(theme: String) -> Array:
	var dark := Themes.mat(Color(.06, .06, .07), 0, .2, .6); var glass := Themes.mat(Color(.1, .14, .2), 0, .5, .1)
	var hub := Themes.mat(Color(.55, .57, .6), 0, .8, .35)
	var wheel := func(x: float, z: float, r: float, w: float) -> Array: return Themes.C(r, r, w, x, r - w / 2, z, dark, 14, Vector3(0, 0, PI / 2))
	var axles := func(half: float, zs: Array, r: float, w := .25) -> Array:
		var a := []
		for z in zs: for s in [-1, 1]: a.append(wheel.call(s * half, z, r, w)); a.append(Themes.C(r * .55, r * .55, w + .04, s * half, r - w / 2 - .02, z, hub, 12, Vector3(0, 0, PI / 2)))   # ホイール。真っ黒な円盤だけだと穴に見える
		return a
	var paint := func(col: Color) -> Material: return Themes.mat(col, 0, .4, .3)
	var ball := func(r: Vector3, y: float, z: float, m: Material) -> Array: var b := Themes.S(1, 2, 0, 0, z, m, 20); b[1] = Transform3D(Basis.from_scale(r), Vector3(0, y, z)); return b
	# 乗用車: 車体・窓・屋根を、角の丸い断面をつないだ形で作る。箱を積んだだけだと積み木に見える
	var car := func(w: float, l: float, m: Material, h := 1.0, cz := .1) -> Array:
		var hl := l / 2; var belt := .3 + .5 * h; var t := belt + .54 * h
		return [Shape.loft(w / 2, [[-hl, .36, .3 + .32 * h, .8], [-hl * .9, .28, .3 + .42 * h, .96], [-hl * .45, .26, .3 + .52 * h, 1], [0, .26, .3 + .56 * h, 1], [hl * .65, .26, .3 + .56 * h, 1], [hl * .9, .28, .3 + .5 * h, .97], [hl, .36, .3 + .36 * h, .85]], m),
			Shape.loft(w * .43, [[hl * (cz - .42), belt, belt + .04, .8], [hl * (cz - .12), belt, t, 1], [hl * (cz + .3), belt, t + .02, 1], [hl * (cz + .62), belt, belt + .08, .85]], glass),
			Shape.loft(w * .4, [[hl * (cz - .16), t - .06, t, .9], [hl * (cz - .1), t - .06, t + .03, 1], [hl * (cz + .3), t - .04, t + .05, 1], [hl * (cz + .36), t - .04, t + .02, .9]], m)]
	var out := []
	if theme == "earth":
		var red: Material = paint.call(Color(.8, .12, .1)); var white: Material = paint.call(Color(.9, .9, .92)); var blue: Material = paint.call(Color(.12, .3, .7))
		var yellow: Material = paint.call(Color(.95, .75, .1)); var green: Material = paint.call(Color(.15, .45, .3)); var grey: Material = paint.call(Color(.6, .62, .66))
		out.append(Shape.merge(car.call(1.9, 4.4, red) + axles.call(.95, [1.45, -1.45], .36)))   # セダン
		out.append(Shape.merge(car.call(1.7, 3.1, yellow, 1.1, .05) + axles.call(.85, [.95, -.95], .32)))   # 小さな車
		out.append(Shape.merge([Shape.loft(1.0, [[-2.9, .45, 1.0, .85], [-2.7, .4, 1.15, .97], [-2.1, .4, 1.3, 1], [-1.5, .4, 1.9, 1], [2.4, .4, 1.9, 1], [2.5, .5, 1.85, .95]], white),
			Shape.loft(.93, [[-2.15, 1.3, 1.36, 1], [-1.5, 1.3, 1.93, 1]], glass), Shape.loft(1.01, [[-1.9, 1.35, 1.4, 1], [-1.45, 1.35, 1.75, 1], [-1.2, 1.35, 1.75, 1]], glass)] + axles.call(1.0, [1.6, -1.7], .38)))   # 箱の荷車
		out.append(Shape.merge([Shape.loft(1.2, [[-4.5, .6, 2.7, .92], [-4.3, .5, 2.8, 1], [4.3, .5, 2.8, 1], [4.5, .6, 2.7, .94]], blue), Shape.loft(1.215, [[-4.1, 1.6, 2.4, 1], [4.1, 1.6, 2.4, 1]], glass), Shape.loft(1.1, [[-4.52, 1.5, 2.45, 1], [-4.3, 1.5, 2.45, 1]], glass)] + axles.call(1.2, [3.2, -3.2], .48, .3)))   # 乗合
		out.append(Shape.merge([Shape.loft(1.0, [[-2.6, .5, .95, .85], [-2.4, .45, 1.1, .97], [-1.8, .45, 1.2, 1], [2.5, .45, 1.2, 1], [2.6, .5, 1.15, .96]], green),
			Shape.loft(.9, [[-1.9, 1.2, 1.24, .85], [-1.5, 1.2, 1.95, 1], [-.4, 1.2, 1.97, 1], [-.2, 1.2, 1.9, .95]], glass), Shape.loft(.86, [[-1.55, 1.9, 1.98, .9], [-1.45, 1.9, 2.02, 1], [-.4, 1.92, 2.04, 1], [-.3, 1.92, 2.0, .9]], green),
			Themes.B(.1, .5, 2.4, .95, 1.2, 1.3, green), Themes.B(.1, .5, 2.4, -.95, 1.2, 1.3, green), Themes.B(2.0, .5, .1, 0, 1.2, 2.55, green)] + axles.call(1.0, [1.8, -1.8], .42)))   # 荷台つき
		out.append(Shape.merge(car.call(1.95, 4.4, grey, .75, .2) + [Themes.B(1.9, .08, .5, 0, 1.0, 2.0, grey)] + axles.call(.98, [1.4, -1.4], .34, .3)))   # 低く速い車
		var black: Material = paint.call(Color(.07, .07, .08)); var silver: Material = paint.call(Color(.75, .77, .8)); var orange: Material = paint.call(Color(.9, .45, .1)); var teal: Material = paint.call(Color(.1, .5, .5))
		var cab := func(z: float, m: Material, top := 2.3) -> Array: return [Shape.loft(1.05, [[z - 1.7, .55, top - .5, .9], [z - 1.5, .5, top, 1], [z - .2, .5, top, 1], [z, .55, top - .05, .96]], m), Shape.loft(1.0, [[z - 1.72, 1.35, top - .45, .9], [z - 1.5, 1.35, top - .12, 1]], glass), Shape.loft(1.07, [[z - 1.35, 1.4, top - .15, 1], [z - .5, 1.4, top - .15, 1]], glass)]
		out.append(Shape.merge(car.call(2.0, 4.6, black, 1.35, .15) + [Themes.B(1.3, .06, 1.8, 0, 2.06, .5, silver)] + axles.call(1.0, [1.5, -1.5], .44, .3)))   # 背の高い四駆
		out.append(Shape.merge(car.call(1.85, 4.7, silver, 1.0, .32) + axles.call(.93, [1.5, -1.5], .36)))   # 荷室の長い車
		out.append(Shape.merge(car.call(1.9, 4.4, yellow) + [Themes.B(.5, .2, .26, 0, 1.36, .25, white)] + axles.call(.95, [1.45, -1.45], .36)))   # 屋根に灯りを載せた車
		out.append(Shape.merge(car.call(1.6, 2.7, teal, 1.25, 0) + axles.call(.8, [.85, -.85], .3)))   # 丸い豆の車
		out.append(Shape.merge(cab.call(-2.0, red) + [Themes.B(1.5, .3, 7.2, 0, .55, 0, dark), Themes.C(1.05, 1.05, 5.0, 0, -.6, 1.0, silver, 18, Vector3(PI / 2, 0, 0)), Themes.C(.3, .3, .2, 0, 2.85, 1.0, dark)] + axles.call(1.05, [2.7, 1.6, -2.6], .46, .32)))   # 槽を積んだ車
		out.append(Shape.merge(cab.call(-1.5, orange) + [Themes.B(1.5, .3, 6.0, 0, .55, 0, dark), Themes.B(2.3, 1.3, 3.8, 0, 1.0, 1.25, orange, Vector3(-.06, 0, 0)), Themes.B(2.3, .12, 1.5, 0, 2.45, -1.3, orange)] + axles.call(1.05, [2.2, 1.1, -2.2], .5, .34)))   # 土を運ぶ車
		out.append(Shape.merge(cab.call(-2.4, red, 2.4) + [Themes.B(2.2, 1.7, 5.0, 0, .6, .9, red), Themes.B(.7, .12, 6.4, 0, 2.5, .2, silver, Vector3(.07, 0, 0)), Themes.B(2.25, .3, 4.6, 0, 1.2, .9, silver)] + axles.call(1.05, [2.6, -2.9], .48, .32)))   # はしごを載せた赤い車
		out.append(Shape.merge([Shape.loft(.55, [[-2.0, .7, 1.5, .8], [-1.8, .7, 1.6, 1], [-.2, .7, 1.6, 1], [0, .7, 1.5, .9]], green), Themes.B(1.4, 1.5, 1.4, 0, .9, .75, glass), Themes.B(1.6, .1, 1.7, 0, 2.4, .75, green), Themes.C(.07, .07, .9, .35, 1.6, -1.2, dark)] + axles.call(.7, [-1.5], .42, .26) + axles.call(.95, [.8], .85, .42)))   # 畑の車
		out.append(Shape.merge(car.call(1.45, 2.9, white, 1.2, 0) + [wheel.call(0, -1.05, .3, .22)] + axles.call(.72, [.95], .3)))   # 前が一輪の小さな車
		out.append(Shape.merge([Shape.loft(1.05, [[-3.3, .5, 1.5, .85], [-3.0, .45, 2.5, 1], [3.2, .45, 2.5, 1], [3.3, .5, 2.4, .95]], white), Shape.loft(1.065, [[-2.8, 1.5, 2.15, 1], [1.0, 1.5, 2.15, 1]], glass), Shape.loft(1.07, [[-3.3, .9, 1.1, 1], [3.3, .9, 1.1, 1]], teal)] + axles.call(1.05, [2.2, -2.2], .42, .3)))   # 泊まれる車
	elif theme == "steam":   # 蒸気で走る: 釜と煙突、大きな後輪
		var brass := Themes.mat(Color(.72, .52, .22), 0, .8, .35); var iron := Themes.mat(Color(.2, .2, .22), 0, .6, .5)
		for col in [Color(.5, .12, .1), Color(.12, .3, .22), Color(.2, .2, .35)]:
			out.append(Shape.merge([Themes.B(1.8, .5, 4.0, 0, .7, 0, paint.call(col)), Themes.C(.7, .7, 2.0, 0, .5, -1.0, brass, 14, Vector3(PI / 2, 0, 0)), Themes.C(.16, .2, 1.3, 0, 1.9, -1.6, iron), Themes.B(1.7, 1.1, 1.5, 0, 1.2, 1.0, paint.call(col))]
				+ axles.call(.95, [1.1], .75, .16) + axles.call(.95, [-1.4], .45, .16)))
		out.append(Shape.merge([Themes.C(1.5, 1.5, .3, 0, 1.35, 0, iron, 20, Vector3(0, 0, PI / 2)), Themes.C(1.2, 1.2, .34, 0, 1.33, 0, brass, 20, Vector3(0, 0, PI / 2)), Themes.B(.9, .9, 1.2, 0, .9, 0, paint.call(Color(.5, .12, .1))), Themes.C(.1, .12, .9, 0, 2.6, .3, iron)]))   # 大きな一輪
		var wood := Themes.mat(Color(.4, .27, .16)); var maroon: Material = paint.call(Color(.45, .1, .12))
		out.append(Shape.merge([Themes.B(1.9, .4, 5.6, 0, .75, 0, iron), Themes.C(.75, .75, 1.8, 0, .25, -1.9, brass, 14, Vector3(PI / 2, 0, 0)), Themes.C(.18, .24, 1.5, 0, 1.9, -2.3, iron), Themes.B(1.9, .7, 3.0, 0, 1.15, 1.1, wood),
				Themes.C(.5, .5, 1.1, -.45, 1.85, .6, wood, 12), Themes.C(.5, .5, 1.1, .45, 1.85, 1.7, wood, 12)] + axles.call(1.0, [1.6], .7, .2) + axles.call(1.0, [-1.9], .5, .2)))   # 樽を積んだ蒸気の荷車
		out.append(Shape.merge([Themes.B(2.1, 1.5, 5.6, 0, .7, .3, maroon), Themes.B(2.15, .5, 5.0, 0, 1.4, .3, glass), Themes.B(2.2, .1, 5.8, 0, 2.2, .3, brass), Themes.B(.06, .6, 5.6, 1.05, 2.3, .3, brass), Themes.B(.06, .6, 5.6, -1.05, 2.3, .3, brass),
				Themes.C(.55, .55, 1.2, 0, .5, -3.0, brass, 14, Vector3(PI / 2, 0, 0)), Themes.C(.14, .18, 1.6, 0, 1.6, -3.0, iron)] + axles.call(1.1, [1.9, -1.6], .6, .2)))   # 屋上席のある乗合
		out.append(Shape.merge([Themes.C(1.0, 1.0, 2.0, -1.0, 0, -1.9, iron, 20, Vector3(0, 0, PI / 2)), Themes.B(1.5, .6, 3.6, 0, 1.1, .3, paint.call(Color(.12, .3, .22))), Themes.C(.6, .6, 1.8, 0, 1.0, -.8, brass, 14, Vector3(PI / 2, 0, 0)), Themes.C(.15, .2, 1.4, 0, 2.2, -1.2, iron), Themes.B(1.7, .08, 1.8, 0, 2.9, 1.2, iron),
				Themes.B(.08, 1.2, .08, .8, 1.7, 2.0, iron), Themes.B(.08, 1.2, .08, -.8, 1.7, 2.0, iron)] + axles.call(.95, [1.3], .8, .3)))   # 道をならす大きな鉄の輪
	elif theme in MODERN:   # 進んだ文明: 車輪のない、浮いて走る乗り物
		var lit := Themes.mat(Color(.3, .9, 1), 2.5); var hull := Themes.mat(Color(.88, .9, .94), 0, .6, .25); var deep := Themes.mat(Color(.12, .14, .2), 0, .7, .3); var warm := Themes.mat(Color(1, .55, .2), 2.5); var dome := Themes.mat(Color(.3, .62, .75), .25, .5, .12)   # 明るい色の風防。黒いと塊にしか見えない
		out.append(Shape.merge([ball.call(Vector3(1.0, .55, 2.4), 1.0, 0, hull), ball.call(Vector3(.75, .45, 1.1), 1.35, -.4, dome), Themes.B(1.2, .06, 3.2, 0, .42, 0, lit)]))   # 浮く繭
		out.append(Shape.merge([Themes.C(1.9, 2.3, .35, 0, .7, 0, deep, 24), ball.call(Vector3(1.0, .6, 1.0), 1.2, 0, dome), Themes.C(1.5, 1.5, .06, 0, .62, 0, lit, 24)]))   # 円盤
		out.append(Shape.merge([Themes.C(1.5, 1.5, .28, 0, 1.36, 0, deep, 24, Vector3(0, 0, PI / 2)), Themes.C(1.25, 1.25, .3, 0, 1.35, 0, lit, 24, Vector3(0, 0, PI / 2)), ball.call(Vector3(.5, .8, .9), 1.5, 0, hull)]))   # 光る大きな一輪
		out.append(Shape.merge([Themes.B(1.6, .25, 4.2, 0, .6, 0, hull, Vector3(.05, 0, 0)), Themes.B(1.2, .5, 1.4, 0, .85, .6, dome), Themes.B(.2, .5, 1.0, .9, .7, 1.6, deep), Themes.B(.2, .5, 1.0, -.9, .7, 1.6, deep), Themes.B(1.3, .05, 3.6, 0, .5, 0, warm)]))   # 浮く橇
		out.append(Shape.merge([ball.call(Vector3(1.2, 1.2, 1.2), 1.3, 0, dome), Themes.C(1.45, 1.45, .2, 0, 1.2, 0, hull, 24), Themes.C(.5, .5, .06, 0, .12, 0, lit, 16)]))   # 輪をはめた玉
		out.append(Shape.merge([Themes.B(2.2, 1.6, 8.0, 0, .7, 0, hull), Themes.B(2.25, .5, 7.2, 0, 1.6, 0, dome), Themes.B(1.6, .06, 7.0, 0, .58, 0, lit)]))   # 浮く長い車
		var crate := Themes.mat(Color(.85, .5, .15), 0, .3, .5); var crate2 := Themes.mat(Color(.2, .55, .5), 0, .3, .5)
		out.append(Shape.merge([Shape.loft(.95, [[-2.8, .75, .9, .25], [-1.2, .6, 1.2, .85], [1.6, .6, 1.3, 1], [2.3, .7, 1.2, .8]], hull), Shape.loft(.6, [[-1.0, 1.15, 1.25, .7], [-.2, 1.2, 1.6, 1], [1.0, 1.2, 1.6, .9], [1.5, 1.2, 1.3, .6]], dome), Themes.B(.25, .5, .9, 1.0, .8, 1.7, deep), Themes.B(.25, .5, .9, -1.0, .8, 1.7, deep), Themes.B(1.1, .05, 3.6, 0, .52, 0, lit)]))   # くさび形の速い艇
		out.append(Shape.merge([ball.call(Vector3(.6, .6, 1.5), 1.1, 0, hull), Themes.B(2.6, .12, .5, 0, 1.0, .2, deep), ball.call(Vector3(.45, .45, 1.1), 1.0, .2, deep), Themes.C(.4, .4, .06, 0, .4, 0, warm, 16)]
				+ [Themes.C(.42, .5, 1.6, 1.35, .25, .2, deep, 14, Vector3(PI / 2, 0, 0)), Themes.C(.42, .5, 1.6, -1.35, .25, .2, deep, 14, Vector3(PI / 2, 0, 0)), Themes.C(.3, .3, .06, 1.35, 1.0, 1.05, lit, 14, Vector3(PI / 2, 0, 0)), Themes.C(.3, .3, .06, -1.35, 1.0, 1.05, lit, 14, Vector3(PI / 2, 0, 0))]))   # 両脇に筒を抱えた艇
		out.append(Shape.merge([Themes.B(2.3, .3, 7.0, 0, .65, 0, deep), Themes.B(2.1, 1.3, 1.6, 0, .95, -2.6, hull), Themes.B(2.15, .5, 1.0, 0, 1.6, -2.9, dome), Themes.B(1.9, 1.5, 2.2, 0, .95, -.4, crate), Themes.B(1.9, 1.1, 2.2, 0, .95, 2.0, crate2), Themes.B(1.8, .06, 6.4, 0, .56, 0, lit)]))   # 荷を積んだ浮く台
		out.append(Shape.merge([Themes.C(.95, .95, .2, 0, .85, -1.5, deep, 20, Vector3(0, 0, PI / 2)), Themes.C(.75, .75, .22, 0, .84, -1.5, lit, 20, Vector3(0, 0, PI / 2)), Themes.C(.95, .95, .2, 0, .85, 1.5, deep, 20, Vector3(0, 0, PI / 2)), Themes.C(.75, .75, .22, 0, .84, 1.5, lit, 20, Vector3(0, 0, PI / 2)),
				ball.call(Vector3(.45, .5, 1.5), 1.25, 0, hull), ball.call(Vector3(.35, .35, .6), 1.6, -.3, dome)]))   # 前後に光る輪
		out.append(Shape.merge([ball.call(Vector3(.9, .9, .9), 1.2, -2.0, hull), ball.call(Vector3(1.0, 1.0, 1.0), 1.3, 0, dome), ball.call(Vector3(.9, .9, .9), 1.2, 2.0, hull), Themes.C(.3, .3, 4.0, 0, -.8, 0, deep, 12, Vector3(PI / 2, 0, 0)), Themes.B(.8, .05, 4.6, 0, .25, 0, warm)]))   # 玉を三つ連ねた車
	else:   # 荷車。その土地の生き物が引く
		for col in [Color(.8, .12, .1), Color(.9, .9, .92), Color(.12, .3, .7)]:
			var wood := Themes.mat(Color(.45, .3, .18).lerp(col, .25))
			out.append(Shape.merge([Themes.B(1.7, .45, 3.0, 0, .6, 0, wood), Themes.B(.12, .12, 1.8, 0, .7, -2.3, wood), Themes.B(.1, .5, 3.0, .85, 1.05, 0, wood), Themes.B(.1, .5, 3.0, -.85, 1.05, 0, wood)] + axles.call(.98, [.7, -.7], .55, .12)))
		var plank := Themes.mat(Color(.45, .3, .18)); var cloth := Themes.mat(Color(.85, .8, .68))
		out.append(Shape.merge([Themes.B(1.7, .45, 3.4, 0, .6, 0, plank), Themes.B(.12, .12, 1.8, 0, .7, -2.5, plank), Themes.C(.95, .95, 3.2, 0, .25, 0, cloth, 14, Vector3(PI / 2, 0, 0))] + axles.call(.98, [.9, -.9], .55, .12)))   # 幌つき
		out.append(Shape.merge([Themes.B(1.4, .4, 1.5, 0, .7, .2, plank), Themes.B(.12, .12, 2.2, 0, .75, -1.6, plank), Themes.B(1.4, .7, .1, 0, 1.1, .9, plank)] + axles.call(.85, [.2], .7, .1)))   # 二輪
		var hay := Themes.mat(Color(.8, .68, .3)); var cask := Themes.mat(Color(.5, .3, .15)); var band := Themes.mat(Color(.25, .22, .2), 0, .6, .5); var tile := Themes.mat(Color(.5, .16, .12))
		out.append(Shape.merge([Themes.B(1.8, .4, 3.4, 0, .6, 0, plank), Themes.B(.12, .12, 1.8, 0, .7, -2.5, plank), ball.call(Vector3(1.0, .9, 1.7), 1.5, 0, hay), Themes.B(.1, 1.1, .1, .85, 1.0, 1.6, plank), Themes.B(.1, 1.1, .1, -.85, 1.0, 1.6, plank)] + axles.call(1.0, [.8, -.8], .55, .12)))   # 干し草の山
		out.append(Shape.merge([Themes.B(1.7, .4, 3.2, 0, .6, 0, plank), Themes.B(.12, .12, 1.8, 0, .7, -2.4, plank), Themes.C(.55, .55, 1.2, -.4, 1.0, -.8, cask, 12), Themes.C(.55, .55, 1.2, .4, 1.0, .3, cask, 12), Themes.C(.55, .55, 1.2, -.3, 1.0, 1.1, cask, 12),
			Themes.C(.57, .57, .1, -.4, 1.5, -.8, band, 12), Themes.C(.57, .57, .1, .4, 1.5, .3, band, 12), Themes.C(.57, .57, .1, -.3, 1.5, 1.1, band, 12)] + axles.call(.98, [.7, -.7], .55, .12)))   # 樽を運ぶ
		out.append(Shape.merge([Themes.B(1.7, 1.5, 2.8, 0, .75, .2, cask), Themes.roof(1.9, .6, 3.0, 0, 2.25, .2, tile), Themes.B(1.74, .6, 1.2, 0, 1.4, .2, glass), Themes.B(.12, .12, 1.8, 0, .8, -2.2, plank), Themes.B(1.5, .12, .7, 0, 1.3, -1.5, plank)] + axles.call(.98, [1.0], .7, .12) + axles.call(.98, [-.8], .5, .12)))   # 屋根のある箱車
	var frame := Themes.mat(Color(.75, .2, .15), 0, .5, .4)
	out.append(Shape.merge([wheel.call(0, .52, .34, .05), wheel.call(0, -.52, .34, .05), Themes.B(.05, .05, 1.0, 0, .6, 0, frame), Themes.B(.05, .5, .05, 0, .6, .3, frame), Themes.B(.16, .05, .3, 0, 1.05, .32, dark),
		Themes.B(.05, .75, .05, 0, .34, -.5, frame, Vector3(.25, 0, 0)), Themes.B(.5, .05, .05, 0, 1.05, -.42, dark)]))
	return out

# 乗り物と住人を動かす。ground と dip は、向きから地面の高さとクレーターの深さを返す関数
# q を含む危険域 [中心, 半径, 落下中か]。なければ []
static func _zone(q: Vector2, zs: Array) -> Array:
	for z in zs:
		if q.distance_to(z[0]) < z[1]: return z
	return []

# 住人と乗り手の体を、見える手前で作り、離れたら片づける。止まらないよう、一コマに少しずつ。はじめから見える所に建った街 (始まりの街) では、一度に
var _held := 0               # 体をそろえた数 (人と乗り物)。0 なら、だれも体を持たない。-1 は、作るか片づける途中
var _fresh := true           # 建ったばかりか
var due := false             # この街へつながる扉に、人が近づいている (planet.gd)
func _bodies(dist: float) -> void:
	var on := due or dist < sight() + (150.0 if _held == 0 else 400.0); var want := people.size() + rides.size() if on else 0
	var all := _fresh; _fresh = false
	if want == _held: return
	_held = -1; var t0 := Time.get_ticks_usec()
	for who: Person in people + rides.map(func(r): return r.who).filter(func(w): return w != null):
		if (who.body != null) == on: continue
		if not all and Time.get_ticks_usec() - t0 > 1500: return
		if on: who.wake()
		else: who.rest()
	_held = want
func animate(cam: Vector3, t: float, ground: Callable, dip: Callable, zones: Array) -> void:
	var dist := cam.distance_to(origin())
	visible = dist < 9000
	_bodies(dist)
	if dist > 2200: return
	var dt := clampf(t - _t, 0, .1); _t = t
	var zs := zones.filter(func(z): return not self in z[3] and z[0].distance_to(center) * R < z[1] + span() + 400).map(func(z): return [_flat(z[0]), z[1], z[2]])
	for v in vehicles:   # 街を巡る乗り物も、隕石が来れば外へ離れ、えぐれた跡には入らない
		var a := v.angle + t * v.speed / v.radius
		var z := _zone(Vector2(cos(a), sin(a)) * v.radius, zs)
		v.run = v.run + 60 * dt if not z.is_empty() and z[2] else 0.0
		v.node.visible = z.is_empty() or z[2]
		var tr := at(cos(a) * (v.radius + v.run), sin(a) * (v.radius + v.run), v.alt, -a + (PI if v.speed > 0 else 0.0))
		if v.alt == 0.0:  # 地上を行くものは起伏に沿わせる
			var dir := tr.origin.normalized()
			tr.origin = dir * (R + ground.call(dir))
		v.node.transform = tr
	crowd.visible = dist <= sight()   # 遠い街の住人と乗り物は描かない
	if not crowd.visible: return
	var me := _flat(cam.normalized())
	var walkers := people.map(func(p): return p.at)
	for i in rides.size():   # 住人と同じく、こちらのまわりへ寄せる
		var r := rides[i]
		var along: float = (me.x if r.swap else me.y); var across: float = (me.y if r.swap else me.x)
		along += wrapf(r.s - along, -WRAP * 1.5, WRAP * 1.5); across += wrapf(r.lane - across, -WRAP, WRAP) + r.side
		var px := along if r.swap else across; var pz := across if r.swap else along
		var ahead := Vector2(1 if r.swap else 0, 0 if r.swap else 1) * signf(r.speed); var room := INF
		if not r.route.is_empty():   # 道筋を行って帰る (s が道のりを超えたら帰り)。向きは少し先を見て決めるので、曲がり角でなめらかに回る。端では半円を描いて折り返す
			var len: float = r.route[1][-1]; r.s = fposmod(r.s, len * 2); var u := r.s if r.s < len else len * 2 - r.s; var q: Array = _on(r.route, u)
			var th := 0.0 if r.s < len else PI   # 進む向きを、道の向きから何度回すか。行きは 0、帰りは半回転。折り返す点の前後 3m で半円ぶん回す
			if absf(r.s - len) < 3: th = PI * (r.s - len + 3) / 6
			elif r.s < 3: th = PI + PI * (r.s + 3) / 6
			elif r.s > len * 2 - 3: th = PI + PI * (r.s - len * 2 + 3) / 6
			ahead = (_on(r.route, minf(u + 2, len))[0] - _on(r.route, maxf(u - 2, 0))[0]).normalized().rotated(th)
			px = q[0].x + ahead.y * r.side; pz = q[0].y - ahead.x * r.side; room = q[2] + .7 - r.side   # 歩道までの間。細い道では、すぐ脇が歩道
		r.node.visible = Vector2(px, pz).length() < wide - 12
		var z := _zone(Vector2(px, pz), zs); var out := Vector2.ZERO
		var fast := 16.0 if r.who else 30.0
		if not z.is_empty() and not z[2]: r.node.visible = false; r.run = 0   # えぐれた跡には誰も入らない
		elif not z.is_empty(): r.away = (Vector2(px, pz) - z[0]).normalized(); r.run += fast * dt; out = r.away   # 技や隕石が来る。道を外れてでも、中心から遠ざかる向きへ全速で走る
		elif r.run > 0: r.run = maxf(r.run - fast * dt, 0); out = -r.away   # 収まったら、もとの道へ戻る
		px += r.away.x * r.run; pz += r.away.y * r.run
		r.at = Vector2(px, pz) if r.node.visible else Vector2.INF
		# 行く手に住人やこちら、先に走る乗り物がいれば止まって待つ(番号の若い乗り物が先。にらみ合いにならない)
		var gap := r.size * 2.5 + 2.5 + (3.4 if r.who and r.size > 1 else 0.0)
		# 歩く者は、車の幅の中にいるときだけ道をふさぐ (歩道を歩く住人で止まらない)。乗り物どうしは、同じ車線なら止まる
		var blocked := func(o: Vector2, wide: float, more := 0.0) -> bool: var d := o - r.at; var f := d.dot(ahead); return f > 0 and f < gap + more and absf(d.dot(Vector2(-ahead.y, ahead.x))) < wide
		var body := minf(r.size * .5 + .5, room)
		r.held = r.held + dt if walkers.any(func(o): return blocked.call(o, minf(body, .7))) else 0.0   # 住人を待つのは3秒まで。向かい合って動けなくなる前に、ゆっくり出る (住人は脇へよける)
		var wait: bool = r.node.visible and out == Vector2.ZERO and (blocked.call(me, body) or (r.held > 0 and r.held < 3) or rides.slice(0, i).any(func(o): return blocked.call(o.at, 1.2, (o.size - 1.6) * 1.4)))   # 対向の車線 (3.4m 隣) の車では止まらない。前が長い車なら、その後ろ半分のぶん手前で止まる
		if not wait: r.s += r.speed * dt
		if r.who: r.who.move(t, 0.0 if wait else 1.0, .6)   # ゆっくり走るぶん、足もゆっくり
		if not r.node.visible: continue
		var face := out if out != Vector2.ZERO else ahead
		var tr := at(px, pz, 0, atan2(-face.x, -face.y))
		tr.origin += tr.origin.normalized() * dip.call(tr.origin.normalized()); r.node.transform = tr
	for p in people:
		var ph := t * 1.0 / p.span + p.beat
		var s := p.z + sin(ph) * p.span
		var fw := cos(ph) > 0
		# 住人は、こちらのまわり4街区ぶんに寄せて歩かせる。どこを歩いても通りがにぎやか(街区の幅で折り返すので、通りからは外れない)
		var px := me.x + wrapf((s if p.swap else p.x) - me.x, -WRAP, WRAP); var pz := me.y + wrapf((p.x if p.swap else s) - me.y, -WRAP, WRAP)
		var walk := Vector2(1 if p.swap else 0, 0 if p.swap else 1) * (1.0 if fw else -1.0)
		if not p.route.is_empty():   # 道筋の歩道を行き来する
			var q: Array = _on(p.route, clampf(s, 0, p.route[1][-1])); var edge: float = (q[2] + .8) * (1.0 if p.swap else -1.0)
			px = q[0].x + q[1].y * edge; pz = q[0].y - q[1].x * edge; walk = q[1] * (1.0 if fw else -1.0)
		if Vector2(px, pz).length() > wide - 12: p.node.visible = false; p.at = Vector2.INF; continue
		var z := _zone(Vector2(px, pz), zs); var out := Vector2.ZERO
		if not z.is_empty() and not z[2]: p.node.visible = false; p.at = Vector2.INF; p.run = 0; continue   # えぐれた跡には誰も入らない
		if not z.is_empty(): p.away = (Vector2(px, pz) - z[0]).normalized(); p.run += 13 * dt; out = p.away   # 技や隕石から走って逃げる
		elif p.run > 0: p.run = maxf(p.run - 13 * dt, 0); out = -p.away   # 収まったら、もとの道へ戻る
		px += p.away.x * p.run; pz += p.away.y * p.run
		for r in rides:   # 乗り物には重ならず、脇へよけて回りこむ
			var d := Vector2(px, pz) - r.at; var keep := r.size + .8
			if d.length() < keep: var o := r.at + (d / maxf(d.length(), .01)) * keep; px = o.x; pz = o.y
		p.at = Vector2(px, pz)
		var face := out if out != Vector2.ZERO else walk
		var tr := at(px, pz, 0, atan2(-face.x, -face.y))
		tr.origin += tr.origin.normalized() * dip.call(tr.origin.normalized())
		if out == Vector2.ZERO and tr.origin.distance_to(cam) < 4.5:  # 話せる距離ではこちらを向いて止まる
			var to := (cam - tr.origin).slide(tr.origin.normalized())
			if p.stopped and to.length() > .3: p.node.basis = Basis.looking_at(to.normalized(), tr.origin.normalized())
			elif not p.stopped: p.node.transform = tr; p.stopped = true
		else:
			p.stopped = false; p.node.transform = tr
		var away := tr.origin.distance_to(cam)
		p.node.visible = away < 260
		if away < 140: p.move(t, 0.0 if p.stopped else (1.3 if out != Vector2.ZERO else clampf(absf(cos(ph)) * 1.3, .25, 1.3)), 1.0 if out != Vector2.ZERO else .75); if _awe > 0 and away < 70 and p.run == 0: p.look_up(_awe)

# そばにある扉の番号。なければ -1
static func door_mesh(glow: Color) -> Mesh:
	var stone := Themes.mat(Color(.5, .48, .45)); var veil := Themes.mat(glow, 3.0)
	return Shape.merge([Themes.B(.6, 4.4, .6, -1.5, 0, 0, stone), Themes.B(.6, 4.4, .6, 1.5, 0, 0, stone), Themes.B(4.2, .6, .7, 0, 4.4, 0, stone), Themes.B(2.4, 4.3, .08, 0, .05, 0, veil)])

func gate_near(pos: Vector3, near := 3.2) -> int:
	if distance(pos.normalized()) > REACH or pos.length() - R - h > 4: return -1
	var q := _flat(pos.normalized())
	for i in gates.size():
		if q.distance_to(gates[i]) < near: return i
	return -1

func person_near(pos: Vector3) -> Passerby:
	if pos.distance_to(origin()) > wide + 150: return null
	for p in people:
		if p.node.position.distance_to(pos) < 4: return p
	return null

# 車や自転車にも当たる
func _off_rides(pos: Vector3, x: float, z: float, alt: float, margin: float) -> Vector3:
	for r in rides:
		var q := Vector2(x, z).distance_to(r.at)
		if alt < 2 and q < r.size + margin: var o := (Vector2(x, z) - r.at) / maxf(q, .01) * (r.size + margin); return (center + (east * (r.at.x + o.x) + south * (r.at.y + o.y)) / R).normalized() * pos.length()
	return pos

# 建物を円柱とみなして押し戻す
func push_out(pos: Vector3, margin: float) -> Vector3:
	var up := pos.normalized()
	if distance(up) > REACH: return pos
	# Vector2 は単精度なので、ここは倍精度のまま計算する
	var k: float = R / up.dot(center)
	var x: float = up.dot(east) * k; var z: float = up.dot(south) * k
	var alt: float = pos.length() - R - h
	var off := _off_rides(pos, x, z, alt, margin)
	if off != pos: return off
	for b in buildings:
		if b.broken: continue
		var dx := x - b.x; var dz := z - b.z
		var q := dx * dx + dz * dz
		var r := b.radius + margin
		if alt < b.top and q < r * r:
			var l := maxf(sqrt(q), .01)
			return (center + (east * (b.x + dx / l * r) + south * (b.z + dz / l * r)) / R).normalized() * pos.length()
	return pos

func _exit_tree() -> void:
	if job >= 0: WorkerThreadPool.wait_for_task_completion(job); job = -1
