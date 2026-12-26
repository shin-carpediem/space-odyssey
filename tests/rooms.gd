extends "res://tests/base.gd"

func run() -> void:
	title = "屋内"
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
