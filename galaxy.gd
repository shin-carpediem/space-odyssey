class_name Galaxy
# 銀河と星系の決定的生成。同じIDからは常に同じ星系ができる。
const SEED := 20261226
const COUNT := 1500
const RADIUS := 1000.0
const START := 1
const RELICS := 5
const LANDABLE := ["terra", "desert", "ice", "lava", "barren", "exotic"]
const TYPE_JP := {"terra": "海洋惑星", "desert": "砂漠惑星", "ice": "氷雪惑星", "lava": "溶岩惑星", "barren": "岩石衛星", "exotic": "幻想惑星", "gas": "巨大ガス惑星", "hole": "超大質量ブラックホール"}
const LORE := [
	"「我らは星を渡る者。汝が最初の一歩を祝福する」\n石碑は、訪れる者を数億年待ち続けていた。",
	"「海は空の記憶、空は海の夢」\n彼らの故郷もまた、青い星だったらしい。",
	"「銀河の中心で、すべての光が一つの歌になる」\n中心核へ向かう航路の断片が刻まれている。",
	"「滅びではない。我らは旅立ったのだ」\n文明は消えたのではなく、どこかへ渡った。",
	"「扉は開かれた。中心へ来たれ、次の旅人よ」\n五つの刻印が共鳴し、銀河中心への座標が浮かび上がる。"]

static func _rng(s: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = hash(SEED + s * 7919)
	return r

static func make_name(r: RandomNumberGenerator) -> String:
	var a := ["アル", "ベガ", "シリ", "オル", "ケル", "ノヴァ", "ゼフ", "イオ", "タウ", "リゲ", "ミラ", "セレ", "ヴェ", "カペ", "ドラ"]
	var b := ["タイル", "ディア", "ウス", "リス", "ノス", "ラン", "メダ", "ティカ", "ロン", "シア", "グラ", "ネア"]
	return a[r.randi() % a.size()] + b[r.randi() % b.size()] + "-%d" % r.randi_range(10, 999)

static func systems() -> Array:
	var out := []
	var r := _rng(0)
	var cols := [Color(1, .55, .35), Color(1, .78, .5), Color(1, .95, .8), Color(.8, .88, 1), Color(.55, .7, 1)]
	for i in COUNT:
		var d := 40.0 + (RADIUS - 40.0) * sqrt(r.randf())
		var a := (r.randi() % 4) * PI / 2 + d * 0.0048 + r.randfn() * 0.33
		var p := Vector3(cos(a) * d, r.randfn() * 14.0, sin(a) * d)
		var n := make_name(r)
		var c: Color = cols[r.randi() % 5]
		if i == 0:
			p = Vector3.ZERO; n = "銀河中心核"; c = Color(1, .6, .25)
		elif i == START:
			p = Vector3(760, 0, 420); n = "ソラリス"; c = Color(1, .93, .78)
		out.append({"id": i, "name": n, "pos": p, "col": c})
	return out

static func bodies(id: int, sys_name: String) -> Array:
	if id == 0:
		return [{"name": "銀河中心核", "type": "hole", "R": 5000.0, "pos": Vector3.ZERO, "seed": 0}]
	var r := _rng(id + 100000)
	var out := []
	var n := r.randi_range(3, 5)
	for i in n:
		var a := r.randf() * TAU
		var dist := 30000.0 + i * 24000.0 + r.randf() * 6000.0
		var pos := Vector3(cos(a) * dist, r.randf_range(-.06, .06) * dist, sin(a) * dist)
		# 最初の惑星は必ず着陸可能(燃料切れで詰まないため)
		var gas := (i > 0 and r.randf() < .4) or (id == START and i == 1)
		if id == START and i == 1:
			pos = Vector3(56000, 0, 0)
		if gas:
			var g := _body(r, "gas", r.randf_range(4500, 6500), pos)
			g.ring = r.randf() < .65 or id == START
			out.append(g)
			var m_dir := Vector3(r.randfn(), r.randfn() * .25, r.randfn()).normalized()
			if id == START:
				m_dir = Vector3(-.25, .22, 1).normalized()
			var mt: String = "terra" if id == START else LANDABLE[r.randi() % 6]
			out.append(_body(r, mt, r.randf_range(1300, 1700), pos + m_dir * g.R * 4.2))
		else:
			out.append(_body(r, LANDABLE[r.randi() % 6], r.randf_range(1500, 2600), pos))
	var roman := ["I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X"]
	for i in out.size():
		out[i].name = sys_name + " " + roman[i]
		out[i].index = i
	if id == START:
		out[2].ruin = true
	return out

static func _body(r: RandomNumberGenerator, type: String, radius: float, pos: Vector3) -> Dictionary:
	var h := r.randf()
	var b := {"type": type, "R": radius, "pos": pos, "seed": r.randi() % 100000, "ring": false,
		"ruin": type != "gas" and r.randf() < .45, "ruin_dir": Vector3(r.randfn(), r.randfn() * .5, r.randfn()).normalized(),
		"sea": -1e9, "atmo": Color.BLACK, "clouds": 0.0, "water": Color.BLACK, "tree": -1, "leaf": Color.WHITE}
	match type:
		"terra":
			b.merge({"cols": [Color(.76, .68, .48), Color(.2, .42, .14).lerp(Color(.42, .45, .13), h), Color(.95, .97, 1), Color(.36, .32, .29)],
				"sea": 0.0, "atmo": Color(.32, .58, 1), "clouds": .5, "water": Color(.02, .16, .28), "tree": r.randi() % 3, "leaf": Color(.13, .38, .1).lerp(Color(.65, .33, .08), h * h)}, true)
		"desert":
			b.merge({"cols": [Color(.85, .6, .34), Color(.78, .46, .24), Color(.62, .32, .18), Color(.5, .27, .17)], "atmo": Color(.95, .66, .42), "clouds": .2, "tree": 3, "leaf": Color(.35, .45, .22)}, true)
		"ice":
			b.merge({"cols": [Color(.68, .82, .92), Color(.88, .93, .98), Color(1, 1, 1), Color(.38, .5, .64)], "sea": -12.0, "atmo": Color(.6, .82, 1), "clouds": .45, "water": Color(.05, .25, .36), "tree": 0, "leaf": Color(.55, .75, .8)}, true)
		"lava":
			b.merge({"cols": [Color(.12, .08, .07), Color(.17, .13, .12), Color(.26, .2, .18), Color(.09, .075, .075)], "sea": -8.0, "atmo": Color(.8, .3, .14), "clouds": .35, "water": Color(.2, .03, 0)}, true)
		"barren":
			b.merge({"cols": [Color(.38, .36, .35), Color(.5, .48, .46), Color(.66, .64, .62), Color(.3, .29, .29)]}, true)
		"exotic":
			var c := Color.from_hsv(fposmod(.72 + h * .35, 1), .5, .62)
			b.merge({"cols": [Color(.85, .75, .8), c, Color(.95, .9, 1), c.darkened(.55)], "sea": 0.0, "atmo": Color.from_hsv(fposmod(.45 + h * .4, 1), .5, .95), "clouds": .4,
				"water": Color.from_hsv(fposmod(.4 + h * .3, 1), .7, .35), "tree": 1 + r.randi() % 2, "leaf": Color.from_hsv(fposmod(.85 + h * .5, 1), .65, .8)}, true)
		"gas":
			var g := Color.from_hsv(h, .45, .85)
			b.merge({"cols": [g, Color.from_hsv(fposmod(h + .06, 1), .6, .5), Color(.95, .9, .82)], "atmo": g}, true)
	return b
