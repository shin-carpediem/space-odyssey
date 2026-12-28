class_name Arcana
# 見栄えのする破壊の大技。魔法の追加は magic.gd の spells に1行と、ここに振り付けの関数を1つ。
const FAR := 900.0
const REACH := 160.0        # 一撃で壊す半径の上限。これより広いと、数百のものを一度に壊して画面が止まる
const PIT := 80.0           # えぐる半径の上限。広いほど、作り直す地形が増える
const BIG := 2.2            # 舞台ごと拡大する倍率。陣も光も当たりも、すべてこの倍
const GOLD := Color(1, .72, .25)
const FIRE := Color(1, .27, .05)
const THUNDER := Color(.5, .5, 1)
const MOON := Color(.25, .85, 1)
const VOID := Color(.65, .2, 1)
const AZURE := Color(.15, .5, 1)
const JADE := Color(.3, 1, .65)
const DUSK := Color(1, .2, .22)
var g: Game
var m: Magic

# 魔法が起きる場所。原点が狙った点、+Y が上、-Z が術者から見た奥。船の戦いでは敵を追いかける
class Stage extends Node3D:
	var p: Planet            # 大地の上なら、その惑星
	var foe: Combat.Pirate
	var k := 1.0             # 威力。範囲と見た目の倍率
	var hand: Node3D         # 術者の手元
	var dist: float
	var cap := INF           # 石室の中なら屋根までの高さ。技はこれより上から始めない
	var burn := -1.0         # 壊したものが燃える割合。0 以上なら、技の色によらずこの値 (水・岩・鋼は燃やさない)
	func grip() -> Vector3: return to_local(hand.global_position)
	func _process(_dt: float) -> void:
		if is_instance_valid(foe): position = foe.position

func _init(game: Game, magic: Magic) -> void: g = game; m = magic

func _stage(sec: float) -> Stage:
	var s := Stage.new(); s.k = m.power; s.add_to_group("spell")
	var look := m._look(); var up := g.ship.basis.y
	s.foe = g.combat.pirate_ahead(look, 2500) if g.mode == Game.Mode.FLY else null
	if g.near and g.near.landable and g.alt < FAR and not s.foe:
		s.p = g.near
		var eye := m._eye(); var at := m._ground_ahead(FAR); up = eye.normalized()
		if at == Vector3.INF: at = eye + look * 90 * BIG   # 空へ向けたら、空中で
		var aim := g.monsters.ahead(eye, look, FAR)   # 敵がいれば、その足元へ
		if aim: at = aim.pos.normalized() * (s.p.R + s.p.ground(aim.pos.normalized()))
		if g.on_foot() and not aim and at.distance_to(eye) < 16 * BIG:   # 足元では自分が光に埋もれるので、少し先へ
			var d := (eye + g.walker.facing.slide(up).normalized() * 16 * BIG).normalized()
			at = d * (s.p.R + s.p.ground(d))
		s.position = at; up = at.normalized(); s.dist = eye.distance_to(at)
		if s.p.gloom_at(at + up) > 0: s.cap = Planet.HALL_H - 4
		s.p.add_child(s)
		var p := s.p; var zone := [up, 60.0]; p.falling.append(zone)   # あたりの生き物も住人も乗り物も、その場から離れる。技が済んでもしばらくは戻らない
		p.create_tween().tween_callback(func(): p.falling.erase(zone)).set_delay(sec + 8)
	else:
		s.position = s.foe.position if s.foe else g.cam.position + look * 220 * BIG * maxf(s.k / Magic.POWER, 1)   # 大きな技ほど遠くで起こす。画面が光で埋まらない
		s.dist = g.cam.position.distance_to(s.position)
		g.world.add_child(s)
	var ahead := look.slide(up)
	if ahead.length() < .05: ahead = up.cross(Vector3(.3, .8, .5))
	s.basis = Basis.looking_at(ahead.normalized(), up).scaled(Vector3.ONE * BIG)
	s.hand = Node3D.new()
	if g.mode == Game.Mode.FLY:   # 船が動いても、光は船首から伸びる
		g.ship.add_child(s.hand); s.hand.position = Vector3(0, -2.5, -16); s.hand.scale = Vector3.ONE * BIG
		s.tree_exited.connect(s.hand.queue_free)
	else:
		s.add_child(s.hand); s.hand.global_position = g.cam.position + g.cam.basis * Vector3(0, -.5, -.9) * BIG   # 技の出どころは画面の中央下。そこから的(画面の中央)へまっすぐ伸びる
	Fx.script(s, [[sec, s.queue_free]])
	return s

