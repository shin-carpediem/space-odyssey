extends "res://tests/base.gd"
# 太陽系・文明・曲の表が、互いに食い違わず揃っていること

func run() -> void:
	title = "太陽系"
	var ts := {}
	for b in Galaxy.bodies(): ts[b.theme] = true
	ts.erase(""); eq(ts.size(), Themes.INFO.size(), "すべての文明が太陽系にある")
	var solar := Galaxy.bodies()
	eq(solar.filter(func(b): return b.landable()).map(func(b): return b.name), ["金星", "地球", "火星", "エウロパ", "トリトン"], "文明のある星は五つ"); check(solar.all(func(b): return b.landable() and b.theme != ""), "どの星にも降りられ、文明がある")
	eq(Galaxy.earth().name, "地球")
	eq(solar.map(func(b): return [b.name, b.index]), [["金星", 1], ["地球", 2], ["火星", 4], ["エウロパ", 6], ["トリトン", 12]], "残る星の番号は、ほかの星をなくす前と同じ")
	eq(str(solar.map(func(b): return [b.seed, "%.0v" % b.pos, roundi(b.R), "%.3v" % b.ruin_dir, b.cols])).md5_text(), "d9e1eb3a034507da5d7c4c4a6b96f20e", "残る星の姿も、ほかの星をなくす前と同じ。地球の半径だけは、渦巻きの大陸 (Whorl.R) に合わせた値")
	title = "住人と敵"
	for k in ["earth"] + Themes.TOWNS.keys(): check(Species.of(k).any(func(s): return s.move in ["walk", "hop"]), "街を歩ける住人がいない: " + k)
	for k in Monsters.KINDS:
		if k == Monsters.BOSS: continue   # 浮くかけらの体には、骨がない (cairn.gd)
		var body := Monsters.sculpt(k); var sk: Array = body.find_children("*", "Skeleton3D", true, false)
		check(sk.size() == 1 and Species.moves_of(Monsters.KINDS[k][1]).keys().all(func(b): return sk[0].find_bone(b) >= 0), "敵の姿: " + k)
		check(blunt(body.find_children("*", "MeshInstance3D", true, false)[0].mesh) or k == Monsters.VAST, "ツノは生やさない (山の峰は別): " + k)
		body.free()
	title = "読み込みを縮める仕掛け"
	var f := ConfigFile.new(); f.load("res://export_presets.cfg"); var v := Engine.get_version_info(); var js: String = f.get_value("preset.1.options", "html/head_include", "")
	check(js.length() > 1000 and f.get_value("preset.0.options", "html/head_include").ends_with(js), "公開用と確認用の書き出しに、同じ仕掛けが入っている")
	check(js.contains("'v%d.%d.%s.'" % [v.major, v.minor, v.status]), "Godot の版が変わった。README の「読み込みを縮める仕掛け」のとおりに確かめ直す")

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
