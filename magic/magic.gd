class_name Magic
# 魔法。呪文の追加は _init() の spells に1行と、効果の関数を1つ。見栄えのする大技は arcana.gd。
const SCHOOLS := ["破壊", "生命", "時空", "光刃"]
const POWER := 5.0           # 技の倍率。範囲も見た目もこの倍
const BASE := 40.0            # いちばん軽い技の消費。これより重い技は、その比だけ大きい
const AWAKE := 1.5           # 解放中は、さらにこの倍
const MP := 100.0
const REGEN := 6.0           # 1秒あたり
const AWAKE_SECONDS := 20.0   # 解放が続く秒数

class Spell:
	var school: int
	var name: String         # 内部の呼び名。画面には出さない(出すのは note)
	var cost: float
	var note: String
	var run: Callable        # 失敗したら理由を返す。成功なら ""。攻撃の魔法は、狙いが定まったら放つ関数を返す
	var col: Color           # 技の力の色
	func _init(s: int, n: String, c: float, about: String, f: Callable, tint := Color.WHITE) -> void: school = s; name = n; cost = c; note = about; run = f; col = tint

var g: Game
var spells: Array[Spell]
var current: Spell
var mp := MP
var power := POWER           # いま放つ魔法の倍率
var arcana: Arcana
var surge := 0.0             # 解放のゲージ 0〜1。敵に当てるとたまる
var awake := 0.0             # 解放の残り秒。その間は、どの技も威力が増し、魔力がすぐ戻り、足も速い

var _aura := 0.0
var _swing := 0.0; var _hits := 0   # 光の刃の間合いと、何振り目か

var _sword: Node3D; var _away := 0.0
var imbue := 0.0; var _tint := Arcana.MOON   # 技の力が刃に宿っている残り秒と、その色
var chain := 0; var _chain_t := 0.0; var _last: Spell   # 連携の段、切れるまでの秒、直前の技
var counter := 0.0           # 見切りの直後の残り秒。その間の一振りは、三倍の重さの反撃になる
var _jump := false           # 前のコマで跳ぶボタンを押していたか
var _dive := 0.0             # 落下斬りで落ちた距離 (+1)。0 は落ちていない
func _init(game: Game) -> void:
	g = game; arcana = Arcana.new(g, self)
	var a := func(f: Callable) -> Callable: return func(): return f
	spells = [
		Spell.new(0, "巨星隕墜", 40, "天を覆う隕石が街ごとえぐり、巨大なクレーターを残す", _meteor, Arcana.FIRE),
		Spell.new(0, "紅蓮流星群", 40, "燃える星を次々に撃ち出し、最後の一つが大地をえぐる", a.call(arcana.shower), Arcana.FIRE),
		Spell.new(0, "暗黒太陽崩壊", 60, "黒い太陽が吸い上げ、爆ぜる", a.call(arcana.black_sun), Arcana.DUSK),
		Spell.new(0, "灼天落日", 60, "頭上に育てた火の太陽を投げ落とす", a.call(arcana.sunfall), Arcana.FIRE),
		Spell.new(0, "天河瀑流", 70, "光の滝が手前から奥へ押し寄せ、行く手を洗い流す", a.call(arcana.cascade), Arcana.AZURE),
		Spell.new(0, "星核粉砕", 100, "宇宙から狙った惑星を砕く", _shatter),
		Spell.new(1, "万象再生", 40, "周囲の木・建物・大地を元に戻す", _regrow),
		Spell.new(1, "星辰再誕", 80, "砕けた惑星をよみがえらせる", _rebirth),
		Spell.new(1, "完全治癒", 40, "船体・スーツを全快する", _heal),
		Spell.new(1, "幻獣召喚", 40, "その土地の生き物を友として呼ぶ", _summon),
		Spell.new(1, "千樹縛鎖", 40, "光る巨木の根が噴き上がり、敵を絡め取って締め上げる", a.call(arcana.roots), Arcana.JADE),
		Spell.new(2, "時空断層", 45, "時の流れを裂く。裂け目の内側だけ時が千倍の速さで過ぎ、何もかも風化する", a.call(arcana.rift), Arcana.MOON),
		Spell.new(2, "瞬間転移", 40, "視線の先へ跳ぶ", _blink),
		Spell.new(2, "天翔浮遊", 40, "20秒間、視線の向きに飛ぶ", _levitate),
		Spell.new(3, "天断大刃", 40, "光の大刃で、見渡すかぎりを横一文字に薙ぐ", a.call(arcana.sweep), Arcana.MOON),
		Spell.new(3, "万雷天墜", 45, "巨大な雷を撃ち放ち、遠くの的を貫く", a.call(arcana.judgment), Arcana.THUNDER),
		Spell.new(3, "次元断裂", 45, "遠くまで空間ごと断ち切る", a.call(arcana.sever), Arcana.VOID),
		Spell.new(3, "万剣降臨", 45, "光の剣を次々に撃ち出して突き立て、まとめて爆ぜさせる", a.call(arcana.blades), Arcana.THUNDER),
		Spell.new(3, "九天雷獄", 70, "九本の雷の柱が的を囲み、中心へ特大の一本が落ちる", a.call(arcana.cage), Arcana.THUNDER),
		Spell.new(3, "天地開闢", 100, "遠くの一点へ極太の光を撃ち続け、最後に白く爆ぜる", a.call(arcana.genesis), Arcana.MOON)]
	current = spells[0]

