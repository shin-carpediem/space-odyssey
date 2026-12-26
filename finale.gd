class_name Finale extends Control
# 会心の映像。瞳 → 魔力の結晶 → 技の名、の3カットを流してから魔法を放つ。流れている間、世界は止まる。
const CUTS := [.95, 2.15, 2.9]   # 各カットの終わり(秒)
var g: Game
var font: Font
var _t := -1.0
var _spell: Magic.Spell
var _then: Callable
var _view := SubViewport.new()
var _shot := TextureRect.new()
var _over := ColorRect.new()
var _name := Control.new()
var _cam := Camera3D.new()
var _set: Node3D             # 今回の舞台
var _brush: FontFile = load("res://fonts/EBGaramond.woff2")   # 技の名。ラテン・ギリシャ文字がそろう書体

func playing() -> bool: return _t >= 0

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT); visible = false; mouse_filter = MOUSE_FILTER_IGNORE
	_brush.fallbacks = [load("res://fonts/NotoSansJP.woff2")]
	_view.own_world_3d = true; _view.render_target_update_mode = SubViewport.UPDATE_DISABLED; _view.msaa_3d = Viewport.MSAA_4X
	add_child(_view); _view.add_child(_cam); _cam.fov = 42
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR; env.background_color = Color(.008, .008, .03)
	env.glow_enabled = true; env.glow_intensity = .2; env.glow_bloom = .02; env.glow_hdr_threshold = 1.0; env.tonemap_mode = Environment.TONE_MAPPER_ACES if not Heavens.WEB else Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new(); we.environment = env; _view.add_child(we)
	_shot.texture = _view.get_texture(); _shot.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_over.material = ShaderMaterial.new(); _over.material.shader = load("res://shaders/cutin.gdshader")
	_name.draw.connect(_draw_name)
	for n in [_shot, _over, _name]: add_child(n); n.set_anchors_and_offsets_preset(PRESET_FULL_RECT); n.mouse_filter = MOUSE_FILTER_IGNORE

func play(s: Magic.Spell, then: Callable) -> void:
	_spell = s; _then = then; _t = 0.0; visible = true
	var px := size * get_tree().root.content_scale_factor * get_tree().root.get_stretch_transform().get_scale().y
	_view.size = Vector2i(px * minf(1, 1080 / maxf(px.y, 1))).max(Vector2i(64, 64))
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	get_viewport().disable_3d = true   # 見えない世界は描かない
	_build(); g.hud.c.visible = false
	g.sfx.play("cutin"); _show(0)

func skip() -> void:
	if _t > .25: _finish()

func _finish() -> void:
	_t = -1; visible = false; g.hud.c.visible = true
	get_viewport().disable_3d = false
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_set.queue_free(); _set = null
	g.hud.flash = 1.0
	_then.call()

func _show(shot: int) -> void: _over.material.set_shader_parameter("shot", shot)

func _process(dt: float) -> void:
	if not playing(): return
	var was := _t; _t += minf(dt, .05)
	if _t >= CUTS[2]: _finish(); return
	for i in 2: if was < CUTS[i] and _t >= CUTS[i]: _show(i + 1); g.sfx.play(["charge", "impact"][i])
	var i := 0 if _t < CUTS[0] else (1 if _t < CUTS[1] else 2)
	var from: float = 0.0 if i == 0 else CUTS[i - 1]; var k: float = (_t - from) / (CUTS[i] - from)
	var white := maxf(0, 1 - (_t - from) * 9) * (.75 if i else 0.0) + (smoothstep(.86, 1, k) if i == 2 else 0.0)
	for q in [["k", k], ["col", Shape.v3(_spell.col)], ["size", size], ["white", white * lerpf(.2, 1, Settings.flash)]]: _over.material.set_shader_parameter(q[0], q[1])
	# 結晶のまわりを低い位置から回り込み、最後は一気に寄る
	var a := lerpf(-.75, .35, 1 - pow(1 - k, 2)) if i < 2 else .12; var far := lerpf(5.6, 4.3, k) if i < 2 else lerpf(4.6, 3.4, 1 - pow(1 - k, 4))
	_cam.look_at_from_position(Vector3(sin(a) * far, lerpf(.45, .95, k) if i < 2 else .5, cos(a) * far), Vector3(.1, 1.55, 0))
	_cam.rotate_object_local(Vector3.BACK, .12 if i < 2 else -.2)
	_name.queue_redraw()

