class_name Debris
# 大きな物が欠けた瞬間に飛ぶ、割れた塊と土煙。塊は弧を描いて落ち、しばらく転がったまま残ってから、土に沈む。見た目だけで、当たりも記録もない
const MOST := 60             # 一度に見せる塊の数
const G := 16.0
static var alive := 0

# at から外 (out) へ、半径 r の欠けにふさわしい塊を飛ばす。ma は中身の材質、ground(向き) は地面の、星の中心からの距離
static func burst(to: Node3D, at: Vector3, out: Vector3, r: float, ma: Material, ground: Callable) -> void:
	var up := at.normalized(); var col := tint(ma); var way := (out + up * .35).normalized()
	Shape.spray(to, at + out * r * .3, col, clampi(int(14 + r * 3), 18, 80), 8 + r * 1.6, 1.8, way)
	if ma.has_meta("sand"):   # 砂は塊にならず、煙と、下へ流れる砂になる
		for i in 3: Shape.spray(to, at + out + (-up).slide(out) * r * i * .4, col, 40, 5 + r * .4, 2.4, (out - up * .6).normalized(), .6)
		return
	for i in mini(clampi(int(4 + r * .5), 4, 12), MOST - alive): _toss(to, at + Vector3(randfn(0, 1), randfn(0, 1), randfn(0, 1)) * r * .3 + out * r * .3, (way + Vector3(randf() - .5, randf() - .5, randf() - .5)) * randf_range(.5, 1.1) * (5 + r * .7), r * randf_range(.07, .24), ma, ground)

static func tint(ma: Material) -> Color:
	var c = ma.get_shader_parameter("base") if ma is ShaderMaterial else null
	return (c as Color).lerp(Color(.45, .42, .38), .35) if c is Color else Color(.45, .42, .38)

static func _toss(to: Node3D, at: Vector3, v: Vector3, size: float, ma: Material, ground: Callable) -> void:
	var n := MeshInstance3D.new(); var kind := randi() % 5; n.mesh = Fx._keep("shard%d:%d" % [kind, ma.get_instance_id()], func(): return Cut.shard(kind, ma)); to.add_child(n)
	alive += 1; n.tree_exiting.connect(func(): alive -= 1)
	var up := at.normalized(); var spin := Vector3(randfn(0, 1), randfn(0, 1), randfn(0, 1)).normalized(); var turn := randf_range(1.5, 5); var b := Basis.from_euler(Vector3(randf(), randf(), randf()) * TAU).scaled(Vector3(1, randf_range(.8, 1), randf_range(.8, 1)) * size)
	var path := func(s: float) -> Vector3: return at + v * s - up * G * s * s / 2
	var over := func(s: float) -> float: var p: Vector3 = path.call(s); return p.length() - ground.call(p.normalized()) - size * .3   # 下の三分の一ほどは、土にめり込む
	var sec := .4
	while sec < 9 and over.call(sec) > 0: sec += .2
	var air := sec - .2
	for i in 6: var h := (air + sec) / 2; if over.call(h) > 0: air = h
	else: sec = h
	var rest: Vector3 = path.call(sec); var side := up.cross(spin).normalized() * size * .7; var dip := 0.0   # 斜面では、低い側に合わせて沈める
	for i in 4: dip = maxf(dip, rest.length() - size * .3 - ground.call((rest + side.rotated(up, i * PI / 2)).normalized()))
	dip = minf(dip, size * .5)
	n.transform = Transform3D(b, at); var t := n.create_tween()
	t.tween_method(func(s): n.transform = Transform3D(Basis(spin, turn * s) * b, path.call(s) - up * dip * pow(s / sec, 4)), 0.0, sec, sec)
	t.tween_callback(func(): if size > .8: Shape.spray(to, n.position, tint(ma), 8, 4 + size, .9, up))
	t.tween_interval(randf_range(10, 16)); t.tween_method(func(k): n.position = path.call(sec) - up * dip - up * k * size * 1.6, 0.0, 1.0, 2.5); t.tween_callback(n.queue_free)
