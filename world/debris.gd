class_name Debris
# 大きな物が欠けた瞬間に飛ぶ、割れた塊と土煙。塊は弧を描いて落ち、しばらく転がったまま残ってから、土に沈む。見た目だけで、当たりも記録もない
const MOST := 60             # 一度に見せる塊の数
const G := 16.0
const KINDS := 2             # 形の数。大きさ、向き、平たさがばらばらなので、少なくても同じ形には見えない。増やすと、描く回数がその分増える
static var alive := 0

# 同じ形と材質の塊は、一度に描く。一つずつ描くと、影も合わせて描く回数が二百回ほど増える
class Heap extends MultiMeshInstance3D:
	const NONE := Transform3D(Basis(Vector3.RIGHT * 1e-4, Vector3.UP * 1e-4, Vector3.BACK * 1e-4), Vector3.ZERO)
	var free := range(MOST)
	func _init(kind: int, ma: Material) -> void:
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = Cut.shard(kind, ma); mm.instance_count = MOST; mm.visible_instance_count = 0; multimesh = mm
		for i in MOST: mm.set_instance_transform(i, NONE)
		custom_aabb = AABB(Vector3.ONE * -1e5, Vector3.ONE * 2e5)   # 塊が動くたびに箱を測り直さない
	func take() -> int: var i: int = free.min(); free.erase(i); Debris.alive += 1; _fit(); return i
	func give(i: int) -> void: multimesh.set_instance_transform(i, NONE); free.append(i); Debris.alive -= 1; _fit()
	func _fit() -> void:   # 使っている番号までだけを描く
		var top := MOST
		while top > 0 and (top - 1) in free: top -= 1
		multimesh.visible_instance_count = top; visible = top > 0
	func _exit_tree() -> void: Debris.alive -= MOST - free.size()
static func _heap(to: Node3D, kind: int, ma: Material) -> Heap:
	var key := "塊%d_%d" % [kind, ma.get_instance_id()]; var had: Node = to.get_node_or_null(key)
	if had: return had
	var h := Heap.new(kind, ma); h.name = key; to.add_child(h); return h

# 塊の形を、当たる前に作っておく
static func warm() -> void: for i in KINDS: for q in [[false, false], [false, true], [true, false]]: Cut._chip(i, q[0], q[1])

# at から外 (out) へ、半径 r の欠けにふさわしい塊を飛ばす。ma は中身の材質、ground(向き) は地面の、星の中心からの距離
static func burst(to: Node3D, at: Vector3, out: Vector3, r: float, ma: Material, ground: Callable) -> void:
	var up := at.normalized(); var col := tint(ma); var way := (out + up * .35).normalized()
	Shape.spray(to, at + out * r * .3, col, clampi(int(14 + r * 3), 18, 80), 8 + r * 1.6, 1.8, way)
	if ma.has_meta("sand"):   # 砂は塊にならず、煙と、下へ流れる砂になる
		for i in 3: Shape.spray(to, at + out + (-up).slide(out) * r * i * .4, col, 40, 5 + r * .4, 2.4, (out - up * .6).normalized(), .6)
		return
	for i in mini(clampi(int(4 + r * .5), 4, 12), MOST - alive): _toss(to, at + Vector3(randfn(0, 1), randfn(0, 1), randfn(0, 1)) * r * .3 + out * r * .3, (way + Vector3(randf() - .5, randf() - .5, randf() - .5)) * randf_range(.5, 1.1) * (5 + r * .7), r * randf_range(.07, .24), ma, ground, i % 3 == 0)

static func tint(ma: Material) -> Color:
	var c = ma.get_shader_parameter("base") if ma is ShaderMaterial else null
	return (c as Color).lerp(Color(.45, .42, .38), .35) if c is Color else Color(.45, .42, .38)

static func _toss(to: Node3D, at: Vector3, v: Vector3, size: float, ma: Material, ground: Callable, dusty: bool) -> void:
	var n := _heap(to, randi() % KINDS, ma); var i := n.take(); var put := func(xf: Transform3D) -> void: n.multimesh.set_instance_transform(i, xf)
	var up := at.normalized(); var spin := Vector3(randfn(0, 1), randfn(0, 1), randfn(0, 1)).normalized(); var turn := randf_range(1.5, 5); var b := Basis.from_euler(Vector3(randf(), randf(), randf()) * TAU).scaled(Vector3(1, randf_range(.8, 1), randf_range(.8, 1)) * size)
	var path := func(s: float) -> Vector3: return at + v * s - up * G * s * s / 2
	var sec := .4; var rise := v.dot(up); var low: float = ground.call(up)   # 落ちる所の地面の高さを、落ちる時刻と交互に決めていく。調べるのが重いので、少ない回数で
	for k in 4: sec = clampf((rise + sqrt(maxf(rise * rise + 2 * G * (at.length() - low - size * .3), 0))) / G, .4, 9); low = ground.call((path.call(sec) as Vector3).normalized())   # 下の三分の一ほどは、土にめり込む
	var rest: Vector3 = path.call(sec); var side := up.cross(spin).normalized() * size * .7; var dip := rest.length() - size * .3 - low   # 斜面では、低い側に合わせて沈める
	for k in 4: dip = maxf(dip, rest.length() - size * .3 - ground.call((rest + side.rotated(up, k * PI / 2)).normalized()))
	dip = minf(dip, size * .5)
	put.call(Transform3D(b, at)); var lie := Basis(spin, turn * sec) * b; var t := n.create_tween()
	t.tween_method(func(q): put.call(Transform3D(Basis(spin, turn * q) * b, path.call(q) - up * dip * pow(q / sec, 4))), 0.0, sec, sec)
	t.tween_callback(func(): if dusty and size > .8: Shape.spray(to, rest - up * dip, tint(ma), 8, 4 + size, .9, up))
	t.tween_interval(randf_range(10, 16)); t.tween_method(func(k): put.call(Transform3D(lie, rest - up * dip - up * k * size * 1.6)), 0.0, 1.0, 2.5); t.tween_callback(n.give.bind(i))