# 系統を選ぶ。選んでいる系統をもう一度選ぶと次の呪文へ
func choose(school: int, step := 1) -> void:
	var own := spells.filter(func(s): return s.school == school)
	current = own[posmod(own.find(current) + step, own.size())]

func cast() -> void:
	if not g.mode in [Game.Mode.FLY, Game.Mode.WALK, Game.Mode.RIDE]:
		_fizzle("ここでは魔法を使えない"); return
	if mp < current.cost: _fizzle("魔力が足りない (%d 必要)" % current.cost); return
	var out: Variant = current.run.call()
	if out is String and out != "": _fizzle(out); return
	mp -= current.cost
	if not out is Callable: return
	chain = mini(chain + 1, 4) if _chain_t > 0 and current != _last else 0   # 連携: 違う技を続けて放つほど、威力も規模も増す
	_last = current; _chain_t = 5.0
	if current.col != Color.WHITE: _tint = current.col; imbue = 12.0   # 放った技の力が、しばらく刃に宿る
	power = POWER * maxf(current.cost / BASE, 1) * (AWAKE if awake > 0 else 1.0) * (1 + .15 * chain)   # 消費が重い技ほど、規模も威力も大きい
	if g.heavens.rain > .5 and current.col in [Arcana.THUNDER, Arcana.AZURE]: power *= 1.3; g.hud.say("雨が、雷と水の技に力を与える", 2)
	out.call()

# 敵に与えた傷で、解放のゲージがたまる
func gain(dmg: float) -> void:
	if awake <= 0: surge = minf(1, surge + dmg / 900)

# 解放: たまった力を解き放つ。まわりの敵を吹き飛ばし、しばらく桁外れの力で戦える
func release() -> void:
	if not g.on_foot(): return
	if awake > 0: _finisher(); return
	if surge < 1: g.hud.say("解放の力がまだたまっていない (敵に技を当てるとたまる)", 2); return
	surge = 0; awake = AWAKE_SECONDS; mp = MP
	var p := g.near; var at := g.walker.pos - p.position
	Fx.motes(p, at, Arcana.GOLD, 120, 8, 1.6, 30, .08); Fx.light(p, at + at.normalized() * 3, Arcana.GOLD, 80, 8, 1.2); _ring(p, at, Arcana.GOLD, 90, 1.2)   # 足元の爆発は視界をふさぐので、輪と立ちのぼる粒で; _ring(p, at, Color.WHITE, 50, .8)
	g.monsters.hit_near(at, 70, 120); g.shake = 1.2; g.hud.flash = .8
	g.hud.say("解放! %d 秒のあいだ、すべての技が桁外れになる ・ もう一度押すと奥義" % AWAKE_SECONDS, 4)

# 奥義: 解放の残りをすべて注ぎ、色を失った世界ごと、見渡すかぎりの敵を斬り刻む
func _finisher() -> void:
	var p := g.near; var at := g.walker.pos - p.position; var up := at.normalized(); var k := .5 + awake / AWAKE_SECONDS   # 早く放つほど強い
	awake = 0; g.hud.say("奥義", 2.5); g.hud.flash = .6; g.heavens.set_frozen(true)
	var foes: Array = g.monsters.list.filter(func(f): return f.dying < 0 and f.pos.distance_to(at) < 320)
	var steps := []
	for i in 14:
		steps.append([.07, func():
			var live := foes.filter(func(f): return is_instance_valid(f) and f.dying < 0)
			var to: Vector3 = live.pick_random().heart() if not live.is_empty() else at + (_look().slide(up).normalized() * randf_range(20, 120)).rotated(up, randf_range(-1, 1)) + up * randf_range(3, 25)
			Fx.slash(p, to, Basis.from_euler(Vector3(randf_range(-1.3, 1.3), randf() * TAU, randf_range(-1.5, 1.5))), randf_range(25, 55), [Color.WHITE, Arcana.MOON, Arcana.GOLD].pick_random(), .5, .6)
			g.shake = maxf(g.shake, .4)])
	steps.append([.35, func():
		g.heavens.set_frozen(false)
		g.hud.flash = 1; g.shake = 1.5
		for i in 4: _ring(p, at + up * (1 + i), Arcana.GOLD if i % 2 == 0 else Color.WHITE, 120 + i * 70, 1.0 + i * .25)
		Fx.light(p, at + up * 20, Arcana.GOLD, 600, 12, 1.2)
		for f in foes: if is_instance_valid(f): Fx.burst(p, f.heart(), Arcana.GOLD, f.big() * 4, 1.0)
		g.monsters.hit_near(at, 320, 1500 * k * g.progress.blade())])
	Fx.script(p, steps)

