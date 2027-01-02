extends "res://tests/assault.gd"
# 岩の層の攻めは、跳んだり避けたりしなくても、歩きか走りだけでよけられる。当たれば軽く押されるが、水、街、穴、崖、岩へは入らない
const LATE := .6   # 前ぶれに気づいて動きだすまでの秒
func run() -> void:
	await boot(); m = g.magic; earth = planet("地球"); spot = meadow(earth, Planet.latlon(50, 60)); await land(earth, spot); g.fauna.wait = 1e9; g.monsters.wait = 1e9; await secs(1); base = here()
	var only := OS.get_environment("ONLY")
	for q: Callable in [dodged, marked, volleys, pushed]: if only == "" or q.get_method() == only: await q.call()

func center(o: MeshInstance3D) -> Vector3: return o.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX][0]
func wide(o: MeshInstance3D) -> float: var v: PackedVector3Array = o.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]; return Array(v).map(func(q): return apart(q, v[0])).max()
func apart(a: Vector3, b: Vector3) -> float: return a.normalized().distance_to(b.normalized()) * earth.R
# いちばん近くで始まった攻めから、気づいて、way へ動く。押されたら真
func flee(way: Vector3, run_: bool, sec: float, far := INF) -> bool:   # far: 光の外へ出るまでの隔たり。出たら止まる
	var hit := false; var from := here()
	for i in int(sec * 60):
		if i == int(LATE * 60): g.walker.facing = way.slide(here().normalized()).normalized(); press(KEY_W, true); if run_: press(KEY_SHIFT, true)
		if apart(here(), from) > far: press(KEY_W, false)
		await frames(1); hit = hit or g.walker.rise > 3
	press(KEY_W, false); press(KEY_SHIFT, false); await secs(.3); return hit

func dodged() -> void:
	for q: Array in [["踏みつけ", false, 3.2], ["光", true, 3.0], ["連弾", true, 3.0]]:
		title = "岩の層の%sを、%sだけでよける" % [q[0], "走り" if q[1] else "歩き"]; var hits := []
		for i in 6:
			var f := await put("懸層岩", 130.0); if q[0] == "踏みつけ": f.pos = f.pos.normalized(); var up := base.normalized(); var side := g.walker.facing.rotated(up, i * TAU / 6); f.pos = (base - side * f.room()).normalized() * earth.R
			seed(i); var me := here(); attack(q[0], f, me); var marks := omens().map(center); var far := INF; var way := (me - f.pos).slide(me.normalized()).normalized()
			if q[0] != "踏みつけ":   # 光の外へ、いちばん早く出られる向き
				var late := func(a: int) -> int: var d := way.rotated(me.normalized(), a * TAU / 16); return range(40).find_custom(func(k): return range(k, k + 7).all(func(s): return marks.all(func(c): return apart(me + d * s, c) > (24.0 if q[0] == "光" else 13.0) + 1)))   # 出た先も、別の光に入らない
				var best := range(16).filter(func(a): return late.call(a) >= 0); best.sort_custom(func(a, b): return late.call(a) < late.call(b)); way = way.rotated(me.normalized(), best[0] * TAU / 16); far = late.call(best[0]) + .5
			if await flee(way, q[1], q[2], far): hits.append(i)
		check(hits.is_empty(), "気づくまで %.1f 秒でも、当たらない %s" % [LATE, hits])

func marked() -> void:
	for q: Array in [["踏みつけ", 0.0], ["光", 24.0]]:
		for off: float in [-1.5, 1.5]:
			var f := await put("懸層岩", 130.0); attack(q[0], f, here()); var o: MeshInstance3D = omens()[0]; var mid := center(o); var r := wide(o); var due: float = q[1] if q[1] else Assault._wide(f)
			title = "%sの前ぶれの光" % q[0]; if off < 0: check(absf(r - due) < .5, "光の広さ %.1f m と、当たる広さ %.1f m が同じ" % [r, due])
			await stand((mid.normalized() * earth.R + f.pos.cross(base).normalized() * (r + off)).normalized() * earth.R); var hit: bool = await struck_within(3.4)
			eq(hit, off < 0, "光の縁から %.1f m %sの人に、当たるか" % [absf(off), "内" if off < 0 else "外"])
