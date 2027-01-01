extends "res://tests/wounds.gd"
# 壊す技で、木と岩、遺構、野の扉、水晶の柱が、かかった所だけ壊れて残りが立ち、回復の技で戻ること

func run() -> void:
	await boot(); m = g.magic; earth = planet("地球"); g.fauna.wait = 1e9; g.monsters.wait = 1e9; w = earth.grand
	await woods(); await marks(); await temple(); await gate(); await crystal()

func woods() -> void:
	title = "木と岩"; await land(earth, meadow(earth, Planet.latlon(50, 60))); var st := earth.stumps
	var done := func() -> bool: return not st._forms.is_empty() and st._wanted.is_empty() and st._making == null
	var late := Time.get_ticks_msec() + 60000; while not done.call() and Time.get_ticks_msec() < late: await process_frame   # 形は裏の糸が作るので、早回しのゲームの中の時間でなく、実際の時間で待つ
	check(done.call(), "折れた形は、近づいたうちに出来ている %d" % st._forms.size())
	await settled(earth); var all := earth.things_near(here(), 400); all.sort_custom(func(a, b): return a.pos().distance_to(here()) < b.pos().distance_to(here())); var tree: Fragile = all.filter(func(f): return f.kind == Fragile.TREE)[0]; var rock: Fragile = all.filter(func(f): return f.kind == Fragile.ROCK)[0]
	for f: Fragile in [tree, rock]: check(st.upper(f) != f.mesh() and st.upper(f).get_aabb().position.y > f.mesh().get_aabb().position.y + .1 and st.form(f.mesh()).low.get_aabb().size.y < f.mesh().get_aabb().size.y * .95, "下が残り、上が離れる")
	var made := st.form(tree.mesh()); var whole := volume(tree.mesh()); check(absf(volume(made.low) + volume(made.top) - whole) < absf(whole) * .05, "折れた下と上を合わせると、元の幹になる %.3f + %.3f / %.3f" % [volume(made.low), volume(made.top), whole])
	var k := tree.at.basis.get_scale().y; check(made.high * k < 2.0 and made.low.get_aabb().end.y > made.high * 1.03 and made.low.get_aabb().end.y * k < 3.2, "人の背ほどまでの低い所で折れ、裂けた繊維が立つ %.2f〜%.2f" % [made.high * k, made.low.get_aabb().end.y * k])
	await stand(tree.pos() + tree.pos().cross(Vector3.UP).normalized() * 12); await look(tree.pos() + tree.pos().normalized() * 2); await cast("天断大刃")
	check(await until(func(): return broken(tree), 5), "木が折れる"); await secs(3)
	check(not tree.shown and st.standing.has(tree.id), "根もとは立ったまま残る"); check(earth.things_near(here(), 1500).all(func(f): return not f.land or st.standing.has(f.id) == (broken(f) and not earth._cleared(f))), "根もとが見えるのは、折れた木と割れた岩だけ")
	var grass := earth.plants[0]; check(await until(func(): return grass.get_shader_parameter("mess_n") == earth.scars.wrecks[earth._crater_key()].size(), 2) and Vector3(grass.get_shader_parameter("mess")[0].x, grass.get_shader_parameter("mess")[0].y, grass.get_shader_parameter("mess")[0].z).distance_to(tree.pos() + earth.position) < 80, "壊した跡の草花が低く寝る")
	m._break(earth, [rock], false, rock.pos() + rock.pos().normalized(), 20); check(broken(rock) and st.standing.has(rock.id), "割れた岩が残る")
	await cast("万象再生"); check(not broken(tree) and st.standing.has(tree.id), "戻るまでは、根もとが残る"); check(await until(func(): return earth.reborn == null, 20) and tree.shown and st.standing.is_empty(), "木が戻り、根もとは消える %d" % st.standing.size())
	check(await until(func(): return grass.get_shader_parameter("mess_n") == 0, 5), "草花も戻る")
	earth.set_broken(tree, true); earth.dig(tree.pos(), 30, 9); await until(earth.still, 6); await frames(30); check(not st.standing.has(tree.id), "えぐれた跡には、根もとも残らない")
	earth.set_broken(tree, false); earth.fill(here(), 3000, .1); await until(earth.still, 5)

