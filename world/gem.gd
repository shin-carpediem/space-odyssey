class_name Gem
# 水晶の星 (Body.gem)。地形の起伏、足もとの細かな結晶、壊せる結晶の群れ、見上げる大きさの柱と峰。質感は shaders/gem*.gdshader*
# --- 地形 ---
const AX := [Vector3(.91, .13, .39), Vector3(-.28, .52, .81), Vector3(.37, .88, -.29), Vector3(.05, -.41, .91), Vector3(-.77, .61, .18), Vector3(.58, -.33, .74), Vector3(-.49, -.79, .36)]
static func _tri(x: float) -> float: return absf(fposmod(x, 2.0) - 1.0)

# まっすぐな面だけでできた起伏。割れて段のついた台地と、面の立った峰。海は、海面の高さで平らに固まった結晶なので、地面と同じに歩ける
static func land(p: Planet, dir: Vector3) -> float:
	var w := bloom(p.body, dir) * smoothstep(62, 140, dir.distance_to(DOOR) * p.R); var q := dir * p.R; var c := p.n_cont.get_noise_3dv(q) + .06 + .05 * w
	var on := smoothstep(-.03, .05, c); var h := c * 1.1 * p.amp
	if on > 0:
		var v := p.n_crater.get_noise_3dv(q); var i := int((v + 1) * 499.0)   # 割れた区画ごとに一つの値 (-1〜1)
		var e := (p.n_rift.get_noise_3dv(q) + 1) * .5 / p.n_rift.frequency   # 区画の縁からの隔たり (m)
		h += on * ((6.0 + (v * 7.0 + 11.0 * _tri(q.dot(AX[posmod(i, 7)]) / 78.0 + v * 13.0)) * lerpf(LOW_SLAB, HIGH_SLAB, w)) * minf(e / 8.0, 1.0) - 5.5 * maxf(0, 1 - e / 4.0) * rift(p, q))   # 区画ごとに、違う向きへ傾いた面。縁は面取りされ、所々で深く割れる
		var fold := minf(_tri(q.dot(AX[2]) / 46.0), _tri(q.dot(AX[6]) / 61.0) + .15)   # 山すそを、まっすぐな稜と谷に折る (なだらかな丸い山にしない)
		var k := clampf((c + (fold - .4) * .055 - .085) * 11.0, 0, 1)
		if k > 0:
			var a := _tri(q.dot(AX[0]) / 128.0 + 1.3); var b := _tri(q.dot(AX[3]) / 97.0 + .4); var d := _tri(q.dot(AX[5]) / 149.0)
			h += k * p.amp * lerpf(LOW_PEAK, HIGH_PEAK, w) * (.85 + minf(c * 1.6, .6)) * maxf(0, minf(minf(a, b) + .22, d + .30) - .34)
	return maxf(h, p.sea)

# 大地が深く割れている度合い。割れ目は、とぎれとぎれに走る
static func rift(p: Planet, q: Vector3) -> float: return smoothstep(-.12, .12, p.n_mtn.get_noise_3dv(q * .5))
# 割れ目の底への近さ (底で1)。地形の網の色に載せ、gem_ground.gdshaderinc が奥の光を描く
static func glowing(p: Planet, dir: Vector3) -> float:
	var q := dir * p.R; var w := bloom(p.body, dir)
	return 0.0 if p.n_cont.get_noise_3dv(q) + .06 + .05 * w < .01 else clampf(1 - (p.n_rift.get_noise_3dv(q) + 1) * .5 / p.n_rift.frequency / lerpf(LOW_CRACK, HIGH_CRACK, w), 0, 1) * rift(p, q)

# --- 二つの土地 --- 薄い板が重なって傾く、低く割れた大地 (LOW) と、その中の一地方だけに立つ、太い柱と尖った峰の土地 (HIGH)。境目に線はなく、重み bloom で少しずつ移る
# forms: 結晶の群れの形 (cluster の番号) / shapes: 大きな柱の形 [太さ, 平たさ, 角の数, 割れ口 (0 なら尖る)]。太さ 0 は晶洞 / many: 柱の数の倍率 / lean: 開き具合 / stone: 石の色。土地の中で四つのあいだを移り変わる
const LOW := {"forms": [1, 5, 1, 2], "shapes": [[.24, .16, 6, .5], [.20, .13, 6, 0.0], [.28, .14, 5, .7]], "many": .8, "lean": .8,
	"stone": [Color(.03, .22, .36), Color(.11, .30, .42), Color(.015, .08, .27), Color(.05, .27, .27)]}   # 氷の色の石
