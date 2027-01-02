class_name Wounds extends Breakage
# 星に立つ大きな物を、欠けて戻る物として受け持つ。何が立っているかを知るのはここで、欠け方は breakage.gd。
# 自然遺産と、ほかの星の異物は初めから載せる。遺構も同じ。数の多い水晶の柱と棚は、技がかかったときと、欠けた記録があるときだけ載せる
const SCAR := 2.6            # 洞窟の中で放った技が、壁や床の一か所を欠けさせる強さ (技の半径として)。跡の広さは、この三分の一ほど
const INSIDE := 36           # 洞窟の中に残る跡の数の上限。外の崖が欠ける分を使いきらない
const NEAR := 1500.0         # ここまで近づいた物は、狙いの線と最初の一撃に備えて、形を先に読んでおく

var p: Planet
var _tick := 0
var _grove: Host              # 巨木の森
var _spun := []              # 異物の、回りつづける部分: [載せた物, 節]

func _init(planet: Planet) -> void:
	p = planet; Debris.warm()
	ground = func(d: Vector3) -> float: return p.R + p.natural_height(d)   # 裏の糸からも呼ぶので、穴の記録は見ない
	var land := func(d: Vector3) -> float: return p.R + p.solid(d)   # 山の斜面にも、崩れた岩が残る
	broke = func(at: Vector3, out: Vector3, r: float, ma: Material) -> void: if ma and at.distance_to(_eye()) < 1500: Debris.burst(p, at, out, r, ma, land)
	gather = func(spots: Array, k: float) -> void: if p.reborn: p.reborn.gather(spots, k)
	if p.gem: p.gem.sag = sag
	log = p.scars.bites; noted = p.scars.chip
	p.healers.append(heal.bind(Rebirth.wave))
	if p.body.theme == "earth": _sights()
	else: _marvels()
	for i in p.ruins.size():   # 石室と列柱は欠けるだけで、参道の柱は半分まで折れる。狙いの線は、これまでどおり壁で決める
		var n := p.ruins[i]; var body: MeshInstance3D = n.get_meta("body"); _node(name_of("ruin:%d" % i), body, n.transform * body.transform, 3.0, n.get_meta("posts"), 6).aim = false
	for id: String in log.keys():   # 欠けた記録のある柱
		var what := id.trim_prefix(name_of("")).split(":"); var i := int(what[-1])
		if not id.begins_with(name_of("")) or what.size() != 2 or i < 0: continue
		if what[0] == "pillar" and p.gem and i < p.gem.pillars.size(): _pillar(i)

# 地球の自然遺産
func _sights() -> void:
	for n: MeshInstance3D in p.wonders:
		var kind := Wonders.kind_of(n)
		if kind == "滝": n.mesh.set_meta("cover", n.get_children().filter(func(c): return c is MeshInstance3D and c.visibility_range_end == 0).map(func(c): return c.mesh))   # 前にかかる水。遠くで消える霧は除く
		var dress := func(h: Host) -> void:
			h.flat = {"火山": .42, "高峰": .42, "砂丘": .5, "滝": .6, "珊瑚礁": .3}.get(kind, 1.0); h.worn = kind == "火山"
			if kind in ["卓状台地", "火山"] and p.caves.any(func(c: Cave) -> bool: return c.node == n): h.limit = INSIDE + 26; h.hollow = true   # 洞窟の中に付いた跡で、外の崖の分を使いきらない
			if kind == "巨木の森": h.also = Grove.new(n, ground); _grove = h
			if kind == "珊瑚礁": h.tide = p.R + p.sea
			h.halls = p.caves.filter(func(c: Cave) -> bool: return c.node == n).map(func(c: Cave) -> Array: return c.path)
			if kind == "氷河": h.bed = 1.2; h.ground = ground
		_node(name_of("wonder:" + n.get_meta("name") + ("/2" if kind in ["巨木の森", "氷河", "石柱林"] else "")), n, n.transform, float(n.get_meta("r")) * float({"火山": .2, "高峰": .2, "砂丘": .24, "巨木の森": .05}.get(kind, .16)), [], 0, 4.2 if kind == "巨木の森" else 1.0, dress)
		# /2: 形を作り直した遺産。前の形に付いた欠けの記録は、いまの幹に合わず、切り倒すことがあるので使わない
	for b: Bluff in p.bluffs: _node(name_of("bluff:" + b.who), b.node, b.node.transform, 12.0, [], 0, 1.0, func(h: Host) -> void: h.flat = .6)
# ほかの星の異物
func _marvels() -> void:
	for i in p.wonders.size():   # 異物は、同じ名の物が三つある
		var n: MeshInstance3D = p.wonders[i]; var id := name_of("wonder:%s#%d" % [n.get_meta("name"), i]); var most := (maxf(n.get_meta("r"), float(n.get_meta("top")) * .5) if p.body.odd == "future" else float(n.get_meta("r"))) * .16   # 輪は、足もとの広さより背が高い
		if n.mesh.get_surface_count() > 0: _node(id, n, n.transform, most).slim = p.body.odd == "machine"
		var turning := n.get_children().filter(func(c): return c is MeshInstance3D)
		for j in turning.size(): var m: MeshInstance3D = turning[j]; var h := _node("%s/%d" % [id, j], m, n.transform * m.transform, most); _spun.append([h, m])

func name_of(what: String) -> String: return "%d:%d:%s" % [p.sys_id, p.body.index, what]
func _eye() -> Vector3: var c := p.get_viewport().get_camera_3d() if p.is_inside_tree() else null; return p.to_local(c.global_position) if c else Vector3.INF

