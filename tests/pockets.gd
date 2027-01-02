extends "res://tests/base.gd"
# 調べる用: 街の中で、まわりを建物にふさがれて、歩いて出られない所
func run() -> void:
	var p := Planet.new(); p.setup(Galaxy.earth(), 1); p.position = Vector3.ZERO; p.build_cities(); const C := 2.0; var all := p.cities.duplicate()
	for c in all:
		p.cities.assign([c]); var t0 := Time.get_ticks_msec(); var half := int((c.span() + 20) / C); var wide := half * 2 + 1; var open := PackedByteArray(); open.resize(wide * wide); var x: Vector3 = c.center.cross(Vector3.UP).normalized(); var z: Vector3 = c.center.cross(x)
		var at := func(i: float, j: float) -> Vector3: var d: Vector3 = (c.center * p.R + x * i * C + z * j * C).normalized(); return d * (p.R + p.ground(d))
		for i in open.size(): var q: Vector3 = at.call(i % wide - half, i / wide - half); open[i] = int(p.push_out(q, .6) == q)
		var seen := PackedByteArray(); seen.resize(open.size()); var todo := [0]; seen[0] = 1; var k := 0
		while k < todo.size():
			var i: int = todo[k]; k += 1
			for j: int in [i - 1, i + 1, i - wide, i + wide, i - 1 - wide, i + 1 - wide, i - 1 + wide, i + 1 + wide]: if j >= 0 and j < open.size() and absi(j % wide - i % wide) < 2 and open[j] and not seen[j]: seen[j] = 1; todo.append(j)
		var lost := 0; var eg := []; for i in open.size(): if open[i] and not seen[i]: lost += 1; if eg.size() < 3: eg.append([(i % wide - half) * C, (i / wide - half) * C])
		print("街 %s: 立てる升 %d、外へ歩けない升 %d %s (%d ms)" % [c.get("title") if c.get("title") else c, open.count(1), lost, eg, Time.get_ticks_msec() - t0])
	p.cities.assign(all); p.rocks.drop(); p.free()