const HIGH := {"forms": [0, 1, 2, 3, 4, 5, 6, 7], "shapes": [[.13, 1.0, 6, 0.0], [.13, .82, 6, 0.0], [.14, 1.0, 6, .45], [.10, .66, 6, 0.0], [.15, .8, 5, .7], [0.0, 1.0, 0, 0.0]], "many": 1.0, "lean": 1.0,
	"stone": [Color(.01, .30, .40), Color(.03, .08, .46), Color(.21, .035, .46), Color(.52, .06, .29)]}   # 青緑、藍、紫、薔薇
const LAMP := Color(1.9, .72, .13, 1)   # LOW の割れ目の奥にともる、琥珀の火。HIGH では、石の色のまま光る
const LOW_SLAB := 2.1; const HIGH_SLAB := 1.0      # 割れた区画の傾きの大きさ
const LOW_PEAK := .45; const HIGH_PEAK := .85     # 山の高さ
const LOW_CRACK := 11.0; const HIGH_CRACK := 6.0   # 割れ目の光が届く幅 (m)
const CROWN := Vector3(.4168, .5708, .7074)        # HIGH のまん中。扉と遺構から離れた陸で、日が低く、片側は夜にかかる。木星はいつも地平の下
const DOOR := Vector3(.2430, .8724, .4241)          # 峰の土地に前からある扉の候補地。扉はここから渦を巻いて立てる所を探す (Planet._settle_door) ので、まわりの地面だけは変えず、同じ所に立たせる
const FROM := .765; const FULL := .945             # まん中との向きの近さ (cos)。ここから変わり始め、ここで変わりきる。半径およそ 900m と 430m
# HIGH の重み 0〜1。shaders/gem.gdshaderinc の gem_bloom と同じ式
static func bloom(b: Body, d: Vector3) -> float: return 1.0 if b.gem == 1 else smoothstep(FROM, FULL, d.dot(CROWN) + .0175 * (sin(d.x * 23 + d.y * 11) + sin(d.z * 19 - d.x * 13)))
static func dye(b: Body, m: ShaderMaterial) -> ShaderMaterial:
	var hues := func(w: Dictionary) -> PackedVector3Array: return PackedVector3Array(w.stone.map(func(c): return Shape.v3(c)))
	m.set_shader_parameter("facets", load("res://world/facets.png")); m.set_shader_parameter("stone", hues.call(LOW)); m.set_shader_parameter("stone_high", hues.call(HIGH)); m.set_shader_parameter("lamp", Shape.v3(LAMP))
	m.set_shader_parameter("crown", CROWN); m.set_shader_parameter("crown_edge", Vector2(FROM, FULL) if b.gem != 1 else Vector2(-9, -8)); return m

# --- 形 ---
# 一本の結晶。面ごとに平らで、六角の幅も肩の高さも不ぞろい。cut が 0 より大きければ、先は斜めに割れた一枚の面。色は gem.gdshader が読む
static func shard(st: SurfaceTool, r: RandomNumberGenerator, foot: Vector3, y: Vector3, h: float, w: float, sides := 6, cut := 0.0, flat := 1.0, fine := true, deep := 0.0) -> void:   # deep: 根を真下へ埋める深さ。斜面でも、地面から離れて見えない
	y = y.normalized(); var x := y.cross(Vector3(.21, .32, .93)).normalized().rotated(y, r.randf() * TAU); var z := x.cross(y); var low := PackedVector3Array(); var top := PackedVector3Array()
	var lean := r.randf() * TAU; var tip := minf(w * r.randf_range(1.5, 2.6), h * .55)
	for i in sides:
		var a := (i + r.randf_range(-.16, .16)) * TAU / sides; var o := (x * cos(a) + z * sin(a) * flat) * w * r.randf_range(.84, 1.14)
		low.append(foot + o * 1.04 + Vector3.DOWN * deep); top.append(foot + o * (.94 if cut == 0 else 1.0) + y * (h - (tip * r.randf_range(.72, 1.22) if cut == 0 else cut * w * (1.2 + cos(a - lean)))))
	var apex := foot + y * h + (x * cos(lean) + z * sin(lean) * flat) * w * .22
	for i in sides:
		var j := (i + 1) % sides
		_face(st, [low[i], low[j], top[j], top[i]], [0, 0, .85, .85], r.randf(), foot + y * h * .4, fine)
		if cut == 0: _face(st, [top[i], top[j], apex], [.85, .85, 1], r.randf(), foot + y * h * .4, fine)
	if cut > 0: _face(st, Array(top), range(sides).map(func(_i): return 1.0), r.randf(), foot + y * h * .4, fine)

