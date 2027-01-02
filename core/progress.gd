class_name Progress
# 旅の記録。魔法で壊したものを、セーブに残す。
const SAVE := "user://save.json"
const VERSION := 3           # 形を変えたら上げ、restore で古い形から直す。版のない記録は 0
var save_enabled := true
var notice := ""             # 遊ぶ人に知らせること。画面側が読んで消す
# --- セーブ対象 ---
var scars := Scars.new()    # 魔法で壊したもの

func _init() -> void: scars.touched.connect(save_soon)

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
	var ok := f != null and f.store_string(JSON.stringify({"version": VERSION, "broken": scars.broken, "craters": scars.craters, "trenches": scars.trenches, "wrecks": scars.wrecks, "bites": scars.bites}))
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
	scars.broken = pick.call("broken", {})
	for id in scars.broken.keys(): if id.begins_with(City.MARK): scars.broken.erase(id)   # 街は壊れない。街が壊れえた頃の記録は、元の姿に戻す
	scars.craters = pick.call("craters", {})
	scars.trenches = pick.call("trenches", {})
	scars.wrecks = pick.call("wrecks", {})
	scars.bites = Scars.sound(pick.call("bites", {}))   # 欠けを覚える前の記録には無い
	if int(j.get("version", 0)) < 3: _redraw()

# 版 3 で、地球の地面が渦巻きの大陸 (world/whorl.gd) に替わった。野の木と岩、穴、溝、焼け跡は、いまの地面に合わないので捨てる。自然遺産と遺構の欠けは、物に付いた位置で覚えているので、移った先でも合う
const EARTH := "1:%d" % Galaxy.EARTH
func _redraw() -> void:
	for id: String in scars.broken.keys(): var k := id.split(":"); if k.size() == 7 and k[1] + ":" + k[2] == EARTH: scars.broken.erase(id)   # 種類:星系:星:面:横:縦:番号 (planet.gd の _scatter)
	for all: Dictionary in [scars.craters, scars.trenches, scars.wrecks]: all.erase(EARTH)
