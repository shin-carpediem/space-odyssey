extends SceneTree
# 火山の溶岩の形を作り置く道具。lava.gd の形か、山の形 (peaks.py)、火山の立つ地面を変えたら動かす: godot --headless --path . -s world/lava_bake.gd
func _init() -> void: _go()
func _go() -> void:
	await process_frame
	var p := Planet.new(); p.setup(Galaxy.bodies(Galaxy.START, "x")[2], 1)
	for who: String in Lava.FORMS:
		var n: Node3D = p.wonders.filter(func(q): return q.get_meta("name") == who)[0]; var m := Wonders._carved("火山", who, func(a: float, far := 128.0) -> Array: return Wonders._ground(p, n.transform, a, far)); m.surface_set_material(0, null)
		print("保存 %s %d 頂点 %d 面 %d" % [who, ResourceSaver.save(m, Lava.baked(who), ResourceSaver.FLAG_COMPRESS), m.surface_get_array_len(0), m.surface_get_array_index_len(0) / 3])
	p.rocks.drop(); p.free(); quit()
