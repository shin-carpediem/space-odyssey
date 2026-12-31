class_name Debris
# 大きな物が欠けた瞬間に飛ぶ、割れた塊と土煙。塊は弧を描いて落ち、しばらく転がったまま残ってから、土に沈む。見た目だけで、当たりも記録もない
const MOST := 60             # 一度に見せる塊の数
const SPRAYS := 3            # 木や小さな岩がまとめて壊れた時に、粒を飛ばす数。粒は一つずつ毎コマ送り直すので、多いと重い。残りは塊だけを飛ばす
const G := 16.0

static func alive(to: Node3D) -> int:
	var n := 0
	for c in to.get_children(): if c is Heap: n += (c as Heap).used()
	return n
static func _heap(to: Node3D, ma: Material) -> Heap:   # 形は一つ。大きさ、向き、平たさがばらばらなので、同じ形には見えない。増やすと、材質ごとに描く回数が増える
	var key := "塊%d" % ma.get_instance_id(); var had: Node = to.get_node_or_null(key)
	if had: return had
	var h := Heap.new(Cut.shard(0, ma), MOST); h.name = key; h.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; to.add_child(h); return h

# 塊の形を、当たる前に作っておく
static func warm() -> void: for q in [[false, false], [false, true], [true, false]]: Cut._chip(0, q[0], q[1])

# at から外 (out) へ、半径 r の欠けにふさわしい塊を飛ばす。ma は中身の材質、ground(向き) は地面の、星の中心からの距離
static func burst(to: Node3D, at: Vector3, out: Vector3, r: float, ma: Material, ground: Callable) -> void:
	var up := at.normalized(); var col := tint(ma); var way := (out + up * .35).normalized()
	if r > 2 or to.get_children().filter(func(n): return n is CPUParticles3D).size() < SPRAYS: Shape.spray(to, at + out * r * .3, col, clampi(int(14 + r * 3), 18, 80), 8 + r * 1.6, 1.8, way)
	if ma.has_meta("sand"):   # 砂は塊にならず、煙と、下へ流れる砂になる
		var down := (-up).slide(out).normalized(); var t := to.create_tween()   # 欠けたふちから斜面を、二秒ほどかけて崩れ落ちていく
		for i in 8: t.tween_callback(func(): Shape.spray(to, at + out + down * r * (i * .25 - .4), col, 26, 4 + r * .3, 1.4, (down + out * .35).normalized(), .5)).set_delay(.25 if i else 0.0)
		return
	for i in mini(clampi(int(4 + r * .5), 4, 12), MOST - alive(to)): _toss(to, at + Vector3(randfn(0, 1), randfn(0, 1), randfn(0, 1)) * r * .3 + out * r * .3, (way + Vector3(randf() - .5, randf() - .5, randf() - .5)) * randf_range(.5, 1.1) * (5 + r * .7), r * randf_range(.07, .24), ma, ground, i % 3 == 0)

static func tint(ma: Material) -> Color:
	var c = ma.get_shader_parameter("base") if ma is ShaderMaterial else null
	return (c as Color).lerp(Color(.45, .42, .38), .35) if c is Color else Color(.45, .42, .38)

static func _toss(to: Node3D, at: Vector3, v: Vector3, size: float, ma: Material, ground: Callable, dusty: bool) -> void:
	var up := at.normalized(); var spin := Vector3(randfn(0, 1), randfn(0, 1), randfn(0, 1)).normalized(); var turn := randf_range(1.5, 5); var b := Basis.from_euler(Vector3(randf(), randf(), randf()) * TAU).scaled(Vector3(1, randf_range(.6, 1), randf_range(.7, 1)) * size)
	var path := func(s: float) -> Vector3: return at + v * s - up * G * s * s / 2
	var sec := .4; var rise := v.dot(up); var low: float = ground.call(up)   # 落ちる所の地面の高さを、落ちる時刻と交互に決めていく。調べるのが重いので、少ない回数で
	for k in 4: sec = clampf((rise + sqrt(maxf(rise * rise + 2 * G * (at.length() - low - size * .3), 0))) / G, .4, 9); low = ground.call((path.call(sec) as Vector3).normalized())   # 下の三分の一ほどは、土にめり込む
	var rest: Vector3 = path.call(sec); var side := up.cross(spin).normalized() * size * .7; var dip := rest.length() - size * .3 - low   # 斜面では、低い側に合わせて沈める
	for k in 4: dip = maxf(dip, rest.length() - size * .3 - ground.call((rest + side.rotated(up, k * PI / 2)).normalized()))
	dip = minf(dip, size * .5)
	var top := maxf(rise, 0) / G; var n := _heap(to, ma); var i := n.take(AABB(at, Vector3.ZERO).expand(path.call(top)).expand(rest).grow(size * 2 + 1)); n.put(i, Transform3D(b, at))
	if size > 1.2: n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON   # 山の岩くずは、影がないと浮いて見える。木や岩の小さなかけらの影は見えない
	var lie := Basis(spin, turn * sec) * b; var t := n.create_tween()
	t.tween_method(func(q): n.put(i, Transform3D(Basis(spin, turn * q) * b, path.call(q) - up * dip * pow(q / sec, 4))), 0.0, sec, sec)
	t.tween_callback(func(): if dusty and size > .8: Shape.spray(to, rest - up * dip, tint(ma), 8, 4 + size, .9, up))
	t.tween_interval(randf_range(10, 16)); t.tween_method(func(k): n.put(i, Transform3D(lie, rest - up * dip - up * k * size * 1.6)), 0.0, 1.0, 2.5); t.tween_callback(n.give.bind(i))
