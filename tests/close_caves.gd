extends "res://tests/close.gd"
# 閉じた場所の中だけの技で、それぞれの洞窟の敵を倒せること。技を吸う黒い塊には、閉じている間は効かず、割れている間だけ効くこと (石室の番人は close.gd)
const MOST := {"Umbra": 40.0}   # 秒。黒い塊は、割れるのを待つ間がある
func run() -> void:
	await boot(); p = planet("地球"); await land(p, p.ruins[0].position + p.ruins[0].basis.z * 150); g.monsters.wait = 1e9; await caves()
func caves() -> void:
	for i in p.dwellers.size():
		var c: Cave = p.dwellers[i][0]; var end := c.node.transform * c._at(c.path.size() - 1); title = "洞窟 " + c.song; g.monsters.clear(); var d := end.normalized(); g.walker.pos = p.position + d * p.rocks.under(d, end.length() - 2); g.walker.halt()
		if c.node.get_meta("name", "") == "キリマンジャロ": var q := c.node.transform * (Lava.HALL + Vector3(-8.5, 3, 0)); d = q.normalized(); g.walker.pos = p.position + d * p.rocks.under(d, q.length())
		if c == p.lumen.sky: await stand(p.lumen.well.mouth + p.lumen.well.out * 9); p.lumen.make(); p.lumen.show_(g, true); g.walker.pos = p.position + p.lumen.transform * p.lumen.in_town(Lumen.FIELD) * Vector3(-6, 1, 30); g.walker.halt(); g.monsters.wait = 0   # 水の下の街は、門の向こうに作ってから立つ
		if c == p.aloft.sky: await stand(p.aloft.well.mouth + p.aloft.well.out * 9); await until(p.aloft.ready_, 30); p.aloft._show(g, true); g.walker.pos = p.position + p.aloft.transform * Aloft.on(Aloft.FIELD) * Vector3(-4, .2, 30); g.walker.halt(); g.monsters.wait = 0   # 浮いた街も、作ってから立つ
		await secs(1); for k in 40: if not g.monsters.list.any(func(q): return q is Denizen): await secs(.5)
		var f: Denizen = g.monsters.list.filter(func(q): return q is Denizen)[0]; for s in f._stock: g.prewarm._done[s[0]] = true
		var kind: String = f.get_script().get_global_name(); check(g.magic.nook != null and g.magic.nook.cave == c and g.magic.shelf().size() == 3, "ここでも三つ"); var from := g.walker.pos - p.position
		if f is Umbra: await swallowed(f, from)
		var r := await battle(f, NAMES, from, 90); print("表 %s: %.1f 秒 %d 発" % [kind, r[0], r[1]]); eq(r[2], 3, "倒せる %s" % [r]); check(r[0] < MOST.get(kind, 16.5) and (r[1] <= 16 or f is Umbra), "長引かない %s" % [r]); await secs(2)
# 閉じた黒い塊は、三つのどれも吸う。割れれば、どれも効く
func swallowed(f: Umbra, from: Vector3) -> void:
	for open in [false, true]: for name: String in NAMES:
		f.asleep = false; f.hp = f.row[5]; f.stage = 0; f._felt.clear(); f._do("open" if open else ""); f._gape = 1.0 if open else 0.0; f._ripple = -1; g.magic._chain_t = 0; await secs(1.6)
		g.walker.pos = p.position + from; var d := f.heart() - g.magic._eye(); var up := from.normalized(); g.walker.facing = d.slide(up).normalized(); g.walker.pitch = asin(clampf(d.normalized().dot(up), -1, 1)); await frames(2)
		var hp := f.hp; f._ripple = -1; pick(name); g.magic.cast(); var seen := false
		for k in 200: f.t = 0.0; f.act = "open" if open else ""; f._gape = 1.0 if open else 0.0; await frames(1); seen = seen or f._ripple >= 0
		if open: check(f.hp < hp, "割れている間は効く: %s (%.0f → %.0f)" % [name, hp, f.hp])
		else: check(f.hp == hp and seen, "閉じている間は吸う: %s" % name)
	f.hp = f.row[5]; f.stage = 0; f._felt.clear(); f._do("")