static func _face(st: SurfaceTool, v: Array, g: Array, luck: float, core: Vector3, fine: bool, inward := false) -> void:
	var n: Vector3 = (v[1] - v[0]).cross(v[2] - v[0]).normalized(); var m := Vector3.ZERO; var mg := 0.0
	for i in v.size(): m += v[i] / v.size(); mg += float(g[i]) / v.size()
	var back := (n.dot(m - core) < 0) != inward
	if back: n = -n
	st.set_normal(n)
	for i in (v.size() if fine else v.size() - 2):   # 近景は面のまん中から扇に張り、縁までの距離を色に持たせる。遠景は縁を描かない
		var tri := [[m, mg, 1.0], [v[i], g[i], 0.0], [v[(i + 1) % v.size()], g[(i + 1) % v.size()], 0.0]] if fine else [[v[0], g[0], 1.0], [v[i + 1], g[i + 1], 1.0], [v[i + 2], g[i + 2], 1.0]]
		if not back: tri.reverse()   # 表は時計回り
		for q in tri: st.set_color(Color(luck, q[1], q[2])); st.add_vertex(q[0])

static func _done(st: SurfaceTool, b: Body, grain: float) -> ArrayMesh:
	st.set_material(dye(b, Shape.shader("gem", {"grain": grain}))); st.index(); return st.commit()

# 割れて口を開けた丸い晶洞。殻の内側から、結晶が中心へ向かって生える
static func geode(st: SurfaceTool, r: RandomNumberGenerator, at: Vector3, s: float, fine: bool) -> void:
	var tip := Basis(Vector3(r.randfn(), 0, r.randfn()).normalized(), r.randf_range(.35, .75)); var n := 9 if fine else 7; var rows := 4 if fine else 3; var pts := []
	for j in rows + 1:
		var ring := []; var th := lerpf(PI, PI * .36, j / float(rows))
		for i in n: var a := (i + j * .5) * TAU / n; var k := s * r.randf_range(.9, 1.1); ring.append([at + tip * (Vector3(sin(th) * cos(a), cos(th), sin(th) * sin(a)) * k), at + tip * (Vector3(sin(th) * cos(a), cos(th), sin(th) * sin(a)) * k * .84)])
		pts.append(ring)
	for j in rows: for i in n:
		var q := [pts[j][i], pts[j][(i + 1) % n], pts[j + 1][(i + 1) % n], pts[j + 1][i]]
		_face(st, q.map(func(v): return v[0]), [.5, .5, .7, .7], r.randf() * .35, at, false); _face(st, q.map(func(v): return v[1]), [.0, .0, .3, .3], r.randf(), at, false, true)
	for i in n: _face(st, [pts[rows][i][0], pts[rows][(i + 1) % n][0], pts[rows][(i + 1) % n][1], pts[rows][i][1]], [.9, .9, .9, .9], r.randf(), at, false)
	for i in 22 if fine else 9:
		var y := lerpf(-.96, .15, i / 22.0 if fine else i / 9.0); var a := i * 2.4; var o := tip * Vector3(sqrt(1 - y * y) * cos(a), y, sqrt(1 - y * y) * sin(a)); shard(st, r, at + o * s * .88, -o + Vector3(r.randfn(), r.randfn(), r.randfn()) * .12, s * r.randf_range(.28, .55), s * r.randf_range(.06, .11), 6 if fine else 4, 0, 1, false)