# at(s の中の位置)から r 以内を壊す。海賊にも当たる
const HIT := 1.5   # 技の威力の倍率
func _hit(at: Vector3, r: float, dmg: float) -> void: g.monsters.hit_near(at, r, dmg * HIT)

func _smite(s: Stage, at: Vector3, r: float, save := true) -> void:
	var w := s.position + s.basis * at; r = minf(r * BIG, REACH)
	if s.p:
		m._break(s.p, s.p.things_near(w, r).filter(func(f): return not s.p.scars.has(f.id)), save, w, r, s.burn if s.burn >= 0 else {FIRE: .9, THUNDER: .5}.get(m._tint, .25))   # 火の技はよく燃え、雷も火を呼ぶ
		g.fauna.scatter(w, r * 4); _hit(w, r, 70 * s.k)
	else:
		for e in g.combat.pirates.duplicate():
			if e == s.foe or e.position.distance_to(w) < r + e.r + 4: g.combat.strike(e, 90 * s.k * HIT)

# 大地をえぐる。遺構のそばと空中では何も起きない
func _crater(s: Stage, r: float) -> void:
	if not s.p or s.p != g.near: return
	r = minf(minf(r * BIG, s.dist * .8), PIT)   # 術者の足もとまではえぐらない
	var up := s.position.normalized()
	if absf(s.position.length() - s.p.R - s.p.ground(up)) > 4 or s.p.ruin_near(s.position, r * 3): return
	s.p.dig(s.position, r, r * .28)
	if g.on_foot(): g.settle_ship()
	g.progress.save_soon()

# 技を放つ合図。陣も光も出さず、足もとの土が舞うだけ
func _launch(s: Stage) -> void:
	if s.p and g.on_foot(): m._dust(s.p, s.position + s.basis * _floor(s, s.grip()), Color(.42, .38, .33), 16, 4, .8)

# s の中の点を、その真下(真上)の地面へ
func _floor(s: Stage, at: Vector3) -> Vector3:
	if not s.p: return at
	var d := (s.position + s.basis * at).normalized()
	return s.basis.inverse() * (d * (s.p.R + s.p.ground(d)) - s.position)

func _normal(s: Stage) -> Vector3: return (s.basis.inverse() * s.p.normal_at(s.position.normalized())).normalized() if s.p else Vector3.UP
func _shake(v: float) -> void: g.shake = maxf(g.shake, minf(v * .5, .9))   # 揺れは控えめに。大きく長く揺れると目が疲れる
static func _disk(r: float) -> Vector3: return Vector3(0, 0, sqrt(randf()) * r).rotated(Vector3.UP, randf() * TAU)

# --- 技の振り付け ---
# 空断ち: 遠くまで空間ごと断ち切る。光らない黒い裂け目が走り、閉じるとき、縁が欠け落ちてすべてが砕ける
func sever() -> void:
	var s := _stage(5.0); s.burn = 0; var k := s.k; var half := clampf(s.dist / BIG * .6, 14, 70) * minf(k, 2); var tilt: float = randf_range(.12, .3) * [-1, 1].pick_random()
	var quad: Mesh = Fx._keep("quad", func(): return QuadMesh.new())
	var way := (s.to_local(g.cam.position) - Vector3.UP * half * .12).normalized()
	var high := half * .36; var c := Vector3.UP * half * .14
	var r := Fx.part(s, quad, "rift", Color(.03, .03, .04), {"aspect": half / high * 2, "dark": 1.0})
	r.basis = Basis.looking_at(-way, Vector3.UP if absf(way.y) < .95 else Vector3.RIGHT) * Basis(Vector3.BACK, tilt) * Basis.from_scale(Vector3(half * 2, high, 1)); r.position = c
	var axis := r.basis.x.normalized()
	Fx.put(r, "fade", 0.0); _shake(.2); _launch(s)
	Fx.flow(r, func(q):
		Fx.put(r, "fade", minf(q * 8, 1)); Fx.put(r, "wide", .5 * (smoothstep(0, .3, q) - smoothstep(.82, 1, q))), 1.7, .45).tween_callback(r.queue_free)
	Fx.script(s, [[.5, func(): _shake(.5)],
		[1.6, func():
			var n := int(half / 7)
			for i in range(-n, n + 1):
				var at := axis * i * 7.0
				if i % 3 == 0: Shape.spray(s, c + at, Color(.1, .1, .13), 14, half * .25, 1.3)   # 欠け落ちる、黒いかけら
				_smite(s, Vector3(at.x, 0, at.z), 9 * k, false)
			if s.p: m._dust(s.p, s.position, Color(.4, .36, .32), 90, half * BIG * .5, 2.4)
			_shake(1.6 * k); g.progress.save_soon()]])

