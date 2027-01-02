class_name Assault
# 巨体の攻め。攻めるのは、ここに名のある種類だけで、ほかはだれも襲わない。攻めのありなしは、ここだけで決める
# 当たっても倒れない。外へ押されるだけ
# 次に攻めるまでの秒 (短い, 長い)、届く距離、怒ったときに間が縮む割合
const FIERCE := {"懸層岩": [15.0, 24.0, 420.0, .45],
	"山嶽": [45.0, 70.0, 1400.0, .8],   # 地形が変わるので、間は長い
	"鉱脈蛇": [40.0, 54.0, 330.0, .8], "泥甲獣": [38.0, 50.0, 120.0, .8],   # 重い一撃なので、怒っていても 30 秒はあける。泥甲獣は、遠くから長く走らせない。予兆と動きは lode.gd と loam.gd
	"石番兵": [], "氷晶兵": [], "鋼球兵": []}   # 遺構の番人。間も攻め方も ward.gd が持つ
const GAPS := [Vector3(.1, 3.2, -.85), Vector3(.85, 4.05, -.5), Vector3(.35, .9, -.75)]   # 垂れる岩の層の、正面から見えるすきま (姿の座標)
const DUST := Color(.4, .36, .32)

static func tick(g: Game, p: Planet, f: Monsters.Foe, me: Vector3, dt: float) -> void:
	var q: Array = FIERCE[f.kind]; f.slam -= dt; var far := f.pos.distance_to(me)
	if (f is Lode or f is Loam) and f.striking(): _hold(g); return
	if f.slam > 0 or far > q[2] or g.monsters.busy > 0 or f.kind in BREAKERS and g.monsters.rest > 0: return   # 放つのは一度に一体だけ。ほかは、済むまで待つ
	f.slam = randf_range(q[0], q[1]) * (q[3] if f.rage else 1.0)
	if f.kind == Monsters.VAST:
		_cleave(g, p, f, me); if f.brace > 0: g.monsters.rest = f.brace + REST
	elif f is Lode or f is Loam:
		if f.hunt(g, p, me): _hold(g)   # 同じコマに、ほかの一体も放たないように、すぐ待たせる
		else: f.slam = 3.0   # 街のそばなど、放てない所なら、少しおいて見直す
		return
	elif far > 240 or randf() < .5: _gaze(g, p, f, me)
	elif far > _wide(f): _volley(g, p, f, me)
	else: _stomp(g, p, f)
	g.monsters.busy = f.brace

# 新しい二種が放ち終わるまで、ほかを待たせる
static func _hold(g: Game) -> void: g.monsters.busy = maxf(g.monsters.busy, .5); g.monsters.rest = REST

# 惑星の上の at から r 以内に、人がいるか
static func _near(g: Game, p: Planet, at: Vector3, r: float) -> bool:   # 坂でも、前ぶれの光 (Omen.disc) の広さと同じになるよう、地面に沿って測る
	var me := g.walker.pos - p.position; return g.on_foot() and me.normalized().distance_to(at.normalized()) * p.R < r and me.distance_to(at) < r * 2
# 岩の層の攻めに当たった。倒れはしないが、from から外へ軽く押される。水、街、穴、崖、岩へ向くなら、脇へそらす。どこも塞がっていれば、揺れるだけ
static func _nudge(g: Game, p: Planet, from: Vector3) -> void:
	var w := g.walker
	if not w.grounded or w.grip or g.intro.safe(): return
	var at := w.pos - p.position; var up := at.normalized(); var out := (at - from).slide(up); out = out.normalized() if out.length() > .5 else w.facing
	for a: float in [0, .7, -.7, 1.5, -1.5]:
		var way := out.rotated(up, a)
		if _free(p, at, way): w.vel = way * 11; w.rise = 5; w.grounded = false; w.soft = true; return
