class_name Haunts
# どこに何が現れるか。場所を足すのも変えるのも PLACES の一行で済む。出る数と間と、規格外の山嶽の割合は monsters.gd のまま
# 場所: [ここでしか会えない土地の姿, ほかに出る種類や姿…]。懸層岩はどの場所にも、今までと同じ割合で出る。遺構の番人は ward.gd
const PLACES := {
	"森": ["苔巨神", "泥甲獣"], "草原": ["草根獣", "巨神"], "砂漠と乾いた谷": ["白土獣", "鉱脈蛇"], "雪山と岩山": ["霜鉱蛇", "巨神"], "岸と湿った所": ["葦泥獣", "巨神"], "街の近く": ["赤鉄蛇", "泥甲獣"],
	"水星": ["鋼輪蛇", "創星輪"], "金星": ["真鍮獣", "冥星鎌"], "月": ["月塵獣", "虚星渦"], "火星": ["赤砂蛇", "創星輪"], "エウロパ": ["水晶蛇", "氷星嵐"], "ガニメデ": ["白亜神", "冥星鎌"], "チタニア": ["糖殻獣", "創星輪"], "トリトン": ["黒硝蛇", "虚星渦"],
	"ミララン V": ["砂岩鎌", "鉱脈蛇"], "リゲタイル V": ["氷殻獣", "氷星嵐"], "シリディア I": ["晶星渦", "氷星嵐"], "ケルノス II": ["熔岩蛇", "冥星鎌"], "ケルノス III": ["緑星輪", "虚星渦"]}
const ELSEWHERE := ["冥星鎌", "氷星嵐", "創星輪", "虚星渦"]   # 表に無い星
const ONLY := .5                # 懸層岩を除いた出番のうち、ここだけの姿の分
const OUTSKIRTS := 400.0        # 街の縁から、ここまでが「街の近く」