# 大地を引きはがし、宙で巨大な岩塊に固めてから、砕いて降らせる。光は出さない
func boulder() -> void:
	var s := _stage(7.0); s.burn = 0; var k := s.k; var r := minf(clampf(s.dist / BIG * .16, 3, 4.0 * k), s.cap / 3.2); var c := Vector3.UP * r * 2.0   # 岩塊が空ごと画面に収まる大きさと高さ
	_launch(s)
	var chunk: Mesh = Fx._keep("chunk", func(): return Flora.rock(Color(.33, .3, .27), 3))
	var core := MeshInstance3D.new(); core.mesh = Fx._keep("asteroid", Magic._asteroid); core.material_override = Themes.mat(Color(.3, .27, .24), 0, 0, .95, 7); core.position = c; core.scale = Vector3.ONE * .01; s.add_child(core)
	var fly := func(from: Vector3, to: Vector3, size: float, sec: float, wait: float, arc: float) -> void:   # 岩くれが回りながら飛ぶ
		var n := MeshInstance3D.new(); n.mesh = chunk; n.visible = false; s.add_child(n); var spin := Vector3(randf() - .5, randf() - .5, randf() - .5).normalized(); var turn := randf_range(2, 6)
		Fx.flow(n, func(q): n.visible = true; n.transform = Transform3D(Basis(spin, q * turn).scaled(Vector3.ONE * size), from.lerp(to, q) + Vector3.UP * arc * sin(q * PI)), sec, wait).tween_callback(n.queue_free)
	for i in 46:   # 地面のあちこちから、岩と土がはがれて集まる
		var from := _floor(s, _disk(r * 4.5)); var wait := randf() * 1.5
		fly.call(from, c + _disk(r * .5), randf_range(.1, .3) * r, randf_range(.7, 1.1), wait, r * randf_range(.2, .8))
		if s.p and i % 6 == 0: Fx.script(s, [[wait + .01, func(): m._dust(s.p, s.position + s.basis * from, Color(.36, .32, .27), 22, 9, 1.2)]])
	Fx.flow(s, func(q): core.scale = Vector3.ONE * r * maxf(smoothstep(.1, 1, q), .01); core.rotation = Vector3(q * .9, q * 1.6, 0); g.shake = maxf(g.shake, q * .3), 2.4)
	if s.p:
		var things := s.p.things_near(s.position, 26 * k * BIG).filter(func(f): return not s.p.scars.has(f.id))
		Fx.script(s, [[.7, func(): _lift(s, things, c)]])
	Fx.script(s, [[2.9, func():   # 岩塊が砕け、かけらが降りそそぐ
		core.queue_free()
		for i in 30:
			var out := _disk(r * 3); fly.call(c + out * .15, _floor(s, out), randf_range(.12, .42) * r, randf_range(.7, 1.3), 0, r * randf_range(.3, 1.2))
		Shape.spray(s, c, Color(.34, .31, .28), 90, r * 2.2, 1.6)
		if s.p: m._dust(s.p, s.position, Color(.36, .32, .27), 130, 34 * k * BIG, 3.0)
		_shake(2.2 * k)
		_smite(s, Vector3.ZERO, 28 * k); _crater(s, 26 * k)]])