# 光の刃: 魔力を使わない素振り。右・左と斬り、三振り目は斬撃が飛ぶ
func strike() -> void:
	_swing = .26; _hits = (_hits + 1) % 3
	var back := counter > 0; if back: counter = 0; _hits = 0; g.hud.say("反撃", 1.5); g.hud.flash = maxf(g.hud.flash, .2)
	var p := g.near; var from := _eye(); var way := _aim(70); var up := from.normalized(); var third := _hits == 0
	var b := Basis.looking_at(way, up if absf(way.dot(up)) < .98 else g.walker.facing) * Basis(Vector3.BACK, [PI / 2, -.5, .6][_hits])
	var far := 70.0 if third else 26.0; var k := (2.0 if awake > 0 else 1.0) * (1.5 if imbue > 0 else 1.0) * (3.0 if back else 1.0)   # 宿っている間は、大きく強い
	var wave := Fx.slash(p, from + way * 5, b, (8.0 if third else 5.5) * k, _tint if imbue > 0 else Arcana.MOON, .4 if third else .25, 1.0 if third else 0.0)
	if third: _swing = .45; wave.create_tween().tween_property(wave, "position", from + way * far, .4); g.shake = maxf(g.shake, .3)
	var n := g.monsters.hit_line(from, from + way * far, (4.0 if third else 2.5) * k, (70.0 if third else 30.0) * k * g.progress.blade())
	if back and n > 0 and Engine.time_scale == 1: Engine.time_scale = .1; g.get_tree().create_timer(.14, true, false, true).timeout.connect(func(): Engine.time_scale = 1); g.shake = maxf(g.shake, 1.2)   # 反撃が入った一瞬、時が止まる
	if third: _break(p, _between(from, from + way * far, 3 * k).filter(func(f): return f.kind != Fragile.BUILDING), false)

# 駆け抜け斬り: 回避の勢いのまま振ると、遠くまで一気に抜けて、通り道をまとめて斬る
func _rush() -> void:
	_swing = .5; _hits = 1
	var p := g.near; var from := _eye(); var way := g.walker.vel.normalized(); var k := (2.0 if awake > 0 else 1.0) * (1.5 if imbue > 0 else 1.0)
	g.walker.vel = way * 110; g.walker.dodging = .35
	var wave := Fx.slash(p, from + way * 4, Basis.looking_at(way, from.normalized()), 12 * k, _tint if imbue > 0 else Arcana.MOON, .5, 1.0)
	wave.create_tween().tween_property(wave, "position", from + way * 42, .3); g.shake = maxf(g.shake, .5)
	g.monsters.hit_line(from, from + way * 42, 7 * k, 130 * k * g.progress.blade())

# 斬り上げ: 振りながら跳ぶと、周りを斬り払って高く舞い上がる。そのまま振り続ければ落下斬りにつながる
func _rise() -> void:
	_swing = .9; _hits = 0
	var p := g.near; var at := g.walker.pos - p.position; var up := at.normalized(); var way := _aim(70).slide(up).normalized(); var k := (2.0 if awake > 0 else 1.0) * (1.5 if imbue > 0 else 1.0)
	g.walker.rise = 26; g.walker.grounded = false; g.walker.soft = true
	var wave := Fx.slash(p, at + up * 2 + way * 4, Basis.looking_at(way, up) * Basis(Vector3.BACK, PI / 2), 9 * k, _tint if imbue > 0 else Arcana.MOON, .5, 1.0)
	wave.create_tween().tween_property(wave, "position", at + up * 24 + way * 4, .4); _ring(p, at + up * .5, Arcana.MOON, 12 * k, .5); g.shake = maxf(g.shake, .5)
	g.monsters.hit_near(at, 12 * k, 60 * k * g.progress.blade())

# 手に構えた光の刃。振るたびに弧を描き、位が上がるほど長くなる
func _hold() -> void:
	if not _sword:
		_sword = Node3D.new(); g.cam.add_child(_sword)
		for w in [[1.0, Color.WHITE, .9], [2.6, Arcana.MOON, .35]]:
			var n := _glow(_katana(minf(w[0], 1.6)), w[1], w[2]); n.scale.x = w[0]; _sword.add_child(n)   # にじみは刀身の線に沿って太らせる。全体を拡大すると反りがずれて二本に見える
		# 鍔と柄は光らせない。刀だとひと目でわかるように
		var dark := StandardMaterial3D.new(); dark.albedo_color = Color(.07, .06, .1); dark.roughness = .6
		var gold := StandardMaterial3D.new(); gold.albedo_color = Color(.8, .62, .25); gold.metallic = .8; gold.roughness = .35
		var guard := MeshInstance3D.new(); var disc := CylinderMesh.new(); disc.top_radius = .034; disc.bottom_radius = .034; disc.height = .007; disc.radial_segments = 20
		guard.mesh = disc; guard.material_override = gold; guard.rotation.x = PI / 2; guard.position.z = .004
		var grip := MeshInstance3D.new(); var rod := BoxMesh.new(); rod.size = Vector3(.016, .026, .2)
		grip.mesh = rod; grip.material_override = dark; grip.position.z = .108
		_sword.get_child(0).add_child(guard); _sword.get_child(0).add_child(grip)
	_sword.visible = g.mode == Game.Mode.WALK and not g.room and not g.hud.map_open
	var q := clampf(_swing / .26, 0, 1); var side: float = [0.0, 1.0, -1.0][_hits]   # 縦、右から、左から
	_sword.scale = Vector3(1, 1, 1 + g.progress.rank() * .08 + (.5 if awake > 0 else 0.0))
	_sword.position = Vector3(.66 - .72 * side * q, -.62 + .34 * q - _away * 1.4, -.85)   # ふだんは視界の隅に
	_sword.rotation = Vector3(1.2 - (2.45 * q if side == 0 else .95 * q), .12 - 1.7 * side * q, -.4 * side * q)
	for n in _sword.get_children(): n.material_override.albedo_color = Color(Arcana.GOLD if awake > 0 and n.scale.x > 2 else ((_tint if imbue > 0 else Arcana.MOON) if n.scale.x > 2 else Color.WHITE), n.material_override.albedo_color.a)

