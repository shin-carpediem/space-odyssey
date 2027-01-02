class_name Beasts
# 大地から生まれた二種 (鉱脈蛇 lode.gd、泥甲獣 loam.gd) の、体の組み立て。攻め方も、それぞれのファイルにある (攻めるかどうかと間は assault.gd の表)。体は creatures/beasts.py が作る
const SKIN := {"lode": "ore", "loam": "mud"}   # 姿 -> 肌 (shaders)
static var _ground: Texture2D

static func body(k: String, at: Vector3, face: Vector3) -> Monsters.Foe:
	if k == Peel.KIND: return Peel.new(at, face)
	match Monsters.KINDS[k][1]:
		"lode": return Lode.new(k, at, face)
		"loam": return Loam.new(k, at, face)
		"titan": return Cairn.new(k, at, face)
	return Monsters.Foe.new(k, at, face)

static func skin(k: String, accent: Color) -> ShaderMaterial:
	var row: Array = Monsters.KINDS[k]
	return Shape.shader(SKIN[row[1]], {"skin": Color(row[2]), "accent": accent, "vein": Color(row[3]), "metres": row[4] * Monsters.GROW[k], "ground": ground()})

# 前ぶれの光を、足もとの土と割れ目が見える明るさにする。攻めの届く縁は明るいまま (omen.gdshader)
static func dim(stage: Node3D) -> void:
	for n in stage.get_children(): if n is MeshInstance3D and n.material_override is ShaderMaterial: Fx.put(n, "soft", .85)

static func ground() -> Texture2D:
	if not _ground: _ground = load("res://world/ground.png")
	return _ground

# その場所の [土, 岩, 地表] の色。地面の肌 (terrain.gdshader) と同じ理屈で、地球は場所の乾き具合で変える
const EARTHY := {Planet.Eco.SHORE: "a89468", Planet.Eco.WETLAND: "5d4c38", Planet.Eco.GRASS: "8a6c4a", Planet.Eco.EDGE: "745a3f", Planet.Eco.FOREST: "594433", Planet.Eco.DRY: "bd9a6b", Planet.Eco.ALPINE: "83786a", Planet.Eco.SNOW: "8b8a8c"}
static func soils(p: Planet, dir: Vector3) -> Array[Color]:
	var c: Array = p.body.cols
	if not p.body.map: return [Color(c[1]).lerp(c[0], .4), Color(c[3]).lightened(.12), Color(c[1])]
	var eco := p.ecotope(dir); return [Color(EARTHY.get(eco, "8a6c4a")), Color(c[3]).lightened(.08), Color(EARTHY[eco]) if eco in [Planet.Eco.DRY, Planet.Eco.SHORE] else Color("d8dde4") if eco == Planet.Eco.SNOW else Color("5c6636")]

static func dye(m: ShaderMaterial, p: Planet, dir: Vector3, form := "") -> void:
	var c := soils(p, dir); var own: Dictionary = Haunts.FORMS.get(form, {})
	if own.has("soil"): c[0] = Color(own.soil)
	if own.has("stone"): c[1] = Color(own.stone)
	m.set_shader_parameter("grassy", 1.0 if p.body.map and p.ecotope(dir) not in [Planet.Eco.DRY, Planet.Eco.SHORE, Planet.Eco.SNOW] else 0.0)
	for q in [["soil", c[0]], ["stone", c[1]], ["turf", c[2]]]: m.set_shader_parameter(q[0], q[1])
