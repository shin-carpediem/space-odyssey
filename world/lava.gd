class_name Lava
# 火山を流れる溶岩。火口に湖をため、ふちの低い所から、山の谷に沿って下らせる。水のように別の面を重ねるのではなく、山の面そのものを細かく割って溶岩にするので、技で欠けても宙に残らず、立つ形も一つで済む。
# 山ぜんたいを一つの描き方 (lava.gdshader) で描くので、岩と溶岩の境に継ぎ目がない。面の座標: UV.x 流れの縁から内へ何 m か (外は負) / UV.y 熱さ 0〜1、湖は 2、冷えて固まった古い流れは 0 / UV2.x 赤い筋の中心から横へ何 m か、UV2.y 流れに沿って何 m か

# 名: {file: 作り置き, lake: 湖がふちの何 m 下か, smoke: [煙の高さ, 太さ], steam: 湯気の [高さ, 太さ, これより低い所に立つ, これより高い所に立つ (頂との割合)], old: 古い流れの跡の本数, soot: 縁から外へ焦げる幅, fine: 面の細かさ, tip: 先端の熱さ,
# runs: 流れを、山をひと回りする順に [幅の半分, 止まる高さ (頂との割合), 曲がりくねり, すそで分かれる指の数, 脇へ分かれる枝の数, 途切れない赤い筋が通るか]}
const FORMS := {
	"キリマンジャロ": {"file": "kilimanjaro", "lake": 3.0, "smoke": [620.0, 1.9], "steam": [], "old": 6, "soot": 10.0, "fine": 2.3, "tip": .78,   # いちばん激しい山
		"runs": [[5.4, .10, .30, 3, 0, true], [2.3, .58, .12, 0, 0, false], [4.0, .26, .50, 0, 1, true], [2.9, .42, .22, 0, 0, false], [5.0, .06, .20, 3, 1, true], [2.0, .70, .10, 0, 0, false], [3.4, .18, .38, 0, 0, true]]},
	"富士山": {"file": "fuji", "lake": 3.5, "smoke": [330.0, .75], "steam": [17.0, .17, 1.0, .62], "old": 0, "soot": 3.5, "fine": 1.3, "tip": .12, "runs": [[1.6, .45, .20, 0, 0, true]]},   # 静かな山。雪の中を細く一本だけ流れ、中腹で黒く固まる
	"ガラパゴス諸島": {"file": "galapagos", "lake": 5.0, "smoke": [460.0, 1.5], "steam": [52.0, .38, .02, -1.0], "old": 4, "soot": 10.0, "fine": 2.3, "tip": .95, "runs": [[5.2, -.012, .30, 2, 0, true], [3.9, -.012, .42, 0, 1, true]]}}   # 海へ落ちる山
# キリマンジャロの山腹の洞窟。入口から奥へ [中心, 半径] (cave.gd)。cellar.py の WAY と HALL に合わせ、彫った空洞より少し大きく取る
const CELLAR: Array[Vector4] = [Vector4(-97, 16.6, .2, 4.6), Vector4(-93, 16.4, .5, 4.6), Vector4(-84, 15.5, 4, 4.7), Vector4(-76, 14.9, 3.5, 5), Vector4(-69, 14.8, 0, 6.5), Vector4(-62, 15.4, -2, 10), Vector4(-54, 16.2, -2, 18)]
const HALL := Vector3(-54, 11.6, -2)   # 部屋のまん中の床
const STEP := 1.5            # 流れをたどる歩幅
const REACH := 10.0          # 縁から外へ、岩が焦げて、夜は照らされる幅。細い流れでは soot の幅に縮める
const CELL := 18.0          # 筋を探す升目。いちばん太い流れの、中心から照り返しの端までより広く

# 流れの筋: [[場所, 幅の半分, 熱さ, 向き], …] を並べたもの
class Path:
	var at := PackedVector2Array(); var wide := PackedFloat32Array(); var heat := PackedFloat32Array(); var way := PackedVector2Array(); var vein := false

