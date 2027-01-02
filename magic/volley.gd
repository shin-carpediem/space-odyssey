class_name Volley
# 光の矢の大群: 両わき (草のすぐ上から目の高さ) と頭の少し上から次々に生まれ、的の一点へしぼまりながら、ほぼまっすぐ奥へ走る。放っている間だけ、空と景色を少し暗くして、矢の光を立たせる。矢は一回、はじける土は一回でまとめて描き、道すじはシェーダーが時計から出す。一本ごとの明かりと当たり判定は持たない
const MANY := 360; const FIRST := 6; const LAST := 6       # 矢の数。うち、初めの数本と、締めの大きな数本
const SPAN := 1.5                                        # 生まれ続ける秒 (技の時計)
const WAVES := 7; const SWEEPS := 3                      # 当たりをまとめる波の数と、束が狙う所を変える回数 (胸から裾へ下りていく)
const TAIL := .35; const GAP := .07                     # 大群が途切れてから締めが出るまでの秒と、締めの一本ごとの間。同時に集まると花びらに見えるので、続けて突き刺す
const DASH := .6                                        # 締めは、大群より短い間に走りきる
const RAYS := [[3.0, 1.1, -1.0], [4.0, -1.15, -.5], [5.0, 1.05, .5], [4.5, -.95, .75], [5.0, .5, 1.15], [6.0, -.2, 1.2]]   # 締めの6本の生まれる所: 奥行き (m。遠い的ほど伸ばす)、画面の端を 1 とした横と縦。縦の -1 は、草のすぐ上
# 束の出どころ: 画面の端を 1 とした横と縦。右の分で、左は裏返し。初めの束は、いつも足もとの地面へ向かう
const STREAMS := [[1.1, -1.0], [1.15, -.6], [1.15, -.15], [1.1, .3], [1.05, .75], [.62, 1.12]]
const BURST := .18; const GUSH := 40                    # 締めの最後が刺さってから、体の割れ目が吹き出すまでの秒と、吹き出す所の数
const DUSK := .27                                        # 放っている間、空と景色を暗く落とす割合
const SCAR := 4.0                                        # 敵の体の当たり跡が消えるまでの秒
const MIGHT := 7.0; const CLOSE := [356.0, 1430.0]      # 一波の威力と、締めの二度の威力。体力が満タンの相手は、山の巨体のほかは締めで倒れるよう、大群は軽く、締めに重く配る。締めの一度目で巨体がよろめき、二度目がよく効く。合計は黒い太陽の次に大きい (tests/power.gd)

# 一本が届くまでの秒。遠い的でも、出てから一秒ほど
static func fly_time(s: Arcana.Stage) -> float: return lerpf(.5, .8, clampf(s.dist / 850, 0, 1))

