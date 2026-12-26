class_name Monsters
# 魔法で倒す敵。街の外を歩いていると現れ、近づいて襲ってくる。倒すとクリスタルを落とす。
const MAX := 4
# 名前: [読み, 姿, 体色, 光る色, 大きさ, 体力, 速さ, 攻撃力, 浮く高さ]
const KINDS := {
	"Umbra": ["ウンブラ", "beast", "1c1826", "ff3a2a", 1.3, 90.0, 6.5, 7.0, 0.0],            # ラテン語: 影
	"Coloso": ["コロソ", "giant", "6a6156", "ffa52a", 2.4, 260.0, 3.0, 16.0, 0.0],           # スペイン語: 巨像
	"Ἀράχνη": ["アラクネ", "spider", "2c2140", "c05aff", 1.5, 120.0, 5.5, 9.0, 0.0],         # ギリシャ語: 蜘蛛
	"Nachtdrache": ["ナハトドラッヘ", "wyrm", "27333f", "3ad8ff", 2.0, 180.0, 8.0, 12.0, 7.0],  # ドイツ語: 夜の竜
	"Gazer": ["ゲイザー", "gazer", "22302c", "7affc0", 1.3, 70.0, 4.5, 8.0, 1.2],              # 英語: 見つめるもの
	# ここから下は見上げるほどの巨体
	"Saxum": ["サクスム", "crag", "5a544c", "ff7a1a", 5.0, 520.0, 2.4, 18.0, 0.0],             # ラテン語: 岩
	"Eisberg": ["アイスベルク", "berg", "8fc4e0", "5ae0ff", 5.0, 460.0, 2.6, 16.0, 2.0],       # ドイツ語: 氷山
	"Selva": ["セルバ", "treant", "4a3524", "b6ff4a", 4.5, 420.0, 2.8, 15.0, 0.0],             # スペイン語: 密林
	"Τιτάν": ["ティターン", "titan", "5d5a66", "ffd24a", 9.0, 900.0, 3.6, 20.0, 0.0]}          # ギリシャ語: 巨人
const HUGE := 5              # KINDS の先頭から、ふつうの大きさの敵の数

class Foe extends Node3D:
	var kind: String; var row: Array
	var hp: float; var pos: Vector3; var fwd: Vector3
	var phase := randf() * TAU
	var bite := 1.0           # 次に噛みつけるまで
	var hurt := 0.0           # 打たれてのけぞっている残り秒
	var dying := -1.0         # 倒れてからの秒
	var held := 0.0           # 封じられて動けない残り秒
	var _skel: Skeleton3D
	var _moves := []          # [骨, 回転軸, 位相, 振れ幅, 型]
	var tall: float           # 大きさ1のときの背丈

	func _init(k: String, at: Vector3, face: Vector3) -> void:
		kind = k; row = KINDS[k]; hp = row[5]; pos = at; fwd = face
		var m := Monsters.sculpt(k); add_child(m)
		_skel = m.find_children("*", "Skeleton3D", true, false)[0]
		tall = m.find_children("*", "MeshInstance3D", true, false)[0].get_aabb().end.y
		var mv := Species.moves_of(row[1])
		for b in mv: _moves.append([_skel.find_bone(b), Vector3(mv[b][0][0], mv[b][0][1], mv[b][0][2]), mv[b][1], mv[b][2], int(mv[b][3])])

	func big() -> float: return row[4]
	func heart() -> Vector3: return pos + pos.normalized() * big() * .9    # 狙う所
	func crown() -> Vector3: return pos + pos.normalized() * (big() * tall + row[8] + .4)   # 名札を出す所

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
		var spd: float = (row[6] if to.length() > reach and held <= 0 else 0.0) * (-.8 if hurt > 0 else 1.0)
		held -= dt
		var dir := (pos + fwd * spd * dt).normalized()
		if p.in_city(dir): dir = up   # 街には入らない
		pos = dir * (p.R + maxf(p.height(dir), p.sea) + row[8])
		phase += dt * (3 + absf(spd)) / maxf(1, sz * .4); hurt = maxf(0, hurt - dt); bite -= dt
		var lunge := maxf(0, bite - 1.2) * 2.5   # 噛みついた直後に前へ出る
		transform = Transform3D(Basis.looking_at(fwd.slide(dir).normalized(), dir).scaled_local(Vector3.ONE * sz * (1 + hurt * .5)), pos + dir * (absf(sin(phase)) * .08 * sz + row[8] * .15 * sin(phase * .4)) + fwd * lunge)
		for m in _moves:
			var s := sin(phase + m[2])
			_skel.set_bone_pose_rotation(m[0], Quaternion(m[1], (maxf(s, 0) if m[4] == 1 else s) * m[3]))
		if to.length() > reach + .6 or bite > 0 or held > 0 or absf(me.length() - pos.length()) > sz * 2 + 3: return false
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

# その星に出る4種。ふつうの敵と巨体が2種ずつ
static func kinds(p: Planet) -> Array:
	var all := KINDS.keys(); var h := hash(p.body.name); var huge := all.size() - HUGE
	return range(2).map(func(i): return all[(h + i) % HUGE]) + range(2).map(func(i): return all[HUGE + (h + i) % huge])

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
			spawn(p, ks[randi() % ks.size()], dir * (p.R + p.height(dir)), -side)
	for f in list.duplicate():
		if f.dying > .6 or f.pos.distance_to(me) > 330: f.queue_free(); list.erase(f)
		elif f.tick(p, me, dt): g.damage(f.row[7], "%s に倒された" % f.kind)

func _hit(f: Foe, dmg: float) -> void:
	if f.dying >= 0: return
	f.take(dmg)
	Fx.burst(planet, f.heart(), Color(f.row[3]), f.big() * 1.5, .4)
	if f.hp > 0: return
	f.dying = 0
	var prize := "giant" if f.big() > 4 else "monster"   # 巨体は実入りも大きい
	g.progress.defeat_monster(prize); g.reward("%s を討伐" % f.kind, prize, 3)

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

# --- 姿 --- 形は creatures/make.py が彫った骨つきの体。肌は shaders/fur.gdshader、目や紋は光る
const COAT := {"beast": 0, "giant": 4, "spider": 0, "wyrm": 2, "gazer": 5, "crag": 4, "berg": 7, "treant": 8, "titan": 4}
const ACCENT := {"berg": "e6f8ff", "treant": "2f6a25", "titan": "8a6a3a"}   # 無ければ体色を少し明るく
static func sculpt(k: String) -> Node3D:
	var row: Array = KINDS[k]
	if not _made.has(k): _made[k] = [Shape.shader("fur", {"skin": Color(row[2]), "accent": Color(ACCENT[row[1]]) if ACCENT.has(row[1]) else Color(row[2]).lightened(.18), "coat": COAT[row[1]], "seed": float(k.hash() % 97)}), Themes.mat(Color(row[3]), 3.5)]
	var n: Node3D = load("res://creatures/%s.glb" % row[1]).instantiate()
	var mi: MeshInstance3D = n.find_children("*", "MeshInstance3D", true, false)[0]
	for i in mi.mesh.get_surface_count(): mi.set_surface_override_material(i, _made[k][i])
	return n