# at から way へ押しても、危ない所へ入らないか。押されて動くのは 5 m ほど
static func _free(p: Planet, at: Vector3, way: Vector3) -> bool:
	const FAR := 9.0
	if p.crags(at).reach(at + at.normalized(), way, FAR) < FAR: return false
	return range(1, 7).all(func(i: int) -> bool:
		var to := at + way * FAR * i / 6; var d := to.normalized(); var h := p.solid(d, to.length() + 2)
		return p.water(d) < h and at.length() - p.R - h < 3 and not p.in_crater(to) and not p.in_city(d))
static func _ground(p: Planet, d: Vector3) -> Vector3: return d * (p.R + p.ground(d) + .6)

# 一度の攻めの演出を載せる所。放った本人が倒れるか消えれば、前ぶれも光も一緒に消え、続きは放たれない。
# 載せた動きの中では、本人 (f) を読まない。消えた本人を読むと、ゲームごと落ちることがある
static func _stage(p: Planet, f: Monsters.Foe) -> Node3D:
	var n := Node3D.new(); p.add_child(n); f.downed.connect(n.queue_free); f.tree_exiting.connect(n.queue_free); return n

# 予兆: 体の光が、すきまへ吸い寄せられて集まり、みるみる明るくなる
static func _gather(f: Monsters.Foe, col: Color, sec: float) -> void:
	for at in GAPS:
		var h := Fx.halo(f, at, col, .9); Fx.motes(f, at, col, int(40 * lerpf(.35, 1, Settings.flash)), -2.4, sec, 0, .03)
		Fx.flow(h, func(q): Fx.put(h, "fade", q * q * lerpf(.5, 1, Settings.flash)), sec).tween_callback(h.queue_free); f.downed.connect(h.queue_free)

# 層のすきまの三か所から光がもれ、一点に集まって地を焼く。光の当たる所から逃げる
static func _gaze(g: Game, p: Planet, f: Monsters.Foe, me: Vector3) -> void:
	const WARN := 2.6; const SEC := WARN + 1.0; const R := 24.0   # 気づいてから走れば、出られる
	var col := Color(f.row[3]); var d := me.normalized(); var at := _ground(p, d); var n := _stage(p, f); f.brace = SEC; _gather(f, col, WARN); Omen.disc(n, p, at, R, col, WARN)
	for i in GAPS.size():
		var from: Vector3 = f.transform * GAPS[i]; var b := Fx.beam(n, col); var k := 1.0 if i == 0 else .4; for o in b: Fx.put(o, "fray", 5.0)   # 地面に当たる先は、ほどけて消える。すぐそばで見ると、三角の板に見えた
		b.append(Fx.halo(n, from, col, 1))
		Fx.flow(b[0], func(t):
			var q: float = t * SEC / WARN; var s: float = (t * SEC - WARN) / (SEC - WARN)
			Fx.span(b, from, at, k * (.5 if q < 1 else 7 * (1 - pow(s, 3)))); b[2].scale = Vector3.ONE * k * 34 * (q if q < 1 else 1 - s); for o in b: Fx.put(o, "fade", _dim() * (1.0 if q < 1 else _soft(g, p, at))), SEC)
	Fx.script(n, [[WARN, func():
		var soft := _soft(g, p, at) * lerpf(1, .82, Settings.flash); var had := p.get_child_count(); Fx.burst(p, at + d * 5, col, R * 1.3, 1.0, soft); Fx.light(p, at + d * 8, col, R * 6, 9 * soft, .8); _unlit(p, had); _dirt(g, p, at, 70, R * 1.8, 1.6, d); g.shake = maxf(g.shake, 2.0)
		if _near(g, p, at, R): _nudge(g, p, at)], [SEC - WARN, n.queue_free]])

# 閃きの明るさ。人のすぐそばでは抑える。そのままだと光の中に入り、画面がまっ白になって何も見えない。「閃光の強さ」も効かせる
static func _soft(g: Game, p: Planet, at: Vector3) -> float:
	return lerpf(.15, 1, smoothstep(20, 110, (g.walker.pos - p.position).distance_to(at))) if g.on_foot() else 1.0
