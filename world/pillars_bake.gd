extends SceneTree
# 武陵源の石柱 (pillars.gd) の形を作り置く道具。ここの形か、石柱の立つ地面を変えたら動かす: godot --headless --path . -s world/pillars_bake.gd
# 柱は、水平に積もった層の積み重ね。層ごとに厚さと張り出しが違い、縦の割れ目は、どの層でも同じ向きを通る
# まん中の柱は中が空いていて、根もとの裂け目から、昇る穴 (aloft.gd) へ入れる。内と外は一枚に閉じた形。面の番号: 0 岩 / 1 裂け目と穴の中
const SEG := 36              # まわりの刻み
const SINK := 24.0           # 根もとを地面に埋める深さ。まわりの地面の高低差より深い
const ROOM := 7.0            # 柱の壁どうしの、いちばん狭い間
const GAP := 1.7; const GATE := 15.0   # 裂け目の、根もとの半幅と、閉じる高さ
const WELL := 6.1            # 穴の半径。上の口では Aloft.HOLE まで狭まる

func _init() -> void: _go()
func _go() -> void:
	await process_frame
	Pillars._mesh = _stub(); var p := Planet.new(); p.setup(Galaxy.earth(), 1)
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var list := _spots(); var hole := _face(list); var inner := SurfaceTool.new(); inner.begin(Mesh.PRIMITIVE_TRIANGLES)
	var host := Column.new(list[0], 70, hole); host.build(st); host.well(inner); host.throat(st, inner)
	for i in range(1, list.size()): Column.new(list[i], 70 + i).build(st)
	for q: SurfaceTool in [st, inner]: q.index(); q.generate_normals()
	var out := inner.commit(st.commit()); out.set_meta("closed", true); out.set_meta("lining", 1); var d := Vector3(cos(hole), 0, sin(hole)); var way: Array[Vector4] = []
	for q: Array in [[14.0, 2.0, 3.2], [6.0, 3.0, 3.8], [0.0, 4.5, 7.6], [0.0, Aloft.MID + 8, 7.6]]: way.append(Vector4(d.x * q[0], q[1], d.z * q[0], q[2]))
	out.set_meta("path", way); out.set_meta("trees", _trees(out, list, p.tree_forms[0].size()))
	_sound_shape(out); print("柱 %d、頂点 %d + %d、木 %d" % [list.size(), out.surface_get_array_len(0), out.surface_get_array_len(1), out.get_meta("trees").size()])
	print("保存 ", ResourceSaver.save(out, Pillars.FILE, ResourceSaver.FLAG_COMPRESS), " ", FileAccess.get_file_as_bytes(Pillars.FILE).size()); p.rocks.drop(); p.free(); quit()

# 星を組み立てる間の、代わりの形
func _stub() -> ArrayMesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for v: Vector3 in [Vector3.ZERO, Vector3.BACK, Vector3.RIGHT]: st.set_normal(Vector3.UP); st.add_vertex(v)
	st.set_material(Themes.mat(Color.GRAY, 0, 0, .95, 7)); return st.commit()
# 閉じた形か: 中と外を合わせ、どの辺も、ちょうど二つの面が逆向きに使う
func _sound_shape(m: ArrayMesh) -> void:
	var big := 0.0; var seen := {}; var f := m.get_faces(); var key := func(v: Vector3) -> Vector3i: return Vector3i((v * 512).round())
	for i in range(0, f.size(), 3):
		big += f[i].dot(f[i + 2].cross(f[i + 1])) / 6
		for k in 3: var a: Vector3i = key.call(f[i + k]); var b: Vector3i = key.call(f[i + (k + 1) % 3]); if a != b: seen[[a, b]] = seen.get([a, b], 0) + 1; seen[[b, a]] = seen.get([b, a], 0) - 1
	for e: Array in seen: if seen[e] > 0: print("  ", Vector3(e[0]) / 512, " - ", Vector3(e[1]) / 512)
	print("閉じていない辺 %d、かさ %.0f m³" % [seen.values().filter(func(n: int) -> bool: return n > 0).size(), big])
