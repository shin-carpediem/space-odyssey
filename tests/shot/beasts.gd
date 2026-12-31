extends RefCounted
# 鉱脈蛇と泥甲獣を、動いている途中も含めて撮る。 ARGS='KIND=鉱脈蛇&AT=20,30&H=夜&DO=攻め' tests/shot/run.sh beasts   (AT は緯度経度。DO を省くと体の姿)
var t: ShotStage; var g: Game; var base: Vector3
func run(stage: ShotStage) -> void:
	t = stage; await t.start(); var at := t.arg("AT", "50,60").split_floats(","); g = t.g; g.hud.visible = false
	g.ship.position = t.earth.position - t.here().normalized() * t.earth.R * 1.5   # 船は星の裏へ。写り込まず、二種が船をよけもしない
	base = t.meadow(t.earth, Planet.latlon(at[0], at[1])); base *= t.earth.R + t.earth.ground(base); await t.stand(base); await t.secs(2)
	if t.arg("H") == "夜": g.star.position = t.earth.position - t.here().normalized() * 60000
	if t.arg("DO") != "": g.magic._break(t.earth, t.earth.things_near(t.here(), 70).filter(func(q): return q.kind in [Fragile.TREE, Fragile.ROCK]), false); await t.secs(3)   # 人の目からの見通しをよくする
	match [t.arg("KIND", "鉱脈蛇"), t.arg("DO")]:
		["鉱脈蛇", ""]: await lode()
		["鉱脈蛇", "頭"]: await lode_head()
		["鉱脈蛇", _]: await lode_hunts()
		[_, ""]: await loam()
		_: await loam_hunts()

# 時を止めて撮る。撮っている間に動いてしまわないように
func snap(n: String, at: Vector3) -> void: await t.look(at); await t.frames(2); Engine.time_scale = 0; await t.shot(n); Engine.time_scale = 1
func put(k: String, far: float) -> Monsters.Foe:
	g.monsters.clear(); var d := (t.here() + g.walker.facing * far).normalized(); var f: Monsters.Foe = g.monsters.spawn(t.earth, k, d * (t.earth.R + t.earth.ground(d)), -g.walker.facing); f.slam = 1e9; return f
func fell(at: Vector3) -> void: g.magic._break(t.earth, t.earth.things_near(at, 70).filter(func(q): return q.kind == Fragile.TREE), false)
func on(d: Vector3, up := 0.0) -> Vector3: return d.normalized() * (t.earth.R + t.earth.ground(d.normalized()) + up)

func lode() -> void:
	var f: Lode = put("鉱脈蛇", 210); var mid := (f._a + f._b).normalized(); var out := (t.here() - on(mid)).slide(mid).normalized()
	for d: Vector3 in [f._a, mid, f._b]: fell(on(d) + out * 60)   # 手前の木に隠れないように
	await t.until(func(): return f.state == f.OUT and f._s > f.big() * 1.6, 12); await t.stand(on(f._a * t.earth.R + out * 95)); await snap("1飛び出す", on(f._a, 26)); await t.until(func(): return f._s > f.big() * 3.4, 12); await snap("1割れて開く", on(f._a, 48))
	await t.until(func(): return f._s > f._len * .62, 12); await t.stand(on(mid * t.earth.R + out * 210)); await snap("2弧_中", on(mid, 48))
	await t.until(func(): return f._s > f._len + f.big() * 2, 12); await t.stand(on(f._b * t.earth.R + out * 62 + (f._b - f._a).normalized() * 20)); await snap("3潜る_近", on(f._b, 18))
	await t.stand(on(mid * t.earth.R + out * 24)); await snap("4真下から", f._at(f._len * .62))
	await t.stand(on(mid * t.earth.R + out * 520)); await snap("5遠く", on(mid, 60))
	await t.stand(on(f._b * t.earth.R + out.rotated(f._b, .5) * 38)); await snap("6肌", on(f._b, 14))