static func _dim() -> float: return lerpf(.35, 1, Settings.flash)
# 閃きと灯りは、作ったコマだけ、弱める前の明るさで描かれる (動きが始まるのは次のコマから)。had 番めから後に足された物を、そのコマは光らせない
static func _unlit(p: Planet, had: int) -> void:
	for n in p.get_children().slice(had):
		if n is OmniLight3D: n.light_energy = 0
		elif n is MeshInstance3D and n.mesh is QuadMesh: Fx.put(n, "col", Vector3.ZERO)

# 足もとから噴き上がる連弾。土が舞いはじめた所から走って離れる
static func _volley(g: Game, p: Planet, f: Monsters.Foe, me: Vector3) -> void:
	const WARN := 2.4; const R := 13.0   # そばの岩を越える分、遅れても、走って出られる
	var col := Color(f.row[3]); var up := me.normalized(); var side := up.cross(f.pos - me).normalized(); var steps := []; var hit := [false]; var n := _stage(p, f); f.brace = WARN + .5; _gather(f, col, WARN)
	for i in 3:
		var d := (me + (side * randf_range(-22, 22) + side.cross(up) * randf_range(-22, 22)) * (0.0 if i == 0 else 1.0)).normalized(); var at := _ground(p, d)
		_dirt(g, p, at, 14, R * .5, WARN, d); Omen.disc(n, p, at, R, col, WARN + i * .25)   # 予兆は魔法陣ではなく、足もとから舞いはじめる土と、地の底からにじむ光
		steps.append([WARN if i == 0 else .25, func():
			var soft := _soft(g, p, at) * .6; var had := p.get_child_count(); Fx.burst(p, at + d * 4, col, R * 1.2, .7, soft); Fx.light(p, at + d * 6, col, R * 4, 6 * soft, .5); _unlit(p, had); _dirt(g, p, at, 30, R * 1.6, 1.2, d); g.shake = maxf(g.shake, .9)
			if not hit[0] and _near(g, p, at, R): hit[0] = true; _nudge(g, p, at)])   # 押すのは、一度の連弾で一回だけ
	Fx.script(n, steps + [[.1, n.queue_free]])

# 踏みつけて、衝撃の輪を広げる。足もとからでも、気づいてから歩いて出られる
static func _wide(f: Monsters.Foe) -> float: return f.room() + 14   # 輪の届く広さ
static func _stomp(g: Game, p: Planet, f: Monsters.Foe) -> void:
	const WARN := 3.2
	var r := _wide(f); var up := f.pos.normalized(); var at := _ground(p, up); var col := Color(f.row[3]); var n := _stage(p, f); f.brace = WARN + .5; _gather(f, col, WARN); Omen.disc(n, p, at, r, col, WARN)
	_dirt(g, p, at, 24, r * .5, WARN, up)
	Fx.script(n, [[WARN, func():
		Magic._ring(p, at, col, r * 1.1, .7); _dirt(g, p, at, 60, r * 1.5, 1.4, up); g.shake = maxf(g.shake, 1.6)
		if _near(g, p, at, r): _nudge(g, p, at)], [.1, n.queue_free]])

