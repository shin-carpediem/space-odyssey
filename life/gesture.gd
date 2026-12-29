class_name Gesture
# 巨体が、だれにも向けずに、ときどき見せる静かなしぐさ。光も土も見せるだけで、何にも触れない。
# 光は体の子にして、体の座標に置く。歩けば付いて動き、体が消えれば一緒に消える
const GAPS := [Vector3(.1, 3.2, -.85), Vector3(.85, 4.05, -.5), Vector3(.35, .9, -.75)]   # 垂れる岩の層の、正面から見えるすきま
const EYE := Vector3(0, 2.54, -.42)      # 鎧の巨神の、兜の奥の一つ目
const CORE := Vector3(0, 1.9, 0)         # 星の獣の芯
const CRACK := Vector3(0, 1.45, -2.2)    # 山の巨体の、正面の裂け目
const LENGTH := {"shroud": 7.0, "titan": 6.0, "massif": 7.0, "dusk": 5.0, "frost": 5.0, "nova": 5.0, "abyss": 5.0}   # しぐさの長さ (秒)。無い姿は、しぐさをしない

static func play(f: Monsters.Foe) -> void:
	var col := Color(f.row[3]); var sec: float = LENGTH.get(f.row[1], 0.0)
	match f.row[1]:
		"shroud":   # 層のすき間の光を、空へもらす。三か所が、少しずつ遅れてともる
			_glow(f, GAPS[2], col, .9, sec); for i in 2: _skyward(f, GAPS[i], col, 16, .42 if i == 0 else .28, sec, i * .8 + .4)   # いちばん下は、ともるだけ。上の二つから空へ
		"titan":   # 天を仰ぐ。目の光が、細く空へ立ちのぼる
			f.rear(sec); _skyward(f, EYE, col, 14, .14, sec, 0.0)
			Shape.spray(f.get_parent(), f.pos, Color(.4, .36, .32), 30, f.big() * 2, 2.0, f.pos.normalized())
		"massif":   # 裂け目が息をするようにともり、肩から岩がこぼれる
			_glow(f, CRACK, col, 1.1, sec); var up := f.pos.normalized()
			for a in [.6, 2.2, 3.9, 5.3]: Shape.spray(f.get_parent(), f.transform * Vector3(sin(a) * 1.4, 2.6, cos(a) * 1.4), Color(.42, .39, .34), 24, 40, 4.0, up, 3)
		"dusk", "frost", "nova", "abyss":   # まわりの光を吸い込んで、静かに放つ
			var k := lerpf(.35, 1, Settings.flash); _glow(f, CORE, col, 1.5, sec)
			Fx.motes(f, CORE, col, int(60 * k), -2.6, sec * .5, 0, .035)
			f.create_tween().tween_callback(func(): Fx.motes(f, CORE, col, int(70 * k), 3.2, sec * .7, 0, .03)).set_delay(sec * .5)

# at から空へ、淡い光が立ちのぼり、消える。high と wide は体の大きさを1として
static func _skyward(f: Node3D, at: Vector3, col: Color, high: float, wide: float, sec: float, wait: float) -> void:
	var b := Fx.beam(f, col); for n in b: n.scale = Vector3.ONE * .001; Fx.put(n, "fade", 0.0)
	_glow(f, at, col, maxf(wide * 2.4, .4), sec, wait)
	Fx.flow(b[0], func(q: float):
		var k := sin(PI * q); Fx.span(b, at, at + Vector3.UP * high * smoothstep(0, .45, q), wide * (.4 + .6 * k))
		Fx.put(b[0], "fade", k * .10); Fx.put(b[1], "fade", k * lerpf(.2, .42, Settings.flash)), sec, wait).tween_callback(func(): for n in b: n.queue_free())   # 芯は淡く。硬い光線に見せない

static func _glow(f: Node3D, at: Vector3, col: Color, r: float, sec: float, wait := 0.0) -> void:
	var h := Fx.halo(f, at, col, r); Fx.put(h, "fade", 0.0)
	Fx.flow(h, func(q: float): Fx.put(h, "fade", sin(PI * q) * lerpf(.35, .9, Settings.flash)), sec, wait).tween_callback(h.queue_free)
