class_name Arcana
# 見栄えのする破壊の大技。魔法の追加は magic.gd の spells に1行と、ここに振り付けの関数を1つ。
const FAR := 900.0
const REACH := 70.0        # 一撃で壊す半径の上限。これより広いと、数百のものを一度に壊して画面が止まる
const PIT := 32.0           # えぐる半径の上限。広いほど、作り直す地形が増える
const AREA := .42           # 壊す・えぐる・巻き上げる範囲の倍率。見た目より狭い。地形や建物が簡単に失われない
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

# 魔法が起きる場所。原点が狙った点、+Y が上、-Z が術者から見た奥
class Stage extends Node3D:
	var p: Planet            # 大地の上なら、その惑星
	var force: Force         # 大地とその上のものへ力を及ぼす出口
	var k := 1.0             # 威力。範囲と見た目の倍率
	var hand: Node3D         # 術者の手元
	var dist: float
	var cap := INF           # 石室の中なら屋根までの高さ。技はこれより上から始めない
	var cast := 0            # 何回目に唱えた技か。遅い技が何発も宙にあっても、当たりを取り違えない
	var tall := 0.0          # 洞窟の中で、狙った相手が床から浮いている高さ
	var crush := false       # 番人の殻を、一度の当たりで一段砕く重い技
	var fell := false        # 無傷の山の巨体も、一度で倒す技。黒い太陽だけ
	var burn := -1.0         # 壊したものが燃える割合。0 以上なら、技の色によらずこの値 (水・岩・鋼は燃やさない)
	func grip() -> Vector3: return to_local(hand.global_position)

func _init(game: Game, magic: Magic) -> void: g = game; m = magic

var _tall := 0.0
# 大地の上で放つとき、狙う点 (星の座標)
func aim() -> Vector3:
	var p := g.near; var eye := m._eye(); var look := m._look(); var at := m._ground_ahead(FAR)
	if at == Vector3.INF: at = eye + look * 90 * BIG   # 空へ向けたら、空中で
	var foe := g.monsters.ahead(eye, look, FAR)   # 敵がいれば、その足元へ
	if p.cave_at(eye):   # 洞窟の中では、そこから見通せる所の真下の床へ。ground() は、頭の上の山の面を答える
		var to := foe.heart() if foe else at if at.distance_to(eye) > 16 * BIG else eye + g.walker.facing.slide(eye.normalized()).normalized() * 16 * BIG
		at = _bed(p, p.rocks.sight(eye, to, 1), 60); _tall = maxf(foe.heart().length() - at.length(), 0) if foe else 0.0; return at
	if foe: at = foe.pos.normalized() * (p.R + p.ground(foe.pos.normalized()))
	if g.on_foot() and not foe and at.distance_to(eye) < 16 * BIG:   # 足元では自分が光に埋もれるので、少し先へ
		var d := (eye + g.walker.facing.slide(eye.normalized()).normalized() * 16 * BIG).normalized()
		at = d * (p.R + p.ground(d))
	return at

# いま放てば力が届く所: 術者から狙う点までの道すじと、そこからの隔たり。いちばん広い技 (横へ長い裂け目と、弧を描く大刃) に合わせる
func reach() -> Array:
	if not g.near or not g.near.landable or g.alt >= FAR: return []
	var eye := m._eye(); var at := aim(); return [eye, at, maxf(400, eye.distance_to(at) * .75 + 100)]

