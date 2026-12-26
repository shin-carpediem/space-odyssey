class_name Progress
# 旅の記録。クリスタルの増減・改造・航路の規則と、そのセーブを受け持つ。
const SAVE := "user://save.json"
const VERSION := 1           # 形を変えたら上げ、restore で古い形から直す。版のない記録は 0
const UPG := {
	"range": ["ワープ航続距離", "+30光年"], "hull": ["船体強度", "+40"],
	"laser": ["レーザー威力", "+60%"], "jet": ["ジェットパック", "噴射時間 +60%"]}
const REWARD := {"crystal": 4, "relic": 15, "species": 3, "world": 10, "chest": 5, "pirate": 6, "monster": 5, "giant": 15, "colossus": 50}

var systems := Galaxy.systems()
var save_enabled := true
var notice := ""             # 遊ぶ人に知らせること。画面側が読んで消す
# --- セーブ対象 ---
var sys_id := Galaxy.START
var crystals := 20
var upg := {"range": 0, "hull": 0, "laser": 0, "jet": 0}
var relics: Array = []       # 発見した遺構の "sys:planet"
var visited := {}            # 訪れた星系
var collected := {}          # 採ったクリスタルと開けた宝箱
var book := {}               # 生物図鑑: 観察した種
var worlds := {}             # 世界図鑑: 降り立った文明
var hunts := 0               # 討伐した数。位が上がるほど光の刃が強くなる
# 狩りの依頼: [相手, 数, 報酬, 文]。順にこなし、一巡すると最初へ戻る
const QUESTS := [["monster", 5, 20, "モンスターを 5 体"], ["giant", 2, 40, "巨体を 2 体"], ["monster", 10, 45, "モンスターを 10 体"], ["giant", 4, 90, "巨体を 4 体"], ["colossus", 1, 150, "巨神を 1 体"]]
var quest := 0; var quest_n := 0   # こなした依頼の数と、いまの依頼で倒した数
var scars := Scars.new()    # 魔法で壊したもの

func here() -> Galaxy.System: return systems[sys_id]

# --- 改造の効果 ---
func max_hull() -> float: return 100.0 + 40 * upg.hull
func jump_range() -> float: return 110.0 + 30 * upg.range
func laser_damage() -> float: return 10 * (1 + .6 * upg.laser)
func jet_seconds() -> float: return 2.0 + 1.2 * upg.jet
func upg_cost(k: String) -> int: return 15 + 20 * upg[k]

func buy(k: String) -> bool:
	if crystals < upg_cost(k): return false
	crystals -= upg_cost(k); upg[k] += 1
	save()
	return true

# --- 航路 ---
func distance(id: int) -> float: return here().pos.distance_to(systems[id].pos)
func has_visited(id: int) -> bool: return visited.has(str(id))
# 一度訪れた星系へは距離も燃料も問わず戻れる
func jump_cost(id: int) -> int: return 0 if has_visited(id) else maxi(2, int(ceil(distance(id) / 12.0)))
func core_open() -> bool: return relics.size() >= Galaxy.RELICS

func jump_error(id: int) -> String:
	if id == sys_id: return "現在地"
	if id == 0 and not core_open(): return "座標が不明(遺構 %d/%d)" % [relics.size(), Galaxy.RELICS]
	if not has_visited(id) and distance(id) > jump_range(): return "航続距離外"
	if crystals < jump_cost(id): return "クリスタル不足"
	return ""

func arrive(id: int) -> void:
	sys_id = id
	visited[str(id)] = true

# --- 発見と報酬 --- 初めてなら記録して報酬を加え、true を返す
func _first(log: Dictionary, id: String, kind: String) -> bool:
	if log.has(id): return false
	log[id] = true
	_earn(kind)
	return true

func _earn(kind: String) -> void:
	crystals += REWARD[kind]
	save()

func pick_crystal(id: String) -> bool: return _first(collected, id, "crystal")
func open_chest(id: String) -> bool: return _first(collected, id, "chest")
func observe(species_id: String) -> bool: return _first(book, species_id, "species")
func discover_world(theme: String) -> bool: return theme != "" and _first(worlds, theme, "world")
func defeat_pirate() -> void: _earn("pirate")
func quest_now() -> Array: return QUESTS[quest % QUESTS.size()]
# 依頼を果たしたら、その報酬を返す (まだなら 0)
func defeat_monster(prize := "monster") -> int:
	hunts += 1; var q := quest_now(); var won := 0
	if prize == q[0]:
		quest_n += 1
		if quest_n >= q[1]: won = q[2]; crystals += won; quest += 1; quest_n = 0
	_earn(prize)
	return won
func rank() -> int: return mini(int(sqrt(hunts / 3.0)), 9)   # 3, 12, 27, 48 … 体で上がる。最高は 9
func blade() -> float: return 1 + rank() * .35
const TITLES := ["見習い", "駆け出し", "狩人", "熟練", "達人", "豪傑", "英雄", "伝説", "神話", "天下無双"]
func title() -> String: return TITLES[rank()]

func relic_id(b: Body) -> String: return "%d:%d" % [sys_id, b.index]
func has_relic(b: Body) -> bool: return relic_id(b) in relics
func read_relic(b: Body) -> void:
	relics.append(relic_id(b))
	_earn("relic")

# 全損すると半減する。ただし10個までは残る
func lose_half() -> void:
	crystals = maxi(crystals / 2, mini(crystals, 10))
	save()

# --- セーブ --- 鍵の名前を変えると既存の記録が読めなくなる
func save() -> void:
	if not save_enabled: return
	var f := FileAccess.open(SAVE + ".tmp", FileAccess.WRITE)
	var ok := f != null and f.store_string(JSON.stringify({"version": VERSION, "sys": sys_id, "crystals": crystals, "upg": upg, "relics": relics, "visited": visited, "collected": collected, "worlds": worlds, "fauna": book, "hunts": hunts, "quest": quest, "quest_n": quest_n, "broken": scars.broken, "craters": scars.craters}))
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
	crystals = maxi(0, int(pick.call("crystals", float(crystals))))
	var levels: Dictionary = pick.call("upg", {})
	for k in upg: upg[k] = int(levels.get(k, 0))
	relics = pick.call("relics", [])
	visited = pick.call("visited", {})
	collected = pick.call("collected", {})
	worlds = pick.call("worlds", {})
	book = pick.call("fauna", {})
	hunts = maxi(0, int(pick.call("hunts", 0.0)))
	quest = maxi(0, int(pick.call("quest", 0.0))); quest_n = maxi(0, int(pick.call("quest_n", 0.0)))
	scars.broken = pick.call("broken", {})
	scars.craters = pick.call("craters", {})
