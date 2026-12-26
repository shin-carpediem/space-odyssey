extends SceneTree
# 全テスト共通。assert は失敗時に終了せず止まるため、記録して最後に終了コードで返す
var failed := 0
var count := 0
var title := ""

func _init() -> void: _go()

func _go() -> void:
	await process_frame
	seed(1)
	await run()
	print("%s %s: %d 件中 %d 件失敗" % ["NG" if failed else "OK", get_script().resource_path.get_file(), count, failed])
	quit(mini(failed, 1))

func run() -> void: pass

func check(ok: bool, what := "") -> void:
	count += 1
	if not ok:
		failed += 1
		printerr("NG: %s / %s" % [title, what])

func eq(a, b, what := "") -> void:
	check(a == b, "%s (結果 %s, 期待 %s)" % [what, a, b])

func near_eq(a: float, b: float, tol: float, what := "") -> void:
	check(absf(a - b) <= tol, "%s (結果 %f, 期待 %f)" % [what, a, b])