# 黒陽: 光を呑む黒い太陽が、あたりを吸い上げてから爆ぜる
func black_sun() -> void:
	var s := _stage(6.0); var k := s.k; var r := minf(minf(5.0 * k, maxf(s.dist / BIG * .3, 8)), s.cap / 2.5); var c := Vector3.UP * r * 1.3   # 地面すれすれに浮かぶ。水平線の上に見える
	_launch(s)
	var hole := MeshInstance3D.new(); hole.mesh = Fx._keep("ball", func(): return Shape.ball(1, 2, 64))
	var black := StandardMaterial3D.new(); black.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; black.albedo_color = Color.BLACK; black.disable_fog = true
	hole.material_override = black; hole.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; hole.position = c; s.add_child(hole)
	var rim := Fx.orb(s, c, DUSK, 1.0); var glow := Fx.halo(s, c, DUSK, r * 3.2)
	var disk := MeshInstance3D.new(); disk.mesh = Fx._keep("plate", func(): var q := PlaneMesh.new(); q.size = Vector2.ONE; return q)
	disk.material_override = Shape.shader("disk"); disk.cast_shadow = hole.cast_shadow; disk.position = c; s.add_child(disk)
	for i in 3: Fx.script(s, [[i * .55 + .01, func(): Fx.motes(s, c, DUSK, 90, -r * 5, 1.1, 0, .35 * k)]])
	Fx.flow(s, func(q):
		var f := smoothstep(0, .3, q); var at := s.grip().lerp(c, f)   # 黒い太陽は手元から的へ飛んでいく
		for n in [hole, rim, disk, glow]: n.position = at
		var size := r * (1 - pow(1 - minf(q * 2.2, 1), 3)) * (1.0 if q < .9 else maxf((1 - q) * 10, .02)) * lerpf(.08, 1, f)
		hole.scale = Vector3.ONE * size; rim.scale = Vector3.ONE * size * 1.14; disk.basis = Basis(Vector3(1, 0, .3).normalized(), .38) * Basis(Vector3.UP, q * 5) * Basis.from_scale(Vector3.ONE * size * 6)
		glow.scale = Vector3.ONE * maxf(size, .01) * 6; g.shake = maxf(g.shake, q * .25), 2.2)
	if s.p:
		var things := s.p.things_near(s.position, 26 * k * BIG).filter(func(f): return not s.p.scars.has(f.id))
		Fx.script(s, [[.7, func(): _lift(s, things, c)]])
	Fx.script(s, [[2.25, func():
		for n in [hole, rim, disk, glow]: n.queue_free()
		Fx.burst(s, c * .5, DUSK, 26 * k, 2.0); Fx.burst(s, c * .5, Color(1, .75, .5), 14 * k, 1.1); Magic._ring(s, Vector3.UP, DUSK, 70 * k, 1.4)
		_shake(2.2 * k)
		_smite(s, Vector3.ZERO, 28 * k); _crater(s, 26 * k)]])

# 壊れたものが渦を巻いて吸い上げられる
func _lift(s: Stage, things: Array, c: Vector3) -> void:
	for i in things.size():
		var f: Fragile = things[i]
		if s.p.scars.has(f.id): continue
		s.p.set_broken(f, true)
		if i >= 28: continue
		var n := MeshInstance3D.new(); n.mesh = f.mesh(); s.add_child(n)
		var at := s.transform.affine_inverse() * f.xf; var spin := Vector3(randf(), randf(), randf()).normalized(); var turn := randf_range(3, 7)
		Fx.flow(n, func(q):
			var out: Vector3 = (at.origin - Vector3(0, at.origin.y, 0)).rotated(Vector3.UP, q * q * 4) * (1 - q * q)
			n.transform = Transform3D(Basis(spin, q * q * turn) * at.basis * maxf(1 - q * q * .97, .03), out + Vector3.UP * lerpf(at.origin.y, c.y, q * q)), randf_range(.9, 1.4)).tween_callback(n.queue_free)

