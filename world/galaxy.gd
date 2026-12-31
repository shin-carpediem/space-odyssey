class_name Galaxy
# 銀河の中心核と、太陽系。同じ番号からは、いつも同じ星ができる。
class System:
	var id: int
	var name: String
	var pos: Vector3         # 光年
	var col: Color           # 恒星の色
	func _init(i: int, n: String, at: Vector3, c: Color) -> void: id = i; name = n; pos = at; col = c

const SEED := 20261226
const RADIUS := 200.0
const START := 1

static func _rng(s: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = hash(SEED + s * 7919)
	return r

# 番号は記録に残るので、詰めたり使い回したりしない (3、9、14、15 などは、なくした星系)
static func systems() -> Array[System]: return [System.new(0, "銀河中心核", Vector3.ZERO, Color(1, .6, .25)), System.new(START, "太陽系", Vector3(150, 0, 85), Color(1, .93, .78))]
static func bodies(id: int) -> Array[Body]:
	if id == 0: return [Body.new("hole", 5000, Vector3.ZERO).with({"name": "銀河中心核"})]
	return _solar() if id == START else [] as Array[Body]

# 文明のある星
static func _world(r: RandomNumberGenerator, theme: String, radius: float, pos: Vector3) -> Body:
	var info: Dictionary = Themes.INFO[theme]; return _body(r, info.type, radius, pos).with({"theme": theme}).with(info.get("over", {}))

# 太陽系。距離と大きさは遊びやすく縮めてあるが、並び順は実物どおり。
static func _solar() -> Array[Body]:
	var r := _rng(4242)
	var out: Array[Body] = []
	var at := func(dist: float, deg: float) -> Vector3: return Vector3(cos(deg_to_rad(deg)) * dist, 0, -sin(deg_to_rad(deg)) * dist)
	var world := func(n: String, theme: String, radius: float, pos: Vector3, over := {}) -> void:
		out.append(_world(r, theme, radius, pos).with({"ruin": false, "name": n}).with(over))
	var gas := func(n: String, radius: float, pos: Vector3, cols: Array, ringed: bool) -> void:
		out.append(_body(r, "gas", radius, pos).with({"name": n, "cols": cols, "atmo": cols[0], "ring": ringed}))
	world.call("水星", "machine", 1300.0, at.call(24000, 200))
	world.call("金星", "steam", 2300.0, at.call(40000, 100), {"clouds": .75})
	var e: Vector3 = at.call(60000, 255)  # 東京・カイロ・パリ・シドニーが昼になる向き
	world.call("地球", "earth", 4000.0, e, {"map": true, "amp": 240.0, "tree": 2, "leaf": Color(.14, .36, .1), "cols": [Color(.76, .68, .48), Color(.26, .3, .15), Color(.95, .97, 1), Color(.4, .36, .31)]})
	world.call("月", "colony", 1200.0, e + Vector3(-3000, 2500, -13000), {"ruin": true})
	world.call("火星", "future", 1900.0, at.call(84000, 330), {"cols": [Color(.72, .36, .2), Color(.62, .28, .15), Color(.85, .7, .62), Color(.42, .2, .13)], "sea": -1e9, "atmo": Color(.9, .6, .45), "clouds": .2, "tree": -1})
	var j: Vector3 = at.call(118000, 60)
	gas.call("木星", 8000.0, j, [Color(.85, .7, .52), Color(.6, .38, .25), Color(.96, .9, .8)], false)
	world.call("エウロパ", "crystal", 1300.0, j + Vector3(15000, 2000, 9000), {"gem": true, "broken_moon": true, "atmo": Color(.30, .62, .74)})
	world.call("ガニメデ", "ancient", 1700.0, j + Vector3(-17000, -1500, 14000), {"ruin": true})
	var s: Vector3 = at.call(158000, 300)
	gas.call("土星", 6500.0, s, [Color(.9, .78, .55), Color(.75, .6, .4), Color(.97, .92, .78)], true)
	var u: Vector3 = at.call(195000, 150)
	gas.call("天王星", 4200.0, u, [Color(.6, .87, .9), Color(.5, .78, .85), Color(.85, .97, .98)], false)
	out.append(_body(r, "exotic", 0.0, Vector3.ZERO))   # なくした星 (チタニア) の番。引くのをやめると、この後の星が変わる
	var p: Vector3 = at.call(230000, 45)
	gas.call("海王星", 4200.0, p, [Color(.22, .38, .9), Color(.12, .22, .65), Color(.6, .75, 1)], false)
	world.call("トリトン", "cyber", 1500.0, p + Vector3(-9000, 1500, 10000), {"ruin": true})
	for i in out.size(): out[i].index = i
	return out.filter(func(b): return b.name != "")

static func _body(r: RandomNumberGenerator, type: String, radius: float, pos: Vector3) -> Body:
	var h := r.randf()
	var b := Body.new(type, radius, pos)
	b.seed = r.randi() % 100000
	b.ruin = type != "gas" and r.randf() < .45
	b.ruin_dir = Vector3(r.randfn(), r.randfn() * .5, r.randfn()).normalized()
	match type:
		"terra":
			b.with({"cols": [Color(.76, .68, .48), Color(.25, .3, .15).lerp(Color(.34, .33, .16), h), Color(.95, .97, 1), Color(.36, .32, .29)],
				"sea": 0.0, "atmo": Color(.32, .58, 1), "clouds": .5, "water": Color(.02, .16, .28), "tree": r.randi() % 3, "leaf": Color(.14, .33, .11).lerp(Color(.65, .33, .08), h * h)})
		"desert":
			b.with({"cols": [Color(.85, .6, .34), Color(.78, .46, .24), Color(.62, .32, .18), Color(.5, .27, .17)], "atmo": Color(.95, .66, .42), "clouds": .2, "tree": 3, "leaf": Color(.35, .45, .22)})
		"barren":
			b.with({"cols": [Color(.38, .36, .35), Color(.5, .48, .46), Color(.66, .64, .62), Color(.3, .29, .29)]})
		"exotic":
			var c := Color.from_hsv(fposmod(.72 + h * .35, 1), .5, .62)
			b.with({"cols": [Color(.85, .75, .8), c, Color(.95, .9, 1), c.darkened(.55)], "sea": 0.0, "atmo": Color.from_hsv(fposmod(.45 + h * .4, 1), .5, .95), "clouds": .4,
				"water": Color.from_hsv(fposmod(.4 + h * .3, 1), .7, .35), "tree": 1 + r.randi() % 2, "leaf": Color.from_hsv(fposmod(.85 + h * .5, 1), .65, .8)})
		"gas":
			var g := Color.from_hsv(h, .45, .85)
			b.with({"cols": [g, Color.from_hsv(fposmod(h + .06, 1), .6, .5), Color(.95, .9, .82)], "atmo": g})
	return b