# 穴を開けない技も、壊す物のない野原に浅い跡を残す
func marks() -> void:
	title = "浅い跡"; earth.scars.wrecks.erase(earth._crater_key()); var last := func(): var a: Array = earth.scars.wrecks.get(earth._crater_key(), []); return int(a[-1][5]) % 16 if a and a[-1].size() > 5 else 0
	for q in [["岩塊崩落", Scars.Mark.HOLLOW], ["千樹縛鎖", Scars.Mark.ROOTS], ["万剣降臨", Scars.Mark.STABS], ["月矢連天", Scars.Mark.PECKS]]:
		var at := here(); await look(at + at.normalized().cross(Vector3.UP).normalized() * 40 - at.normalized() * 2); earth.scars.wrecks.erase(earth._crater_key()); await cast(q[0]); check(await until(func(): return last.call() == q[1], 6), "%s: 跡が残る %d" % [q[0], last.call()])
	var list: Array = earth.scars.wrecks[earth._crater_key()]; var was := list.duplicate(true); earth._spare_towns(); check(earth.scars.wrecks[earth._crater_key()] == was, "読み直しても、跡の種類は変わらない"); check(earth.mat.get_shader_parameter("wreck_m")[-1] % 16 == Scars.Mark.PECKS and earth.craters.is_empty(), "地面に伝わり、穴は開かない")
	earth.wreck(Vector3(list[-1][0], list[-1][1], list[-1][2]) * earth.R, 5); check(last.call() == Scars.Mark.PECKS, "ほかの跡が重なっても、消えない"); earth.mend(here(), 3000); check(earth.scars.wrecks[earth._crater_key()].is_empty(), "戻る")

func temple() -> void:
	title = "遺構"; var n := earth.ruins[0]; var h := host("ruin:0"); var body: MeshInstance3D = n.get_meta("body"); var mesh := body.mesh; var up := n.basis.y; var way := n.basis.z
	check(h.posts.size() > 0 and h.posts.size() <= 12 and h.fell == 6, "折れうる柱は参道だけ %d" % h.posts.size())
	w.strike(n.position + up * 10, 60); await calm(); check(h.bites.is_empty(), "石室の中の技は、外の壁を壊さない")
	w.strike(n.position + way * 75 + up * 6, 14); await calm(); check(not h.bites.is_empty() and body.mesh != mesh, "参道の柱に当たる %d" % h.bites.size())
	for i in 12: w.strike(n.position + way * (55 + i * 6) + up * 7, 40); await calm()
	for i in 10: w.strike(n.position + n.basis.x.rotated(up, i * TAU / 10) * 60 + up * 12, 60); await calm()
	var fallen := h.bites.filter(func(q): return q[2] < 0).size(); check(fallen > 0 and fallen <= 6, "何度当てても、折れる柱は半分まで %d" % fallen)
	var was := volume(mesh); var now := volume(body.mesh); check(now > was * .8 and now < was, "石室と列柱は、欠けるだけで立っている %.2f" % (now / was)); check(body.mesh.get_aabb().size.is_equal_approx(mesh.get_aabb().size) or body.mesh.get_aabb().size.y > mesh.get_aabb().size.y * .9, "屋根も尖塔も残る")
	check(earth._in_hall(n.position)[2] < 1 and not h.aim, "狙いの線と石室の壁は、これまでどおり")
	w.heal(n.position, 1500, 0); w.heal(n.position, 1500, 1); await calm(); check(body.mesh == mesh and h.bites.is_empty(), "戻る")

# 向きのそろった面から測る、中身の体積。形の比べに使うだけなので、重なりは気にしない
func volume(q: Mesh) -> float:
	var sum := 0.0; var f := q.get_faces()
	for i in range(0, f.size(), 3): sum -= f[i].dot(f[i + 1].cross(f[i + 2])) / 6
	return sum