# 一本ずつの道: [生まれる時刻, 飛ぶ秒, 生まれる所, 当たる所, 当たる面の外向き, 長さ, 生まれた時の長さの割合, 敵の体か] (舞台の座標)
static func plan(a: Arcana, s: Arcana.Stage, fly: bool, foe: Monsters.Foe, wide: float) -> Array:
	var cam := a.g.cam; var eye := s.to_local(cam.global_position); var inv := s.global_basis.inverse(); var right := (inv * cam.global_basis.x).normalized(); var ahead := (inv * -cam.global_basis.z).normalized(); var top := right.cross(ahead)
	var view := cam.get_viewport().get_visible_rect().size; var tall := tan(deg_to_rad(cam.fov) / 2); var broad := tall * clampf(view.aspect(), 1.3, 2.2)   # 画面の端までの、奥行き 1 あたりの幅
	var up := (inv * (cam.global_position - s.p.global_position)).normalized() if s.p else top; var flat := (ahead - up * ahead.dot(up)).normalized()   # flat: 地面に沿った奥
	var skin := body(foe, s, eye) if foe else []; var long := fly_time(s); var heart := a._floor(s, Vector3.ZERO) + Vector3.UP * s.tall / Arcana.BIG; var face := Vector3.UP
	var least := Vector2.INF; var most := -Vector2.INF   # 目から見た的の広がり
	skin = _seen(skin, eye, right, top, ahead)
	for q: Array in skin: least = least.min(q[2]); most = most.max(q[2])
	var half := (most - least) / 2; var mid := least + half; var core := Vector2(clampf(0, least.x + half.x * .5, most.x - half.x * .5), mid.y + half.y * (1.4 if foe is Loam else .4))   # core: 締めの一点。照準に近い所で、手前の木に隠れないよう、まん中より少し上。泥甲獣は打たれると前へ伏せるので、背の頂
	if skin:   # 鳥の背からは、遠い斜面より手前の面を選ぶ。山がのけぞっても、手前の尾根に隠れない。歩きでは、裾が手前になり、木に隠れるので、ほとんど見ない
		var close: float = skin.map(func(q): return q[3]).min(); var far := func(q: Array) -> float: return ((q[2] - core) / half.max(Vector2.ONE * 1e-4)).length_squared() + (q[3] / close - 1) * (.7 if fly else .1)
		var q: Array = skin.reduce(func(a, b): return b if far.call(b) < far.call(a) else a); heart = q[0]; face = q[1]
	var out := []; var m := 1 / Arcana.BIG   # m: 1 m を舞台の長さに
	# 束ごとの当たる所: 的の中ほどから、束の来る側へずらした所のまわり。隣の矢と向きがそろい、流れが交わらない
	var ends := []
	for j in STREAMS.size() * 2 * SWEEPS:
		var row: Array = STREAMS[j / 2 % STREAMS.size()]; var way := Vector2(row[0] * broad * (1 if j % 2 else -1), row[1] * tall).normalized(); var reach := fmod(j * .618034, 1.0) * .9 + .05
		if skin.is_empty() or j / 2 % STREAMS.size() == 0: ends.append([right * way.x * wide * reach + flat * wide * (fmod(j * .381966, 1.0) * 1.6 - .8)]); continue
		var aim := mid + (way * .8 * reach + Vector2(0, lerpf(.2, -.5, j / (STREAMS.size() * 2) / (SWEEPS - 1.0)))) * half; var near := []; var best := INF; var one: Array
		for q: Array in skin:
			var far: float = q[2].distance_squared_to(aim)
			if far < pow(half.y * .22, 2): near.append(q)
			if far < best: best = far; one = q
		ends.append(near if near.size() > 2 else [one])
	for i in MANY:
		var last := i >= MANY - LAST; var u := (i - FIRST) / float(MANY - FIRST - LAST); var t0: float = i * .05 if i < FIRST else SPAN + TAIL + (i - MANY + LAST) * GAP if last else lerpf(FIRST * .05, SPAN, u)
		# 生まれる所: 画面のすぐ外。奥行きはばらばらで、列にも輪にもならない。遠い的ほど奥からも生まれ、縁から中央へ流れが続く
		var ray: Array = RAYS[i - MANY + LAST] if last else []; var deep: float = (ray[0] * clampf(s.dist * .0115, 1.2, 10) if last else 2 * pow(clampf(s.dist * .0575, 5, 50), randf())) * (2.0 if fly else 1.0) * m; var which := i * 5 % (STREAMS.size() * 2); var x: float; var y: float
		if last: x = ray[1]; y = ray[2]   # 締めは、みな違う向きから一点へ、続けて集まる
		else: var row: Array = STREAMS[which / 2]; x = (row[0] + randf_range(-.08, .28)) * (1 if which % 2 else -1); y = row[1] + randf_range(-.14, .14)
		var from := eye + (ahead + right * broad * x + top * tall * y) * deep
		if s.p and not fly: var low := a._floor(s, from) + up * randf_range(.7, 1.3) * m; from = low if (from - low).dot(up) < 0 else from   # 低い束は、草のすぐ上を走る
		from.y = minf(from.y, s.cap)
		var at := heart; var n := face; var on := not skin.is_empty() and (last or which > 1)
		if not last:
			var end: Array = ends[which + clampi(int(u * SWEEPS), 0, SWEEPS - 1) * STREAMS.size() * 2]
			if on: var q: Array = end.pick_random(); at = q[0]; n = q[1]
			else:
				at = end[0] + Arcana._disk(wide * .35)
				if s.p: at = a._floor(s, at)
				else: at += top * randf_range(-.6, .6) * wide
		var size := clampf(s.dist * .033, 2.6, 30) * m * (4.0 if last else randf_range(.85, 1.15)); var near := minf((1.6 * m + .1 * deep) * (1.5 if fly else 1.0) * (6.0 if last else 1.0) / size, 1)
		out.append([t0, long * DASH if last else long * randf_range(.94, 1.06), from, at, n, size, near, on])
	return out
