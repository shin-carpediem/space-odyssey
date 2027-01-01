extends "res://tests/play.gd"
# 魔法: 30の呪文が効き、壊したものが残り、元に戻せること。敵を打つことは foes.gd が調べる
var earth: Planet
var spot: Vector3
var m: Magic

func run() -> void:
	await boot()
	m = g.magic
	await choosing()
	earth = planet("地球")
	spot = meadow(earth, Planet.latlon(50, 60))
	await land(earth, spot)
	g.fauna.wait = 1e9
	await glimpses()
	await trees()
	await edge()
	await meteor()
	await town()
	await living()
	await planets()
	lamped("技を使い終えた後")

func cast(n: String) -> void:
	m.current = m.spells.filter(func(s): return s.name == n)[0]
	g.hud.msgs.clear()
	await tap(KEY_Q)
	await until(func(): return m.haven._queue.is_empty(), 2)   # 近くに街があれば、守りの円が閉じてから放たれる (haven.gd)

func broken(f: Fragile) -> bool: return g.progress.scars.has(f.id)
func here() -> Vector3: return g.walker.pos - g.near.position

func choosing() -> void:
	title = "選ぶ"
	await tap(KEY_3); eq(m.current.name, "天断大刃")
	await tap(KEY_2); await tap(KEY_2); await tap(KEY_2); eq(m.current.name, "次元断裂", "生命と時空は一つの段に並ぶ")
	await tap(KEY_1); await tap(KEY_1); eq(m.current.name, "暗黒太陽崩壊", "同じ系統で次の呪文")
	await tap(KEY_1); await tap(KEY_1); eq(m.current.name, "巨星隕墜", "一周する")
	for i in Magic.SCHOOLS.size(): check(m.spells.any(func(s): return s.school == i), "空の系統がない")
	check(g.hud.spell_at(g.hud.spell_rect(1, 2).get_center()).name == "次元断裂" and g.hud.spell_at(g.hud.spell_rect(1, 3).get_center()) == null, "一覧の絵の位置から技が分かる (触る操作で、絵をじかに選ぶ)")
	var n0 := m.casts; var home := planet("地球"); var n := home.ruins[0]; await fly_at(home, n.position.normalized(), 200); g.bird.basis = Basis.looking_at(-n.basis.y, n.basis.z); await cast("巨星隕墜"); eq(m.casts, n0, "失敗は唱えた数に入らない")
	check(said("遺構"), "失敗の理由が出る")

# 描き方の支度は、済めば隠れる。手もとの灯りが切りかわると、違う描き方が要るので、もう一度だけ描く (Fx.glimpse)
func glimpses() -> void:
	title = "描き方の支度"
	var roots := g.cam.get_children().filter(func(n): return n.has_meta("turn") and n.position == Vector3(0, 0, -2)); check(roots.size() >= 3 and roots.all(func(n): return n.get_child_count() > 0), "陣、動物、元に戻す技の分がある %d" % roots.size())
	var shown := func(): return roots.any(func(n): return n.visible)
	var home := g.star.position; var up := here().normalized() * home.distance_to(earth.position)
	for night in [false, true, false]:
		g.star.position = earth.position + up * (-1 if night else 1)
		check(await until(func(): return g.lamp.visible == night, 2), "夜だけ灯りが点く")
		check(await until(func(): return not shown.call(), 3), "使わない間は描かない")
		if not night: continue
		lamped("夜の草原")
		g.star.position = earth.position + up; check(await until(func(): return roots.all(func(n): return n.visible), 2), "灯りが切りかわると、もう一度描く")
	var kits := func() -> Array: return g.cam.get_children().filter(func(n): return n.get_child_count() > 0 and n.get_child(0).get("position") == Crash.NEAR)
	var done := func(many: int) -> Array: return kits.call().filter(func(n): return n.get_child_count() == many and not n.visible)
	check(await until(func(): return done.call(14).size() == 1, 30), "初めての隕石の九つと、氷と溶岩の五つは、まとめて支度して、済めば隠れる %s" % [kits.call().map(func(n): return n.get_child_count())]); var first: Array = done.call(14)
	check(first[0].get_children().all(func(n): return n.get_aabb().size.length() * n.scale.x < .01 or n is MultiMeshInstance3D and n.multimesh.get_instance_transform(0).basis.x.length() < .001), "支度の物は、見えない大きさ")
	var again := roots.filter(func(n): return n.is_in_group("glimpse")); eq(again.size(), 2, "触れた時に描き直すのは、陣と動物だけ")
	Controls.touch = true; g._fit_scale(); var from := {}   # スマホで、初めて画面に触れた時
	for i in 150:
		for n in roots: if n.visible and not from.has(n): from[n] = i
		await process_frame
	var at := from.values(); at.sort(); check(from.size() == 2 and again.all(func(n): return from.has(n)) and range(1, at.size()).all(func(i): return at[i] - at[i - 1] >= 10), "影の描き方が切りかわると、一つずつ間をあけて、もう一度描く %s" % [at])
	Fx._hide_soon(roots[0]); await frames(30); Fx._hide_soon(roots[0]); await frames(40); check(roots[0].visible, "途中でもう一度頼まれたら、早く隠さない")
	check(await until(func(): return not shown.call(), 3), "済めばまた隠れる"); g._fit_scale(); check(not shown.call(), "切りかわらなければ、描かない"); Controls.touch = false; g._fit_scale(); g.star.position = home