func _stage(sec: float) -> Stage:
	var s := Stage.new(); s.k = m.power; s.cast = m.casts; s.add_to_group("spell")
	var look := m._look(); var up := g.bird.basis.y
	if g.near and g.near.landable and g.alt < FAR:
		s.p = g.near; s.force = m.force; s.tree_exited.connect(s.force.rest)
		var eye := m._eye(); up = eye.normalized(); var at := s.force.aim(aim())
		s.position = at; up = at.normalized(); s.dist = eye.distance_to(at); s.force.shut = s.p.cave_at(eye) != null and s.p.cave_at(at + up) != null; s.tall = _tall if s.force.shut else 0.0
		if s.p.gloom_at(at + up) > 0: s.cap = s.p.rocks.reach(at + up, up, 60.0) if s.p.cave_at(at + up) else Planet.HALL_H - 4
		s.p.add_child(s)
		var force := s.force; var zone := force.warn(up, 60.0)   # あたりの生き物も住人も乗り物も、その場から離れる。技が済んでもしばらくは戻らない
		s.p.create_tween().tween_callback(func(): force.calm(zone)).set_delay(sec + 8)
	else:
		s.position = g.cam.position + look * 220 * BIG * maxf(s.k / Magic.POWER, 1)   # 大きな技ほど遠くで起こす。画面が光で埋まらない
		s.dist = g.cam.position.distance_to(s.position)
		g.world.add_child(s)
	var ahead := look.slide(up)
	if ahead.length() < .05: ahead = up.cross(Vector3(.3, .8, .5))
	s.basis = Basis.looking_at(ahead.normalized(), up).scaled(Vector3.ONE * BIG)
	s.hand = Node3D.new()
	if g.mode == Game.Mode.FLY:   # 飛んでいても、光は手もとから伸びる
		g.cam.add_child(s.hand); s.hand.position = Vector3(.35, -.45, -1.2) * BIG; s.hand.scale = Vector3.ONE * BIG
		s.tree_exited.connect(s.hand.queue_free)
	else:
		s.add_child(s.hand); s.hand.global_position = g.cam.position + g.cam.basis * Vector3(0, -.5, -.9) * BIG   # 技の出どころは画面の中央下。そこから的(画面の中央)へまっすぐ伸びる
	Fx.script(s, [[sec, s.queue_free]])
	return s

# at(s の中の位置)から r 以内を壊す。宇宙では、光るだけで何も壊れない
const HIT := 1.5   # 技の威力の倍率
func _hit(s: Stage, at: Vector3, r: float, dmg: float) -> void:
	s.force.press(at, r)
	for up: float in [0.0, s.tall] if s.tall > 0 else [0.0]: if g.monsters.hit_near(at + at.normalized() * up, r, dmg * HIT, s.cast, s.crush, s.fell, s.force._from) > 0: return   # 高く浮く相手には、床で届かなければ、その高さで

func _smite(s: Stage, at: Vector3, r: float, save := true, dmg := 70.0) -> void:
	if not s.p: return
	var w := s.position + s.basis * at; r = minf(r * BIG * AREA, REACH)
	m._break(s.p, s.force.targets(w, r), save, w, r, s.burn if s.burn >= 0 else {FIRE: .9, THUNDER: .5}.get(m._tint, .25), s.force)   # 火の技はよく燃え、雷も火を呼ぶ
	s.force.chip(w, r); s.force.scatter(g.fauna, w, r * 4); _hit(s, w, r, dmg * s.k)

# 大地をえぐる。遺構のそばと空中では何も起きない
func _crater(s: Stage, r: float) -> void:
	if not s.p or s.p != g.near: return
	r = minf(minf(r * BIG * AREA, s.dist * .8), PIT)   # 術者の足もとまではえぐらない
	var up := s.position.normalized()
	if absf(s.position.length() - s.p.R - s.p.ground(up)) > 4 or s.p.ruin_near(s.position, r * 3): return
	s.force.dig(s.position, r, r * .28)
	g.progress.save_soon()

# 穴を開けない技が、地面に残す浅い跡 (見た目だけ)。壊す物が無い野原でも残る
func _mark(s: Stage, r: float, mark: Scars.Mark) -> void:
	if not s.p or absf(s.position.length() - s.p.R - s.p.ground(s.position.normalized())) > 4 or s.p.ruin_near(s.position, Planet.HALL + 15): return
	s.force.wreck(s.position, minf(r * BIG * AREA, REACH), mark); g.progress.save_soon()

# 薙いだり貫いたりする技が、通り道 a から b (s の中の点) に残す浅い溝。half と depth は m
func _rend(s: Stage, a: Vector3, b: Vector3, half: float, depth: float, hot := false) -> void:
	if not s.p or s.p != g.near or absf(s.position.length() - s.p.R - s.p.ground(s.position.normalized())) > 4: return
	var me := s.to_local(g.cam.global_position); me.y = 0; var fit := minf(Geometry3D.get_closest_point_to_segment(me, a, b).distance_to(me) * BIG / 2.2 / half, 1)   # 術者の足もとまではえぐらない。近ければ、細く浅くなる (2.2 は、盛り上がるふちの外)
	if fit * half < 3: return
	s.force.rend(s.position + s.basis * a, s.position + s.basis * b, half * fit, depth * fit, hot)
	g.progress.save_soon()

# 技を放つ合図。陣も光も出さず、足もとの土が舞うだけ
func _launch(s: Stage) -> void:
	if s.p and g.on_foot(): m._dust(s.p, s.position + s.basis * _floor(s, s.grip()), Color(.42, .38, .33), 16, 4, .8)