# 目から見えている点だけを残し、見える所 (奥行き 1 あたりの横と縦) を添える。手前の尾根に隠れた所へ撃っても、当たりが見えない
static func _seen(skin: Array, eye: Vector3, right: Vector3, top: Vector3, ahead: Vector3) -> Array:
	var all := skin.map(func(q): var v: Vector3 = q[0] - eye; var z := v.dot(ahead); return [q[0], q[1], Vector2(v.dot(right), v.dot(top)) / maxf(z, .01), z]).filter(func(q): return q[3] > .01)
	if all.is_empty(): return []
	var cell: float = maxf((all.map(func(q): return q[2].y).max() - all.map(func(q): return q[2].y).min()) / 10, 1e-4); var front := {}
	for q: Array in all: var at := Vector2i((q[2] / cell).floor()); front[at] = minf(front.get(at, INF), q[3])
	return all.filter(func(q): return q[3] < front[Vector2i((q[2] / cell).floor())] * 1.08)

static func fire(a: Arcana) -> void:
	var s := a._stage(SPAN + 1.5 + SCAR + .5); s.burn = 0; var g := a.g; var k := s.k; var foe := _foe(s, g); var fly := fly_time(s); var close := SPAN + TAIL + GAP * (LAST - 1) + fly * DASH; var burst := close + BURST; var long := burst + SCAR   # close: 締めの最後が届く時
	var wide := clampf(s.dist * .3, 12, 60) / Arcana.BIG * minf(k / 5.6, 1.3)   # 当たる所の広がり
	var span: float = foe.bodies()[0].w * .6 / Arcana.BIG if foe is Denizen else maxf(foe.girth * .38, foe.tall * .35) * foe.big() / Arcana.BIG if foe else wide * .4   # 締めで割れる広がり。山の巨体では、見える幅の三分の一ほど
	var rows := plan(a, s, g.mode == Game.Mode.FLY, foe, wide); var ground := rows.filter(func(q): return not q[7]); if ground.is_empty(): ground = rows
	var shut := foe != null and foe.ward != ""; var haze := .25 if shut else 1.0   # 閉じた場所の相手は、弱り方を自分の姿で見せるので、傷を重ねない。土ぼこりも、こもるので薄く
	var rush := maxf(log(maxf(s.dist / Arcana.BIG / 4.5, 2)) * 1.1, .5)   # 手前では大きく、奥へ行くほど小さく、途切れずに続いて見えるよう、飛ぶほど速くなる割合
	var arrows := _many(Fx._keep("dart", dart), Shape.shader("volley", {"lit": Settings.flash, "rush": rush}), MANY); arrows.material_override.render_priority = 5; s.add_child(arrows)   # 空の霞や雲より後に描く。先に描くと、霞んで白くとける
	var dusk := _dusk(); s.add_child(dusk); var sink := DUSK * lerpf(.3, 1, Settings.flash); var low := s.p and g.mode == Game.Mode.WALK
	arrows.tree_exiting.connect(_sweep.bind(Vector3.ZERO, 0.0))   # 途中で消えても、草の照りを残さない
	arrows.tree_exiting.connect(g.heavens.shade.bind(1.0))
	for i in MANY: var q: Array = rows[i]; arrows.multimesh.set_instance_transform(i, Transform3D(Basis(q[3] - q[2], Vector3.UP * (.12 if i < MANY - LAST else .3) / Arcana.BIG, q[4] * q[5]), q[2])); arrows.multimesh.set_instance_custom_data(i, Color(q[0], q[1], q[6], 0.0 if not q[7] else SCAR if i < MANY - LAST and not shut and not foe is Lode else -1.0))
	var gush := []; var tip: Array = rows[-1]; var out: Vector3 = tip[4]; var side := out.cross(Vector3.RIGHT if absf(out.x) < .8 else Vector3.UP).normalized()
	var coil := rows.filter(func(q): return q[7]) if foe is Lode else []   # 細長い体は、一点のまわりではなく、体じゅうの当たった所から吹き出す
	for i in GUSH:
		if coil: var q: Array = coil.pick_random(); gush.append([burst + randf() * .12, 0.0, Vector3.ZERO, q[3], q[4], span * randf_range(.2, .42), 0.0, false]); continue
		gush.append([burst + randf() * .12, 0.0, Vector3.ZERO, tip[3] + side.rotated(out, randf() * TAU) * span * .8 * sqrt(randf()) + out * span * .04, out, span * randf_range(.2, .42), 0.0, false])
	var bits := _bits(s, rows, .44 * haze) + _bits(s, gush, .62 * haze); var rifts := _fracture(s, foe, Transform3D(Basis(side, out.cross(side), out) * span, tip[3]), Vector3(close - GAP * (LAST - 1), close, burst), arrows) if foe and not foe is Denizen and not foe is Lode else []   # 鉱脈蛇は、骨で大きく曲がるので、重ねた光が体の外へ伸びる。弱ると自分のひびが光る
	var was := s.to_local(g.cam.global_position); var mark: WeakRef = weakref(foe) if foe else null; var home := (s.global_transform.affine_inverse() * foe.global_transform).affine_inverse() if foe else Transform3D()
	Fx.flow(s, func(q: float):
		var age := q * long; var on := smoothstep(0, .15, age) * smoothstep(burst + .5, burst + .1, age); dusk.visible = on > 0; Fx.put(dusk, "dark", on * sink); g.heavens.shade(1 - on); if low: _sweep(g.cam.global_position, smoothstep(0, .15, age) * smoothstep(SPAN + TAIL + .5, SPAN + TAIL + .3, age))   # 矢が通り過ぎたら、すぐ元の色に
		Fx.put(arrows, "age", age); Fx.put(arrows, "shift", g.cam.global_position - s.to_global(was))
		var f: Monsters.Foe = mark.get_ref() if mark else null
		if f and f.dying < 0:   # 当たる所は、のけぞる体についていく。鉱脈蛇は、道すじが動かないので、そのまま。体は流れて行くので、傷は付けない
			var now := s.global_transform; var moved := Transform3D() if f is Lode else now.affine_inverse() * f.global_transform * home; Fx.put(arrows, "pose", now * moved * now.affine_inverse())
			for n in bits: n.transform = moved
		elif mark:   # 倒れた体には、跡を残さない。締めの前に倒れたら、割れ目も吹き出さない
			arrows.visible = age < close + .05; if age < burst: for n in bits.slice(2): n.hide()
		for m: ShaderMaterial in rifts: m.set_shader_parameter("age", age)
		for n in bits: Fx.put(n, "age", age), long).tween_callback(arrows.queue_free)
	a._launch(s); a._say(s, [[0.0, "flurry", s.grip(), .8], [fly, "burst", Vector3.ZERO, .6], [SPAN * .6, "crumble", Vector3.ZERO, .6], [close - .1, "burst", Vector3.ZERO, 1.0, .85]])
	var steps := []
	for i in WAVES: steps.append([fly + .05 if i == 0 else SPAN * .9 / (WAVES - 1), func():
		a._shake(.5); if not s.p: return
		a._hit(s, s.position, wide * Arcana.BIG, MIGHT * k)
		var at: Vector3 = ground[i * (ground.size() - 1) / (WAVES - 1)][3]; a._smite(s, Vector3(at.x, 0, at.z), wide * .55, false, 0.0)])   # 壊すのは、そのあたりに落ちた分だけ
	for i in CLOSE.size(): steps.append([SPAN * .1 - .05 + TAIL - fly * (1 - DASH) + GAP * (LAST - 1) + BURST - .03 if i == 0 else .03, func():
		a._shake(1.6)
		if s.p: a._hit(s, s.position, wide * Arcana.BIG, CLOSE[i] * k)])
	steps.append([.1, func(): _peck(a, s, wide * Arcana.BIG); g.progress.save_soon()])
	Fx.script(s, steps)