static func _begin(sd: int) -> Array:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var r := RandomNumberGenerator.new(); r.seed = sd; return [st, r]
static func _out(a: float, lift: float) -> Vector3: return Vector3(cos(a), lift, sin(a)).normalized()

# 群れの根もと: 地面に半ば埋もれた割れ石の座と、まわりを囲む小さな結晶。地面から育って見えるように
static func _root(st: SurfaceTool, r: RandomNumberGenerator, wide: float) -> void:
	for i in 2: shard(st, r, Vector3(r.randfn() * .2, -.1, r.randfn() * .2), Vector3(r.randfn() * .10, 1, r.randfn() * .10), .26 - i * .1, wide * (.8 + i * .35), 7 - i, .06, 1, false, 1.2)
	for i in 9: var a := i * 2.4 + .7; var o := wide * r.randf_range(.75, 1.25); shard(st, r, Vector3(cos(a) * o, -.1, sin(a) * o), _out(a, r.randf_range(1.2, 3.0)), r.randf_range(.3, .85), r.randf_range(.07, .16), 5, 0, 1, false, .8)

# 壊せる結晶の群れ。大きさは岩 (半径およそ1.5) に合わせ、背の高いものも混ぜる
static func cluster(form: int, body: Body, luck: int, far: bool) -> ArrayMesh:
	var b := _begin(body.seed * 7 + form + luck * 100); var st: SurfaceTool = b[0]; var r: RandomNumberGenerator = b[1]; var ok := not far
	match form:
		0:   # 寄り合って立つ柱の束
			for i in 5 if far else 10: var a := i * 2.4; var o := .12 + i * .11; shard(st, r, Vector3(cos(a) * o, -.4, sin(a) * o), _out(a, 3.6 - i * .26), lerpf(3.4, .9, i / 10.0) * r.randf_range(.8, 1.2), lerpf(.42, .17, i / 10.0), 6, 0, 1, ok, 1.0)
		1:   # 重なって開く、薄い刃の薔薇
			for i in 5 if far else 9: var a := i * 2.4; shard(st, r, Vector3(cos(a) * .18 * (i % 3), -.35, sin(a) * .18 * (i % 3)), _out(a, lerpf(2.4, .35, i / 9.0)), r.randf_range(1.3, 2.1), r.randf_range(.5, .85), 6, .45, .16, ok, 1.0)
		2:   # 互いに食い込んで育った、四角い結晶
			for i in 4 if far else 8: var a := i * 2.4; var w := lerpf(.95, .3, i / 8.0); shard(st, r, Vector3(cos(a) * i * .17, -.45, sin(a) * i * .17), Vector3(r.randfn() * .28, 1, r.randfn() * .28), w * r.randf_range(1.3, 2.1), w, 4, .06, 1, ok, 1.0)
		3:   # 一点から四方へ吹き出した針
			for i in 9 if far else 20: shard(st, r, Vector3(0, -.15, 0), _out(i * 2.4, lerpf(3.0, .12, i / 20.0)), r.randf_range(1.2, 2.5), r.randf_range(.05, .10), 4, 0, 1, false, .6)
		4:   # 一本だけ抜きんでた大柱と、根もとの子
			shard(st, r, Vector3(0, -1, 0), Vector3(r.randfn() * .10, 1, r.randfn() * .10), 8.6, .85, 6, 0, 1, ok, 1.2)
			for i in 2 if far else 5: var a := i * 2.4 + 1; shard(st, r, Vector3(cos(a) * .75, -.5, sin(a) * .75), _out(a, 1.9), r.randf_range(1.6, 3.2), r.randf_range(.22, .4), 6, 0, 1, ok, 1.0)
		5:   # 割れて傾いた、大きな板
			for i in 2 if far else 4: var a := i * 1.9; shard(st, r, Vector3(cos(a) * i * .6, -.5, sin(a) * i * .6), _out(a, 1.9 + i * .3), r.randf_range(1.7, 2.8), r.randf_range(.9, 1.4), 5, .55, .22, ok, 1.4)
		6:   # 折れて切り株になった太い柱と、そばに倒れた胴
			shard(st, r, Vector3(0, -.6, 0), Vector3(.10, 1, -.06), 2.0, .95, 6, .35, 1, ok, 1.0); shard(st, r, Vector3(1.2, .10, -1.0), Vector3(.35, .06, 1), 2.9, .62, 6, .3, 1, ok)
			for i in 0 if far else 3: var a := i * 2.1 + .5; shard(st, r, Vector3(cos(a) * 1.2, -.3, sin(a) * 1.2), _out(a, 2.2), r.randf_range(.7, 1.3), .2, 6, 0, 1, ok, 1.0)
		_: geode(st, r, Vector3(0, .35, 0), 1.35, ok)
	if ok: _root(st, r, [.8, .8, 1.0, .5, 1.1, 1.1, 1.2, 1.2][form])
	return _done(st, body, 1.0)