# 柱 [x, z, 半径, 高さ]。初めの一本がまん中で、いちばん太い
func _spots() -> Array[Vector4]:
	var out: Array[Vector4] = [Vector4(0, 0, 14.5, 112)]; var r := RandomNumberGenerator.new(); r.seed = 29
	for i in 4000:
		if out.size() == 14: break
		var w := r.randf_range(5, 10.5); var a := r.randf() * TAU; var d := sqrt(r.randf()) * 62; var q := Vector4(cos(a) * d, sin(a) * d, w, r.randf_range(38, 104) * lerpf(.75, 1.0, w / 10.5))
		if out.all(func(o: Vector4) -> bool: return Vector2(o.x - q.x, o.y - q.y).length() > (o.z + w) * 1.16 + ROOM): out.append(q)
	return out
# 裂け目の向き。地面のなだらかな側で、ほかの柱がいちばん離れている所
func _face(list: Array[Vector4]) -> float:
	var best := 0.0; var most := 0.0
	for i in 24:
		var a := deg_to_rad(185 + i * 3); var d := Vector2(cos(a), sin(a)); var free := INF
		for q: Vector4 in list.slice(1): var o := Vector2(q.x, q.y); free = minf(free, (o - d * maxf(o.dot(d), 0)).length() - q.z)
		if free > most: most = free; best = a
	print("裂け目の向き %d°、両わきの空き %.1f m" % [rad_to_deg(best), most]); return best