# 手もとの灯りの対象から外すのは、光を受けない物だけで、漏れもないこと。漏れると、灯りが点く瞬間に描き方が作り直される。層が 0 の物は、まだ描かない物 (Ahead)
func lamped(what: String) -> void:
	var all := root.find_children("*", "GeometryInstance3D", true, false); var bad := all.filter(func(n): return n.layers and Shape.glows(n) != (n.layers == Shape.UNLIT) and (n.is_visible_in_tree() or not g.cam.is_ancestor_of(n)) and not (g.prewarm._root and g.prewarm._root.is_ancestor_of(n)))   # カメラの下で、隠してあるのは済んだ支度、_root はいまの支度 (prewarm.gd)
	check(bad.is_empty() and all.any(func(n): return Shape.glows(n)), "%s: 灯りの対象が正しい %d 個のうち、違う物 %s" % [what, all.size(), bad.slice(0, 5)])
	check(not (g.lamp.light_cull_mask & Shape.UNLIT) and g.lamp.light_cull_mask & 1, "灯りは、光を受ける物だけを照らす")

func trees() -> void:
	title = "木と岩"
	await until(func(): return earth.things_near(spot * earth.R, 120).size() > 5, 20)
	var tree: Fragile = earth.things_near(spot * earth.R, 300).filter(func(f): return f.kind == Fragile.TREE)[0]
	await stand(tree.pos() + tree.pos().cross(Vector3.UP).normalized() * 12)
	await look(tree.pos() + tree.pos().normalized() * 2)
	var n1 := m.casts; await cast("天断大刃"); await cast("天断大刃"); await cast("天断大刃"); eq(m.casts, n1 + 3, "何度でも続けて唱えられる")
	check(await until(func(): return broken(tree), 3), "技で木が倒れる")
	await secs(3)
	await cast("万象再生")
	check(not broken(tree) and not tree.shown, "再生は、すぐには木を出さない")
	check(await until(func(): return tree.shown, 16), "やがて木が戻る")
	await look(tree.pos() + tree.pos().normalized() * 3)
	await cast("天断大刃")
	check(await until(func(): return broken(tree), 3), "当たり判定のない木にも当たる")
	check(not earth.falling.is_empty() and earth.danger(earth.falling[-1][0] * earth.R) != Vector3.ZERO, "技を放った所からは、生き物も住人も離れる")   # 的は木の先になることがあるので、木の位置では確かめない
	check(not earth.scars.wrecks.get("1:2", []).is_empty(), "壊した所に、地面の汚れた跡が残る")
	await secs(2.5)   # 大刃はゆっくり振り抜き、遠くのものは数コマに分けて壊れる。それが済んでから
	await cast("万象再生"); check(not broken(tree)); await until(func(): return earth.reborn == null, 20)
	check(await until(func(): return earth.scars.wrecks.get("1:2", []).is_empty(), 10), "再生で跡も消える")
	await cast("万象再生"); check(said("壊れたものはない"), "壊れていなければ何もしない")

# 剣は、刃か切っ先を進む向きの先頭にして動く。node の中の点 tip の動きと、node の中の向き lead を、動いているあいだ比べ続け、いちばん悪い一致 (1 なら同じ向き) を返す
func leads(node: MeshInstance3D, tip: Vector3, lead: Vector3, sec: float) -> float:
	var worst := 1.0; var was := Vector3.INF
	for i in int(sec * 60):
		await process_frame
		if not is_instance_valid(node) or node.is_queued_for_deletion(): break
		if not node.visible or node.basis.y.length() < 1: continue   # 現れぎわの、伸びきる前
		var b := node.basis.orthonormalized(); var now := node.position + b * tip
		if was != Vector3.INF and now.distance_to(was) > .02: worst = minf(worst, (b * lead).dot((now - was).normalized()))
		was = now
	return worst

