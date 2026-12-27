extends "res://tests/play.gd"
# セーブ: 往復・古い形式・壊れたファイル。保存形式を変えると既存の記録が読めなくなる
const PATH := "user://save.json"
const KEYS := ["version", "sys", "relics", "visited", "broken", "craters"]

func run() -> void:
	var home := OS.get_environment("SO_TEST_HOME")
	if home == "" or not OS.get_user_data_dir().begins_with(home):
		check(false, "本物のセーブを守るため tests/run.sh から実行すること"); return
	title = "往復"
	await boot(true)
	var j: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	var ks := j.keys(); ks.sort(); var want := KEYS.duplicate(); want.sort()
	eq(ks, want, "保存する項目")
	g.progress.relics = ["1:3", "8:0"]; g.progress.visited["42"] = true
	g.progress.save()
	await boot(true)
	eq(g.progress.relics, ["1:3", "8:0"])
	check(g.progress.visited.has("42") and g.progress.visited.has("1"), "記録が戻る")
	check(not FileAccess.file_exists(PATH + ".tmp"), "一時ファイルが残らない")
	title = "行動ごとの保存"
	g.progress.read_relic(g.planets[0].body)
	eq(JSON.parse_string(FileAccess.get_file_as_string(PATH)).relics.size(), 3, "刻印を得たら保存")

	title = "以前の形式"   # クリスタルや図鑑があった頃の記録
	write('{"sys":7,"crystals":31,"upg":{"range":1},"relics":["1:3"],"visited":{"1":true,"7":true},"collected":{},"fauna":{"earth:イヌ":true},"hunts":12}')
	await boot(true)
	eq([g.progress.sys_id, g.progress.relics], [7, ["1:3"]], "いまは使わない項目があっても読める")

	title = "おかしな記録"
	write('{"sys":99999,"relics":["a"]}')
	await boot(true)
	eq(g.progress.sys_id, Galaxy.COUNT - 1, "範囲外の星系は丸める")
	write('{"sys":7,"relics":7,"visited":"x","music":3}')
	await boot(true)
	eq([g.progress.sys_id, g.progress.relics], [7, []], "種類の違う値だけ初期値にする")

	title = "控え"
	g.progress.relics = ["a"]; g.progress.save(); g.progress.relics = ["a", "b"]; g.progress.save()
	write('{"sys":7,"reli')
	await boot(true)
	eq(g.progress.relics, ["a"], "壊れていたらひとつ前の控えから")
	check(said("ひとつ前の控え"), "控えから再開したと伝える")
	eq(g.progress._read(PATH).relics, ["a"], "すぐに保存し直す")
	DirAccess.remove_absolute(PATH)   # 控えへの改名と本番への改名の間で落ちた場合
	write_to(PATH + ".bak", '{"relics":["c"]}')
	await boot(true)
	eq(g.progress.relics, ["c"], "本番がなくても控えから")
	write('{"sys":7,"reli'); write_to(PATH + ".bak", "{")
	await boot(true)
	eq([g.progress.sys_id, g.progress.relics], [1, []], "両方壊れていたら最初から")
	check(said("最初から"), "読めなかったと伝える")
	check(FileAccess.get_file_as_string(PATH + ".broken").begins_with('{"sys":7'), "壊れた記録は退避して残す")

	title = "新しい版の記録"
	write('{"version":99,"relics":["z"]}')
	await boot(true)
	g.progress.save()
	eq(FileAccess.get_file_as_string(PATH), '{"version":99,"relics":["z"]}', "上書きしない")
	check(said("新しい版"), "保存しないと伝える")

	title = "書けないとき"
	write('{"relics":["a"]}'); await boot(true)
	DirAccess.make_dir_absolute(PATH + ".tmp")
	g.progress.relics = ["a", "b"]; g.progress.save(); await frames(2)
	eq(g.progress._read(PATH).relics, ["a"], "元の記録は無事"); check(said("セーブできません"), "失敗を伝える")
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