class Column:
	var seg := SEG; var q: Vector4; var n := FastNoiseLite.new(); var hole: float   # hole: 裂け目の向き。なければ NAN
	var bands := []          # 層 [下, 上, 張り出し, 色, 穴の中での張り出し]
	var joints: Array[float] = []; var cuts := []   # 縦の割れ目の向きと、その隣の面が欠けて引っこむ所 [高さ (柱の高さに対する割合), 深さ (半径に対する割合)]
	func _init(spot: Vector4, sd: int, gate := NAN) -> void:
		q = spot; hole = gate; var r := RandomNumberGenerator.new(); r.seed = sd; n.seed = sd; n.frequency = 1; n.fractal_octaves = 3; r.randf()
		var along := r.randf() * .6; while along < TAU - .35: joints.append(along); along += r.randf_range(.55, 1.5)
		if not is_nan(hole): seg = 54
		for j in joints: cuts.append(range(6).map(func(m: int) -> Array: return [(m + .6 + 1.5 * n.get_noise_2d(j * 31, m * 17.7)) / 6.4, (.015 + 1.5 * n.get_noise_2d(j * 13 + 5, m * 9.1) ** 2) * _loss()]))
		var y := -3.0 if is_nan(hole) else Pillars.FLOOR; var was := .0; bands = [[-SINK, y, 0.0, Color(.43, .37, .30), 0.0]]
		while y < q.w - 1:
			var to := q.w if is_nan(hole) or y >= Aloft.TOP else Aloft.TOP; var thin := r.randf() < .55 or not is_nan(hole) and y < GATE; var thick := minf(r.randf_range(1.2, 3.2) if thin else r.randf_range(4, 11), to - y); if to - y - thick < 1.5: thick = to - y
			var out := r.randf_range(-.045, .03); if was > 0: out = -absf(out)   # 張り出した層の次は、えぐれる
			if not is_nan(hole) and y < GATE: thick *= .5   # 裂け目のまわりは、薄い層が欠けて重なる
			bands.append([y, to if thick == to - y else y + thick, out, Color(.53, .41, .31).lerp(Color(.44, .385, .335), r.randf() * .7 + .15) * r.randf_range(.88, 1.08), r.randf_range(-.5, .55)]); was = out; y = bands[-1][1]
	# まわりの i 番目の向き。裂け目のある柱では、その両わきから始まって、ぐるりと回る。裂け目に近いほど細かく刻む
	func angle(i: int, y: float, r: float) -> float:
		if is_nan(hole): return TAU * posmod(i, seg) / seg
		var t := float(i) / seg; t = lerpf(t, t * t * (3 - 2 * t), .55); return fposmod(lerpf(hole + _edge(y, 0, r), hole + TAU - _edge(y, 1, r), t), TAU)
	func _edge(y: float, side: int, r: float) -> float:   # 裂け目の縁までの角。両わきが別々に欠けている
		return asin(GAP * sqrt(maxf(0, 1 - maxf(y, 0) / GATE)) * (1 + .30 * n.get_noise_2d(y * .8, side * 20.0)) / r)
	# 割れ目のそばの点は、割れ目の上へ寄せる。裂け目の縁は動かさない
	func _snap(a: float, i: int) -> float:
		if not is_nan(hole) and (i == 0 or i == seg): return a
		for j: float in joints: if absf(angle_difference(a, j)) < PI / seg: return j
		return a
	# 層 k の、高さ h (0 下 1 上)、向き i の点
	func at(k: int, h: int, i: int) -> Vector3:
		var high: float = bands[k][h]; var a := _snap(angle(i, high, q.z * .95), i); var d := Vector2(cos(a), sin(a)); if _wide.is_empty(): _wide = range(seg + 1).map(_tame); _close()
		if k + h > 0: high += .25 * n.get_noise_3d(d.x, (k + h) * 3.1, d.y) if k + h < bands.size() else 2.2 * n.get_noise_2d(d.x * 1.4, d.y * 1.4)
		var wide: float = _wide[i][k * 2 + h]; var lean := 1 + high / Galaxy.EARTH_R; return Vector3((q.x + d.x * wide) * lean, high, (q.y + d.y * wide) * lean)   # 高い所ほど外へ。縦の線が星の中心を向く
	# 上の層は、下の層より外へ出ない。張り出しがあると、よじ登る人の頭がつかえて、止まったり落ちたりする。上を引っこめた形と、下を太らせた形の、まん中を取る
	var _wide := []
	func _tame(i: int) -> Array:
		var high := []; var raw := []; for k in bands.size(): for h in 2: high.append(float(bands[k][h])); raw.append(_far(k, h, i))
		var over := func(u: int, v: int) -> float: return (float(high[u]) - float(high[v])) * .02
		var thin := raw.duplicate(); var fat := raw.duplicate()
		for v in raw.size(): for u in v: thin[v] = minf(thin[v], float(thin[u]) + float(over.call(u, v)))
		for u in range(raw.size() - 1, -1, -1): for v in range(u + 1, raw.size()): fat[u] = maxf(fat[u], float(fat[v]) - float(over.call(u, v)))
		return range(raw.size()).map(func(j: int) -> float: return (float(thin[j]) + float(fat[j])) / 2)
	func _close() -> void:   # 裂け目の上では、両わきの縁が一つに閉じる
		if not is_nan(hole): for j in bands.size() * 2: if float(bands[j >> 1][j & 1]) >= GATE: var mid := (float(_wide[0][j]) + float(_wide[seg][j])) / 2; _wide[0][j] = mid; _wide[seg][j] = mid
	func _loss() -> float: return 1.0 if is_nan(hole) else .5   # まん中の柱は、中の穴の分だけ、欠けを浅くする
	func _far(k: int, h: int, i: int) -> float:   # 軸からの遠さ
		var b: Array = bands[k]; var high: float = b[h]; var a := _snap(angle(i, high, q.z * .95), i); var u := clampf((high + SINK) / (q.w + SINK), 0, 1)
		var side: int = posmod(joints.filter(func(j: float) -> bool: return j <= a + 1e-4).size(), joints.size()); var from: float = joints[side - 1]; var half := fposmod(joints[side] - from, TAU) / 2; var off := absf(angle_difference(a, from + half))   # side: 割れ目と割れ目のあいだの、どの面か
		var flat := lerpf(1, minf(cos(half) / cos(minf(off, half)) + .35 * half * half, 1.12), .95); var near := (half - off) * q.z
		var block := .11 * n.get_noise_2d(side * 9.1, 40) + .07 * n.get_noise_2d(side * 7.3, k * 1.3 + side) - .17 * smoothstep(1.0, .0, near) + .22 * _loss()   # 面はほぼ平らで、それぞれ出たり引いたりする。割れ目は、どの層でも同じ所を深く縦に通る
		for c: Array in cuts[side - 1]: block -= float(c[1]) * float((float(b[0]) + float(b[1])) / 2 > float(c[0]) * q.w)   # 面ごとに違う高さで欠けて、段になる
		return q.z * (flat * .97 + float(b[2]) + block) * (1.10 - .10 * smoothstep(0.0, .3, u) - .09 * smoothstep(.8, 1.0, u)) * (1 + .20 * n.get_noise_2d(u * 4.2, 50))
	func dot(k: int, h: int, i: int) -> Array:   # [点, 色]。雨の流れた筋が付く
		var v := at(k, h, i); var d := Vector2(v.x - q.x, v.z - q.y).normalized() * 3.1; var c: Color = bands[k][3]; c *= (.78 + .34 * smoothstep(-.35, .3, n.get_noise_2d(d.x + 9, d.y))) * (1.0 if h else .9) * (.62 if joints.has(_snap(angle(i, bands[k][h], q.z * .95), i)) else 1.0); c.a = 0; return [v, c]
	func build(st: SurfaceTool) -> void:
		var tri := func(a: Array, b: Array, c: Array) -> void: for v: Array in [a, b, c]: st.set_color(v[1]); st.add_vertex(v[0])
		var wall := func(k: int, i: int, m: int) -> void:
			st.set_smooth_group(k * 2); tri.call(dot(k, 0, i), dot(k, 0, m), dot(k, 1, i)); tri.call(dot(k, 1, i), dot(k, 0, m), dot(k, 1, m))
			if k + 1 < bands.size(): st.set_smooth_group(k * 2 + 1); tri.call(dot(k, 1, i), dot(k, 1, m), dot(k + 1, 0, i)); tri.call(dot(k + 1, 0, i), dot(k, 1, m), dot(k + 1, 0, m))   # 次の層との段
		for k in bands.size(): for i in seg: wall.call(k, i, i + 1)
		if not is_nan(hole): wall.call(0, seg, 0)   # 裂け目の下。地面に埋まる
		var last := bands.size() - 1; var moss := Color(.17, .19, .09, 0); var mid := Vector3(q.x, 0, q.y) * (1 + q.w / Galaxy.EARTH_R) + Vector3.UP * (q.w + 1.2); var under := Vector3(q.x, -SINK, q.y); var rock: Color = bands[0][3]; rock.a = 0; var rim := moss.lerp(rock, .6)
		for i in seg:   # 頂は土と苔
			var a := at(last, 1, i); var b := at(last, 1, i + 1); var a1 := mid.lerp(a, .62) + Vector3.UP * .5; var b1 := mid.lerp(b, .62) + Vector3.UP * .5; st.set_smooth_group(9000)
			tri.call([a, rim], [b, rim], [a1, moss]); tri.call([a1, moss], [b, rim], [b1, moss]); tri.call([a1, moss], [b1, moss], [mid, moss])
		st.set_smooth_group(9001); for i in seg + int(not is_nan(hole)): tri.call([at(0, 0, (i + 1) % (seg + 1)), rock], [at(0, 0, i), rock], [under, rock])   # 底も閉じる

	# --- 昇る穴 --- 層は、外の面と同じ高さで区切る。昇るほど、なめらかな円になる
	func bore(k: int, h: int, i: int) -> Vector3:
		var b: Array = bands[k]; var y: float = b[h]; var a := angle(i, y, WELL); var rough := 1 - smoothstep(.25, .9, y / Aloft.TOP); var d := Vector2(cos(a), sin(a)); var end := y <= Pillars.FLOOR or y >= Aloft.TOP
		var wide := maxf(lerpf(Aloft.HOLE, WELL, rough) + rough * (float(b[4]) * .8 + .8 * n.get_noise_3d(d.x * 1.6, k * .9, d.y * 1.6)), Aloft.HOLE)
		if not end: y += rough * .5 * n.get_noise_3d(d.x, (k + h) * 2.3, d.y)
		return Vector3(d.x * wide, y, d.y * wide) * Vector3(1 + y / Galaxy.EARTH_R, 1, 1 + y / Galaxy.EARTH_R)
	static func put(st: SurfaceTool, v: Array) -> void: for w: Vector3 in v: st.set_uv(Vector2(atan2(w.z, w.x) * WELL, w.y)); st.add_vertex(w)
	func well(st: SurfaceTool, to := Aloft.TOP) -> void:
		var all := range(1, bands.size()).filter(func(k: int) -> bool: return bands[k][0] >= Pillars.FLOOR and bands[k][0] < to)
		for k: int in all: for i in seg:
			st.set_smooth_group(k * 2); put(st, [bore(k, 0, i), bore(k, 1, i), bore(k, 0, i + 1)]); put(st, [bore(k, 1, i), bore(k, 1, i + 1), bore(k, 0, i + 1)])
			if k != all[-1]: st.set_smooth_group(k * 2 + 1); put(st, [bore(k, 1, i), bore(k + 1, 0, i), bore(k, 1, i + 1)]); put(st, [bore(k + 1, 0, i), bore(k + 1, 0, i + 1), bore(k, 1, i + 1)])
	const DEEP := 9
	func side_(k: int, h: int, side: int, j: int) -> Vector3:   # 裂け目の壁。j: 0 が外、DEEP が穴。層ごとに出たり引いたりする
		var a := at(k, h, side * seg); var b := bore(k, h, side * seg); var v := a.lerp(b, float(j) / DEEP)
		if j > 0 and j < DEEP and float(bands[k][h]) < GATE - .5: v += (b - a).normalized().cross(Vector3.UP) * (1 - side * 2) * clampf(.9 * n.get_noise_2d(k * 5.3, side * 11.0) + .8 * n.get_noise_3d(j * 1.3, (k + h) * 1.7, side * 7.0), -.7, .35)
		if j > 0 and j < DEEP: v += Vector3(-sin(hole), 0, cos(hole)) * .15 * sin(j * 1.7 + .4)   # 両わきを同じだけずらして、天井と床の合わせ目を、道の真上と真下から外す
		return v
	# 床、天井、裂け目の両わき。両わきと、そこの床は、外の面と同じ岩。奥ほど暗く、低い所は霧の色になじむ
	func throat(st: SurfaceTool, inner: SurfaceTool) -> void:
		var tri := func(k: int, v: Array) -> void: for q_: Array in v: var c: Color = bands[k][3]; var in_ := float(q_[1]) / DEEP; c *= lerpf(.95, .34, pow(in_, .6)); c = c.lerp(Color(.40, .47, .55) * .5, .75 * in_ * exp(-maxf((q_[0] as Vector3).y, 0) / 2.6)); c.a = 0; st.set_color(c); st.add_vertex(q_[0])
		inner.set_smooth_group(9100); for i in seg: put(inner, [bore(1, 0, i), bore(1, 0, i + 1), Vector3(0, Pillars.FLOOR, 0)])
		put(inner, [side_(1, 0, 0, DEEP), Vector3(0, Pillars.FLOOR, 0), side_(1, 0, 1, DEEP)]); st.set_smooth_group(9100)
		for j in DEEP: var a := [side_(1, 0, 0, j), j]; var b := [side_(1, 0, 1, j), j]; var c := [side_(1, 0, 0, j + 1), j + 1]; var d := [side_(1, 0, 1, j + 1), j + 1]; tri.call(1, [a, c, b]); tri.call(1, [b, c, d])
		var high := bands.find_custom(func(b: Array) -> bool: return b[1] == Aloft.TOP); inner.set_smooth_group(9101)
		for i in seg: put(inner, [bore(high, 1, i + 1), bore(high, 1, i), Vector3(0, Aloft.TOP, 0)])
		for k in range(1, bands.size()):
			if bands[k][0] >= GATE: break
			for side in 2: for j in DEEP: for h in 1 if bands[k][1] >= GATE else 2:
				var a := [side_(k, h, side, j), j]; var b := [side_(k, h, side, j + 1), j + 1]; var c := [side_(k + h, 1 - h, side, j), j]; var d := [side_(k + h, 1 - h, side, j + 1), j + 1]
				st.set_smooth_group(9200 + k * 4 + side * 2 + h); tri.call(k, [a, b, c] if side else [a, c, b]); tri.call(k, [c, b, d] if side else [c, d, b])

