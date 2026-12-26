class_name Progress
# 旅の記録。クリスタルの増減・改造・航路の規則と、そのセーブを受け持つ。
const SAVE := "user://save.json"
const UPG := {
	"range": ["ワープ航続距離", "+30光年"], "hull": ["船体強度", "+40"],
	"laser": ["レーザー威力", "+60%"], "jet": ["ジェットパック", "噴射時間 +60%"]}
const REWARD := {"crystal": 4, "relic": 15, "species": 3, "world": 10, "chest": 5, "pirate": 6}

var systems := Galaxy.systems()
var save_enabled := true
# --- セーブ対象 ---
var sys_id := Galaxy.START
var crystals := 20
var upg := {"range": 0, "hull": 0, "laser": 0, "jet": 0}
var relics: Array = []       # 発見した遺構の "sys:planet"
var visited := {}            # 訪れた星系
var collected := {}          # 採ったクリスタルと開けた宝箱
var book := {}               # 生物図鑑: 観察した種
var worlds := {}             # 世界図鑑: 降り立った文明
var music_on := true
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
	if f == null:
		push_warning("セーブ失敗: %s" % error_string(FileAccess.get_open_error()))
		return
	f.store_string(JSON.stringify({"sys": sys_id, "crystals": crystals, "upg": upg, "relics": relics, "visited": visited, "collected": collected, "worlds": worlds, "fauna": book, "music": music_on, "broken": scars.broken, "craters": scars.craters}))
	f.close()
	DirAccess.rename_absolute(SAVE + ".tmp", SAVE)

func restore() -> void:
	if not save_enabled or not FileAccess.file_exists(SAVE): return
	var j = JSON.parse_string(FileAccess.get_file_as_string(SAVE))
	if not j is Dictionary:  # 壊れたセーブは上書きせず退避
		DirAccess.rename_absolute(SAVE, SAVE + ".broken")
		return
	sys_id = clampi(int(j.get("sys", sys_id)), 0, systems.size() - 1)
	crystals = int(j.get("crystals", crystals))
	for k in upg: upg[k] = int(j.get("upg", {}).get(k, 0))
	relics = j.get("relics", [])
	visited = j.get("visited", {})
	collected = j.get("collected", {})
	worlds = j.get("worlds", {})
	book = j.get("fauna", {})
	music_on = bool(j.get("music", true))
	scars.broken = j.get("broken", {})
	scars.craters = j.get("craters", {})