func loam() -> void:
	var f: Loam = put("泥甲獣", 85); f._tired = 1e9; f.timer = 1e9; await t.secs(2.5); var up := f.pos.normalized(); var away := (t.here() - f.pos).slide(up).normalized(); var face := away.rotated(up, .75)
	f.held = 1e9; f.fwd = face; await t.secs(.3)
	await t.stand(on(f.pos + away * 62)); await snap("1立つ_中", f.pos + up * f.big() * .7)
	await t.stand(on(f.pos + face * 48)); await snap("2正面_近", f.pos + up * f.big() * .6); await t.stand(on(f.pos + face.rotated(up, .5) * 34)); await snap("2頭のそば", f.pos + face * f.big() * 1.4 + up * f.big() * .6); await t.stand(on(f.pos + face.cross(up) * 34)); await snap("2脇腹と脚", f.pos + up * f.big() * .55)
	await t.stand(on(f.pos + away * 260)); await snap("3遠く", f.pos + up * f.big() * .7)
	await t.stand(on(f.pos + away * 75)); f.held = 0; f.act = "roll"; f._t = 0; f.fwd = away.cross(up); f._side = 1; f._from = up; f._to = (f.pos + f.fwd.cross(up) * TAU * .66 * f.big()).normalized(); f.shed = .6; f._goal = 0; f._mat.set_shader_parameter("regrow", 1.0)
	fell(f.pos + away * 40); await t.until(func(): return f._t > .19, 9); await t.stand(on(f.pos + away * 52)); await snap("4転がる_倒れる", f.pos + up * f.big() * .6); await t.until(func(): return f._t > .46, 9); await t.stand(on(f.pos + away * 46)); await snap("4転がる_背を泥に", f.pos + up * f.big() * .6)
	await t.until(func(): return f._t > .76, 9); await t.stand(on(f.pos + away * 52)); await snap("4転がる_起きる", f.pos + up * f.big() * .6); await t.until(func(): return f._t > .92, 9); await t.stand(on(f.pos + away * 48)); await snap("4転がる_踏ん張る", f.pos + up * f.big() * .5)
	await t.until(func(): return f.act == "", 9); f._wet = 0; f.act = "rush"; f._t = 0; f._speed = 0; f.want = g.walker.facing.cross(up); f._from = f.pos.normalized(); f._to = (f.pos + f.want * f.row[6] * 7 * f.RUSH).normalized()
	await t.secs(3.6); await t.stand(on(f.pos + away * 60)); await snap("5突き進む", f.pos + up * f.big() * .6)
	f._halt(); f._tired = 1e9; await t.stand(on(f.pos + away * 60)); await t.secs(.9); await snap("6割れて落ちる", f.pos + up * f.big() * .6)

# 攻め: 予兆、当たる瞬間、終わり。上の段は人の目、下の段は少し離れた所から見た同じ時
func both(n: String, eye: Vector3, at: Vector3, far: Vector3, far_at: Vector3) -> void:
	Engine.time_scale = 0; await t.stand(eye); await t.look(at); await t.frames(2); await t.shot(n + "_人の目"); await t.stand(far); g.walker.pos = far + t.earth.position; g.walker.grounded = false; await t.look(far_at); await t.frames(2); await t.shot(n + "_離れて"); await t.stand(eye); Engine.time_scale = 1

func lode_hunts() -> void:
	var f: Lode = put("鉱脈蛇", 210); await t.until(func(): return f.state == f.OUT, 9); await t.until(func(): return f.state == f.UNDER, 40); var up := base.normalized(); await t.stand(base); f._prey = 1; f._next(t.earth, t.here(), Vector3.ZERO)
	await t.until(func(): return f._prey == 3 and f._way > f._trip * .8, 20); var x := Fx.toward(up).x; var far := on(base + x * 100, 50)
	await both("1予兆", base, on(base + (f._b * f.pos.length() - base).normalized() * 40, 2), far, on(base, 4))
	await t.until(func(): return f._prey == 4 and f._s > f.big() * 1.5, 8); var out := on(base + x * 34)   # 当たって飛ばされた先のあたり
	await both("2当たる瞬間", out, on(base, 26), far, on(base, 26))
	await t.until(func(): return f._s > f._len + f.big(), 12); await t.secs(.3); var l := f._b
	await both("3終わり", on(l * t.earth.R + (base - on(l)).normalized() * 48), on(l, 10), on(l * t.earth.R + x * 130, 50), on(l, 12))

func loam_hunts() -> void:
	var f: Loam = put("泥甲獣", 120); f._tired = 1e9; f.timer = 1e9; await t.secs(2.5); await t.stand(base); if not f.hunt(g, t.earth, t.here()): print("放てない")
	await t.until(func(): return f._t > f.WARN - .5, 9); var up := base.normalized(); var x := (f.pos - base).slide(up).normalized(); var s := x.cross(up); var far := on(base + x * 45 + s * 105, 55)
	await both("1予兆", base, f.pos + up * 12, far, on(base + x * 60, 4))
	await t.until(func(): return (f.pos - base).slide(up).dot(x) < 34, 9)
	await both("2当たる瞬間", on(base + s * 42), f.pos + up * 12, far, on(base + x * 25, 6))
	await t.until(func(): return f.act == "", 12); await t.secs(.8)
	await both("3終わり", on(f.pos + x * 45 + s * 30), f.pos + up * 12, on(f.pos + x * 60 + s * 95, 50), f.pos + x * 30)

# 開いた頭を、口の向きから見て、正面、横、斜め上から
func lode_head() -> void:
	var f: Lode = put("鉱脈蛇", 210); await t.until(func(): return f.state == f.OUT and f._s > f.big() * 3.2, 12); f._skel.force_update_all_bone_transforms(); var b: Transform3D = f._skel.global_transform * f._skel.get_bone_global_pose(f._bones[0]); var at := b.origin - t.earth.position; var to := -b.basis.z.normalized(); var x := b.basis.x.normalized()
	for q in [["正面", to], ["横", x], ["横2", x.rotated(to, .63)], ["斜め上", (to + x).normalized()], ["斜め下", (x - to * .6).normalized()]]:
		Engine.time_scale = 0; g.walker.pos = t.earth.position + at + q[1] * f.big() * 5.0; g.walker.grounded = false; await t.look(at + to * f.big() * .3); await t.frames(2); await t.shot(q[0]); Engine.time_scale = 1