# s の中の点を、その真下(真上)の地面へ
func _floor(s: Stage, at: Vector3) -> Vector3:
	if not s.p: return at
	var d := (s.position + s.basis * at).normalized()
	var to := _bed(s.p, d * (s.position.length() + 2), 6) if s.force.shut else s.force.floor_at(d)
	return s.basis.inverse() * (to - s.position)
# 星の座標の at から、真下の床。far より下なら、そこまで
static func _bed(p: Planet, at: Vector3, far: float) -> Vector3: var up := at.normalized(); return up * maxf(at.length() - p.rocks.reach(at, -up, far), p.R + p.open_ground(up))

func _normal(s: Stage) -> Vector3: return (s.basis.inverse() * s.p.normal_at(s.position.normalized())).normalized() if s.p else Vector3.UP
func _shake(v: float) -> void: g.shake = maxf(g.shake, minf(v * .5, .9))   # 揺れは控えめに。大きく長く揺れると目が疲れる
static func _disk(r: float) -> Vector3: return Vector3(0, 0, sqrt(randf()) * r).rotated(Vector3.UP, randf() * TAU)

# --- 技の音 --- 舞台の時計で鳴らすので、見た目と同じ速さで進む。cues は [秒, 音の名前, 舞台の中の位置, 強さ, 高さ, 遠くなら遅れて届くか]
func _say(s: Stage, cues: Array) -> void:
	for c in cues: Fx.script(s, [[c[0], func():
		var pitch: float = (c[4] if c.size() > 4 else 1.0) * randf_range(.96, 1.04)
		g.sound.spells.hit(c[1], s.position + s.basis * c[2] if s.p else s.to_global(c[2]), s.p, c[3], pitch, c.size() > 5 and c[5])]])

# 降る剣の「ドドドド」。42 本は 0.04 秒おきに刺さり、すべて鳴らすと団子になるので、続く二〜四本からいちばん近い一本を選び、切っ先が地に触れる瞬間に鳴らす
const TOUCH := .43   # 落ちはじめてから切っ先が触れるまで (落ちきるのは .45)
func _volley(s: Stage, tips: Array) -> void:
	var me := s.to_local(g.cam.global_position); var cues := []; var i := 0; var last := -9; var end := tips.size() - 1
	while i < end - 2:
		var group := range(i, mini(i + randi_range(2, 4), end - 2)).filter(func(j): return j > last + 1); i += maxi(group.size(), 1)
		if group.is_empty(): continue
		last = group.reduce(func(a, b): return a if tips[a].distance_to(me) < tips[b].distance_to(me) else b); i = maxi(i, last + 1)
		cues.append([.3 + last * .03 + TOUCH, "stab", tips[last], randf_range(.8, 1.25), randf_range(.88, 1.14)])
	cues.append([.3 + end * .03 + TOUCH, "last_stab", tips[end], 1.35]); _say(s, cues)

# --- 技の振り付け ---
# 空断ち: 遠くまで空間ごと断ち切る。光らない黒い裂け目が走り、閉じるとき、縁が欠け落ちてすべてが砕ける
func sever() -> void:
	var s := _stage(5.0); s.burn = 0; var k := s.k; var half := clampf(s.dist / BIG * .6, 14, 70) * minf(k, 2); var tilt: float = randf_range(.12, .3) * [-1, 1].pick_random()
	var quad: Mesh = Fx._keep("quad", func(): return QuadMesh.new())
	var way := (s.to_local(g.cam.position) - Vector3.UP * half * .12).normalized()
	var long := half if s.cap == INF else minf(half, 29 / BIG)   # 石室の中では、両端が壁に切られない長さに見せる。当たりは変えない
	var high := long * (.36 if s.cap == INF else .55); var c := Vector3.UP * half * .14
	var r := Fx.part(s, quad, "rift", Color(.03, .03, .04), {"aspect": long / high * 2, "dark": 1.0})
	r.basis = Basis.looking_at(-way, Vector3.UP if absf(way.y) < .95 else Vector3.RIGHT) * Basis(Vector3.BACK, tilt) * Basis.from_scale(Vector3(long * 2, high, 1)); r.position = c
	if s.cap < INF: r.position = Vector3.UP * 8 / BIG - way * 9 / BIG   # 石室の中では番人の奥に開く。手前だと、番人の顔を隠す
	var axis := r.basis.x.normalized()
	Fx.put(r, "fade", 0.0); _shake(.2); _launch(s)
	_say(s, [[0, "cast", s.grip(), .35], [.45, "rift", r.position, .7], [2.1, "shatter", c, 1.0, 1.0, true]])
	Fx.flow(r, func(q):
		Fx.put(r, "fade", minf(q * 8, 1)); Fx.put(r, "wide", .5 * (smoothstep(0, .3, q) - smoothstep(.82, 1, q))), 1.7, .45).tween_callback(r.queue_free)
	Fx.script(s, [[.5, func(): _shake(.5)],
		[1.6, func():
			var n := int(half / 7)
			for i in range(-n, n + 1):
				var at := axis * i * 7.0
				if i % 3 == 0: Shape.spray(s, c + at, Color(.1, .1, .13), 14, half * .25, 1.3)   # 欠け落ちる、黒いかけら
				_smite(s, Vector3(at.x, 0, at.z), 9 * k, false)
			var flat := Vector3(axis.x, 0, axis.z) * half * .8; _rend(s, -flat, flat, 2.4 * k, 1.8 * k)
			if s.p: m._dust(s.p, s.position, Color(.4, .36, .32), 90, half * BIG * .5, 2.4)
			_shake(1.6 * k); g.progress.save_soon()]])

