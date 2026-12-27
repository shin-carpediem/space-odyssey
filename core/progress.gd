class_name Progress
# 旅の記録。航路の規則と、そのセーブを受け持つ。
const SAVE := "user://save.json"
const VERSION := 1           # 形を変えたら上げ、restore で古い形から直す。版のない記録は 0
var systems := Galaxy.systems()
var save_enabled := true
var notice := ""             # 遊ぶ人に知らせること。画面側が読んで消す
# --- セーブ対象 ---
var sys_id := Galaxy.START
var relics: Array = []       # 発見した遺構の "sys:planet"
var visited := {}            # 訪れた星系
var scars := Scars.new()    # 魔法で壊したもの

func here() -> Galaxy.System: return systems[sys_id]

# --- 航路 ---
func distance(id: int) -> float: return here().pos.distance_to(systems[id].pos)
func has_visited(id: int) -> bool: return visited.has(str(id))
func core_open() -> bool: return relics.size() >= Galaxy.RELICS

func jump_error(id: int) -> String:
	if id == sys_id: return "現在地"
	if id == 0 and not core_open(): return "座標が不明(遺構 %d/%d)" % [relics.size(), Galaxy.RELICS]
	return ""

func arrive(id: int) -> void:
	sys_id = id
	visited[str(id)] = true

func relic_id(b: Body) -> String: return "%d:%d" % [sys_id, b.index]
func has_relic(b: Body) -> bool: return relic_id(b) in relics
func read_relic(b: Body) -> void:
	relics.append(relic_id(b))
	save()

# --- セーブ --- 鍵の名前を変えると既存の記録が読めなくなる
func save() -> void:
	if not save_enabled: return
	var f := FileAccess.open(SAVE + ".tmp", FileAccess.WRITE)
	var ok := f != null and f.store_string(JSON.stringify({"version": VERSION, "sys": sys_id, "relics": relics, "visited": visited, "broken": scars.broken, "craters": scars.craters}))
	if f: f.close()
	if ok:   # 書き切れたものだけを本番にし、ひとつ前を控えに残す
		if FileAccess.file_exists(SAVE): DirAccess.rename_absolute(SAVE, SAVE + ".bak")
		ok = DirAccess.rename_absolute(SAVE + ".tmp", SAVE) == OK
	if not ok:
		notice = "セーブできませんでした。空き容量を確認してください"
		push_warning(notice)

static func _read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path): return {}
	var j = JSON.parse_string(FileAccess.get_file_as_string(path))
	return j if j is Dictionary else {}

func restore() -> void:
	if not save_enabled: return
	var j := _read(SAVE)
	if j.is_empty():
		var hurt := FileAccess.file_exists(SAVE)
		if hurt: DirAccess.rename_absolute(SAVE, SAVE + ".broken")   # 壊れた記録も捨てずに退避
		j = _read(SAVE + ".bak")
		if not j.is_empty(): notice = "記録が壊れていたので、ひとつ前の控えから再開します"
		elif hurt: notice = "記録が壊れていて読めませんでした。最初から始めます"
		if j.is_empty(): return
	if int(j.get("version", 0)) > VERSION:
		save_enabled = false
		notice = "新しい版で作られた記録です。壊さないよう、今回は保存しません"
		return
	# 種類の違う値が入っていたら、その項目だけ初期値にする
	var pick := func(k: String, normal): return j[k] if typeof(j.get(k)) == typeof(normal) else normal
	sys_id = clampi(int(pick.call("sys", float(sys_id))), 0, systems.size() - 1)
	relics = pick.call("relics", [])
	visited = pick.call("visited", {})
	scars.broken = pick.call("broken", {})
	scars.craters = pick.call("craters", {})