class Hill:   # 網のままの山の高さ
	var v: PackedVector3Array; var rings: int; var segs: int; var wide: float
	func high(p: Vector2) -> float:
		var r := minf(pow(p.length() / wide, 1 / 1.12) * rings, rings - .001); var a := fposmod(p.angle() / TAU, 1.0) * segs; var i := int(r); var j := int(a) % segs; var k := (j + 1) % segs; var b := a - floorf(a)
		return lerpf(lerpf(v[i * segs + j].y, v[i * segs + k].y, b), lerpf(v[(i + 1) * segs + j].y, v[(i + 1) * segs + k].y, b), r - i)
	func down(p: Vector2) -> Vector2:   # 低い方。網の目より広く見る
		var e := 5.0; return -Vector2(high(p + Vector2(e, 0)) - high(p - Vector2(e, 0)), high(p + Vector2(0, e)) - high(p - Vector2(0, e))) / (2 * e)

# net: 輪と放射の順に並んだ、もとの山の点 (rock の頂点は、同じ点がまとめられて並びが変わる)
static func pour(who: String, rock: ArrayMesh, net: PackedVector3Array, rings: int, segs: int, wide: float) -> ArrayMesh:
	var form: Dictionary = FORMS[who]; var a := rock.surface_get_arrays(0); var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]; var c: PackedColorArray = a[Mesh.ARRAY_COLOR]; var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var hill := Hill.new(); hill.v = net; hill.rings = rings; hill.segs = segs; hill.wide = wide; var rnd := RandomNumberGenerator.new(); rnd.seed = who.hash(); var runs: Array = form.runs
	# 火口のふち: 向きごとに、いちばん高い所
	var crest := []
	for j in segs:
		var best := Vector2(-1e9, 0)
		for i in range(4, 22): var q := net[i * segs + j]; if q.y > best.x: best = Vector2(q.y, Vector2(q.x, q.z).length())
		crest.append(best)
	var top: float = crest.map(func(q): return q.x).max(); var level: float = crest.map(func(q): return q.x).min() - form.lake
	var order := range(segs); order.sort_custom(func(x, y): return crest[x].x < crest[y].x); var mouths := []
	for j: int in order:
		if mouths.size() < runs.size() and mouths.all(func(m): return absf(angle_difference(m * TAU / segs, j * TAU / segs)) > TAU / runs.size() * .62): mouths.append(j)
	mouths.sort(); var paths: Array[Path] = []
	for i in mouths.size():
		var q: Array = runs[i]; var j: int = mouths[i]; var out := Vector2.from_angle(j * TAU / segs); var stop: float = top * q[1]
		var main := _trace(hill, out * (crest[j].y - 7), out, q[0], 1.0, stop, q[2], rnd, form.tip); main.vein = q[5]; paths.append(main); var many := main.at.size()
		for k in int(q[3]):   # すそで、指のように広がる
			var at := many - 26 + k * 4; paths.append(_trace(hill, main.at[at], main.way[at].rotated([-.75, .7, -.35][k]), q[0] * [.62, .7, .5][k], .5, stop * .35 - k, .16, rnd, form.tip))
		for k in int(q[4]):
			var at := int(many * rnd.randf_range(.28, .45)); paths.append(_trace(hill, main.at[at], main.way[at].rotated(rnd.randf_range(.8, 1.0) * (-1 if i % 4 else 1)), q[0] * .5, main.heat[at], stop + top * rnd.randf_range(.08, .2), .3, rnd, form.tip))
	for i in int(form.old):   # 冷えて固まった、古い流れの跡。赤い流れの脇から始まる
		var j: int = mouths[i % mouths.size()]; var turn := j * TAU / segs + rnd.randf_range(.24, .5) * (1 if i % 2 else -1); var out := Vector2.from_angle(turn)
		paths.append(_trace(hill, out * (crest[j].y + rnd.randf_range(8, 34)), out, rnd.randf_range(4, 8), 0.0, top * rnd.randf_range(.0, .3), .3, rnd, 0.0))
	var cells := {}   # 筋の点を、升目ごとに引けるように
	for q in paths.size(): for i in paths[q].at.size():
		var g := Vector2i((paths[q].at[i] / CELL).floor())
		for x in [-1, 0, 1]: for y in [-1, 0, 1]: cells.get_or_add(g + Vector2i(x, y), []).append(Vector2i(q, i))
	var pit: float = crest.map(func(q): return q.y).max()
	var soot: float = form.soot; var fine: float = form.fine; var thin := minf(fine / 2.1, 1)
	# p の所の [縁から内へ何 m か, 熱さ, [赤い筋の横へ何 m か, 流れに沿って何 m か], 描き方に渡す縁からの距離, その熱さ]。流れの外では、古い流れが近くても、照り返しは赤い流れからの距離で決まる
	var field := func(p: Vector2, y: float) -> Array:
		var most := -99.0; var hot := 0.0; var red := -99.0; var glow := 0.0; var vein := Vector2(9, 0); var near := INF
		if p.length() < pit and y < level + 6: most = (level - y) * 2.2; hot = 2.0
		for s: Vector2i in cells.get(Vector2i((p / CELL).floor()), []):
			var t := paths[s.x]; var far := t.at[s.y].distance_to(p); var d := t.wide[s.y] - far
			if t.vein and far < near: near = far; var side := t.way[s.y].cross(p - t.at[s.y]); vein = Vector2(signf(side) * minf(maxf(absf(side), far - 1.5), 9), s.y * STEP + t.way[s.y].dot(p - t.at[s.y]))
			if t.heat[s.y] > 0 and d > red: red = d; glow = t.heat[s.y]
			var over := t.heat[s.y] > 0 and d > 0   # 赤い流れは、古い流れの跡の上を流れる
			if (over and hot == 0) or (d > most and (over or hot == 0 or most <= 0)): most = d; hot = t.heat[s.y]
		red *= REACH / soot; glow *= smoothstep(-REACH, -REACH * .55, red)
		if hot == 0: most = minf(most, -REACH - red)   # 古い流れは、赤い照り返しの届かない所から見え始める。重なると、照り返しが縁で急に切れる
		var edge := most if most > 0 else most * REACH / soot; var lit := most <= 0 and red > -REACH
		return [edge, hot, vein, red if lit else edge, glow if lit else hot]
	# 溶岩とその脇だけ、辺を割って細かくする。割るかどうかは辺ごとに決めるので、隣の面とすき間ができない
	for pass_ in 4:
		var mid := {}; var next := PackedInt32Array()
		var cut := func(i: int, k: int) -> int:
			var key := Vector2i(mini(i, k), maxi(i, k))
			if mid.has(key): return mid[key]
			var at := (v[i] + v[k]) / 2; var far := v[i].distance_to(v[k]); var f: Array = field.call(Vector2(at.x, at.z), at.y); var got := -1
			if far > (fine if f[0] > -3 - far * .5 else 6.0) and f[0] > -REACH - far * .5:
				at -= (n[i] * n[i].dot(at - v[i]) + n[k] * n[k].dot(at - v[k])) * .35   # 角ばらず、まわりの面の向きに沿ってふくらませる
				got = v.size(); v.append(at); n.append((n[i] + n[k]).normalized()); c.append(c[i].lerp(c[k], .5))
			mid[key] = got; return got
		for t in range(0, idx.size(), 3):
			var p := [idx[t], idx[t + 1], idx[t + 2]]; var m := [cut.call(p[0], p[1]), cut.call(p[1], p[2]), cut.call(p[2], p[0])]; var many := m.count(-1)
			if many == 3: next.append_array(p); continue
			if many == 0: next.append_array([p[0], m[0], m[2], m[0], p[1], m[1], m[2], m[1], p[2], m[0], m[1], m[2]]); continue
			while m[0] == -1 or (many == 1 and m[1] == -1): p.append(p.pop_front()); m.append(m.pop_front())   # 割れた辺を先頭に回す
			if many == 2: next.append_array([p[0], m[0], p[2], m[0], p[1], p[2]])
			else: next.append_array([m[0], p[1], m[1], p[0], m[0], m[1], p[0], m[1], p[2]])
		idx = next
	# 高さと色。縁は、固まった黒い土手になって盛り上がり、外へなだらかに消える
	var uv := PackedVector2Array(); uv.resize(v.size()); var uv2 := PackedVector2Array(); uv2.resize(v.size()); var bump := FastNoiseLite.new(); bump.seed = 4; bump.frequency = .09
	for i in v.size():
		var p := Vector2(v[i].x, v[i].z); var f: Array = field.call(p, v[i].y); var d: float = f[0]; var lake := p.length() < pit and v[i].y < level; var rough := bump.get_noise_3dv(v[i])
		uv[i] = Vector2(clampf(f[3], -20, 20), f[4]); uv2[i] = f[2]
		if d < -REACH:   # 苔は、すその谷すじの、湿った所に固まって生える。どこに生えるかは、色の緑みで描き方に伝える
			var pit_ := 0.0; for k in 6: pit_ += hill.high(p + Vector2.from_angle(k * TAU / 6) * 7) / 6
			var green := smoothstep(.0, .9, pit_ - v[i].y + bump.get_noise_3dv(v[i] * 1.3) * 1.5 - .15) * smoothstep(top * .5, top * .22, v[i].y + rough * 14) * smoothstep(-REACH, -REACH - 5, d) * float(form.old > 0); c[i] = c[i].lerp(Color(.12, .22, .07, c[i].a), green); continue
		if lake: v[i].y = level
		else: v[i].y += (smoothstep(-3.2, .4, d) * 1.3 - smoothstep(.6, 3.0, d) * (.9 if f[1] > .35 else .2 if f[1] > 0 else -.5)) * (1 + rough) * thin
		var burnt := smoothstep(-REACH, -1.0, d + rough * 5); c[i] = c[i].lerp(Color(.075, .068, .066, 0), burnt * (.92 if f[1] > 0 else .6)); c[i].a *= 1 - smoothstep(-5.0, -2.0, d + rough * 3)
	n.fill(Vector3.ZERO)
	for t in range(0, idx.size(), 3): var w := (v[idx[t + 2]] - v[idx[t]]).cross(v[idx[t + 1]] - v[idx[t]]); for k in 3: n[idx[t + k]] += w
	for i in n.size(): n[i] = n[i].normalized()
	var wet := PackedVector3Array()   # 湯気の立つ所。雪に触れる所と、海に落ちる所
	if form.steam: for t in paths: if t.vein: for i in range(4, t.at.size(), 5) if form.steam[2] > .1 else [t.at.size() - 1]: var y := hill.high(t.at[i]); if y <= maxf(top * form.steam[2], 0) and y > top * form.steam[3]: wet.append(Vector3(t.at[i].x, maxf(y, 0), t.at[i].y))
	a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_NORMAL] = n; a[Mesh.ARRAY_COLOR] = c; a[Mesh.ARRAY_INDEX] = idx; a[Mesh.ARRAY_TEX_UV] = uv; a[Mesh.ARRAY_TEX_UV2] = uv2; a[Mesh.ARRAY_TANGENT] = null
	var out := ArrayMesh.new(); out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); out.set_meta("lake", level); out.set_meta("steam", wet); return out

