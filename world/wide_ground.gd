extends SceneTree
# 広い街の下の野の起伏を書き出す。world/wide.py が、道と家を地形に沿わせるのに使う。地形や遺構の場所を変えたら、書き出し直す
#   godot --headless --path . -s world/wide_ground.gd && uv run --with numpy --with pillow python -I world/wide.py
# world/wide_ground.bin: 街 (Town.maps の順) ごとに CELLS × CELLS の 16 ビット整数。街の高さから測った起伏 (10cm 単位)。水の上・遺構と参道・野の扉の前は -32768
const CELLS := 160
func _initialize() -> void: _run.call_deferred()
func _run() -> void:
	var made := {}
	for b in Galaxy.bodies(Galaxy.START, "x"):
		if not b.landable() or b.map or Themes.TOWNS.get(b.theme, 0) == 0: continue
		var p := Planet.new(); root.add_child(p); p.setup(b, 1)
		for i in p.cities.size():
			var key := "%s#%d" % [b.theme, i]; if made.has(key): continue   # 同じ文明の星が二つあれば、先の星に合わせる
			var c: Town = p.cities[i]; c._doors = p.doors.map(func(d): return d.position); var step: float = c.map.span / CELLS; var out := PackedByteArray(); out.resize(CELLS * CELLS * 2)
			for j in CELLS: for k in CELLS:
				var x := (k + .5 - CELLS * .5) * step; var z := (j + .5 - CELLS * .5) * step; var up := (c.center + (c.east * x + c.south * z) / c.R).normalized(); var a := p.natural_height(up) - c.h
				out.encode_s16((j * CELLS + k) * 2, clampi(roundi(a * 10), -32000, 32000) if a + c.h > p.sea + 2 and c.clear(up * (c.R + c.h + a), 4) else -32768)
			made[key] = out; print(b.name, " ", key, " 中心の高さ ", c.h, " 海 ", p.sea)
		p.free()
	var f := FileAccess.open("res://world/wide_ground.bin", FileAccess.WRITE)
	for key in Town.maps(): f.store_buffer(made[key])
	quit()