# 大地を引きはがし、宙で巨大な岩塊に固める。岩塊はそのまま消える。光は出さない
func boulder() -> void:
	var s := _stage(7.0); s.burn = 0; s.crush = true; var k := s.k; var r := minf(clampf(s.dist / BIG * .16, 3, 4.0 * k), s.cap / 3.2); var c := Vector3.UP * r * 2.0   # 岩塊が空ごと画面に収まる大きさと高さ
	_launch(s); _say(s, [[0, "cast", s.grip(), .35], [.05, "gather", c, .8], [4.0, "crush", c, 1.0]])
	var chunk: Mesh = Fx._keep("chunk", func(): return Flora.rock(Color(.33, .3, .27), 3))
	var core := MeshInstance3D.new(); core.mesh = Fx._keep("asteroid", Magic._asteroid); core.material_override = Fx._keep("rubble", func(): return Shape.shader("rubble")); core.position = c; core.scale = Vector3.ONE * .01; s.add_child(core)
	var fly := func(from: Vector3, to: Vector3, size: float, sec: float, wait: float, arc: float) -> void:   # 岩くれが回りながら飛ぶ
		var n := MeshInstance3D.new(); n.mesh = chunk; n.material_override = core.material_override; n.visible = false; s.add_child(n); var spin := Vector3(randf() - .5, randf() - .5, randf() - .5).normalized(); var turn := randf_range(2, 6)
		Fx.flow(n, func(q): n.visible = true; n.transform = Transform3D(Basis(spin, q * turn).scaled(Vector3.ONE * size), from.lerp(to, q) + Vector3.UP * arc * sin(q * PI)), sec, wait).tween_callback(n.queue_free)
	for i in 150:   # 地面のあちこちから、岩と土が次々にはがれて集まる
		var from := _floor(s, _disk(r * 6)); var wait := randf() * 2.7
		fly.call(from, c + _disk(r * .5), randf_range(.1, .3) * r, randf_range(.7, 1.1), wait, r * randf_range(.2, .8))
		if s.p and i % 12 == 0: Fx.script(s, [[wait + .01, func(): m._dust(s.p, s.position + s.basis * from, Color(.36, .32, .27), 22, 9, 1.2)]])
	Fx.flow(s, func(q): core.scale = Vector3.ONE * r * maxf(smoothstep(.1, 1, q), .01); core.rotation = Vector3(q * .9, q * 1.6, 0); g.shake = maxf(g.shake, q * .3), 3.4)
	if s.p:
		var things := s.force.targets(s.position, minf(26 * k * BIG * AREA, REACH))
		Fx.script(s, [[.7, func(): _lift(s, things, c)]])
	Fx.script(s, [[4.0, func():   # 岩塊は砕けず、そのまま縮んで消える。かけらも降らず、はがされた所が浅くくぼむだけ
		_smite(s, Vector3.ZERO, 28 * k); _mark(s, 28 * k, Scars.Mark.HOLLOW)
		Fx.flow(core, func(q): core.scale = Vector3.ONE * r * (1 - q) * (1 - q), .7).tween_callback(core.queue_free)]])

