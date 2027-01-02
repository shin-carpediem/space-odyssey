extends "res://tests/play.gd"
# セーブ: 往復・古い形式・壊れたファイル。保存形式を変えると既存の記録が読めなくなる
const PATH := "user://save.json"
const KEYS := ["version", "broken", "craters", "trenches", "wrecks", "bites"]

func run() -> void:
	var home := OS.get_environment("SO_TEST_HOME")
	if home == "" or not OS.get_user_data_dir().begins_with(home):
		check(false, "本物のセーブを守るため tests/run.sh から実行すること"); return
	title = "往復"
	await boot(true)
	var j: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	var ks := j.keys(); ks.sort(); var want := KEYS.duplicate(); want.sort()
	eq(ks, want, "保存する項目")
	g.progress.scars.broken["1:2:42"] = true
	g.progress.save()
	await boot(true)
	check(g.progress.scars.broken.has("1:2:42"), "記録が戻る")
	check(not FileAccess.file_exists(PATH + ".tmp"), "一時ファイルが残らない")
	title = "以前の形式"   # クリスタルや図鑑があった頃の記録
	write('{"sys":14,"crystals":31,"upg":{"range":1},"relics":["1:3"],"visited":{"1":true,"14":true},"collected":{},"fauna":{"earth:イヌ":true},"hunts":12}')
	await boot(true)
	eq(g.near.body.name, "地球", "いまは使わない項目があっても読める")
	title = "宇宙が開いていた頃の記録"   # ほかの星、銀河の中心 (0)、もっと前になくなった星系で終えたセーブ
	var kept := {"tree:7:1:0:5:5:3": true, "rock:1:4:2:3:4:1": true, "tree:1:2:2:23:57:3": true}
	await boot(false, false); var began: Vector3 = g.walker.pos - g.near.position
	for id in [0, 1, 3, 7, 14]:
		write(JSON.stringify({"version": 1, "sys": id, "visited": {"0": true, "1": true, "14": true}, "broken": kept, "wards": {"1:3:0": true, "1:2:1": true}, "craters": {"14:0": [[0, 1, 0, 20, 8]], "1:4": [[0, 1, 0, 20, 8]], "1:2": [[-.179, .804, -.567, 20, 8]]}}))
		await boot(true, false)
		check(g.mode == g.Mode.WALK and g.near.body.name == "地球" and (g.walker.pos - g.near.position).distance_to(began) < 1, "星系 %d での記録は、東京のすぐ外から始まる" % id)
		var after: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		check(g.near.craters.is_empty() and g.progress.scars.broken.size() == 2 and not g.progress.scars.broken.has("tree:1:2:2:23:57:3") and g.progress.scars.craters.size() == 2 and not g.progress.scars.craters.has("1:2"), "地面の替わった地球の傷だけを捨て、ほかの星の傷は残る"); check(not after.has("wards") and g.monsters.lairs(g.near).size() == g.near.ruins.size() + g.near.dwellers.size(), "番人を倒した前の記録は、読まずに捨てる。番人はみないる")
		g.progress.save(); check(not (JSON.parse_string(FileAccess.get_file_as_string(PATH)) as Dictionary).has("wards"), "保存し直しても、番人の記録は書かない")
	title = "なくした星の記録"   # どの星 (0〜12) にも、番人、野、遺構の欠け、穴、溝、もう無い街の物の記録がある
	var all := {"version": 1, "sys": 1, "broken": {}, "wards": {}, "craters": {}, "trenches": {}, "wrecks": {}, "bites": {}}
	for i in 13:
		if i == Galaxy.EARTH: continue
		var key := "1:%d" % i; all.broken["rock:%s:2:3:4:1" % key] = true; all.broken["%s%s:0:5" % [City.MARK, key]] = true
		for n in 5: all.wards["%s:%d" % [key, n]] = true
		all.craters[key] = [[0, 1, 0, 20, 8]]; all.wrecks[key] = [[0, 1, 0, 20]]; all.bites[key + ":ruin:4"] = [[0, 5, 0, 3, 1, 0, 0, 0, 1]]; all.bites[key + ":wonder:2"] = [[0, 5, 0, 3, 1, 0, 0, 0, 1]]
	write(JSON.stringify(all)); await boot(true, false); check(g.on_foot() and g.near.body.name == "地球" and g.near.craters.is_empty() and g.progress.save_enabled, "地球で始まり、地球には傷がない")
	g.progress.save(); var again: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	eq([again.has("wards"), again.broken.size(), again.craters.size(), again.wrecks.size(), again.bites.size()], [false, 12, 12, 12, 24], "野の記録は、保存し直しても残る。無い街の物と、番人の記録だけが消える")

	write('{"sys":1,"visited":{"1":true},"broken":{"tree:1:2:2:23:57:3":true},"craters":{"1:2":[[-0.179,0.804,-0.567,20,8]]}}')   # 山に谷が刻まれる前の、地球での記録
	await boot(true, false); var stood := true
	for i in 60: await frames(1); var at: Vector3 = g.walker.pos - g.near.position; stood = stood and absf(at.length() - g.near.R - g.near.wade(at.normalized())) < .7
	check(g.mode == g.Mode.WALK and stood, "以前の記録でも、地中や空中ではなく地面から始まる")

	title = "始まる場所"   # 記録に場所はない。初めてでも続きでも、東京のすぐ外から始まる
	var spot := func() -> Vector3: return g.walker.pos - g.near.position
	await boot(false, false); var first: Vector3 = spot.call(); var tokyo: Vector3 = g.near.cities[0].center
	write('{"version":3,"sys":1,"visited":{"1":true,"9":true},"broken":{"tree:1:2:2:23:57:3":true,"xb:1:2:0:0":true},"wards":{"1:3:0":true},"craters":{"1:4":[[0,1,0,20,8]]},"wrecks":{"1:4":[[0,1,0,20]]}}')
	await boot(true, false); check(spot.call().distance_to(first) < 1, "続きも、初めてと同じ所から %.2f m" % spot.call().distance_to(first))
	check(g.progress.scars.broken.has("tree:1:2:2:23:57:3") and g.progress.scars.craters["1:4"].size() == 1 and g.progress.scars.wrecks["1:4"].size() == 1, "傷跡が残る")
	for q in [["そばの穴", 60.0, 100.0, 30.0], ["東京をめぐる大きな穴", 0.0, 576.0, 173.0]]:   # 始まる所がえぐれていたら、別の側か、次の街から
		var d: Vector3 = first.normalized() if q[1] > 0 else tokyo
		write(JSON.stringify({"version": 3, "sys": 1, "visited": {"1": true}, "craters": {"1:2": [[d.x, d.y, d.z, q[2], q[3]]]}})); await boot(true, false)
		check(not g.near.in_crater(spot.call()) and g.near.cities.slice(0, 1 if q[1] > 0 else 99).any(func(c): return g.near.overlooks(spot.call().normalized(), c)), q[0] + ": 始まる所は街の見える所で、えぐれずに残る")
		for c in g.near.craters: c.kept.assign(c.kept.filter(func(k): return k is City))   # 足もとの守りがない所でも、逃げ場を選べるか
		g._start_by_city(); var at: Vector3 = spot.call(); var dir := at.normalized(); var near: City = g.near.cities.reduce(func(a, b): return a if a.distance(dir) < b.distance(dir) else b)
		check(at.distance_to(first) > 20 and not g.magic.hushed() and g.near.overlooks(dir, near) and (near == g.near.cities[0]) == (q[1] > 0), "%s: 立てて街の見える所から始まる (%s)" % [q[0], near.title])

	title = "渦巻きの大陸になる前の記録"   # 地球の野の傷は捨て、ほかの星の傷は残る。自然遺産と遺構の欠けは、移った先に付く
	var still := [-.179, .804, -.567]; var sea := [0, 1, 0]; var old := {"broken": {"tree:1:2:2:23:57:3": true, "tree:1:2:0:5:5:3": true, "rock:1:2:0:5:5:3": true, "rock:7:2:0:5:5:3": true}, "craters": {"1:2": [still + [20, 8], sea + [20, 8]]}, "wrecks": {"1:2": [sea + [20], still + [20]]},
		"trenches": {"1:2": [still + [-.178, .805, -.566, 6, 3], still + sea + [6, 3]]}, "bites": {"1:2:wonder:サガルマータ": [[0, 30, .3, 20, 7, 0, 0, 1, .5]], "1:2:ruin:1": [[36.5, 5, 0, 3, 7, -1, 0, 0, .5]]}}
	write(JSON.stringify(old.merged({"version": 1, "sys": 1}))); await boot(true, false); var sc := g.progress.scars; var earth: Planet = g.planets[0]
	eq(sc.broken, {"rock:7:2:0:5:5:3": true}, "地球の木と岩だけを捨てる"); check([sc.craters, sc.wrecks, sc.trenches].all(func(q): return q.get("1:2", []).is_empty()), "穴、焼け跡、溝も同じ")
	check(await until(func(): return earth.grand._busy.is_empty(), 30) and ["wonder:サガルマータ", "ruin:1"].all(func(k): return earth.grand.hosts[earth.grand.name_of(k)].bites.size() == 1), "自然遺産と遺構の欠けは残る")
	g.progress.save(); await boot(true, false); eq(g.progress.scars.broken.size(), 1, "保存し直しても、残した分は残る")
	write(JSON.stringify(old.merged({"version": 3, "sys": 1}))); await boot(true, false); eq(g.progress.scars.craters["1:2"].size(), 2, "新しい記録は、どこも捨てない")

	title = "欠けた物"
	var dent := func(y: float, r: float, sd := 7) -> Array: return [0, y, .3, r, sd, 0, 0, 1, .5]
	write(JSON.stringify({"version": 1, "sys": 1, "visited": {"1": true}, "bites": {"1:2:wonder:サガルマータ": [dent.call(30, 20), "x", [1, 2]], "1:2:door:0": [dent.call(4.6, .8)], "1:2:ruin:9999": [dent.call(1, 1)], "1:2:ruin:0": [dent.call(5, 3, -99)], "1:2:wonder:ウルル": [dent.call(30, 20)], "1:2:wonder:富士山": 3}}))
	await boot(true, false); var land: Planet = g.planets.filter(func(p): return p.body.name == "地球")[0]; var w := land.grand; var had := func(what: String) -> int: return w.hosts[w.name_of(what)].bites.size()
	check(await until(func(): return w._busy.is_empty(), 20) and had.call("wonder:サガルマータ") == 1 and not g.progress.scars.bites.has("1:2:door:0") and had.call("ruin:0") == 0 and had.call("wonder:富士山") == 0, "欠けた物は、欠けたまま戻る。形の違う記録と、いまは無い柱と、なくした遺産の記録は使わない。前の野の扉の記録は捨てる")
	g.progress.save(); var back: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PATH)); check(back.bites.has("1:2:wonder:ウルル") and not back.bites.has("1:2:wonder:富士山"), "いまは無い物の記録も、捨てずに持ちつづける")
	g.progress._due = -1; var rock: MeshInstance3D = land.wonders.filter(func(q): return q.get_meta("name") == "サガルマータ")[0]; for i in 3: w.strike(rock.position + rock.position.normalized() * 30 + rock.basis.x * (i - 1) * 60, 50)
	check(await until(func(): return w._busy.is_empty(), 30) and had.call("wonder:サガルマータ") > 1 and g.progress._due > 0, "続けて当てると、欠けが増え、セーブを頼む"); var shape := func(q: MeshInstance3D) -> Array: return range(q.mesh.get_surface_count()).map(func(i): return [q.mesh.surface_get_array_index_len(i), q.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX][-1]])
	var was: Array = shape.call(rock); var box := rock.mesh.get_aabb(); g.progress.save(); await boot(true, false); land = g.planets.filter(func(p): return p.body.name == "地球")[0]; w = land.grand; rock = land.wonders.filter(func(q): return q.get_meta("name") == "サガルマータ")[0]
	check(await until(func(): return w._busy.is_empty(), 30), "読み直しても、削り終わる"); var now: Array = shape.call(rock); var same := now.size() == was.size() and range(was.size()).all(func(i): return absf(now[i][0] - was[i][0]) <= was[i][0] * .05 + 3 and now[i][1].distance_to(was[i][1]) < .5)   # 記録は 0.1 mm で丸めるので、割れ口の境目の三角だけがわずかに変わる
	check(same and rock.mesh.get_aabb().size.distance_to(box.size) < .05, "壊した所で保存して読み直すと、同じ形で出る %s" % [[] if same else [now, was]])
	write('{"version":1,"sys":1,"visited":{"1":true},"broken":{"1:2:5":true}}'); await boot(true, false); land = g.planets.filter(func(p): return p.body.name == "地球")[0]
	check(land.grand.log.is_empty() and land.grand.hosts.values().all(func(h): return h.bites.is_empty()) and g.progress.scars.broken.has("1:2:5"), "欠けの記録がない前の版のセーブは、壊れた物を保ち、遺産は無傷で始まる")
	var many := Scars.new(); for i in 30: many.chip("a%d" % i, range(24).map(func(_q): return dent.call(1, 1)))
	var total: int = many.bites.values().reduce(func(a, q): return a + q.size(), 0); check(total == Scars.MOST_BITES and many.bites.has("a29") and not many.bites.has("a0") and JSON.stringify(many.bites).length() < 40000, "数に上限があり、古いものから風化する %d" % total)

	title = "おかしな記録"
	write('{"sys":99999,"relics":["a"]}')
	await boot(true)
	eq(g.near.body.name, "地球", "ない番号の星系は、地球から")
	write('{"sys":0,"relics":7,"wards":"x","broken":"x","music":3,"craters":{"1:4":[[0,1,0,20,8]]}}')
	await boot(true)
	eq([g.progress.scars.broken, g.progress.scars.craters.size()], [{}, 1], "種類の違う値だけ初期値にする")

	title = "控え"
	g.progress.scars.broken = {"a": true}; g.progress.save(); g.progress.scars.broken["b"] = true; g.progress.save()
	write('{"sys":7,"reli')
	await boot(true)
	check(g.progress.scars.broken.has("a") and not g.progress.scars.broken.has("b"), "壊れていたらひとつ前の控えから")
	check(said("ひとつ前の控え"), "控えから再開したと伝える")
	check(g.progress._read(PATH).broken.has("a"), "すぐに保存し直す")
	DirAccess.remove_absolute(PATH)   # 控えへの改名と本番への改名の間で落ちた場合
	write_to(PATH + ".bak", '{"broken":{"c":true}}')
	await boot(true)
	check(g.progress.scars.broken.has("c"), "本番がなくても控えから")
	write('{"sys":7,"reli'); write_to(PATH + ".bak", "{")
	await boot(true)
	eq(g.progress.scars.broken, {}, "両方壊れていたら最初から")
	check(said("最初から"), "読めなかったと伝える")
	check(FileAccess.get_file_as_string(PATH + ".broken").begins_with('{"sys":7'), "壊れた記録は退避して残す")

	title = "新しい版の記録"
	write('{"version":99,"relics":["z"]}')
	await boot(true)
	g.progress.save()
	eq(FileAccess.get_file_as_string(PATH), '{"version":99,"relics":["z"]}', "上書きしない")
	check(said("新しい版"), "保存しないと伝える")

	title = "書けないとき"
	write('{"broken":{"a":true}}'); await boot(true); var before := FileAccess.get_file_as_string(PATH)
	DirAccess.make_dir_absolute(PATH + ".tmp")
	g.progress.scars.broken["b"] = true; g.progress.save(); await frames(2)
	eq(FileAccess.get_file_as_string(PATH), before, "元の記録は無事"); check(said("セーブできません"), "失敗を伝える")
	DirAccess.remove_absolute(PATH + ".tmp")

	title = "保存しない設定"
	write('{"relics":["a"]}')
	await boot(false)
	g.progress.save()
	eq(FileAccess.get_file_as_string(PATH), '{"relics":["a"]}', "書き換えない")

func write(s: String) -> void: write_to(PATH, s)
func write_to(path: String, s: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(s); f.close()