# 締めの光が走る割れ目 (fracture.gdshader)。体の形をもう一度重ねて描くので、のけぞっても倒れても、体から離れない
static func _fracture(s: Arcana.Stage, f: Monsters.Foe, at: Transform3D, when: Vector3, arrows: Node) -> Array:
	var out := []; var into := (s.global_transform * at).affine_inverse()
	for n: MeshInstance3D in f.find_children("*", "MeshInstance3D", true, false):
		if not n.visible or not n.mesh is ArrayMesh: continue
		var m := Shape.shader("fracture", {"to": Projection(into * n.global_transform), "when": when, "last": SCAR, "lit": Settings.flash}); m.render_priority = 5; n.material_overlay = m; out.append(m)
		var body: WeakRef = weakref(n); arrows.tree_exiting.connect(func(): var q: MeshInstance3D = body.get_ref(); if q and q.material_overlay == m: q.material_overlay = null)
	return out

# 空と景色を暗く落とす一枚。土ぼこりの上、矢の下に重ねる
static func _dusk() -> MeshInstance3D:
	var n := MeshInstance3D.new(); n.mesh = Fx._keep("dusk", func(): var q := QuadMesh.new(); q.size = Vector2(2, 2); return q); n.material_override = Shape.shader("dusk"); n.material_override.render_priority = 4
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; n.custom_aabb = AABB(Vector3.ONE * -2000, Vector3.ONE * 4000); return n
# 矢の下の草が、淡く青く照らされてなびく (leaf.gdshader)
static func _sweep(at: Vector3, on: float) -> void: RenderingServer.global_shader_parameter_set("sweep", Vector4(at.x, at.y, at.z, on))