# --- 山の巨体の一撃 --- 正面の裂け目に光を集め、地面に走る光の帯で通り道を見せてから、一直線に大地を断つ。通った跡は深い溝になる (trench.gd)
const HALF := 26.0; const DEPTH := 18.0; const HIT := 18.0   # 溝の半幅と深さ / 当たる半幅。帯が見えてから歩いて (秒速 7m) 出られる広さ
const CRACK := Vector3(0, 1.45, -2.1)    # 正面の裂け目 (姿の座標)
const CHARGE := 4.0; const LOCK := .8; const CREEP := 2.0   # 予兆の長さ / 狙いを固めてから放つまで / それまで狙いが人を追う秒速。歩くより遅い
const REST := 30.0                       # 大地を崩す攻めは重いので、何体いても、次の一つまでこれだけあける
const BREAKERS := ["山嶽", "鉱脈蛇", "泥甲獣"]
const BEYOND := 450.0                    # 狙った人の、向こうまで届く長さ
static func _cleave(g: Game, p: Planet, f: Monsters.Foe, me: Vector3) -> void:
	var col := Color(f.row[3]); var up := f.pos.normalized(); var skirt := f.big() * f.girth * .9; var from: Vector3 = f.transform * CRACK; var aim := {"at": me.normalized(), "line": _lane(p, up, skirt, me.normalized())}
	if aim.line.is_empty(): f.slam = 10; return   # 街や遺構がすぐそこなら、放たない
	f.brace = CHARGE + 3; g.hud.say("裂け目に光が集まる ・ 光の帯の外へ逃げろ", 4)
	var n := _stage(p, f); var h := Fx.halo(n, from, col, 1.3 * f.big()); Fx.put(h, "fade", 0.0); var sight := Fx.beam(n, col); aim.show = Omen.lane(n, p, aim.line, HIT, col); aim.zones = []; _flee(p, aim)
	n.tree_exiting.connect(func(): for z in aim.zones: p.falling.erase(z))
	Fx.motes(f, CRACK, col, int(120 * lerpf(.35, 1, Settings.flash)), -2.6, CHARGE, 0, .02)
	var was := [0.0, 0.0]   # 前のコマの秒 / 帯を敷き直した秒
	Fx.flow(n, func(q: float):
		var s := q * CHARGE; var dt: float = s - was[0]; was[0] = s; g.shake = maxf(g.shake, .3 + 1.5 * q * q)
		if s < CHARGE - LOCK:
			if g.on_foot(): var to := (g.walker.pos - p.position).normalized(); aim.at = aim.at.move_toward(to, CREEP * dt / p.R).normalized()
			if s - was[1] > .5:
				was[1] = s; var next := _lane(p, up, skirt, aim.at)
				if not next.is_empty(): aim.line = next; aim.show.queue_free(); aim.show = Omen.lane(n, p, next, HIT, col); _flee(p, aim)
		elif not aim.has("loose"): aim.loose = _loose(p, aim.line)   # 狙いが固まったら、放つ前に集めておく。放つコマに重ねると、画面が止まる
		Fx.put(aim.show, "heat", q); Fx.put(aim.show, "spread", clampf(s / 1.2, 0, 1.05)); Fx.put(h, "fade", q * lerpf(.4, 1, Settings.flash))
		Fx.span(sight, from, _ground(p, aim.line[0].slerp(aim.line[1], clampf(s / 1.2, .02, 1))), .8 + 1.2 * q), CHARGE).tween_callback(func():
			h.queue_free(); aim.show.queue_free(); for b in sight: b.queue_free()
			_sever(g, p, aim.line, n, from, col, aim.get("loose", []).filter(func(t): return not p.scars.has(t[1].id))))

# 巨体 (up の向き、裾の広さ skirt) から、狙った所 d を通って、その向こうまで。街や遺構や自然遺産の手前で止まる
static func _lane(p: Planet, up: Vector3, skirt: float, d: Vector3) -> Array[Vector3]:
	var to := (d * p.R - up * p.R).slide(up); var far := to.length(); to = to.normalized() if far > 1 else up.cross(Vector3.UP).normalized()
	return Trench.fit(p, (up * p.R + to * minf(skirt, maxf(far - 150, 0))).normalized(), (up * p.R + to * (far + BEYOND)).normalized(), HALF)

# 帯の上の生き物や住人が、放たれる前から逃げる
static func _flee(p: Planet, aim: Dictionary) -> void:
	for z in aim.zones: p.falling.erase(z)
	var n := int(aim.line[0].distance_to(aim.line[1]) * p.R / HALF / 2) + 1; aim.zones = range(n + 1).map(func(i): return [aim.line[0].slerp(aim.line[1], float(i) / n), HALF * 1.5]); p.falling.append_array(aim.zones)