func _node(id: String, n: MeshInstance3D, at: Transform3D, most: float, posts := [], fell := 0, tall := 1.0, dress := Callable()) -> Host:
	var whole := n.mesh; var dressed := range(n.get_surface_override_material_count()).filter(func(i): return n.get_surface_override_material(i) != null)
	if not dressed.is_empty():   # 滝の崖。節の側の材質は面の番号に付くので、割れ口が増えるとずれる。形の側へ移す
		whole = whole.duplicate()
		for i in dressed: whole.surface_set_material(i, n.get_surface_override_material(i)); n.set_surface_override_material(i, null)
		n.mesh = whole
	return add(id, whole, at, func(m: Mesh) -> void: n.mesh = _kept(m, whole) if m else whole, most, 24, posts, fell, tall, dress)
# 欠けた網にも、洞窟の相手を作る時に読む印を残す。無いと、離れて戻った時に、相手を作り直せない
static func _kept(m: Mesh, whole: Mesh) -> Mesh:
	for k in ["skin", "spots"]: if whole.has_meta(k): m.set_meta(k, whole.get_meta(k))
	return m

func _turn() -> void: for q in _spun: var m: MeshInstance3D = q[1]; move(q[0], (m.get_parent() as Node3D).transform.orthonormalized() * m.transform)   # 遠くでは小さく見せているので (Marvels.look)、元の大きさで
func ray(from: Vector3, dir: Vector3, far: float) -> Vector3: _turn(); return super(from, dir, far)

# 水晶の柱。見上げる峰と晶洞は欠けるだけで、ほかは中ほどから折れることがある
func _pillar(i: int) -> void: _crystal(name_of("pillar:%d" % i), p.gem.pillars[i])
func _crystal(id: String, q: Gem.Pillar) -> void:
	if not hosts.has(id): add_one(id, q.many, q.slot, q.at, q.h * .75 if q.flat else maxf(q.w * 1.3, 1.5), 4 if q.flat else 6, [[Vector3.ZERO, Vector3.UP, q.thick]] if q.thick > 0 else [], 1 if q.thick > 0 and q.h < 120 else 0, q.root if q.root else self)
# 水晶の割れた棚。地形の升と一緒に現れて消えるので、欠けた記録のある物だけ、現れるたびに載せ直す。名は、足もとの場所で決まる
func _shelf(q: Gem.Pillar) -> String: return name_of("shelf:%d,%d,%d" % [roundi(q.foot.x), roundi(q.foot.y), roundi(q.foot.z)])
func shelved(k: Vector4i) -> void: for q: Gem.Pillar in p.gem.shelves.get(k, []): if log.has(_shelf(q)): _crystal(_shelf(q), q)
func unshelved(k: Vector4i) -> void: for q: Gem.Pillar in p.gem.shelves.get(k, []): var id := _shelf(q); if hosts.has(id): hosts[id].show.call(null); drop(id)
# いま現れていない棚は、戻る姿を見せず、記録だけを消す
func heal(at: Vector3, reach: float, k: float, wave := func(q: float, _far: float) -> float: return q) -> bool:
	var gone := false; var head := name_of("shelf:")
	if k <= 0: for id: String in log.keys():
		if not id.begins_with(head) or hosts.has(id): continue
		var c := id.trim_prefix(head).split_floats(","); if Vector3(c[0], c[1], c[2]).distance_to(at) < reach: log.erase(id); gone = true
	return super(at, reach, k, wave) or gone

# at から r 以内にかかった物を欠けさせる。技はこれを Force.chip から呼ぶ
func strike(at: Vector3, r: float, safe := Callable()) -> void:
	var cave := p.cave_at(at) if p.gloom_at(at) > 0 else null
	if cave and hosts.values().reduce(func(a: int, h: Host) -> int: return a + (h.bites.filter(func(b: Array) -> bool: return cave.into(b[0]) >= 0).size() if h.mid.distance_to(at) < h.reach else 0), 0) < INSIDE: for q in cave.marks(p.rocks, at, r): hit(q, SCAR, safe)   # 洞窟の中で放った技は、まわりの壁と床を浅く欠けさせるだけ。外へ抜けず、中の道もふさがない
	if cave: cave.struck.emit(at, r); return
	var hall := p._in_hall(at)
	if not hall.is_empty() and hall[2] < Planet.HALL and hall[1].y < Planet.HALL_H: return   # 石室の中で放った技は、壁の外へ届かない
	if p.gem:
		var near := func(q: Gem.Pillar) -> bool: return Geometry3D.get_closest_point_to_segment(at, q.foot, q.foot + q.up * q.h).distance_to(at) < r + q.w
		for i in p.gem.pillars.size(): if near.call(p.gem.pillars[i]): _pillar(i)
		for k in p.gem.shelves: for q: Gem.Pillar in p.gem.shelves[k]: if near.call(q): _crystal(_shelf(q), q)
	_turn(); hit(at, r, safe)

# 洞窟の中の技は、薄い壁の向こうの、外の面を欠けさせない。外の面から見ると、当たった所は面の裏へ 1 m より深くにある (内側のでこぼこは、ほとんどが 1 m より浅い)
func _spots(h: Host, bites: Array, at: Vector3, r: float) -> Array:
	var got := super(h, bites, at, r); return got if r != SCAR else got.filter(func(q: Array) -> bool: var b: Vector3 = q[0][0]; var n: Vector3 = q[1]; return (at - b).dot(n) > -1)

func _process(dt: float) -> void:
	super(dt); _tick += 1
	if _tick % 30 == 0: ready_near(_eye(), NEAR)
	if _grove and _grove.solid and _grove.task < 0: _grove.also.read()