# 黒陽: 光を呑む黒い太陽が、あたりを吸い上げてから爆ぜる
const ORB := .75             # 玉の大きさの倍率。吸い上げと爆発の届く範囲には掛けない
const SUN := 2800.0          # 爆発の威力。合計が、二番目に強い断裂より2割以上大きい (断裂は、裂け目の傾きで、山の巨体に重なって当たる数が変わる。いちばん多い時と比べる)。技の威力は tests/power.gd が比べる
func black_sun() -> void:
	var s := _stage(6.0); s.crush = true; s.fell = true; var k := s.k; var r := minf(minf(5.0 * k, maxf(s.dist / BIG * .3, 8)), s.cap / 2.5); var draw := r * 5; var c := Vector3.UP * r * 1.3; r *= ORB   # 地面すれすれに浮かぶ。水平線の上に見える。玉を小さくしても、浮かぶ高さは変えない (下げると、まわりの円盤を上から見る形になる)
	var room := s.cap < INF; var dim := .45 if room else 1.0; var lit := lerpf(.06, 1, Settings.flash) * dim; var wide := 3.5 if room else 6.0   # 石室の中では、光を部屋に収まる大きさと明るさにする。外と同じだと、部屋ごと白い光に入る
	var blast := c * .5
	if room and not s.p._in_hall(s.position).is_empty():   # 黒い太陽は番人のすぐ奥に浮かべ、玉とふちが天井にも壁にも触れない大きさにする。手前だと番人を丸ごと隠す
		var back := 16.0; var off := func(b: float) -> float: return s.p._in_hall(s.position - s.basis.z.normalized() * b)[2]
		while back > 0 and off.call(back) > 22: back -= 1
		var d: float = off.call(back); var wide_r := minf(r * BIG, 10 * ORB); var fits := func(q: float) -> bool: return range(13).all(func(i): return Crypt.FLOOR + 1 + q + q * sin(i * PI / 12) < Crypt.roof(d + q * cos(i * PI / 12)) - .3) and d + q < Crypt.APO - .5
		while wide_r > 2 and not fits.call(wide_r * 1.14): wide_r -= .25
		r = wide_r / BIG; c = (Vector3.UP * (Crypt.FLOOR + 1 + wide_r * 1.14 - s.p._in_hall(s.position)[1].y) + Vector3.FORWARD * back) / BIG; blast = c
	_launch(s); _say(s, [[0, "cast", s.grip(), .35], [.02, "pull", c, .8], [2.25, "collapse", blast, 1.1, 1.0, true]])
	var hole := MeshInstance3D.new(); hole.mesh = Fx._keep("ball", func(): return Shape.ball(1, 2, 64))
	hole.material_override = Shape.shader("pitch"); hole.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; hole.position = c; s.add_child(hole)
	var rim := Fx.orb(s, c, DUSK, 1.0); var glow := Fx.halo(s, c, DUSK, r * 3.2)
	var disk := MeshInstance3D.new(); disk.mesh = Fx._keep("plate", func(): var q := PlaneMesh.new(); q.size = Vector2.ONE; return q)
	disk.material_override = Shape.shader("disk"); disk.cast_shadow = hole.cast_shadow; disk.position = c; s.add_child(disk)
	Fx.put(rim, "fade", lit); Fx.put(disk, "fade", lit); Fx.put(glow, "col", Fx.tone(DUSK) * lit)
	for i in 3: Fx.script(s, [[i * .55 + .01, func(): Fx.motes(s, c, DUSK, 90, -draw, 1.1, 0, .35 * k)]])
	Fx.flow(s, func(q):
		var f := smoothstep(0, .3, q); var at := s.grip().lerp(c, f)   # 黒い太陽は手元から的へ飛んでいく
		for n in [hole, rim, disk, glow]: n.position = at
		var size := r * (1 - pow(1 - minf(q * 2.2, 1), 3)) * (1.0 if q < .9 else maxf((1 - q) * 10, .02)) * lerpf(.08, 1, f)
		hole.scale = Vector3.ONE * size; rim.scale = Vector3.ONE * size * 1.14; disk.basis = Basis(Vector3(1, 0, .3).normalized(), .38) * Basis(Vector3.UP, q * 5) * Basis.from_scale(Vector3.ONE * size * wide)
		glow.scale = Vector3.ONE * maxf(size, .01) * wide; g.shake = maxf(g.shake, q * .25), 2.2)
	if s.p:
		var things := s.force.targets(s.position, minf(26 * k * BIG * AREA, REACH))
		Fx.script(s, [[.7, func(): _lift(s, things, c)]])
	Fx.script(s, [[2.25, func():
		for n in [hole, rim, disk, glow]: n.queue_free()
		Fx.burst(s, blast, DUSK, 6.0 if room else 26 * k, 2.0, dim); Fx.burst(s, blast, Color(1, .75, .5), 3.5 if room else 14 * k, 1.1, dim); Magic._ring(s, Vector3.UP, DUSK * lit, 14.0 if room else 70 * k, 1.4)
		_shake(2.2 * k)
		_smite(s, Vector3.ZERO, 28 * k, true, SUN); _crater(s, 26 * k)]])

