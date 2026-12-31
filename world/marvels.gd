class_name Marvels
# 地球のほかの星の、街のない野に立つ異物。星の文明ごとに一種、離れた三か所にだけある。どれも、その星の理屈でしか立っていられない大きさと形で、地平の向こうや空から目に入る。
# 名札・草木を生やさない所・押し返しは、地球の自然遺産と同じ仕組み (Planet.wonders) を使う。
# 文明: [名, 足もとの半径 (草木を生やさない), 通れない半径 (0 なら下をくぐれる), 高さ, 脚や柱で地面に立つか]
const KINDS := {"future": ["ほどけかけた輪", 60, 0, 190, false], "cyber": ["ずれつづける立方体", 70, 0, 150, false], "ancient": ["逆さの神殿", 80, 0, 120, false],
	"steam": ["噛み合う大歯車", 112, 0, 150, true], "machine": ["歩みを止めたもの", 105, 0, 165, true], "colony": ["昇る石", 70, 0, 230, false]}
const COUNT := 3
const SPOTS := 600   # 置き場所の候補の数

static func build(p: Planet) -> void:
	if not KINDS.has(p.body.theme): return
	var k: Array = KINDS[p.body.theme]; var still: Mesh; var turning := []
	for i in COUNT:   # 本当の地面で、足もとのいちばん平らな所。高低差が 9m もなければ、そこに決める
		var best := Vector3.ZERO; var flat := 45.0; var low := 0.0
		for j in SPOTS + 90:   # 星じゅうに散る候補をとびとびの順に見てから、見つけた所のまわりを細かく詰める
			var a := (j * 377 + p.body.seed) % SPOTS; var y := 1 - (a * 2 + 1.0) / SPOTS; var dir := Vector3(cos(a * 2.4) * sqrt(1 - y * y), y, sin(a * 2.4) * sqrt(1 - y * y))
			if j >= SPOTS: dir = (best + best.cross(Vector3(.3, .8, .5)).normalized().rotated(best, j * 2.4) * (12 + (SPOTS + 90 - j) * 1.2) / p.R).normalized()
			var seat := _seat(p, k, dir, flat)
			if seat.x < flat: flat = seat.x; low = seat.y; best = dir
			if flat < 9 or j == SPOTS - 1 and best == Vector3.ZERO: break
		if best == Vector3.ZERO: continue
		if still == null: var made := shape(p.body.theme); still = made[0]; turning = made[1]; for m: Mesh in [still] + turning.map(func(q): return q[0]): m.set_meta("closed", true)   # 箱や筒のような、閉じた部品だけで組んである (cut.gd)
		var n := MeshInstance3D.new(); var x := best.cross(Vector3(.3, .8, .5)).normalized().rotated(best, p.body.seed + i * 1.7); n.mesh = still
		n.transform = Transform3D(Basis(x, best, x.cross(best)), best * (p.R + low)); n.set_meta("name", k[0]); n.set_meta("r", k[1]); n.set_meta("wall", k[2]); n.set_meta("top", k[3]); p.add_child(n); p.wonders.append(n)
		for q in turning:   # ゆっくり回りつづける部分: [形, 姿勢, 一回りの秒数 (負なら逆回り)]
			var m := MeshInstance3D.new(); m.mesh = q[0]; m.transform = q[1]; m.set_meta("turn", [q[1], q[2]]); n.add_child(m)

# 人が近づくと、動きがゆっくり変わる異物: 主題 -> そばにいる時の、いつもの何倍の速さか。離れれば、ゆっくり戻る。何も告げず、何も起こらない
const STIR := {"colony": 4.0}

