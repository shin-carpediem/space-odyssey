extends "res://tests/ride.gd"
# 街の中で大きな鳥を呼ぶ: 家にめり込まない
func run() -> void: await ready_(); await town()

func town() -> void:
	for c: City in earth.cities:
		for i in 6:
			title = "街の中 %s %d" % [c.title, i]; var at := c.at(0, 0).origin; var side := at.cross(Vector3.UP).normalized().rotated(at.normalized(), i * 2.4); var d := (at + side * (12 + i * 17)).normalized(); d = earth.push_out(d * (earth.R + c.h + 1), 1.5).normalized()
			await quiet(d); g.walker.facing = side; var o := await called(1.5); print("%s: 隔たり %.1f m、一コマ %.2f m、%.0f ms" % [title, o[0], o[1], o[2]]); check(o[0] > .3, "家にめり込まない (%.1f m)" % o[0]); check(o[1] < 1.6, "急に押し出されない (一コマ %.2f m)" % o[1])
