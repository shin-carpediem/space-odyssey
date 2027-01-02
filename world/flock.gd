class_name Flock extends MeshInstance3D
# 自然遺産の上を舞いつづける鳥の大群。丘と木立の向こうにある、低い名所のありかを、遠くの空に見せる。形は動かず、飛ぶ道は描き方の側 (flock.gdshader)。
# 出ているのは、全体の半分ほどの時間。見ている人の向こうから星の丸みに沿って渡ってきて、名所の上でしばらく舞い、また向こうへ去る。現すのも消すのも、見えない所でだけ
const OVER := ["パムッカレ", "ジャイアンツ・コーズウェー", "グレートバリアリーフ"]   # 低くて、遠くからは見えない名所だけ。増やすと、見分ける目印にならない
const MANY := 6000
static var _mesh: ArrayMesh   # どの名所でも同じ形
static var _all: Array[Flock] = []; static var _step := 0; static var _wait := 0.0; static var _pace := Fx.Pace.new()   # 置いた群れ / 支度がどこまで進んだか / 次までの秒
const ASK := 4.0             # 裏に頼んでから、受け取るまでの秒。組み立ては 1 秒ほどで終わる

static func dress(n: Node3D) -> void:
	if not _mesh:
		var rng := RandomNumberGenerator.new(); rng.seed = 7; var v := PackedVector3Array(); var uv := PackedVector2Array(); var bird := PackedVector2Array([Vector2(0, .42), Vector2(-1, -.12), Vector2(0, -.38), Vector2(0, .42), Vector2(0, -.38), Vector2(1, -.12)])
		for i in MANY:
			var q := Vector3((i + .5) / MANY, sqrt(rng.randf()), rng.randf() * TAU); uv.append_array(bird)
			for c in 6: v.append(q)
		var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_TEX_UV] = uv
		_mesh = ArrayMesh.new(); _mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); _mesh.surface_set_material(0, Shape.shader("flock", {}))
	var f := Flock.new(); f.name = "Flock"; f.mesh = _mesh; f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; f.custom_aabb = AABB(Vector3(-480, 0, -480), Vector3(960, 780, 960)); f.visibility_range_end = 4400; f.visible = false; n.add_child(f); _all.append(f)

# 描き方の支度。組み立てに 1 秒ほどかかり、初めて見えた時に画面が止まる。先に裏で組み立てさせ (prewarm.gd の marked)、見えない大きさで一度描いてから、群れを飛ばす
static func prepare(at: Node) -> void:
	if _step > 2:
		var cam := at.get_viewport().get_camera_3d(); var me: Vector3 = at.to_local(cam.global_position) if cam else Vector3.ZERO
		for f in _all: if cam and is_instance_valid(f) and f.get_parent().get_parent() == at: f.fly(me, minf(at.get_process_delta_time(), .1))
		return
	_wait -= minf(at.get_process_delta_time(), .1)
	if _wait > 0 or not _pace.ready(at.get_process_delta_time()): return
	if _step == 0 and not Prewarm.able(): _step = 1   # 裏で組み立てられないブラウザ
	if _step < 2:
		var n := MeshInstance3D.new(); n.mesh = _mesh; n.scale = Vector3.ONE * 1e-5; n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; n.custom_aabb = AABB(-Vector3.ONE, Vector3.ONE * 2)
		if _step == 0: n.material_override = Prewarm.marked(_mesh.surface_get_material(0)); _wait = ASK
		Fx.glimpse(at.get_viewport().get_camera_3d()).add_child(n)
	_step += 1

enum {GONE, COME, STAY, LEAVE}
var act := GONE; var _left := randf_range(5, 40); var _seen := 0.0   # いまの番 / 次の番までの秒 / 今回、出ている秒
var _far := 0.0; var _axis := Vector3.RIGHT                           # 名所からの道のり / 渡る向きの回転軸

# me: 見ている所 (星の中から見た位置)
func fly(me: Vector3, dt: float) -> void:
	_left -= dt; if visible: _seen += dt
	var go := minf(60, 4 + _far * .06) * dt   # 名所のそばでは、ゆっくり向きを変えるように速さが乗る
	match act:
		STAY: if _left < 0: act = LEAVE; _aim(me)
		LEAVE:
			_far += go
			if unseen(me): act = GONE; visible = false; _left = _seen * randf_range(.7, 1)   # いた時間と同じくらい、いない
		GONE:
			if _left < 0:
				_aim(me); _far = 0; _place(); while not unseen(me) and _far < 9000: _far += 100; _place()
				act = COME; visible = true; _seen = 0
		COME: _far = maxf(_far - go, 0); if _far == 0: act = STAY; _left = randf_range(120, 200)
	_place()

# 見ている人から、名所の向こうへ
func _aim(me: Vector3) -> void:
	var up: Vector3 = get_parent().position.normalized(); var way := (up - me.normalized()).slide(up); if way.length() < .01: way = up.cross(Vector3(randf(), randf(), .5))
	_axis = up.cross(way).normalized()

func _place() -> void:
	var home: Transform3D = get_parent().transform; transform = home.affine_inverse() * Transform3D(Basis(_axis, _far / home.origin.length())) * home

# 群れのどこも見えないか。羽が見えなくなる隔たり (flock.gdshader の 3800) より遠いか、地平の下。480 と 700 は群れの広さと高さ
func unseen(me: Vector3) -> bool:
	var home: Transform3D = get_parent().transform; var at := (home * transform).origin; var r := at.length()
	return at.distance_to(me) > 4300 or at.angle_to(me) > acos(minf(r / me.length(), 1)) + acos(r / (r + 700)) + 480 / r
