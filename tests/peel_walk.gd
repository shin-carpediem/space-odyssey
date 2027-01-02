extends "res://tests/magic.gd"
# 捲土の本物の波を、歩きだけで避ける。走らず、回避も使わない。前ぶれから波が届くまで、人と巨体の隔たりによらず 8 秒以上あること。平らな所、斜面、木の多い所、丘の向こうで
const FAR: Array[float] = [26.0, 60.0, 130.0, 230.0]
var mo: Monsters
func run() -> void:
	await boot(); earth = planet("地球"); spot = meadow(earth, Planet.latlon(50, 60)); await land(earth, spot); g.fauna.wait = 1e9; mo = g.monsters; mo.wait = 1e9; m = g.magic
	for k: String in ["平ら", "斜面", "木の多い所", "丘の向こう"]: await dodge(k)
	await struck()

# 出られる所のうち、その様子にいちばん近い所
func place(k: String) -> PeelSheet.Land:
	var best: PeelSheet.Land; var top := -INF; var tried := 0
	for i in 700:
		var a := i * 2.39996; var d := (spot + (spot.cross(Vector3.UP).normalized() * cos(a) + spot.cross(Vector3.UP).cross(spot).normalized() * sin(a)) * .9 * sqrt(i / 700.0)).normalized()
		if k == "木の多い所" and earth.ecotope(d) != Planet.Eco.FOREST or earth.height(d) < earth.sea + 4: continue
		var s := Peel.Survey.new(earth, d)
		while not s._ok and s._way < 3: if s.step(): break
		if not s._ok: continue
		tried += 1; var l := s.land; var h := func(z: float) -> float: return earth.height(l.dir(0, z))
		var lean: float = absf(earth.height(l.dir(21, 190)) - earth.height(l.dir(-21, 190))); var hump := -INF
		for z: float in [70.0, 110.0, 150.0]: hump = maxf(hump, h.call(z) - maxf(h.call(40.0), h.call(230.0)))   # 間の丘が、目の高さをどれだけ越えるか
		var q: float = {"平ら": -lean - absf(hump), "斜面": lean, "木の多い所": float(tried), "丘の向こう": hump}[k]
		if q > top: top = q; best = l
		if tried > (60 if k == "丘の向こう" else 25): break
	if best: best.fill(1 << 30); print("%s: 帯の横の高低差や丘 %.1f" % [k, top])
	return best
func raise(l: PeelSheet.Land, far: float, s := 12.0) -> Peel:
	mo.clear(); mo.busy = 0; mo.rest = 0; await fly_at(earth, l.up, 40); await stand(l.at(s, 34 + far, 0)); await settled(earth); var f: Peel = mo.spawn(earth, Peel.KIND, l.up * l.base, l.fwd); f.settle(l); f.slam = 1e9; await until(func(): return f.act == "go", 9); f._do("rest"); await stand(l.at(s, f.sheet.foot(s) + far, 0)); return f

func dodge(k: String) -> void:
	title = k; var l := place(k); check(l != null, "場所がある"); if not l: return
	for i in FAR.size():
		var f := await raise(l, FAR[i], [12.0, -60.0, 40.0, -20.0][i]); var halt := "隔たり %d m" % FAR[i]; f.slam = -1
		if not await until(func(): return f.act == "aim" and f._t >= 0, 8): print("%s %s: 放てない所なので、攻めない" % [k, halt]); continue
		var n := 0; var safe := 0; var side := f.surge.land.side * (1 if i % 2 else -1); var came := -1; var hit := false; await look(here() + side * 60); g.walker.vel = Vector3.ZERO; press(KEY_W, true)
		while is_instance_valid(f) and f.striking() and n < 2400:
			await frames(1); n += 1; var q := f.surge.land.local(here()); if absf(q.x) > Peel.HALF and safe == 0: safe = n; press(KEY_W, false)
			if came < 0 and f.act == "wave" and f.surge.run > q.z - 8: came = n
			hit = hit or f._hit
		press(KEY_W, false); await frames(2); check(safe > 0 and not hit, "%s: 歩いて外へ出られ、当たらない" % halt); check(came >= 480, "%s: 前ぶれから波が届くまで %.1f 秒 (歩いて出るまで %.1f 秒)" % [halt, came / 60.0, safe / 60.0]); print("%s %s: 歩いて出る %.1f 秒、波が届く %.1f 秒" % [k, halt, safe / 60.0, came / 60.0])
		check(f._p.craters.is_empty() or not earth.craters.any(func(c): return c.dir.distance_to(here().normalized()) * earth.R < 200), "波は、地面をえぐらない")

# 動かずにいれば当たり、ほかの攻めと同じく流されるだけ
func struck() -> void:
	title = "当たる"; var l := place("平ら"); var f := await raise(l, 120); var at := here(); f.slam = -1; check(await until(func(): return f._hit, 25), "帯の中に立ったままなら、当たる"); var high := 0.0
	for i in 240: await frames(1); high = maxf(high, here().length() - earth.R - earth.ground(here().normalized()))
	var far := here().distance_to(at); check(far > 5 and far < 45 and high < 14, "横へ流される (%.0f m、高さ %.0f m)" % [far, high]); check(g.walker.grounded and earth.height(here().normalized()) > earth.sea and g.mode == g.Mode.WALK, "倒れずに、陸に立っている")
