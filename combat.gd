class_name Combat
# 宇宙海賊との戦い。海賊も弾も world の直下に置き、浮動原点と一緒に動かす。
class Pirate extends Node3D:
	var hp: float
	var reload := 2.0
	var rethink := 0.0       # 次に狙う位置を変えるまで
	var drift := Vector3.ZERO

class Bolt extends MeshInstance3D:
	var vel: Vector3
	var life := 1.6
	var mine: bool

var g: Game
var pirates: Array[Pirate] = []
var bolts: Array[Bolt] = []
var next_raid := 60.0
var _cooldown := 0.0
var _bolt_mesh := {}

func _init(game: Game) -> void: g = game

func active() -> bool: return not pirates.is_empty()

func clear() -> void:
	for n in pirates + bolts: n.queue_free()
	pirates.clear(); bolts.clear()

func enter_system() -> void:
	clear()
	next_raid = randf_range(45, 90)

func tick(dt: float) -> void:
	_cooldown -= dt
	if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and _cooldown <= 0: _shoot()
	var sys := g.progress.sys_id
	if g.alt > 900 and sys != Galaxy.START and sys != 0 and not active():
		next_raid -= dt
		if next_raid < 0:
			next_raid = randf_range(70, 130)
			for i in randi_range(1, 3): spawn()
			g.hud.say("警告: 宇宙海賊が接近中!", 5)
	for e in pirates.duplicate(): _hunt(e, dt)
	for b in bolts.duplicate():
		if _advance(b, dt): return

func _shoot() -> void:
	_cooldown = .13
	g.sfx.play("laser")
	var ship := g.ship
	for x in [-3.2, 3.2]:
		var from: Vector3 = ship.position + ship.basis * Vector3(x, -.2, -3)
		fire(from, (ship.position - ship.basis.z * 700 - from).normalized() * 1400 + ship.vel, true)

func spawn() -> void:
	var e := Pirate.new()
	Ship.model(e, Color(.2, .18, .2), Color(.75, .06, .06), Color(1, .3, .1))
	e.position = g.ship.position - g.ship.basis.z * 1500 + _jitter() * 200
	e.hp = 40 + 60 * (1.0 - g.progress.here().pos.length() / Galaxy.RADIUS)   # 中心に近いほど手ごわい
	g.world.add_child(e); pirates.append(e)

static func _jitter() -> Vector3: return Vector3(randfn(0, 1), randfn(0, 1), randfn(0, 1))

func _hunt(e: Pirate, dt: float) -> void:
	var to := g.ship.position + e.drift - e.position
	var dist := g.ship.position.distance_to(e.position)
	e.rethink -= dt
	if e.rethink < 0:
		e.rethink = randf_range(1.5, 4)
		e.drift = _jitter() * 90
	if dist < 70: to = -to
	var q := Basis.looking_at(to.normalized(), e.basis.y if absf(to.normalized().dot(e.basis.y)) < .98 else e.basis.x).get_rotation_quaternion()
	e.quaternion = e.quaternion.slerp(q, 1 - exp(-1.7 * dt)).normalized()
	e.position += -e.basis.z * (260 if dist > 900 else 130) * dt
	e.reload -= dt
	if dist < 800 and e.reload < 0 and -e.basis.z.dot((g.ship.position - e.position).normalized()) > .93:
		e.reload = randf_range(.35, .8)
		var lead := g.ship.position + g.ship.vel * dist / 600
		fire(e.position - e.basis.z * 5, (lead - e.position + _jitter() * dist * .02).normalized() * 600, false)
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

# 弾を進める。プレイヤーが撃墜されたら true
func _advance(b: Bolt, dt: float) -> bool:
	var from := b.position
	var to := from + b.vel * dt
	b.position = to
	b.life -= dt
	var hits := func(n: Node3D, r: float) -> bool: return Geometry3D.get_closest_point_to_segment(n.position, from, to).distance_to(n.position) < r
	if b.mine:
		for e in pirates.duplicate():
			if not hits.call(e, 8.0): continue
			b.life = 0; e.hp -= g.progress.laser_damage(); g.sfx.play("hit")
			if e.hp <= 0:
				explode(e.position); e.queue_free(); pirates.erase(e)
				g.progress.defeat_pirate(); g.reward("海賊を撃破", "pirate", 3)
			break
	elif hits.call(g.ship, 4.0):
		b.life = 0
		if g.damage(8, "海賊に撃墜された"): return true
	if b.life <= 0: b.queue_free(); bolts.erase(b)
	return false

func explode(pos: Vector3) -> void:
	g.sfx.play("boom")
	var p := CPUParticles3D.new()
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.albedo_color = Color(5, 1.8, .4)
	p.mesh = Shape.ball(.8, 1.6, 6); p.mesh.material = m
	p.one_shot = true; p.amount = 60; p.explosiveness = 1; p.lifetime = 1.4; p.local_coords = true
	p.spread = 180; p.gravity = Vector3.ZERO
	p.initial_velocity_min = 10; p.initial_velocity_max = 60
	var c := Curve.new(); c.add_point(Vector2(0, 1)); c.add_point(Vector2(1, 0))
	p.scale_amount_curve = c
	p.position = pos
	g.world.add_child(p)
	p.emitting = true
	g.get_tree().create_timer(2).timeout.connect(p.queue_free)
