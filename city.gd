class_name City extends Node3D
# 都市。惑星の子として原点に置き、中心の接平面座標 (x, z) で街並みを並べる。
const RADIUS := 250.0        # 平らにならす敷地
const REACH := 300.0         # 建物の当たり判定を調べる範囲
const WRAP := Themes.CELL * 2   # 住人を寄せる範囲の半分
const MODERN := ["earth", "future", "cyber", "steam", "colony", "machine", "ruins"]   # 車が走る文明。ほかは荷車

class Building:
	var city: City
	var id: String
	var x: float; var z: float
	var radius: float; var top: float   # 円柱とみなした当たり判定
	var broken := false
	func enterable() -> bool: return radius > 4   # 像や塔など細いものには入れない
	func big() -> bool: return radius > 12
	func tall() -> bool: return top > 25

class Passerby extends Person:
	var x: float; var z: float
	var span: float; var beat: float   # 往復の幅と、時間のずれ
	var swap: bool           # 東西に歩く
	var stopped := false
	var at := Vector2.INF     # いまいる所(街の平面座標)
	var run := 0.0            # 隕石から逃げて走った距離

class Vehicle:
	var node := MeshInstance3D.new()
	var radius: float; var alt: float; var speed: float; var angle: float
	var run := 0.0            # 隕石から逃げて離れた距離

class Ride:   # 通りを走る車や自転車
	var node := Node3D.new()
	var lane: float; var side: float; var s: float; var speed: float; var swap: bool
	var at := Vector2.INF     # いまいる所(街の平面座標)。見えていなければ INF
	var who: Person           # 自転車の乗り手、または荷車を引く生き物
	var size := 1.6           # 当たりの半径
	var run := 0.0            # 隕石から逃げて走った距離

var rides: Array[Ride] = []
var crowd := Node3D.new()   # 住人と乗り物。近くにいるときだけ描く
var gates: Array[Vector2] = []   # ほかの街へつながる扉(街の平面座標)。番号ごとに行き先が違う
const GATE := Vector2(55.6, 21.6)   # 中心を囲む交差点の角の歩道
var _t := 0.0
var title := ""
var center: Vector3          # 惑星中心からの向き
var east: Vector3; var south: Vector3
var h: float                 # 敷地の高さ
var R: float
var buildings: Array[Building] = []
var people: Array[Passerby] = []
var vehicles: Array[Vehicle] = []
var things: Array[Fragile] = []
var _rubble := {}            # 壊れた建物の id -> 瓦礫
static var _rubble_mesh: Mesh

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

func _add_building(prefix: String, x: float, z: float, radius: float, top: float) -> Building:
	if radius <= 0: return null
	var b := Building.new()
	b.city = self; b.id = "%s:%d" % [prefix, buildings.size()]
	b.x = x; b.z = z; b.radius = radius; b.top = top
	buildings.append(b)
	return b

