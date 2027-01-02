extends "res://tests/intro_cave.gd"
# 浮いた街の一枚の板の、登場の場面。確かめ方は、黒い塊 (intro_cave.gd) と同じ物を使う
func where() -> String: return "浮いた街"
func spot(l: Vector3) -> Vector3: return p.aloft.transform * Aloft.on(l).origin
func arrive() -> void:
	var a := p.aloft; c = a.sky; await land(p, a.well.mouth + a.well.out * 30); for i in 900: if not a.ready_(): await frames(1)
	a._show(g, true)
func put() -> void:
	var a := p.aloft; var l := Aloft.FIELD + Vector3(-16, .1, 27); var at := spot(l); g.walker.place(p.position + at, (spot(Aloft.FIELD) - at).normalized()); g.walker.halt(); g.walker.pitch = 0; a._fell = -1; a._spot = l; a._seen = l; a._armed = false
func in_stone(at: Vector3) -> bool: var l := (foe() as Lacquer).into * at; return l.y < .5 or Vector2(l.x, l.z).length() > Aloft.WIDE
