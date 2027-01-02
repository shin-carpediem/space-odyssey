class_name Cave
# 自然遺産の中の、歩いて入れる空洞。床と壁の当たりは、見えている網が受け持つ (footing.gd)。ここは「中か、入口から何 m 奥か」だけを答え、暗さ、雨、音、遠くの印を、石室と同じにする (planet.gd の gloom_at など)
# 使い方: Planet.caves に足す。path は入口から奥へ並べた [中心 (節の座標), 半径]。網の空洞より少し大きく取る。中の面は、日の光を受けない自分の明かりで照らす (手本は shaders/crypt.gdshaderinc)
signal struck(at: Vector3, r: float)   # 中で技が放たれた。応えるものが受け取る
const DARK := Vector2(2, 16)   # 入口からこの奥行きのあいだに、外の光と音が消える
var node: Node3D; var path: Array[Vector4]; var _mid: Vector3; var _wide := 0.0
var stuff := Stuff.new()   # 床の材 (stuff.gd)。中だけの技が、これで見せる
signal rippled(at: Vector3, speed: float)   # 床を打った震えの輪が、at から speed (m/s) で広がりはじめた
var song := ""   # 中で流す曲の名 (sound/music.gd)。空なら曲なし
var mouth: Vector3; var out: Vector3   # 入口と、そこから外への向き。星の座標

func _init(n: Node3D, way: Array[Vector4]) -> void:
	node = n; path = way; mouth = n.transform * _at(0); out = (n.basis * (_at(0) - _at(1))).normalized()
	var box := AABB(_at(0), Vector3.ZERO); for i in path.size(): box = box.expand(_at(i)); _wide = maxf(_wide, path[i].w)
	_mid = n.transform * box.get_center(); _wide += box.size.length() / 2
func _at(i: int) -> Vector3: return Vector3(path[i].x, path[i].y, path[i].z)

# 入口から何 m 奥か。外なら -1。道が折り返して上下に重なっていても、いちばん深く入っている区間で答える
func into(pos: Vector3) -> float:
	if pos.distance_squared_to(_mid) > _wide * _wide: return -1.0
	var l := node.transform.affine_inverse() * pos; var done := 0.0; var best := 0.0; var deep := -1.0
	for i in path.size() - 1:
		var a := _at(i); var d := _at(i + 1) - a; var t := (l - a).dot(d) / d.length_squared()
		if i > 0 or t >= 0:   # 入口の面より手前は、外
			t = clampf(t, 0, 1); var gap := l.distance_to(a + d * t) - lerpf(path[i].w, path[i + 1].w, t); if gap < best: best = gap; deep = done + t * d.length()
		done += d.length()
	return deep

# pos で放った、半径 r の技がかかる壁と床。道のまん中から見える所だけなので、岩の外の面は入らない。狙った所を先に、近い順に MARKS か所まで
const MARKS := 3
func marks(rocks: Footing, pos: Vector3, r: float) -> Array[Vector3]:
	var from := _mid_at(pos); var up := from.normalized(); var x := out.slide(up).normalized(); var ways: Array[Vector3] = [-up, up]; var found: Array[Vector3] = []
	if from.distance_to(pos) > .5: ways.append((pos - from).normalized())
	for i in 12: ways.append((x.rotated(up, i * TAU / 12) + up * .35 * (i % 3 - 1)).normalized())
	for w in ways:
		var far := rocks.reach(from, w, _wide); var q := from + w * far
		if far < _wide and q.distance_to(pos) < r and into(q) >= 0: found.append(q)
	found.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.distance_to(pos) < b.distance_to(pos)); return found.slice(0, MARKS)
# 道のいちばん近い所から見て、pos が岩の向こうか
func over(rocks: Footing, pos: Vector3) -> bool:
	var from := _mid_at(pos); var to := pos - from; return rocks.reach(from, to.normalized(), to.length()) < to.length() - .5
func _mid_at(pos: Vector3) -> Vector3:   # 道のまん中の、pos にいちばん近い所。星の座標
	var l := node.transform.affine_inverse() * pos; var mid := _at(0)
	for i in path.size() - 1: var q := Geometry3D.get_closest_point_to_segment(l, _at(i), _at(i + 1)); if q.distance_to(l) < mid.distance_to(l): mid = q
	return node.transform * mid
# 入口から道なりに s m 奥の、道のまん中。いちばん奥より先は、いちばん奥。星の座標
func along(s: float) -> Vector3:
	for i in path.size() - 1:
		var far := _at(i).distance_to(_at(i + 1)); if s < far: return node.transform * _at(i).lerp(_at(i + 1), maxf(s, 0) / far)
		s -= far
	return node.transform * _at(path.size() - 1)
func gloom(pos: Vector3) -> float: return smoothstep(DARK.x, DARK.y, into(pos))

# 雨や綿毛を出す箱の [置き場所, 奥行きの半幅]。入口のそばでは、入口の面より外へ寄せる。遠ければ []
func open_air(pos: Vector3) -> Array:
	var l := pos - mouth; var inside := into(pos) >= 0 or into(pos - pos.normalized() * 5) >= 0   # 箱は、目より 5 m 高く置かれる (heavens.gd)
	if not inside and l.length() > 44: return []
	var far := 0.0 if inside else maxf(l.dot(out), 0); var half := clampf(far, 7, 22); var up := mouth.normalized(); var flat := out.slide(up).normalized()
	return [Transform3D(Basis(up.cross(flat), up, flat), mouth + flat * maxf(far, half + 1) + (Vector3.ZERO if inside else l.slide(flat))), half]

# --- 掘る --- 空洞の床が、足もとの地面より低い遺産に使う。Planet.pits に足すと、そこの地面が下がる (Planet.cut)。星を作り終える前に足すこと
# 掘ってよいのは、遺産の形にすっかり隠れる所だけ。その範囲を share で答える形を、場所ごとに作る
class Pit:
	var dir: Vector3; var near: float; var base: float; var into: Basis; var bed: float   # bed: 掘った底の高さ (節の座標)
	func _init(p: Planet, n: Node3D, low: float, reach: float) -> void: dir = n.position.normalized(); near = cos(reach / p.R); base = n.position.length(); into = n.basis.inverse(); bed = low
	# 掘る度合い 0〜1。l は節の座標の、足もとの面の上の点。裏の糸からも呼ぶので、値の型を決めておく
	func share(_l: Vector3) -> float: return 0.0
	# land: いまの地面の、星の中心からの距離。戻り値は、そこを下げる深さ
	func deep(d: Vector3, land: float) -> float: return 0.0 if d.dot(dir) < near else maxf(land - base - bed, 0) * share(into * d * base)
