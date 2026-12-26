extends SceneTree
# 実行: godot --headless --path . -s test.gd
func _init() -> void:
	var s := Galaxy.systems()
	assert(s.size() == Galaxy.COUNT and s[7].name == Galaxy.systems()[7].name, "決定的生成")
	# 初期航続距離で到達できる範囲に、中心核と十分な数の遺構があること
	var seen := {Galaxy.START: 0}
	var q := [Galaxy.START]
	while not q.is_empty():
		var a: int = q.pop_front()
		for o in s:
			if not seen.has(o.id) and o.pos.distance_to(s[a].pos) <= 110:
				seen[o.id] = seen[a] + 1
				q.append(o.id)
	var ruins := 0
	for id in seen:
		if id == 0: continue
		var bs := Galaxy.bodies(id, "x")
		assert(bs[0].type in Galaxy.LANDABLE, "燃料を採れる惑星が必ずある")
		for b in bs: ruins += int(b.get("ruin", false))
	print("到達可能 %d/%d 星系, 中心核まで %s 回, 遺構 %d" % [seen.size(), s.size(), seen.get(0), ruins])
	assert(seen.has(0) and ruins > 50)
	# 描画メッシュと当たり判定の高さが一致すること
	var p := Planet.new()
	p.setup(Galaxy.bodies(Galaxy.START, "x")[2], 1, {})
	var m := p._build(Vector4i(2, p.max_depth, 3, 5))
	var v: Vector3 = m.v[13 * Planet.W + 13]
	assert(absf(v.length() - p.R - p.height(v.normalized())) < .05, "地形の高さ")
	assert(m.n[13 * Planet.W + 13].dot(v.normalized()) > 0, "法線が外向き")
	p.free()
	print("OK")
	quit()
