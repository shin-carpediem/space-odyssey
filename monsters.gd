class_name Monsters
# 魔法で倒す敵。街の外を歩いていると現れ、近づいて襲ってくる。倒すとクリスタルを落とす。
const MAX := 4
# 名前: [読み, 姿, 体色, 光る色, 大きさ, 体力, 速さ, 攻撃力, 浮く高さ]
const KINDS := {
	"Umbra": ["ウンブラ", "beast", "1c1826", "ff3a2a", 1.3, 90.0, 6.5, 7.0, 0.0],            # ラテン語: 影
	"Coloso": ["コロソ", "giant", "6a6156", "ffa52a", 2.4, 260.0, 3.0, 16.0, 0.0],           # スペイン語: 巨像
	"Ἀράχνη": ["アラクネ", "spider", "2c2140", "c05aff", 1.5, 120.0, 5.5, 9.0, 0.0],         # ギリシャ語: 蜘蛛
	"Nachtdrache": ["ナハトドラッヘ", "wyrm", "27333f", "3ad8ff", 2.0, 180.0, 8.0, 12.0, 7.0],  # ドイツ語: 夜の竜
	"Gazer": ["ゲイザー", "gazer", "22302c", "7affc0", 1.3, 70.0, 4.5, 8.0, 1.2]}              # 英語: 見つめるもの

class Foe extends Node3D:
	var kind: String; var row: Array
	var hp: float; var pos: Vector3; var fwd: Vector3
	var phase := randf() * TAU
	var bite := 1.0           # 次に噛みつけるまで
	var hurt := 0.0           # 打たれてのけぞっている残り秒
	var dying := -1.0         # 倒れてからの秒
	var _limbs := []

	func _init(k: String, at: Vector3, face: Vector3) -> void:
		kind = k; row = KINDS[k]; hp = row[5]; pos = at; fwd = face
		var made: Array = Monsters.sculpt(k)
		var b := MeshInstance3D.new(); b.mesh = made[0]; add_child(b)
		for l in made[1]:
			var n := MeshInstance3D.new(); n.mesh = l[0]; n.position = l[1]; add_child(n); _limbs.append([n, l[2], l[3], l[4]])

	func big() -> float: return row[4]
	func heart() -> Vector3: return pos + pos.normalized() * big() * .9    # 狙う所
	func crown() -> Vector3: return pos + pos.normalized() * big() * 2.1   # 名札を出す所

	func take(dmg: float) -> void:
		hp -= dmg; hurt = .35

	# me へ寄って噛みつく。噛みついたら true
	func tick(p: Planet, me: Vector3, dt: float) -> bool:
		var up := pos.normalized(); var sz := big()
		if dying >= 0:
			dying += dt; scale = Vector3.ONE * sz * maxf(.01, 1 - dying * 1.6); position = pos - up * dying * sz
			return false
		var to := (me - pos).slide(up); var reach := 1.6 + sz * 1.3
		if to.length() > .1: fwd = (fwd + to.normalized() * dt * 4).slide(up).normalized()
		var spd: float = (row[6] if to.length() > reach else 0.0) * (-.8 if hurt > 0 else 1.0)
		var dir := (pos + fwd * spd * dt).normalized()
		if p.in_city(dir): dir = up   # 街には入らない
		pos = dir * (p.R + maxf(p.height(dir), p.sea) + row[8])
		phase += dt * (3 + absf(spd)); hurt = maxf(0, hurt - dt); bite -= dt
		var lunge := maxf(0, bite - 1.2) * 2.5   # 噛みついた直後に前へ出る
		transform = Transform3D(Basis.looking_at(fwd.slide(dir).normalized(), dir).scaled_local(Vector3.ONE * sz * (1 + hurt * .5)), pos + dir * (absf(sin(phase)) * .08 * sz + row[8] * .15 * sin(phase * .4)) + fwd * lunge)
		for l in _limbs: l[0].basis = Basis(l[1], sin(phase + l[2]) * l[3])
		if to.length() > reach + .6 or bite > 0 or absf(me.length() - pos.length()) > sz * 2 + 3: return false
		bite = 1.6
		return true

var g: Game
var list: Array[Foe] = []
var planet: Planet
var wait := 6.0              # 次の出現まで
static var _made := {}

