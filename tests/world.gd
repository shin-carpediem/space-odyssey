extends "res://tests/base.gd"
# 地形・都市・生き物の動きを、画面なしで確かめる

func run() -> void:
	title = "地形"
	# 描画メッシュと当たり判定の高さが一致すること
	var p := Planet.new()
	p.setup(Galaxy.bodies(Galaxy.START, "x")[2], 1, {})
	var m := p._build(Vector4i(2, p.max_depth, 3, 5))
	var v: Vector3 = m.v[13 * Planet.W + 13]
	check(absf(v.length() - p.R - p.height(v.normalized())) < .05, "地形の高さ")
	check(m.n[13 * Planet.W + 13].dot(v.normalized()) > 0, "法線が外向き")
	# 地球: 陸と海の位置、都市が平らで海より上、建物に埋まらない
	check(p._raw_height(Planet.latlon(45, 90)) > 0 and p._raw_height(Planet.latlon(0, -150)) < 0, "大陸の位置")
	p._build_cities()
	for c in p.cities:
		var e: Vector3 = p._on_city(c, 150, 90).origin
		check(absf(e.length() - p.R - p.height(e.normalized())) < .1 and c.h > p.sea + 5, "都市の敷地")
	var c0: Dictionary = p.cities[0]
	var inside: Vector3 = p._on_city(c0, 3, 4).origin
	check(p.push_out(inside, 1).distance_to(inside) > 5 and p.push_out(p._on_city(c0, 17, 60).origin, .6) == p._on_city(c0, 17, 60).origin, "建物の当たり判定")
	title = "生き物"
	# 生き物: 全種が組み立てられ、陸の種は水や街に、海の種は陸に入らないこと
	var names := {}
	for k in Fauna.TABLE:
		check(k in Themes.INFO or k in Galaxy.LANDABLE, "生き物の表 " + k)
		for sp in Fauna.TABLE[k]:
			names[k + sp[0]] = true
			var fm := Fauna.model(sp, false)
			check(fm.body.get_surface_count() > 0 and fm.limbs.size() > 0, "体型 " + sp[0])
	check(names.size() == Fauna.total(), "種名の重複")
	for k in Themes.INFO.keys() + Galaxy.LANDABLE: check(Fauna.TABLE.has(k), "生き物がいない: " + k)
	var fa := Fauna.new()
	var kinds := {}
	for spot in [Planet.latlon(50, 60), Planet.latlon(5, -140), p.cities[2].c]:
		for i in 900:
			fa.tick(p, spot * (p.R + p.ground(spot)), .05, i % 200 > 150)
			for c in fa.list:
				kinds[c.move] = true
				if c.pos.is_finite() and Fauna._ok(p, c.pos.normalized(), c.move, c.sp[4]): continue
				check(false, "%s が入れない場所にいる" % c.sp[0]); break
		check(fa.list.size() > 8 or p.in_city(spot), "生き物が少ない %d" % fa.list.size())
	check(kinds.has("walk") and kinds.has("swim") and kinds.has("fly") and kinds.has("hop"), "動き方 %s" % kinds)
	title = "騎乗"
	# 騎乗: どの動き方の生き物も前へ進み、地形・海岸・建物を突き抜けないこと
	for want in ["walk", "hop", "fly", "float", "swim"]:
		var spot := Planet.latlon(5, -140) if want == "swim" else Planet.latlon(50, 60)
		var sp: Array = {"walk": Fauna.TABLE.earth[0], "hop": Fauna.TABLE.earth[1], "fly": Fauna.TABLE.earth[5], "float": Fauna.TABLE.future[2], "swim": Fauna.TABLE.earth[6]}[want]
		var side := spot.cross(Vector3.UP).normalized()
		var c := {"sp": sp, "move": want, "root": Node3D.new(), "limbs": [], "model": {}, "sc": sp[4], "pos": spot * (p.R + p.ground(spot) + 2), "fwd": side, "spd": 0.0, "ph": 0.0}
		fa.mount(c)
		for i in 1200:
			fa.ride(p, c, side, .3 if i < 300 else -.2, 1.0, true, i % 90 == 0, .05)
			side = side.slide(c.pos.normalized()).normalized()
			var dir: Vector3 = c.pos.normalized()
			if c.pos.length() < p.R + (p.height(dir) if want != "swim" else p.sea - 1) - .05 or not Fauna._rideable(p, dir, c) or p.push_out(c.pos, .5).distance_to(c.pos) > .01:
				check(false, "騎乗中に地形へめり込む " + want); break
		check(c.pos.distance_to(spot * p.R) > 60, "騎乗で進まない " + want)
		check(Fauna.SEAT.has(sp[1]), "座面")
		c.root.free()
	for k in Fauna.TABLE:
		for sp in Fauna.TABLE[k]: check(Fauna.SEAT.has(sp[1]), "座面がない " + sp[1])
	fa.clear()
	p.free()