# 刀身。棟がゆるく反り、切先で細くなる。断面は薄い菱形
static func _katana(wide := 1.0) -> ArrayMesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ring := func(i: int) -> Array:
		var t := i / 16.0; var y := .07 * t * t; var w := .017 * wide * minf(1, (1 - t) / .14)
		return [Vector3(0, y + w, -.8 * t), Vector3(-.004, y, -.8 * t), Vector3(0, y - w, -.8 * t), Vector3(.004, y, -.8 * t)]
	for i in 16:
		var p: Array = ring.call(i); var q: Array = ring.call(i + 1)
		for j in 4:
			for v in [p[j], q[j], q[(j + 1) % 4], p[j], q[(j + 1) % 4], p[(j + 1) % 4]]: st.add_vertex(v)
	return st.commit()

# 落下斬り: 高くから落ちるほど、広く強く地を割る
func _land() -> void:
	if g.mode != Game.Mode.WALK or not g.near: return
	var p := g.near; var at := g.walker.pos - p.position; var r := clampf(12 + _dive * .5, 14, 60); var k := 2.0 if awake > 0 else 1.0
	for i in 3: _ring(p, at + at.normalized() * (.5 + i), Arcana.MOON, r * (1 + i * .5), .6 + i * .2)
	Fx.burst(p, at, Arcana.MOON, r * .6, .7); _dust(p, at, Color(.4, .36, .32), 50, r * 1.3, 1.6); Fx.light(p, at + at.normalized() * 4, Arcana.MOON, r * 4, 8, .6)
	g.shake = maxf(g.shake, minf(.8 + _dive * .02, 2.6))
	g.monsters.hit_near(at, r, (60 + _dive * 2.5) * k * g.progress.blade())
	_break(p, p.things_near(at, r * .7).filter(func(f): return f.kind != Fragile.BUILDING and not p.scars.has(f.id)), false)

func _fizzle(why: String) -> void:
	g.hud.say(why, 2)

func tick(dt: float) -> void:
	mp = minf(MP, mp + REGEN * dt * (5.0 if awake > 0 else 1.0))
	counter -= dt; _swing -= dt; _chain_t -= dt; imbue = maxf(0, imbue - dt)
	if _chain_t <= 0: chain = 0
	_away = move_toward(_away, 0.0 if _swing > -.6 else 1.0, dt * 6)   # 刃は振っている間だけ見せる。ふだんは画面に出さない
	_hold()
	var armed: bool = g.on_foot() and not g.room and Controls.on("fire") and not g.hud.map_open and not g.hud.menu.visible   # 騎乗したままでも振れる
	var high: float = g.walker.pos.distance_to(g.near.position) - g.near.R - g.near.ground((g.walker.pos - g.near.position).normalized()) if g.near else 0.0
	var jump := Controls.on("jump")
	if armed and g.mode == Game.Mode.WALK and jump and not _jump and high < 2 and _dive == 0: _rise()
	_jump = jump
	if armed and _swing <= 0 and g.mode == Game.Mode.WALK and not g.walker.grounded and _dive == 0 and high > 7:
		_dive = 1; g.walker.vel = Vector3.ZERO   # 空中で振ると、刃を下に構えて真っすぐ落ちる
	if _dive > 0:
		g.walker.rise = minf(g.walker.rise, -70); g.walker.dodging = .2; _dive += dt * 70; _swing = .2   # 落ちるあいだは傷を受けない
		if g.walker.grounded or g.mode != Game.Mode.WALK: _land(); _dive = 0
	elif armed and g.mode == Game.Mode.WALK and g.walker.dodging > 0 and _swing < .3: _rush()
	elif armed and _swing <= 0: strike()
	if awake > 0:
		awake = maxf(0, awake - dt); _aura -= dt
		if _aura < 0 and g.on_foot():   # 足元から立ちのぼる光
			_aura = .25; Fx.motes(g.near, g.walker.pos - g.near.position, Arcana.GOLD, 18, 6, .9, 9, .02)   # 小さな粒。視界をふさがない
	g.walker.boost = (1.7 if awake > 0 else 1.0) * (.45 if g.monsters.snare > 0 else 1.0)

# --- 狙い ---
func _look() -> Vector3: return -g.cam.basis.z
# 敵がいれば、そちらへ狙いが吸いつく
func _aim(far: float) -> Vector3:
	var f := g.monsters.ahead(_eye(), _look(), far) if g.near else null
	return (f.heart() - _eye()).normalized() if f else _look()
func _eye() -> Vector3: return g.cam.position - g.near.position   # 惑星ローカル

func _ground_ahead(far: float) -> Vector3:
	if not g.near or not g.near.landable or g.alt > far: return Vector3.INF
	return g.near.raycast(_eye(), _look(), far)

# a から b までの線から width 以内にある、まだ壊れていないもの
func _between(from: Vector3, to: Vector3, width: float) -> Array:
	return g.near.things_near(from.lerp(to, .5), from.distance_to(to) / 2 + 10).filter(func(f):
		if g.near.scars.has(f.id): return false
		var q := Geometry3D.get_closest_points_between_segments(from, to, f.pos(), f.pos() + f.xf.basis.y.normalized() * f.top)
		return q[0].distance_to(q[1]) < width + f.size)

