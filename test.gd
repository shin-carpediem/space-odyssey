extends SceneTree
# 実行: godot --headless --path . -s test.gd
var failed := 0

# assert は失敗時に終了せず止まるため、記録して最後に終了コードで返す
func check(ok: bool, what := "") -> void:
	if not ok:
		failed += 1
		printerr("NG: ", what)

func _init() -> void:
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
		check(bs[0].type in Galaxy.LANDABLE, "燃料を採れる惑星が必ずある")
		for b in bs: ruins += int(b.get("ruin", false))
	print("到達可能 %d/%d 星系, 中心核まで %s 回, 遺構 %d" % [seen.size(), s.size(), seen.get(0), ruins])
	check(seen.has(0) and ruins > 50)
	# 全文明が太陽系とその隣(初期航続)だけで揃うこと
	var ts := {}
	for o in s:
		if o.id == 0 or o.pos.distance_to(s[Galaxy.START].pos) > 110: continue
		for b in Galaxy.bodies(o.id, "x"): ts[b.get("theme", "")] = true
	ts.erase("")
	check(ts.size() == Themes.INFO.size(), "近場の文明 %d" % ts.size())
	var solar := Galaxy.bodies(Galaxy.START, "")
	check(solar[2].name == "地球")
	# 描画メッシュと当たり判定の高さが一致すること
	var p := Planet.new()
	p.setup(Galaxy.bodies(Galaxy.START, "x")[2], 1, {})
	var m := p._build(Vector4i(2, p.max_depth, 3, 5))
	var v: Vector3 = m.v[13 * Planet.W + 13]
	check(absf(v.length() - p.R - p.height(v.normalized())) < .05, "地形の高さ")
	check(m.n[13 * Planet.W + 13].dot(v.normalized()) > 0, "法線が外向き")
	# 地球: 陸と海の位置、都市が平らで海より上、建物に埋まらない
	check(p._raw_height(Planet.latlon(45, 90)) > 0 and p._raw_height(Planet.latlon(0, -150)) < 0, "大陸の位置")
	p._build_cities()
	for c in p.cities:
		var e: Vector3 = p._on_city(c, 150, 90).origin
		check(absf(e.length() - p.R - p.height(e.normalized())) < .1 and c.h > p.sea + 5, "都市の敷地")
	var c0: Dictionary = p.cities[0]
	var inside: Vector3 = p._on_city(c0, 3, 4).origin
	check(p.push_out(inside, 1).distance_to(inside) > 5 and p.push_out(p._on_city(c0, 17, 60).origin, .6) == p._on_city(c0, 17, 60).origin, "建物の当たり判定")
	# 屋内: 全世界の全種類の部屋で、入口から住人・宝箱・エレベーターまで歩いて行けること
	for t in Themes.INFO:
		for va in [[false, false, false], [false, true, false], [true, true, false], [false, true, true]]:
			for sd in 4:
				var o := Interiors.build(t, va[0], va[1], va[2], sd, true)
				var start: Vector3 = o.door - Vector3(0, 0, 1)
				var goals := [start]
				if o.lift != null: goals.append(o.lift + Vector3(0, 0, 1))
				if o.chest != null: goals.append(o.chest)
				for n in o.people: goals.append(n.n.position)
				var ok := {}
				var qq := [Vector2i(0, roundi(start.z * 2))]
				ok[qq[0]] = true
				while not qq.is_empty():
					var a: Vector2i = qq.pop_back()
					for dd in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
						if not ok.has(a + dd) and Interiors.free_at(o, Vector3(a.x + dd.x, 0, a.y + dd.y) * .5, .35):
							ok[a + dd] = true; qq.append(a + dd)
				for goal in goals:
					check(ok.keys().any(func(k): return Vector3(k.x * .5, 0, k.y * .5).distance_to(goal) < 1.9), "%s %s %d で到達不可 %s" % [t, va, sd, goal])
				o.root.free()
	p.free()
	print("OK" if failed == 0 else "NG %d 件" % failed)
	quit(mini(failed, 1))
