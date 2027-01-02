class_name WardIce extends Ward
# 氷晶兵
func tell() -> Array: return ["rime", 1.1]
func chip() -> Color: return Color(.36, .55, .64)
func _skin() -> int: return 1

# 足もとまで一本走り、そこから六方へ弾ける
func _aim(a: Vector3, b: Vector3, d: Vector3, far: float) -> Array:
	var lines := []
	lines.append([a + d * 3, b, 0.0]); _spots.append([b, .0])
	for j in int(far / 5): _spots.append([a + d * (5 + j * 5), 0.0])
	for i in 6:
		var v := d.rotated(Vector3.UP, i * TAU / 6 + .52); lines.append([b, b + v * 15, .5])
		for j in 3: _spots.append([b + v * (4.6 + j * 4.4), .06 + j * .06])
	return lines
func _thorn() -> Array: return [Fx._keep("ward_spike", func(): return Shape.cyl(0, 1, 1, 6)), Vector3(1.1, 9, 1.1)]