static func forms(b: Body, far: bool) -> Array: var f: Array = LOW.forms + HIGH.forms; return range(f.size()).map(func(i): return cluster(f[i], b, i, far))   # LOW の並びを先に。後ろに足すかぎり、前からある群れの形は変わらない
# 群れの形の番号。luck は一つごとの乱数
static func form_of(b: Body, at: Vector3, luck: int) -> int: return posmod(luck, 4) if posmod(luck >> 8, 1000) >= bloom(b, at.normalized()) * 1000 else 4 + posmod(luck, 8)

# 草の代わりに床を覆う、指ほどの結晶。花の代わりの、少し大きく澄んだひと株
static func floor_bits(body: Body, luck: int, big: bool) -> ArrayMesh:
	var b := _begin(body.seed + 91 + luck); var st: SurfaceTool = b[0]; var r: RandomNumberGenerator = b[1]
	shard(st, r, Vector3(0, -.05, 0), Vector3(r.randfn() * .12, 1, r.randfn() * .12), .11, .17 if big else .26, 5, .1, 1, false, .45)   # 根もとの割れ石
	for i in 6 if big else 8:
		var a := i * 2.4; var o := .06 * i if big else .11 * sqrt(i * 1.6); var h := lerpf(.75, .25, i / 6.0) if big else lerpf(.42, .12, i / 9.0) * r.randf_range(.7, 1.3)
		shard(st, r, Vector3(cos(a) * o, -.08, sin(a) * o), _out(a, r.randf_range(1.6, 3.6)), h + .08, h * r.randf_range(.13, .20), 5 if big else 4, 0, 1, false, .45)
	return _done(st, body, 5.0)

# 丘の頂に露出した、割れた棚。平たい厚板がずれて重なり、縁は欠けて、割れ目から小さな結晶が生える。脇からは押し返し、上には立てる (perch)
const SHELF := .28       # 棚の上の面の高さ (大きさ1の棚で)
static func ledge(body: Body) -> ArrayMesh:
	var b := _begin(body.seed + 57); var st: SurfaceTool = b[0]; var r: RandomNumberGenerator = b[1]
	for i in 4: shard(st, r, Vector3([.0, -.22, .18, -.34][i], -.02 - i * .13, [.0, .38, -.42, -.24][i]), Vector3(r.randfn() * .04 * i, 1, r.randfn() * .04 * i), [SHELF + .02, .26, .34, .22][i], [.95, .74, .66, .58][i], [7, 5, 6, 5][i], .0 if i == 0 else .08, .94, true, ROOT)
	for i in 11: var a := i * 2.4; var o := r.randf_range(.74, .90); shard(st, r, Vector3(cos(a) * o, -.12, sin(a) * o), Vector3(r.randfn() * .22, 1, r.randfn() * .22), r.randf_range(.16, .38), r.randf_range(.08, .20), 4 + i % 3, .4, .7, false, .9)   # 欠けた縁。棚に食い込ませ、根は斜面の低い側でも地面に届くまで延ばす
	for i in 6: var a := i * 2.4 + .9; shard(st, r, Vector3(cos(a) * .70, .02, sin(a) * .70), _out(a, r.randf_range(1.8, 3.2)), r.randf_range(.38, .60), r.randf_range(.035, .07), 5, 0, 1, false, .6)
	return _done(st, body, .35)
