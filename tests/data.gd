extends "res://tests/base.gd"
# 銀河・文明・曲の表が、互いに食い違わず揃っていること

func run() -> void:
	title = "銀河"
	var s := Galaxy.systems()
	check(s.size() == Galaxy.COUNT and s[7].name == Galaxy.systems()[7].name, "決定的生成")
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
		check(bs[0].type in Body.LANDABLE, "燃料を採れる惑星が必ずある")
		for b in bs: ruins += int(b.ruin)
	print("到達可能 %d/%d 星系, 中心核まで %s 回, 遺構 %d" % [seen.size(), s.size(), seen.get(0), ruins])
	check(seen.has(0) and ruins > 8)
	# 全文明が太陽系とその隣(初期航続)だけで揃うこと
	var ts := {}
	for o in s:
		if o.id == 0 or o.pos.distance_to(s[Galaxy.START].pos) > 110: continue
		for b in Galaxy.bodies(o.id, "x"): ts[b.theme] = true
	ts.erase("")
	check(ts.size() == Themes.INFO.size(), "近場の文明 %d" % ts.size())
	var solar := Galaxy.bodies(Galaxy.START, "")
	check(solar[2].name == "地球")
	title = "住人と敵"
	for k in Themes.INFO: check(Species.of(k).any(func(s): return s.move in ["walk", "hop"]), "街を歩ける住人がいない: " + k)
	for k in Monsters.KINDS:
		var body := Monsters.sculpt(k); var sk: Array = body.find_children("*", "Skeleton3D", true, false)
		check(sk.size() == 1 and Species.moves_of(Monsters.KINDS[k][1]).keys().all(func(b): return sk[0].find_bone(b) >= 0), "敵の姿: " + k)
		check(blunt(body.find_children("*", "MeshInstance3D", true, false)[0].mesh) or k == Monsters.VAST, "ツノは生やさない (山の峰は別): " + k)
		body.free()

# 体のいちばん上が、細く尖っていない。上から 3% の高さにある頂点を、横に離れた塊に分け、どの塊にも幅がある
func blunt(m: Mesh) -> bool:
	var v: PackedVector3Array = m.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]; var box := m.get_aabb(); var xs := []
	for q in v: if q.y > box.end.y - box.size.y * .03: xs.append(q)
	xs.sort_custom(func(a, b): return a.x < b.x); var from := 0
	for i in range(1, xs.size() + 1):
		if i < xs.size() and xs[i].x - xs[i - 1].x < .1: continue
		var zs := xs.slice(from, i).map(func(q): return q.z); if maxf(xs[i - 1].x - xs[from].x, zs.max() - zs.min()) < .2: return false
		from = i
	return true