# 鎧神断岳: 術者の足もとから、星を光の線でつないだ星座の巨人が立ち上がり、白金色の光の大剣を遠くの的へ振り下ろす。そのあいだ、巨人の目の高さから見る
func guardian() -> void:
	var s := _stage(6.0); s.burn = 0; var k := s.k; var H := minf(clampf(s.dist / BIG * .3, 10, 9.0 * k), s.cap * .9); var sc := H / 2.6   # 巨人の背丈と、体の倍率
	_launch(s)
	var edge: Mesh = Fx._keep("guardian_edge", func(): return Shape.merge([Themes.pyr(.34, 1, 0, 0, 0, Themes.mat(Color.WHITE))]))   # 根もとが広く、切っ先へ細る刃。長さ 1 で作り、的に届く長さへ伸ばす
	var body: Node3D = load("res://creatures/titan.glb").instantiate(); var sk: Skeleton3D = body.find_children("*", "Skeleton3D", true, false)[0]
	body.find_children("*", "MeshInstance3D", true, false)[0].visible = false   # 体は描かず、骨の動きだけを借りる。姿は、関節にともる星と、それをつなぐ光の線
	var ball: Mesh = Fx._keep("guardian_star", func(): var q := SphereMesh.new(); q.radius = .5; q.height = 1; q.radial_segments = 10; q.rings = 5; return q)
	var rod: Mesh = Fx._keep("guardian_rod", func(): var q := CylinderMesh.new(); q.top_radius = .5; q.bottom_radius = .5; q.height = 1; q.radial_segments = 6; q.rings = 1; return q)
	var pale := Color(1, .95, .82); var frames := {}
	var on := func(bone: String) -> Node3D:   # その骨と一緒に動く枠
		if not frames.has(bone): var at := BoneAttachment3D.new(); at.bone_name = bone; sk.add_child(at); frames[bone] = at
		return frames[bone]
	var star := func(bone: String, at: Vector3, r := .07) -> void:
		for q in [[r, pale, .95], [r * 1.7, GOLD, .14]]: var n := Magic._glow(ball, q[1], q[2]); n.position = at; n.scale = Vector3.ONE * q[0] * 2; on.call(bone).add_child(n)
	var line := func(bone: String, from: Vector3, to: Vector3, w := .09) -> void:
		var y := to - from; var x := y.cross(Vector3(.3, .2, .9)).normalized()
		for q in [[w, pale, .9], [w * 2.2, GOLD, .16]]: var n := Magic._glow(rod, q[1], q[2]); n.transform = Transform3D(Basis(x * q[0], y, x.cross(y.normalized()) * q[0]), (from + to) / 2); on.call(bone).add_child(n)
	var hip := Vector3(0, 1.15, 0); var chest := Vector3(0, 2.05, 0)
	line.call("root", hip, chest, .07); star.call("root", hip, .12); star.call("root", chest, .16); line.call("root", chest, Vector3(0, 2.25, -.05)); line.call("neck", Vector3.ZERO, Vector3(0, .13, -.03)); star.call("head", Vector3(0, .2, 0), .14)
	for sd in [-1.0, 1.0]:
		var n: String = "L" if sd < 0 else "R"
		line.call("root", chest, Vector3(sd * .7, 2.05, 0)); star.call("arm_" + n, Vector3.ZERO); line.call("arm_" + n, Vector3.ZERO, Vector3(sd * .1, -.63, .02)); star.call("fore_" + n, Vector3.ZERO, .06); line.call("fore_" + n, Vector3.ZERO, Vector3(0, -.75, -.05)); star.call("fore_" + n, Vector3(0, -.75, -.05), .06)
		line.call("root", hip, Vector3(sd * .22, 1.15, 0)); star.call("leg_" + n, Vector3.ZERO, .09); line.call("leg_" + n, Vector3.ZERO, Vector3(sd * .03, -.53, -.03), .06); star.call("shin_" + n, Vector3.ZERO, .08); line.call("shin_" + n, Vector3.ZERO, Vector3(0, -.62, -.1), .06); star.call("shin_" + n, Vector3(0, -.62, -.1), .1)
	var me := s.grip(); var foot := _floor(s, Vector3(0, 0, me.z + .5 * sc)); var gi := Node3D.new(); gi.scale = Vector3.ONE * sc; gi.position = foot + Vector3.DOWN * H * 1.05; gi.add_child(body); s.add_child(gi)   # 術者を包む位置に、同じ向きで立つ。兜の少し上から見下ろすので、振り下ろした刃の面が見える
	var see := Node3D.new(); see.position = foot + Vector3(0, 3.1 * sc, -.5 * sc); s.add_child(see); g.perch = see; g.perch_aim = s.global_position; s.tree_exited.connect(func(): g.perch_w = 0.0)
	var grip := Node3D.new(); grip.position = Vector3(0, 2.3, -.35); gi.add_child(grip)   # 剣は肩を軸に、腕と一緒に回る
	var far := absf(foot.z - .35 * sc); var drop := foot.y + 2.3 * sc; var reach := Vector2(far, drop).length() / sc; var down := atan2(far, drop)   # 肩から的までの長さ(体の寸法で)と、的を打つときの腕の角度
	var core := Magic._glow(edge, Color(1, .96, .85), .95); var halo := Magic._glow(edge, GOLD, .3)   # 刃は白金色の光。芯と、まわりのにじみ
	for n in [core, halo]: n.rotation.x = PI; n.position.y = -1.75; n.scale = Vector3(1.0 if n == core else 2.2, .01, .5 if n == core else 1.1); grip.add_child(n)
	var earth := Color(.36, .32, .27)
	if s.p: m._dust(s.p, s.position + s.basis * foot, earth, 90, 16 * BIG, 2.2)
	Fx.flow(s, func(q):
		var t: float = q * 5.8
		gi.position = foot + Vector3.DOWN * H * 1.05 * (1 - smoothstep(0, 1.1, t) + smoothstep(4.4, 5.7, t))   # 地面からせり上がり、済んだら沈む
		var a: float = 2.9 - (2.9 - down) * pow(clampf((t - 1.5) / .4, 0, 1), 2)   # 大上段に構えたまま現れ、頭上を越えて振り下ろす。腕も剣も、術者の目の前は横切らない
		grip.rotation.x = a; g.perch_w = smoothstep(.1, 1.1, t) * (1 - smoothstep(4.4, 5.6, t))   # 巨人と一緒に目の高さが上がり、沈むときに戻る
		for b in ["arm_L", "arm_R"]: sk.set_bone_pose_rotation(sk.find_bone(b), Quaternion(Vector3.RIGHT, a))
		var grow := smoothstep(.6, 1.4, t) * (1 - smoothstep(3.0, 3.8, t))   # 構えるうちに刃が伸び、打ったあと消える
		for n in [core, halo]: n.scale.y = maxf((reach - 1.75) * grow, .01)
		if t < 1.1 or t > 4.4: g.shake = maxf(g.shake, .22), 5.8)
	Fx.script(s, [[1.9, func():   # 刃が地を打つ。岩が割れて飛び、土ぼこりが立つ
		for i in 4: Shape.spray(s, _floor(s, Vector3(0, 0, me.z * .2 * i)) + Vector3.UP, Color(.3, .28, .26), 26, H * .5, 1.6, Vector3.UP, 1.5)
		if s.p: m._dust(s.p, s.position, earth, 130, 40 * k * BIG, 3.0)
		_shake(2.6); _smite(s, Vector3.ZERO, 34 * k); _crater(s, 30 * k)], [2.5, func():
		if s.p: m._dust(s.p, s.position + s.basis * foot, earth, 70, 14 * BIG, 2.0)]])

