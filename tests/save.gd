extends "res://tests/play.gd"
# セーブ: 往復・古い形式・壊れたファイル。保存形式を変えると既存の記録が読めなくなる
const PATH := "user://save.json"
const KEYS := ["version", "sys", "visited", "broken", "wards", "craters", "trenches", "wrecks"]

func run() -> void:
	var home := OS.get_environment("SO_TEST_HOME")
	if home == "" or not OS.get_user_data_dir().begins_with(home):
		check(false, "本物のセーブを守るため tests/run.sh から実行すること"); return
	title = "往復"
	await boot(true)
	var j: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	var ks := j.keys(); ks.sort(); var want := KEYS.duplicate(); want.sort()
	eq(ks, want, "保存する項目")
	g.progress.visited["42"] = true
	g.progress.save()
	await boot(true)
	check(g.progress.visited.has("42") and g.progress.visited.has("1"), "記録が戻る")
	check(not FileAccess.file_exists(PATH + ".tmp"), "一時ファイルが残らない")
	title = "以前の形式"   # クリスタルや図鑑があった頃の記録
	write('{"sys":7,"crystals":31,"upg":{"range":1},"relics":["1:3"],"visited":{"1":true,"7":true},"collected":{},"fauna":{"earth:イヌ":true},"hunts":12}')
	await boot(true)
	eq([g.progress.sys_id, g.progress.visited.has("7")], [7, true], "いまは使わない項目があっても読める")

	write('{"sys":1,"visited":{"1":true},"broken":{"tree:1:2:0:5:5:3":true},"craters":{"1:2":[[0.1,0.7,0.7,20,8]]}}')   # 山に谷が刻まれる前の、地球での記録
	await boot(true, false); var stood := true
	for i in 60: await frames(1); var at: Vector3 = g.walker.pos - g.near.position; stood = stood and absf(at.length() - g.near.R - g.near.wade(at.normalized())) < .7
	check(g.mode == g.Mode.WALK and stood and absf(g.ship.position.distance_to(g.near.position) - g.near.R - g.near.ground((g.ship.position - g.near.position).normalized())) < 4, "以前の記録でも、地中や空中ではなく地面から始まる")

	title = "おかしな記録"
	write('{"sys":99999,"relics":["a"]}')
	await boot(true)
	eq(g.progress.sys_id, Galaxy.COUNT - 1, "範囲外の星系は丸める")
	write('{"sys":7,"relics":7,"visited":"x","music":3}')
	await boot(true)
	eq([g.progress.sys_id, g.progress.visited.keys()], [7, ["7"]], "種類の違う値だけ初期値にする")

	title = "控え"
	g.progress.visited = {"a": true}; g.progress.save(); g.progress.visited["b"] = true; g.progress.save()
	write('{"sys":7,"reli')
	await boot(true)
	check(g.progress.visited.has("a") and not g.progress.visited.has("b"), "壊れていたらひとつ前の控えから")
	check(said("ひとつ前の控え"), "控えから再開したと伝える")
	check(g.progress._read(PATH).visited.has("a"), "すぐに保存し直す")
	DirAccess.remove_absolute(PATH)   # 控えへの改名と本番への改名の間で落ちた場合
	write_to(PATH + ".bak", '{"visited":{"c":true}}')
	await boot(true)
	check(g.progress.visited.has("c"), "本番がなくても控えから")
	write('{"sys":7,"reli'); write_to(PATH + ".bak", "{")
	await boot(true)
	eq([g.progress.sys_id, g.progress.visited.keys()], [1, ["1"]], "両方壊れていたら最初から")
	check(said("最初から"), "読めなかったと伝える")
	check(FileAccess.get_file_as_string(PATH + ".broken").begins_with('{"sys":7'), "壊れた記録は退避して残す")

	title = "新しい版の記録"
	write('{"version":99,"relics":["z"]}')
	await boot(true)
	g.progress.save()
	eq(FileAccess.get_file_as_string(PATH), '{"version":99,"relics":["z"]}', "上書きしない")
	check(said("新しい版"), "保存しないと伝える")

	title = "書けないとき"
	write('{"visited":{"a":true}}'); await boot(true); var before := FileAccess.get_file_as_string(PATH)
	DirAccess.make_dir_absolute(PATH + ".tmp")
	g.progress.visited["b"] = true; g.progress.save(); await frames(2)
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
