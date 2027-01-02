class_name Whorl
# 渦巻きの大陸の設計図。巨大なものが外から中心へ歩いた跡が、そのまま陸になっている。形と置き場所の数は、ここだけに書く。地面を作る道具 (world/whorl.py) も、このファイルの const を読むので、値は JSON と同じ書き方にする
# 場所は [巻き, 離れ] で表す。巻き: 中心 0 から外の端 TURNS まで、渦に沿って回った数 / 離れ: 帯の真ん中から、外へ何 m か (中心の側は負)
const R := 2500.0              # 地球の半径 (m)
const HEART := [48.0, 0.0]     # 渦の中心の緯度経度。山の巨体の野。北極は内海、南極は外海に来る
const NORTH := 0.179           # 中心から見て北の向き (巻きの端数)
const PITCH := 2700.0          # 一巻きで外へ進む道のり (m)
const STRAIT := 330.0          # 腕と腕の間の内海の幅 (m)。高さ 2.8 m の目で、対岸の低い岸まで見える
const TURNS := 2.2
const TAIL := [0.42, 2430.0]   # 外の端の帯の細さ (割合) と、細り始める所から端まで (m)
const DISC := 1180.0           # 中心の丸い野の半径 (m)。
const CALM := 700.0            # そのうち、どの向きにもなだらかな所。山の巨体の裾は 660 m ある
const LEVELS := [14.0, 48.0, 84.0, 120.0, 160.0]   # 段の高さ (m)。外から中心へ
const EDGES := [1.801, 1.363, 0.944, 0.672]        # 段の境の巻き
# 名前: [巻き, 離れ]。外から中心へ、谷をたどる順。谷沿いの道のりは、どの間も 1320 m より短い
const PLACES := {"東京": [2.090, -100], "富士山": [2.002, 250], "遺構1": [1.923, 0], "武陵源": [1.840, 450], "ハロン湾": [1.759, 1120], "リオデジャネイロ": [1.675, 780], "イグアスの滝": [1.603, 560],
	"グレートバリアリーフ": [1.528, 1120], "シドニー": [1.458, 700], "遺構2": [1.399, 250], "ナミブ砂海": [1.332, -150], "カイロ": [1.260, 50], "グランドキャニオン": [1.187, 350], "キリマンジャロ": [1.119, 780],
	"パムッカレ": [1.055, 350], "ニューヨーク": [0.985, 0], "レッドウッド": [0.903, 200], "パリ": [0.817, 0], "遺構3": [0.722, -100], "サガルマータ": [0.618, 150], "ロス・グラシアレス": [0.502, 250]}
const PASS := 90.0             # 谷は、自然遺産と遺構から、この分だけ真ん中へ寄って前を通る (街は中を通る)
const TOWNS := ["東京", "ニューヨーク", "カイロ", "パリ", "リオデジャネイロ", "シドニー"]
const BRIDGES := [[1.99, "橋"], [1.72, "岩"], [1.33, "橋"], [1.08, "岩"]]   # 近道: 外の腕の巻き。そこの中心側の岸から、ひとつ内の腕の外の岸へ
const SLOPES := [[1.801, 760], [1.801, -600], [1.363, 50], [1.363, -650], [0.944, 100], [0.944, -650], [0.672, 25], [0.672, 650]]   # 段を歩いて登れる坂: 一段に二つ。初めの方を谷が通る
const PLAINS := [[1.56, -650], [1.22, -700], [0.80, 720]]   # 何も置かない、なだらかな広い野 (半径 360 m ほど): 2〜4 段目に一つずつ
# 気候: [巻き, 寒さ, 湿り気の足し引き]。寒さは .8 から雪が残り、1 で雪原。湿り気は +.3 で森、-.3 で枯れ草、-.5 で石の荒れ地、-.9 で砂
const CLIMATE := [[0.0, 0.7, -0.35], [0.502, 1.0, -0.1], [0.618, 0.85, -0.25], [0.722, 0.6, -0.2], [0.817, 0.45, 0.1], [0.903, 0.45, 0.4], [0.985, 0.4, 0.05], [1.055, 0.3, -0.25], [1.119, 0.2, -0.15], [1.187, 0.2, -0.6], [1.26, 0.15, -0.8], [1.332, 0.15, -1.0], [1.399, 0.2, -0.3],
	[1.458, 0.2, 0.0], [1.528, 0.05, 0.2], [1.603, 0.05, 0.4], [1.675, 0.05, 0.25], [1.759, 0.1, 0.25], [1.84, 0.25, 0.34], [1.923, 0.3, 0.0], [2.002, 0.35, 0.1], [2.2, 0.35, 0.05]]

static func heart() -> Vector3: return Planet.latlon(HEART[0], HEART[1])
static func mid(t: float) -> float: return PITCH * t   # 帯の真ん中の、中心からの道のり (m)
static func half(t: float) -> float: return (PITCH - STRAIT) / 2 * (TAIL[0] + (1 - TAIL[0]) * clampf((TURNS - t) * TAU * mid(t) / TAIL[1], 0, 1))   # 帯の幅の半分
# 中心からの道のりと、向き (巻きの端数) → 星の上の向き。その逆
static func dir(r: float, a: float) -> Vector3:
	var o := heart(); var n := (Vector3.UP - o * o.y).normalized(); var w := (a - NORTH) * TAU
	return o * cos(r / R) + (n * cos(w) + n.cross(o) * sin(w)) * sin(r / R)
static func polar(d: Vector3) -> Vector2:
	var o := heart(); var n := (Vector3.UP - o * o.y).normalized(); return Vector2(o.angle_to(d) * R, fposmod(atan2(d.dot(n.cross(o)), d.dot(n)) / TAU + NORTH, 1.0))
static func at(t: float, v := 0.0) -> Vector3: return dir(mid(t) + v, t)
static func spot(who: String) -> Vector3: return at(PLACES[who][0], PLACES[who][1])
static func latlon(d: Vector3) -> Vector2: return Vector2(rad_to_deg(asin(clampf(d.y, -1, 1))), rad_to_deg(atan2(-d.z, d.x)))
static func ends(i: int) -> Array[Vector3]: var t: float = BRIDGES[i][0]; return [at(t, -half(t)), at(t - 1, half(t - 1))]   # 近道の両端の岸
# いちばん近い腕: [巻き, 離れ, 岸までの残り (m。海では負)]。海岸線のむらを足す前の形
static func arm(d: Vector3) -> Vector3:
	var q := polar(d); var best := Vector3(0, q.x, DISC - q.x)
	for k in ceili(TURNS) + 1:
		var t := q.y + k; var c := minf(t, TURNS); var left := half(c) - Vector2(q.x - mid(c), (t - c) * TAU * R * sin(q.x / R)).length()
		if left > best.z: best = Vector3(c, q.x - mid(c), left)
	return best
static func step(t: float) -> int: return EDGES.filter(func(e: float) -> bool: return t < e).size()   # 何段目か。0 がいちばん外
# その巻きの、[寒さ, 湿り気]
static func climate(t: float) -> Vector2:
	for i in range(1, CLIMATE.size()): if t <= CLIMATE[i][0]: var a: Array = CLIMATE[i - 1]; var b: Array = CLIMATE[i]; var k := inverse_lerp(a[0], b[0], t); return Vector2(lerpf(a[1], b[1], k), lerpf(a[2], b[2], k))
	return Vector2(CLIMATE[-1][1], CLIMATE[-1][2])