# 視線の先の天体
func _planet_ahead(wanted: Callable) -> Planet:
	var best: Planet; var bs := 1.0
	for p in g.planets:
		if not wanted.call(p): continue
		var to := p.position - g.cam.position
		var off := _look().angle_to(to) / (asin(minf(1, p.R / maxf(to.length(), 1))) * 1.3 + .05)
		if off < bs: bs = off; best = p
	return best

# --- 破壊 ---
func _meteor() -> Variant:
	if not g.near or not g.near.landable or g.alt > 3000: return "隕石を落とす大地が見えない"
	var p := g.near
	const RADIUS := 480.0
	const AWAY := 1300.0   # 真上には落とさない。自分が巻き込まれない奥へ
	var at := _ground_ahead(3000); var eye := _eye(); var up := eye.normalized()
	if at == Vector3.INF or (at - eye).slide(up).length() < AWAY:
		var ahead := _look().slide(up); var d := (eye + (ahead.normalized() if ahead.length() > .05 else -g.cam.basis.y.slide(up).normalized()) * AWAY).normalized()
		at = d * (p.R + p.ground(d))
	const FALL := 8.0 / Fx.PACE   # 落ちてくるまでの秒数
	if p.ruin and at.distance_to(p.ruin.position) < RADIUS * 2.5: return "古代遺構の結界に阻まれた"
	return func():
		const k := 2.2
		up = at.normalized()
		var rock := MeshInstance3D.new()
		var big := 300.0 * k   # 天を覆う大きさ
		rock.mesh = Flora.rock(Color.BLACK, 9); rock.scale = Vector3.ONE * big
		rock.material_override = Shape.shader("meteor", {"fall": p.global_basis * -up})   # 黒く焼けた岩肌。炎の玉にはしない
		Fx.halo(rock, Vector3.ZERO, Color(1, .8, .55), 1.3)
		p.add_child(rock)
		var start := at + up * 3200; var end := at + up * big * .5   # 真上から、ゆっくり
		rock.position = start
		var trail := Fx.beam(p, Color(1, .82, .6))   # 尾は白熱した光の筋
		g.hud.say("隕石が来る! 離れろ!", 2)
		var zone := [up, RADIUS * k * 1.6]; p.falling.append(zone)   # 落ちる前から、あたりの生き物も乗り物も逃げだす
		var t := p.create_tween()   # 惑星が消えれば一緒に止まる
		t.tween_method(func(q): rock.position = start.lerp(end, q); rock.rotation = Vector3(q * 1.2, q * .8, 0); Fx.span(trail, rock.position, rock.position + up * 1500, big * .8), 0.0, 1.0, FALL)
		t.tween_callback(func(): p.falling.erase(zone); rock.queue_free(); trail[0].queue_free(); trail[1].queue_free(); _impact(p, at, RADIUS * k))

func _impact(p: Planet, at: Vector3, r: float) -> void:
	Fx.burst(p, at, Arcana.FIRE, r * .8, 1.6); _ring(p, at, Color(1, .7, .4), r * 3, 1.3)
	_dust(p, at, Color(.3, .25, .22), 140, r * 1.2, 3.0); _dust(p, at, Color(3, .9, .2), 60, r * 1.5, 1.5)
	g.shake = 1.0
	_break(p, p.things_near(at, r * 1.15).filter(func(f): return not p.scars.has(f.id)), true, at, r * 1.15, 1.0)
	p.dig(at, r, r * .3)   # 広さに見合う深さ
	var top := at.normalized(); var side := top.cross(Vector3(.3, .8, .52)).normalized()
	for i in 16:   # えぐれた縁から外へ、火が燃え移っていく
		var d := (at + side.rotated(top, i * TAU / 16 + randf() * .3) * r * randf_range(1.02, 1.3)).normalized()
		if p.height(d) > p.sea: Fx.fire(p, d * (p.R + p.ground(d)), minf(r * randf_range(.012, .03), 40), randf_range(16, 28), randf() * 3)
	g.fauna.scatter(at, r * 4); g.monsters.hit_near(at, r, 500 * Arcana.HIT)
	if p == g.near and g.on_foot():
		g.settle_ship()
		if (g.walker.pos - p.position).distance_to(at) < r and g.damage(45, "自分の隕石に巻き込まれた"): return
	g.progress.save()

func _shatter() -> String:
	if g.mode != Game.Mode.FLY: return "宇宙船で宇宙に出てから唱える"
	var p := _planet_ahead(func(q): return not q.shattered)
	if not p: return "砕く惑星が視線の先にない"
	if p.body.type == "hole": return "銀河の中心は、魔法さえ飲み込む"
	var dist := g.ship.position.distance_to(p.position)
	if dist < p.R * 1.35: return "近すぎる。もっと宇宙へ離れて"
	if dist > p.R * 14: return "遠すぎる。もっと近づいて"
	var heat := _glow(Shape.ball(p.R * 1.03, p.R * 2.06, 64), Color(1, .3, .05), 0.0)
	p.add_child(heat)
	g.shake = .6
	g.hud.say("%sが、裂けていく……" % p.body.name, 3); arcana.flare(Arcana.FIRE)
	var t := p.create_tween()
	t.tween_method(func(k): _fade(heat, k), 0.0, 1.0, 1.8).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	t.tween_callback(func(): _fall_apart(p))
	return ""