# 同じ形を並べて描く。壊せるように1つずつ Fragile を付ける
func _place(mesh: Mesh, places: Array, kind: int, prefix: String) -> Array[Fragile]:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh; mm.instance_count = places.size()
	var out: Array[Fragile] = []
	for i in places.size():
		mm.set_instance_transform(i, places[i])
		out.append(Fragile.new(kind, "x%s:%d" % [prefix, things.size() + i], places[i], [mm], i))
	things.append_array(out)
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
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
	for k in style.kinds: place.append([]); owner.append([])
	for ix in range(-7, 8):
		for iz in range(-7, 8):
			var x := ix * Themes.CELL; var z := iz * Themes.CELL
			if maxi(absi(ix), absi(iz)) <= 1 or Vector2(x, z).length() > RADIUS - 18 or rng.randf() < .12: continue
			var k: int = rng.randi() % place.size()
			var sc := rng.randf_range(.7, 1.4); var top: float = style.size[k][1] * sc
			place[k].append(at(x, z, 0, (rng.randi() % 4) * PI / 2).scaled_local(Vector3(1, sc, 1)))
			owner[k].append([_add_building(prefix, x, z, style.size[k][0], top), style.size[k][0], top])
	for k in place.size():
		var made := _place(style.kinds[k], place[k], Fragile.BUILDING, prefix)
		for i in made.size(): _attach(made[i], owner[k][i][0], owner[k][i][1], owner[k][i][2])
	# 街灯など: 交差点の角
	var spots := []
	for ix in range(-7, 7):
		for iz in range(-7, 7):
			var x := (ix + .5) * Themes.CELL + 4.3; var z := (iz + .5) * Themes.CELL + 6.5
			if Vector2(x, z).length() < RADIUS - 14: spots.append(at(x, z, 0, -PI / 2 if (ix + iz) % 2 else PI))
	_place(style.street, spots, Fragile.LAMP, prefix)
	if style.has("tree"):   # 並木: 通りの縁に、ところどころ若木が立つ
		var tr := RandomNumberGenerator.new(); tr.seed = sd + index * 77; var rows := []
		for ix in range(-7, 7):
			for iz in range(-7, 8):
				var x := (ix + .5) * Themes.CELL - 4.8; var z := iz * Themes.CELL + tr.randf_range(-9, 9)
				if Vector2(x, z).length() < RADIUS - 16 and tr.randf() < .55: rows.append(at(x, z, 0, tr.randf() * TAU).scaled_local(Vector3.ONE * tr.randf_range(.3, .5)))
		_place(style.tree, rows, Fragile.TREE, prefix)
	for i in 60:   # 通りを、その土地の生き物が行き交う
		var p := Passerby.new(style.theme, rng.randi())
		p.x = (rng.randi_range(-6, 5) + .5) * Themes.CELL + rng.randf_range(-3, 3); p.z = rng.randf_range(-170, 170)
		p.span = rng.randf_range(8, 40); p.beat = rng.randf() * TAU; p.swap = rng.randf() < .5; p.line = rng.randi()
		crowd.add_child(p.node); people.append(p)
	# ほかの街へつながる扉: 石の門に光の幕。中心を囲む四つ角に立つ
	var door := door_mesh(Color(.35, .8, 1))
	for i in 4:
		var q := GATE * Vector2(1 if i & 1 else -1, 1 if i & 2 else -1); gates.append(q)
		var mi := MeshInstance3D.new(); mi.mesh = door; mi.transform = at(q.x, q.y, 0, PI / 2 if i & 1 else -PI / 2); add_child(mi)
	# 通りを走る車(古い文明では荷車)と、住人がこぐ自転車。車は道の片側、自転車は端を行く
	var wheels: Array = traffic(style.theme)
	for i in 22:
		var r := Ride.new(); var bike := i >= 12; var way := 1.0 if rng.randf() < .5 else -1.0
		var mi := MeshInstance3D.new(); mi.mesh = wheels[3] if bike else wheels[i % 3]; r.node.add_child(mi)
		if bike:   # 乗り手は腰を落として前を起こし、脚でこぐ
			r.who = Person.new(style.theme, rng.randi()); r.who.node.scale = Vector3.ONE * .6; r.size = .7
			var s: float = .6 * r.who.body.sc
			if r.who.body.species.plan in ["crane", "hopper"]: r.who.node.position = Vector3(0, 1.05 - .62 * s, .28)   # 二本足は、そのままサドルにまたがる
			else: r.who.node.rotation.x = 1.0; r.who.node.position = Vector3(0, 1.05 - .08 * s, .32 - .96 * s)   # 四つ足は体を起こし、腰をサドルに、前脚をハンドルに、後ろ脚をペダルへ
		elif not style.theme in MODERN:   # 荷車は、その土地の生き物が引く
			r.who = Person.new(style.theme, rng.randi()); r.who.node.position.z = -3.4
		if r.who: r.node.add_child(r.who.node)
		r.lane = (rng.randi_range(-6, 5) + .5) * Themes.CELL; r.side = way * (3.0 if bike else 1.8); r.s = rng.randf_range(-200, 200)
		r.speed = way * (rng.randf_range(4, 6) if bike else rng.randf_range(9, 14)); r.swap = rng.randf() < .5
		crowd.add_child(r.node); rides.append(r)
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
	# 入れる建物には、同じ部品を組み替えた形を足す: 段つき、双子、別棟つき、三段の塔、L字、四棟の群れ、低い基壇つき
	var kinds := []; var size := []
	var moved := func(parts: Array, t: Transform3D) -> Array: return parts.map(func(p): return [p[0], t * p[1], p[2]])
	for k in plan.kinds:
		var r: float = k[1]; var top: float = k[2]
		var forms := [k[0]]; var tops := [top]
		if r > 4:
			forms.append(k[0] + moved.call(k[0], Transform3D(Basis.from_scale(Vector3(.62, .6, .62)), Vector3(0, top * .92, 0)))); tops.append(top * 1.5)
			forms.append(moved.call(k[0], Transform3D(Basis.from_scale(Vector3(.5, .85, .9)), Vector3(-r * .42, 0, 0))) + moved.call(k[0], Transform3D(Basis.from_scale(Vector3(.5, 1.1, .9)), Vector3(r * .42, 0, 0)))); tops.append(top * 1.1)
			forms.append(moved.call(k[0], Transform3D(Basis.from_scale(Vector3(.7, 1, .7)), Vector3(-r * .2, 0, -r * .2))) + moved.call(k[0], Transform3D(Basis(Vector3.UP, PI / 2).scaled(Vector3(.6, .4, .6)), Vector3(r * .3, 0, r * .3)))); tops.append(top)
			var sq := func(sx: float, sy: float, x: float, z: float, y := 0.0, yaw := 0.0) -> Array: return moved.call(k[0], Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(sx, sy, sx)), Vector3(x * r, y * top, z * r)))
			forms.append(k[0] + sq.call(.7, .7, 0, 0, .92) + sq.call(.45, .6, 0, 0, 1.55)); tops.append(top * 2.1)
			forms.append(sq.call(.6, 1.2, -.3, -.3) + sq.call(.6, .7, .3, -.3, 0, PI / 2) + sq.call(.6, .5, -.3, .3, 0, PI)); tops.append(top * 1.2)
			forms.append(sq.call(.45, 1.3, -.4, -.4) + sq.call(.45, .9, .4, -.4, 0, PI / 2) + sq.call(.45, .7, -.4, .4, 0, PI) + sq.call(.45, 1.05, .4, .4, 0, -PI / 2)); tops.append(top * 1.3)
			forms.append(sq.call(1, .35, 0, 0) + sq.call(.55, 1.1, .2, -.2, .3)); tops.append(top * 1.4)
		for i in forms.size(): kinds.append(Shape.merge(forms[i])); size.append([r, tops[i]])
	return {"theme": theme, "plan": plan, "kinds": kinds, "size": size, "movers": plan.movers.map(merged), "street": Themes.street(theme)}