# 頂と段の、平らな所に立つ木: [形の番号, 姿勢, 柱の番号]。一本の柱には二つの形だけを使い、まとめて描けるようにする
func _trees(m: Mesh, list: Array[Vector4], forms: int) -> Array:
	var tri := m.generate_triangle_mesh(); var r := RandomNumberGenerator.new(); r.seed = 8; var out := []
	for q in list:
		for i in 60 + int(q.z * 18):
			var top := i < 9 + q.z * 2.6; var a := r.randf() * TAU; var l := Vector3(q.x, 0, q.y) * (1 + q.w / Galaxy.EARTH_R) + Vector3(cos(a), 0, sin(a)) * q.z * (sqrt(r.randf()) * .72 if top else r.randf_range(.9, 1.06))
			var hit := tri.intersect_ray(l + Vector3.UP * (q.w + 20 if top else r.randf_range(.25, .9) * q.w), Vector3.DOWN); if hit.is_empty() or (hit.normal as Vector3).y < .6 or (hit.position as Vector3).y < 12: continue
			var at: Vector3 = hit.position; var up := (at + Vector3.UP * Galaxy.EARTH_R).normalized(); var x := up.cross(Vector3(.3, .2, .8)).normalized(); var s := r.randf_range(.34, .8) if top else r.randf_range(.18, .46)
			out.append([(list.find(q) * 2 + r.randi() % 2) % forms, Transform3D(Basis(x, up, x.cross(up)).rotated(up, r.randf() * TAU).scaled_local(Vector3(s, s * r.randf_range(.9, 1.3), s)), at - up * .25), list.find(q)])
	return out