static func _sever(g: Game, p: Planet, line: Array[Vector3], n: Node3D, from: Vector3, col: Color, loose := []) -> void:   # loose は _loose で集めたもの
	const SWEEP := Planet.SINK * Trench.RUN   # 溝が端まで走る秒と同じ
	var long := line[0].distance_to(line[1]) * p.R; var mid := line[0].slerp(line[1], .5)
	if loose.is_empty(): loose = _loose(p, line)
	Trench.carve(p, line, HALF, DEPTH); g.progress.save_soon()
	var wood := _wood(p)
	var b := Fx.beam(n, col); for q in b: Fx.put(q, "fray", 5.0)   # 地面に当たる先は、切った筒の口に見せない
	var h := Fx.halo(n, from, col, 260); Fx.put(h, "fade", 0.0); var bright := lerpf(.35, 1, Settings.flash); var done := [0, 0, false]; var steps := maxi(int(long / 40), 1)   # 飛ばした木と岩の数 / 噴き上げた所の数 / 人に届いたか
	_afar(g, p, n, [h], from, SWEEP * 1.45 + .1)
	Fx.light(p, _ground(p, mid) + mid * 60, col, long * .45, 5, SWEEP + 1)   # これより遠くまで照らしても見分けがつかず、照らす物の数だけ重くなる
	Fx.flow(n, func(q: float):
		var k := minf(q * 1.45, 1); var fade := clampf((1 - q) / .31, 0, 1); var at := _ground(p, line[0].slerp(line[1], k)); g.shake = maxf(g.shake, 5.0 * fade)
		Fx.span(b, from, at, 13 * fade + .01); Fx.put(h, "fade", fade * bright)
		while done[0] < loose.size() and loose[done[0]][0] <= k:
			var t: Fragile = loose[done[0]][1]; p.set_broken(t, true); if done[0] < 40: wood.call(t.slots[-1 if t.at.origin.distance_to(g.cam.global_position - p.global_position) > Planet.NEAR else 0].mesh, t.at, _ground(p, line[0].slerp(line[1], loose[done[0]][0])))
			done[0] += 1
		while done[1] <= steps and float(done[1]) / steps <= k:
			var d := line[0].slerp(line[1], float(done[1]) / steps); var o := _ground(p, d); var clods := _dirt(g, p, o, 34, 58, 3.0, d, 1.6, col); clods.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; if done[1] % 4 == 0: _flare(g, p, o + d * 8, col)
			if done[1] == 1: _smoke(n, p, line)   # 放つコマに重ねない
			done[1] += 1
		if not done[2] and g.on_foot() and _over(p, line, g.walker.pos - p.position) and _along(line, (g.walker.pos - p.position).normalized()) <= k: done[2] = true; _hurl(g, p, line),
		SWEEP * 1.45).tween_callback(func(): for q in b: q.queue_free(); h.queue_free())
	n.create_tween().tween_callback(n.queue_free).set_delay(7)

# 溝に沿った閃き
static func _flare(g: Game, p: Planet, at: Vector3, col: Color) -> void:
	var had := p.get_child_count(); Fx.burst(p, at, col, 34, 1.2); _unlit(p, had)
	_afar(g, p, p, p.get_children().slice(had).filter(func(q): return q is MeshInstance3D and q.mesh is QuadMesh), at, 1.2)

# 閃きのにじみは、画面と平行に立つ大きな板。横を向くと、板が目のすぐ前まで来て地面に刺さり、足もとに横一直線の境が出る。画面での見え方は変えずに、閃きと同じ遠さまで板を下げる
static func _afar(g: Game, p: Planet, to: Node3D, quads: Array, at: Vector3, sec: float) -> void:
	var lens := Node3D.new(); to.add_child(lens); for q in quads: q.reparent(lens)
	Fx.flow(lens, func(_q: float): lens.transform = _back(g.cam.global_position - p.global_position, -g.cam.global_basis.z, at), sec).tween_callback(lens.queue_free)
