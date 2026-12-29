class_name Wounds extends Breakage
# 星に立つ大きな物を、欠けて戻る物として受け持つ。何が立っているかを知るのはここで、欠け方は breakage.gd。
# 自然遺産は初めから載せる。遺構も同じ。数の多い扉と水晶の柱は、技がかかったときと、欠けた記録があるときだけ載せる
const NEAR := 1500.0         # ここまで近づいた物は、狙いの線と最初の一撃に備えて、形を先に読んでおく

var p: Planet
var _tick := 0

func _init(planet: Planet) -> void:
	p = planet
	ground = func(d: Vector3) -> float: return p.R + p.natural_height(d)   # 裏の糸からも呼ぶので、穴の記録は見ない
	var land := func(d: Vector3) -> float: return p.R + p.height(d)
	broke = func(at: Vector3, out: Vector3, r: float, ma: Material) -> void: if ma and at.distance_to(_eye()) < 1500: Debris.burst(p, at, out, r, ma, land)
	gather = func(spots: Array, k: float) -> void: if p.reborn: p.reborn.gather(spots, k)
	p.healers.append(heal.bind(Rebirth.wave))
	for n: MeshInstance3D in p.wonders: _node(name_of("wonder:" + n.get_meta("name")), n, float(n.get_meta("r")) * .16)

func name_of(what: String) -> String: return "%d:%d:%s" % [p.sys_id, p.body.index, what]
func _eye() -> Vector3: var c := p.get_viewport().get_camera_3d() if p.is_inside_tree() else null; return p.to_local(c.global_position) if c else Vector3.INF

func _node(id: String, n: MeshInstance3D, most := INF) -> Host:
	var whole := n.mesh; var dressed := range(n.get_surface_override_material_count()).filter(func(i): return n.get_surface_override_material(i) != null)
	if not dressed.is_empty():   # 滝の崖。節の側の材質は面の番号に付くので、割れ口が増えるとずれる。形の側へ移す
		whole = whole.duplicate()
		for i in dressed: whole.surface_set_material(i, n.get_surface_override_material(i)); n.set_surface_override_material(i, null)
		n.mesh = whole
	return add(id, whole, n.transform, func(m: Mesh) -> void: n.mesh = m if m else whole, most, 24)

# 自然遺産 n の形は、もう光線で調べられるか
func known(n: Node3D) -> bool: var h: Host = hosts.get(name_of("wonder:" + n.get_meta("name"))); return h != null and h.solid != null and h.task < 0

# at から r 以内にかかった物を欠けさせる。技はこれを Force.chip から呼ぶ
func strike(at: Vector3, r: float, safe := Callable()) -> void: hit(at, r, safe)

func _process(dt: float) -> void:
	super(dt); _tick += 1
	if _tick % 30 == 0: ready_near(_eye(), NEAR)