# 通りの乗り物の形: [車3色, 自転車]。古い文明の街では、車の代わりに荷車
static func traffic(theme: String) -> Array:
	var dark := Themes.mat(Color(.06, .06, .07), 0, .2, .6)
	var wheel := func(x: float, z: float, r: float, w: float) -> Array: return Themes.C(r, r, w, x, r - w / 2, z, dark, 14, Vector3(0, 0, PI / 2))
	var out := []
	for col in [Color(.8, .12, .1), Color(.9, .9, .92), Color(.12, .3, .7)]:
		var parts := []
		if theme in MODERN:
			parts = [Themes.B(1.9, .7, 4.4, 0, .35, 0, Themes.mat(col, 0, .4, .3)), Themes.B(1.6, .65, 2.2, 0, 1.05, .2, Themes.mat(Color(.05, .07, .1), 0, .5, .1))]
			for s in [-1, 1]: parts.append_array([wheel.call(s * .95, 1.45, .36, .25), wheel.call(s * .95, -1.45, .36, .25)])
		else:
			var wood := Themes.mat(Color(.45, .3, .18).lerp(col, .25))
			parts = [Themes.B(1.7, .45, 3.0, 0, .6, 0, wood), Themes.B(.12, .12, 1.8, 0, .7, -2.3, wood)]
			for s in [-1, 1]: parts.append_array([Themes.B(.1, .5, 3.0, s * .85, 1.05, 0, wood), wheel.call(s * .98, .7, .55, .12), wheel.call(s * .98, -.7, .55, .12)])
		out.append(Shape.merge(parts))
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