func _init(game: Game) -> void: g = game

func clear() -> void:
	for f in list:
		if is_instance_valid(f): f.free()
	list.clear(); planet = null

# その星に出る3種
static func kinds(p: Planet) -> Array:
	var all := KINDS.keys(); var h := hash(p.body.name)
	return range(3).map(func(i): return all[(h + i) % all.size()])

func spawn(p: Planet, k: String, at: Vector3, face: Vector3) -> Foe:
	if planet != p: clear(); planet = p
	var f := Foe.new(k, at, face)
	p.add_child(f); list.append(f); f.tick(p, at + face, 0)
	Fx.burst(p, f.heart(), Color(KINDS[k][3]), f.big() * 2.5, .7)
	return f

# me(惑星ローカル)のまわり。街の中と海の上、遺構のそばには出ない
func tick(p: Planet, me: Vector3, dt: float) -> void:
	if planet != p: clear(); planet = p
	wait -= dt
	if wait < 0 and list.size() < MAX and g.on_foot() and not p.in_city(me.normalized()):
		wait = randf_range(5, 11)
		var up := me.normalized(); var side := up.cross(Vector3(.3, .7, .64)).normalized().rotated(up, randf() * TAU)
		var dir := (up + side * randf_range(38, 65) / p.R).normalized()
		if p.height(dir) > p.sea + 1 and not p.in_city(dir, City.RADIUS + 30) and not (p.ruin and (dir * p.R).distance_to(p.ruin.position) < 150):
			var ks := kinds(p)
			spawn(p, ks[randi() % ks.size()], dir * (p.R + p.height(dir)), -side); g.sfx.play("spark")
	for f in list.duplicate():
		if f.dying > .6 or f.pos.distance_to(me) > 330: f.queue_free(); list.erase(f)
		elif f.tick(p, me, dt): g.damage(f.row[7], "%s に倒された" % f.kind)

func _hit(f: Foe, dmg: float) -> void:
	if f.dying >= 0: return
	f.take(dmg)
	Fx.burst(planet, f.heart(), Color(f.row[3]), f.big() * 1.5, .4)
	if f.hp > 0: return
	f.dying = 0
	g.progress.defeat_monster(); g.reward("%s を討伐" % f.kind, "monster", 3); g.sfx.play("pick")

# at から r 以内の敵を打つ。打った数を返す
func hit_near(at: Vector3, r: float, dmg: float) -> int:
	var hits := list.filter(func(f): return f.dying < 0 and f.pos.distance_to(at) < r + f.big() + f.row[8])
	for f in hits: _hit(f, dmg)
	return hits.size()

# from から to への線に触れる敵を打つ
func hit_line(from: Vector3, to: Vector3, width: float, dmg: float) -> int:
	var hits := list.filter(func(f): return f.dying < 0 and Geometry3D.get_closest_point_to_segment(f.heart(), from, to).distance_to(f.heart()) < width + f.big())
	for f in hits: _hit(f, dmg)
	return hits.size()

# 視線の先の敵(少しそれていても狙いが吸いつく)
func ahead(eye: Vector3, look: Vector3, far: float) -> Foe:
	var best: Foe; var ba := .3
	for f in list:
		var to := f.heart() - eye
		if f.dying < 0 and to.length() < far and look.angle_to(to) < ba: ba = look.angle_to(to); best = f
	return best

