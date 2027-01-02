class_name WardStone extends Ward
# 石番兵。一枚岩から彫った体。腕を振ると石が餅のように伸びるので、体ごと揺する
func tell() -> Array: return ["scrape", 3.0]
func chip() -> Color: return Color(.44, .39, .33)
func _dress() -> void: super(); _moves.clear()
func _maim() -> void: pass
func _swing() -> void: pass

# 番人の足もとから、扇に五本
func _aim(a: Vector3, b: Vector3, d: Vector3, _far: float) -> Array:
	var lines := []
	for i in 5:
		var v := d.rotated(Vector3.UP, (i - 2) * .42); lines.append([a + v * .7 * big(), a + v * 40, 0.0])
		for j in 7: _spots.append([a + v * (1.1 * big() + j * 4.6), j * .05])
	return lines
func _thorn() -> Array: return [Fx._keep("ward_pillar", func(): return Relic.drum([[1.0, -.5, 0, 0], [.95, -.2, .5, 0], [.8, .1, .6, 0], [.72, .32, .8, .2], [.45, .44, 1, .6], [.01, .5, 0, .6]], 8, .35, Vector3.ONE * 7)), Vector3(1.25, 9, 1.25)]