func animate(cam: Vector3, t: float, ground: Callable, dip: Callable, zones: Array) -> void:
	var dist := cam.distance_to(origin())
	visible = dist < 9000
	if dist > 2200: return
	var dt := clampf(t - _t, 0, .1); _t = t
	var zs := zones.filter(func(z): return z[0].distance_to(center) * R < z[1] + RADIUS + 400).map(func(z): return [_flat(z[0]), z[1], z[2]])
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
	crowd.visible = dist <= 500   # 遠い街の住人と乗り物は描かない
	if dist > 500: return
	var me := _flat(cam.normalized())
	var walkers := people.map(func(p): return p.at)
	for i in rides.size():   # 住人と同じく、こちらのまわりへ寄せる
		var r := rides[i]
		var along: float = (me.x if r.swap else me.y); var across: float = (me.y if r.swap else me.x)
		along += wrapf(r.s - along, -WRAP * 1.5, WRAP * 1.5); across += wrapf(r.lane - across, -WRAP, WRAP) + r.side
		var px := along if r.swap else across; var pz := across if r.swap else along
		r.node.visible = Vector2(px, pz).length() < RADIUS - 12
		var z := _zone(Vector2(px, pz), zs); var out := Vector2.ZERO
		if z.is_empty(): r.run = 0
		elif not z[2]: r.node.visible = false   # えぐれた跡には誰も入らない
		else:   # 隕石が落ちてくる。道を外れてでも、中心から遠ざかる向きへ全速で走る
			r.run += (16.0 if r.who else 30.0) * dt; out = (Vector2(px, pz) - z[0]).normalized(); px += out.x * r.run; pz += out.y * r.run
		r.at = Vector2(px, pz) if r.node.visible else Vector2.INF
		# 行く手に住人やこちら、先に走る乗り物がいれば止まって待つ(番号の若い乗り物が先。にらみ合いにならない)
		var ahead := Vector2(1 if r.swap else 0, 0 if r.swap else 1) * signf(r.speed); var gap := r.size * 2.5 + 2.5 + (3.4 if r.who and r.size > 1 else 0.0)
		var blocked := func(o: Vector2) -> bool: var d := o - r.at; var f := d.dot(ahead); return f > 0 and f < gap and absf(d.dot(Vector2(ahead.y, ahead.x))) < r.size + .9
		var wait: bool = r.node.visible and out == Vector2.ZERO and (blocked.call(me) or walkers.any(blocked) or rides.slice(0, i).any(func(o): return blocked.call(o.at)))
		if not wait: r.s += r.speed * dt
		if r.who: r.who.move(t, 0.0 if wait else 1.0)
		if not r.node.visible: continue
		var tr := at(px, pz, 0, atan2(-out.x, -out.y) if out != Vector2.ZERO else ((-PI / 2 if r.speed > 0 else PI / 2) if r.swap else (PI if r.speed > 0 else 0.0)))
		tr.origin += tr.origin.normalized() * dip.call(tr.origin.normalized()); r.node.transform = tr
	for p in people:
		var ph := t * 1.3 / p.span + p.beat
		var s := p.z + sin(ph) * p.span
		var fw := cos(ph) > 0
		# 住人は、こちらのまわり4街区ぶんに寄せて歩かせる。どこを歩いても通りがにぎやか(街区の幅で折り返すので、通りからは外れない)
		var px := me.x + wrapf((s if p.swap else p.x) - me.x, -WRAP, WRAP); var pz := me.y + wrapf((p.x if p.swap else s) - me.y, -WRAP, WRAP)
		if Vector2(px, pz).length() > RADIUS - 12: p.node.visible = false; p.at = Vector2.INF; continue
		var z := _zone(Vector2(px, pz), zs); var out := Vector2.ZERO
		if z.is_empty(): p.run = 0
		elif not z[2]: p.node.visible = false; p.at = Vector2.INF; continue   # えぐれた跡には誰も入らない
		else: p.run += 13 * dt; out = (Vector2(px, pz) - z[0]).normalized(); px += out.x * p.run; pz += out.y * p.run   # 隕石から走って逃げる
		for r in rides:   # 乗り物には重ならず、脇へよけて回りこむ
			var d := Vector2(px, pz) - r.at; var keep := r.size + .8
			if d.length() < keep: var o := r.at + (d / maxf(d.length(), .01)) * keep; px = o.x; pz = o.y
		p.at = Vector2(px, pz)
		var tr := at(px, pz, 0, atan2(-out.x, -out.y) if out != Vector2.ZERO else ((-PI / 2 if fw else PI / 2) if p.swap else (PI if fw else 0.0)))
		tr.origin += tr.origin.normalized() * dip.call(tr.origin.normalized())
		if out == Vector2.ZERO and tr.origin.distance_to(cam) < 4.5:  # 話せる距離ではこちらを向いて止まる
			var to := (cam - tr.origin).slide(tr.origin.normalized())
			if p.stopped and to.length() > .3: p.node.basis = Basis.looking_at(to.normalized(), tr.origin.normalized())
			elif not p.stopped: p.node.transform = tr; p.stopped = true
		else:
			p.stopped = false; p.node.transform = tr
		var away := tr.origin.distance_to(cam)
		p.node.visible = away < 260
		if away < 140: p.move(t, 0.0 if p.stopped else (1.3 if out != Vector2.ZERO else clampf(absf(cos(ph)) * 1.3, .25, 1.3)))