# 形は重いので、作り置き (world/lava_bake.gd) を読むだけ。まだなければ、山のままを返す
static func baked(who: String) -> String: return "res://world/lava_%s.res" % FORMS[who].file
static func mesh(who: String) -> ArrayMesh:
	var m: ArrayMesh = load(baked(who)); var a := m.surface_get_arrays(0); m.set_meta("snow", [a[Mesh.ARRAY_INDEX], a[Mesh.ARRAY_COLOR]])
	m.surface_set_material(0, Shape.shader("lava", {"tex": Planet.detail_tex, "ground": load("res://world/ground.png"), "vivid": true})); return m

# 低い方へ、勢いを残しながらたどる。heat が 0 なら、冷えて固まった跡
static func _trace(hill: Hill, from: Vector2, way: Vector2, w: float, heat: float, stop: float, sway: float, rnd: RandomNumberGenerator, tip: float) -> Path:
	var t := Path.new(); var p := from; var y0 := hill.high(from); var wave := rnd.randf() * TAU; var pace := rnd.randf_range(.10, .21)
	for i in 170:
		var y := hill.high(p); var out := p.normalized()
		if i > 8 and y < stop: break
		var fall := hill.down(p); if i > 7: way = (way * .72 + fall.normalized() * .33 + out * .06 + out.orthogonal() * sin(i * pace + wave) * sway).normalized()
		var k := clampf((y0 - y) / maxf(y0 - stop, 1), 0, 1)
		t.at.append(p); t.way.append(way); t.wide.append(w * lerpf(1.0, .74, k) * (1 + .26 * sin(i * .31 + wave * 3) + .12 * sin(i * .83 + wave)) * (1.0 if heat > 0 else smoothstep(-3, 9, i)))
		t.heat.append(heat * maxf(smoothstep(.34, .0, k), .30)); p += way * STEP   # 火口のすぐ下は熱く、中腹は黒い皮をかぶる
	var n := t.at.size(); var last := mini(12, n)
	for i in range(n - last, n): var k := (i - (n - last)) / float(last - 1); t.wide[i] *= (1 + .55 * sin(k * PI * .75)) * sqrt(maxf(1 - pow(k, 6), .2)); if heat > 0: t.heat[i] = lerpf(t.heat[i], tip, k)   # 先は丸くふくらみ、まだ赤い
	return t

