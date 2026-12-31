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
	flames = model(ext, Color(.6, .62, .65), Color(.1, .11, .13), Color(.35, .75, 1))
	_legs()
	ext.add_child(gear)
	add_child(ext)
	add_child(pit)

func stop() -> void:
	speed = 0; vel = Vector3.ZERO

# 舵と加減速。最高速は地面までの近さで決める → 減速操作なしで地面に近づける
func steer(mouse: Vector2, near: Planet, alt: float, dt: float) -> void:
	var boost := Controls.on("boost")
	var top := clampf(alt * .7, 260, 9000) if boost else clampf(alt * .5, 90, 260)
	var move := Controls.move()
	var target := top if boost else move.y * (top if move.y > 0 else 25.0)
	var rate := 1.6 if target > speed or move.y < 0 or speed > top else .35
	speed = lerpf(speed, target, 1 - exp(-rate * dt * (2.5 if speed > top else 1.0)))
	turn = turn.lerp(mouse * .0022 / maxf(dt, .004), 1 - exp(-9 * dt)).limit_length(2.4)
	var roll := -move.x if absf(move.x) > .35 else 0.0   # スティックを前に倒したときの少しの傾きでは回らない
	basis = (basis * Basis.from_euler(Vector3(-turn.y * dt, -turn.x * dt, roll * 1.9 * dt))).orthonormalized()
	var up := (position - near.position).normalized(); basis = Loft.level(basis, up, Loft.room(near, position), speed, dt)
	if roll == 0:  # 自動で水平に
		var level := basis.x.slide(up)
		if level.length() > .15 and basis.y.dot(up) > -.3:
			rotate_object_local(Vector3.BACK, basis.x.signed_angle_to(level.normalized(), basis.z) * minf(1, dt * 1.5))
	vel = Loft.hold(vel.lerp(-basis.z * speed, 1 - exp(-4 * dt)), up, Loft.room(near, position))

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
	if near and near.landable and alt < 300: cam.position = near.lift_above(cam.position, 1.2, position)

# --- 船体の形。戻り値は噴射炎 ---
static func model(root: Node3D, body: Color, trim: Color, glow: Color) -> Array:
	var flames := []
	# 継ぎ目のない一体の機体: 尖った機首から平たい胴へ、尾へ向けて絞る。翼も尾翼も板ではなく、胴から溶け出す薄い膨らみ
	var hullm := Themes.mat(body, 0, .2, .45, 9); var dark := Themes.mat(Color(.06, .065, .08), 0, .5, .4, 9)
	var trimm := Themes.mat(trim, 0, .3, .35, 9); var belly := Themes.mat(Color(.27, .27, .3), 0, .15, .7, 4)
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(.02, .04, .07); glass.metallic = .9; glass.roughness = .05
	var fl := StandardMaterial3D.new()
	fl.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fl.albedo_color = Color(glow.r * 1.7, glow.g * 1.7, glow.b * 1.7)
	var fwd := Basis(Vector3.RIGHT, -PI / 2)   # 円柱の上(+Y)を機首(-Z)へ
	var flat := fwd.scaled(Vector3(1.45, .95, 1))
	var ball := Shape.ball(1, 2, 48)
	var parts := [
		[ball, Transform3D(Basis().scaled(Vector3(1.45, .95, 4.9)), Vector3(0, 0, -1)), hullm],
		[Shape.cyl(1, .74, 4.6, 48), Transform3D(flat, Vector3(0, 0, 1.3)), hullm],
		[Shape.cyl(.74, .58, .7, 48), Transform3D(flat, Vector3(0, 0, 3.95)), dark],
		[ball, Transform3D(Basis().scaled(Vector3(1.41, .95, 4.85)), Vector3(0, -.07, -1)), belly],   # 腹は熱を受ける黒い敷き板
		[Shape.cyl(1, .74, 4.6, 48), Transform3D(fwd.scaled(Vector3(1.41, .95, 1)), Vector3(0, -.07, 1.3)), belly],
		[Shape.ball(1, 2, 32), Transform3D(Basis().scaled(Vector3(.85, .42, 1.9)), Vector3(0, .58, -2.7)), glass],   # 枠のない、機体に沈んだ風防
		[ball, Transform3D(Basis().scaled(Vector3(.3, .22, 2.7)), Vector3(0, .68, 1.7)), trimm]]   # 背骨のような盛り上がり
	for s in [-1.0, 1.0]:
		parts.append_array([
			[ball, Transform3D(Basis(Vector3.BACK, s * .1) * Basis(Vector3.UP, s * -.8) * Basis().scaled(Vector3(3.4, .085, 1.05)), Vector3(s * 1.7, -.3, 2.7)), hullm],   # 後退翼
			[ball, Transform3D(Basis(Vector3.BACK, s * -.5) * Basis(Vector3.RIGHT, -.5) * Basis().scaled(Vector3(.08, 1.25, .8)), Vector3(s * .85, .75, 3.3)), hullm],   # 外へ開いた尾翼
			[Shape.cyl(.46, .4, .14, 32), Transform3D(fwd, Vector3(s * .55, 0, 4.3)), dark],
			[Shape.cyl(.36, .36, .04, 24), Transform3D(fwd, Vector3(s * .55, 0, 4.37)), fl]])
		var f := Node3D.new()
		f.position = Vector3(s * .55, 0, 4.4)
		f.basis = Basis(Vector3.RIGHT, PI / 2)
		var fm := MeshInstance3D.new()
		var cone := Shape.cyl(.02, .33, 3, 20); cone.material = Shape.shader("orb", {"col": Fx.tone(glow) * 1.3, "grain": 2.0})   # 芯が白く、縁へ透ける炎
		fm.mesh = cone; fm.position.y = 1.5
		var pivot := Node3D.new()
		pivot.add_child(fm); f.add_child(pivot); root.add_child(f)
		flames.append(pivot)
	var mi := MeshInstance3D.new()
	mi.mesh = Shape.merge(parts)
	root.add_child(mi)
	return flames

func _legs() -> void:
	var dark := Themes.mat(Color(.06, .065, .08), 0, .5, .4, 9)
	var legs := []
	for q in [Vector3(0, -.7, -3.0), Vector3(-.8, -.8, 2.6), Vector3(.8, -.8, 2.6)]:   # 細い脚が三本。飾りはない
		var foot := Vector3(q.x * 1.8, -1.45, q.z)
		legs.append_array([Shape.bone(q, foot, .07, .05, dark), [Shape.cyl(.2, .24, .06, 20), Transform3D(Basis(), foot), dark]])
	var gm := MeshInstance3D.new()
	gm.mesh = Shape.merge(legs)
	gear.add_child(gm)
