extends "res://tests/onfoot.gd"
# 跳ばずに通れるか: 前のセーブに残る深い欠け。記録は、床を残さなかった頃と同じ形で、開くたびに、そこから形を作り直す
func places() -> Array: return ["canyon"]
func visit(mouth: Vector3, out: Vector3, path: Array) -> void:
	var home := OS.get_environment("SO_TEST_HOME"); if home == "" or not OS.get_user_data_dir().begins_with(home): check(false, "本物のセーブを守るため tests/run.sh から実行すること"); return
	var was := path.map(level); await batter(mouth, out, path); var old: Dictionary = p.scars.bites.duplicate(true)
	check(old.values().any(func(a: Array) -> bool: return a.any(func(q: Array) -> bool: return q[3] > 8)), "半径 8 m を超える欠けの記録がある")
	var f := FileAccess.open("user://save.json", FileAccess.WRITE); f.store_string(JSON.stringify({"version": 1, "sys": 1, "visited": {"1": true}, "bites": old})); f.close()
	await boot(true); p = planet("地球"); await calm(); check(p.grand.hosts.values().any(func(h: Breakage.Host) -> bool: return h.bites.size() > 3), "開くと、欠けが戻る")
	var deep := 0.0; for i in path.size(): deep = maxf(deep, was[i] - level(path[i]))
	check(deep < 1.05, "開いた後も、床は 1 m より深くえぐれていない (%.2f m)" % deep)
	await through(mouth, out, path)
