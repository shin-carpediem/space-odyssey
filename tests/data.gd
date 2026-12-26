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
	check(seen.has(0) and ruins > 50)
	# 全文明が太陽系とその隣(初期航続)だけで揃うこと
	var ts := {}
	for o in s:
		if o.id == 0 or o.pos.distance_to(s[Galaxy.START].pos) > 110: continue
		for b in Galaxy.bodies(o.id, "x"): ts[b.theme] = true
	ts.erase("")
	check(ts.size() == Themes.INFO.size(), "近場の文明 %d" % ts.size())
	var solar := Galaxy.bodies(Galaxy.START, "")
	check(solar[2].name == "地球")
	title = "曲"
	# 音楽: すべての場所に曲があり、ファイルが読めること
	for k in Themes.INFO.keys() + Body.LANDABLE: check(Music.PLACE.has(k), "曲がない: " + k)
	for k in Themes.INFO: check(Species.of(k).any(func(s): return s.move in ["walk", "hop"]), "街を歩ける住人がいない: " + k)
	for k in Monsters.KINDS:
		var body := Monsters.sculpt(k); var sk: Array = body.find_children("*", "Skeleton3D", true, false)
		check(sk.size() == 1 and Species.moves_of(Monsters.KINDS[k][1]).keys().all(func(b): return sk[0].find_bone(b) >= 0), "敵の姿: " + k)
		body.free()
	for n in Music.PLACE.values(): check(Music.TITLE.has(n), "曲名がない: " + n)
	for n in Music.TITLE:
		var o := AudioStreamOggVorbis.load_from_file(Music.path(n))
		check(o != null and o.get_length() > 40, "曲が読めない: " + n)
