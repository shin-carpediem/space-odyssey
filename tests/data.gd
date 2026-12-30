extends "res://tests/base.gd"
# 銀河・文明・曲の表が、互いに食い違わず揃っていること

func run() -> void:
	title = "銀河"
	var s := Galaxy.systems()
	eq(s.map(func(o): return o.id), [0, 1, 3, 9, 14, 15], "残る星系の番号は、減らす前と同じ")
	eq(s.map(func(o): return o.name), ["銀河中心核", "太陽系", "ミララン", "リゲタイル", "シリディア", "ケルノス"])
	var far := []
	for o in s.slice(2): for b in Galaxy.bodies(o.id, o.name): far.append([b.name, o.id, b.index, b.label()]); check(b.landable(), b.name + " に降りられる")
	eq(far, [["ミララン V", 3, 4, "砂漠惑星"], ["リゲタイル V", 9, 4, "氷雪惑星"], ["シリディア I", 14, 0, "水晶の聖域"], ["ケルノス III", 15, 2, "海洋惑星"]], "太陽系の外の星と、その番号")
	for id in Galaxy.COUNT: check(s.any(func(o): return o.id == id) or Galaxy.bodies(id, "x").is_empty(), "外した星系 %d には何も残らない" % id)
	var ts := {}
	for b in Galaxy.bodies(Galaxy.START, "x"): ts[b.theme] = true
	ts.erase(""); eq(ts.size(), Themes.INFO.size(), "すべての文明が太陽系にある")
	var solar := Galaxy.bodies(Galaxy.START, "")
	check(solar[2].name == "地球")
	eq(solar.map(func(b): return [b.name, b.index]), [["水星", 0], ["金星", 1], ["地球", 2], ["月", 3], ["火星", 4], ["木星", 5], ["エウロパ", 6], ["ガニメデ", 7], ["土星", 8], ["天王星", 9], ["海王星", 11], ["トリトン", 12]], "太陽系の星の番号は、チタニアをなくす前と同じ")
	eq(str(solar.map(func(b): return [b.seed, "%.0v" % b.pos, roundi(b.R), b.ruin, "%.3v" % b.ruin_dir, b.cols])).md5_text(), "c3e9335f7a04e621c1164f219d8cc2da", "太陽系の星の姿も、チタニアをなくす前と同じ")
	title = "住人と敵"
	for k in Themes.INFO: check(Species.of(k).any(func(s): return s.move in ["walk", "hop"]), "街を歩ける住人がいない: " + k)
	for k in Monsters.KINDS:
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