# 万雷天墜: 的の上に黒雲が湧き、細い雷が一瞬だけ落ちて、大地を焼く
func judgment() -> void:
	var s := _stage(5.0); var k := s.k; var top := Vector3.UP * minf(clampf(s.dist / BIG * .5, 12, 40), s.cap)
	_launch(s)
	Fx.cloud(s, top, top.y * .7, 3.2)
	Fx.script(s, [[1.1, func():
		Fx.bolt(s, top, Vector3.ZERO, clampf(s.dist / BIG * .012, .25, 1.2), THUNDER, .22, 2)
		for i in 2: Fx.bolt(s, top + _disk(top.y * .3), _floor(s, _disk(14 * k)), clampf(s.dist / BIG * .006, .15, .6), THUNDER, .16, 1)
		Fx.light(s, Vector3.UP * 6, THUNDER, 60 * k, 6, .2)   # 光るのは一瞬だけ
		if s.p: m._dust(s.p, s.position, Color(.18, .16, .15), 100, 30 * k * BIG, 2.6)   # 焼けた土
		_shake(2.4); _smite(s, Vector3.ZERO, 28 * k); _crater(s, 16 * k)]])

# 万剣降臨: 身の丈をはるかに超える鋼の剣が次々に降って突き立ち、最後にまとめて砕け散る
func blades() -> void:
	var s := _stage(5.0); s.burn = 0; var k := s.k; var z := minf(k, maxf(s.dist / BIG / 55, 1)); var r := minf(22.0 * z, s.dist / BIG * .45); var long := minf(minf(15.0 * z, s.dist / BIG * .4), s.cap * .6)   # 剣の大きさと散る広さは、的までの距離に収める。自分のそばには降らせない
	_launch(s)
	var swords := []; var back := s.grip() * Vector3(1, 0, 1); back = back.normalized() if back.length() > .1 else Vector3.BACK
	for i in 14:
		var a := i * 2.4; var at := _floor(s, Vector3(cos(a), 0, sin(a)) * r * sqrt((i + .5) / 14.0))   # 渦に並べると、円の中にむらなく散る
		var b := MeshInstance3D.new(); b.mesh = Fx.sword(); b.visible = false; s.add_child(b); swords.append(b)
		var from := at + (back * randf_range(.6, 1.6) + Vector3(randf() - .5, 0, randf() - .5) * .5 + Vector3.UP * 3).normalized() * long * 4   # 術者の側の空から、斜めに降る
		if from.y > s.cap: from = at + (from - at) * (s.cap / from.y)   # 石室の中では、屋根の下から
		var way := Fx.toward(at - from).rotated(( at - from).normalized(), randf() * TAU).scaled_local(Vector3.ONE * long)
		Fx.flow(b, func(q): b.visible = true; b.transform = Transform3D(way, from.lerp(at - way.y * .72, q * q)), .45, .3 + i * .09).tween_callback(func():   # 刃の三割ほどが地に埋まる
			if s.p: m._dust(s.p, s.position + s.basis * at, Color(.4, .36, .32), 18, 8 * k, .9)
			_shake(.6); if s.p: _hit(s.position, r * BIG, 12 * k))
	Fx.script(s, [[2.9, func():
		for b in swords: Shape.spray(s, b.position + b.basis.y * .6, Color(.62, .64, .68), 12, long * 1.4, 1.1); b.queue_free()   # 砕けた鋼のかけら
		if s.p: m._dust(s.p, s.position, Color(.4, .36, .32), 110, 36 * k * BIG, 2.6)
		_shake(2.4); _smite(s, Vector3.ZERO, r); if s.p: _hit(s.position, r * BIG, 100 * k)
		_crater(s, 16 * k)]])

