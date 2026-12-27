class_name Debris extends Node3D
# 砕けた惑星。spread(0) でほぼ球に集まり、spread(1) で散らばる。
const N := 170
var R: float
var _rocks := MultiMesh.new()
var _magma := MultiMesh.new()
var _bits := []              # [向き, 元の距離, 散った距離, 大きさ, 回転軸, 回転量]
var _core := MeshInstance3D.new()

func _init(b: Body) -> void:
	R = b.R
	var r := RandomNumberGenerator.new()
	r.seed = b.seed + 5
	for i in N:
		var dir := Vector3(r.randfn(), r.randfn(), r.randfn()).normalized()
		var a := R * pow(r.randf(), .45) * .85
		_bits.append([dir, a, a * .5 + R * r.randf_range(.35, 2.1), R * r.randf_range(.03, .17) * (1.0 if i % 4 else 1.7), Vector3(r.randfn(), r.randfn(), r.randfn()).normalized(), r.randf_range(2, 9)])
	var magma := Themes.mat(Color(1, .32, .06), 2.2)
	var ball := Shape.ball(1, 2, 16); ball.material = magma
	for m in [[_rocks, Flora.rock(b.cols[-1] if b.type == "gas" else b.cols[3].lerp(b.cols[1], .35), b.seed)], [_magma, ball]]:
		m[0].transform_format = MultiMesh.TRANSFORM_3D
		m[0].mesh = m[1]; m[0].instance_count = N
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = m[0]; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
	_core.mesh = ball; _core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_core)
	spread(1)

func spread(k: float) -> void:
	for i in N:
		var b: Array = _bits[i]
		var xf := Transform3D(Basis(b[4], b[5] * k).scaled(Vector3.ONE * b[3]), b[0] * lerpf(b[1], b[2], k))
		_rocks.set_instance_transform(i, xf)
		# 裏側にのぞく溶岩。冷えて縮む
		_magma.set_instance_transform(i, xf.translated_local(Vector3(-.3, -.15, -.2)).scaled_local(Vector3.ONE * lerpf(1.1, .62, k)))
	_core.scale = Vector3.ONE * R * lerpf(.8, .16, k)
