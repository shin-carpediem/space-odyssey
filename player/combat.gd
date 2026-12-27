class_name Combat
# 宇宙海賊と、宇宙に現れる星の獣との戦い。敵も弾も world の直下に置き、浮動原点と一緒に動かす。
class Pirate extends Node3D:
	var hp: float
	var reload := 2.0
	var rethink := 0.0       # 次に狙う位置を変えるまで
	var drift := Vector3.ZERO
	var r := 8.0             # 当たりの半径。星の獣は大きい
	var body: Monsters.Foe   # 星の獣の体。海賊には無い

class Bolt extends MeshInstance3D:
	var vel: Vector3
	var life := 1.6
	var mine: bool

var g: Game
var pirates: Array[Pirate] = []
var bolts: Array[Bolt] = []
var next_raid := 180.0
var _cooldown := 0.0
var _bolt_mesh := {}

func _init(game: Game) -> void: g = game

func active() -> bool: return not pirates.is_empty()

func clear() -> void:
	for n in pirates + bolts: n.queue_free()
	pirates.clear(); bolts.clear()

func enter_system() -> void:
	clear()
	next_raid = randf_range(135, 270)

func tick(dt: float) -> void:
	_cooldown -= dt
	if Controls.on("fire") and _cooldown <= 0: _shoot()
	for b in bolts.duplicate():
		_advance(b, dt)
	var sys := g.progress.sys_id
	if g.alt > 900 and sys != Galaxy.START and sys != 0 and not active():
		next_raid -= dt
		if next_raid < 0:
			next_raid = randf_range(210, 390)
			if randf() < .5: spawn(Monsters.ASTRAL.pick_random()); g.hud.say("時空が裂け、星をかたどる巨きな影が現れた", 5)
			else:
				for i in randi_range(1, 3): spawn()
				g.hud.say("警告: 宇宙海賊が接近中!", 5)
	for e in pirates.duplicate(): _hunt(e, dt)

func _shoot() -> void:
	_cooldown = .13
	var ship := g.ship
	for x in [-3.2, 3.2]:
		var from: Vector3 = ship.position + ship.basis * Vector3(x, -.2, -3)
		fire(from, (ship.position - ship.basis.z * 700 - from).normalized() * 1400 + ship.vel, true)

const SCALE := 3.0   # 宇宙の星の獣は、地上のものよりさらに大きい
# shape を渡すと、海賊の代わりに、その姿の星の獣が時空の歪みから現れる
func spawn(shape := "") -> void:
	var e := Pirate.new()
	e.position = g.ship.position - g.ship.basis.z * 1500 + _jitter() * 200
	e.hp = 40 + 60 * (1.0 - g.progress.here().pos.length() / Galaxy.RADIUS)   # 中心に近いほど手ごわい
	if shape == "": Ship.model(e, Color(.2, .18, .2), Color(.75, .06, .06), Color(1, .3, .1))
	else:
		var k: String = Monsters.KINDS.keys().filter(func(n): return Monsters.KINDS[n][1] == shape)[0]; var row: Array = Monsters.KINDS[k]; var big: float = row[4] * SCALE
		var m := Monsters.Foe.new(k, Vector3.ZERO, Vector3.FORWARD); m.scale = Vector3.ONE * big; m.position.y = -1.9 * big; e.add_child(m); e.body = m   # 体の芯を中心に据える
		e.r = big * 1.5; e.hp = row[5] * 3; e.look_at_from_position(e.position, g.ship.position, g.ship.basis.y)
		Monsters.rift(g.world, e.position, e.basis.y, -e.basis.z, big * 4.5, big * 3.5, Color(row[3]))
		m.scale *= .01; m.create_tween().tween_property(m, "scale", Vector3.ONE * big, Monsters.EMERGE)
	g.world.add_child(e); pirates.append(e)

static func _jitter() -> Vector3: return Vector3(randfn(0, 1), randfn(0, 1), randfn(0, 1))

func _hunt(e: Pirate, dt: float) -> void:
	if e.body: e.body.phase += dt * 2.5; e.body.sway()   # 宇宙でも腕や輪を揺らす
	var to := g.ship.position + e.drift - e.position
	var dist := g.ship.position.distance_to(e.position)
	e.rethink -= dt
	if e.rethink < 0:
		e.rethink = randf_range(1.5, 4)
		e.drift = _jitter() * 90
	if dist < 70 + e.r * 3: to = -to
	var q := Basis.looking_at(to.normalized(), e.basis.y if absf(to.normalized().dot(e.basis.y)) < .98 else e.basis.x).get_rotation_quaternion()
	e.quaternion = e.quaternion.slerp(q, 1 - exp(-1.7 * dt)).normalized()
	e.position += -e.basis.z * (260 if dist > 900 else 130) * dt
	e.reload -= dt
	if dist < 800 and e.reload < 0 and -e.basis.z.dot((g.ship.position - e.position).normalized()) > .93:
		e.reload = randf_range(1.05, 2.4)
		var lead := g.ship.position + g.ship.vel * dist / 600
		fire(e.position - e.basis.z * (e.r * .7), (lead - e.position + _jitter() * dist * .02).normalized() * 600, false)
	if dist > 7000: e.queue_free(); pirates.erase(e)

func fire(from: Vector3, v: Vector3, mine: bool) -> void:
	if not _bolt_mesh.has(mine):
		var bm := Shape.box(.18, .18, 9)
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = Color(.8, 3, 5) if mine else Color(5, .8, .4)
		bm.material = m; _bolt_mesh[mine] = bm
	var b := Bolt.new()
	b.mesh = _bolt_mesh[mine]; b.vel = v; b.mine = mine
	g.world.add_child(b); bolts.append(b)
	var ship := g.ship
	b.look_at_from_position(from, from + v, ship.basis.y if absf(v.normalized().dot(ship.basis.y)) < .98 else ship.basis.x)

const LASER := 20.0
# 弾を進める
func _advance(b: Bolt, dt: float) -> void:
	var from := b.position
	var to := from + b.vel * dt
	b.position = to
	b.life -= dt
	var hits := func(n: Node3D, r: float) -> bool: return Geometry3D.get_closest_point_to_segment(n.position, from, to).distance_to(n.position) < r
	if b.mine:
		for e in pirates.duplicate():
			if not hits.call(e, e.r): continue
			b.life = 0; strike(e, LASER)
			break
	elif hits.call(g.ship, 4.0):
		b.life = 0   # こちらの船は傷つかない
	if b.life <= 0: b.queue_free(); bolts.erase(b)

func strike(e: Pirate, power: float) -> void:
	e.hp -= power
	if e.hp > 0: return
	explode(e.position); e.queue_free(); pirates.erase(e)
	g.hud.say("海賊を撃破" if e.r <= 8 else "星の獣を討ち取った", 3)

func pirate_ahead(look: Vector3, far: float) -> Pirate:
	var best: Pirate; var ba := .12
	for e in pirates:
		var to := e.position - g.cam.position
		if to.length() < far and look.angle_to(to) < ba: ba = look.angle_to(to); best = e
	return best

func explode(pos: Vector3) -> void:
	Shape.spray(g.world, pos, Color(5, 1.8, .4), 60, 60, 1.4)