# 天断大刃: 身の丈をはるかに超える鋼の大刃で、見渡すかぎりを横一文字に薙ぐ
func sweep() -> void:
	var s := _stage(3.0); s.burn = 0; var k := s.k; var from := s.to_local(g.cam.position); var eye := from.y; from.y = 3
	var way := (-from).normalized() if Vector2(from.x, from.z).length() > 1 else Vector3.FORWARD; way.y = 0; way = way.normalized()
	var r := maxf(Vector2(from.x, from.z).length() * 1.25, 45.0) * minf(k, 2.5) / 2
	var blade := MeshInstance3D.new(); blade.mesh = Fx.blade(); blade.visible = false; s.add_child(blade)   # 柄は付けない。手元で振ると柄が画面をふさぐ
	var rise := atan2(2.5 - (eye - .4), maxf(Vector2(from.x, from.z).length(), 1))   # 刃は目の少し下から、的の上をかすめる向きへ。水平に振ると、途中の地面の起伏に埋もれて見えない
	Fx.flow(blade, func(q):   # 刃を寝かせて振り抜く。当たりの進みと同じ速さで。現れぎわと消えぎわは短く伸び縮みする
		var flat := way.rotated(Vector3.UP, lerpf(1.3, -1.3, q)); var d := (flat * cos(rise) + Vector3.UP * sin(rise)).normalized(); var side := flat.cross(Vector3.UP).normalized(); var grow := minf(minf(q, 1 - q) * 8, 1)
		blade.visible = true; blade.transform = Transform3D(Basis(side, d, side.cross(d)).rotated(d, .5).scaled_local(Vector3(r * 1.6, r * grow, r * 1.6)), Vector3(from.x, eye - .4, from.z) + d * 3), .65)
	_launch(s); _shake(1.4)
	var steps := []
	for i in 9:
		steps.append([.05, func():
			var at := from + way.rotated(Vector3.UP, lerpf(1.2, -1.2, i / 8.0)) * r * .85; at.y = 0
			if s.p and i % 2 == 0: m._dust(s.p, s.position + s.basis * _floor(s, at), Color(.4, .36, .32), 20, 10 * k, 1.2)
			_smite(s, at, 13 * k, false); _smite(s, from.lerp(at, .5) * Vector3(1, 0, 1), 11 * k, false)])
	steps.append([.35, blade.queue_free]); steps.append([.01, g.progress.save])
	Fx.script(s, steps)

