class_name Ship extends Node3D
# プレイヤーの宇宙船。操縦・視点・外観。機首は -Z。
var ext := Node3D.new()      # 外から見た船体(操縦席視点では隠す)
var gear := Node3D.new()     # 着陸脚
var pit := Cockpit.new()
var cockpit := true          # V で外からの視点と切り替え
var flames: Array
var speed := 0.0
var vel := Vector3.ZERO
var turn := Vector2.ZERO     # 旋回の勢い
var cam_rot := Quaternion.IDENTITY   # 外からの視点は遅れてついてくる

func _init() -> void:
	flames = model(ext, Color(.82, .85, .9), Color(.95, .45, .12), Color(.35, .75, 1))
	_legs()
	ext.add_child(gear)
	add_child(ext)
	add_child(pit)

func stop() -> void:
	speed = 0; vel = Vector3.ZERO

# 舵と加減速。clear は障害物までの距離で、最高速を決める → 減速操作なしで惑星に近づける
func steer(mouse: Vector2, clear: float, near: Planet, alt: float, dt: float) -> void:
	var boost := Controls.on("boost")
	var top := clampf(clear * .7, 260, 9000) if boost else clampf(clear * .5, 90, 260)
	var move := Controls.move()
	var target := top if boost else move.y * (top if move.y > 0 else 25.0)
	var rate := 1.6 if target > speed or move.y < 0 or speed > top else .35
	speed = lerpf(speed, target, 1 - exp(-rate * dt * (2.5 if speed > top else 1.0)))
	turn = turn.lerp(mouse * .0022 / maxf(dt, .004), 1 - exp(-9 * dt)).limit_length(2.4)
	var roll := -move.x if absf(move.x) > .35 else 0.0   # スティックを前に倒したときの少しの傾きでは回らない
	basis = (basis * Basis.from_euler(Vector3(-turn.y * dt, -turn.x * dt, roll * 1.9 * dt))).orthonormalized()
	if near.landable and alt < 900 and roll == 0:  # 大気圏内は自動で水平に
		var up := (position - near.position).normalized()
		var level := basis.x.slide(up)
		if level.length() > .15 and basis.y.dot(up) > -.3:
			rotate_object_local(Vector3.BACK, basis.x.signed_angle_to(level.normalized(), basis.z) * minf(1, dt * 1.5))
	vel = vel.lerp(-basis.z * speed, 1 - exp(-4 * dt))

func burn() -> void:
	for f in flames:
		f.scale = Vector3(1, .25 + clampf(speed / 260, 0, 1) * 1.2 + float(Controls.on("boost")) * 1.3 + randf() * .15, 1)

func idle() -> void:
	stop(); turn = Vector2.ZERO
	for f in flames: f.scale.y = .2

# 船を降りて外から見るとき
func show_outside() -> void:
	pit.visible = false; ext.visible = true; gear.visible = true

func aim_camera(cam: Camera3D, near: Planet, alt: float, gear_down: bool, dt: float) -> void:
	pit.visible = cockpit; ext.visible = not cockpit; gear.visible = gear_down
	if cockpit:  # 旋回の向きへ少し首を振り、加速で体が揺れる
		var buzz := clampf(speed / 6000, 0, 1) * .0035 + (.0015 if near and near.landable and alt < 900 and speed > 40 else 0.0)
		cam_rot = quaternion
		cam.basis = basis * Basis.from_euler(Vector3(-turn.y * .05, -turn.x * .07, -turn.x * .025))
		cam.position = position + basis * (Cockpit.EYE + Vector3(turn.x * .012, 0, 0) + Vector3(randfn(0, 1), randfn(0, 1), 0) * buzz * Settings.shake)
		cam.fov = lerpf(cam.fov, 75 + 12 * clampf(speed / 5000, 0, 1), 1 - exp(-3 * dt))
		return
	cam_rot = cam_rot.slerp(quaternion, 1 - exp(-7 * dt)).normalized()
	cam.quaternion = cam_rot
	cam.position = position + cam_rot * Vector3(0, 3.6, 13)
	cam.fov = lerpf(cam.fov, 70 + 22 * clampf(speed / 4000, 0, 1), 1 - exp(-3 * dt))
	if near and near.landable and alt < 300: cam.position = near.lift_above(cam.position, 1.2)

