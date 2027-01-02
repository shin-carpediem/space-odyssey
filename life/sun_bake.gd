extends SceneTree
# life/sun_hand.py が彫った手と腕を、読み込みの速い形にする。 godot --headless --path . -s life/sun_bake.gd
func _init() -> void:
	for n: String in ["sun_hand", "sun_arm"]:
		var b := FileAccess.get_file_as_bytes("res://build/sun/%s.bin" % n); var many := b.decode_s32(0); var faces := b.decode_s32(4); var at := 8
		var q := b.slice(at, at + many * 40).to_float32_array(); at += many * 40; var v := PackedVector3Array(); var m := PackedVector3Array(); var uv := PackedVector2Array(); var c := PackedColorArray()
		for i in many:
			v.append(Vector3(q[i * 3], q[i * 3 + 1], q[i * 3 + 2])); var j := many * 3 + i * 3; m.append(Vector3(q[j], q[j + 1], q[j + 2])); j = many * 6 + i * 4; uv.append(Vector2(q[j], q[j + 1])); c.append(Color(q[j + 2], 0, 0))
		var arr := []; arr.resize(Mesh.ARRAY_MAX); arr[Mesh.ARRAY_VERTEX] = v; arr[Mesh.ARRAY_NORMAL] = m; arr[Mesh.ARRAY_TEX_UV] = uv; arr[Mesh.ARRAY_COLOR] = c; arr[Mesh.ARRAY_INDEX] = b.slice(at, at + faces * 4).to_int32_array()
		var mesh := ArrayMesh.new(); mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr); print(n, " ", ResourceSaver.save(mesh, "res://life/%s.res" % n, ResourceSaver.FLAG_COMPRESS))
	quit()
