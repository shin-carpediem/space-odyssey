class_name Bluff
# 断崖絶壁。自然遺産のそばに、縁から見下ろせて、下からも見上げられる、ほぼ垂直の崖を立てる。面は岩の網で、裏の土地は、地面の表を変えずに、ゲームの中で持ち上げる (滝の後ろの upland.gd と同じ考え)
# 座標は崖のもの: x は縁に沿い、+z が見渡す側、y は崖の足もとから。lift は地面を作る裏の糸でも走るので、値には必ず型を付け、節には尋ねない
# 名前: [遺産の節での x、z, 高さ, 縁の長さの半分 (左、右), 裏の坂の長さ, 乱数の種]
const SITES := {"武陵源": [126.0, 2.0, 90.0, Vector2(74, 62), 190.0, 3.0]}
const HIDE := Vector2(20, 42)   # 縁から奥へ、地面を上げ始める所と、上げきる所。その手前は岩がふさぐ。遠くの粗い地面が、縁の前へはみ出さない
const CAP := 56.0               # 岩の上の面の奥行き
var who: String; var node: MeshInstance3D; var dir: Vector3; var turn: Basis; var inward: Basis
var R: float; var level: float; var high: float; var ends: Vector2; var long: float; var sd: float; var near: float
var _foot: Callable             # (x, z) の、崖を足す前の地面の高さ。作る間だけ使う
var _beds: Array[Vector3] = []  # 岩の層: 下の境の高さ、張り出し、色の濃さ
var _cracks: Array[Vector3] = []   # 太い割れ目: x、幅の半分、深さ

static func build(p: Planet) -> void:
	for n: MeshInstance3D in p.wonders: if SITES.has(n.get_meta("name")): p.bluffs.append(Bluff.new(p, n))   # 形は、地面を上げる前の高さで決まる

func _init(p: Planet, n: MeshInstance3D) -> void:
	who = n.get_meta("name"); var q: Array = SITES[who]; R = p.R; high = q[2]; ends = q[3]; long = q[4]; sd = q[5]
	dir = (n.transform * Vector3(q[0], 0, q[1])).normalized(); var z := (n.position - dir * R).slide(dir).normalized(); turn = Basis(dir.cross(z), dir, z); inward = turn.inverse(); near = cos((maxf(ends.x, ends.y) + 130 + long) / R)
	var base := p.natural_height(dir) - 12; level = R + base; _foot = func(x: float, v: float) -> float: return p.natural_height((turn * Vector3(x, R, v)).normalized()) - base
	var r := RandomNumberGenerator.new(); r.seed = int(sd); var y := -4.0
	while y < high + 40: _beds.append(Vector3(y, r.randf_range(-1.5, 1.5), r.randf_range(.78, 1.16))); y += r.randf_range(3.5, 12)
	var x := -ends.x - 30 + r.randf() * 20
	while x < ends.y + 30: _cracks.append(Vector3(x, r.randf_range(3.5, 7), r.randf_range(4, 10))); x += r.randf_range(14, 48)
	node = MeshInstance3D.new(); node.set_meta("name", ""); node.transform = Transform3D(turn, dir * (R + base)); node.mesh = _rock(r); node.visibility_range_end = 1800; p.add_child(node); p.rocks.add(Footing.Rock.new(node, null)); Falls._plant(p, node, _grove(r)); _foot = Callable()

static func _n(x: float, y: float, z := 0.0) -> float: return Cascade._noise(Vector3(x, y, z))
# 縁の線。張り出した所と引っこんだ所があり、両端は奥へ退く
func rim(x: float) -> float: return 46 * _n(x * .0085, sd) + 13 * _n(x * .034, sd + 4) - .0011 * x * x
# 縁に沿った、崖の高さ。両端は、ちがう長さで、途中に肩を作りながら下りる
func tall(x: float) -> float:
	var v := x + 34 * _n(x * .013, sd + 9); var k := smoothstep(-ends.x - 125, -ends.x, v) * smoothstep(ends.y + 105, ends.y, v)
	return high * k * (.96 + .22 * _n(x * .017, sd + 2))
# 縁から back m 奥の、上げる高さ。元の起伏に足すので、丘の形は残る
func _top(x: float, z: float, back: float) -> float:
	var end := long * (1 + .8 * _n(x * .007, sd + 6)); var far := back + 110 * _n(x * .009, z * .009, sd) * smoothstep(20, 110, back)
	var k := 1 - smoothstep(18, end, far); return tall(x) * k + 7 * _n(x * .024, z * .024, sd + 1) * minf(tall(x) / 30, 1) * k
func lift(d: Vector3) -> float:   # 地面を上げる高さ。d は星の中心からの向き
	if d.dot(dir) < near: return 0.0
	var l := inward * d; l *= R / l.y; var back := rim(l.x) - l.z
	return 0.0 if back < HIDE.x else maxf(_top(l.x, l.z, back), 0) * smoothstep(HIDE.x, HIDE.y, back)

