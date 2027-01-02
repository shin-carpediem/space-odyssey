extends "res://tests/save.gd"
# 渦巻きの大陸になる前の版で、街の中、自然遺産、洞窟の中、海の上、なくした場所に居て保存した本物の記録 (old_saves.json)。どれも、水や岩の中ではなく、東京のそばの歩ける所から始まる
func run() -> void:
	var home := OS.get_environment("SO_TEST_HOME")
	if home == "" or not OS.get_user_data_dir().begins_with(home): check(false, "本物のセーブを守るため tests/run.sh から実行すること"); return
	var all: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/old_saves.json")); eq(all.size(), 5, "五つの場所の記録がある")
	await boot(false, false); var first: Vector3 = g.walker.pos - g.near.position
	for who: String in all:
		title = who; var old: Dictionary = all[who].save; check(old.version == 2 and old.wrecks.has("1:2"), "前の地面での傷がある記録")
		write(JSON.stringify(old)); await boot(true, false); var p := g.near; var sc := g.progress.scars
		check(not Resume.return_to(g, all[who].resume), "読み込み直された時の控えは、前の地面の場所なので使わない"); await frames(30)
		var at: Vector3 = g.walker.pos - p.position; var up := at.normalized(); var foot := p.R + p.ground(up)
		check(g.on_foot() and p.body.name == "地球" and at.distance_to(first) < 1 and p.overlooks(up, p.cities[0]), "初めてと同じ、東京の見える所から始まる (%.1f m)" % at.distance_to(first))
		check(absf(at.length() - foot) < .7 and p.water(up) < p.ground(up) and p.gloom_at(at) == 0 and not p.crags(at).close(at) and p.push_out(at, .5).distance_to(at) < .01, "水の中でも、岩や家の中でもない (足もとから %.2f m、海から %.1f m)" % [at.length() - foot, at.length() - p.R - p.sea])
		await hold([KEY_W], 2); var to: Vector3 = g.walker.pos - p.position; check(to.distance_to(at) > 5 and absf(to.length() - p.R - p.wade(to.normalized())) < 1, "歩ける (%.1f m)" % to.distance_to(at))
		check(p.craters.is_empty() and not sc.broken.keys().any(func(k): return k.split(":").size() == 7), "前の地面の傷は、残らない"); eq(sc.bites.keys(), old.bites.keys(), "自然遺産の欠けの記録は残る")
		print("%s: 始まる所は海から %.1f m、歩いた道のり %.1f m" % [who, at.length() - p.R - p.sea, to.distance_to(at)])
