extends "res://tests/base.gd"
# 地球の動物だけが専用の体を持つこと。三つの体の受け持つ距離に、すき間も重なりもないこと

func run() -> void:
	for sp: Species in Species.of("earth"):
		title = sp.name; var n := sp.sculpt(); var by := {}
		for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false): by[str(mi.name)] = mi
		check(by.has("near") and by.has("far") and by.has("furry") == (Pelt.LOOK[sp.model()].get("fur", 0.0) > 0), "体がそろう %s" % [by.keys()])
		eq(by.near.visibility_range_end, by.far.visibility_range_begin, "中ほどから遠くへ")
		if by.has("furry"):
			eq(by.furry.visibility_range_end, by.near.visibility_range_begin, "毛の層から、体だけへ")
			check(Pelt.LOOK[sp.model()].near <= by.furry.visibility_range_end, "毛は、切りかわる前に短くなって消える")
			var m: Material = by.furry.get_surface_override_material(0); var layers := 0; var last := -INF
			while m.next_pass: m = m.next_pass; layers += 1; check(m.render_priority > last, "内側の層から描く"); last = m.render_priority
			eq(layers, Pelt.LOOK[sp.model()].n, "層の数")
		check(by.far.mesh.surface_get_array_len(0) * 4 < by.near.mesh.surface_get_array_len(0), "遠くの体は軽い")
		check(absf(by.far.get_aabb().size.y / by.near.get_aabb().size.y - 1) < .12, "遠くの体も同じ背丈")
		n.free()
	title = "ほかの星"
	for k in Species.TABLE: if k != "earth": for sp: Species in Species.of(k):
		var n := sp.sculpt(); check(n.find_child("far", true, false) == null, sp.name + " は今までの体のまま"); n.free()