# 壊れたものが渦を巻いて吸い上げられる
func _lift(s: Stage, things: Array, c: Vector3) -> void:
	for i in things.size():
		var f: Fragile = things[i]
		if s.p.scars.has(f.id): continue
		s.p.set_broken(f, true)
		if i >= 28: continue
		var n := MeshInstance3D.new(); n.mesh = s.p.stumps.upper(f); s.add_child(n)
		var at := s.transform.affine_inverse() * f.at; var spin := Vector3(randf(), randf(), randf()).normalized(); var turn := randf_range(3, 7)
		Fx.flow(n, func(q):
			var out: Vector3 = (at.origin - Vector3(0, at.origin.y, 0)).rotated(Vector3.UP, q * q * 4) * (1 - q * q)
			var to := out + Vector3.UP * lerpf(at.origin.y, c.y, q * q)
			n.transform = Transform3D(Basis(spin, q * q * turn) * at.basis * maxf(1 - q * q * .97, .03), s.transform.affine_inverse() * s.force.outside(s.transform * to)), randf_range(.9, 1.4)).tween_callback(n.queue_free)

# 蒼穹貫光: 手もとの一点から、遠くへ行くほど広がる太い光条を放つ。通り道のものをなぎ払い、的の先まで貫く
func lance() -> void:
	var s := _stage(3.6); var k := s.k
	var from := s.to_local(g.cam.global_position + g.cam.global_basis * Vector3(1.5, -.9, -2.6)) if g.on_foot() else s.grip()   # 歩いているときは、腰の高さの右わきから放つ。正面からだと、自分には光の玉にしか見えない
	var dir := (Vector3.UP * 1.2 - from).normalized()
	var near := from.length(); var far := near + 45; var r := clampf(near * .09, 2.0, 4.0)   # 的の先まで届く。手もとの一点から、先へ行くほど放射状に広がる。太さは先端の値で、的までの距離に合わせる
	_launch(s); _say(s, [[.5, "laser", from, .42], [.8, "burst", Vector3.ZERO, .8], [1.15, "crumble", dir * far * .9 + from, .6]])
	var b := Fx.beam(s, AZURE)
	for n in b: n.visible = false; Fx.put(n, "solid", 1.0)
	var hits: Array = range(int(maxf(near * .4, 4)), int(far), 6).map(func(d): return from + dir * d)   # 光条が地面に近いところだけ壊す。足もとは壊さない
	var burn := func(pts: Array) -> void:
		for at in pts: _smite(s, Vector3(at.x, 0, at.z), 2.4 * k, false)
	Fx.script(s, [[.5, func():
			for n in b: n.visible = true
			Fx.light(s, from, AZURE, 40, 5, 1.4); _shake(1.2)
			Fx.flow(s, func(q): Fx.span(b, from, from + dir * far * maxf(q, .02), r), .3)],   # 手前から奥へ伸びる
		[.3, func():
			_smite(s, Vector3.ZERO, 3.2 * k, false); burn.call(hits.filter(func(at): return at.distance_to(from) <= near))
			if s.p: m._dust(s.p, s.position, Color(.3, .3, .34), 60, 8 * BIG, 1.6)],
		[.35, func():
			burn.call(hits.filter(func(at): return at.distance_to(from) > near)); _shake(1.0)
			if not hits.is_empty(): _rend(s, Vector3(hits[0].x, 0, hits[0].z), Vector3(hits[-1].x, 0, hits[-1].z), 1.8 * k, 1.1 * k, true)],
		[.7, func():   # 細って消える
			g.progress.save_soon()
			Fx.flow(s, func(q): Fx.span(b, from, from + dir * far, r * (1 - q)), .3).tween_callback(func():
				for n in b: n.queue_free())]])