const ROOT := .95        # 棚の根の深さ
# 根が、縁をひと回りしても地面の中に届くか。届かない崖の上では、棚が宙に張り出す
static func rooted(p: Planet, at: Transform3D) -> bool:
	for e in 12:
		var foot: Vector3 = at * Vector3(cos(e * PI / 6) * .95, -.02 - ROOT, sin(e * PI / 6) * .95); var ground: float = p.R + p.natural_height(foot.normalized())
		if foot.length() > ground: return false
	return true
static func ledges(p: Planet, k: Vector4i, a0: float, b0: float, step: float) -> Array:
	var out := []; var r := RandomNumberGenerator.new(); r.seed = hash([p.body.seed, k, "ledge"])
	for i in 26:
		var dir := Planet.face_dir(k.x, a0 + r.randf() * step, b0 + r.randf() * step); var s := r.randf_range(9.0, 22.0); var luck := r.randf(); var h := p.natural_height(dir)
		if h < p.sea + 6: continue
		var n := p.normal_at(dir); var steep := n.dot(dir); var t := dir.cross(Vector3(.3, .8, .5)).normalized().rotated(dir, r.randf() * TAU); var reach := 32.0 / p.R
		var crest := h - (p.natural_height((dir + t * reach).normalized()) + p.natural_height((dir - t * reach).normalized())) * .5   # まわりより出ているほど、輪郭に効く
		if steep < .84 or crest < 5.0 or luck > .6: continue   # 頂だけ。急な斜面では、貼り付けた箱に見える
		var lean: Vector3 = AX[posmod(int((p.n_crater.get_noise_3dv(dir * p.R) + 1) * 499.0), 7)]; var up := (dir + lean.slide(dir).normalized() * .10 + n * .5).normalized()   # 割れた区画ごとに、棚の向きがそろう
		var x := (n.slide(up) if steep < .985 else t.slide(up)).normalized(); var at := Transform3D(Basis(x * s, up * s, x.cross(up) * s), dir * (p.R + h - s * .10))   # 半ば埋める
		if rooted(p, at): out.append(at)
	return out

# --- 見上げる大きさの柱と峰 --- 壊れず、押し返す。海からも生える
class Pillar:
	var foot: Vector3; var up: Vector3; var h: float; var w: float   # 星の座標。up は柱の向き
	var flat := false   # 割れた棚: 先が細らず、張り出した下では頭がつかえる
	var at: Transform3D; var form: int; var slot: int; var thick: float; var many: MultiMesh   # 描く側: 置き場所、形の番号、並びの番号、形の太さ (晶洞は 0)、並び
	var root: Node3D   # 棚が載っている地形の升。欠けた棚もここに載せ、一緒に隠れ、消える
var pillars: Array[Pillar] = []
var _near := {}          # 立方の升 -> 柱と棚。当たりを調べる相手を絞る
var shelves := {}       # いま描いている地形の升 -> そこの棚
var sag := func(top: Vector3, _at: Transform3D) -> Vector3: return top   # 棚の上の面の一点を、欠けていれば割れ口の底まで下ろす (breakage.gd)
const PLOT := 320.0
const HERD := 90         # HIGH に立つ束の候補の数

# dir を囲む柱の一束。まん中に主の一本、まわりへ開く子。at: 形ごとの置き場所
func _bunch(p: Planet, r: RandomNumberGenerator, dir: Vector3, i: int, size: float, grand: bool, way: Dictionary, at: Array) -> void:
	var turn := r.randf() * TAU; var n := maxi(1, roundi((r.randi_range(6, 9) if grand else r.randi_range(3, 7)) * way.many)); var luck: Array = range(n * 4).map(func(_q): return r.randf())
	var ground := dir * (p.R + p.natural_height(dir)); var first: int = 0 if way == LOW else LOW.shapes.size()
	if p.ruin_near(ground, 190 + size * .5) or p.doors.any(func(d): return d.position.distance_to(ground) < 26 + size * .55): return
	var t := dir.cross(Vector3(.3, .8, .5)).normalized()
	for j in n:
		var k: int = (i + j) % way.shapes.size(); var s: Array = way.shapes[k]; var ball: bool = s[0] == 0; k += first
		var out := t.rotated(dir, turn + j * 2.4); var h: float = size * (1.0 if j == 0 else lerpf(.72, .25, float(j) / n) * lerpf(.8, 1.2, luck[j * 4]))
		var foot := (ground + out * (size * .09 * sqrt(j) * lerpf(1.0, 1.7, luck[j * 4 + 1]) * (2.4 if ball else 1.0))).normalized(); foot *= p.R + p.natural_height(foot)
		var up: Vector3 = (dir + out * way.lean * (.10 * luck[j * 4 + 2] if j == 0 else lerpf(.16, .62, luck[j * 4 + 2]))).normalized(); var fat := lerpf(.75, 1.35, luck[j * 4 + 3]) if not ball else 1.0; var x: Vector3 = up.cross(t).normalized().rotated(up, luck[j * 4] * TAU)
		at[k].append(Transform3D(Basis(x * h * fat, up * h, x.cross(up) * h * fat), foot))
		var q := Pillar.new(); q.foot = foot; q.up = up; q.h = h * (.45 if ball else 1.0); q.w = (.33 if ball else s[0] * fat * 1.02) * h; q.at = at[k][-1]; q.form = k; q.slot = at[k].size() - 1; q.thick = s[0]; pillars.append(q)