# 岩の面が、縁の線より前へ出る長さ。層ごとに出入りし、太い割れ目の所だけ深く引っこむ。足もとは、崩れた岩くずの坂
func _face(x: float, y: float, top: float, low: float) -> Array:
	var bed := _beds[0]; for q in _beds: if q.x <= y: bed = q
	var out := .05 * (top - y) + bed.y * (.7 + 1.6 * _n(x * .025, bed.x * 3.1)) + 1.6 * _n(x * .09, y * .05, sd); var shade := bed.z
	out += 5.5 * smoothstep(-.1, .25, _n(x * .012, sd + 12)) * smoothstep(1, -1, y - low - (top - low) * .58)   # 所々の棚
	for c in _cracks: var k := maxf(1 - absf(x - c.x - 7 * _n(y * .02, c.x)) / c.y, 0) * smoothstep(0, 14, top - low); out -= c.z * sqrt(k) * (.75 + .5 * _n(y * .06, c.x)); shade *= 1 - .3 * k
	var pile := maxf(low + _heap(x, top - low) - y, 0); return [out + pile * 1.25 + (2.6 * _n(x * .3, y * .3, sd) + 1.6 * _n(x * .11, y * .16, sd + 3)) * smoothstep(0, 2, pile), shade * (1 - .18 * smoothstep(0, 3, pile))]   # 岩くずの坂は、ごろごろと荒い
func _heap(x: float, h: float) -> float: return minf(5 + 24 * maxf(_n(x * .022, sd + 15) + .1, 0), h * .3)
func _rock(r: RandomNumberGenerator) -> ArrayMesh:
	const RINGS := 11; var from := -ends.x - 120; var cols := int((ends.x + ends.y + 225) / 2.8); var rows := [1e9]
	for i in range(_beds.size() - 1, -1, -1):
		var up: float = _beds[i + 1].x if i + 1 < _beds.size() else _beds[i].x + 8; rows.append_array([up - .3, (up + _beds[i].x) / 2, _beds[i].x + .3])
	var line := range(cols + 1).map(func(j: int) -> Array: var x := from + j * 2.8; var z := rim(x); return [x, z, _cap(x, 0), _foot.call(x, z + 6)])
	var tone := func(k: float, soil := 0.0) -> Color: var c := (Color(.50, .405, .32) * k).lerp(Color(.235, .225, .125), soil); c.a = 0; return c   # soil: 上の面では、縁から奥へ、土と草の色になる
	var at := func(i: int, j: int) -> Array:
		var q: Array = line[j]; var x: float = q[0]; var top: float = q[2]; var low: float = minf(q[3], top)
		if i <= RINGS:
			var back := CAP * pow(1 - float(i) / RINGS, 1.5); return [_bend(x, _cap(x, back) - [6.0, 2.0][i] if i < 2 else _cap(x, back), q[1] - back + (_face(x, top, top, low)[0] if i == RINGS else 0.0)), tone.call(1.0, smoothstep(1.5, 9, back + 14 * _n(x * .09, back * .09, sd))), Vector2.ZERO, Vector2.ZERO]
		var y := clampf(rows[i - RINGS], low - 7, top); var f := _face(x, y, top, low); return [_bend(x, y, q[1] + f[0]), tone.call(f[1]), Vector2.ZERO, Vector2.ZERO]
	var skin := Pillars.mesh().surface_get_material(0); var parts := [[Cascade.grid(cols, RINGS + rows.size() - 1, at, false), Transform3D(), skin]]; var forms := range(4).map(func(k: int) -> ArrayMesh: return Cascade._boulder(k + 30, tone.call(.9)))
	for i in 90:   # 崩れ落ちた岩くずと、縁に残った岩
		var up := i % 6 == 0; var x := r.randf_range(-ends.x - 25, ends.y + 25); var big := lerpf(.6, 4.6, pow(r.randf(), 2.2)) * (.45 if up else 1.0); var z := rim(x); var top := _cap(x, 0); var low: float = _foot.call(x, z + 6); var y: float
		if up: var back := r.randf_range(3, 16); y = _cap(x, back); z -= back
		else: var heap := _heap(x, top - low); var out := r.randf_range(.5, 1.5) * (heap * 1.25 + 5); z += out + .05 * (top - low); y = maxf(_foot.call(x, z), low + heap - out / 1.25)
		parts.append([forms[i % 4], Transform3D(Basis.from_euler(Vector3(r.randf() * .5, r.randf() * TAU, 0)).scaled_local(Vector3(1.2, .8, 1) * big), _bend(x, y + big * .12, z)), skin])
	return Shape.merge(parts)
func _cap(x: float, back: float) -> float:   # 岩の上の面。崖の消える両端では、地面の下へもぐる
	var z := rim(x) - back; return _foot.call(x, z) + maxf(_top(x, z, back), 0) - 3.5 * smoothstep(12, 2, tall(x))
func _bend(x: float, y: float, z: float) -> Vector3: return Vector3(x, R, z).normalized() * (level + y) - Vector3(0, level, 0)   # 星の丸みに沿わせる
# 縁の手前と、岩くずのまわりの木。高さの見当になる
func _grove(r: RandomNumberGenerator) -> Array:
	var out := []
	for i in 34:
		var x := r.randf_range(-ends.x - 20, ends.y + 20); var s := lerpf(.3, .85, r.randf()); var z := rim(x); var y: float
		if i < 22: var back := lerpf(3.5, 46, r.randf()); y = _cap(x, back); z -= back
		else: z += r.randf_range(26, 46); y = _foot.call(x, z)
		out.append(Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3.ONE * s), _bend(x, y - .2, z)))
	return out