# 目 (eye) を中心に広げる変形。広げても画面での位置と大きさは同じで、奥行きだけが、目から at までの隔たりになる
static func _back(eye: Vector3, ahead: Vector3, at: Vector3) -> Transform3D:
	var deep := (at - eye).dot(ahead); var k := at.distance_to(eye) / deep if deep > .1 else 1.0
	return Transform3D(Basis.from_scale(Vector3.ONE * k), eye * (1 - k))

# 飛ばされた木と岩を、まとめて動かす。戻り値を (形, 立っていた所, 飛ばす元) で呼ぶたびに、一つ飛び立つ。街の中へは落とさず、影も落とさない
static func _wood(p: Planet) -> Callable:
	const SEC := 9.0
	var root := Node3D.new(); root.name = "wood"; p.add_child(root); var force := Force.new(p, p.cities); var up := []; var now := [0.0]
	Fx.flow(root, func(q: float):
		now[0] = q * SEC
		for w in up:
			var n: MeshInstance3D = w[0]; var xf: Transform3D = w[1]; var s: float = now[0] - w[2]; var sec: float = w[6]
			if s > sec + .7: n.visible = false; continue
			var k := minf(s, sec); var to: Vector3 = xf.origin + w[3] * k - xf.origin.normalized() * Magic.FALL * k * k / 2
			n.transform = Transform3D((Basis(w[4], w[5] * k) * xf.basis) * maxf(1 - maxf(s - sec, 0) / .7, .01), force.outside(to) if w[7] else to)
		up.assign(up.filter(func(w): return w[0].visible)), SEC).tween_callback(root.queue_free)
	return func(mesh: Mesh, xf: Transform3D, from: Vector3):
		var n := MeshInstance3D.new(); n.mesh = mesh; n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; n.transform = xf; root.add_child(n)
		var q := Magic._toss(mesh, xf, from, 0, 0); up.append([n, xf, now[0]] + q + [force.near(xf.origin, q[0].length() * q[3] + 20)])

# 線の上の木と岩を、[線に沿った所 0〜1, 物, 芯からの隔たり] で、始点に近い順に。線にかかる地形だけを見る (まわりを丸ごと集めて並べると、放つ瞬間に画面が止まる)
static func _loose(p: Planet, line: Array[Vector3]) -> Array:
	var out := []
	for c in p.chunks.values():
		if c.things.is_empty() or _aside(p, line, c.center.normalized()) > c.size + HALF * 1.4: continue
		for t in c.things:
			if not t.kind in [Fragile.TREE, Fragile.ROCK]: continue
			var d: Vector3 = t.at.origin.normalized(); var off := _aside(p, line, d)
			if off < HALF * 1.4 and not p.scars.has(t.id) and not p.in_city(d): out.append([_along(line, d), t, off])
	out.sort_custom(func(a, b): return a[0] < b[0]); return out

static func _along(line: Array[Vector3], d: Vector3) -> float: var ab := line[1] - line[0]; return clampf((d - line[0]).dot(ab) / ab.length_squared(), 0, 1)
static func _aside(p: Planet, line: Array[Vector3], d: Vector3) -> float: return d.distance_to(line[0].slerp(line[1], _along(line, d))) * p.R   # 線の芯からの隔たり
# at の人が、放たれた線の中にいるか。高い宙にいれば届かない
static func _over(p: Planet, line: Array[Vector3], at: Vector3) -> bool:
	var d := at.normalized(); return _aside(p, line, d) < HIT and at.length() - p.R - p.ground(d) < 40

# 線の外へ、大きく吹き飛ばす。ほかの攻めとの差が体で分かるように。倒れはしない
static func _hurl(g: Game, p: Planet, line: Array[Vector3]) -> void:
	var w := g.walker
	var at := w.pos - p.position; var d := at.normalized(); var out := (d - line[0].slerp(line[1], _along(line, d))).slide(d)
	if out.length() * p.R < .5: out = d.cross(line[1] - line[0])
	toss(g, out.normalized() + (line[1] - line[0]).slide(d).normalized() * .4, 1.0)

