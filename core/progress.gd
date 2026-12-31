class_name Progress
# 旅の記録。航路の規則と、そのセーブを受け持つ。
const SAVE := "user://save.json"
const VERSION := 1           # 形を変えたら上げ、restore で古い形から直す。版のない記録は 0
var systems := Galaxy.systems()
var save_enabled := true
const EARTH := 2
const MOVED := {14: 6}       # なくなった星系 -> その土地を移した、太陽系の星の番号。水晶の星シリディア I は、エウロパの一地方になった
var wake := EARTH            # 太陽系で始めるときの星。地球のほかなら、そのそばの宇宙から
var notice := ""             # 遊ぶ人に知らせること。画面側が読んで消す
# --- セーブ対象 ---
var sys_id := Galaxy.START
var visited := {}            # 訪れた星系
var scars := Scars.new()    # 魔法で壊したもの

func system(id: int) -> Galaxy.System: return systems.filter(func(s): return s.id == id)[0]
func here() -> Galaxy.System: return system(sys_id)

func _init() -> void: scars.touched.connect(save_soon)

# --- 航路 ---
func has_visited(id: int) -> bool: return visited.has(str(id))

func jump_error(id: int) -> String:
	if id == sys_id: return "現在地"
	return ""

func arrive(id: int) -> void:
	sys_id = id
	visited[str(id)] = true

# --- セーブ --- 鍵の名前を変えると既存の記録が読めなくなる
# 技のたびに書くと、壊したものが増えるほど一コマが長く止まる。少し待って、まとめて一度だけ書く
var _due := -1.0
func save_soon() -> void:
	if _due < 0: _due = 2.0
func tick(dt: float) -> void:
	if _due < 0: return
	_due -= dt
	if _due < 0: save()

func save() -> void:
	_due = -1.0
	if not save_enabled: return
	var f := FileAccess.open(SAVE + ".tmp", FileAccess.WRITE)
	var ok := f != null and f.store_string(JSON.stringify({"version": VERSION, "sys": sys_id, "visited": visited, "broken": scars.broken, "wards": scars.wards, "craters": scars.craters, "trenches": scars.trenches, "wrecks": scars.wrecks, "bites": scars.bites}))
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
	var at := int(pick.call("sys", float(sys_id)))
	if systems.any(func(s): return s.id == at): sys_id = at
	else: wake = MOVED.get(at, EARTH)   # なくなった星系での記録は、土地の移った先か、地球から始める。壊したものなどの記録は、そのまま持ちつづける
	visited = pick.call("visited", {})
	scars.broken = pick.call("broken", {})
	for id in scars.broken.keys(): if id.begins_with(City.MARK): scars.broken.erase(id)   # 街は壊れない。街が壊れえた頃の記録は、元の姿に戻す
	scars.wards = pick.call("wards", {})
	scars.craters = pick.call("craters", {})
	scars.trenches = pick.call("trenches", {})
	scars.wrecks = pick.call("wrecks", {})
	scars.bites = Scars.sound(pick.call("bites", {}))   # 欠けを覚える前の記録には無い
