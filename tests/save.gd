extends "res://tests/play.gd"
# セーブ: 往復・古い形式・壊れたファイル。保存形式を変えると既存の記録が読めなくなる
const PATH := "user://save.json"
const KEYS := ["version", "sys", "crystals", "upg", "relics", "visited", "collected", "worlds", "fauna", "hunts", "quest", "quest_n", "broken", "craters"]

func run() -> void:
	var home := OS.get_environment("SO_TEST_HOME")
	if home == "" or not OS.get_user_data_dir().begins_with(home):
		check(false, "本物のセーブを守るため tests/run.sh から実行すること"); return
	title = "往復"
	await boot(true)
	var j: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	var ks := j.keys(); ks.sort(); var want := KEYS.duplicate(); want.sort()
	eq(ks, want, "保存する項目")
	g.progress.crystals = 77; g.progress.upg.hull = 2; g.progress.upg.jet = 1; g.progress.relics = ["1:3", "8:0"]
	g.progress.collected["1:2:0:3:4:1"] = true; g.progress.worlds["earth"] = true; g.progress.book["earth:イヌ"] = true; g.progress.visited["42"] = true; g.progress.hunts = 12; g.progress.quest = 3; g.progress.quest_n = 2
	g.progress.save()
	await boot(true)
	eq([g.progress.crystals, g.progress.upg, g.progress.relics, g.hull], [77, {"range": 0, "hull": 2, "laser": 0, "jet": 1}, ["1:3", "8:0"], 180.0])
	check(g.progress.collected.has("1:2:0:3:4:1") and g.progress.worlds.has("earth") and g.progress.book.has("earth:イヌ") and g.progress.visited.has("42") and g.progress.visited.has("1"), "記録が戻る")
	eq([g.progress.hunts, g.progress.rank(), g.progress.quest, g.progress.quest_n], [12, 2, 3, 2], "討伐数と狩人の位、依頼の進みが戻る")
	var pr := Progress.new(); pr.save_enabled = false; var c0 := pr.crystals
	for i in 4: eq(pr.defeat_monster("monster"), 0, "依頼の途中は報酬なし")
	eq([pr.defeat_monster("monster"), pr.quest, pr.quest_n, pr.crystals - c0], [20, 1, 0, 5 * 5 + 20], "5体で依頼を達成し、次の依頼へ")
	eq(pr.defeat_monster("monster"), 0, "相手の違う討伐は数えない"); eq(pr.quest_n, 0)
	check(not FileAccess.file_exists(PATH + ".tmp"), "一時ファイルが残らない")
	title = "行動ごとの保存"
	g.progress.crystals = 100; g.buy("range")
	eq(int(JSON.parse_string(FileAccess.get_file_as_string(PATH)).crystals), 85, "改造で保存")
	g.progress.crystals = 50; g.damage(9999, "試験")
	eq(int(JSON.parse_string(FileAccess.get_file_as_string(PATH)).crystals), 25, "全損で保存")

	title = "以前の形式"   # 図鑑がなかった頃の記録
	write('{"sys":7,"crystals":31,"upg":{"range":1},"relics":["1:3"],"visited":{"1":true,"7":true},"collected":{}}')
	await boot(true)
	eq([g.progress.sys_id, g.progress.crystals, g.progress.upg, g.progress.relics, g.progress.worlds, g.progress.book], [7, 31, {"range": 1, "hull": 0, "laser": 0, "jet": 0}, ["1:3"], {}, {}])

	title = "おかしな記録"
	write('{"sys":99999,"crystals":3}')
	await boot(true)
	eq(g.progress.sys_id, Galaxy.COUNT - 1, "範囲外の星系は丸める")
	write('{"crystals":500,"relics":7,"upg":[],"visited":"x","music":3}')
	await boot(true)
	eq([g.progress.crystals, g.progress.relics, g.progress.upg.hull], [500, [], 0], "種類の違う値だけ初期値にする")

	title = "控え"
	g.progress.crystals = 501; g.progress.save(); g.progress.crystals = 502; g.progress.save()
	write('{"sys":7,"cryst')
	await boot(true)
	eq(g.progress.crystals, 501, "壊れていたらひとつ前の控えから")
	check(said("ひとつ前の控え"), "控えから再開したと伝える")
	eq(g.progress._read(PATH).crystals, 501.0, "すぐに保存し直す")
	DirAccess.remove_absolute(PATH)   # 控えへの改名と本番への改名の間で落ちた場合
	write_to(PATH + ".bak", '{"crystals":44}')
	await boot(true)
	eq(g.progress.crystals, 44, "本番がなくても控えから")
	write('{"sys":7,"cryst'); write_to(PATH + ".bak", "{")
	await boot(true)
	eq([g.progress.sys_id, g.progress.crystals], [1, 20], "両方壊れていたら最初から")
	check(said("最初から"), "読めなかったと伝える")
	check(FileAccess.get_file_as_string(PATH + ".broken").begins_with('{"sys":7'), "壊れた記録は退避して残す")

	title = "新しい版の記録"
	write('{"version":99,"crystals":9}')
	await boot(true)
	g.buy("range")
	eq(FileAccess.get_file_as_string(PATH), '{"version":99,"crystals":9}', "上書きしない")
	check(said("新しい版"), "保存しないと伝える")

	title = "書けないとき"
	write('{"crystals":60}'); await boot(true)
	DirAccess.make_dir_absolute(PATH + ".tmp")
	g.progress.crystals = 61; g.progress.save(); await frames(2)
	eq(g.progress._read(PATH).crystals, 60.0, "元の記録は無事"); check(said("セーブできません"), "失敗を伝える")
	DirAccess.remove_absolute(PATH + ".tmp")

	title = "保存しない設定"
	write('{"crystals":5}')
	await boot(false)
	g.buy("range")
	eq(FileAccess.get_file_as_string(PATH), '{"crystals":5}', "書き換えない")

func write(s: String) -> void: write_to(PATH, s)
func write_to(path: String, s: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(s); f.close()