# 回る部分を進める。bodies は人と船の [足もと (星の中心から), 背の高さ, 太さ]。体が触れる手前で、全体がなめらかに止まる。回る面が体を押すことも、巻き込むこともない
static func turn(p: Planet, dt: float, bodies: Array) -> void:
	for n in p.wonders:
		if not n.visible or n.get_child_count() == 0: continue
		var go := minf(float(n.get_meta("go", 1.0)) + dt, 1)
		for b in bodies: go = minf(go, clampf((p.rocks.gap(n, b[0], b[1], b[2] + 5) - b[2] - .8) / 3, 0, 1))
		var pace: float = n.get_meta("pace", 1.0)
		if STIR.has(p.body.theme):   # 背のある体だけが人 (bodies)。船には応えない
			var want := 1.0; var r: float = n.get_meta("r")
			for b in bodies: if b[1] > 0: want = lerpf(1, STIR[p.body.theme], smoothstep(r * 2.4, r, n.position.distance_to(b[0])))
			pace = lerpf(want, pace, exp(-dt / 3)); n.set_meta("pace", pace)
		n.set_meta("go", go); if go == 0: continue
		var t: float = n.get_meta("t", 0.0) + dt * go * pace; n.set_meta("t", t)
		for m in n.get_children(): if m.has_meta("turn"): var q: Array = m.get_meta("turn"); m.transform = q[0] * Transform3D(Basis(Vector3.UP, TAU * fposmod(t / q[1], 1.0)), Vector3.ZERO)
		p.rocks.turned(n)

# 地平の下にあるものと、遠すぎて点にしかならないものは描かない。星の裏側や、空に浮かぶほかの星のものまで描くと重い。cam は星の中心から
static func look(p: Planet, cam: Vector3) -> void:
	var low := p.R - p.amp * .5; var d := maxf(cam.length(), low)   # 見通しをさえぎる丸み。いちばん低い地面で測るので、見えるものは消さない
	var grown := clampf(6 - d / p.R, .02, 1)   # 星の半径の6倍から5倍まで近づくあいだに、点から元の大きさへ育つ。急に現れるのを見せない
	for n in p.wonders:
		if absf(n.scale.y - grown) > .001: n.basis = n.basis.orthonormalized() * grown
		n.visible = d < p.R * 6 and cam.angle_to(n.position) < acos(low / d) + acos(minf(low / (n.position.length() + float(n.get_meta("top"))), 1.0))

# dir に置いた時の [足もとの高低差, 据える高さ]。置けない所と、高低差が most を超える所は INF
static func _seat(p: Planet, k: Array, dir: Vector3, most: float) -> Vector2:
	var no := Vector2(INF, 0); var h := p.natural_height(dir); var at := dir * (p.R + h); var r: float = k[1]
	if h < p.sea + 6 or p.wonders.any(func(n): return n.position.normalized().angle_to(dir) < .9) or p.in_city(dir, r + 250) or p.ruin_near(at, r + 180) or p.doors.any(func(d): return d.position.distance_to(at) < r + 25): return no
	var lo := h; var hi := h; var side := dir.cross(Vector3(.3, .8, .5)).normalized()
	for q in 16:
		var foot := p.natural_height((dir + side.rotated(dir, q * 5 * TAU / 16) * r * (.5 if q % 2 else .88) / p.R).normalized()); lo = minf(lo, foot); hi = maxf(hi, foot)
		if foot < p.sea + 6 or hi - lo >= most: return no   # 足が海に入るか、起伏が大きい
	return Vector2(hi - lo, lo if k[4] else h)   # 脚で立つものは、いちばん低い足もとに合わせる。高い側は地面に埋まる

static func _gear(r: float, w: float, teeth: int, brass: Material, dark: Material) -> ArrayMesh:   # Y 軸まわりの歯車
	var o := []; var tor := TorusMesh.new(); tor.inner_radius = r * .74; tor.outer_radius = r; tor.rings = 72; tor.ring_segments = 8
	o.append([tor, Transform3D(Basis.from_scale(Vector3(1, w / (r * .26), 1)), Vector3.ZERO), brass]); o.append([Shape.cyl(r * .2, r * .2, w * 1.7, 28), Transform3D.IDENTITY, dark]); o.append([Shape.cyl(r * .11, r * .11, w * 2.3, 20), Transform3D.IDENTITY, brass])
	for i in teeth: var bs := Basis(Vector3.UP, i * TAU / teeth); o.append([Shape.box(r * .13, w * .9, TAU * r / teeth * .5), Transform3D(bs, bs.x * r * 1.03), brass])
	for i in 6: var bs := Basis(Vector3.UP, i * TAU / 6); o.append([Shape.box(r * .62, w * .45, r * .1), Transform3D(bs, bs.x * r * .47), dark]); o.append([Shape.cyl(r * .035, r * .035, w * 1.2, 10), Transform3D(bs, bs.x * r * .87), dark])
	return Shape.merge(o)