# 狙う敵。舞台は、敵がいればその足もとにある。鉱脈蛇の足もとは弧のまん中の地面で、出たばかりの体は、まだその上に届いていない
static func _foe(s: Arcana.Stage, g: Game) -> Monsters.Foe:
	if not s.p: return null
	for f in g.monsters.list: if f.dying < 0 and f.basis.determinant() > .001 and (f.within(s.position, 20) or f.within(s.position + s.position.normalized() * s.tall, 20) or f is Lode and f.state == Lode.OUT and f.pos.distance_to(s.position) < 20): return f   # 現れたばかりで、まだ大きさの無い体は狙えない
	return null

# 地面に残る、細長い浅いくぼみの群れ。飛んできた向きにそろう
static func _peck(a: Arcana, s: Arcana.Stage, r: float) -> void:
	if not s.p: return
	var at := s.position.normalized(); var x := at.cross(Vector3(.31, .8, .52)).normalized(); var way := -s.basis.z   # x は terrain.gdshader の gx と同じ
	a._mark(s, r / Arcana.BIG / Arcana.AREA, Scars.Mark.PECKS + 16 * int(fposmod(atan2(way.dot(at.cross(x)), way.dot(x)), TAU) / TAU * 255))

# 当たった所ごとにはじける、岩のかけら (shard.gdshader) と、薄く広がる土ぼこり (crash.gdshader を薄く)
static func _bits(s: Arcana.Stage, rows: Array, thin: float) -> Array:
	if not s.p: return []
	var last := rows.size() <= GUSH; var each := 2 if last else 1; var few := range(0, rows.size(), 2 if last else 4).map(func(i): return rows[i])   # 大群の土ぼこりは、四本に一つ。薄く重なるので見分けがつかず、塗る広さが減る
	var soil: Color = s.p.body.cols[0].lerp(Color(.26, .22, .18), .75); var rock := _many(Fx._keep("shard", shard), Shape.shader("shard", {"col": Fx.tone(soil.darkened(.35))}), rows.size() * each); var dust := _many(Fx._keep("quad", func(): return QuadMesh.new()), Shape.shader("crash", {"col": Fx.tone(soil.lightened(.25)), "thin": thin, "haste": 2.0}), few.size()); dust.material_override.render_priority = 3
	for i in rock.multimesh.instance_count:
		var q: Array = rows[i / each]; var wide: float = q[5] * 1.4; var size := wide * randf_range(.045, .12) * (.5 if last or i >= MANY - LAST else 1.0); var side := Vector3.RIGHT.rotated(Vector3.UP, randf() * TAU)
		rock.multimesh.set_instance_transform(i, Transform3D(Basis((side * randf_range(.3, 1) + q[4]) * wide * randf_range(.8, 1.8), (Vector3.UP * .6 + q[4] * .4) * wide * randf_range(.4, 1.1), Vector3.BACK * size), q[3])); rock.multimesh.set_instance_custom_data(i, Color(q[0] + q[1], randf(), randf_range(.7, 1.3), 0))
	for i in few.size():
		var q: Array = few[i]; var wide: float = q[5] * 1.4; var size := wide * randf_range(.5, 1.2); var side := Vector3.RIGHT.rotated(Vector3.UP, randf() * TAU)
		dust.multimesh.set_instance_transform(i, Transform3D(Basis((side + q[4] * .6) * wide * .8, Vector3.UP * wide * .25, Vector3.BACK * size), q[3])); dust.multimesh.set_instance_custom_data(i, Color(q[0] + q[1], randf(), 0, 0))
	s.add_child(rock); s.add_child(dust); return [rock, dust]

