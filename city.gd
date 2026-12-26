class_name City extends Node3D
# 都市。惑星の子として原点に置き、中心の接平面座標 (x, z) で街並みを並べる。
const RADIUS := 250.0        # 平らにならす敷地
const REACH := 300.0         # 建物の当たり判定を調べる範囲

class Building:
	var city: City
	var id: String
	var x: float; var z: float
	var radius: float; var top: float   # 円柱とみなした当たり判定
	func enterable() -> bool: return radius > 4   # 像や塔など細いものには入れない
	func big() -> bool: return radius > 12
	func tall() -> bool: return top > 25

class Passerby extends Person:
	var x: float; var z: float
	var span: float; var phase: float
	var swap: bool           # 東西に歩く
	var stopped := false

class Vehicle:
	var node := MeshInstance3D.new()
	var radius: float; var alt: float; var speed: float; var angle: float

var title := ""
var center: Vector3          # 惑星中心からの向き
var east: Vector3; var south: Vector3
var h: float                 # 敷地の高さ
var R: float
var buildings: Array[Building] = []
var people: Array[Passerby] = []
var vehicles: Array[Vehicle] = []

func _init(dir: Vector3, height: float, planet_r: float) -> void:
	center = dir; h = height; R = planet_r
	east = Vector3.UP.cross(dir).normalized(); south = east.cross(dir)

func origin() -> Vector3: return center * (R + h)
func distance(dir: Vector3) -> float: return dir.distance_to(center) * R

# 接平面座標と高度から、惑星ローカルの姿勢を作る
func at(x: float, z: float, alt := 0.0, yaw := 0.0) -> Transform3D:
	var dir: Vector3 = (center + (east * x + south * z) / R).normalized()
	var tx: Vector3 = east.slide(dir).normalized()
	return Transform3D(Basis(tx, dir, tx.cross(dir)) * Basis(Vector3.UP, yaw), dir * (R + h + alt))

func _flat(up: Vector3) -> Vector2:
	var k: float = R / up.dot(center)
	return Vector2(up.dot(east) * k, up.dot(south) * k)

func _add_building(prefix: String, x: float, z: float, radius: float, top: float) -> void:
	if radius <= 0: return
	var b := Building.new()
	b.city = self; b.id = "%s:%d" % [prefix, buildings.size()]
	b.x = x; b.z = z; b.radius = radius; b.top = top
	buildings.append(b)

static func _scatter(mesh: Mesh, places: Array) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh; mm.instance_count = places.size()
	for i in places.size(): mm.set_instance_transform(i, places[i])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	return mi

# 街を建てる。style は meshes() の結果、index は惑星内の都市番号、prefix は建物IDの前半
func build(style: Dictionary, index: int, sd: int, prefix: String) -> void:
	var plan: Dictionary = style.plan
	var rng := RandomNumberGenerator.new()
	rng.seed = sd + index * 31
	var landmark: Array = plan.centers[index % plan.centers.size()]
	var lm := MeshInstance3D.new()
	lm.mesh = Shape.merge(landmark[0]); lm.transform = at(0, 0)
	add_child(lm)
	_add_building(prefix, 0, 0, landmark[1], landmark[2])
	var place := []
	for k in style.kinds: place.append([])
	for ix in range(-7, 8):
		for iz in range(-7, 8):
			var x := ix * Themes.CELL; var z := iz * Themes.CELL
			if maxi(absi(ix), absi(iz)) <= 1 or Vector2(x, z).length() > RADIUS - 18 or rng.randf() < .12: continue
			var k: int = rng.randi() % place.size()
			var sc := rng.randf_range(.85, 1.15)
			place[k].append(at(x, z, 0, (rng.randi() % 4) * PI / 2).scaled_local(Vector3(1, sc, 1)))
			_add_building(prefix, x, z, plan.kinds[k][1], plan.kinds[k][2] * sc)
	for k in place.size(): add_child(_scatter(style.kinds[k], place[k]))
	# 街灯など: 交差点の角
	var spots := []
	for ix in range(-7, 7):
		for iz in range(-7, 7):
			var x := (ix + .5) * Themes.CELL + 4.3; var z := (iz + .5) * Themes.CELL + 6.5
			if Vector2(x, z).length() < RADIUS - 14: spots.append(at(x, z, 0, -PI / 2 if (ix + iz) % 2 else PI))
	add_child(_scatter(style.street, spots))
	for i in 26:
		var p := Passerby.new(style.person)
		p.x = (rng.randi_range(-4, 3) + .5) * Themes.CELL + rng.randf_range(-3, 3); p.z = rng.randf_range(-110, 110)
		p.span = rng.randf_range(8, 40); p.phase = rng.randf() * TAU; p.swap = rng.randf() < .5; p.line = rng.randi()
		add_child(p.node); people.append(p)
	for mk in plan.movers.size():
		var m: Array = plan.movers[mk]
		for i in m[1]:
			var v := Vehicle.new()
			v.node.mesh = style.movers[mk]
			v.radius = rng.randf_range(m[2], m[3]); v.alt = m[4] * rng.randf_range(.7, 1.3)
			v.speed = m[5] * rng.randf_range(.7, 1.2) * (1 if rng.randf() < .5 else -1); v.angle = rng.randf() * TAU
			add_child(v.node); vehicles.append(v)

