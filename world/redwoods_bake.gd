extends SceneTree
# 巨木の森の形を作り置く道具。redwoods.gd の形か、森の立つ地面を変えたら動かす: godot --headless --path . -s world/redwoods_bake.gd
func _init() -> void: _go()
func _go() -> void:
	await process_frame
	var p := Planet.new(); p.setup(Galaxy.bodies(Galaxy.START, "x")[2], 1); var n: Node3D = p.wonders.filter(func(q): return q.get_meta("name") == "レッドウッド")[0]
	print("保存 %d" % ResourceSaver.save(Redwoods.build(func(a: float, far := 128.0) -> Array: return Wonders._ground(p, n.transform, a, far)), Redwoods.BAKED, ResourceSaver.FLAG_COMPRESS)); p.rocks.drop(); p.free(); quit()
