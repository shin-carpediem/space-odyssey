extends "res://tests/beasts.gd"
# 大地から生まれた二種の攻め: 必ず予兆が先で、歩いてかわせて、当たっても飛ばされるだけ。街と船のそばでは襲わず、街は壊さない
func run() -> void:
	await field(); await stand(here() + here().cross(Vector3.UP).normalized() * 160); await secs(1); var base := here()   # 船のそばでは襲わないので、離れて立つ
	await hunted(base); await gone(base); await apart(base); await towns()

func omens() -> Array: return earth.find_children("*", "MeshInstance3D", true, false).filter(func(n): return n.material_override is ShaderMaterial and n.material_override.shader.resource_path.ends_with("omen.gdshader"))
func hunt(k: String, base: Vector3) -> Monsters.Foe:
	var f := await put(k, base, 210 if k == "鉱脈蛇" else 100); f.rise = 0; f.held = 0; f.born = 9; f.timer = 1e9
	if f is Loam: f._tired = 1e9
	else: await until(func(): return f.state == f.OUT, 9)
	await stand(base); g.monsters.busy = 0; g.monsters.rest = 0; f.slam = 0; await until(func(): return f.slam > 1, 9); return f

# 立ったままなら飛ばされ、予兆を見て横へ歩けば何も起きない。体が当たる前に、必ず地面が光っている
func hunted(base: Vector3) -> void:
	for k in ["鉱脈蛇", "泥甲獣"]: for walks in [false, true]:
		title = k + ("の攻めを歩いてかわす" if walks else "の攻めを受ける"); var f := await hunt(k, base); check(f.slam > 7, "放つ間があく %.0f 秒" % f.slam); await until(func(): return not omens().is_empty(), 60); var sec := 0.0; var hit := -1.0; var side := KEY_D; var high := 0.0; _at = here(); var from := here()
		check(not omens().is_empty(), "地面が光る"); g.walker.facing = (f.pos - here()).slide(here().normalized()).normalized()
		if walks: press(side, true)
		for i in 60 * 9:
			await frames(1); sec += 1 / 60.0; if hit < 0 and g.walker.rise > 5: hit = sec
			if walks and here().distance_to(from) > 40: press(side, false)
			high = maxf(high, here().length() - from.length())
		press(side, false)
		if walks: check(hit < 0, "予兆のうちに歩いて出れば、当たらない %.1f" % hit)
		else: check(hit > 3, "予兆が %.1f 秒続いてから当たる" % hit); check(high > 2 and here().distance_to(from) > 8 and g.mode == g.Mode.WALK and g.walker.grounded, "飛ばされるだけで、倒れない 高さ %.0f 遠さ %.0f m" % [high, here().distance_to(from)])
		await until(func(): return omens().is_empty() and (f._prey == 0 if f is Lode else f._aim.is_empty()), 30); check(omens().is_empty(), "済めば、光は残らない")
		if f is Loam: check(earth.craters.size() == 1 and earth.craters[0] is Trench, "まっすぐな溝が一本残る"); check(f._dull > 0 or f.shed > .2, "止まると殻が割れ、鈍る")
		g.monsters.clear(); earth.fill(base, 5000); await until(earth.still, 5)

# 泥甲獣は、遠くからは走り出さず、歩いてよけきれないほど近い人も襲わない
func apart(base: Vector3) -> void:
	for far: float in [140.0, 40.0]:
		title = "泥甲獣は、%.0f m では襲わない" % far; var f := await put("泥甲獣", base, far); f.rise = 0; f.held = 0; f.born = 9; f.timer = 1e9; f.pause = true; f._tired = 1e9; await stand(base); g.monsters.busy = 0; g.monsters.rest = 0; f.slam = 0; var lit := 0; var off := 0.0
		for i in 60 * 5: await frames(1); lit += omens().size(); off = maxf(off, absf(f.pos.distance_to(here()) - far))
		check(lit == 0 and off < 12, "予兆も出ない (ずれ %.0f m)" % off); g.monsters.clear()

# 街の中と縁の人は襲わない。街のものも地面も、そのまま
func towns() -> void:
	var c := earth.cities[0]; var e := c.center.cross(Vector3.UP).normalized()
	for k: String in ["鉱脈蛇", "泥甲獣"]: for far: float in [0.0, c.radius + 30]:
		title = "%s、街の%s" % [k, "中" if far == 0 else "縁"]; var me := (c.center * earth.R + e * far).normalized(); await stand(me * (earth.R + earth.ground(me))); g.walker.facing = e; g.monsters.clear(); var d := (here() + e * (c.radius - far + 150)).normalized(); var f := g.monsters.spawn(earth, k, d * (earth.R + earth.ground(d)), -e); f.rise = 0; f.held = 0; f.born = 9; f.slam = 0; var lit := 0; await secs(1); _at = here(); _worst = 0
		for i in 60 * 10: await frames(1); f.slam = minf(f.slam, .5); _worst = maxf(_worst, here().distance_to(_at)); if i % 20 == 0: lit += omens().size()
		check(lit == 0 and _worst < .05, "襲わない %d %.2f" % [lit, _worst]); check(c.things.all(func(t): return not earth.scars.has(t.id)) and earth.craters.is_empty(), "街のものも地面も壊れない")
	g.monsters.clear()

# 予兆の途中で倒せば、放たれず、光も残らない
func gone(base: Vector3) -> void:
	for k in ["鉱脈蛇", "泥甲獣"]: for how in ["倒す", "free"]:
		title = "%sを予兆の途中で%s" % [k, how]; var f := await hunt(k, base); await until(func(): return not omens().is_empty(), 60); await secs(1); var me := here()
		if how == "倒す": f.hp = 1; g.monsters._hit(f, 10); Engine.time_scale = 1
		else: g.monsters.list.erase(f); f.free()
		await secs(6); Engine.time_scale = 1; check(omens().is_empty() and earth.craters.is_empty() and here().distance_to(me) < .1, "何も起きず、何も残らない")
	g.monsters.clear()
