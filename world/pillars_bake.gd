extends SceneTree
# 武陵源の石柱 (pillars.gd) の形を作り置く道具。ここの形か、石柱の立つ地面を変えたら動かす: godot --headless --path . -s world/pillars_bake.gd
# 柱は、水平に積もった層の積み重ね。層ごとに厚さと張り出しが違い、縦の割れ目は、どの層でも同じ向きを通る
const SEG := 36              # まわりの刻み
const SINK := 24.0           # 根もとを地面に埋める深さ。まわりの地面の高低差より深い
const ROOM := 7.0            # 柱の壁どうしの、いちばん狭い間

func _init() -> void: _go()
func _go() -> void:
	await process_frame
	Pillars._mesh = _stub(); var p := Planet.new(); p.setup(Galaxy.earth(), 1)
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var list := _spots()
	for i in list.size(): Column.new(list[i], 70 + i).build(st)
	st.index(); st.generate_normals()
	var out := st.commit(); out.set_meta("closed", true)
	out.set_meta("trees", _trees(out, list, p.tree_forms[0].size()))
	_sound_shape(out); print("柱 %d、頂点 %d、木 %d" % [list.size(), out.surface_get_array_len(0), out.get_meta("trees").size()])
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
class Column:
	var q: Vector4; var n := FastNoiseLite.new()
	var bands := []          # 層 [下, 上, 張り出し, 色]
	var joints: Array[float] = []; var cuts := []   # 縦の割れ目の向きと、その隣の面が欠けて引っこむ所 [高さ (柱の高さに対する割合), 深さ (半径に対する割合)]
	func _init(spot: Vector4, sd: int) -> void:
		q = spot; var r := RandomNumberGenerator.new(); r.seed = sd; n.seed = sd; n.frequency = 1; n.fractal_octaves = 3; r.randf()
		var along := r.randf() * .6; while along < TAU - .35: joints.append(along); along += r.randf_range(.55, 1.5)
		for j in joints: cuts.append(range(6).map(func(m: int) -> Array: return [(m + .6 + 1.5 * n.get_noise_2d(j * 31, m * 17.7)) / 6.4, (.015 + 1.5 * n.get_noise_2d(j * 13 + 5, m * 9.1) ** 2) * _loss()]))
		var y := -3.0; var was := .0; bands = [[-SINK, y, 0.0, Color(.43, .37, .30)]]
		while y < q.w - 1:
			var to := q.w; var thin := r.randf() < .55; var thick := minf(r.randf_range(1.2, 3.2) if thin else r.randf_range(4, 11), to - y); if to - y - thick < 1.5: thick = to - y
			var out := r.randf_range(-.045, .03); if was > 0: out = -absf(out)   # 張り出した層の次は、えぐれる
			bands.append([y, to if thick == to - y else y + thick, out, Color(.53, .41, .31).lerp(Color(.44, .385, .335), r.randf() * .7 + .15) * r.randf_range(.88, 1.08)]); r.randf(); was = out; y = bands[-1][1]
	# まわりの i 番目の向き
	func angle(i: int) -> float: return TAU * (i % SEG) / SEG
	# 割れ目のそばの点は、割れ目の上へ寄せる
	func _snap(a: float) -> float:
		for j: float in joints: if absf(angle_difference(a, j)) < PI / SEG: return j
		return a
	# 層 k の、高さ h (0 下 1 上)、向き i の点
	func at(k: int, h: int, i: int) -> Vector3:
		var high: float = bands[k][h]; var a := _snap(angle(i)); var d := Vector2(cos(a), sin(a)); if _wide.is_empty(): _wide = range(SEG + 1).map(_tame)
		if k + h > 0: high += .25 * n.get_noise_3d(d.x, (k + h) * 3.1, d.y) if k + h < bands.size() else 2.2 * n.get_noise_2d(d.x * 1.4, d.y * 1.4)
		var wide: float = _wide[i][k * 2 + h]; var lean := 1 + high / 4000; return Vector3((q.x + d.x * wide) * lean, high, (q.y + d.y * wide) * lean)   # 高い所ほど外へ。縦の線が星の中心を向く
	# 上の層は、下の層より外へ出ない。張り出しがあると、よじ登る人の頭がつかえて、止まったり落ちたりする。上を引っこめた形と、下を太らせた形の、まん中を取る
	var _wide := []
	func _tame(i: int) -> Array:
		var high := []; var raw := []; for k in bands.size(): for h in 2: high.append(float(bands[k][h])); raw.append(_far(k, h, i))
		var over := func(u: int, v: int) -> float: return (float(high[u]) - float(high[v])) * .02
		var thin := raw.duplicate(); var fat := raw.duplicate()
		for v in raw.size(): for u in v: thin[v] = minf(thin[v], float(thin[u]) + float(over.call(u, v)))
		for u in range(raw.size() - 1, -1, -1): for v in range(u + 1, raw.size()): fat[u] = maxf(fat[u], float(fat[v]) - float(over.call(u, v)))
		return range(raw.size()).map(func(j: int) -> float: return (float(thin[j]) + float(fat[j])) / 2)
	func _loss() -> float: return .5 if q.z > 14 else 1.0   # いちばん太い柱は、欠けを浅くする
	func _far(k: int, h: int, i: int) -> float:   # 軸からの遠さ
		var b: Array = bands[k]; var high: float = b[h]; var a := _snap(angle(i)); var u := clampf((high + SINK) / (q.w + SINK), 0, 1)
		var side: int = posmod(joints.filter(func(j: float) -> bool: return j <= a + 1e-4).size(), joints.size()); var from: float = joints[side - 1]; var half := fposmod(joints[side] - from, TAU) / 2; var off := absf(angle_difference(a, from + half))   # side: 割れ目と割れ目のあいだの、どの面か
		var flat := lerpf(1, minf(cos(half) / cos(minf(off, half)) + .35 * half * half, 1.12), .95); var near := (half - off) * q.z
		var block := .11 * n.get_noise_2d(side * 9.1, 40) + .07 * n.get_noise_2d(side * 7.3, k * 1.3 + side) - .17 * smoothstep(1.0, .0, near) + .22 * _loss()   # 面はほぼ平らで、それぞれ出たり引いたりする。割れ目は、どの層でも同じ所を深く縦に通る
		for c: Array in cuts[side - 1]: block -= float(c[1]) * float((float(b[0]) + float(b[1])) / 2 > float(c[0]) * q.w)   # 面ごとに違う高さで欠けて、段になる
		return q.z * (flat * .97 + float(b[2]) + block) * (1.10 - .10 * smoothstep(0.0, .3, u) - .09 * smoothstep(.8, 1.0, u)) * (1 + .20 * n.get_noise_2d(u * 4.2, 50))
	func dot(k: int, h: int, i: int) -> Array:   # [点, 色]。雨の流れた筋が付く
		var v := at(k, h, i); var d := Vector2(v.x - q.x, v.z - q.y).normalized() * 3.1; var c: Color = bands[k][3]; c *= (.78 + .34 * smoothstep(-.35, .3, n.get_noise_2d(d.x + 9, d.y))) * (1.0 if h else .9) * (.62 if joints.has(_snap(angle(i))) else 1.0); c.a = 0; return [v, c]
	func build(st: SurfaceTool) -> void:
		var tri := func(a: Array, b: Array, c: Array) -> void: for v: Array in [a, b, c]: st.set_color(v[1]); st.add_vertex(v[0])
		var wall := func(k: int, i: int, m: int) -> void:
			st.set_smooth_group(k * 2); tri.call(dot(k, 0, i), dot(k, 0, m), dot(k, 1, i)); tri.call(dot(k, 1, i), dot(k, 0, m), dot(k, 1, m))
			if k + 1 < bands.size(): st.set_smooth_group(k * 2 + 1); tri.call(dot(k, 1, i), dot(k, 1, m), dot(k + 1, 0, i)); tri.call(dot(k + 1, 0, i), dot(k, 1, m), dot(k + 1, 0, m))   # 次の層との段
		for k in bands.size(): for i in SEG: wall.call(k, i, i + 1)
		var last := bands.size() - 1; var moss := Color(.17, .19, .09, 0); var mid := Vector3(q.x, 0, q.y) * (1 + q.w / 4000) + Vector3.UP * (q.w + 1.2); var under := Vector3(q.x, -SINK, q.y); var rock: Color = bands[0][3]; rock.a = 0; var rim := moss.lerp(rock, .6)
		for i in SEG:   # 頂は土と苔
			var a := at(last, 1, i); var b := at(last, 1, i + 1); var a1 := mid.lerp(a, .62) + Vector3.UP * .5; var b1 := mid.lerp(b, .62) + Vector3.UP * .5; st.set_smooth_group(9000)
			tri.call([a, rim], [b, rim], [a1, moss]); tri.call([a1, moss], [b, rim], [b1, moss]); tri.call([a1, moss], [b1, moss], [mid, moss])
		st.set_smooth_group(9001); for i in SEG: tri.call([at(0, 0, (i + 1) % (SEG + 1)), rock], [at(0, 0, i), rock], [under, rock])   # 底も閉じる

