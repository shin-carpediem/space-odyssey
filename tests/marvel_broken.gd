extends "res://tests/marvel.gd"
# 技で欠けた異物にも、見えている形のとおりに当たる。欠けた歯車も、触れる手前で止まる
func kinds() -> Array: return ["steam", "ancient"]
func trials() -> void: hurt(); fit(); spin(); walk(); wait(); ram()

# 人の届く高さと、上のほうを、まわりから何度も欠けさせる
func hurt() -> void:
	var w := p.grand; var was := parts.map(func(q): return q.node.mesh); var up := n.position.normalized()
	for i in 8:
		var side := n.basis.x.rotated(up, i * TAU / 8 + .3); var from: Vector3 = n.position + up * [6.0, 45.0][i % 2]; var far: Vector3 = from + side * 200; var way := -side; var d := 400.0
		for q in parts: var h: Dictionary = q.cast(far, way); if not h.is_empty(): d = minf(d, far.distance_to(q.at * (h.position as Vector3)))
		if d < 400: w.strike(far + way * d, 25)
		for k in 20: if not w._busy.is_empty(): w.settle(true)
	for q in parts: q.drop(); q.read(true)   # 欠けている途中の形を裏で読んでいたら、終わりの形を読み直す
	var cut := range(parts.size()).filter(func(i): return parts[i].node.mesh != was[i]).size()
	print("%s 欠けた部品 %d / %d" % [title, cut, parts.size()]); check(cut > 0, "異物が欠ける"); check(parts.size() == 1 or range(1, parts.size()).any(func(i): return parts[i].node.mesh != was[i]), "回る部分も欠ける")

# 描いている面と、当たる面が同じ。どちらかにしかない所は、見えない壁か、すり抜ける穴
func fit() -> void:
	for q in parts:
		var drawn := TriangleMesh.new(); drawn.create_from_faces(q.node.mesh.get_faces()); var bad := 0; var hits := 0; var size: Vector3 = q._mesh.get_aabb().size; var mid: Vector3 = q._mesh.get_aabb().get_center()
		for i in 6000:
			var y := 1 - (i + .5) / 3000; var out := Vector3(cos(i * 2.4) * sqrt(1 - y * y), y, sin(i * 2.4) * sqrt(1 - y * y)); var from := mid + out * size.length(); var way := from.direction_to(mid + size * Vector3(fposmod(i * .7549, 1) - .5, fposmod(i * .5698, 1) - .5, fposmod(i * .3247, 1) - .5) * .9)
			var a := drawn.intersect_ray(from, way); var b: Dictionary = q._tri.intersect_ray(from, way); hits += int(not a.is_empty())
			if a.is_empty() != b.is_empty() or not a.is_empty() and a.position.distance_to(b.position) > .05: bad += 1
		print("%s 見た目との違い %d / %d" % [title, bad, hits]); check(hits > 500 and bad == 0, "当たりが、見えている形と同じ (%d / %d)" % [bad, hits])
