extends "res://tests/indoors.gd"
# 閉じた場所の中で、歩きつづけるだけで壁を登れないか (indoors.gd の creep)。道に沿った所から、脇へもずらして始める。石室は indoors.gd、光の街は indoors_city.gd の中で見る
func places() -> Array: return ["canyon", "void", "gears", "lumen"]
func run() -> void:
	p = Planet.new(); p.setup(Galaxy.earth(), 1); p.position = Vector3.ZERO; p.works.make(true); var only := [OS.get_environment("CAVE")] if OS.get_environment("CAVE") else places()
	for q: Array in p.dwellers:
		if not q[0].song in only: continue
		c = p.lumen.well if q[0] is Lumen.Above else q[0]; title = "洞窟 " + c.song; var long := 0.0; for i in c.path.size() - 1: long += c._at(i).distance_to(c._at(i + 1))
		var spots := []
		for i in 72:
			var at := c.along(6 + (long - 8) * (i + .5) / 72); var up := at.normalized(); var side := c.node.basis.x.slide(up).normalized().rotated(up, i * 1.3); var far := i % 4 * 4.0
			if p.rocks.reach(at, side, far + 1) > far: at += side * far
			spots.append(at.normalized() * (p.R + p.deck(at.normalized(), at.length())))
		creep(spots, c.node.basis.x)
	p.rocks.drop(); p.free()