func _fall_apart(p: Planet) -> void:
	p.scars.mark(p.id(), true)
	var q := g.replace_planet(p)
	_flash(q, Vector3.ZERO, Color(1, .75, .5), q.R * 4, 2.2)
	_ring(q, Vector3.ZERO, Color(1, .6, .35), q.R * 6, 4.0)
	g.shake = 1.5
	g.hud.say("%sは砕け散った。生き物たちは時の狭間へ逃れ、再誕を待っている" % q.body.name, 8)
	q.create_tween().tween_method(q.debris.spread, 0.0, 1.0, 9.0).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUART)
	g.progress.save()

# 近いものほど派手に壊す。数が多いときは残りを静かに消す。
# from(爆心)があれば、建物は塊に割れて吹き飛び、木は根こそぎ飛ぶか、爆心から外へなぎ倒される。なければ自分から離れる向きに倒れる。
# burn は火が出る割合。跡が燃え、煙が昇る
func _break(p: Planet, things: Array, save := true, from := Vector3.INF, reach := 1.0, burn := 0.0) -> void:
	if things.is_empty(): return
	var blast := from != Vector3.INF; var me := g.cam.position - p.position
	if not blast: from = me
	things.sort_custom(func(a, b): return a.pos().distance_squared_to(me) < b.pos().distance_squared_to(me))   # 目の前のものから手をかける
	for i in things.size():
		var f: Fragile = things[i]
		p.set_broken(f, true)
		if i >= 30: continue
		if f.kind == Fragile.ROCK:
			_dust(p, f.pos(), Color(.4, .38, .35), 16, 8, 1.0); continue
		var up := f.pos().normalized(); var far := clampf(f.pos().distance_to(from) / maxf(reach, 1), 0, 1)
		if i < 14 and randf() < burn:   # 建物の跡は大きく長く、木は小さく燃える
			if f.kind == Fragile.BUILDING:   # 瓦礫の山のあちこちから火の手が上がる (真ん中は瓦礫に埋もれて見えない)
				for j in 3:
					var off := up.cross(Vector3(.3, .8, .52)).normalized().rotated(up, randf() * TAU) * f.size * randf_range(.35, .8)
					Fx.fire(p, f.pos() + off + up * f.size * .2, clampf(f.size * randf_range(.2, .35), 2.0, 7.0), randf_range(14, 24), far * .3 + j * randf_range(.5, 1.5))
			else: Fx.fire(p, f.pos(), randf_range(1.2, 2.4), randf_range(8, 14), far * .3 + randf() * 1.5)
		if f.kind == Fragile.BUILDING:
			_dust(p, f.pos(), Color(.5, .47, .43), 60, 14, 2.8, 7)
			if i < 10: Shape.spray(p, f.pos() + up * f.top * .4, Color(.45, .42, .38), 40, 20 + f.top, 1.8, up)   # 砕けた壁のかけら
			for c in (_pieces(f.mesh()) if i < 10 else [[f.mesh(), Vector3.ZERO]]):   # 遠いものは割らずに丸ごと飛ばす
				_fling(p, c[0], f.xf * Transform3D(Basis(), c[1]), from, far, (f.xf.basis * c[1]).dot(up), randf() < .3)
		elif blast and far < .7: _fling(p, f.mesh(), f.xf, from, far, 0, false)
		else:
			var n := MeshInstance3D.new(); n.mesh = f.mesh(); n.transform = f.xf; p.add_child(n)
			var axis := up.cross((f.pos() - from).slide(up)).normalized()
			if axis == Vector3.ZERO: axis = f.xf.basis.x.normalized()
			var t := n.create_tween(); var lean := randf_range(1.35, 1.6)
			if blast: t.tween_interval(far * .3)   # 衝撃は爆心から外へ伝わる
			t.tween_method(func(k): n.basis = Basis(axis, k * k * lean) * f.xf.basis, 0.0, 1.0, randf_range(.7, 1.1))
			t.tween_method(func(k): n.basis = Basis(axis, lean - sin(k * PI) * .12) * f.xf.basis, 0.0, 1.0, .35)   # 地面で一度はねる
			t.tween_interval(.7)
			t.tween_property(n, "scale", Vector3.ONE * .01, .5)
			t.tween_callback(n.queue_free)
	if save: g.progress.save()

# 爆風で飛ばす。爆心から外へ、回りながら弧を描いて落ち、地面で消える。high は足もとからの高さ
func _fling(p: Planet, mesh: Mesh, xf: Transform3D, from: Vector3, far: float, high: float, puff: bool) -> void:
	var n := MeshInstance3D.new(); n.mesh = mesh; n.transform = xf; p.add_child(n)
	var at := xf.origin; var up := at.normalized(); var out := (at - from).slide(up)
	out = out.normalized() if out.length() > .5 else up.cross(Vector3(randf() - .5, randf() - .5, randf() - .5)).normalized()
	var push := lerpf(1.0, .4, far); var size := mesh.get_aabb().size.length() * xf.basis.get_scale().x
	var v := (out * randf_range(.5, 1.3) + up * randf_range(.5, 1.2) + up.cross(out) * randf_range(-.35, .35)) * push * (12 + size * .9)
	var spin := Vector3(randf() - .5, randf() - .5, randf() - .5).normalized(); var turn := randf_range(1.0, 3.5) * push
	const G := 26.0
	var rise := v.dot(up); var sec := (rise + sqrt(rise * rise + 2 * G * maxf(high, 0))) / G; var b := xf.basis
	var t := n.create_tween()
	t.tween_interval(far * .3 + .01)
	t.tween_method(func(s): n.position = at + v * s - up * G * s * s / 2; n.basis = Basis(spin, turn * s) * b, 0.0, sec, sec)
	if puff: t.tween_callback(func(): _dust(p, n.position, Color(.5, .47, .43), 14, 6, 1.4, 3))
	t.tween_property(n, "scale", Vector3.ONE * .01, .7)
	t.tween_callback(n.queue_free)