# 万剣降臨: 身の丈をはるかに超える鋼の剣が次々に降って突き立つ。土も石も舞わず、細い刺し跡だけを残して、剣は地に沈んで消える
func blades() -> void:
	var s := _stage(5.0); s.burn = 0; var k := s.k; var z := minf(k, maxf(s.dist / BIG / 55, 1)); var r := minf(22.0 * z, s.dist / BIG * .45); var long := minf(minf(15.0 * z, s.dist / BIG * .4), s.cap * .6)   # 剣の大きさと散る広さは、的までの距離に収める。自分のそばには降らせない
	_launch(s); _say(s, [[0, "cast", s.grip(), .35], [2.9, "crumble", Vector3.ZERO, .5, .85]])
	var tips := []; var swords := []; var back := s.grip() * Vector3(1, 0, 1); back = back.normalized() if back.length() > .1 else Vector3.BACK
	for i in 42:
		var a := i * 2.4; var at := _floor(s, Vector3(cos(a), 0, sin(a)) * r * sqrt((i + .5) / 42.0))   # 渦に並べると、円の中にむらなく散る
		var b := MeshInstance3D.new(); b.mesh = Fx.sword(); b.visible = false; s.add_child(b); swords.append(b); tips.append(at)
		var from := at + (back * randf_range(.6, 1.6) + Vector3(randf() - .5, 0, randf() - .5) * .5 + Vector3.UP * 3).normalized() * long * 4   # 術者の側の空から、斜めに降る
		if from.y > s.cap: from = at + (from - at) * (s.cap / from.y)   # 石室の中では、屋根の下から
		var way := Fx.toward(at - from).rotated(( at - from).normalized(), randf() * TAU).scaled_local(Vector3.ONE * long)
		Fx.flow(b, func(q): b.visible = true; b.transform = Transform3D(way, from.lerp(at - way.y * .72, q * q)), .45, .3 + i * .03).tween_callback(func():   # 刃の三割ほどが地に埋まる
			_shake(.6); if s.p: _hit(s, s.position, r * BIG, 4 * k))
	_volley(s, tips)
	Fx.script(s, [[2.9, func():
		var ash := Shape.shader("steel")   # 剣は柄頭から塵芥になって崩れ、風に散って消える。残るのは刺し跡だけ
		for b: MeshInstance3D in swords:
			b.material_override = ash
			for j in 2: Shape.spray(s, b.position + b.basis.y * (.2 + .3 * j), Color(.42, .43, .45), 10, long * .3, 1.4, Vector3.UP)
		Fx.flow(s, func(q): ash.set_shader_parameter("gone", q), 1.1).tween_callback(func(): for b in swords: b.queue_free())
		_smite(s, Vector3.ZERO, r); _mark(s, r, Scars.Mark.STABS); if s.p: _hit(s, s.position, r * BIG, 100 * k)]])

# 片刃の刃を、進む向き way へ立てる。along は根もとから切っ先への向き。刃先 (greatblade の +X) が先頭になり、峰は後ろ、平らな面は進む向きと平行になる
static func leading(along: Vector3, way: Vector3) -> Basis:
	var y := along.normalized(); var x := way.slide(y).normalized(); return Basis(x, y, x.cross(y))

# 天断大刃: 身の丈をはるかに超える反りのある片刃の大刃で、目の前を横一文字に、重くゆっくり薙ぐ。続けて放つと、左からと右からを返し合う
var _back := false   # 次は右から
func sweep(back := _back) -> void:
	_back = not back; var to := -1.0 if back else 1.0
	var s := _stage(3.6); s.burn = 0; var k := s.k; var from := s.to_local(g.cam.position); var eye := from.y; from.y = 3
	var way := (-from).normalized() if Vector2(from.x, from.z).length() > 1 else Vector3.FORWARD; way.y = 0; way = way.normalized()
	# 柄もとは術者の斜め上、薙いでいく側。刃はそこから的の足もとへ下り、目の前を横切って、的を通り、反対の端へ抜ける。目の高さで刃を立てて薙ぐと、薄い線にしか見えない
	var hilt := from + way.cross(Vector3.UP) * to * maxf(Vector2(from.x, from.z).length(), 24.0) * .35
	var aim := Vector3(-hilt.x, 0, -hilt.z); var r := aim.length() * 1.12; aim = aim.normalized(); hilt.y = minf(eye + r * .75, s.cap)
	var turned := func(q: float) -> Vector3: return aim.rotated(Vector3.UP, to * lerpf(.8, -.45, q * q * (3 - 2 * q)))
	var blade := MeshInstance3D.new(); blade.mesh = Fx.greatblade(); blade.visible = false; blade.add_to_group("blade"); s.add_child(blade)   # 柄は付けない。手元で振ると柄が画面をふさぐ
	var drop := Vector3.DOWN * (hilt.y - 1.5); var long := Vector2(r, drop.y).length()
	Fx.flow(blade, func(q):   # 重く振り抜く。当たりの進みと同じ速さで。現れぎわと消えぎわは短く伸び縮みする
		var flat: Vector3 = turned.call(q); var grow := minf(minf(q, 1 - q) * 8, 1)
		blade.visible = true; blade.transform = Transform3D(leading(flat * r + drop, flat.cross(Vector3.UP) * to).scaled_local(Vector3(r, long * grow, r)), hilt), 1.7)
	_launch(s); _shake(1.4)
	var graze := func(q: float) -> Vector3: return Vector3(hilt.x, 0, hilt.z) + turned.call(q) * r * .9   # その時の切っ先
	g.sound.spells.hit("swing", Vector3.UP, blade, .9, randf_range(.96, 1.04))   # 風切りは切っ先に乗せ、振る向きに左右へ動かす
	_say(s, [[.51, "burst", graze.call(.25), .5, 1.1], [.85, "burst", graze.call(.5), .9, .9], [1.19, "burst", graze.call(.75), .6], [1.36, "crumble", graze.call(.875), .6]])
	var steps := []
	for i in 9:
		steps.append([.17, func():
			var dir: Vector3 = turned.call(i / 8.0); var at := Vector3(hilt.x, 0, hilt.z) + dir * r * .9
			if s.p and i % 2 == 0: m._dust(s.p, s.position + s.basis * _floor(s, at), Color(.4, .36, .32), 20, 10 * k, 1.2)
			_smite(s, at, 9 * k, false); _smite(s, Vector3(hilt.x, 0, hilt.z) + dir * r * .55, 7 * k, false)])
	steps.append([.01, func(): var ends := [0.0, 1.0].map(func(q): return Vector3(hilt.x, 0, hilt.z) + turned.call(q) * r * .9); _rend(s, ends[0], ends[1], 2.2 * k, 1.3 * k)])   # 切っ先の通った所
	steps.append([.35, blade.queue_free]); steps.append([.01, g.progress.save])
	Fx.script(s, steps)