func edge() -> void:
	title = "刃の向き"
	var mesh := Fx.greatblade().surface_get_arrays(0); var v: PackedVector3Array = mesh[Mesh.ARRAY_VERTEX]; var uv: PackedVector2Array = mesh[Mesh.ARRAY_TEX_UV]
	var at := func(u: float) -> Dictionary:   # 高さごとの x
		var o := {}
		for i in v.size(): if uv[i].x == u and v[i].y > .05: o[snappedf(v[i].y, .001)] = v[i].x
		return o
	var spine: Dictionary = at.call(0.0); var sharp: Dictionary = at.call(1.0)
	check(sharp.size() > 9 and sharp.keys().all(func(y): return sharp[y] >= spine[y]) and sharp[sharp.keys()[4]] - spine[spine.keys()[4]] > .05, "大刃の刃先は峰より +X の側")
	for w in [Vector3.RIGHT, Vector3.LEFT, Vector3(1, -1, .2), Vector3(-1, .7, 0)]:   # 横にも、斜めにも
		var b := Arcana.leading(Vector3(.1, .4, -1), w); check(b.x.dot(w) > 0 and absf(b.z.dot(w)) < 1e-5 and b.determinant() > .99, "刃先が進む側を向き、平らな面は進む向きと平行 %s" % w)
	var seen := []
	for n in 2:   # 続けて放つと、左からと右から
		await stand(spot * earth.R); m.arcana.sweep(); await frames(16)
		var blade: MeshInstance3D = get_nodes_in_group("blade")[-1]; var across := func() -> float: return g.cam.to_local(blade.to_global(Vector3.UP)).x
		var from: float = across.call()
		var worst := await leads(blade, Vector3.UP * 20, Vector3.RIGHT, 1.1); seen.append(signf(from))
		check(worst > .97, "薙ぐあいだ、刃先がずっと進む側を向く %.3f" % worst)
		check(signf(across.call()) == -signf(from), "目の前を端から端へ横切る"); await secs(2.5)
	check(seen == [-1.0, 1.0], "一度目は左から、次は右から %s" % [seen])
	m.arcana.blades(); await secs(.4)
	var stage: Node = get_nodes_in_group("spell")[-1]; var sword: MeshInstance3D = stage.get_children().filter(func(c): return c is MeshInstance3D and c.mesh == Fx.sword())[8]
	var fall := await leads(sword, Vector3.ZERO, Vector3.UP, .8); check(fall > .99, "降る剣は、切っ先から落ちる %.3f" % fall); await secs(5)

# 隕石は、空中の陣から先端から順に出て、まっすぐ下へ、だんだん速く落ちる。当たる直前まで見届ける
func falls() -> void:
	var rock: MeshInstance3D = get_nodes_in_group("meteor")[-1]; var gate: Gate = earth.get_children().filter(func(n): return n is Gate)[0]
	var up := gate.position.normalized(); var box := rock.mesh.get_aabb(); var big := rock.basis.y.length(); var over := 0.0; var aside := 0.0; var ups := 0; var half := false; var was := INF; var step := []; var from := g.clock
	while is_instance_valid(rock) and g.clock - from < 3.9:
		if rock.visible:
			var y := (rock.position - gate.position).dot(up); var cut: float = rock.material_override.get_shader_parameter("cut")
			over = maxf(over, y + minf(cut, box.end.y) * big); aside = maxf(aside, (rock.position - gate.position).slide(up).length()); half = half or absf(y) < big * .1
			if y > was + .01: ups += 1
			if was != INF: step.append(was - y)
			was = y
		await process_frame
	check(half and over < 1, "陣の面より上に、岩は見えない %.2f" % over); check(aside < .5 and ups == 0, "まっすぐ下へ落ちる %.2f" % aside)
	check(step.size() > 60 and step[-5] > step[step.size() / 2] * 1.2, "抜けきると加速する"); check(big * gate.disc.scale.x > 0 and gate.disc.scale.x > big * 1.3, "陣は岩より一回り大きい")