# 土地の姿。of: もとの種類 (体も、動きも、攻めも、強さも同じ)。skin・accent・vein・soil・stone: 肌の色。fall: 動いた時に落ちるものの色。bits: 体に付くもの (bits.gd)。look: 肌のほかの値
const FORMS := {
	"苔巨神": {"of": "巨神", "skin": "2e3324", "accent": "5a4a34", "vein": "c8e070", "fall": "4a6a2c", "look": {"coat": 14, "veins": 0.0}, "bits": [["moss", 260, .17, "any", "hang", "1e2c14", "5c7434", {"sway": .015}], ["leaf", 45, .15, "up", "up", "2c4a1c", "6a9a3a", {"sway": .01}]]},
	"草根獣": {"of": "泥甲獣", "skin": "1c1712", "soil": "4a3626", "vein": "ffd070", "fall": "3a2a1c", "bits": [["tuft", 110, .30, "up", "up", "33271a", "8f8c48", {"sway": .03}], ["strand", 60, .30, "low", "hang", "4a3a26", "8a7450", {"sway": .02}]]},
	"白土獣": {"of": "泥甲獣", "look": {"muck": 0.25}, "skin": "5a4632", "soil": "e0d2b4", "stone": "c89a68", "vein": "ff9a40", "fall": "d8b888", "bits": [["slab", 46, .34, "up", "out", "a8784c", "e6c898", {}]]},
	"霜鉱蛇": {"of": "鉱脈蛇", "skin": "3c5a78", "accent": "b8d4e4", "vein": "7ad0ff", "soil": "dfe8f0", "fall": "eef4fa", "bits": [["icicle", 90, .42, "low", "hang", "dcecf6", "9accec", {"gloss": .9, "glow": .05}], ["lump", 80, .42, "up", "up", "e8f0f6", "ffffff", {}]]},
	"葦泥獣": {"of": "泥甲獣", "skin": "14140f", "soil": "3e3a26", "stone": "4a5048", "vein": "b0ff90", "fall": "3a3422", "look": {"wet": .75}, "bits": [["reed", 60, .46, "up", "up", "4c5a24", "8a6238", {"sway": .04}], ["strand", 70, .36, "low", "hang", "1e3014", "4a6a24", {"gloss": .5, "sway": .02}]]},
	"赤鉄蛇": {"of": "鉱脈蛇", "skin": "4a2a22", "accent": "a83c1c", "vein": "ff8a3a", "fall": "8a3a1c", "look": {"shine": .45}, "bits": [["knob", 70, .80, "any", "out", "1e0f0c", "5c2418", {"gloss": .6, "metal": .5}]]},
	"鋼輪蛇": {"of": "鉱脈蛇", "skin": "8a929c", "accent": "b8bec6", "vein": "ff7a20", "soil": "2a2c30", "fall": "c0c4cc", "look": {"shine": 2.0}, "bits": [["gear", 76, .95, "any", "out", "4a4e56", "d0d4da", {"gloss": .8, "metal": .9}]]},
	"真鍮獣": {"of": "泥甲獣", "look": {"muck": 0.35}, "skin": "3a2414", "soil": "a87a34", "stone": "8a5a24", "vein": "ffc060", "fall": "c8a058", "bits": [["pipe", 34, .34, "up", "lay", "6a4418", "e0b050", {"gloss": .7, "metal": .8}], ["gear", 16, .30, "low", "lay", "5a3a18", "d09a3c", {"gloss": .6, "metal": .8}]]},
	"月塵獣": {"of": "泥甲獣", "look": {"muck": 0.00}, "skin": "2c2c30", "soil": "8e8e92", "stone": "a4a4a8", "vein": "d8ecff", "fall": "9a9a9e", "bits": [["lump", 60, .36, "up", "out", "7a7a7e", "b4b4b8", {}], ["bead", 50, .16, "up", "out", "203038", "a8f0ff", {"gloss": 1.0, "glow": .8}]]},
	"赤砂蛇": {"of": "鉱脈蛇", "skin": "8a4a2c", "accent": "c8683a", "vein": "ffd090", "soil": "b8582c", "fall": "c8683a", "look": {"shine": .2}, "bits": [["slab", 130, .80, "any", "back", "7a3418", "d8804c", {}]]},
	"水晶蛇": {"of": "鉱脈蛇", "skin": "6a78b8", "accent": "c8c0ff", "vein": "b0a0ff", "soil": "8a90c0", "fall": "d0ccff", "look": {"shine": 1.6}, "bits": [["shard", 150, .85, "any", "back", "5a5ab0", "e0d8ff", {"gloss": 1.0, "glow": .35}]]},
	"白亜神": {"of": "巨神", "skin": "d8d0c0", "accent": "c89a34", "vein": "ffd870", "fall": "e8e0d0", "look": {"coat": 15, "veins": 0.0}, "bits": [["slab", 60, .11, "up", "out", "c8b078", "f4e4b8", {"gloss": .3}], ["slab", 50, .15, "any", "out", "b8b0a0", "f0e8dc", {"gloss": .3}]]},
	"糖殻獣": {"of": "泥甲獣", "look": {"muck": 0.80}, "skin": "4a2616", "soil": "f4dce0", "stone": "f8f0e4", "vein": "ff70b0", "fall": "ffe4ec", "bits": [["bead", 90, .34, "up", "out", "ff5a90", "ffd04a", {"gloss": .9}], ["icicle", 70, .34, "low", "hang", "fff4f0", "ffc0d8", {"gloss": .8}], ["lump", 30, .40, "up", "up", "ffffff", "fff0f4", {"gloss": .4}]]},
	"黒硝蛇": {"of": "鉱脈蛇", "skin": "0c0c16", "accent": "2a1040", "vein": "ff30c0", "soil": "14141e", "fall": "c040ff", "look": {"shine": 2.0}, "bits": [["slab", 90, .70, "any", "back", "08080e", "20f0ff", {"gloss": 1.0, "glow": .7}], ["shard", 50, .55, "up", "back", "100818", "ff30c0", {"gloss": 1.0, "glow": 1.0}]]},
	"砂岩鎌": {"of": "冥星鎌", "skin": "a87a4c", "accent": "e0b880", "vein": "ffb040", "fall": "e0c090", "bits": [["slab", 60, .20, "any", "out", "8a5a30", "e8c490", {}], ["lump", 40, .16, "any", "out", "b88a58", "e8cca0", {}]]},
	"氷殻獣": {"of": "泥甲獣", "look": {"muck": 0.30}, "skin": "2a4a6a", "soil": "c0dcee", "stone": "a0c8e0", "vein": "70e0ff", "fall": "e8f4fc", "bits": [["icicle", 90, .44, "low", "hang", "d8ecf8", "80c4ec", {"gloss": 1.0, "glow": .12}], ["shard", 80, .26, "up", "back", "80b0d8", "e8f8ff", {"gloss": 1.0, "glow": .2}]]},
	"晶星渦": {"of": "虚星渦", "skin": "4a3a8a", "accent": "b0a0ff", "vein": "e0b0ff", "fall": "d8c8ff", "bits": [["shard", 100, .24, "any", "out", "5040a0", "f0d8ff", {"gloss": 1.0, "glow": .6}]]},
	"熔岩蛇": {"of": "鉱脈蛇", "skin": "1c1412", "accent": "3a1408", "vein": "ff5a10", "soil": "241814", "fall": "ff7a20", "look": {"shine": .3}, "bits": [["slab", 110, .75, "any", "out", "ff4a08", "1a1210", {"glow": .0}], ["bead", 70, .40, "any", "out", "ff3000", "ffb030", {"glow": 1.6}]]},
	"緑星輪": {"of": "創星輪", "skin": "2c5a34", "accent": "a0d060", "vein": "e0ff80", "fall": "70b040", "bits": [["leaf", 80, .26, "any", "out", "1c4a24", "9ade58", {"sway": .02}], ["strand", 50, .34, "low", "hang", "244a20", "ffa0d0", {"sway": .04, "glow": .15}]]}}

