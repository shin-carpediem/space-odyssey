extends RefCounted
# 地球の火山の溶岩を、昼と夜、遠くと近くから撮る。 ARGS='WHO=キリマンジャロ&ONLY=昼遠く' tests/shot/run.sh lava 400
func run(t: ShotStage) -> void:
	await t.start(); var g := t.g; var p := t.earth; g.monsters.wait = 1e9; g.fauna.wait = 1e9; g.hud.help = false; g.hud.visible = false
	if t.arg("STAY") != "":   # 重さを測る時に留まる所。溶岩のない版とも同じ眺めになるよう、向きは数で渡す。 STAY=ガラパゴス諸島&AT=向き (度),中心からの遠さ,地面からの高さ,見る高さの割合&H=夜
		var n: MeshInstance3D = p.wonders.filter(func(q): return q.get_meta("name") == t.arg("STAY"))[0]; var up := n.position.normalized(); var q := t.arg("AT", "0,175,2,.4").split_floats(","); var side := n.basis * Vector3.RIGHT.rotated(Vector3.DOWN, deg_to_rad(q[0]))
		g.star.position = p.position + (-up if t.arg("H", "昼") == "夜" else (up + side.rotated(up, .7) * .9).normalized()) * g.star.position.distance_to(p.position); var at := n.position + side * q[1]; var head := at.normalized(); var foot := Vector3.ZERO
		for i in 400:
			if i < 3: await t.stand(at); foot = g.walker.pos + head * q[2]
			g.walker.pos = foot; g.walker.rise = 0.0; await t.look(n.position + up * float(n.get_meta("top")) * q[3])
		print("READY")
		while true: g.walker.pos = foot; g.walker.rise = 0.0; await t.process_frame
	for who in t.arg("WHO", "キリマンジャロ").split(","):
		var n: MeshInstance3D = p.wonders.filter(func(q): return q.get_meta("name") == who)[0]; var up := n.position.normalized(); var side := n.basis.x; var best := INF
		for i in 24:   # 手前が低く開けた側に立つ
			var d := n.basis.x.rotated(up, i * TAU / 24); var high := -INF
			for k in range(1, 7): high = maxf(high, p.ground((n.position + d * (130 + k * 70)).normalized()))
			if high < best: best = high; side = d
		if who != "キリマンジャロ":   # 流れの見える側
			var a := n.mesh.surface_get_arrays(0); var u: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]; var w: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var sum := Vector3.ZERO; var first := Vector3.ZERO
			for i in w.size(): if u[i].x > 1 and u[i].y > .2 and u[i].y < 1.1 and w[i].y < 100: var d := Vector3(w[i].x, 0, w[i].z).normalized(); first = d if first == Vector3.ZERO else first; if d.dot(first) > .3: sum += d
			side = (n.basis * sum).normalized()
		for night in [false, true]:
			for v in [["遠く", 620.0, 60.0, .42], ["近く", 175.0, 34.0, .40], ["流れ", 96.0, 3.0, .30], ["火口", 40.0, 40.0, .8]]:   # [名, 中心からの遠さ, 地面からの高さ, 見る高さの割合]
				if v[0] == "流れ":   # 中腹の流れの、すぐ脇の宙から
					var a := n.mesh.surface_get_arrays(0); var u: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]; var w: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var near := INF; var spot := Vector3.ZERO
					for i in w.size(): var far := absf(w[i].y - 62) + (n.basis * w[i]).normalized().distance_to(side) * 40; if u[i].x > (.8 if who == "富士山" else 3.0) and u[i].y > .2 and far < near: near = far; spot = w[i]
					var out := Vector3(spot.x, 0, spot.z).normalized(); v = v.duplicate(); v.append(n.transform * (spot + out * 15 + out.cross(Vector3.UP) * 11 + Vector3.UP * 4)); v.append(n.transform * (spot + Vector3.UP * 7))
				var name: String = ("夜" if night else "昼") + v[0]
				if t.arg("ONLY") != "" and not name in t.arg("ONLY").split(","): continue
				var at: Vector3 = n.position + side * float(v[1]); var to: Vector3 = n.position + up * float(n.get_meta("top")) * float(v[3])
				if v.size() > 4: at = v[4]; to = v[5]
				var sun := side.rotated(up, .7)
				g.star.position = p.position + (-up if night else (up + sun * .9).normalized()) * g.star.position.distance_to(p.position); var foot := Vector3.ZERO
				for i in 40:
					await t.stand(at)
					if i == 0: foot = g.walker.pos
					g.walker.pos = foot + up * float(v[2]) if v.size() < 5 else p.position + at; g.walker.rise = 0.0; g.walker.grounded = false; await t.look(to)
				await t.shot("%s_%s" % [who, name])