func struck_within(sec: float) -> bool:
	var hit := false
	for i in int(sec * 60): await frames(1); hit = hit or g.walker.rise > 3
	return hit

func volleys() -> void:
	title = "連弾が押すのは一回だけ"; var f := await put("懸層岩", 130.0); var me := here(); var n := 0
	for k in 400:
		seed(k); Assault._volley(g, earth, f, me); if omens().slice(-3).all(func(o): return apart(center(o), me) < 12): break
		for o: Node in omens().map(func(o): return o.get_parent()).slice(0, 1): o.free()
	check(omens().size() == 3, "三つとも足もとで噴く")
	for i in 200:
		await frames(1); if g.walker.rise > 3: n += 1; await stand(me)   # 押されるたびに、すぐ元の所へ戻す
	eq(n, 1, "押された回数"); check(g.mode == g.Mode.WALK, "倒れない")

# at に立つ人を、way へ押す攻めが当たった。止まった所
func nudge(at: Vector3, way: Vector3) -> Vector3:
	await stand(at); g.walker.grounded = true; Assault._nudge(g, earth, here() - way * 9); await secs(1.5); return here()
func pushed() -> void:
	title = "押される"; g.monsters.clear(); await stand(base); var up := base.normalized(); var x := g.walker.facing; var to := await nudge(base, x); var far := apart(to, base)
	check(far > 2 and far < 9 and (to - base).slide(up).normalized().dot(x) > .6 and g.walker.grounded and g.mode == g.Mode.WALK, "外へ %.1f m 押されて、倒れない" % far)
	title = "押されても、危ない所へは入らない"
	earth.dig(base + x * 30, 24, 8); await until(earth.still, 8); var bad := 0; var moved := 0
	for i in 12: var out: Vector3 = x.rotated(up, i * TAU / 12); var at: Vector3 = base + x * 30 - out * 30; to = await nudge(at, out); bad += int(earth.in_crater(to)); moved += int(apart(to, at) > 1)
	check(bad == 0 and moved > 6, "穴 (入った %d、脇へ押された %d)" % [bad, moved]); earth.fill(base, 5000); await until(earth.still, 8)
	var c := earth.cities[0]; bad = 0; var tried := 0
	for i in 12:
		var e := c.center.cross(Vector3.UP).normalized().rotated(c.center, i * TAU / 12); var r: Array = range(20, 3000, 2).filter(func(k): return not earth.in_city((c.center * earth.R + e * k).normalized())); if r.is_empty(): continue
		var at: Vector3 = c.center * earth.R + e * (r[0] + 1); var d := at.normalized(); if earth.water(d) > earth.height(d): continue
		tried += 1; to = await nudge(at, -e); bad += int(earth.in_city(to.normalized()))
	check(tried > 2 and bad == 0, "街 (%d か所、入った %d)" % [tried, bad])
	bad = 0; tried = 0
	for k in 60000:
		var d := Vector3(sin(k * 1.7) * cos(k * .37), sin(k * .91), cos(k * 1.7) * cos(k * .37)).normalized(); var h := earth.height(d) - earth.sea; if h < .2 or h > 3 or earth.in_city(d): continue
		var e := d.cross(Vector3(.3, .8, .5)).normalized(); var ways := range(8).map(func(i): return e.rotated(d, i * TAU / 8)).filter(func(w): return [3, 5].all(func(s): var q: Vector3 = (d * earth.R + w * s).normalized(); return earth.height(q) < earth.sea)); if ways.is_empty(): continue
		tried += 1; to = await nudge(d * earth.R, ways[0]); var q := to.normalized(); bad += int(earth.water(q) > earth.height(q)); if tried >= 8: break
	check(tried >= 4 and bad == 0, "水 (%d か所、入った %d)" % [tried, bad])