func _draw_name() -> void:
	if not playing() or _t < CUTS[1] - .02: return
	var k := (_t - CUTS[1]) / (CUTS[2] - CUTS[1]); var px := int(minf(size.y * .24, size.x * .82 / _spell.name.length()))
	var hit := 1 + 1.6 * pow(1 - minf(k * 6, 1), 3) + k * .05
	var w := _brush.get_string_size(_spell.name, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	_name.draw_set_transform(size / 2 + Vector2(0, size.y * .1), -.07, Vector2(hit, hit))
	for q in [[int(px * .20), Color(0, 0, 0, .9)], [int(px * .11), _spell.col.lerp(Color.WHITE, .1)], [int(px * .03), Color(.02, .02, .06)]]: _name.draw_string_outline(_brush, Vector2(-w / 2, px * .35), _spell.name, HORIZONTAL_ALIGNMENT_LEFT, -1, px, q[0], q[1])
	_name.draw_string(_brush, Vector2(-w / 2, px * .35), _spell.name, HORIZONTAL_ALIGNMENT_LEFT, -1, px)
	var sub := "会 心   威力 2 倍"; var sw := font.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x
	_name.draw_string_outline(font, Vector2(-sw / 2, px * .35 + 62), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 30, 10, Color.BLACK)
	_name.draw_string(font, Vector2(-sw / 2, px * .35 + 62), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 30, _spell.col.lerp(Color.WHITE, .6))
	_name.draw_set_transform(Vector2.ZERO)

# --- 舞台 --- 人はいない。魔力の結晶が陣の中心で輝く
func _build() -> void:
	if _set: _set.free()
	_set = Node3D.new(); _view.add_child(_set)
	var col := _spell.col; var mage := Node3D.new(); _set.add_child(mage)
	var hand := Vector3(0, 1.55, 0)
	var glass := StandardMaterial3D.new(); glass.albedo_color = col.darkened(.55); glass.roughness = .08; glass.metallic = .4; glass.emission_enabled = true; glass.emission = col; glass.emission_energy_multiplier = .5
	for q in [[0.0, .17, .17], [.17, 0.0, -.17]]:   # 上下の錐を合わせた八面の結晶
		var n := MeshInstance3D.new(); n.mesh = Shape.cyl(q[0], q[1], .34, 6); n.material_override = glass; n.position = hand + Vector3(0, q[2], 0); mage.add_child(n)
	var sun := DirectionalLight3D.new(); sun.light_energy = 1.4; sun.look_at_from_position(Vector3(2, 3, 4), Vector3.ZERO); _set.add_child(sun)
	Fx.flow(mage, func(k): mage.rotation.y = k * 5; mage.position.y = .06 * sin(k * 9), CUTS[2])
	match _spell.school:
		6:   # 光の刀
			var way := Vector3(.35, 1, -.12).normalized()
			Fx.put(Fx.ribbon(mage, PackedVector3Array([hand + way * .12, hand + way * .7, hand + way * 1.25 + Vector3(-.05, 0, 0)]), .055, col), "k", 1.0)
			for i in 3: Fx.slash(_set, Vector3(0, 1.4, -.6 - i * .5), Basis.from_euler(Vector3(1.3, 0, [.5, -.9, 2.2][i])), 2.0 + i * .5, col, 1.0 + i * .25, 0.0)
		7:   # 掌の光
			var at := hand + Vector3(.06, .2, .14); var o := Fx.orb(_set, at, col); var h := Fx.halo(_set, at, col * .12, .5)
			Fx.flow(o, func(k): o.scale = Vector3.ONE * (.04 + .1 * k + .008 * sin(k * 90)); h.scale = Vector3.ONE * (.5 + .7 * k), 2.6)
			for i in 3: Fx.script(_set, [[i * .8 + .01, func(): Fx.motes(_set, at, col, 60, -1.6, .9, 0, .035)]])
		_:   # 結晶をめぐる光の輪
			for i in 3: Fx.circle(mage, hand, Vector3(sin(i * 2.1), .4, cos(i * 2.1)), .5 + i * .16, col * .3, .5, 9, 3 + i)
	# 背後と足元の陣、立ちのぼる光
	for q in [[Vector3(0, 1.7, -1.9), Vector3(0, .05, 1), 2.7, .9, 8], [Vector3(0, 1.8, -3.4), Vector3(0, 0, 1), 5.2, 1.3, 6], [Vector3(0, .02, 0), Vector3.UP, 2.6, .8, 6], [Vector3(0, .02, 0), Vector3.UP, 5.0, 1.2, 5]]:
		Fx.circle(_set, q[0], q[1], q[2], col * (.28 if q[2] < 3 else .12), q[3], 9, q[4])