func _init(p: Planet) -> void:
	var r := RandomNumberGenerator.new(); r.seed = p.body.seed * 17 + 5; var many := 150; var shapes := []; var at := []
	for s: Array in LOW.shapes + HIGH.shapes:
		var b := _begin(p.body.seed + 300 + shapes.size())
		if s[0] > 0:
			shard(b[0], b[1], Vector3(0, -.22, 0), Vector3.UP, 1.22, s[0], s[2], s[3], s[1])
			for q in 7: var e := q * 2.4; shard(b[0], b[1], Vector3(cos(e) * s[0] * .95, -.02, sin(e) * s[0] * .95 * lerpf(1, s[1], .7)), _out(e, 1.9), b[1].randf_range(.06, .15), b[1].randf_range(.018, .034), 5, 0, 1, true, .12)   # 根もとを囲む子
		else: geode(b[0], b[1], Vector3(0, .13, 0), .30, true)
		shapes.append(_done(b[0], p.body, .05)); at.append([])
	for i in many:
		var y := 1.0 - (i + .5) * 2.0 / many; var a := i * 2.399963 + p.body.seed % 11; var dir := (Vector3(cos(a) * sqrt(1 - y * y), y, sin(a) * sqrt(1 - y * y)) + Vector3(r.randfn(), r.randfn(), r.randfn()) * .05).normalized()
		var grand := i % 9 == 4; var size := r.randf_range(150, 270) if grand else r.randf_range(38, 105)
		_bunch(p, r, dir, i, size, grand, LOW if p.body.gem != 1 else HIGH, at)
	if p.body.gem != 1:   # HIGH の柱は後ろに足す。主の一本 (i = 0) は、1 km 離れた大地の丸みの向こうからも見える高さ。前からある柱の番号と場所を変えない
		var side := CROWN.cross(Vector3.UP).normalized(); var wide := acos(FROM) * 1.05
		for i in HERD:   # まん中ほど混み、背が高い。外へ向かって、まばらに低くなる
			var dir := (CROWN + side.rotated(CROWN, i * 2.399963) * tan(wide * sqrt((i + .2) / HERD))).normalized(); dir = (dir + Vector3(r.randfn(), r.randfn(), r.randfn()) * .012).normalized()
			var w := bloom(p.body, dir); var keep := r.randf() < .10 + .90 * w; var grand := w > .55 and i % 6 == 0; var size := (r.randf_range(230, 400) if i > 0 else 580.0) if grand else lerpf(26, r.randf_range(60, 150), w)
			if keep: _bunch(p, r, dir, i, size, grand, HIGH, at)
	for q in pillars: _enter(q)
	for k in shapes.size():
		if at[k].is_empty(): continue
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = shapes[k]; mm.instance_count = at[k].size(); p.adopt(shapes[k])
		for i in at[k].size(): mm.set_instance_transform(i, at[k][i])
		for q in pillars: if q.form == k: q.many = mm
		var n := MultiMeshInstance3D.new(); n.multimesh = mm; n.name = "柱%d" % k; n.visibility_range_end = Shattered.WIDE; p.add_child(n)

