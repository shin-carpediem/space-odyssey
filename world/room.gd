class_name Room extends Node3D
# 建物の内部1室と、その中を歩くプレイヤー。組み立ては Interiors.build()。
# 座標は部屋ローカル: 床 y=0、入口は +z 側、エレベーターは -z 側。
class Obstacle:              # 円柱とみなした家具
	var x: float; var z: float; var r: float
	func _init(px: float, pz: float, pr: float) -> void: x = px; z = pz; r = pr

const REACH := 2.3
var w: float; var d: float; var h: float
var is_round: bool
var view: bool               # 展望室
var solids: Array[Obstacle] = []
var people: Array[Person] = []
var lines: Array             # 住人の台詞
var door: Vector3
var lift: Vector3
var has_lift: bool
var chest: Node3D            # 開けていない宝箱
var building: City.Building
# 中を歩くプレイヤー
var pos := Vector3.ZERO
var yaw := 0.0
var vy := 0.0

func enter(from_lift: bool) -> void:
	pos = lift + Vector3(0, 0, 1) if from_lift else door - Vector3(0, 0, 1)
	yaw = PI if from_lift else 0.0

# move: x=右 z=後ろ の入力
func walk(move: Vector3, speed: float, jump: bool, dt: float) -> void:
	pos += Basis(Vector3.UP, yaw) * move * speed * dt
	vy = 4.0 if jump and pos.y <= 0 else vy - 11 * dt
	var y := maxf(0, pos.y + vy * dt)
	if y == 0: vy = 0
	pos = clamp_to(Vector3(pos.x, 0, pos.z), .35)
	pos.y = y
	for p in people:  # 近づくとこちらを向く
		var to := pos - p.node.position
		to.y = 0
		if to.length() < 4 and to.length() > .2: p.node.rotation.y = lerp_angle(p.node.rotation.y, atan2(-to.x, -to.z), 1 - exp(-6 * dt))

func eye(pitch: float) -> Transform3D:
	return transform * Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch), pos + Vector3(0, 1.65, 0))

func person_near() -> Person:
	for p in people:
		if p.node.position.distance_to(pos) < REACH: return p
	return null

func is_free(p: Vector3, rad: float) -> bool:
	return clamp_to(p, rad).distance_to(p) < .01

# 壁と家具から押し戻す
func clamp_to(p: Vector3, rad: float) -> Vector3:
	for s in solids:
		var v := Vector2(p.x - s.x, p.z - s.z)
		var r := s.r + rad
		if v.length() < r:
			v = (v.normalized() if v.length() > .01 else Vector2.RIGHT) * r
			p.x = s.x + v.x; p.z = s.z + v.y
	if is_round:
		var v := Vector2(p.x, p.z).limit_length(w / 2 - rad)
		p.x = v.x; p.z = v.y
	else:
		p.x = clampf(p.x, -w / 2 + rad, w / 2 - rad); p.z = clampf(p.z, -d / 2 + rad, d / 2 - rad)
	return p
