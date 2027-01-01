class_name Crypt
# 石室の内張り。外の壁や屋根の内側に、もう一枚の石の面を張る。床、まっすぐな壁、一段ずつせり出して天井を閉じる石の輪、奥の石柱までを一枚の面にして、中だけの明かり (shaders/crypt.gdshaderinc) で照らす。
# 外の光・霞・雨の色はここには届かない。壁の当たりと床の高さは planet.gd のまま
const N := 40; const APO := 35.8; const FLOOR := 1.53; const EDGE := Planet.HALL + 10.5   # 石の床の続く所 (基壇の端まで)

static func line(ruin: Node3D) -> void:
	var H := Planet.HALL_H; var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); st.set_smooth_group(-1)
	var rings := [[0.0, FLOOR], [APO, FLOOR], [APO, 14.0]]   # [半径, 高さ]。内向きの面を、床の中心から天井の中心へつなぐ
	for i in 11: var t := (i + 1) / 11.0; var r := lerpf(APO, 4.5, pow(t, 1.25)); var y := lerpf(14, H - .1, pow(t, .8)); rings.append([r, rings[-1][1]]); rings.append([r, y])
	rings.append([0.0, H - .1])
	for i in rings.size() - 1:
		for k in N:
			var q := []
			for e in [[i, k], [i, k + 1], [i + 1, k + 1], [i + 1, k]]:
				var a: float = e[1] * TAU / N; var side := wrapf(a, -PI / 20, PI / 20)   # 外の壁と同じ 20 角。壁の面にぴったり沿う
				var g: float = rings[e[0]][0]; g = g / cos(side) if e[0] < 3 else g; q.append(Vector3(sin(a) * g, rings[e[0]][1], cos(a) * g))
			if i == 1 and absf(wrapf((k + .5) * TAU / N, -PI, PI)) < .16:   # 入口。上だけをふさぐ
				q[0].y = 13.0; q[1].y = 13.0
			for v in [0, 1, 2, 0, 2, 3]: st.add_vertex(q[v])
	st.generate_normals(); st.index()
	var mat := Shape.shader("crypt", {"ground": load("res://world/ground.png")}); var mesh := st.commit(); var mi := MeshInstance3D.new()
	mi.mesh = Shape.merge([[mesh, Transform3D(), mat], [Shape.box(5, 22, 5), Shape.at(11, 0, -26), mat]])
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.name = "crypt"; ruin.add_child(mi)

static var stuff := Stuff.new({"base": Vector3(.15, .14, .125), "cut": Vector3(.42, .39, .34), "hall": true, "borrow": 0.0, "square": true, "tone": .8, "tile": Vector2(3.1, 2.3)})
# 石室の座標の from から way の向きへ、床・天井・壁・奥の石柱に当たるまでの隔たり。入口からは外へ抜ける
static func reach(from: Vector3, way: Vector3, far: float) -> float:
	if absf(way.y) > 1e-4: var t := ((FLOOR if way.y < 0 else Planet.HALL_H - .1) - from.y) / way.y; var q := from + way * t; if t > 0 and q.x * q.x + q.z * q.z < EDGE * EDGE: far = minf(far, t)
	var a := way.x * way.x + way.z * way.z
	if a > 1e-6:
		var b := from.x * way.x + from.z * way.z; var c := from.x * from.x + from.z * from.z - APO * APO; var t := (-b + sqrt(maxf(b * b - a * c, 0))) / a; var q := from + way * t
		if c < 0 and not (q.z > 0 and absf(q.x) < Planet.GATE and q.y < 13): far = minf(far, t)
	var post: Variant = AABB(Vector3(-2.5, 0, -28.5), Vector3(5, 22, 5)).intersects_ray(from, way); if post != null: far = minf(far, from.distance_to(post))
	return far

# 中心から d 離れた所の、天井の高さ (石の輪の段のうち、低い方)
static func roof(d: float) -> float: return lerpf(14, Planet.HALL_H - .1, pow(floorf(pow(clampf(inverse_lerp(APO, 4.5, d), 0, 1), .8) * 11) / 11, .8))

# いちばん近い石室の明かりを、床・壁・番人・飛び散る土くれへ一度に伝える
const LINES := .75   # 番人が眠る石室の、光の筋の明るさ
static var lines := LINES; static var _at: Node3D
static func tell(ruin: Node3D, core := Vector4.ZERO, col := Vector3.ZERO, bright := lines) -> void:
	var cam := ruin.get_viewport().get_camera_3d()
	if cam and is_instance_valid(_at) and _at != ruin and _at.global_position.distance_to(cam.global_position) < ruin.global_position.distance_to(cam.global_position): return   # 小さな星では、隣の遺構の番人も起きている
	_at = ruin; lines = bright
	for v in [["crypt_to", Projection(ruin.global_transform.affine_inverse())], ["crypt_core", core], ["crypt_col", col], ["crypt_lines", lines]]: RenderingServer.global_shader_parameter_set(v[0], v[1])

# 石室から離れた。ほかの場所の土くれを、石室の中と取り違えない
static func leave() -> void:
	if _at == null: return
	_at = null; lines = LINES; RenderingServer.global_shader_parameter_set("crypt_to", Projection(Transform3D(Basis(), Vector3(1e6, 0, 0))))
