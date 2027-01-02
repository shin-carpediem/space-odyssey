class_name WardSteel extends Ward
# 鋼球兵
func tell() -> Array: return ["creak", 4.0]
func chip() -> Color: return Color(.34, .35, .38)
func _skin() -> int: return 2
func _drops() -> bool: return true

# 足もとと、まわりを囲む八か所に、天井から細い光が垂れる
func _aim(a: Vector3, b: Vector3, d: Vector3, _far: float) -> Array:
	var lines := []
	for i in 9:
		var c := b if i == 0 else b + d.rotated(Vector3.UP, i * TAU / 8 + .2) * (7.0 + 5.0 * (i % 2)); _spots.append([c, i * .06]); var v := Vector3(cos(i * 2.1), 0, sin(i * 2.1)) * 2.4
		lines.append([c - v, c + v, i * .04]); lines.append([c + Vector3.UP * 24, c, i * .04])
	return lines
func _thorn() -> Array: return [Fx._keep("ward_blade", func(): return Relic.drum([[.01, -.5, 0, 0], [.8, -.34, .1, 0], [1.0, .12, .1, 0], [.55, .3, .2, 0], [.01, .5, 0, 0]], 4, .1, Vector3.ONE)), Vector3(.9, 10, .22)]
