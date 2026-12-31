class_name Orrery
# 星図の、太陽系の図。太陽を左下の隅に置き、星を外へ向かって並び順に、衛星は親の星のそばに描く。大きさと隔たりは、見分けやすいように縮めてある
const ORBS := preload("res://ui/orbs.webp")   # 宇宙から撮った、その星の姿 (tests/shot/orbs.py)
const CELL := 192            # orbs.webp の一枠。横に四つずつ
const SUN := Vector2(.03, 1.0)
const FONT := 17
# 名 -> [道の遠さ, 道の上の角度 (度), 絵の大きさ, 名の出る側 (1 下、-1 上)]。衛星は [親, ずれ, 大きさ, 側]。並びは orbs.webp と同じ
const AT := {
	"水星": [.29, 15.0, 50.0, 1], "金星": [.40, 37.0, 60.0, 1], "地球": [.475, 13.0, 74.0, 1], "月": ["地球", Vector2(.056, -.11), 36.0, -1], "火星": [.56, 41.0, 60.0, 1], "木星": [.66, 21.0, 124.0, 1],
	"エウロパ": ["木星", Vector2(.092, -.095), 52.0, -1], "ガニメデ": ["木星", Vector2(.096, .115), 50.0, 1], "土星": [.75, 42.0, 104.0, 1], "天王星": [.86, 9.0, 78.0, 1], "海王星": [.93, 30.5, 78.0, 1], "トリトン": ["海王星", Vector2(-.068, -.10), 46.0, -1]}

static func _lay(at: Vector2, size: Vector2) -> Vector2: var lead := maxf(0, 685 - size.x * .50); return Vector2(lead + at.x * (size.x - lead), at.y * size.y)   # 幅の狭い画面では、左の板に隠れないよう、右へ詰める
static func _on(way: float, deg: float) -> Vector2: var t := deg_to_rad(deg); return SUN + Vector2(cos(t), -sin(t) * 1.45) * way
static func _at(n: String) -> Vector2: var a: Array = AT[n]; return _at(a[0]) + a[1] if a[0] is String else _on(a[0], a[1])
static func spot(n: String, size: Vector2) -> Vector2: return _lay(_at(n), size)
static func half(n: String, size: Vector2) -> float: return AT[n][2] * size.y / 1440   # 絵の星の半径
static func label(n: String, size: Vector2, wide: float) -> Rect2:   # 名の場所
	var p := spot(n, size); var r := half(n, size); return Rect2(p.x - wide / 2, p.y + r + 11 if AT[n][3] > 0 else p.y - r - 14 - FONT, wide, FONT + 2)

# その場所の星。なければ空。指でも選べるよう、縁の少し外まで受ける
static func pick(at: Vector2, size: Vector2, slack := 26.0) -> String:
	var best := slack; var out := ""
	for n: String in AT:
		var q := spot(n, size).distance_to(at) - half(n, size); if q < best: best = q; out = n
	return out
# from から見て way の向きにある、いちばん近い星。なければ from のまま
static func beside(from: String, way: Vector2, size: Vector2) -> String:
	var best := INF; var out := from
	for n: String in AT:
		var v := spot(n, size) - spot(from, size); var along := v.dot(way.normalized())
		if n != from and along > v.length() * .5 and v.length() * 2 - along < best: best = v.length() * 2 - along; out = n
	return out

static func draw(hud: Hud, chosen: String, here: String) -> void:
	var c := hud.map; var s := c.size; var k := s.y / 720; var sun := _lay(SUN, s)
	for n: String in AT: if not AT[n][0] is String:   # 道
		var arc := PackedVector2Array(); for i in 65: arc.append(_lay(_on(AT[n][0], i * 1.5 - 4), s))
		c.draw_polyline(arc, Color(.6, .75, 1, .16), 1.2, true)
	for i in 24: c.draw_circle(sun, (205 - i * 5) * k, Color(1, .72, .32, .012 + i * .0016))
	c.draw_circle(sun, 92 * k, Color(1, .86, .55), true, -1, true); c.draw_circle(sun, 80 * k, Color(1, .95, .8), true, -1, true)
	var i := 0
	for n: String in AT:
		var p := spot(n, s); var r := half(n, s); var side := r * (1.66 if n == "土星" else 1.344); var name := called(n, here)   # 絵の星は、枠より小さい
		c.draw_texture_rect_region(ORBS, Rect2(p - Vector2.ONE * side, Vector2.ONE * side * 2), Rect2(i % 4 * CELL, i / 4 * CELL, CELL, CELL)); i += 1
		if n == chosen: c.draw_arc(p, r + 9, 0, TAU, 64, Color.WHITE, 2, true)
		var at := label(n, s, hud.width(name, FONT)); hud.text(c, at.position + Vector2(0, FONT - 2), name, FONT, Hud.CY if n == here else Color(.92, .95, 1))
	hud.text(c, sun + Vector2(62, -118) * k, "太陽", FONT, Hud.GOLD, true)
static func called(n: String, here: String) -> String: return n + ("(現在地)" if n == here else "")
