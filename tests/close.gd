extends "res://tests/play.gd"
# 閉じた場所の中だけの技 (magic/close.gd): 中では外の技が三つに替わり、出れば戻ること。三つだけで、番人の殻が三段とも砕け、洞窟の敵も倒せること。人は傷つかず、動かされないこと
var p: Planet; var n: Node3D; var w: Ward; const NAMES := ["こだま", "水の糸", "かけらの刃"]
func run() -> void:
	await boot(); p = planet("地球"); n = p.ruins[0]; await land(p, n.position + n.basis.z * 150); g.monsters.wait = 1e9
	await shelves(); await begun(); walls()
	for k in Monsters.WARDS: await beat(k)
	await alone()
func at(z: float, x := 0.0) -> Vector3: return n.position + n.basis.z * z + n.basis.x * x
func pick(name: String) -> void: g.magic.settle(); g.magic.current = g.magic.inner.filter(func(s): return s.name == name)[0]

func shelves() -> void:
	title = "棚の入れかえ"; var m := g.magic; eq(m.shelf().size(), 9, "外では九つ"); m.current = m.spells[7]
	var need := Prewarm.steps(Close.kit).map(func(s): return s[0]); check(need.all(func(k): return g.prewarm._done.has(k) or g.prewarm._side.any(func(s): return s[0] == k)), "近づくと、描き方の支度を頼む"); eq(range(6).filter(func(i): return not Close._stone(i).shader.code.contains("const int kind=%d;" % i)), [], "石と氷の描き方は、種類ごとに分けて小さくしてある")
	await stand(at(20)); await frames(3); eq(m.shelf().map(func(s): return s.name), NAMES, "中では、この三つだけ"); check(m.current in m.inner, "選んでいる技も、中の技"); check(m.turn < 1, "絵は静かに替わる"); await secs(.7); eq(m.turn, 1.0, "替わり終わる")
	for i in 3: m.choose(i); eq(m.current.name, NAMES[i], "%d で選べる" % (i + 1)); eq(g.hud.spell_at(g.hud.spell_rect(i, 0).get_center()), m.inner[i], "絵に触れて選べる")
	eq(Resume.pack(g).spell, m.spells[7].name, "途中の控えには、外で選んだ技を残す"); var was := m.casts; var stood := g.walker.pos
	m.current = m.spells[0]; m.cast(); await frames(2); check(get_nodes_in_group("meteor").is_empty() and m.force == null, "中では、外の技は出ない"); eq(m.casts, was + 1, "代わりに、中の技が出る"); m.cast(); eq(m.casts, was + 1, "続けて押しても、前の技の間は出ない")
	await secs(3); check(g.walker.pos.distance_to(stood) < .05, "放った人は動かされない")
	await stand(at(150)); await frames(3); eq(m.current, m.spells[7], "出れば、選んでいた技に戻る"); eq(m.shelf().size(), 9, "出れば九つ")
# 閉じた場所の中から始めた時: どの外の技の控えでも、中では三つになり、出ればその技に戻る。中の技の名が残った控えや、読めない名でも止まらない
func begun() -> void:
	title = "中で読み込み直す"; var m := g.magic; await stand(at(20)); await frames(3); var kept := Resume.pack(g)
	for name: String in m.spells.map(func(s): return s.name) + ["こだま", "ない技"]:
		await stand(at(150)); await frames(3); m.current = m.spells[1]; var old: Dictionary = JSON.parse_string(JSON.stringify(kept)); old.spell = name
		check(Resume.return_to(g, old), "控えを読める"); await frames(3); check(g.near.shut(g.walker.pos - p.position) and m.shelf() == m.inner and m.current in m.inner, "中では三つ: " + name); var was := m.casts; m.cast(); await frames(2); check(m.casts == was + 1 and m.force == null, "外の技は出ない: " + name)
		await secs(1.6); await stand(at(150)); await frames(3); eq(m.current.name, name if name in m.spells.map(func(s): return s.name) else m.spells[1].name, "出れば元の技")
func walls() -> void:
	title = "石室の隔たり"; var up := Vector3.UP; near_eq(Crypt.reach(Vector3(0, 5, 0), -up, 50), 5 - Crypt.FLOOR, .01, "床"); near_eq(Crypt.reach(Vector3(0, 5, 0), Vector3.RIGHT, 50), Crypt.APO, .01, "壁"); near_eq(Crypt.reach(Vector3(0, 5, 0), Vector3.FORWARD, 50), 23.5, .01, "奥の石柱"); eq(Crypt.reach(Vector3(0, 5, 0), Vector3.BACK, 50), 50.0, "入口からは抜ける")
	var q := Nook.at(p, at(20) + n.basis.y * 4); check(Nook.at(p, at(150)) == null and q.stuff == Crypt.stuff, "石室の床の材"); var hid := n.transform * Vector3(0, 4, -33); var far := n.transform * Vector3(0, 6, 0); var way := q.around(hid, far, hid); eq(way.size(), 2, "石柱のかげへは、脇を回る"); check(way.size() == 2 and q.clear(hid, way[0]) and q.clear(hid, way[1]), "回る道は空いていて、柱の縁は手前から見える"); check(q.around(n.transform * Vector3(0, 4, 20), far, n.transform * Vector3(0, 4, 20)).is_empty(), "見えていれば、まっすぐ")

func rouse(k: String) -> void:
	g.monsters._back.clear(); await stand(at(20)); g.monsters.clear(); w = Ward.new(g, p, n, k, "%d:%d:0" % [p.sys_id, p.body.index]); g.monsters.planet = p; p.add_child(w); g.monsters.list.append(w); w.asleep = false; w._up = 1; await frames(2)
# 立って狙い、放てる時に放つ。[秒, 技の数, 段]
func battle(f: Monsters.Foe, names: Array, from: Vector3, most: float) -> Array:
	var t := 0.0; var was := g.magic.casts; var i := 0; g.magic._chain_t = 0
	while is_instance_valid(f) and f.dying < 0 and t < most:
		g.walker.vel = Vector3.ZERO; g.walker.pos = p.position + from; var d: Vector3 = f.face_at(g.magic._eye(), g.magic._look())[0] - g.magic._eye(); var up := from.normalized(); g.walker.facing = d.slide(up).normalized(); g.walker.pitch = asin(clampf(d.normalized().dot(up), -1, 1))
		if g.magic.close.ready() and not (f is Ward and f.sealed()): pick(names[i % names.size()]); i += 1; g.magic.cast()
		await frames(1); t += 1 / 60.0
	return [t, g.magic.casts - was, f.stage if is_instance_valid(f) else 3]
func beat(k: String) -> void:
	title = "三つで倒す " + k; await rouse(k); var r := await battle(w, NAMES, at(20), 60); print("表 %s: %.1f 秒 %d 発" % [k, r[0], r[1]]); eq(r[2], 3, "殻が三段とも砕ける %s" % [r]); check(r[0] > 19.5 and r[0] < 22.5, "二十秒ほどかかる %.1f 秒" % r[0]); await secs(3)
func alone() -> void:
	title = "一つだけで戦う"; for name in NAMES: await rouse("石番兵"); var r := await battle(w, [name], at(20), 60); print("表 石番兵 %sだけ: %.1f 秒 %d 発 段 %d" % [name, r[0], r[1], r[2]]); check(r[1] >= 6 and r[0] < 30, "一つだけでも倒せるが、多くかかる %s" % [r]); await secs(3)