# 頂と段の、平らな所に立つ木: [形の番号, 姿勢, 柱の番号]。一本の柱には二つの形だけを使い、まとめて描けるようにする
func _trees(m: Mesh, list: Array[Vector4], forms: int) -> Array:
	var tri := m.generate_triangle_mesh(); var r := RandomNumberGenerator.new(); r.seed = 8; var out := []
	for q in list:
		for i in 60 + int(q.z * 18):
			var top := i < 9 + q.z * 2.6; var a := r.randf() * TAU; var l := Vector3(q.x, 0, q.y) * (1 + q.w / 4000) + Vector3(cos(a), 0, sin(a)) * q.z * (sqrt(r.randf()) * .72 if top else r.randf_range(.9, 1.06))
			var hit := tri.intersect_ray(l + Vector3.UP * (q.w + 20 if top else r.randf_range(.25, .9) * q.w), Vector3.DOWN); if hit.is_empty() or (hit.normal as Vector3).y < .6 or (hit.position as Vector3).y < 12: continue
			var at: Vector3 = hit.position; var up := (at + Vector3.UP * 4000).normalized(); var x := up.cross(Vector3(.3, .2, .8)).normalized(); var s := r.randf_range(.34, .8) if top else r.randf_range(.18, .46)
			out.append([(list.find(q) * 2 + r.randi() % 2) % forms, Transform3D(Basis(x, up, x.cross(up)).rotated(up, r.randf() * TAU).scaled_local(Vector3(s, s * r.randf_range(.9, 1.3), s)), at - up * .25), list.find(q)])
	return out
