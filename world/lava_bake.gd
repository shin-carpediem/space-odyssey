extends SceneTree
# 火山の溶岩の形を作り置く道具。lava.gd の形か、山の形 (peaks.py)、火山の立つ地面を変えたら動かす: godot --headless --path . -s world/lava_bake.gd
func _init() -> void: _go()
func _go() -> void:
	await process_frame
	var p := Planet.new(); p.setup(Galaxy.earth(), 1)
	for who: String in Lava.FORMS:
		var n: Node3D = p.wonders.filter(func(q): return q.get_meta("name") == who)[0]; var m := Wonders._carved("火山", who, func(a: float, far := 128.0) -> Array: return Wonders._ground(p, n.transform, a, far)); m.surface_set_material(0, null)
		if who == "キリマンジャロ": m = _dig(m)
		print("保存 %s %d 頂点 %d 面 %d" % [who, ResourceSaver.save(m, Lava.baked(who), ResourceSaver.FLAG_COMPRESS), m.surface_get_array_len(0), m.surface_get_array_index_len(0) / 3])
	p.rocks.drop(); p.free(); quit()
# 山腹に洞窟を彫る (cellar.py)。uv (Python の道具) が要る
static func _dig(m: ArrayMesh) -> ArrayMesh:
	var a := m.surface_get_arrays(0); var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var c: PackedColorArray = a[Mesh.ARRAY_COLOR]; var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]; var uv2: PackedVector2Array = a[Mesh.ARRAY_TEX_UV2]; var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]; var rest := PackedFloat32Array()
	for i in v.size(): rest.append_array([c[i].r, c[i].g, c[i].b, c[i].a, uv[i].x, uv[i].y, uv2[i].x, uv2[i].y])
	var from := OS.get_cache_dir().path_join("lava_whole.bin"); var to := OS.get_cache_dir().path_join("lava_dug.bin"); var out := FileAccess.open(from, FileAccess.WRITE); out.store_32(v.size()); out.store_32(idx.size())
	for b: PackedByteArray in [v.to_byte_array(), (a[Mesh.ARRAY_NORMAL] as PackedVector3Array).to_byte_array(), rest.to_byte_array(), idx.to_byte_array()]: out.store_buffer(b)
	out.close(); var said := []; var bad := OS.execute("uv", ["run", "-q", "--with", "numpy", "--with", "scipy", "--with", "scikit-image", "python", ProjectSettings.globalize_path("res://world/cellar.py"), from, to], said, true); print(said[0]); assert(bad == 0)
	var b := FileAccess.get_file_as_bytes(to); var n := b.decode_s32(0); var o := 8 + n * 24; rest = b.slice(o, o + n * 32).to_float32_array(); c.resize(n); uv.resize(n); uv2.resize(n)
	for i in n: var k := i * 8; c[i] = Color(rest[k], rest[k + 1], rest[k + 2], rest[k + 3]); uv[i] = Vector2(rest[k + 4], rest[k + 5]); uv2[i] = Vector2(rest[k + 6], rest[k + 7])
	a[Mesh.ARRAY_VERTEX] = b.slice(8, 8 + n * 12).to_vector3_array(); a[Mesh.ARRAY_NORMAL] = b.slice(8 + n * 12, o).to_vector3_array(); a[Mesh.ARRAY_COLOR] = c; a[Mesh.ARRAY_TEX_UV] = uv; a[Mesh.ARRAY_TEX_UV2] = uv2; a[Mesh.ARRAY_INDEX] = b.slice(o + n * 32).to_int32_array(); a[Mesh.ARRAY_TANGENT] = null
	var dug := ArrayMesh.new(); dug.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	for k in m.get_meta_list(): dug.set_meta(k, m.get_meta(k))
	dug.set_meta("whole", idx.size())   # 彫る前の面の数。山の形が古くなっていないかを、テスト (world.gd) が比べる
	return dug
