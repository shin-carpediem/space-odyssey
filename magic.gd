class_name Magic
# 魔法。呪文の追加は _init() の spells に1行と、効果の関数を1つ。見栄えのする大技は arcana.gd。
const SCHOOLS := ["破壊", "復活", "時間", "空間", "生命", "魔法陣", "斬撃", "放出", "体術", "秘術"]
const LUCK := .3            # 会心(桁外れの威力と映像)の確率
const POWER := 2.0           # ふだんの倍率。範囲も見た目もこの倍
const ULTRA := 5.0           # 会心の倍率
const MP := 100.0
const REGEN := 6.0           # 1秒あたり
const STOP_SECONDS := 10.0
const AWAKE_SECONDS := 20.0   # 解放が続く秒数
const REWIND_SECONDS := 8.0

class Spell:
	var school: int
	var name: String         # 内部の呼び名。画面には出さない(出すのは note)
	var cost: float
	var note: String
	var run: Callable        # 失敗したら理由を返す。成功なら ""。攻撃の魔法は、狙いが定まったら放つ関数を返す
	var col: Color           # 会心の映像の色
	func _init(s: int, n: String, c: float, about: String, f: Callable, tint := Color.WHITE) -> void: school = s; name = n; cost = c; note = about; run = f; col = tint

class Moment:                # 逆行で戻る先
	var time: float
	var mode: Game.Mode
	var near: Planet
	var at: Transform3D      # near から見た姿勢
	var hull: float

