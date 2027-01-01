extends "res://tests/magic.gd"
# 技ごとに、当たり切った時の合計と、何発で倒れるか。 KIND=敵 SPELLS=技,技 (なければ全部)
const FAR := {"懸層岩": 110.0, "鉱脈蛇": 110.0, "泥甲獣": 110.0, "巨神": 200.0, "山嶽": 600.0}
func run() -> void:
	await boot(); m = g.magic; earth = planet("地球"); spot = meadow(earth, Planet.latlon(50, 60)); await land(earth, spot); g.fauna.wait = 1e9; await stand(spot * earth.R)
	var k := OS.get_environment("KIND"); var pick := OS.get_environment("SPELLS").split(",", false)
	for s in m.spells:
		if s.name == "万象再生" or pick.size() and not s.name in pick: continue
		if k in Monsters.WARDS: await ward(k, s.name)
		else: await field(k, s.name)
	print("OK 1 件中")
func quiet() -> void:
	await until(func(): return get_nodes_in_group("spell").is_empty() and get_nodes_in_group("meteor").is_empty() and m.haven._queue.is_empty(), 15); Engine.time_scale = 1
func field(k: String, n: String) -> void:
	g.monsters.clear(); earth.fill(spot * earth.R, 5000); await until(earth.still, 5); await stand(spot * earth.R); g.walker.facing = spot.cross(Vector3.UP).normalized()
	var far: float = FAR[k] if n != "巨星隕墜" else 400.0; var d := (here() + g.walker.facing * far).normalized(); var f := g.monsters.spawn(earth, k, d * (earth.R + earth.ground(d)), -g.walker.facing)
	f.rise = 0; f.slam = 1e9; f.held = 1e9; f.hp = 1e6; await secs(.5); var life: float = f.row[5]; var got := []; var at := f.pos; var hits := [0]
	for i in 5:
		f.hp = 1e6; f.pos = at; f.held = 1e9; f.slam = 1e9; f.down = minf(f.down, 4); m.chain = 0; m._chain_t = 0; m._last = null
		if f is Lode: await until(func(): return f._s > f._len * .35, 25)
		await look(f.pos if n == "巨星隕墜" else f.heart()); await cast(n); await quiet(); await secs(1.5); got.append(1e6 - f.hp); hits[0] += 1
		if got.reduce(func(a, b): return a + b) >= life: break
	var sum: float = got.reduce(func(a, b): return a + b); var need: int = hits[0] if sum >= life else (ceili(life / (sum / got.size())) if sum > 0 else -1)
	print("POWER\t%s\t%s\t%d\t%d\t%d\t%s" % [k, n, life, got[0], need, got.map(func(v): return roundi(v))])
func ward(k: String, n: String) -> void:
	if n == "巨星隕墜": return
	var r := earth.ruins[0]; g.monsters._back.clear(); g.monsters.clear(); await stand(r.position + r.basis.z * 18); g.walker.facing = -r.basis.z; g.monsters.clear()
	var w := Ward.new(g, earth, r, k, "%d:%d:0" % [earth.sys_id, earth.body.index]); g.monsters.planet = earth; earth.add_child(w); g.monsters.list.append(w); await secs(4); var log := []
	for i in 7:
		w.slam = 1e9; await until(func(): return w.act == "", 9); w.slam = 1e9; await stand(r.position + r.basis.z * 18); await look(w.heart()); m._chain_t = 0; var h: float = w.hp
		await cast(n); await quiet(); await secs(1); log.append(roundi(h - w.hp) if is_instance_valid(w) else roundi(h))
		if not is_instance_valid(w) or w.dying >= 0: break
	print("POWER\t%s\t%s\t2600\t%d\t%d\t%s" % [k, n, log[0], log.size(), log]); g.monsters._back.clear(); await secs(5); g.monsters.clear()