func meteor() -> void:
	title = "隕石"; g.progress.scars.trenches.clear(); earth._reshape(); await until(func(): return earth.craters.is_empty(), 5)   # 大刃の残した溝
	earth.falling.clear()   # 前の技の、離れるべき所が残っている
	await stand(spot * earth.R)
	var at := (here() + here().normalized().cross(Vector3.UP).normalized() * 1100).normalized() * earth.R
	at = at.normalized() * (earth.R + earth.ground(at.normalized()))
	var back := at.normalized().cross(Vector3.UP).normalized() * -1.0; var seen := []
	for d in [720, 1200, 1800, 2900]:   # 狙う所を見たまま、陣も、抜けきった岩も、画面の上のほうに入る
		await stand(at + back * d); await look(at); var eye: Vector3 = g.cam.position - earth.position; var plan := Magic.meteor_plan(earth, at, eye.distance_to(at)); var up := at.normalized()
		for y in [plan[1], plan[1] - plan[0]]: var v: Vector3 = g.cam.basis.inverse() * (at + up * y - eye); seen.append(rad_to_deg(atan2(v.y, -v.z)))
	check(seen.all(func(a): return a > 6 and a < g.cam.fov * .5 - 4), "近くでも遠くでも、見上げずに陣と岩が見える %s" % [seen.map(func(a): return roundi(a))])
	for p: Planet in g.planets.filter(func(q): return q.landable):   # 大きさも起伏も違うどの星でも、陣は山に刺さらず、高すぎもしない
		var bad := 0
		for i in 60:
			var o := Vector3(sin(i * 1.7), cos(i * 2.3), sin(i * 3.1)).normalized(); o *= p.R + p.ground(o); var plan := Magic.meteor_plan(p, o, 700.0 + i * 40); var up := o.normalized(); var side := Fx.toward(up).x.rotated(up, i) * plan[0] * 1.8
			var rim := (o + side).normalized(); if plan[1] < plan[0] * 2.4 or plan[1] > plan[0] * 2.45 + p.body.amp * 2 or (rim * (p.R + p.ground(rim))).dot(up) - o.length() > plan[1]: bad += 1
		eq(bad, 0, "%s でも、陣は地面より上のほどよい高さに開く" % p.body.name)
	await stand(at + back * 900)
	var before := earth.height(at.normalized())
	g.walker.pos += at.normalized() * 60; g.walker.grounded = false; g.walker.soft = true
	await look(at)
	await cast("巨星隕墜")
	var hits: Array = g.progress.scars.craters.get("1:2", [])
	eq(hits.size(), 0, "落ちてくるまで間がある")
	var kind: Species = Species.of(earth.body.theme).filter(func(q): return q.move == "walk")[0]
	var pet := Creature.new(kind, spot * earth.R, Vector3.UP.slide(spot).normalized(), 1.0); pet.cruise = 5
	earth.add_child(pet); g.fauna.planet = earth; g.fauna.list.append(pet)
	g.walker.pos = earth.position + spot * (earth.R + earth.ground(spot) + 60)
	at = earth.falling[0][0] * earth.R; var far0 := pet.pos.distance_to(at)
	check(earth.danger(here()) != Vector3.ZERO, "落ちる前から、あたり一帯が危ない所になる")
	await falls()
	check(pet.scared > 0 and pet.pos.distance_to(at) > far0 + 15, "動物は隕石から急いで離れる %.0f" % (pet.pos.distance_to(at) - far0))
	check(earth.craters.is_empty(), "ゆっくり落ちてくる")
	check(await until(func(): return earth.craters.size() == 1, 14), "落ちる")
	var hit := get_nodes_in_group("crash"); check(hit.size() == 1 and hit[0].position.distance_to(earth.craters[0].dir * hit[0].position.length()) < 1 and hit[0].get_children().any(func(n): return n is MultiMeshInstance3D and n.multimesh.instance_count > 80), "当たった所から、閃光と土煙が広がる")
	if earth.craters.is_empty(): return
	var c: Planet.Crater = earth.craters[0]
	check(await until(earth.still, 5) and earth.dip(c.dir) < -60 and c.r > 400, "地面が広く深くえぐれる")
	check(earth.falling.is_empty() and earth.danger(c.dir * earth.R) != Vector3.ZERO and earth.danger(here()) == Vector3.ZERO, "落ちた後は、えぐれた跡だけが危ない所")
	check(Species.of(earth.body.theme).all(func(s): return not s.lives_at(earth, c.dir)), "えぐれた跡には、どの生き物も寄りつかない")
	check(earth.things_near(c.dir * (earth.R + before), 40).all(broken), "一帯の木が消える")
	await stand(c.dir * earth.R)
	await secs(1)
	check(earth.height(here().normalized()) < earth.sea, "海面より深くえぐれる")
	near_eq(here().length() - earth.R, earth.wade(here().normalized()), .1, "水のたまった底に立てる")
	earth.prepare_ground(-here()); earth.mutex.lock(); var more := earth._ahead.duplicate(); for i in 200: earth._ahead.append_array(more)   # 裏の糸が、作り直すあいだもずっと、裏側の地形を作っている
	earth.mutex.unlock()
	check(more.size() > 0, "地形を作っている最中に、作り直す"); var old := earth; earth = remade("地球"); check(not is_instance_valid(old), "前の星は残らない")
	await frames(2)
	eq(earth.craters.size(), 1, "記録から作り直しても残る")
	await land(earth, spot)
	g.fauna.wait = 1e9
	await stand(earth.craters[0].dir * earth.R)
	var deep := earth.dip(c.dir); await cast("万象再生"); await secs(1.5)
	check(not earth.craters.is_empty() and earth.dip(c.dir) < deep * .5, "穴はすぐには埋まらず、少しずつ浅くなる")
	check(await until(func(): return earth.craters.is_empty(), 9) and absf(earth.dip(c.dir)) < .01, "再生で大地がゆっくり戻る")
	await secs(1)