# 火口の煙と、雪や海に触れる所の湯気。滝の水煙 (spray) と同じ、いつもこちらを向く板。昇って流れて消えるのは描き方の側 (smoke.gdshader)
static func dress(n: MeshInstance3D) -> void:
	var form: Dictionary = FORMS[n.get_meta("name")]; var wet: PackedVector3Array = n.mesh.get_meta("steam"); n.set_meta("lava", true)   # 音 (sound.gd) が尋ねる
	n.add_child(plume([Vector3(0, n.mesh.get_meta("lake"), 0)], 30, form.smoke, 0.0))
	if wet: n.add_child(plume(Array(wet).map(func(q): return q + Vector3(q.x, 0, q.z).normalized() * (6.0 if form.steam[2] < .1 else 0.0)), 9 if form.steam[2] < .1 else 5, form.steam, 1.0))   # 海の湯気は、溶岩が水に触れる、岸のすぐ外から
# 滝の霧と熱水泉の湯気も、同じ板で描く。glow: 溶岩に照らされる赤み / root: 湯気の立つ水面の半径 / bow: 虹のかかる所 (あれば)
static func plume(from: Array, many: int, size: Array, pale: float, glow := 1.0, root := 0.0, bow: Variant = null) -> MeshInstance3D:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var box := AABB(from[0], Vector3.ZERO)
	for k in from.size():
		box = box.expand(from[k])
		for i in many: for q in [[-1, -1], [1, 1], [1, -1], [-1, -1], [-1, 1], [1, 1]]:
			st.set_uv(Vector2(q[0], q[1])); st.set_color(Color(fposmod(float(i) / many + k * .37, 1), float(i % 2), fposmod(i * .618 + k * .41, 1))); st.add_vertex(from[k])
	if bow != null: for q in [[-1, -1], [1, 1], [1, -1], [-1, -1], [-1, 1], [1, 1]]: st.set_uv(Vector2(q[0], q[1])); st.set_color(Color(0, 0, 0, 0)); st.add_vertex(bow)
	st.set_material(Shape.shader("smoke", {"tex": Planet.detail_tex, "tall": size[0], "wide": size[1], "pale": pale, "glow": glow, "root": root})); var n := MeshInstance3D.new(); n.mesh = st.commit()
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; n.custom_aabb = box.grow(size[0] * .5 + 60 * size[1]); n.custom_aabb.size.y += size[0]; return n