# --- 船体の形(海賊船と共用)。戻り値は噴射炎 ---
static func model(root: Node3D, body: Color, trim: Color, glow: Color) -> Array:
	var flames := []
	var hullm := Themes.mat(body, 0, .3, .45, 4); var dark := Themes.mat(Color(.12, .13, .16), 0, .5, .5, 4)
	var trimm := Themes.mat(trim, 0, .2, .45, 4); var steel := Themes.mat(Color(.5, .5, .53), 0, .9, .3, 8)
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(.03, .07, .12); glass.metallic = .8; glass.roughness = .08
	var fl := StandardMaterial3D.new()
	fl.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fl.albedo_color = Color(glow.r * 1.7, glow.g * 1.7, glow.b * 1.7)
	var fwd := Basis(Vector3.RIGHT, -PI / 2)   # 円柱の上(+Y)を機首(-Z)へ
	var box := Shape.box
	var parts := [
		[Shape.cyl(.28, 1.15, 5, 32), Transform3D(fwd.scaled(Vector3(1, .62, 1)), Vector3(0, 0, -3.3)), hullm],
		[Shape.cyl(.03, .28, .8, 24), Transform3D(fwd.scaled(Vector3(1, .62, 1)), Vector3(0, 0, -6.2)), trimm],
		Shape.bone(Vector3(0, 0, -6.5), Vector3(0, 0, -7.4), .025, .008, steel),
		[Shape.cyl(1.15, .95, 4.4, 32), Transform3D(fwd.scaled(Vector3(1, .62, 1)), Vector3(0, 0, 1.4)), hullm],
		[Shape.cyl(.8, .7, .3, 28), Transform3D(fwd.scaled(Vector3(1, .62, 1)), Vector3(0, 0, 3.7)), dark],
		[Shape.ball(.62, 1.24, 32), Transform3D(Basis().scaled(Vector3(1, .8, 2.3)), Vector3(0, .5, -1.5)), glass],
		[box.call(.5, .4, 4.0), Transform3D(Basis(), Vector3(0, .75, 1.6)), dark]]
	for i in 3:  # 風防の枠
		var z := -2.3 + i * .8
		var k := sqrt(1 - pow((z + 1.5) / 1.43, 2))
		for j in 8:
			var a0 := j * PI / 8; var a1 := (j + 1) * PI / 8
			parts.append(Shape.bone(Vector3(cos(a0) * .63 * k, .5 + sin(a0) * .505 * k, z), Vector3(cos(a1) * .63 * k, .5 + sin(a1) * .505 * k, z), .03, .03, dark))
	for i in 7: parts.append([box.call(.34, .07, .1), Transform3D(Basis(), Vector3(0, .97, .2 + i * .42)), steel])  # 背の放熱板
	for s in [-1.0, 1.0]:
		var wing := Basis(Vector3.BACK, s * -.1) * Basis(Vector3.UP, s * -.38)
		parts.append_array([
			[box.call(4.4, .14, 1.9), Transform3D(wing, Vector3(s * 2.8, -.1, 1.5)), hullm],
			[box.call(4.4, .16, .3), Transform3D(wing, Vector3(s * 2.45, -.1, .62)), trimm],
			[box.call(3.2, .06, .35), Transform3D(wing, Vector3(s * 3.0, -.1, 2.55)), dark],
			[box.call(.9, .2, .7), Transform3D(wing, Vector3(s * 2.6, -.02, 1.6)), dark],
			[Shape.cyl(.1, .14, 3.4, 16), Transform3D(fwd, Vector3(s * 4.6, -.3, .9)), dark],
			[Shape.cyl(.15, .15, .9, 16), Transform3D(fwd, Vector3(s * 4.6, -.3, 1.6)), steel],
			[Shape.cyl(.06, .06, .5, 12), Transform3D(fwd, Vector3(s * 4.6, -.3, -.95)), steel],
			Shape.blob(.07, .07, .12, s * 4.85, -.3, 2.2, Themes.mat(Color(1, .15, .1) if s < 0 else Color(.15, 1, .3), 3)),
			[Shape.cyl(.5, .62, 3.2, 32), Transform3D(fwd, Vector3(s * 1.35, .1, 2.8)), dark],
			[Shape.cyl(.4, .56, .7, 32), Transform3D(fwd, Vector3(s * 1.35, .1, .95)), hullm],
			[Shape.cyl(.64, .64, .35, 32), Transform3D(fwd, Vector3(s * 1.35, .1, 3.2)), trimm],
			[Shape.cyl(.6, .5, .5, 32), Transform3D(fwd, Vector3(s * 1.35, .1, 4.25)), steel],
			[box.call(.12, 1.5, 1.3), Transform3D(Basis(Vector3.BACK, s * -.35) * Basis(Vector3.RIGHT, -.35), Vector3(s * 1.5, 1.05, 3.1)), trimm],
			[Shape.cyl(.44, .44, .1, 24), Transform3D(fwd, Vector3(s * 1.35, .1, 4.5)), fl]])
		for i in 12: parts.append([box.call(.05, .05, 1.5), Transform3D(Basis(), Vector3(s * 1.35 + cos(i * TAU / 12) * .57, .1 + sin(i * TAU / 12) * .57, 2.2)), steel])
		var f := Node3D.new()
		f.position = Vector3(s * 1.35, .1, 4.55)
		f.basis = Basis(Vector3.RIGHT, PI / 2)
		var fm := MeshInstance3D.new()
		var cone := Shape.cyl(.02, .36, 3, 20); cone.material = fl
		fm.mesh = cone; fm.position.y = 1.5
		var pivot := Node3D.new()
		pivot.add_child(fm); f.add_child(pivot); root.add_child(f)
		flames.append(pivot)
	var mi := MeshInstance3D.new()
	mi.mesh = Shape.merge(parts)
	root.add_child(mi)
	return flames

func _legs() -> void:
	var steel := Themes.mat(Color(.5, .5, .53), 0, .9, .3, 8); var dark := Themes.mat(Color(.12, .13, .16), 0, .5, .5, 4)
	var legs := []
	for q in [Vector3(0, -.3, -3.2), Vector3(-1.4, -.3, 2.2), Vector3(1.4, -.3, 2.2)]:
		var foot := Vector3(q.x * 1.25, -1.45, q.z)
		legs.append_array([Shape.bone(q, foot, .1, .06, steel), Shape.bone(q + Vector3(0, 0, .7), foot + Vector3(0, .4, 0), .045, .045, dark), [Shape.cyl(.22, .32, .1, 20), Transform3D(Basis(), foot), dark]])
	var gm := MeshInstance3D.new()
	gm.mesh = Shape.merge(legs)
	gear.add_child(gm)