# [動かない形, 回る部分の列]
static func shape(theme: String) -> Array:
	var o := []; var turn := []; var r := RandomNumberGenerator.new(); r.seed = 11
	match theme:
		"future":   # ひとひねりした大きな輪。片側から継ぎ目がほどけ、かけらが宙に浮いたまま離れていく
			var white := Themes.mat(Color(.82, .8, .77), 0, 0, .3, 11); white.set_shader_parameter("inlay", Vector2(-13, -26)); var glow := Themes.mat(Color(.1, .85, 1), 1.4, 0, .4, 9); glow.set_shader_parameter("inlay", Vector2(-13, -1)); var n := 44
			for i in n:
				var u := i / float(n); var a := u * TAU - PI / 2; var loose := pow(smoothstep(.45, 1.0, u), 2.0); var out := Vector3(cos(a), sin(a), 0); var way := Vector3(-sin(a), cos(a), 0); var rad := 92.0 + loose * 46
				var bs := Basis(way, out, way.cross(out)) * Basis(Vector3.RIGHT, u * PI + loose * r.randf_range(-.7, .7)) * Basis(Vector3.UP, loose * r.randf_range(-.6, .6)); var at := out * rad + Vector3(0, 78, 0) + Vector3(0, 0, loose * r.randf_range(-22, 22))
				if at.y < -22: continue
				var len := TAU * 92 / n * (1.02 - loose * .35); o.append([Shape.box(len, 5, 26), Transform3D(bs, at), white])
				for q in [-1, 1]: o.append([Shape.box(len * .98, 1.1, .8), Transform3D(bs, at + bs.z * 13.1 * q), glow])
		"cyber":   # 宙に止まった黒い立方体。水平に切れ、段ごとにずれて回りつづける
			var obs := Themes.mat(Color(.035, .03, .06), 0, .12, .08, 12); obs.set_meta("vein", true); obs.set_shader_parameter("inlay", Vector2(5, 0)); obs.set_shader_parameter("trace", Color(.1, .75, 1)); var cols := [Themes.mat(Color(1, .1, .65), 2.0, 0, .4, 9), Themes.mat(Color(.1, .8, 1), 2.0, 0, .4, 9)]; var y := 24.0
			for i in 12:
				var h: float = [13, 5, 9, 16, 4, 8][i % 6]; var s := 88.0 + 5 * sin(i * 2.1); var part := [[Shape.box(s, h - .9, s), Transform3D.IDENTITY, obs]]
				for e in 4: var bs := Basis(Vector3.UP, e * PI / 2); part.append([Shape.box(s + .5, .6, .5), Transform3D(bs, bs.z * s / 2 + Vector3.UP * (h * .5 - .6 - e % 2 * .05)), cols[i % 2]])   # 角で重なる帯は、高さを少しずらす (当たりが、重なった面を一枚と数える)
				var set := Transform3D(Basis(Vector3.UP, .10 * sin(i * 1.9)), Vector3(sin(i * 2.7) * 7, y + h / 2, cos(i * 1.7) * 7))
				if i in [2, 5, 9]: turn.append([Shape.merge(part), set, [70.0, -110.0, 90.0][[2, 5, 9].find(i)]])
				else: for q in part: o.append([q[0], set * q[1], q[2]])
				y += h
			for i in 4: var a := i * PI / 2 + PI / 4; o.append([Shape.box(1.2, 30, 1.2), Transform3D(Basis(), Vector3(cos(a), 0, sin(a)) * 44 + Vector3.UP * 9), cols[i % 2]])   # 真下の地面に残る、四隅の光
		"ancient":   # 床を空に、屋根を地に向けて浮かぶ神殿。切妻の頂が、地面に届かずに止まっている。重なる部品の面を同じ高さにそろえると、当たりが中と外を取り違えるので、少しずつ食い込ませる
			var mar := Themes.mat(Color(.72, .69, .62), 0, 0, .7, 3); mar.set_shader_parameter("kind", 11); mar.set_shader_parameter("inlay", Vector2(37, 56)); var gold := Themes.mat(Color(.8, .55, .18), .08, .12, .3, 8); var w := 58.0; var d := 96.0
			for i in 3: o.append([Shape.box(w + 6 + i * 5, 3.2, d + 6 + i * 5), Shape.at(94 + i * 3), mar])
			o.append([Shape.box(w + 4, 7, d + 4), Shape.at(46), mar]); o.append([Shape.box(w + 4.6, 1.2, d + 4.6), Shape.at(48), gold])
			var roof := PrismMesh.new(); roof.size = Vector3(w + 10, 26, d + 8); o.append([roof, Transform3D(Basis(Vector3.BACK, PI), Vector3(0, 29.6, 0)), mar]); o.append([Shape.box(1.6, 1.6, d + 10), Shape.at(16.8), gold])
			for i in 28:
				var side := i < 18; var x := (w / 2 - 3) * (1 if i % 2 else -1) if side else -w / 2 + 3 + ((i - 18) / 2 + 1) * (w - 6) / 6.0; var z := -d / 2 + 3 + (i / 2) * (d - 6) / 8.0 if side else (d / 2 - 3) * (1 if i % 2 else -1)
				o.append([Shape.cyl(3.0, 2.5, 41, 20), Shape.at(71, x, z), mar]); o.append([Shape.cyl(3.3, 4.2, 2.4, 20), Shape.at(50.6, x, z), gold])
			o.append([Shape.box(w * .5, 40, d * .6), Shape.at(71), mar])
			for i in 3: var deep := 14.0 if i == 0 else 0.0; o.append([Shape.cyl(17 - i * 5, 19 - i * 5, 1.4 + deep, 48), Shape.at(.2 + i * 1.3 - deep / 2), gold if i == 2 else mar])   # 頂の真下の円い壇。斜面でも浮かないよう、いちばん下は地中まで
			for i in 9: var a := i * 2.4; var s := 1.5 + r.randf() * 3; o.append([Shape.cyl(s * .9, s, s * 2.6, 14), Transform3D(Basis.from_euler(Vector3(r.randf() * 2, a, r.randf() * 2)), Vector3(cos(a) * (12 + i * 3.4), 8 + i * 9, sin(a) * (14 + i * 4))), mar])   # 落ちずに漂う柱の胴
		"steam":   # 地に半ば埋もれて回りつづける大歯車と、それに噛む小歯車
			var brass := Themes.mat(Color(.43, .36, .20), 0, .3, .38, 4); brass.set_shader_parameter("inlay", Vector2(.8, 0)); brass.set_shader_parameter("trace", Color(.27, .44, .37)); var verd := Themes.mat(Color(.2, .42, .35), 0, .12, .8, 4); var up := Basis(Vector3.RIGHT, PI / 2)
			turn.append([_gear(88, 15, 40, brass, verd), Transform3D(up, Vector3(-22, 46, 0)), 160.0]); turn.append([_gear(35.2, 13, 16, verd, brass), Transform3D(up, Vector3(-22 + 126.5 * cos(.62), 46 + 126.5 * sin(.62), 0)), -64.0])
			for q in [[-22.0, 46.0, 15.0], [-22 + 126.5 * cos(.62), 46 + 126.5 * sin(.62), 9.0]]: for s in [-1, 1]:
				for e in [-1, 1]: o.append(Shape.bone(Vector3(q[0] + e * q[2] * 1.7, -14, s * 24.0), Vector3(q[0], q[1], s * 18.0), q[2] * .3, q[2] * .22, verd))
				o.append([Shape.cyl(q[2] * .42, q[2] * .42, 6, 20), Transform3D(up, Vector3(q[0], q[1], s * 18.0)), brass])
		"machine":   # 途中で歩みを止めた、頭のない多脚の機械
			var hull := Themes.mat(Color(.3, .31, .34), 0, .12, .5, 4); var dark := Themes.mat(Color(.09, .09, .11), 0, .12, .4, 12); dark.set_shader_parameter("inlay", Vector2(2.5, 1)); dark.set_shader_parameter("trace", Color(1, .42, .08)); var lamp := Themes.mat(Color(1, .42, .08), 2.2, 0, .4, 9); var core := Vector3(0, 104, 0)
			for i in 7:
				var a := i * TAU / 7 + r.randf_range(-.16, .16); var out := Vector3(cos(a), 0, sin(a)); var foot := out * r.randf_range(82, 98); var knee := out * r.randf_range(56, 66) + Vector3.UP * r.randf_range(140, 162)
				if i == 3: foot = out * 104 + Vector3.UP * 38   # 一本だけ、踏み出したまま宙にある
				o.append(Shape.bone(core + out * 13, knee, 5.0, 3.6, hull)); o.append(Shape.bone(knee, foot + (foot - knee).normalized() * (14 if i != 3 else 0), 4.2, 1.5, hull)); o.append([Shape.ball(6.2, 12.4, 20), Transform3D(Basis(), knee), dark]); o.append(Shape.bone(knee.lerp(foot, .12) + out * 4.5, knee.lerp(foot, .62) + out * 3.2, 1.1, 1.1, dark))
				o.append([Shape.cyl(7, 9, 5, 7), Transform3D(Basis(), foot + (Vector3.ZERO if i != 3 else Vector3.DOWN)), dark]); o.append([Shape.box(1.0, 1.0, 1.0), Transform3D(Basis.from_scale(Vector3.ONE * 2.6), knee + out * 5.6), lamp])
			o.append([Shape.cyl(17, 21, 14, 7), Transform3D(Basis(), core), hull]); o.append([Shape.cyl(12, 17, 9, 7), Transform3D(Basis(), core + Vector3.UP * 11), dark]); o.append([Shape.cyl(21.4, 21.4, 1.2, 7), Transform3D(Basis(), core + Vector3.DOWN * 5), lamp]); o.append([Shape.cyl(9, 3, 16, 7), Transform3D(Basis(), core + Vector3.DOWN * 14), dark]); o.append([Shape.ball(2.8, 5.6, 16), Transform3D(Basis(), core + Vector3.DOWN * 23), lamp])
		"colony":   # くぼみから、らせんを描いて空へ並び、軸のまわりをめぐりつづける石 (高さは変わらない)。上へ行くほど大きく、まばらになる
			var grey := Themes.mat(Color(.40, .39, .38), 0, 0, .95, 0); var pale := Themes.mat(Color(.62, .60, .56), 0, 0, .9, 0)
			for part in 3:
				var list := []
				for i in 26:
					var u := (i + part * .33) / 26.0; var a := u * TAU * 2.2 + part * TAU / 3; var s := lerpf(1.4, 11.0, pow(u, 1.6)) * r.randf_range(.7, 1.25); var m: Mesh = Oddity.facet(Shape.ball(s, s * r.randf_range(1.5, 2.1), 7))
					list.append([m, Transform3D(Basis.from_euler(Vector3(r.randf() * TAU, r.randf() * TAU, 0)), Vector3(cos(a), 0, sin(a)) * lerpf(7, 46, u) + Vector3.UP * (3 + pow(u, 1.35) * 215)), pale if i % 5 == 0 else grey])
				turn.append([Shape.merge(list), Transform3D.IDENTITY, 150.0 + part * 45])
			for i in 22: var a := i * 2.4; var s := r.randf_range(1.5, 5.5); o.append([Oddity.facet(Shape.ball(s, s * 1.5, 7)), Transform3D(Basis.from_euler(Vector3(r.randf() * 3, a, 0)), Vector3(cos(a), 0, sin(a)) * r.randf_range(34, 62)), grey])
	return [Shape.merge(o), turn]