# メッシュを塊に割る。[[塊, 中心], …]。同じ形の建物は使い回す。
# 面の少ない箱形の建物は、中身の詰まった箱の塊(横2×高さ3×奥2)に置き換える。面をそのまま分けると薄い板になってしまう。
# 塔や丸屋根のように面の多い形は、三角形を重心のある区画ごとに分ける
static var _cut := {}
static func _pieces(mesh: Mesh) -> Array:
	if _cut.has(mesh): return _cut[mesh]
	var box := mesh.get_aabb(); var dims := Vector3(2, 3, 2); var cells := {}; var src := []; var tiers := [{}, {}, {}]; var total := 0
	for s in mesh.get_surface_count():
		var a := mesh.surface_get_arrays(s); src.append(a)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var idx = a[Mesh.ARRAY_INDEX]
		for t in range(0, idx.size() if idx else v.size(), 3):
			var tri := [idx[t], idx[t + 1], idx[t + 2]] if idx else [t, t + 1, t + 2]
			var c := ((v[tri[0]] + v[tri[1]] + v[tri[2]]) / 3 - box.position) / box.size.max(Vector3.ONE * .001)
			var cell := Vector3i((c * dims).clamp(Vector3.ZERO, dims - Vector3.ONE * .001))
			if not cells.has(cell): cells[cell] = {}
			if not cells[cell].has(s): cells[cell][s] = []
			cells[cell][s].append_array(tri); tiers[cell.y][s] = tiers[cell.y].get(s, 0) + 1; total += 1
	var out := []
	if total < 400:
		for x in 2: for y in 3: for z in 2:
			var b := BoxMesh.new(); b.size = box.size / dims * Vector3(randf_range(.8, .97), randf_range(.8, .97), randf_range(.8, .97))
			var best := 0   # その高さでいちばん多い面の材質を着せる (屋根は屋根の色に)
			for s in tiers[y]: if tiers[y][s] > tiers[y].get(best, 0): best = s
			b.material = mesh.surface_get_material(best)
			out.append([b, box.position + (Vector3(x, y, z) + Vector3.ONE * .5) / dims * box.size])
		_cut[mesh] = out
		return out
	for cell in cells:
		var mid := box.position + (Vector3(cell) + Vector3.ONE * .5) / dims * box.size; var piece := ArrayMesh.new(); var count := 0
		for s in cells[cell]:
			var a: Array = src[s]; var n: int = a[Mesh.ARRAY_VERTEX].size(); var made := []; made.resize(Mesh.ARRAY_MAX); count += cells[cell][s].size() / 3
			for k in Mesh.ARRAY_MAX:
				if a[k] == null or k == Mesh.ARRAY_INDEX: continue
				var step: int = a[k].size() / n; var col = a[k].duplicate(); col.resize(0)   # 接線などは1頂点に数個の値
				for i in cells[cell][s]: for q in step: col.append(a[k][i * step + q] - mid if k == Mesh.ARRAY_VERTEX else a[k][i * step + q])
				made[k] = col
			piece.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, made); piece.surface_set_material(piece.get_surface_count() - 1, mesh.surface_get_material(s))
		if count >= 8: out.append([piece, mid])   # 数枚の面だけの塊は、細い線にしか見えないので捨てる
	_cut[mesh] = out
	return out

# --- 再生 ---
func _regrow() -> String:
	if not g.near or not g.near.landable or g.alt > 300: return "地上の近くで使う魔法"
	var p := g.near
	const REACH := 1500.0   # 大技の壊す範囲に見合う広さ
	var at := _ground_ahead(80 + maxf(g.alt, 0))
	if at == Vector3.INF: at = _eye() + _look() * 40   # 視線が遠くへ抜けても、目の前を中心にする
	var back := p.things_near(at, REACH).filter(func(f): return p.scars.has(f.id))
	var filled := p.fill(at, REACH)
	if back.is_empty() and not filled: return "このあたりに壊れたものはない"
	for i in back.size():
		var f: Fragile = back[i]
		p.set_broken(f, false)
		if i >= 24: continue
		f.draw(false)
		var n := MeshInstance3D.new()
		n.mesh = f.mesh(); n.transform = f.xf.scaled_local(Vector3.ONE * .01)
		p.add_child(n)
		_dust(p, f.pos(), Color(.5, 2.2, 1.0), 14, 5, 1.2)
		var t := n.create_tween()
		t.tween_method(func(k): n.basis = f.xf.basis.scaled_local(Vector3.ONE * k), .01, 1.0, 1.1).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
		t.tween_callback(func():
			if not p.scars.has(f.id): f.draw(true)
			n.queue_free())
	if g.on_foot(): g.settle_ship()
	_ring(p, at, Color(.4, 1, .6), REACH, 1.4)
	g.hud.say("時を忘れた大地が、息を吹き返す", 3)
	g.progress.save()
	return ""