# その柱がかかる升のすべて
static func _cells(q: Pillar) -> Array:
	var top := q.foot + q.up * q.h; var a := ((q.foot.min(top) - Vector3.ONE * (q.w + 8)) / PLOT).floor(); var b := ((q.foot.max(top) + Vector3.ONE * (q.w + 8)) / PLOT).floor(); var out := []
	for x in range(a.x, b.x + 1): for y in range(a.y, b.y + 1): for z in range(a.z, b.z + 1): out.append(Vector3i(x, y, z))
	return out
func _enter(q: Pillar) -> void: for c in _cells(q): _near.get_or_add(c, []).append(q)

# 地形の升 k に棚を並べ、押し返すようにする。遺構と参道、扉のまわりには出さない
func shelve(p: Planet, k: Vector4i, at: Array, mesh: Mesh, root: Node3D) -> void:
	at = at.filter(func(x): return not p.ruin_near(x.origin, 190) and p.doors.all(func(d): return d.position.distance_to(x.origin) > 24)); if at.is_empty(): return
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = mesh; mm.instance_count = at.size(); shelves[k] = []
	for i in at.size():
		mm.set_instance_transform(i, at[i]); var s: float = at[i].basis.y.length(); var q := Pillar.new(); q.foot = at[i].origin; q.up = at[i].basis.y / s; q.h = s * SHELF; q.w = s * .95; q.flat = true; q.at = at[i]; q.slot = i; q.many = mm; q.root = root; _enter(q); shelves[k].append(q)
	var n := MultiMeshInstance3D.new(); n.multimesh = mm; n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; root.add_child(n)
func unshelve(k: Vector4i) -> void:
	for q in shelves.get(k, []): for c in _cells(q): _near[c].erase(q)
	shelves.erase(k)

# pos が柱の中か margin 以内なら、その柱と、軸からの隔たり
func _hit(pos: Vector3, margin: float) -> Array:
	for q: Pillar in _near.get(Vector3i((pos / PLOT).floor()), []):
		var l := pos - q.foot; var t := l.dot(q.up)
		if t < (-2.0 - q.h * 3.4 if q.flat else -q.h * .2) or t > (q.h - .4 if q.flat else q.h + margin): continue
		var w := q.w * (1.0 if q.flat else minf(1.0, (q.h - t) / (q.h * .28) + .12)) + margin; var d := l - q.up * t   # 先は細る
		if d.length_squared() < w * w and not (q.flat and pos.length() > _top(q, pos.normalized()) - .5): return [q, d, w]
	return []

# 棚の上の面の、向き up での高さ
func _top(q: Pillar, up: Vector3) -> float: return (sag.call(up * ((q.h + q.foot.dot(q.up)) / up.dot(q.up)), q.at) as Vector3).length()
# 足もとに棚の上の面があれば、その高さ (星の中心から)。脇から当たっただけでは乗らない
func perch(pos: Vector3) -> float:
	var out := 0.0; var up := pos.normalized()
	for q: Pillar in _near.get(Vector3i((pos / PLOT).floor()), []):
		if not q.flat: continue
		var l := up * ((q.h + q.foot.dot(q.up)) / up.dot(q.up)) - q.foot
		if (l - q.up * l.dot(q.up)).length() < q.w: var top := _top(q, up); if pos.length() > top - .5: out = maxf(out, top)
	return out

# 柱から、地面に沿って押し出す。束の中で挟まれないよう、いちばん近い空きを外へ探す
func push_out(pos: Vector3, margin: float) -> Vector3:
	var hit := _hit(pos, margin)
	if hit.is_empty(): return pos
	var up := pos.normalized(); var r := pos.length(); var side: Vector3 = hit[1].slide(up).normalized() if hit[1].slide(up).length() > .01 else up.cross(Vector3(.3, .8, .5)).normalized(); var need: float = hit[2] - hit[1].length() + .02
	for i in 24:
		var reach := need * (1 + i * .35) + i * i * .12
		for k in 13:   # まっすぐ外、だめなら左右へ少しずつ
			var to := (pos + side.rotated(up, (k + 1 >> 1) * (.5 if k & 1 else -.5)) * reach).normalized() * r
			if _hit(to, margin).is_empty(): return to
	return pos + side * need