# --- 姿 --- 正面は -Z、足元が y=0、大きさ1で背丈およそ1.5m。[体, [[部品, 付け根, 回転軸, 位相, 振れ幅]...]]
static func sculpt(k: String) -> Array:
	if _made.has(k): return _made[k]
	var row: Array = KINDS[k]
	var a := Themes.mat(Color(row[2]), 0, 0, .7, 5); var b := Themes.mat(Color(row[2]).lightened(.18), 0, .3, .5, 5); var lit := Themes.mat(Color(row[3]), 3.5)
	var o := []; var j := []
	var v := func(x: float, y: float, z: float) -> Vector3: return Vector3(x, y, z)
	var limb := func(parts: Array, at: Vector3, axis: Vector3, ph: float, swing: float) -> void: j.append([Shape.merge(parts), at, axis, ph, swing])
	var eyes := func(x: float, y: float, z: float, r: float) -> void:
		for s in [-1, 1]: o.append(Shape.blob(r, r * .6, r, s * x, y, z, lit))
	match row[1]:
		"beast":   # 棘のある黒い狼
			o.append_array([Shape.blob(.36, .4, .5, 0, 1.0, -.4, a), Shape.blob(.28, .3, .6, 0, .92, .3, a), Shape.bone(v.call(0, 1.1, -.7), v.call(0, 1.3, -1.1), .22, .18, a), Shape.blob(.22, .2, .3, 0, 1.33, -1.2, a), Shape.blob(.12, .1, .26, 0, 1.25, -1.48, b), Shape.blob(.1, .03, .2, 0, 1.17, -1.45, lit), Shape.bone(v.call(0, .95, .8), v.call(0, 1.35, 1.6), .1, .02, a)])
			eyes.call(.12, 1.42, -1.36, .05)
			for s in [-1, 1]: o.append(Shape.bone(v.call(s * .14, 1.48, -1.1), v.call(s * .24, 1.9, -.92), .07, .0, b))
			for i in 7: o.append(Shape.bone(v.call(0, 1.3 - i * .04, -.6 + i * .2), v.call(0, 1.75 - i * .07, -.45 + i * .22), .07, .0, b))
			for s in [-1, 1]: for e in [-1, 1]:
				limb.call([Shape.bone(Vector3.ZERO, v.call(0, -.5, .08 * e), .13, .09, a), Shape.bone(v.call(0, -.5, .08 * e), v.call(0, -.88, -.05), .09, .06, a), Shape.blob(.1, .06, .16, 0, -.9, -.12, b)] + range(3).map(func(q): return Shape.bone(v.call((q - 1) * .06, -.92, -.2), v.call((q - 1) * .07, -.96, -.36), .025, .0, lit)), v.call(s * .27, .95, e * .5 - .05), Vector3.RIGHT, 0.0 if s * e > 0 else PI, .6)
		"giant":   # 胸に炉を抱えた岩の巨像
			o.append_array([Shape.blob(.56, .6, .44, 0, 1.4, 0, a), Shape.blob(.42, .3, .36, 0, .88, 0, b), Shape.blob(.25, .27, .25, 0, 2.08, -.04, a), Shape.blob(.17, .045, .08, 0, 2.1, -.23, lit), Shape.blob(.17, .2, .1, 0, 1.42, -.4, lit)])
			for i in 9: o.append(Shape.blob(.2 + .06 * sin(i * 3.1), .16, .2, cos(i * 2.4) * .45, 1.55 + sin(i * 1.7) * .35, .25 + cos(i * 1.3) * .12, b))
			for s in [-1, 1]:
				o.append(Shape.blob(.32, .28, .32, s * .66, 1.78, 0, b)); o.append(Shape.bone(v.call(s * .6, 1.95, 0), v.call(s * .78, 2.35, .05), .14, .0, a))
				limb.call([Shape.bone(Vector3.ZERO, v.call(0, -.55, 0), .2, .17, a), Shape.bone(v.call(0, -.55, 0), v.call(0, -1.05, -.08), .2, .26, b), Shape.blob(.3, .26, .3, 0, -1.2, -.1, a), Shape.blob(.31, .05, .31, 0, -.6, 0, lit)], v.call(s * .74, 1.7, 0), Vector3.RIGHT, 0.0 if s > 0 else PI, .7)
				limb.call([Shape.bone(Vector3.ZERO, v.call(0, -.8, 0), .24, .22, a), Shape.blob(.3, .14, .38, 0, -.84, -.08, b)], v.call(s * .3, .9, 0), Vector3.RIGHT, PI if s > 0 else 0.0, .45)
		"spider":  # 紫に光る紋の大蜘蛛
			o.append_array([Shape.blob(.5, .42, .62, 0, .85, .6, a), Shape.blob(.34, .27, .38, 0, .72, -.15, b), Shape.blob(.2, .17, .2, 0, .7, -.55, a), Shape.blob(.22, .04, .3, 0, 1.26, .55, lit), Shape.blob(.1, .03, .12, 0, 1.2, 1.0, lit)])
			for i in 3: eyes.call(.05 + i * .055, .8 - i * .03, -.7 + i * .04, .035)
			for s in [-1, 1]:
				o.append(Shape.bone(v.call(s * .07, .62, -.7), v.call(s * .05, .38, -.82), .04, .0, lit))
				for i in 4:
					var z := -.4 + i * .28; var out := Vector3(s * .75, .55, z * .7); var tip := Vector3(s * 1.35, -.72, z * 1.7)
					limb.call([Shape.bone(Vector3.ZERO, out, .07, .05, a), Shape.bone(out, tip, .05, .012, b), Shape.blob(.06, .06, .06, out.x, out.y, out.z, lit)], v.call(s * .25, .72, z * .5), Vector3.UP, i * 1.7 + (0.0 if s > 0 else PI), .32)
		"wyrm":    # 夜空を泳ぐ竜
			for i in 12:
				var t := i / 11.0; var r := .34 * sin(PI * (.12 + t * .88)) + .05
				o.append(Shape.blob(r, r * .95, .34, sin(t * 7) * .2, 1.0 + sin(t * 5) * .12, -.7 + t * 3.2, a)); o.append(Shape.blob(r * .5, .03, .2, sin(t * 7) * .2, 1.0 + sin(t * 5) * .12 - r * .92, -.7 + t * 3.2, lit))
				if i % 2: o.append(Shape.bone(v.call(sin(t * 7) * .2, 1.0 + r, -.7 + t * 3.2), v.call(sin(t * 7) * .2, 1.25 + r, -.55 + t * 3.2), .06, .0, b))
			o.append_array([Shape.bone(v.call(0, 1.05, -.75), v.call(0, 1.4, -1.25), .24, .18, a), Shape.blob(.22, .18, .34, 0, 1.45, -1.45, a), Shape.blob(.14, .1, .26, 0, 1.38, -1.78, b), Shape.blob(.11, .025, .2, 0, 1.3, -1.76, lit)])
			eyes.call(.14, 1.55, -1.56, .05)
			for s in [-1, 1]:
				o.append(Shape.bone(v.call(s * .12, 1.6, -1.35), v.call(s * .3, 1.95, -.95), .06, .0, b))
				limb.call([Shape.bone(Vector3.ZERO, v.call(s * 1.0, .35, .1), .09, .05, a), Shape.bone(v.call(s * 1.0, .35, .1), v.call(s * 2.2, .1, .5), .05, .01, a)] + range(4).map(func(q): return Shape.blob(.42, .015, .34 + q * .09, s * (.45 + q * .5), .22 - q * .03, .45 + q * .1, b)), v.call(s * .3, 1.25, -.2), Vector3.BACK, 0.0, .55)
		"gazer":   # 宙に浮く一つ目。触手を垂らして漂う
			var dark := Themes.mat(Color(.005, .005, .01), 0, 0, 1)
			o.append_array([Shape.blob(.52, .5, .5, 0, 1.2, 0, a), Shape.blob(.3, .3, .1, 0, 1.2, -.43, lit), Shape.blob(.07, .2, .05, 0, 1.2, -.52, dark), Shape.blob(.4, .12, .3, 0, 1.5, -.3, b), Shape.blob(.36, .08, .26, 0, .93, -.3, b)])
			for i in 7: o.append(Shape.bone(Vector3(cos(i * .9) * .3, 1.6, sin(i * .9) * .3), Vector3(cos(i * .9) * .55, 2.0 + .12 * sin(i * 2.0), sin(i * .9) * .55), .08, .0, b))
			for i in 6:
				var q := i * TAU / 6; var mid := Vector3(cos(q) * .16, -.5, sin(q) * .16)
				limb.call([Shape.bone(Vector3.ZERO, mid, .08, .05, a), Shape.bone(mid, mid + Vector3(cos(q) * .1, -.55, sin(q) * .1), .05, .0, b), Shape.blob(.05, .05, .05, mid.x, mid.y, mid.z, lit)], Vector3(cos(q) * .3, .8, sin(q) * .3), Vector3(-sin(q), 0, cos(q)), i * 1.1, .4)
	_made[k] = [Shape.merge(o), j]
	return _made[k]