# そばにある扉の番号。なければ -1
static func door_mesh(glow: Color) -> Mesh:
	var stone := Themes.mat(Color(.5, .48, .45)); var veil := Themes.mat(glow, 3.0)
	return Shape.merge([Themes.B(.6, 4.4, .6, -1.5, 0, 0, stone), Themes.B(.6, 4.4, .6, 1.5, 0, 0, stone), Themes.B(4.2, .6, .7, 0, 4.4, 0, stone), Themes.B(2.4, 4.3, .08, 0, .05, 0, veil)])

func gate_near(pos: Vector3) -> int:
	if distance(pos.normalized()) > REACH or pos.length() - R - h > 4: return -1
	var q := _flat(pos.normalized())
	for i in gates.size():
		if q.distance_to(gates[i]) < 3.2: return i
	return -1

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
		if not b.broken and b.enterable() and q.distance_to(Vector2(b.x, b.z)) < b.radius + 2.2: return b
	return null

# 建物を円柱とみなして押し戻す
func push_out(pos: Vector3, margin: float) -> Vector3:
	var up := pos.normalized()
	if distance(up) > REACH: return pos
	# Vector2 は単精度なので、ここは倍精度のまま計算する
	var k: float = R / up.dot(center)
	var x: float = up.dot(east) * k; var z: float = up.dot(south) * k
	var alt: float = pos.length() - R - h
	for r in rides:   # 車や自転車にも当たる
		var q2 := Vector2(x, z).distance_to(r.at)
		if alt < 2 and q2 < r.size + margin: var o := (Vector2(x, z) - r.at) / maxf(q2, .01) * (r.size + margin); return (center + (east * (r.at.x + o.x) + south * (r.at.y + o.y)) / R).normalized() * pos.length()
	for b in buildings:
		if b.broken: continue
		var dx := x - b.x; var dz := z - b.z
		var q := dx * dx + dz * dz
		var r := b.radius + margin
		if alt < b.top and q < r * r:
			var l := maxf(sqrt(q), .01)
			return (center + (east * (b.x + dx / l * r) + south * (b.z + dz / l * r)) / R).normalized() * pos.length()
	return pos