# 同じ文明の都市で使い回すメッシュ
static func meshes(theme: String) -> Dictionary:
	var plan := Themes.build(theme)
	var merged := func(k): return Shape.merge(k[0])
	return {"plan": plan, "kinds": plan.kinds.map(merged), "movers": plan.movers.map(merged), "person": Themes.person(theme), "street": Themes.street(theme)}

# 乗り物と住人を動かす。ground は向きから地面の高さを返す関数
func animate(cam: Vector3, t: float, ground: Callable) -> void:
	var dist := cam.distance_to(origin())
	visible = dist < 9000
	if dist > 2200: return
	for v in vehicles:
		var a := v.angle + t * v.speed / v.radius
		var tr := at(cos(a) * v.radius, sin(a) * v.radius, v.alt, -a + (PI if v.speed > 0 else 0.0))
		if v.alt == 0.0:  # 地上を行くものは起伏に沿わせる
			var dir := tr.origin.normalized()
			tr.origin = dir * (R + ground.call(dir))
		v.node.transform = tr
	if dist > 500: return
	for p in people:
		var ph := t * 1.3 / p.span + p.phase
		var s := p.z + sin(ph) * p.span
		var fw := cos(ph) > 0
		var tr := at(s if p.swap else p.x, p.x if p.swap else s, absf(sin(t * 6 + p.phase)) * .06, (-PI / 2 if fw else PI / 2) if p.swap else (PI if fw else 0.0))
		if tr.origin.distance_to(cam) < 4.5:  # 話せる距離ではこちらを向いて止まる
			var to := (cam - p.node.position).slide(p.node.position.normalized())
			if p.stopped and to.length() > .3: p.node.basis = Basis.looking_at(to.normalized(), tr.origin.normalized())
			elif not p.stopped: p.node.transform = tr; p.stopped = true
		else:
			p.stopped = false; p.node.transform = tr

func person_near(pos: Vector3) -> Passerby:
	if pos.distance_to(origin()) > 400: return null
	for p in people:
		if p.node.position.distance_to(pos) < 4: return p
	return null

# 壁ぎわにいるとき、その建物を返す
func building_near(pos: Vector3) -> Building:
	var up := pos.normalized()
	if distance(up) > REACH or pos.length() - R - h > 3: return null
	var q := _flat(up)
	for b in buildings:
		if b.enterable() and q.distance_to(Vector2(b.x, b.z)) < b.radius + 2.2: return b
	return null

# 建物を円柱とみなして押し戻す
func push_out(pos: Vector3, margin: float) -> Vector3:
	var up := pos.normalized()
	if distance(up) > REACH: return pos
	# Vector2 は単精度なので、ここは倍精度のまま計算する
	var k: float = R / up.dot(center)
	var x: float = up.dot(east) * k; var z: float = up.dot(south) * k
	var alt: float = pos.length() - R - h
	for b in buildings:
		var dx := x - b.x; var dz := z - b.z
		var q := dx * dx + dz * dz
		var r := b.radius + margin
		if alt < b.top and q < r * r:
			var l := maxf(sqrt(q), .01)
			return (center + (east * (b.x + dx / l * r) + south * (b.z + dz / l * r)) / R).normalized() * pos.length()
	return pos
