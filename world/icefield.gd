class_name Icefield
# 氷河 (ロス・グラシアレス)。奥のなだらかな雪原から流れてきた氷が、+x の端で切り立った壁になって終わる。壁の下のほうは一枚につながり、流れを横切る割れ目が、上から途中までを塊に分ける。
# 先へ行くほど割れ目は広く、塊は細く高い塔になって、崩れたり傾いたりする。壁のふもとには、崩れた塊と砕けた氷、融け水で濡れた土砂がたまる。
# 塊も、塊をつなぐ下の氷も、閉じた立体。上ほど細く、割れ目は V の字に開くので、覆いかぶさる所はない。grotto_bake.gd がこれを一つにつなぎ、奥の別世界をくり抜いて作り置く (grotto.res)
# 頂点の色: r 空の見え方 (割れ目の底で 0) / g 流れに沿って運ばれる土砂の帯 / b 融け水で濡れた所
const SIDES := 14
const FRONT := 50.0
const DOOR := -13.5           # 奥の別世界への割れ目の入口がある z (grotto_bake.gd)

# 氷の頭がそろう高さ
static func level(p: Vector2) -> float: return lerpf(15, 32, smoothstep(-74.0, 30.0, p.x)) * (1 - .6 * smoothstep(16.0, 74.0, absf(p.y))) * smoothstep(82.0, 56.0, p.length())
# 壁の位置。まっすぐには終わらず、入り江のようにえぐれる
static func edge(z: float, n: FastNoiseLite) -> float: return FRONT - z * z * .007 + 9 * n.get_noise_2d(z * .022, 7)
static func fore(x: float) -> float: return smoothstep(-6.0, 46.0, x)
# 割れ目の底の、level に対する高さ
static func crack(x: float) -> float: return lerpf(.93, .56, fore(x))
# 土砂の帯。流れに沿って、ゆるく曲がる
static func grit(p: Vector2, n: FastNoiseLite) -> float: var y := p.y + 7 * sin(p.x * .035) + 3 * n.get_noise_2d(p.x * .05, 4); return maxf(smoothstep(4.0, .8, absf(y - 21)), smoothstep(3.0, .5, absf(y + 13)) * .7)

static func _noise() -> FastNoiseLite: var n := FastNoiseLite.new(); n.seed = 5; n.frequency = 1; n.fractal_octaves = 3; return n
static func skin() -> ShaderMaterial: return Shape.shader("ice", {"base": Color(.74, .86, .94), "ground": load("res://world/ground.png")})
# 下の氷の頂点の色。u: _floor が持たせた (r, b)
static func tint(p: Vector3, u: Vector2, n := _noise()) -> Color: return Color(u.x, maxf(grit(Vector2(p.x, p.z), n) * smoothstep(-22.0, -40.0, p.x), u.y), u.y)

# [塊, 下の氷]。くり抜きをまたいで色を運ぶため、頂点の色は UV に入れる: 塊は (r, g)、下の氷は (r, b)
static func solids(ground: Callable) -> Array[ArrayMesh]:
	var n := _noise()
	var r := RandomNumberGenerator.new(); r.seed = 21; var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var land := func(p: Vector2) -> float: return ground.call(p.angle(), p.length())[1] if ground.is_valid() else 0.0
	var seeds := []   # 塊の中心。所々を抜くので、幅の広い塊と細い塊が混ざる
	for row in range(-9, 11): for col in range(-9, 10):
		var at := Vector2(row * 6.6 + 2.6 * cos(col * .32) + r.randfn() * 1.7, (col + (row & 1) * .5) * 8.4 + r.randfn() * 2.2); if r.randf() > .27: seeds.append(at)
	for i in seeds.size():
		var c: Vector2 = seeds[i]
		if c.x > edge(c.y, n) - 2 or c.length() > 72 or c.x < -30: continue
		var cell := PackedVector2Array([c + Vector2(-16, -16), c + Vector2(16, -16), c + Vector2(16, 16), c + Vector2(-16, 16)])
		for j in seeds.size():
			var d: Vector2 = seeds[j] - c; if j == i or d.length() > 30: continue
			var nd := d.normalized(); var half := Geometry2D.intersect_polygons(cell, PackedVector2Array([c + d / 2 + nd.orthogonal() * 60, c + d / 2 - nd.orthogonal() * 60, c + d / 2 - nd.orthogonal() * 60 - nd * 90, c + d / 2 + nd.orthogonal() * 60 - nd * 90])); if half.is_empty(): break
			cell = half[0]
		var f := fore(c.x); var tall := level(c) + r.randf_range(-.8, .8) + f * r.randf_range(-8, 15); if r.randf() < .3 * f: tall = lerpf(level(c) * crack(c.x), tall, r.randf_range(.25, .6))   # 崩れて低くなった塔
		if tall > 9: _block(st, cell, c, tall, f, n, r)
	var spare := SurfaceTool.new(); spare.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 70:   # 崩れ落ちた塊と、砕けた氷。壁に近いほど大きい。入口の前は空ける
		var z := r.randf_range(-56, 56); var off := 19 * pow(r.randf(), 1.6); var c := Vector2(edge(z, n) + 3 + off, z); if c.length() > 82: continue
		var w := lerpf(4.6, .5, pow(r.randf(), .55)) * lerpf(1.0, .45, off / 19); _rubble(st if absf(z - DOOR) > w + 4 else spare, c, land.call(c), w, n, r)
	st.generate_normals(); return [st.commit(), _floor(n, land)]