func gate() -> void:
	title = "野の扉"; var n := earth.doors[0]; var mesh := n.mesh; var up := n.position.normalized()
	check(not w.hosts.has(w.name_of("door:0")), "当たるまでは、載せない")
	w.strike(n.position + up * 3 + n.basis.z * 3, 12); await calm(); var h := host("door:0"); check(h != null and not h.bites.is_empty() and n.mesh != mesh and n.mesh.get_aabb().size.y > mesh.get_aabb().size.y * .8, "欠けるだけで、立っている")
	check(earth.gate_near(n.position).size() == 2, "欠けても、くぐれる"); check(range(1, earth.doors.size()).all(func(i): return not w.hosts.has(w.name_of("door:%d" % i))), "離れた扉は、そのまま")
	earth.dig(n.position + n.basis.x * 20, 40, 10); await until(earth.still, 6); w.strike(n.position + up * 3 + n.basis.z * 3, 12); await calm(); h = host("door:0"); check(h.at == n.transform and h.mid.distance_to(n.position) < 6, "地面が下がれば、欠けも扉に付いて動く")
	w.heal(n.position, 1500, 0); w.heal(n.position, 1500, 1); await calm(); check(n.mesh == mesh, "戻る"); earth.fill(n.position, 3000, .1); await until(earth.still, 5)
	for c in earth.cities.slice(0, 3): w.strike(c.origin(), 200)
	await calm(); check(w.hosts.keys().all(func(k): return k.split(":")[2] in ["wonder", "ruin", "door"]), "街の扉や建物は、載らない")

func crystal() -> void:
	title = "水晶の柱"; var p := planet("エウロパ")
	w = p.grand; var gem := p.gem; var i := range(gem.pillars.size()).filter(func(k): return gem.pillars[k].thick > 0 and gem.pillars[k].h < 100)[0] as int; var q := gem.pillars[i]
	check(w.hosts.keys().all(func(k): return not "pillar" in k), "当たるまでは、載せない")
	var side := q.up.cross(Vector3(.3, .8, .5)).normalized(); w.strike(q.foot + q.up * q.h * .5 + side * q.w, maxf(q.w * 1.6, 10)); var t0 := Time.get_ticks_msec(); await calm(); var h := host("pillar:%d" % i)
	check(h.now.all(func(k): return k[0][Mesh.ARRAY_VERTEX].size() < 20000), "割れ口の細かさは、柱の太さに見合う %s (%d ms)" % [h.now.map(func(k): return k[0][Mesh.ARRAY_VERTEX].size()), Time.get_ticks_msec() - t0])
	check(h != null and not h.bites.is_empty(), "かかった柱が壊れる"); check(w.hosts.size() < gem.pillars.size() / 4 and w.hosts.values().all(func(o): return o.id.contains("ruin") or o.mid.distance_to(q.foot) < 700), "離れた柱は、そのまま %d / %d" % [w.hosts.size(), gem.pillars.size()])
	for k in 8: w.strike(q.foot + q.up * q.h * k / 8, maxf(q.w * 2, 40)); await calm()
	check(h.bites.filter(func(b): return b[2] < 0).size() <= 1 and h.chunks.all(func(c): return not Cut.within(c, q.foot + q.up * q.h * .15)), "何度当てても、根もとは残る")
	var into := h.at.affine_inverse(); var core := range(1, 6).filter(func(k): var c: Vector3 = q.foot + q.up * q.h * k * .1; return h.solid.inside(into * c) >= 0 and h.chunks.slice(0, h.bites.size()).any(func(o): return o.size() > 8 and Cut.within(o, c))); check(core.is_empty(), "角は落ちても、芯に窓はあかない %s" % [core])
	var gone := h.bites.filter(func(b): return b[2] < 0)
	if gone: var top := q.foot + q.up * q.h * .97; check(gem.push_out(top, .5) != top and p.push_out(top, .5) == top, "折れて無くなった所は、押し返さない")
	check(gone.size() == 1, "細い柱は、中ほどから折れる")
	var giant := gem.pillars.filter(func(k): return k.h > 130); if giant: w._pillar(gem.pillars.find(giant[0])); check(host("pillar:%d" % gem.pillars.find(giant[0])).fell == 0, "見上げる峰は、欠けるだけ")
	w.heal(q.foot, 1500, 0); w.heal(q.foot, 1500, 1); await calm(); check(h.bites.is_empty(), "戻る")