static func place(p: Planet, dir: Vector3) -> String:
	if not p.body.map: return p.body.name
	if p.in_city(dir, OUTSKIRTS): return "街の近く"
	match p.ecotope(dir):
		Planet.Eco.FOREST, Planet.Eco.EDGE: return "森"
		Planet.Eco.DRY: return "砂漠と乾いた谷"
		Planet.Eco.ALPINE, Planet.Eco.SNOW: return "雪山と岩山"
		Planet.Eco.SHORE, Planet.Eco.WETLAND, Planet.Eco.WATER: return "岸と湿った所"
	return "草原"

# その場所に次に現れるもの (種類か、土地の姿の名)
static func pick(p: Planet, dir: Vector3) -> String:
	if randf() < 1 / 6.0: return "懸層岩"
	var row: Array = PLACES.get(place(p, dir), ELSEWHERE); if row == ELSEWHERE: return row.pick_random()
	return row[0] if randf() < ONLY else row.slice(1).pick_random()
static func here(p: Planet, dir: Vector3, k: String) -> bool: return k == "懸層岩" or k in PLACES.get(place(p, dir), ELSEWHERE)
static func kind_of(k: String) -> String: return FORMS[k].of if FORMS.has(k) else k   # もとの種類

# 体 f を、土地の姿 k にする
static func dress(f: Monsters.Foe, k: String) -> void:
	if not FORMS.has(k): return
	var form: Dictionary = FORMS[k]; f.form = k; var body: MeshInstance3D = f.find_children("*", "MeshInstance3D", true, false)[0]; body.set_surface_override_material(0, skin(k, body.get_surface_override_material(0)))
	if form.has("vein") and body.mesh.get_surface_count() > 1 and f.row[1] not in Monsters.ASTRAL: body.set_surface_override_material(1, _eye(k, Color(form.vein)))
	Bits.dress(f, k, form.bits)
static var _skins := {}; static var _eyes := {}
static func _eye(k: String, c: Color) -> Material:
	if not _eyes.has(k): _eyes[k] = Monsters.visor(c) if kind_of(k) == Monsters.BOSS else Themes.mat(c.darkened(.45), .5)
	return _eyes[k]
static func skin(k: String, from: ShaderMaterial) -> ShaderMaterial:
	if not _skins.has(k):
		var m: ShaderMaterial = from.duplicate(); var form: Dictionary = FORMS[k]; _skins[k] = m
		for q in ["skin", "accent", "vein"]: if form.has(q): m.set_shader_parameter(q, Color(form[q]))
		for q in form.get("look", {}): m.set_shader_parameter(q, form.look[q])
	return _skins[k]
# 動いた時に落ちるものの色。土地の姿でなければ、いる所の土
static func fall(f: Monsters.Foe, other: Color) -> Color:
	if f.form == "": return other
	var c := Color(FORMS[f.form].fall); c.v = minf(c.v, .74); return c   # これより明るい粒は、火花として光ってしまう (Shape.spray)

# 次に現れるものの体と描き方を、出番の少し前に、見えない大きさで描いておく
static func ready(k: String, cam: Node3D) -> void:
	var root: Node3D = cam.get_node_or_null("warm_haunt")
	if not root: root = Fx.glimpse(cam); root.name = "warm_haunt"
	else: for n in root.get_children(): n.free()
	if not root.visible: Fx._hide_soon(root)
	var f := Beasts.body(kind_of(k), Vector3.UP, Vector3.FORWARD); dress(f, k); f.scale = Vector3.ONE * 1e-5; root.add_child(f)