static func _block(st: SurfaceTool, cell: PackedVector2Array, c: Vector2, tall: float, f: float, n: FastNoiseLite, r: RandomNumberGenerator) -> void:
	var calm := clampf((44 - tall) / 6, .15, 1)   # いちばん高い塔の頂は、立てるように平ら
	var slope := Vector2(r.randfn(), r.randfn()) * lerpf(.06, .40, f) * calm; var slim := lerpf(-.12, .42, f * r.randf_range(.2, 1)); var lean := Vector2.from_angle(r.randf() * TAU) * r.randf_range(0, .55) * f * calm; var rim := []
	for k in SIDES:   # 中心から見た、升の縁
		var d := Vector2.from_angle(k * TAU / SIDES); var far := 0.0
		for e in cell.size(): var hit = Geometry2D.segment_intersects_segment(c, c + d * 60, cell[e], cell[(e + 1) % cell.size()]); if hit != null: far = c.distance_to(hit)
		rim.append(d * maxf(far - lerpf(.5, .9, f), .8))
	var lift := minf(level(c) * crack(c.x), tall - 2)
	var top := [[tall - .5, .68 - slim * .72], [tall, .58 - slim * .66], [tall + .3, .30 - slim * .3]]; var kind := fposmod(c.x * .37 + c.y * .73, 1)
	if f > .25 and tall < 38:   # 三本に一本ほどは、頂が平らでない
		if kind < .2: slope = Vector2.from_angle(kind * 5 * TAU) * 1.1; top[2] = [tall + .1, .5 - slim * .56]   # 斜めに割れた面
		elif kind < .36: top = [[tall - 4.5, .68 - slim * .72], [tall - .5, .36 - slim * .4], [tall + 2, .07]]   # とがった縁
	_rings(st, c, rim, [[-18.0, 1.0], [lift - 2, .95], [lerpf(lift, tall, .4), .86 - slim * .3], [lerpf(lift, minf(tall, top[0][0]), .75), .74 - slim * .55]] + top, tall, slope, lean, grit(c, n), n)

static func _rubble(st: SurfaceTool, c: Vector2, y: float, w: float, n: FastNoiseLite, r: RandomNumberGenerator) -> void:
	var tall := w * r.randf_range(.5, 1.3); var turn := r.randf(); var rim := range(7).map(func(k): return Vector2.from_angle((k + turn) * TAU / 7) * w * r.randf_range(.75, 1.2))
	_rings(st, c, rim, [[y - 3, 1.0], [y + tall * .55, .86], [y + tall, .5]], y + tall, Vector2(r.randfn(), r.randfn()) * .25, Vector2.from_angle(r.randf() * TAU) * .4, .25 * r.randf(), n, y)

