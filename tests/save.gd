extends "res://tests/play.gd"
# セーブ: 往復・古い形式・壊れたファイル。保存形式を変えると既存の記録が読めなくなる
const PATH := "user://save.json"
const KEYS := ["sys", "crystals", "upg", "relics", "visited", "collected", "worlds", "fauna", "music"]

func run() -> void:
	var home := OS.get_environment("SO_TEST_HOME")
	if home == "" or not OS.get_user_data_dir().begins_with(home):
		check(false, "本物のセーブを守るため tests/run.sh から実行すること"); return
	title = "往復"
	await boot(true)
	var j: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	var ks := j.keys(); ks.sort(); var want := KEYS.duplicate(); want.sort()
	eq(ks, want, "保存する項目")
	g.crystals = 77; g.upg.hull = 2; g.upg.jet = 1; g.relics = ["1:3", "8:0"]
	g.collected["1:2:0:3:4:1"] = true; g.worlds["earth"] = true; g.book["earth:イヌ"] = true; g.visited["42"] = true
	await tap(KEY_N)   # 音楽を切ると保存される
	check(not g.music.on, "Nで音楽を切る")
	await boot(true)
	eq([g.crystals, g.upg, g.relics, g.hull], [77, {"range": 0, "hull": 2, "laser": 0, "jet": 1}, ["1:3", "8:0"], 180.0])
	check(g.collected.has("1:2:0:3:4:1") and g.worlds.has("earth") and g.book.has("earth:イヌ") and g.visited.has("42") and g.visited.has("1"), "記録が戻る")
	check(not g.music.on, "音楽の設定が戻る")
	check(not FileAccess.file_exists(PATH + ".tmp"), "一時ファイルが残らない")
	title = "行動ごとの保存"
	g.crystals = 100; g.buy("range")
	eq(int(JSON.parse_string(FileAccess.get_file_as_string(PATH)).crystals), 85, "改造で保存")
	g.crystals = 50; g.damage(9999, "試験")
	eq(int(JSON.parse_string(FileAccess.get_file_as_string(PATH)).crystals), 25, "全損で保存")

	title = "以前の形式"   # 図鑑や音楽がなかった頃の記録
	write('{"sys":7,"crystals":31,"upg":{"range":1},"relics":["1:3"],"visited":{"1":true,"7":true},"collected":{}}')
	await boot(true)
	eq([g.sys_id, g.crystals, g.upg, g.relics, g.worlds, g.book, g.music.on], [7, 31, {"range": 1, "hull": 0, "laser": 0, "jet": 0}, ["1:3"], {}, {}, true])

	title = "おかしな記録"
	write('{"sys":99999,"crystals":3}')
	await boot(true)
	eq(g.sys_id, Galaxy.COUNT - 1, "範囲外の星系は丸める")
	write('{"sys":7,"cryst')
	await boot(true)
	eq([g.sys_id, g.crystals], [1, 20], "壊れていたら最初から")
	check(FileAccess.get_file_as_string(PATH + ".broken").begins_with('{"sys":7'), "壊れた記録は退避して残す")

	title = "保存しない設定"
	write('{"crystals":5}')
	await boot(false)
	g.buy("range")
	eq(FileAccess.get_file_as_string(PATH), '{"crystals":5}', "書き換えない")

func write(s: String) -> void:
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	f.store_string(s); f.close()
