class_name Isle extends Node3D
# 穴が及ばない、丸い敷地。街 (city.gd) と、自然遺産の足もと。穴や汚れが、縁で土手になって止まる
var center: Vector3          # 惑星中心からの向き
var R: float
var radius := 250.0        # 敷地の半径。街ごとに違う

func distance(dir: Vector3) -> float: return dir.distance_to(center) * R
# 中心から、技の及ばない縁まで
func span() -> float: return radius
func covers(dir: Vector3) -> bool: return distance(dir) < span()
# 外でえぐられた地面の、dir に残る割合。敷地の中と縁では 0。縁の外は、穴の広さに見合う土手になる (r は穴の半径)。dent.gdshaderinc の bank と同じ式
func bank(dir: Vector3, r: float) -> float: return smoothstep(span() + 4, span() + 4 + maxf(12, r * .2), distance(dir))

static func around(at: Vector3, r: float, planet_r: float) -> Isle: var i := Isle.new(); i.center = at.normalized(); i.radius = r; i.R = planet_r; return i