# 人を to の向きへ吹き飛ばす。k は強さで、山の巨体の一撃が 1。倒れはしない。すぐそばの野の岩や急な上り坂は、よける向きへ曲げる
static func toss(g: Game, to: Vector3, k: float) -> void:
	if g.intro.safe(): return
	var w := g.walker; to = _past_rocks(g.near, w.pos - g.near.position, to, k)
	w.vel = to.normalized() * 60 * k; w.rise = 24 * k; w.grounded = false; w.soft = true; g.shake = maxf(g.shake, 7.0 * k); g.hud.flash = maxf(g.hud.flash, .8 * k * lerpf(.3, 1, Settings.flash))

# 飛んですぐ野の岩や上り坂に触れると、そこに着いたとみなされ、2〜4 m で止まってしまう。触れない向きを、元の向きに近い順に探す。なければ元のまま
static func _past_rocks(p: Planet, at: Vector3, to: Vector3, k: float) -> Vector3:
	var up := at.normalized(); to = to.slide(up).normalized(); var crags := p.crags(at, 24)
	if _flies(p, crags, at, to, k): return to
	for a: float in [.3, -.3, .6, -.6, .9, -.9, 1.2, -1.2, 1.5, -1.5]:
		var way := to.rotated(up, a); if _flies(p, crags, at, way, k) and safe_way(p, at, way): return way
	return to
# 人の弧 (walker.gd の落ち方と、宙での弱まり) の、はじめの 10 m が、岩にも地面にも触れないか
static func _flies(p: Planet, crags: Footing, at: Vector3, to: Vector3, k: float) -> bool:
	for i in range(1, 30):
		var x := i * .35; var t := -log(1 - x * 2.5 / (60 * k)) / 2.5; var foot := at.length() + 24 * k * t - 5.5 * t * t
		var d := (at + to * x).normalized(); if crags.under(d, foot) > foot - .15 or i % 5 == 3 and p.R + p.height(d) > foot: return false   # 地面は岩よりなだらかなので、飛び飛びに見る
	return true
# 飛ばしてよい向きか。水の中、深い穴、自然遺産の中、急な崖へは飛ばさない
static func safe_way(p: Planet, at: Vector3, to: Vector3) -> bool:
	var h := p.solid(at.normalized())
	for k: float in [5.0, 12.0, 20.0, 30.0]:
		var d := (at + to * k).normalized(); var low := p.height(d); if low < p.sea + .5 or p.water(d) > low + .1 or p.solid(d) > low + .5 or low < h - 9 or low > h + 14 or p.danger(d) != Vector3.ZERO or p.rocks and p.rocks.near(d * (p.R + low), 2): return false
	return true

# 土煙の材質。一つを使い回す。放つたびに作ると、消えるたびに描き方の支度がやり直しになり、画面が止まる
static func _haze(col := Color(.43, .36, .28), hot := 0.0) -> Material: return Fx._keep("haze%s%d" % [col.to_html(), hot], func(): return Shape.shader("dust", {"col": col, "hot": hot, "tex": load("res://life/dust.png")}))   # 大きな板が画面を何枚も覆うので、重い計算はしない