func _rebirth() -> String:
	if g.mode != Game.Mode.FLY: return "宇宙船から唱える"
	var p := _planet_ahead(func(q): return q.shattered)
	if not p: return "砕けた惑星が視線の先にない"
	if g.ship.position.distance_to(p.position) < p.R * 1.35: return "近すぎる。もっと離れて"
	g.hud.say("散った星のかけらが、呼び戻される……", 3)
	var t := p.create_tween()
	t.tween_method(p.debris.spread, 1.0, 0.0, 3.5).set_trans(Tween.TRANS_CUBIC)
	t.tween_callback(func():
		p.scars.mark(p.id(), false)
		var q := g.replace_planet(p)
		_flash(q, Vector3.ZERO, Color(.6, 1, .8), q.R * 2, 2.0)
		if g.ship.position.distance_to(q.position) < q.R * 1.1: g.ship.position = q.position + (g.ship.position - q.position).normalized() * q.R * 1.3
		g.hud.say("%sがよみがえった" % q.body.name, 5)
		g.progress.save())
	return ""

# --- 時空 ---
func _blink() -> String:
	if g.mode == Game.Mode.RIDE: return "生き物から降りて使う"
	if g.mode == Game.Mode.FLY:
		var d := 8000.0
		while d > 100 and not _clear_space(g.ship.position + _look() * d): d *= .7
		if d <= 100: return "行く手がふさがっている"
		g.ship.position += _look() * d
	else:
		var p := g.near
		var at := p.raycast(_eye(), _look(), 70)
		if at == Vector3.INF: at = _eye() + _look() * 70
		at = p.push_out(at, 1.2)
		var up := at.normalized()
		_dust(p, g.walker.pos - p.position, Color(1.2, .7, 3), 24, 6, .8)
		g.walker.pos = p.position + up * maxf(at.length(), p.R + p.wade(up))
		g.walker.vel = Vector3.ZERO; g.walker.rise = 0; g.walker.grounded = false; g.walker.soft = true
		_dust(p, at, Color(1.2, .7, 3), 24, 6, .8)
	g.hud.flash = .6
	return ""

func _clear_space(at: Vector3) -> bool:
	if g.star and at.distance_to(g.star.position) < 12000: return false
	for p in g.planets:
		if not p.shattered and at.distance_to(p.position) < p.R * (1.5 if p.body.type == "hole" else 1.0) + p.amp + 400: return false
	return true

func _levitate() -> String:
	if g.mode != Game.Mode.WALK: return "自分の足で立って使う"
	g.walker.floating = 20.0
	g.walker.rise = 6; g.walker.grounded = false
	g.hud.say("体が浮かぶ。W で視線の向きへ、Space で上昇", 4)
	return ""

# --- 生命 ---
func _heal() -> String:
	if g.hull >= g.progress.max_hull(): return "傷はない"
	g.hull = g.progress.max_hull(); g.hud.hurt = 0
	return ""

func _summon() -> String:
	if g.mode != Game.Mode.WALK: return "地上に立って使う"
	var up := (g.walker.pos - g.near.position).normalized()
	var c := g.fauna.summon(g.near, (up + g.walker.facing * 7 / g.near.R).normalized(), -g.walker.facing)
	if not c: return "ここに来られる生き物がいない"
	_dust(g.near, c.pos + up, Color(2.5, 2, .6), 40, 7, 1.2)
	g.hud.say("%sが呼びかけに応えた" % c.species.name, 3)
	return ""

# --- 光と煙 --- 位置は親のローカル座標
static func _glow(mesh: Mesh, col: Color, alpha: float) -> MeshInstance3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED; m.disable_fog = true
	m.albedo_color = Color(col, alpha)
	var n := MeshInstance3D.new()
	n.mesh = mesh; n.material_override = m
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return n

static func _fade(n: MeshInstance3D, a: float) -> void: n.material_override.albedo_color.a = a

static func _flash(to: Node3D, at: Vector3, col: Color, r: float, sec: float) -> void:
	_swell(to, _glow(Shape.ball(1, 2, 40), col, 1), at, Basis(), r, sec, maxf(Settings.flash, .15))

static func _ring(to: Node3D, at: Vector3, col: Color, r: float, sec: float) -> void:
	var o := TorusMesh.new(); o.inner_radius = .9; o.outer_radius = 1; o.rings = 64
	var up := at.normalized() if at.length() > 1 else Vector3(.2, 1, .1).normalized()
	_swell(to, _glow(o, col, 1), at, Basis(Quaternion(Vector3.UP, up)), r, sec)

static func _swell(to: Node3D, n: MeshInstance3D, at: Vector3, b: Basis, r: float, sec: float, bright := 1.0) -> void:
	to.add_child(n)
	n.position = at
	var t := n.create_tween()
	t.tween_method(func(k): n.basis = b.scaled(Vector3.ONE * r * k); _fade(n, pow(1 - k, 1.5) * bright), .02, 1.0, sec).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	t.tween_callback(n.queue_free)

static func _dust(to: Node3D, at: Vector3, col: Color, n: int, speed: float, sec: float, big := 1.0) -> void:
	Shape.spray(to, at, col, n, speed, sec, at.normalized(), big)