static func _many(mesh: Mesh, m: Material, count: int) -> MultiMeshInstance3D:
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true; mm.mesh = mesh; mm.instance_count = count
	var n := MultiMeshInstance3D.new(); n.multimesh = mm; n.material_override = m; n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; n.custom_aabb = AABB(Vector3.ONE * -2000, Vector3.ONE * 4000); return n

# 岩のかけら: かどの取れた、不ぞろいな塊。大きさ、平たさ、向きは、一つずつシェーダーが変える
static func shard() -> ArrayMesh:
	var c := Cut.chunk(Vector3.ZERO, .62, 5, 12, .5); var box := AABB(Vector3.ONE * -2, Vector3.ONE * 4); var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in c.size():
		var poly := Cut._rim(c, i, box)
		for k in range(1, poly.size() - 1): for p: Vector3 in Cut._facing(poly[0], poly[k], poly[k + 1], c[i].normal): st.set_normal((c[i].normal + p.normalized() * .9).normalized()); st.add_vertex(p)
	st.index(); return st.commit()

# 鉱脈蛇の体に沿う球。体は決まった道すじを流れるので、矢が届く頃にも体がある所だけを選ぶ: 尾は先に抜け、頭は先へ伸びている
static func _coils(f: Lode) -> Array:
	var tail := clampf(f._s - Lode.N * Lode.PITCH * f.big() + f.row[6] * 2.2, 0, f._len * .9); var head := clampf(f._s + f.row[6] * .4, tail, f._len)
	return range(14).map(func(i): var c := f._at(lerpf(tail, head, (i + .5) / 14)); return Vector4(c.x, c.y, c.z, f.big() * .8))

# 敵の体の、こちらを向いた面の点 [所, 外向き] (舞台の座標)
const SAMPLES := 400
static var _points := {}   # 形 -> [頂点, 向き] の抜き書き
static func body(f: Monsters.Foe, s: Node3D, eye: Vector3) -> Array:
	var out := []; var inv := s.global_transform.affine_inverse()
	if f is Denizen or f is Lode:   # 閉じた場所の主は体の形をシェーダーで、鉱脈蛇は骨で動かす。頂点ではなく、当たりの球を狙う
		var each := 24 if f is Lode else 80
		for b: Vector4 in _coils(f) if f is Lode else f.bodies():
			var mid := s.basis.inverse() * (Vector3(b.x, b.y, b.z) - s.position); var look := Fx.toward(eye - mid); var wide := b.w / Arcana.BIG
			for i in each: var high := 1 - i / float(each) * .8; var up := look * Vector3(cos(i * 2.4) * sqrt(1 - high * high), high, sin(i * 2.4) * sqrt(1 - high * high)); out.append([mid + up * wide * .7, up])
		return out
	for n: MeshInstance3D in f.find_children("*", "MeshInstance3D", true, false):
		if not n.visible or not n.mesh is ArrayMesh or not n.mesh.surface_get_format(0) & Mesh.ARRAY_FORMAT_NORMAL: continue
		if not _points.has(n.mesh):
			var arr := n.mesh.surface_get_arrays(0); var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]; var q: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]; var step := maxi(v.size() / SAMPLES, 1); var kept := []
			for i in range(0, v.size(), step): kept.append([v[i], q[i]])
			_points[n.mesh] = kept
		var xf := inv * n.global_transform; var turn := xf.basis.inverse().transposed()
		for q in _points[n.mesh]:
			var at: Vector3 = xf * q[0]; var up: Vector3 = (turn * q[1]).normalized()
			if up.dot((eye - at).normalized()) > .15 and at.y > 0: out.append([at, up])
	return out