# 千樹縛鎖: 大地から巨木の根が噴き上がり、一帯の敵を絡め取って締め上げる
func roots() -> void:
	var s := _stage(5.5); var k := s.k; var z := minf(k, maxf(s.dist / BIG / 50, 1)); var r := minf(24.0 * z, maxf(s.dist / BIG * .6, 6)); var high := r * 1.4; var thick := r / 24   # 根の広がりは的までの距離に収める。自分の頭上まで覆わない
	_launch(s)
	for j in 10:
		var a0 := j * TAU / 10 + randf() * .4; var r0 := randf_range(.3, .85) * r; var turn := randf_range(3.0, 5.5) * (1 if j % 2 == 0 else -1); var top := randf_range(.6, 1) * high; var pts := PackedVector3Array()
		for i in 41: var q := i / 40.0; var a := a0 + q * turn; pts.append(Vector3(cos(a), 0, sin(a)) * r0 * (1 - q * .8) * (1 + .12 * sin(q * 17 + j)) + Vector3.UP * top * (q - .04))   # うねりながら的へ巻きつく。根元は地中から
		var rb := Fx.root(s, pts, randf_range(.9, 1.4) * thick, .12 * thick)
		Fx.flow(rb, func(q): Fx.put(rb, "k", minf(q * 3.5, 1.2)); Fx.put(rb, "fade", 1 - smoothstep(.8, 1, q)), 4.5, j * .07).tween_callback(rb.queue_free)
	if s.p: m._dust(s.p, s.position, Color(.3, .26, .2), 80, r * BIG, 2.0)
	var steps := [[.3, func():
		_shake(1.6); _smite(s, Vector3.ZERO, r)
		for f in g.monsters.list: if s.p and f.pos.distance_to(s.position) < r * BIG + f.big(): f.held = 5.0]]
	for i in 6: steps.append([.6, func(): _shake(.5); if s.p: _hit(s.position, r * BIG, 45 * k)])   # 締め上げる
	steps.append([.3, func(): _shake(1.8); if s.p: m._dust(s.p, s.position, Color(.3, .26, .2), 120, r * BIG * 1.5, 2.0); _hit(s.position, r * BIG, 120 * k)])   # 締め切る。光は出さず、土だけが舞う
	steps.append([.2, g.progress.save])
	Fx.script(s, steps)

# 時空断層: 時の流れそのものを裂く。黒い裂け目の内側だけ時が千倍の速さで過ぎ、何もかもが砂になって崩れる
func rift() -> void:
	var s := _stage(4.5); s.burn = 0; var k := s.k; var r := 20.0 * k; var high := 70.0 * k
	_launch(s)
	var see := s.grip(); see.y = 0; see = see.normalized() if see.length() > .1 else Vector3.BACK
	var tall := minf(high * .9, s.dist / BIG * 1.4)   # 大きさは的までの距離に収める。近くで開くと縁が画面の外へ出てしまう
	var tear := Fx.part(s, Fx._keep("quad", func(): return QuadMesh.new()), "rift", Color(.03, .03, .04), {"aspect": 6.0, "dark": 1.0})
	tear.basis = Basis.looking_at(-see, Vector3.UP) * Basis(Vector3.BACK, PI / 2 + .12) * Basis.from_scale(Vector3(tall, tall / 3, 1)); tear.position = Vector3.UP * tall * .45
	Fx.flow(tear, func(q): Fx.put(tear, "wide", .6 * sqrt(sin(PI * minf(q * 1.05, 1)))), 3.6).tween_callback(tear.queue_free)
	var steps := []
	for i in 10: steps.append([.3, func():
		_shake(.6); Shape.spray(s, Vector3.UP * 3 + _disk(r * .4), Color(.55, .47, .33), 30, r * .6, 1.2, Vector3.UP)   # 風化して舞う砂
		_smite(s, Vector3.ZERO, r * (.4 + i * .06), false)])
	steps.append([.3, func():
		if s.p: m._dust(s.p, s.position, Color(.55, .47, .33), 120, r * BIG, 2.6)
		_shake(2.2); _smite(s, Vector3.ZERO, r); if s.p: _hit(s.position, r * BIG, 160 * k)])
	Fx.script(s, steps)