# 輪 [高さ, 太さ] を積んだ、閉じた塊。上の輪は、どの向きでも下の輪より必ず細い
static func _rings(st: SurfaceTool, c: Vector2, rim: Array, rows: Array, tall: float, slope: Vector2, lean: Vector2, dirt: float, n: FastNoiseLite, low := 0.0) -> void:
	st.set_smooth_group(-1); var S := rim.size(); var pos := []; var last := rows.size() - 1; var slack := []; slack.resize(S); slack.fill(9.0)
	for q in rows.size():
		var ring := []; var y: float = rows[q][0]; var u: float = rows[q][1]
		for k in S:
			var p: Vector2 = c + rim[k] * u; var chip := n.get_noise_3d(p.x * .22, y * .11, p.y * .22); var tilt: float = 1 + (rim[k] as Vector2).normalized().dot(lean) * q / last
			slack[k] = minf(u * tilt * (1 - .2 * maxf(chip + .15, 0) * minf(q, 1)), slack[k] - .04); var o: Vector2 = c + rim[k] * slack[k]; ring.append(Vector3(o.x, y + ((o - c).dot(slope) + chip * .9) * (1 if q > last - 3 and q > 1 else 0), o.y))
		pos.append(ring)
	var cap := Vector3(c.x, float(rows[last][0]) + .15, c.y); var base := Vector3(c.x, float(rows[0][0]), c.y); var put := func(p: Vector3) -> void: st.set_uv(Vector2(smoothstep(.12, .95, (p.y - low) / (tall - low)) if low == 0 else 1.0, dirt)); st.add_vertex(p)
	for q in last: for k in S:
		for v in [[q, k], [q, k + 1], [q + 1, k], [q, k + 1], [q + 1, k + 1], [q + 1, k]]: put.call(pos[v[0]][v[1] % S])
	for k in S: for p in [pos[last][k], pos[last][(k + 1) % S], cap, pos[0][(k + 1) % S], pos[0][k], base]: put.call(p)

# 塊をつなぐ下の氷。割れ目の底になり、奥では雪原、先では一枚の壁、壁の外では濡れた土砂になる
static func _floor(n: FastNoiseLite, land: Callable) -> ArrayMesh:
	const R := 40; const S := 96; const DEEP := -30.0; var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pts := []; var cols := []
	for i in R + 1: for j in S:
		var u := i / float(R); var a := TAU * j / S; var p := Vector2(cos(a), sin(a)) * u * 85; var back := smoothstep(-22.0, -40.0, p.x); var past := p.x - edge(p.y, n); var ahead := smoothstep(-.5, 2.8, past); var g: float = land.call(p)
		var ice := level(p) * lerpf(crack(p.x), 1.04, back) + n.get_noise_2d(p.x * .05, p.y * .05) * lerpf(2.4, 1.2, back) * smoothstep(84.0, 60.0, p.length()) - 26 * pow(u, 8)
		var mud := g + .9 * smoothstep(20.0, 3.0, past) * smoothstep(83.0, 74.0, p.length()) - .5 + .5 * n.get_noise_2d(p.x * .2, p.y * .2) - 8 * smoothstep(76.0, 85.0, p.length())
		pts.append(Vector3(p.x, lerpf(ice, mud, ahead), p.y)); var wet := smoothstep(1.0, 4.0, past); cols.append(Vector2(maxf(maxf(back, wet), maxf(smoothstep(62.0, 74.0, p.length()), .75 * smoothstep(-5.0, -1.0, past))), wet))
	for i in R: for j in S:
		st.set_smooth_group(0)
		for q in [[i, j], [i + 1, j], [i, j + 1], [i, j + 1], [i + 1, j], [i + 1, j + 1]] if i > 0 else [[0, 0], [1, j], [1, j + 1]]: var k: int = q[0] * S + q[1] % S if q[0] > 0 else 0; st.set_uv(cols[k]); st.add_vertex(pts[k])
	st.set_smooth_group(-1); st.set_uv(Vector2(1, 0))   # 底と、地面の下のふち
	for j in S:
		var a: Vector3 = pts[R * S + j]; var b: Vector3 = pts[R * S + (j + 1) % S]; var c := Vector3(a.x, DEEP, a.z); var d := Vector3(b.x, DEEP, b.z)
		for q in [a, c, b, b, c, d, c, Vector3(0, DEEP, 0), d]: st.add_vertex(q)
	st.generate_normals(); return st.commit()
