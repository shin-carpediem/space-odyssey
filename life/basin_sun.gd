class_name BasinSun extends Node3D
# 渦の中心のくぼ地に浮かぶ黒い太陽。第一形態: 太陽は動かず、ふぞろいな長い腕だけが、一本ずつ別の生き物のように動く。まだ姿だけで、戦わない
# 座標は、くぼ地の底のまんなかが原点、上が +Y。腕は、付け根から狙う所 (goal) へ、自分の癖 (bow, kink) を残したまま曲がる。goal と grip を動かせば、たたきつけ、なぎ払い、つかみになる
const R := 120.0; const HIGH := 262.0      # 太陽の半径と、中心の高さ。雲の膜 (くぼ地の底から 394 m) に、太陽も腕も刺さらない
const JOINTS := 12
# 腕: 付け根の向き, 手の行き先, ふくらむ向き (付け根の側, 手の側), 太さ (付け根, 手首), 指の曲げ, 手のひらの向き。数も向きも太さも、そろえない
const ARMS := [
	[Vector3(-.62, -.35, .70), Vector3(-262, 24, 196), Vector3(-190, 120, 90), Vector3(-60, 170, 10), 25.0, 13.0, .30, Vector3(.1, -1, .2)],
	[Vector3(.30, -.72, .62), Vector3(138, 128, 300), Vector3(190, 40, 60), Vector3(70, 90, -70), 20.0, 11.5, .12, Vector3(-.15, -.45, 1)],
	[Vector3(.16, .86, .48), Vector3(-66, 186, 322), Vector3(60, -20, 90), Vector3(-50, 90, 20), 12.5, 7.5, .10, Vector3(0, -.75, .7)],
	[Vector3(.93, .22, .28), Vector3(446, 262, 128), Vector3(120, -70, 60), Vector3(-60, 90, 10), 15.0, 8.5, .34, Vector3(.1, -.9, .4)],
	[Vector3(.84, -.20, .50), Vector3(318, 92, 44), Vector3(190, 0, 80), Vector3(90, 110, 40), 18.5, 12.0, .36, Vector3(0, -1, 0)],
	[Vector3(-.44, .80, -.34), Vector3(-418, 276, -70), Vector3(-60, 60, -60), Vector3(120, -90, -10), 12.5, 7.0, .42, Vector3(.3, -.4, .9)],
	[Vector3(.34, .88, -.30), Vector3(262, 322, -50), Vector3(-10, 0, -40), Vector3(-120, -40, 10), 10.5, 6.0, .08, Vector3(-.3, .1, 1)],
	[Vector3(-.72, -.58, -.36), Vector3(-158, 22, -262), Vector3(-140, -40, -90), Vector3(-30, 140, 30), 17.0, 10.0, .22, Vector3(0, -1, 0)],
	[Vector3(-.18, -.90, .36), Vector3(-44, 92, 150), Vector3(-70, -80, 90), Vector3(-50, 60, 20), 8.0, 4.6, .88, Vector3(.2, 0, -1)]]
class Arm:
	var root: Vector3; var goal: Vector3; var bow: Array[Vector3]; var fat: float; var thin: float; var grip: float; var palm: Vector3; var pace: float; var seed_: float
	var at: PackedVector3Array = []
var arms: Array[Arm] = []
var still := false                        # 撮る時に、揺れを止める
var _t := 0.0; var _arm: MultiMeshInstance3D; var _hand: MultiMeshInstance3D; var _skins: Array[ShaderMaterial] = []; var _gloom: MeshInstance3D

func _init() -> void:
	for i in ARMS.size():
		var q: Array = ARMS[i]; var a := Arm.new(); a.root = q[0].normalized(); a.goal = q[1]; a.bow = [q[2], q[3]]; a.fat = q[4] * 1.35; a.thin = q[5] * 1.25; a.grip = q[6]; a.palm = q[7]; a.seed_ = fposmod(i * .618 + .13, 1); a.pace = lerpf(.16, .41, fposmod(i * .377, 1)); arms.append(a)
	var mid := Vector3.UP * HIGH; var ball := MeshInstance3D.new(); ball.mesh = Fx._keep("sun_ball", func(): return Shape.ball(1, 2, 64)); ball.scale = Vector3.ONE * R; ball.position = mid; ball.material_override = _black(); ball.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(ball)
	var rim := MeshInstance3D.new(); var quad := QuadMesh.new(); quad.size = Vector2.ONE * 2; rim.mesh = quad; rim.scale = Vector3.ONE * R; rim.position = mid; rim.material_override = Shape.shader("sun_rim"); rim.cast_shadow = ball.cast_shadow; rim.custom_aabb = AABB(-Vector3.ONE * 6, Vector3.ONE * 12); add_child(rim)
	_gloom = MeshInstance3D.new(); _gloom.mesh = ball.mesh; _gloom.scale = Vector3.ONE * 1150; _gloom.material_override = Shape.shader("sun_gloom"); _gloom.cast_shadow = ball.cast_shadow; _gloom.material_override.render_priority = -4; add_child(_gloom)
	_arm = _many("sun_arm"); _hand = _many("sun_hand"); _pose(0)
