extends SceneTree
# 巨神のかけらの並びを life/cairn.json に作り置く道具。影の形 (STRANDS) か、ここの並べ方を変えたら動かす: godot --headless --path . -s life/cairn_bake.gd
const DEEP := 19.0       # 手前と奥へずらす幅 (m)。大きいほど、少し動いただけでほどける
# 影を作る、たてに長い筋: [影の中の点…], 根もとの太さ, 先の太さ, 先に端へ近い (0 芯 〜 1 端)。大きさ 30.8 のときの m。x は、見る人から見て右
# 首から足先まで、ひと続き。肩も腰も張らず、左右はそろえない。中は空いていて、向こうの空が見える。下は根のようにほどけて、地面に入る
const STRANDS := [
	[[Vector2(.6, 74), Vector2(-2.2, 68), Vector2(-4.0, 57), Vector2(-3.4, 42), Vector2(-4.0, 27), Vector2(-6.0, 12), Vector2(-9.0, -3)], 1.9, 1.3, .3],   # 左の縁
	[[Vector2(2.6, 74), Vector2(4.6, 66), Vector2(5.0, 54), Vector2(4.4, 39), Vector2(3.6, 25), Vector2(5.6, 12), Vector2(8.0, -3)], 1.9, 1.2, .3],   # 右の縁
	[[Vector2(1.4, 72), Vector2(.2, 60), Vector2(1.0, 46), Vector2(.2, 33)], 1.9, 1.5, .1],   # 芯。まばら
	[[Vector2(-.6, 34), Vector2(-1.8, 18), Vector2(-2.4, -3)], 1.4, .7, .5], [[Vector2(1.8, 32), Vector2(2.2, 15), Vector2(1.6, -3)], 1.4, .7, .5], [[Vector2(4.0, 20), Vector2(9.4, 8), Vector2(14, -3)], .9, .5, .9],   # ほどけた根
	[[Vector2(1.4, 72), Vector2(2.0, 79.5)], 1.05, .9, .6], [[Vector2(2.4, 80.2), Vector2(3.4, 82.5), Vector2(4.8, 85)], 1.75, 1.5, .9],   # 細い首と、傾いた、とても小さい頭
	[[Vector2(-2.6, 67), Vector2(-7.6, 60), Vector2(-10.2, 46), Vector2(-12.0, 29), Vector2(-15.0, 13), Vector2(-16.5, -3)], 1.6, .8, .8],   # 地面まで届く腕
	[[Vector2(5.0, 66), Vector2(9.0, 60), Vector2(11.2, 51), Vector2(11.4, 46)], 1.5, .4, 1.0]]   # 途中で消える腕

func _init() -> void:
	FileAccess.open("res://life/cairn.json", FileAccess.WRITE).store_string(JSON.stringify(rows())); print("かけら %d" % rows().size()); quit()
static func rows() -> Array: return plan().map(func(q): return [q[0].x, q[0].y, q[1], q[2], q[3], q[4].x, q[4].y, q[5], q[6]].map(func(v): return snappedf(v, .001)))

static func plan() -> Array:   # [[影の中の所, 奥行き, 太さ, 長さ, 筋の向き, 種類, 端の近さ], …]
	var out := []; var r := RandomNumberGenerator.new(); r.seed = 11
	for s in STRANDS:
		var line := Curve2D.new(); for q: Vector2 in s[0]: line.add_point(q)
		var all := line.get_baked_length(); var go := 0.0; var core: bool = s[3] < .2
		while go < all:
			var q := go / all; var w := lerpf(s[1], s[2], q); var luck := r.randf(); var kind := Cairn.ROOT if luck < .26 else Cairn.SOIL if luck < .58 else Cairn.ROCK
			var long := w * (r.randf_range(4.5, 8.0) if kind == Cairn.ROOT else r.randf_range(2.4, 4.6) if kind == Cairn.SOIL else r.randf_range(1.2, 3.4)); var wide := w * (r.randf_range(.9, 1.3) if kind != Cairn.ROCK else r.randf_range(.55, 1.5))
			var o := line.sample_baked(go); var way_ := (line.sample_baked(minf(go + 1, all)) - line.sample_baked(maxf(go - 1, 0))).normalized(); var side := way_.orthogonal() * r.randf_range(-.45, .45) * w
			_put(out, r, o + side, wide, long, way_.rotated(r.randfn(0, .10)), kind, maxf(s[3], smoothstep(.72, 1.0, o.y / 86) * .8 + smoothstep(.3, 0, o.y / 86) * .6))
			if r.randf() < .25: _put(out, r, o - side * r.randf_range(1.5, 3.0), w * r.randf_range(.2, .4), w * r.randf_range(.3, .9), way_, Cairn.ROCK, s[3])   # 小石
			go += long * (r.randf_range(.9, 1.5) if core else r.randf_range(.28, .5))   # 次のかけらと、たてに大きく重ねる。横の切れ目を作らない
	return out
# 奥行きは、近くのかけらから最も離れる所を選ぶ。かけら同士が触れず、よそから見ると影がほどける
static func _put(out: Array, r: RandomNumberGenerator, o: Vector2, wide: float, long: float, way_: Vector2, k: int, edge: float) -> void:
	var best := 0.0; var far := -1e9
	for i in 14:
		var z := r.randf_range(-DEEP, DEEP); var near := 1e9
		for q in out: near = minf(near, Vector3(o.x - q[0].x, maxf(absf(o.y - q[0].y) - (long + q[3]) * .5, 0), z - q[1]).length() - wide - q[2])
		if near > far: far = near; best = z
	out.append([o, best, wide, long, way_ if way_.y > 0 else -way_, k, edge])