# 噴き上がる土くれ。どこから出る分も、同じ形と材質。目のすぐ前に来た塊は描かない。人の足もとで噴く時は、人を囲む輪から外へ散らし、顔の高さを横切らせない
static func _dirt(g: Game, p: Planet, at: Vector3, n: int, speed: float, sec: float, up: Vector3, big := 1.0, ember := Color.BLACK) -> CPUParticles3D:
	var s := Shape.spray(p, at, DUST, n, speed, sec, up, big); s.mesh = Fx._keep("clod%s" % ember.to_html(), func():
		var arr := Shape.ball(.75, 1.5, 6).get_mesh_arrays(); var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]; var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); st.set_smooth_group(-1)   # 面ごとに折れた、割れ口
		for i: int in arr[Mesh.ARRAY_INDEX]: var q := v[i].snappedf(.001) + Vector3.ZERO; var h := absi(hash(q)); st.add_vertex(q * (.62 + .55 * (h % 97) / 97.0) * Vector3(1.15, .85, .8))
		st.generate_normals(); st.set_material(Shape.shader("rubble", {"tint": DUST, "ember": ember, "clear": 8.0})); return st.commit())
	var me: Vector3 = g.walker.pos - p.position
	if g.on_foot() and me.distance_to(at) < 24:
		s.position = _ground(p, me.normalized()); s.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING; s.emission_ring_axis = up; s.emission_ring_height = 0; s.emission_ring_inner_radius = 11; s.emission_ring_radius = 20; s.spread = 25; s.radial_accel_min = speed * .5; s.radial_accel_max = speed
	return s

# 溝に沿って低く湧き上がり、ゆっくり流れる土煙
static func _smoke(to: Node3D, p: Planet, line: Array[Vector3]) -> void:
	var s := CPUParticles3D.new(); var q := QuadMesh.new(); q.size = Vector2(1.8, .75); q.center_offset.y = .27; q.material = _haze(Color(.43, .36, .28), 1.0); s.mesh = q; s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; var mid := line[0].slerp(line[1], .5); var along := (line[1] - line[0]).slide(mid).normalized()
	s.amount = 28; s.lifetime = 6.5; s.one_shot = true; s.explosiveness = .85; s.local_coords = true; s.basis = Basis(along, mid, along.cross(mid)); s.position = mid * (p.R + p.ground(mid) + 6)
	s.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX; s.emission_box_extents = Vector3(line[0].distance_to(line[1]) * p.R / 2, 4, HALF * .8); s.direction = Vector3.UP; s.spread = 50; s.gravity = Vector3.ZERO; s.initial_velocity_min = 3; s.initial_velocity_max = 11; s.damping_min = 3; s.damping_max = 5; s.scale_amount_min = 48; s.scale_amount_max = 96; s.angle_min = -24; s.angle_max = 24; s.anim_offset_max = 1   # 横に長い板を少しだけ並べ、途切れない低い壁にする。向き・大きさ・形は一枚ずつ違う。絵の下の薄い縁が地面に来るよう、板を少し持ち上げて、境に線を出さない
	var c := Gradient.new(); c.colors = [Color(1, 1, 1, 0), Color.WHITE, Color.WHITE, Color(1, 1, 1, 0)]; c.offsets = [0.0, .1, .4, 1.0]; s.color_ramp = c; to.add_child(s); s.emitting = true

# 放つ瞬間に描き方の支度で止まらないよう、見えない大きさで支度する (Fx.glimpse)
static func warm(cam: Node3D) -> void:
	var root := Fx.glimpse(cam); root.name = "warm_assault"
	for sh in ["omen", "beam", "glow", "orb", "flash", "fissure"]: Fx.part(root, Fx._keep("quad", func(): return QuadMesh.new()), sh, Color.WHITE).scale = Vector3.ONE * 1e-5
	for m in [_haze(Color(.43, .36, .28), 1.0), Fx._mote(Color.WHITE), Shape.shader("rubble")]:
		var s := CPUParticles3D.new(); var q := QuadMesh.new(); q.size = Vector2.ONE * 1e-5; q.material = m; s.mesh = q; s.amount = 1; s.local_coords = true; s.gravity = Vector3.ZERO; s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; root.add_child(s)
	var many := MultiMesh.new(); many.transform_format = MultiMesh.TRANSFORM_3D; many.mesh = Fx._keep("quad", func(): return QuadMesh.new()); many.instance_count = 1; many.set_instance_transform(0, Transform3D(Basis.from_scale(Vector3.ONE * 1e-5), Vector3.ZERO))
	var pillars := MultiMeshInstance3D.new(); pillars.multimesh = many; pillars.material_override = Shape.shader("ward", {"raw": true}); root.add_child(pillars)   # 番人の柱・棘・刃