var g: Game
var spells: Array[Spell]
var current: Spell
var mp := MP
var luck := LUCK
var power := POWER           # いま放つ魔法の倍率
var arcana: Arcana
var frozen := 0.0            # 時間停止の残り秒
var surge := 0.0             # 解放のゲージ 0〜1。敵に当てるとたまる
var awake := 0.0             # 解放の残り秒。その間は、どの技も会心の威力で、魔力がすぐ戻り、足も速い
var echo := 0.0              # 残影の残り秒。その間、放った技を残影が2度くり返す
var _aura := 0.0
var _swing := 0.0; var _hits := 0   # 光の刃の間合いと、何振り目か
var _past: Array[Moment] = []
var _now := 0.0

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
		Spell.new(0, "真空烈断", 5, "巨大な風の刃が、行く手の木や岩をまとめて断つ", _blade, Arcana.JADE),
		Spell.new(0, "紅蓮爆裂", 15, "狙った場所を吹き飛ばす。建物も海賊も", _blast, Arcana.FIRE),
		Spell.new(0, "巨星隕墜", 40, "天を覆う隕石が街ごとえぐり、巨大なクレーターを残す", _meteor, Arcana.FIRE),
		Spell.new(0, "星核粉砕", 100, "宇宙から狙った惑星を砕く", _shatter),
		Spell.new(1, "万象再生", 20, "周囲の木・建物・大地を元に戻す", _regrow),
		Spell.new(1, "星辰再誕", 80, "砕けた惑星をよみがえらせる", _rebirth),
		Spell.new(2, "時空凍結", 40, "自分以外のすべてを%d秒止める" % STOP_SECONDS, _stop_time),
		Spell.new(2, "因果逆行", 25, "%d秒前の場所と体力に戻る" % REWIND_SECONDS, _rewind),
		Spell.new(2, "時空断層", 45, "時の流れを裂く。裂け目の内側だけ時が千倍の速さで過ぎ、何もかも風化する", a.call(arcana.rift), Arcana.MOON),
		Spell.new(3, "瞬間転移", 10, "視線の先へ跳ぶ", _blink),
		Spell.new(3, "次元開門", 30, "徒歩なら船へ、船なら狙った惑星へ", _gate),
		Spell.new(3, "残影三重", 35, "15秒のあいだ、放った技を残影が2度くり返す", _echo),
		Spell.new(3, "天翔浮遊", 15, "20秒間、視線の向きに飛ぶ", _levitate),
		Spell.new(4, "完全治癒", 30, "船体・スーツを全快する", _heal),
		Spell.new(4, "幻獣召喚", 25, "その土地の生き物を友として呼ぶ", _summon),
		Spell.new(4, "千樹縛鎖", 40, "光る巨木の根が噴き上がり、敵を絡め取って締め上げる", a.call(arcana.roots), Arcana.JADE),
		Spell.new(5, "流星光槍降臨", 35, "空の陣から光の槍が降りそそぐ", a.call(arcana.rain), Arcana.GOLD),
		Spell.new(5, "煉獄焦天炎柱", 25, "足元の陣から炎が天を衝く", a.call(arcana.pillar), Arcana.FIRE),
		Spell.new(5, "三重万鈞轟雷", 30, "三重の陣から雷が落ち続ける", a.call(arcana.thunder), Arcana.THUNDER),
		Spell.new(6, "蒼月一閃", 10, "飛ぶ斬撃が行く手を断つ", a.call(arcana.crescent), Arcana.MOON),
		Spell.new(6, "千華繚乱", 25, "無数の斬光が花と散る", a.call(arcana.bloom), Arcana.PETAL),
		Spell.new(6, "次元断裂", 45, "遠くまで空間ごと断ち切る", a.call(arcana.sever), Arcana.VOID),
		Spell.new(7, "蒼穹極光砲撃", 35, "溜めた光で一直線に撃ち抜く", a.call(arcana.cannon), Arcana.AZURE),
		Spell.new(7, "翠光連弾驟雨", 20, "弧を描く光弾を撃ち込む", a.call(arcana.barrage), Arcana.JADE),
		Spell.new(7, "暗黒太陽崩壊", 60, "黒い太陽が吸い上げ、爆ぜる", a.call(arcana.black_sun), Arcana.DUSK),
		Spell.new(8, "剛力鉄拳", 0, "魔力いらずの拳。衝撃だけで正面を砕く", a.call(arcana.fist), Arcana.GOLD),
		Spell.new(8, "岩牙隆起", 20, "踏み込みで大地が裂け、岩の牙が突き上げる", a.call(arcana.fangs), Arcana.GOLD),
		Spell.new(9, "火竜咆哮", 25, "膨らみながら飛ぶ火球の群れを吐く", a.call(arcana.breath), Arcana.FIRE),
		Spell.new(9, "大蛇水牢", 30, "水の大蛇が巻きつき、弾ける", a.call(arcana.serpent), Arcana.AZURE),
		Spell.new(9, "幽冥封域斬獄", 55, "闇の帳で一帯を閉ざし、中の敵を縛って斬り続ける", a.call(arcana.ward), Arcana.VOID),
		Spell.new(5, "万雷天墜", 45, "天から巨大な雷の柱が落ちる", a.call(arcana.judgment), Arcana.THUNDER),
		Spell.new(7, "灼天落日", 60, "頭上に育てた火の太陽を投げ落とす", a.call(arcana.sunfall), Arcana.FIRE),
		Spell.new(8, "天崩地裂", 35, "衝撃の輪が幾重にも広がり、一帯が陥没する", a.call(arcana.cataclysm), Arcana.GOLD),
		Spell.new(9, "氷獄絶界", 45, "氷の牙が一面に突き上げ、敵を凍りつかせる", a.call(arcana.glacier), Arcana.MOON),
		Spell.new(9, "暴嵐竜巻", 40, "天まで届く竜巻が呑み、巻き上げる", a.call(arcana.tornado), Arcana.JADE),
		Spell.new(6, "天断大刃", 40, "光の大刃で、見渡すかぎりを横一文字に薙ぐ", a.call(arcana.sweep), Arcana.MOON),
		Spell.new(8, "瞬影連撃", 20, "狙った敵の懐へ踏み込み、目にも止まらぬ連撃", arcana.flurry, Arcana.GOLD),
		Spell.new(6, "万剣降臨", 45, "天に並んだ光の剣が降り注いで突き立ち、まとめて爆ぜる", a.call(arcana.blades), Arcana.THUNDER),
		Spell.new(8, "巨神鉄槌", 50, "天から光の鉄槌が落ち、一帯を叩き潰す", a.call(arcana.hammer), Arcana.GOLD)]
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
	var crit := awake > 0 or randf() < luck
	chain = mini(chain + 1, 4) if _chain_t > 0 and current != _last else 0   # 連携: 違う技を続けて放つほど、威力も規模も増す
	_last = current; _chain_t = 5.0
	if current.col != Color.WHITE: _tint = current.col; imbue = 12.0   # 放った技の力が、しばらく刃に宿る
	power = (ULTRA if crit else POWER) * (1 + .15 * chain)
	if g.heavens.rain > .5 and current.col in [Arcana.THUNDER, Arcana.AZURE]: power *= 1.3; g.hud.say("雨が、雷と水の技に力を与える", 2)
	if echo > 0: for i in 2: Fx.script(g.world, [[.35 * (i + 1), func(): if g.on_foot() or g.mode == Game.Mode.FLY: out.call()]])
	if not crit or awake > 0: out.call(); return   # 解放中は映像なしで撃ち続けられる
	var awe := func(): out.call(); g.hud.flash = 1.0; g.shake = maxf(g.shake, 3.0); g.hud.say("会心! 桁外れの威力", 3)   # 画面が白く飛び、大きく揺れる
	if Settings.movie: g.hud.finale.play(current, awe)
	else: awe.call()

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
	g.monsters.hit_near(at, 70, 120); g.shake = 2.5; g.hud.flash = .8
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
			g.shake = maxf(g.shake, .8)])
	steps.append([.35, func():
		if frozen <= 0: g.heavens.set_frozen(false)
		g.hud.flash = 1; g.shake = 3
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
		var box := BoxMesh.new(); box.size = Vector3(.012, .012, .8)
		_sword = Node3D.new(); g.cam.add_child(_sword)
		for w in [[1.0, Color.WHITE, .9], [2.6, Arcana.MOON, .35]]:
			var n := _glow(box, w[1], w[2]); n.scale = Vector3(w[0], w[0], 1); n.position.z = -.4; _sword.add_child(n)
	_sword.visible = g.mode == Game.Mode.WALK and not g.room and not g.hud.map_open
	var q := clampf(_swing / .26, 0, 1); var side: float = [0.0, 1.0, -1.0][_hits]   # 縦、右から、左から
	_sword.scale = Vector3(1, 1, 1 + g.progress.rank() * .08 + (.5 if awake > 0 else 0.0))
	_sword.position = Vector3(.66 - .72 * side * q, -.62 + .34 * q - _away * 1.4, -.85)   # ふだんは視界の隅に
	_sword.rotation = Vector3(1.2 - (2.45 * q if side == 0 else .95 * q), .12 - 1.7 * side * q, -.4 * side * q)
	for n in _sword.get_children(): n.material_override.albedo_color = Color(Arcana.GOLD if awake > 0 and n.scale.x > 2 else ((_tint if imbue > 0 else Arcana.MOON) if n.scale.x > 2 else Color.WHITE), n.material_override.albedo_color.a)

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
	_now += dt
	if frozen > 0:
		frozen = maxf(0, frozen - dt)
		if frozen == 0: g.heavens.set_frozen(false)
	else: mp = minf(MP, mp + REGEN * dt * (5.0 if awake > 0 else 1.0))
	echo = maxf(0, echo - dt); counter -= dt; _swing -= dt; _chain_t -= dt; imbue = maxf(0, imbue - dt)
	if _chain_t <= 0: chain = 0
	_away = move_toward(_away, 0.0 if _swing > -4 or awake > 0 or not g.monsters.list.is_empty() else 1.0, dt * 2.5)   # 敵がおらず、しばらく振らなければ刃を下ろす。景色をふさがない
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
	if g.mode in [Game.Mode.FLY, Game.Mode.WALK] and g.near and (_past.is_empty() or _now - _past[-1].time > .25):
		var m := Moment.new()
		m.time = _now; m.mode = g.mode; m.near = g.near; m.hull = g.hull
		m.at = Transform3D(g.ship.basis, g.ship.position - g.near.position) if g.mode == Game.Mode.FLY else Transform3D(Basis(), g.walker.pos - g.near.position)
		_past.append(m)
		while _now - _past[0].time > REWIND_SECONDS: _past.pop_front()

func forget() -> void: _past.clear()   # 星系が変わったとき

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
func _blade() -> Variant:
	if not g.near or not g.near.landable or g.alt > 400: return "地上の近くで使う魔法"
	var p := g.near
	return func():
		var k := power; var from := _eye(); var way := _aim(400); var to := from + way * 400; var up := from.normalized()
		var wave := Fx.slash(p, from, Basis.looking_at(way, up if absf(way.dot(up)) < .98 else g.walker.facing), 25 * k, Arcana.JADE, 1.1, 1.0)
		wave.create_tween().tween_property(wave, "position", to, .9).from(from + way * 20)
		g.monsters.hit_line(from, to, 12 * k, 150 * k)
		_break(p, _between(from, to, 12 * k).filter(func(f): return f.kind != Fragile.BUILDING))

func _blast() -> Variant:
	var foe := g.combat.pirate_ahead(_look(), 2500)
	if foe: return func():
		_streak(g.world, g.cam.position, foe.position)
		Fx.burst(g.world, foe.position, Arcana.FIRE, 90 * power)
		g.combat.strike(foe, 1000)
	const FAR := 750.0; const R := 27.0
	var at := _ground_ahead(FAR)
	if g.near and g.near.landable and g.alt < FAR:   # 木や公園は視線が抜けるので、手前にあればそこで破裂させる
		for f in _between(_eye(), _eye() + _look() * minf(FAR, _eye().distance_to(at)), 1.5):
			if at == Vector3.INF or f.pos().distance_to(_eye()) < at.distance_to(_eye()): at = f.pos()
	var beast := g.monsters.ahead(_eye(), _look(), FAR) if g.near else null
	if beast: at = beast.heart()
	if at == Vector3.INF: return "狙った先に何もない"
	var p := g.near
	return func():
		var k := power
		_streak(p, _eye(), at)
		Fx.burst(p, at, Arcana.FIRE, R * k, 1.4); _ring(p, at, Color(1, .7, .4), R * 2.5 * k, 1.0); _dust(p, at, Color(.35, .3, .26), 90, R * 2.4 * k, 2.0)
		g.shake = 1.2 * k
		_break(p, p.things_near(at, R * k).filter(func(f): return not p.scars.has(f.id)))
		g.fauna.scatter(at, R * 6 * k); g.monsters.hit_near(at, R * k, 140 * k)

func _meteor() -> Variant:
	if not g.near or not g.near.landable or g.alt > 3000: return "隕石を落とす大地が見えない"
	var p := g.near
	const RADIUS := 480.0
	const AWAY := 1300.0   # 真上には落とさない。自分が巻き込まれない奥へ
	var at := _ground_ahead(3000); var eye := _eye(); var up := eye.normalized()
	if at == Vector3.INF or (at - eye).slide(up).length() < AWAY:
		var ahead := _look().slide(up); var d := (eye + (ahead.normalized() if ahead.length() > .05 else -g.cam.basis.y.slide(up).normalized()) * AWAY).normalized()
		at = d * (p.R + p.ground(d))
	const FALL := 8.0   # 落ちてくるまでの秒数
	if p.ruin and at.distance_to(p.ruin.position) < RADIUS * 2.5: return "古代遺構の結界に阻まれた"
	return func():
		var k := 1.42 if power == POWER else 2.2
		up = at.normalized()
		var rock := MeshInstance3D.new()
		var big := 300.0 * k   # 天を覆う大きさ
		rock.mesh = Flora.rock(Color(.25, .16, .12), 9); rock.scale = Vector3.ONE * big
		var fire := Fx.orb(rock, Vector3.ZERO, Arcana.FIRE, .85); fire.scale = Vector3.ONE * 1.3   # 炎はふちだけ。岩肌が見えるように
		Fx.halo(rock, Vector3.ZERO, Arcana.FIRE, 1.6)
		p.add_child(rock)
		var start := at + up * 3200; var end := at + up * big * .5   # 真上から、ゆっくり
		rock.position = start
		var trail := Fx.beam(p, Arcana.FIRE)
		g.hud.say("隕石が来る! 離れろ!", 2)
		var t := p.create_tween()   # 惑星が消えれば一緒に止まる
		t.tween_method(func(q): rock.position = start.lerp(end, q); rock.rotation = Vector3(q * 1.2, q * .8, 0); Fx.span(trail, rock.position, rock.position + up * 1500, big * .8), 0.0, 1.0, FALL)
		t.tween_callback(func(): rock.queue_free(); trail[0].queue_free(); trail[1].queue_free(); _impact(p, at, RADIUS * k))

func _impact(p: Planet, at: Vector3, r: float) -> void:
	Fx.burst(p, at, Arcana.FIRE, r * .8, 1.6); _ring(p, at, Color(1, .7, .4), r * 3, 1.3)
	_dust(p, at, Color(.3, .25, .22), 140, r * 1.2, 3.0); _dust(p, at, Color(3, .9, .2), 60, r * 1.5, 1.5)
	g.shake = 2.0
	_break(p, p.things_near(at, r * 1.15).filter(func(f): return not p.scars.has(f.id)))
	p.dig(at, r, r * .3)   # 広さに見合う深さ
	g.fauna.scatter(at, r * 4); g.monsters.hit_near(at, r, 500)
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
	g.shake = 1.2
	g.hud.say("%sが、裂けていく……" % p.body.name, 3)
	var t := p.create_tween()
	t.tween_method(func(k): _fade(heat, k), 0.0, 1.0, 1.8).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	t.tween_callback(func(): _fall_apart(p))
	return ""

func _fall_apart(p: Planet) -> void:
	p.scars.mark(p.id(), true)
	var q := g.replace_planet(p)
	_flash(q, Vector3.ZERO, Color(1, .75, .5), q.R * 4, 2.2)
	_ring(q, Vector3.ZERO, Color(1, .6, .35), q.R * 6, 4.0)
	g.shake = 3.0
	g.hud.say("%sは砕け散った。生き物たちは時の狭間へ逃れ、再誕を待っている" % q.body.name, 8)
	q.create_tween().tween_method(q.debris.spread, 0.0, 1.0, 9.0).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUART)
	g.progress.save()

# 近いものほど派手に崩す。数が多いときは残りを静かに消す
func _break(p: Planet, things: Array, save := true) -> void:
	if things.is_empty(): return
	var me := g.walker.pos - p.position if g.on_foot() else g.ship.position - p.position
	for i in things.size():
		var f: Fragile = things[i]
		p.set_broken(f, true)
		if i >= 24: continue
		if f.kind == Fragile.ROCK:
			_dust(p, f.pos(), Color(.4, .38, .35), 16, 8, 1.0); continue
		var n := MeshInstance3D.new()
		n.mesh = f.mesh(); n.transform = f.xf
		p.add_child(n)
		var up := f.pos().normalized()
		var t := n.create_tween()
		if f.kind == Fragile.BUILDING:  # 土煙の中へ沈む
			_dust(p, f.pos(), Color(.5, .47, .43), 60, 14, 2.8, 7)
			t.tween_method(func(k): n.position = f.pos() - up * (f.top + 4) * k * k + Vector3(randf(), randf(), randf()) * .5, 0.0, 1.0, 1.6)
		else:  # 自分から離れる向きに倒れる
			var axis := up.cross((f.pos() - me).slide(up)).normalized()
			if axis == Vector3.ZERO: axis = f.xf.basis.x.normalized()
			t.tween_method(func(k): n.basis = Basis(axis, k * k * 1.5) * f.xf.basis, 0.0, 1.0, .9)
			t.tween_interval(1.2)
			t.tween_property(n, "scale", Vector3.ONE * .01, .5)
		t.tween_callback(n.queue_free)
	if save: g.progress.save()

# --- 復活 ---
func _regrow() -> String:
	if not g.near or not g.near.landable or g.alt > 300: return "地上の近くで使う魔法"
	var p := g.near
	const REACH := 250.0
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

# --- 時間 ---
func _stop_time() -> String:
	if frozen > 0: return "時はすでに止まっている"
	frozen = STOP_SECONDS
	g.heavens.set_frozen(true)
	return ""

func _rewind() -> String:
	var m: Moment
	for q in _past:
		if q.mode == g.mode and is_instance_valid(q.near) and (q.near == g.near or q.mode == Game.Mode.FLY): m = q; break
	if not m or _now - m.time < 1: return "戻れる過去がない"
	if m.mode == Game.Mode.FLY:
		g.ship.transform = Transform3D(m.at.basis, m.near.position + m.at.origin)
		g.ship.stop(); g.ship.cam_rot = g.ship.quaternion
	else:
		g.walker.place(m.near.position + m.at.origin, g.walker.facing)
		g.walker.soft = true
	g.hull = maxf(g.hull, m.hull)
	_past.clear()
	g.hud.flash = 1.0
	return ""

# --- 空間 ---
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

func _gate() -> String:
	if g.mode == Game.Mode.FLY:
		var p := _planet_ahead(func(q): return q.body.type != "hole")
		if not p: return "行き先の惑星が視線の先にない"
		var from := (g.ship.position - p.position)
		if from.length() < p.R * 1.8: return "もう着いている"
		g.ship.position = p.position + from.normalized() * p.R * 1.7
		g.ship.stop()
		g.hud.say("%sの前に出た" % p.body.name, 3)
	else:
		if g.walker.pos.distance_to(g.ship.position) < 14: return "船はすぐそこにある"
		if g.mode == Game.Mode.RIDE: g.dismount()
		var p := g.near
		var out := p.push_out(g.ship.position + g.ship.basis.x * 7 - p.position, 1).normalized()
		g.walker.place(p.position + out * (p.R + p.wade(out)), g.walker.facing)
	g.hud.flash = 1.0
	return ""

func _echo() -> String:
	if echo > 0: return "残影はすでに立っている"
	echo = 15.0; g.hud.flash = .4; g.hud.say("残影が立った。放つ技が三重になる", 3)
	return ""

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

# 手元から的へ走る光の筋。技が自分から放たれたとわかるように
func _streak(to: Node3D, eye: Vector3, at: Vector3, col := Arcana.FIRE) -> void:
	var from := eye + g.cam.basis * Vector3(1.5, -.55, -4.5)
	var r := Fx.ribbon(to, PackedVector3Array([from, from.lerp(at, .5), at]), maxf(from.distance_to(at) * .012, .4), col, .6)
	Fx.flow(r, func(q): Fx.put(r, "k", q * 1.6), .3).tween_callback(r.queue_free)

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
