class_name Beasts
# 大地から生まれた二種 (鉱脈蛇 lode.gd、泥甲獣 loam.gd) の、体の組み立てと支度。攻め方も、それぞれのファイルにある (攻めるかどうかと間は assault.gd の表)。体は creatures/beasts.py が作る
const SKIN := {"lode": "ore", "loam": "mud"}   # 姿 -> 肌 (shaders)
static var _ground: Texture2D

static func body(k: String, at: Vector3, face: Vector3) -> Monsters.Foe:
	match Monsters.KINDS[k][1]:
		"lode": return Lode.new(k, at, face)
		"loam": return Loam.new(k, at, face)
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

# 初めて現れる瞬間に止まらないよう、体は裏で読み、読めたら見えない大きさで少しだけ描いておく (Fx.glimpse)。始まりの空と船の支度 (world/ahead.gd) の後に、落ち着いたコマに一つずつ進める
static func warm(cam: Node3D) -> void:
	for m in SKIN: ResourceLoader.load_threaded_request("res://creatures/%s.glb" % m)
	var tree := cam.get_tree(); var pace := Fx.Pace.new(); var turn := func() -> bool:   # 次の番まで待つ。やめる時は false
		while is_instance_valid(cam) and (Ahead.busy or Crash.rush or not pace.ready(tree.root.get_process_delta_time())): await tree.process_frame
		return is_instance_valid(cam)
	for k in Monsters.KINDS.keys().filter(func(q): return SKIN.has(Monsters.KINDS[q][1])):
		var path := "res://creatures/%s.glb" % Monsters.KINDS[k][1]
		while ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS: await tree.process_frame
		if not await turn.call(): return
		var root := Fx.glimpse(cam, true); root.name = "warm_beasts"; var m := skin(k, Color(Monsters.ACCENT.get(Monsters.KINDS[k][1], Monsters.KINDS[k][2])))
		for shade in [GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY]:   # 肌、影、体の順に、一コマに一つずつ。まとめると、遅い端末で長く止まる
			var plate := MeshInstance3D.new(); plate.mesh = Fx._keep("quad", func(): return QuadMesh.new()); plate.material_override = m; plate.cast_shadow = shade; plate.scale = Vector3.ONE * 1e-5; root.add_child(plate); Fx._hide_soon(root)
			if not await turn.call(): return
		var n := Monsters.sculpt(k); n.scale = Vector3.ONE * 1e-5; root.add_child(n); Fx._hide_soon(root)
	if not await turn.call(): return
	var bits := Fx.glimpse(cam, true); var c := Clods.new([[Transform3D(Basis.from_scale(Vector3.ONE * 1e-5), Vector3.ZERO), 0.0]]); c.open(1); bits.add_child(c)
	if not await turn.call(): return
	bits.add_child(Clods.plume(1e-5)); Fx._hide_soon(bits)
	for q in [["drop", Clods._drop, "muck"], ["speck", Clods._speck, "muck"], ["crumb", Clods._crumb, "clod"]]:   # 飛ぶ泥と土くれ。使う時と同じく、まとめて描く形で支度する。一つの物として描いても、描き方は別に作られる
		if not await turn.call(): return
		Fx._hide_soon(bits); var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = Fx._keep(q[0], q[1]); mm.instance_count = 1; mm.set_instance_transform(0, Transform3D(Basis.from_scale(Vector3.ONE * 1e-5), Vector3.ZERO))
		var chip := MultiMeshInstance3D.new(); chip.multimesh = mm; chip.material_override = Shape.shader(q[2], {"ground": ground(), "fly": true} if q[2] == "clod" else {"ground": ground()}); chip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; bits.add_child(chip)