func town() -> void:
	title = "建物"
	var c := earth.cities[0]
	await stand(c.at(100, 17).origin)
	await until(func(): return not c.people.is_empty(), 3)
	var b: City.Building = c.buildings.filter(func(q): return q.radius > 4 and Vector2(q.x - 100, q.z - 17).length() < 40)[0]
	var f: Fragile = c.things.filter(func(q): return q.building == b)[0]
	var wall := c.at(b.x + b.radius + 14, b.z).origin
	await stand(wall)
	await look(c.at(b.x, b.z, 4).origin)
	check(earth.push_out(f.pos(), .5) != f.pos(), "建物には当たり判定がある")
	m._break(earth, [f], false, f.pos(), 20)   # 技は街に効かないが、壊れ方と戻り方は残してある
	check(await until(func(): return b.broken and broken(f), 3), "建物が崩れる")
	check(earth.push_out(f.pos(), .5) == f.pos(), "跡地は歩ける")
	check(c._rubble.size() >= 1, "瓦礫が残る")
	var side := (f.pos().normalized() - c.center).normalized(); await stand((c.center + side * (c.span() + 20) / c.R).normalized() * c.R); await look(f.pos()); await secs(1)   # 街の外から
	await cast("万象再生")
	check(not b.broken and c._rubble.is_empty() and earth.push_out(f.pos(), .5) != f.pos(), "再生で建物が戻る")
	await secs(2)

func living() -> void:
	title = "生命"
	await stand(spot * earth.R + spot.cross(Vector3.UP).normalized() * 60)
	g.fauna.clear(); g.fauna.wait = 1e9
	var c := Creature.new(Species.of(earth.body.theme).filter(func(q): return q.move == "walk" and q.temper == Species.FRIENDLY)[0], (here().normalized() + g.walker.facing * 7 / earth.R).normalized() * earth.R, -g.walker.facing, 1.0)
	earth.add_child(c); g.fauna.planet = earth; g.fauna.list.append(c); await frames(2)
	g.fauna.scatter(here(), 50)
	var d := c.pos.distance_to(here())
	await secs(3); check(c.pos.distance_to(here()) > d, "爆発には驚いて逃げる")

# 目の前 far m に敵を置いて、そちらを向く
func foe(k: String, far: float) -> Monsters.Foe:
	g.monsters.clear()
	var d := (here() + g.walker.facing * far).normalized()
	var f := g.monsters.spawn(earth, k, d * (earth.R + earth.height(d)), -g.walker.facing)
	f.hp = 1e6   # 倒れない
	await look(f.heart())
	return f

func planets() -> void:
	title = "空へ放つ"
	earth.fill(here(), 3000)   # 大技の跡を埋めて、あとでまた降りられるように
	await boarded()
	await fly_at(earth, Vector3(-1, .3, .2), 900); g.bird.basis = Basis.looking_at((g.bird.position - earth.position).normalized(), g.bird.basis.z); await frames(3)
	var marks: int = g.progress.scars.broken.size(); await cast("蒼穹貫光"); await secs(4); check(g.mode == g.Mode.FLY and g.progress.scars.broken.size() == marks, "空へ放った技は、光るだけで何も壊れない")
	Fx.fires = 0
	for i in Fx.FIRES + 5: Fx.fire(g, Vector3.UP * i, 1.0, 1.0)
	eq(Fx.fires, Fx.FIRES, "火事の数には上限がある")