# 千樹縛鎖: 大地から巨木の根が噴き上がり、一帯の敵を絡め取って締め上げる
func roots() -> void:
	var s := _stage(5.5); var k := s.k; var z := minf(k, maxf(s.dist / BIG / 50, 1)); var r := minf(24.0 * z, maxf(s.dist / BIG * .6, 6)); var high := r * 1.4; var thick := r / 24   # 根の広がりは的までの距離に収める。自分の頭上まで覆わない
	_launch(s); _say(s, [[0, "cast", s.grip(), .35], [.3, "heave", Vector3.ZERO, .9], [4.2, "burst", Vector3.ZERO, 1.0, .8]] + range(1, 7).map(func(i): return [.3 + i * .6, "squeeze", _disk(r * .6), .55 + i * .05, 1.06 - i * .03]))
	for j in 10:
		var a0 := j * TAU / 10 + randf() * .4; var r0 := randf_range(.3, .85) * r; var turn := randf_range(3.0, 5.5) * (1 if j % 2 == 0 else -1); var top := randf_range(.6, 1) * high; var pts := PackedVector3Array()
		for i in 41: var q := i / 40.0; var a := a0 + q * turn; pts.append(Vector3(cos(a), 0, sin(a)) * r0 * (1 - q * .8) * (1 + .12 * sin(q * 17 + j)) + Vector3.UP * top * (q - .04))   # うねりながら的へ巻きつく。根元は地中から
		var rb := Fx.root(s, pts, randf_range(.9, 1.4) * thick, .12 * thick)
		Fx.flow(rb, func(q): Fx.put(rb, "k", minf(q * 3.5, 1.2)); Fx.put(rb, "fade", 1 - smoothstep(.8, 1, q)), 4.5, j * .07).tween_callback(rb.queue_free)
	if s.p: m._dust(s.p, s.position, Color(.3, .26, .2), 80, r * BIG, 2.0)
	var steps := [[.3, func():
		_shake(1.6); _smite(s, Vector3.ZERO, r); _mark(s, r, Scars.Mark.ROOTS)
		for f in g.monsters.list: if s.p and f.pos.distance_to(s.position) < r * BIG + f.big(): f.held = 5.0]]
	for i in 6: steps.append([.6, func(): _shake(.5); if s.p: _hit(s, s.position, r * BIG, 45 * k)])   # 締め上げる
	steps.append([.3, func(): _shake(1.8); if s.p: m._dust(s.p, s.position, Color(.3, .26, .2), 120, r * BIG * 1.5, 2.0); _hit(s, s.position, r * BIG, 120 * k)])   # 締め切る。光は出さず、土だけが舞う
	steps.append([.2, g.progress.save])
	Fx.script(s, steps)