static func _black() -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.albedo_color = Color.BLACK; m.disable_fog = true; return m
func _many(n: String) -> MultiMeshInstance3D:
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true; mm.mesh = load("res://life/%s.res" % n); mm.instance_count = arms.size()
	var m := MultiMeshInstance3D.new(); m.multimesh = mm; m.material_override = Shape.shader(n, {"sun": Vector3.UP * HIGH, "sun_r": R}); m.custom_aabb = AABB(Vector3(-700, -80, -700), Vector3(1400, 900, 1400)); add_child(m); _skins.append(m.material_override); return m

func _process(dt: float) -> void:
	if not still: _t += dt
	_pose(_t); _gloom.material_override.set_shader_parameter("into", global_transform.affine_inverse())
# 一本の腕の、関節の点: 付け根から手首までの滑らかな線に、癖の折れを足す。腕ごとに速さと揺れ方が違い、そろって動かない
func _bend(a: Arm, t: float) -> void:
	var mid := Vector3.UP * HIGH; var sway := func(k: float, f: float) -> Vector3: return Vector3(sin(t * a.pace * f + a.seed_ * 40 + k), sin(t * a.pace * f * .83 + a.seed_ * 71 + k * 2), cos(t * a.pace * f * 1.13 + a.seed_ * 23 + k))
	var p0 := mid + a.root * R * .55; var p3 := a.goal; var p1: Vector3 = mid + a.root * R * 1.7 + a.bow[0] + sway.call(0, 1.0) * 22.0; var p2: Vector3 = p3 + a.bow[1] + sway.call(2, 1.3) * 16.0; a.at.clear()
	for i in JOINTS:
		var q := i / float(JOINTS - 1); var k := 1 - q; var at: Vector3 = p0 * k * k * k + p1 * 3 * k * k * q + p2 * 3 * k * q * q + p3 * q * q * q
		var kink := sin(PI * q) * lerpf(.5, 1.0, a.seed_) * (1.0 if i % 2 else -.55)   # 骨の節のように、なめらかな弧から外れて折れる
		at += Vector3(sin(i * 2.4 + a.seed_ * 50), cos(i * 1.7 + a.seed_ * 90), sin(i * 3.1 + a.seed_ * 30)) * a.fat * .95 * kink; a.at.append(at)
func _pose(t: float) -> void:
	var joint: PackedVector4Array = []; var side: PackedVector4Array = []
	for i in arms.size():
		var a := arms[i]; _bend(a, t); var x := a.root.cross(Vector3(.3, .8, .5)).normalized(); var far := 0.0
		for j in JOINTS:
			var along := (a.at[mini(j + 1, JOINTS - 1)] - a.at[maxi(j - 1, 0)]).normalized(); x = (x - along * x.dot(along)).normalized(); var q := j / float(JOINTS - 1)
			if j: far += a.at[j].distance_to(a.at[j - 1])
			var wide := lerpf(a.fat, a.thin, pow(q, .72)) * (1 + .55 * pow(1 - q, 9)) * (1 - .10 * sin(PI * q))   # 付け根は、太陽から引き出されたように広がる
			joint.append(Vector4(a.at[j].x, a.at[j].y, a.at[j].z, wide)); side.append(Vector4(x.x, x.y, x.z, far))
		var on := (a.at[JOINTS - 1] - a.at[JOINTS - 2]).normalized(); var size := a.thin * 7.4
		var down := a.palm.normalized(); var ahead := (on * .55 + (Vector3(a.goal.x, 0, a.goal.z).normalized() if absf(down.y) > .8 else on) * .75); ahead = (ahead - down * ahead.dot(down)).normalized()   # 手首で折れて、手のひらが向くべき所を向く
		_hand.multimesh.set_instance_transform(i, Transform3D(Basis(ahead.cross(-down), ahead, -down).orthonormalized().scaled_local(Vector3.ONE * size), a.at[JOINTS - 1]))
		_hand.multimesh.set_instance_custom_data(i, Color(clampf(a.grip + .05 * sin(t * a.pace * 2.1 + a.seed_ * 9), 0, 1), a.seed_, size, 0)); _arm.multimesh.set_instance_transform(i, Transform3D()); _arm.multimesh.set_instance_custom_data(i, Color(i, a.seed_, 0, 0))
	_skins[0].set_shader_parameter("joint", joint); _skins[0].set_shader_parameter("side", side)