# 矢の形: 長さ 1、太さはその三分の一。回しても同じに見える、両端のとがったふくらみ
static func dart() -> ArrayMesh:
	const A := 12; const Y := 12; const R := .167; const P := .6
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in Y + 1: for i in A + 1:
		var y := -cos(j * PI / Y); var d := Vector3(cos(TAU * i / A), 0, sin(TAU * i / A)); st.add_vertex(d * R * pow(maxf(1 - y * y, 0), P) + Vector3.UP * y * .5)
	for j in Y: for i in A:
		var q := j * (A + 1) + i
		for v in [q, q + 1, q + A + 1, q + 1, q + A + 2, q + A + 1]: st.add_index(v)
	return st.commit()

# 描き方の支度 (core/prewarm.gd) のための、見えない写し。並びの違う分が、最初の当たりの一コマに重なると、0.8 秒ほど止まる
# 透ける物: 矢、土ぼこり、暗く落とす一枚、割れ目の光。奥行きの分は無いので、色だけを支度する
static func glows() -> Node3D:
	var n := Node3D.new(); n.add_child(_many(Fx._keep("dart", dart), Shape.shader("volley"), 1)); n.add_child(_many(Fx._keep("quad", func(): return QuadMesh.new()), Shape.shader("crash"), 1)); n.add_child(_dusk())
	var bone := Skeleton3D.new(); bone.add_bone("体"); n.add_child(bone); var body := _lone(_scrap(FLESH), "fracture"); body.skin = bone.create_skin_from_rest_transforms(); body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; bone.add_child(body); body.skeleton = ^".."   # 骨で動く体は、描く時の並びが変わる
	return n
# 透けない物: 岩のかけらと、当たった木や岩の、割れて飛ぶ分 (magic.gd の _fling) と、倒れて横たわる分 (stumps.gd)
const STONE := Mesh.ARRAY_FORMAT_VERTEX | Mesh.ARRAY_FORMAT_NORMAL | Mesh.ARRAY_FORMAT_TANGENT | Mesh.ARRAY_FORMAT_TEX_UV; const BARK := STONE & ~Mesh.ARRAY_FORMAT_TEX_UV | Mesh.ARRAY_FORMAT_COLOR; const WOOD := STONE | BARK | Mesh.ARRAY_FORMAT_TEX_UV2; const FLESH := WOOD | Mesh.ARRAY_FORMAT_BONES | Mesh.ARRAY_FORMAT_WEIGHTS   # 頂点の並び
static func debris() -> Node3D:
	var n := Node3D.new(); n.add_child(_many(Fx._keep("shard", shard), Shape.shader("shard"), 1))
	for has: int in [WOOD, STONE]: n.add_child(_lone(_scrap(has), "surface"))
	for has: int in [WOOD, BARK]: var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = _scrap(has); mm.instance_count = 1; var many := MultiMeshInstance3D.new(); many.multimesh = mm; many.material_override = Shape.shader("surface"); n.add_child(many)
	return n
static func _lone(m: Mesh, skin: String) -> MeshInstance3D: var n := MeshInstance3D.new(); n.mesh = m; n.material_override = Shape.shader(skin); return n
# 頂点の並びだけが本物と同じ、小さな一枚。重い体や木を読まずに、支度を済ませる
static func _scrap(has: int) -> ArrayMesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for v: Vector3 in [Vector3.ZERO, Vector3.RIGHT, Vector3.UP]:
		st.set_normal(Vector3.BACK); st.set_tangent(Plane(1, 0, 0, 1))
		if has & Mesh.ARRAY_FORMAT_COLOR: st.set_color(Color.WHITE)
		if has & Mesh.ARRAY_FORMAT_TEX_UV: st.set_uv(Vector2.ZERO)
		if has & Mesh.ARRAY_FORMAT_TEX_UV2: st.set_uv2(Vector2.ZERO)
		if has & Mesh.ARRAY_FORMAT_BONES: st.set_bones(PackedInt32Array([0, 0, 0, 0])); st.set_weights(PackedFloat32Array([1, 0, 0, 0]))
		st.add_vertex(v)
	st.index(); return st.commit()
static func steps() -> Array: return Prewarm.steps(glows).filter(func(q): return q[0].ends_with(" 色")) + Prewarm.steps(debris)
