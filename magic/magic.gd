class_name Magic
# 魔法。呪文の追加は _init() の spells に1行と、効果の関数を1つ。見栄えのする大技は arcana.gd。閉じた場所の中では、棚が inner に替わる (close.gd)
const SCHOOLS := ["破壊", "生命・時空", "光刃"]
const POWER := 5.0           # 技の倍率。範囲も見た目もこの倍

class Spell:
	var school: int
	var name: String         # 内部の呼び名。画面には出さない(出すのは note)
	var big: float           # 規模と威力の比。大技ほど大きい
	var note: String
	var run: Callable        # 失敗したら理由を返す。成功なら ""。攻撃の魔法は、狙いが定まったら放つ関数を返す
	var reach: Callable      # いま放てば力が届く所: [道すじの始まり, 終わり, そこからの隔たり] (星の座標)。大地に届かなければ []
	var col: Color           # 技の力の色
	func _init(s: int, n: String, size: float, about: String, f: Callable, far := Callable(), tint := Color.WHITE) -> void: school = s; name = n; big = size; note = about; run = f; reach = far; col = tint

var g: Game
var spells: Array[Spell]
var current: Spell
var casts := 0               # 唱えた回数
var power := POWER           # いま放つ魔法の倍率
var arcana: Arcana
var haven := Haven.new()     # 守りの円
var force: Force             # いま放つ技の、大地への出口


var imbue := 0.0; var _tint := Arcana.MOON   # 放った技の力が残っている秒と、その色。弱点の敵によく効く
var chain := 0; var _chain_t := 0.0; var _last: Spell   # 連携の段、切れるまでの秒、直前の技
var stale := false           # いま放った技は、続けて同じ技か
var close: Close; var inner: Array[Spell]; var nook: Nook   # 閉じた場所だけの技 / その一覧 / いまいる閉じた場所 (外なら null)
var outer: Spell             # 外で選んでいる技。中にいる間も覚えておく
var turn := 1.0              # 棚を替えてからの度合い 0〜1。画面の絵は、これに合わせて静かに入れかわる
func _init(game: Game) -> void:
	g = game; arcana = Arcana.new(g, self)
	var a := func(f: Callable) -> Callable: return func(): return f
	spells = [
		Spell.new(0, "巨星隕墜", 1, "天を覆う隕石が大地をえぐり、巨大なクレーターを残す", _meteor, _meteor_reach, Arcana.FIRE),
		Spell.new(0, "暗黒太陽崩壊", 1.5, "光を呑む黒い太陽が、あたりを吸い上げてから爆ぜる", a.call(arcana.black_sun), arcana.reach, Arcana.DUSK),
		Spell.new(0, "岩塊崩落", 1.5, "大地を引きはがして巨大な岩塊に固め、そのまま消し去る", a.call(arcana.boulder), arcana.reach, Arcana.DUSK),
		Spell.new(1, "万象再生", 1, "周囲の木と岩と、えぐれた大地を元に戻す", _regrow),
		Spell.new(1, "千樹縛鎖", 1, "巨木の根が地を割って噴き上がり、敵を絡め取って締め上げる", a.call(arcana.roots), arcana.reach, Arcana.JADE),
		Spell.new(1, "次元断裂", 1.125, "遠くまで空間ごと断ち切る", a.call(arcana.sever), arcana.reach, Arcana.VOID),
		Spell.new(2, "天断大刃", 1, "反りのある鋼の大刃で、目の前を横一文字に重く薙ぐ", a.call(arcana.sweep), arcana.reach, Arcana.MOON),
		Spell.new(2, "光矢奔流", 1.125, "青白い光の矢の群れが、両わきと頭の上から正面の奥へ飛ぶ", a.call(Volley.fire.bind(arcana)), arcana.reach, Arcana.AZURE),
		Spell.new(2, "万剣降臨", 1.125, "巨大な鋼の剣が雨のように降って突き立ち、塵芥になって消える", a.call(arcana.blades), arcana.reach, Arcana.THUNDER)]
	current = spells[0]; outer = current; close = Close.new(g, self)
	inner = [
		Spell.new(0, "こだま", 1, "床を打った震えが壁で返り、重なる所で敵の足もとを突き上げる", close.echo, Callable(), Arcana.FIRE),
		Spell.new(1, "水の糸", 1, "集めた水が柱を回り込み、継ぎ目に染みて凍り、内から割る", close.thread, Callable(), Arcana.JADE),
		Spell.new(2, "かけらの刃", 1, "足もとの石が三枚はがれ、低く速く走って切る", close.flakes, Callable(), Arcana.THUNDER)]

# いま選べる技。閉じた場所の中では、外の技は元に戻す技も含めてしまわれ、三つの技に替わる
func shelf() -> Array[Spell]: return spells if nook == null else inner
func settle() -> void:   # いる所に棚を合わせる。外で唱えはじめた技は、中へ入っても続く
	var was := shelf(); nook = Nook.at(g.near, _eye()) if g.on_foot() and is_instance_valid(g.near) and not hushed() else null
	if current in shelf(): return
	if nook: outer = current if was == spells else outer; current = inner[current.school]
	else: current = outer
	if shelf() != was: turn = 0.0

# 系統を選ぶ。選んでいる系統をもう一度選ぶと次の呪文へ
func choose(school: int, step := 1) -> void:
	var own := shelf().filter(func(s): return s.school == school)
	current = own[posmod(own.find(current) + step, own.size())]

const SPELL := 7.0          # 放ってから、隕石が当たって土くれが落ち着くまでの秒
var _spell_t := 0.0          # その残り。このあいだは、技に要る描き方の支度だけを急ぐ (Crash.rush)
# 並び順に、前後の技へ(系統をまたぐ)
func step(by: int) -> void: var all := shelf(); current = all[posmod(all.find(current) + by, all.size())]

func cast() -> void:
	if not g.mode in [Game.Mode.FLY, Game.Mode.WALK]:
		_fizzle("ここでは魔法を使えない"); return
	if hushed(): _unravel(); return
	settle()
	if nook: if close.ready(): casts += 1; _link(current); current.run.call(nook)
	if nook: return
	var out: Variant = current.run.call()
	if out is String and out != "": _fizzle(out); return
	if not out is Callable: casts += 1; return
	_spell_t = SPELL
	var spell := current; var me := _eye() if g.near else Vector3.ZERO
	var need := func() -> Array[City]: return _guarded(spell)
	if haven.hold(me, need, func(cities, waited): _release(spell, out, cities, waited)): _brace()

# 街の中では、どの技も使えない。始まっていた技は続く
func hushed() -> bool: return is_instance_valid(g.near) and (g.near.kept().any(func(c): return c.holds(_eye())) or g.near.works != null and g.near.works.town(_eye()))
var hush := 0.0              # 技の印がどれだけ鎮まって見えるか (0〜1)。画面の印とボタンが読む

# 街の中で技を使おうとしたとき: 手もとに集まりかけた光が、粒にほどけて消える
var _wisp: Node3D
func _unravel() -> void:
	if is_instance_valid(_wisp): return
	var big := .1; var col := Color(.62, .8, 1)
	_wisp = Node3D.new(); g.cam.add_child(_wisp); _wisp.position = Vector3(.55, -.5, -1.6)
	var t := _wisp.create_tween(); var core := Fx.halo(_wisp, Vector3.ZERO, col, big); var full := core.scale; core.scale = full * .01
	t.tween_property(core, "scale", full, .28).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	t.tween_property(core, "scale", full * .01, .16); t.parallel().tween_callback(func():
		for i in 9:
			var bit := Fx.halo(_wisp, Vector3.ZERO, col, big * randf_range(.12, .24)); var way := Vector3.UP.rotated(Vector3.BACK, i * TAU / 9 + randf() * .5) * randf_range(1.2, 3.0) * big + Vector3.UP * big
			var s := bit.create_tween().set_parallel(); var sec := randf_range(.5, .9)
			s.tween_property(bit, "position", way, sec).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC); s.tween_property(bit, "scale", bit.scale * .01, sec).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD))
	t.tween_interval(.9); t.tween_callback(_wisp.queue_free)

# 放つ前に円で囲むべき街
func _guarded(spell: Spell) -> Array[City]:
	var way: Array = spell.reach.call() if spell.reach else []
	if way.is_empty() or g.near.gloom_at(_eye()) > 0 and g.near.kept() == g.near.cities: return []   # 石室の中からは、外へ届かない
	return haven.around(g.near, _eye(), way[0], way[1], way[2])

# 円を待つあいだの構え: 閉じるのと同じ速さで、淡い光が手もとにともり、技になる
func _brace() -> void:
	var walk := g.on_foot(); var big := .22 if walk else 3.0; var sec: float = Haven.BEAT.run + Haven.BEAT.rise
	var glow := Fx.halo(g.cam, Vector3(.55, -.5, -1.6) if walk else Vector3(0, -2.5, -16), Color(.62, .8, 1), big); var full := glow.scale; glow.scale = full * .01
	var t := glow.create_tween(); t.tween_property(glow, "scale", full, sec).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD); t.tween_property(glow, "scale", full * .01, .12); t.tween_callback(glow.queue_free)

# 技を放つ。cities は、円に囲まれていて、この技の及ばない街
func _release(spell: Spell, out: Callable, cities: Array[City], waited: bool) -> void:
	if waited:   # 待つあいだに動いた狙いへ放つ
		var again: Variant = spell.run.call()
		if not again is Callable: _fizzle(again); return
		out = again
	casts += 1; _spell_t = SPELL
	if g.near and cities.is_empty() and g.near.gloom_at(_eye()) > 0: cities = g.near.kept()   # 石室からの技は円を張らないが、街はやはり避ける
	force = Force.new(g.near, cities, _eye() if g.near else Vector3.ZERO, haven.take); haven.keep(force)
	_link(spell)
	power = POWER * spell.big * (1 + .15 * chain)
	out.call()

func _link(spell: Spell) -> void:
	stale = _chain_t > 0 and spell == _last; chain = mini(chain + 1, 4) if _chain_t > 0 and spell != _last else 0   # 連携: 違う技を続けて放つほど、威力も規模も増す
	_last = spell; _chain_t = 5.0
	if spell.col != Color.WHITE: _tint = spell.col; imbue = 12.0   # 放った技の力が、しばらく残る

func _fizzle(why: String) -> void:
	g.hud.say(why, 2)

func tick(dt: float) -> void:
	settle(); turn = minf(turn + dt / .5, 1); close.tick(dt); _stock(dt)
	_spell_t -= dt; Crash.rush = _spell_t > 0 or not haven._queue.is_empty()
	_chain_t -= dt; imbue = maxf(0, imbue - dt)
	if _chain_t <= 0: chain = 0
	if not g.mode in [Game.Mode.FLY, Game.Mode.WALK]: haven.forget()   # 待つあいだに、技を使えない場面へ移った
	hush = move_toward(hush, 1.0 if hushed() else 0.0, dt * 2.5)
	haven.tick(dt, g.cam.position)

# 閉じた場所に近づいたら、中だけの技の描き方を支度しておく
var _look_out := 0.0
func _stock(dt: float) -> void:
	_look_out -= dt; if _look_out > 0 or not is_instance_valid(g.near) or not g.near.landable: return
	_look_out = 1.0; var me := _eye()
	if g.near.caves.any(func(c: Cave) -> bool: return c.mouth.distance_to(me) < Monsters.AFAR) or g.near.ruins.any(func(n: Node3D) -> bool: return n.position.distance_to(me) < Monsters.SOON): g.prewarm.also(Prewarm.steps(Close.kit)); _look_out = 60.0

# --- 狙い ---
func _look() -> Vector3: return -g.cam.basis.z
func _eye() -> Vector3: return g.cam.position - g.near.position   # 惑星ローカル

func _ground_ahead(far: float) -> Vector3:
	if not g.near or not g.near.landable or g.alt > far: return Vector3.INF
	return g.near.raycast(_eye(), _look(), far)

# --- 破壊 ---
const RADIUS := 480.0
const MIGHT := 200.0         # 敵に与える威力。ほかの技と同じように、倍率 (power) が掛かる
func _meteor_at() -> Vector3:
	const AWAY := 720.0   # 真上には落とさない。自分が巻き込まれない奥へ
	var p := g.near; var at := _ground_ahead(3000); var eye := _eye(); var up := eye.normalized()
	if at == Vector3.INF or (at - eye).slide(up).length() < AWAY:
		var ahead := _look().slide(up); var d := (eye + (ahead.normalized() if ahead.length() > .05 else -g.cam.basis.y.slide(up).normalized()) * AWAY).normalized()
		at = d * (p.R + p.ground(d))
	return at
func _meteor_reach() -> Array:
	if not g.near or not g.near.landable or g.alt > 3000: return []
	var at := _meteor_at(); return [at, at, RADIUS * 1.2 * 1.7 + 120]   # 盛り上がる縁 (Planet.dip) と、飛び散るものまで

func _meteor() -> Variant:
	if not g.near or not g.near.landable or g.alt > 3000: return "隕石を落とす大地が見えない"
	var p := g.near; var at := _meteor_at()
	if p.ruin_near(at, RADIUS * 2.5): return "古代遺構の結界に阻まれた"
	return func():
		const k := 1.2   # えぐれる範囲の大きさ
		var might := MIGHT * power; var by := casts   # 唱えた時の威力。連携の上乗せも入る。落ちるまでに別の技を放っても変わらない
		var up := at.normalized(); var mine := force; var hit := mine.floor_at(up); var lift := hit.length() - at.length()   # 守られた街の上なら、膜の上で砕ける
		var plan := meteor_plan(p, at, _eye().distance_to(at)); var big: float = plan[0]; var high := maxf(plan[1], lift + big * 2.45)
		var rock := MeshInstance3D.new(); rock.mesh = Fx._keep("asteroid", _asteroid); rock.basis = Fx.toward(up).scaled(Vector3.ONE * big); rock.visible = false
		rock.material_override = Shape.shader("meteor", {"fall": p.global_basis * -up})   # 黒く焼けた岩肌。炎の玉にはしない
		rock.add_to_group("meteor"); p.add_child(rock)
		var gate := Gate.make(p, at + up * high, up, big * _girth() / Gate.CORE, high, Color(1, .42, .12))
		var trail := Fx.beam(p, Color(1, .5, .2))   # 尾は熱の筋。陣の面から岩まで
		g.hud.say("隕石が来る! 離れろ!", 2)
		g.sound.spells.meteor(at + up * high, p, {"circle": 0.0, "push": METEOR.push, "fall": METEOR.clear, "hit": METEOR.hit})
		var zone := mine.warn(up, RADIUS * k * 1.6)   # 落ちる前から、あたりの生き物も乗り物も逃げだす
		var heat := OmniLight3D.new(); heat.light_color = Color(1, .55, .3); heat.omni_range = RADIUS * k * 1.3; heat.omni_attenuation = .7; heat.position = at + up * 80; heat.light_energy = 0; p.add_child(heat)   # 陣が焼け、岩が迫るほど、赤熱が大地を照らす
		var box: AABB = rock.mesh.get_aabb(); var from := high - box.position.y * big; var free := high - box.end.y * big; var end := lift + big * .5   # 岩の中心の高さ: 先端が陣に触れる所、抜けきる所、地面に当たる所
		var push := METEOR.clear - METEOR.push; var last := METEOR.hit - METEOR.clear; var v := (from - free) * .5 / push   # 抜けきったときの速さ。そこから途切れずに加速する
		var t := p.create_tween()   # 惑星が消えれば一緒に止まる
		t.tween_method(func(s: float):
			var open := smoothstep(0.0, METEOR.open, s); var q := clampf((s - METEOR.push) / push, 0, 1); var f := maxf(s - METEOR.clear, 0); var fell := clampf(f / last, 0, 1)
			var y := lerpf(from, free, q * 1.5 - q * q * .5) if f == 0 else free - v * f - (free - end - v * last) * fell * fell
			rock.visible = s > METEOR.push; rock.position = at + up * y; Fx.put(rock, "cut", (high - y) / big if f == 0 else 1e9)
			gate.show_at(open, smoothstep(METEOR.open * .6, METEOR.push + .4, s) * (1 - fell * .6), clampf(f / METEOR.fade, 0, 1), fell)
			heat.light_energy = (smoothstep(METEOR.open, METEOR.clear, s) * .5 + fell * fell * 1.7) * lerpf(.3, 1, Settings.flash)
			for b in trail: b.visible = fell > .05
			if fell > .05: Fx.span(trail, rock.position, at + up * high, big * .4 * minf(fell * 3, 1)), 0.0, METEOR.hit, METEOR.hit)
		t.tween_callback(func(): mine.calm(zone); rock.queue_free(); heat.queue_free(); trail[0].queue_free(); trail[1].queue_free(); Crash.make(p, hit, big, RADIUS * k); _impact(mine, at, RADIUS * k, might, by))
		var rest: float = METEOR.hit - METEOR.clear   # 当たったあとに、陣の残りがほどける
		t.tween_method(func(s: float): gate.show_at(1, 0, clampf(s / METEOR.fade, 0, 1), 0), rest, METEOR.fade, METEOR.fade - rest)
		t.tween_callback(gate.queue_free)

# 隕石の流れ。唱えてからの秒 (音もここを読む): 陣が開ききる、岩の先が出はじめる、岩が抜けきる、当たる。fade は抜けたあと陣がほどけきるまでの長さ
const METEOR := {"open": .6, "push": .7, "clear": 3.3, "hit": 4.3, "fade": 1.4}

# 岩の半径と、陣の高さ (当たる所から)。遠いほど大きく高くして、狙う所を見たまま、どちらも画面の上のほうに入るようにする。まわりの山にも陣が刺さらない
static func meteor_plan(p: Planet, at: Vector3, far: float) -> Array[float]:
	var big := clampf(far * .19, 135, 360); var up := at.normalized(); var b := Fx.toward(up); var r := big * _girth() / Gate.CORE; var top := 0.0
	for i in 12:
		var d := (at + b.x.rotated(up, i * TAU / 6) * r * (1.0 if i < 6 else .5)).normalized(); top = maxf(top, (d * (p.R + p.ground(d))).dot(up) - at.length())
	return [big, maxf(big * 2.45, top + big * .3)]

# 岩の太さ (半径 1 としたときの、軸からいちばん遠い所)
static func _girth() -> float:
	var b: AABB = Fx._keep("asteroid", _asteroid).get_aabb(); return maxf(maxf(b.end.x, -b.position.x), maxf(b.end.z, -b.position.z))

func _impact(force: Force, at: Vector3, r: float, might: float, by: int) -> void:
	var p := force.p
	var hit := force.floor_at(at.normalized()); _dust(p, hit, Color(.3, .25, .22), 140, r * 1.2, 3.0); _dust(p, hit, Color(1, .32, .06), 30, r * 1.5, 1.2, .4)   # 赤熱した小さなかけら
	g.shake = 1.0; g.sound.spells.hit("impact", hit, p, 2.4, 1.0, true); force.press(at, r * 1.15, at.normalized() * p.R * 1.5)
	_break(p, force.targets(at, r * 1.15), true, at, r * 1.15, 1.0, force)
	force.chip(at, r * 1.15); force.dig(at, r, r * .3)   # 広さに見合う深さ
	var top := at.normalized(); var side := top.cross(Vector3(.3, .8, .52)).normalized()
	for i in 16:   # えぐれた縁から外へ、火が燃え移っていく
		var d := (at + side.rotated(top, i * TAU / 16 + randf() * .3) * r * randf_range(1.02, 1.3)).normalized()
		if p.height(d) > p.sea: force.fire(force.floor_at(d), minf(r * randf_range(.012, .03), 40), randf_range(16, 28), randf() * 3)
	force.scatter(g.fauna, at, r * 4); g.monsters.hit_near(at, r, might * Arcana.HIT, by, true, false, force._from)   # 番人の殻も一段砕く重い技
	g.progress.save_soon(); force.rest()

# 近いものほど派手に壊す。数が多いときは残りを静かに消す。
# from(爆心)があれば、建物は塊に割れて吹き飛び、木は根こそぎ飛ぶか、爆心から外へなぎ倒される。なければ自分から離れる向きに倒れる。
# burn は火が出る割合。跡が燃え、煙が昇る
func _break(p: Planet, things: Array, save := true, from := Vector3.INF, reach := 1.0, burn := 0.0, force := Force.new(p)) -> void:
	if things.is_empty(): return
	var blast := from != Vector3.INF; var me := g.cam.position - p.position
	if blast: force.wreck(from, reach)
	else: from = me
	things = Planet.nearest(PackedFloat32Array(things.map(func(f): return f.pos().distance_to(me)))).map(func(i): return things[i])   # 目の前のものから手をかける
	var rest := things.slice(30)   # 遠いものは見た目を付けずに消すだけ。一コマに 60 個ずつ、数コマに分ける (一度に消すと画面が止まる)
	if not rest.is_empty():
		var later := p.create_tween()
		for i in range(0, rest.size(), 60):
			later.tween_callback(func(): for f in rest.slice(i, i + 60): p.set_broken(f, true))
			later.tween_interval(.02)
	for i in mini(things.size(), 30):
		var f: Fragile = things[i]; var up := f.pos().normalized(); var far := clampf(f.pos().distance_to(from) / maxf(reach, 1), 0, 1)
		p.set_broken(f, true)
		if f.kind == Fragile.ROCK:
			_dust(p, f.pos(), Color(.4, .38, .35), 16, 8, 1.0)
			if i < 12: _shatter(p, f, 1.0); _fling(force, p.stumps.upper(f), f.at, from, far, 0, true)   # 割れた下は残り、上は飛ぶ
			continue
		if i < 14 and randf() < burn:   # 建物の跡は大きく長く、木は小さく燃える
			if f.kind == Fragile.BUILDING:   # 瓦礫の山のあちこちから火の手が上がる (真ん中は瓦礫に埋もれて見えない)
				for j in 3:
					var off := up.cross(Vector3(.3, .8, .52)).normalized().rotated(up, randf() * TAU) * f.size * randf_range(.35, .8)
					force.fire(f.pos() + off + up * f.size * .2, clampf(f.size * randf_range(.2, .35), 2.0, 7.0), randf_range(14, 24), far * .3 + j * randf_range(.5, 1.5))
			else: force.fire(f.pos(), randf_range(1.2, 2.4), randf_range(8, 14), far * .3 + randf() * 1.5)
		if f.kind == Fragile.BUILDING:
			_dust(p, f.pos(), Color(.5, .47, .43), 60, 14, 2.8, 7)
			if i < 5: Shape.spray(p, f.pos() + up * f.top * .4, Color(.45, .42, .38), 40, 20 + f.top, 1.8, up)   # 砕けた壁のかけら
			for c in (_pieces(f.mesh()) if i < 5 else [[f.mesh(), Vector3.ZERO]]):   # 遠いものは割らずに丸ごと飛ばす
				_fling(force, c[0], f.xf * Transform3D(Basis(), c[1]), from, far, (f.xf.basis * c[1]).dot(up), randf() < .3)
			continue
		if i < 8: _shatter(p, f, .5)
		if blast and far < .7: _fling(force, f.mesh(), f.at, from, far, 0, false)   # 根もとは残る。飛ぶ間は折れ口が見えないので、丸ごとの形で (割れ口の材質の分だけ、描く回数が増える)
		elif not p.stumps.fell(f, f.pos() - from, far * .3 if blast else 0.0):   # 折れた形がまだ無いときだけ、丸ごと倒れて消える
			var n := MeshInstance3D.new(); n.mesh = f.mesh(); n.transform = f.at; p.add_child(n)   # 地面と一緒の上げ下げは、描くときに付く
			var axis := up.cross((f.pos() - from).slide(up)).normalized()
			if axis == Vector3.ZERO: axis = f.xf.basis.x.normalized()
			var t := n.create_tween(); var lean := randf_range(1.35, 1.6)
			if blast: t.tween_interval(far * .3)   # 衝撃は爆心から外へ伝わる
			t.tween_method(func(k): n.basis = Basis(axis, k * k * lean) * f.xf.basis, 0.0, 1.0, randf_range(.7, 1.1))
			t.tween_method(func(k): n.basis = Basis(axis, lean - sin(k * PI) * .12) * f.xf.basis, 0.0, 1.0, .35)   # 地面で一度はねる
			t.tween_interval(.7)
			t.tween_property(n, "scale", Vector3.ONE * .01, .5)
			t.tween_callback(n.queue_free)
	if save: g.progress.save_soon()

# 木や岩の折れた所から、中身の色の破片が散る
func _shatter(p: Planet, f: Fragile, size: float) -> void:
	var up := f.pos().normalized(); var k := f.at.basis.get_scale().y; var q := f.mesh()
	for i in q.get_surface_count(): var core := Breakage.core_of(q.surface_get_material(i)); if core: p.grand.broke.call(f.pos() + up * k, up, size * k, core); return

# 爆風で飛ばす。爆心から外へ、回りながら弧を描いて落ち、地面で消える。high は足もとからの高さ
func _fling(force: Force, mesh: Mesh, xf: Transform3D, from: Vector3, far: float, high: float, puff: bool) -> void:
	var p := force.p; var n := MeshInstance3D.new(); n.mesh = mesh
	n.transform = xf; p.add_child(n)
	var q := _toss(mesh, xf, from, far, high); var at := xf.origin; var up := at.normalized(); var v: Vector3 = q[0]; var spin: Vector3 = q[1]; var turn: float = q[2]; var sec: float = q[3]; var b := xf.basis
	var t := n.create_tween(); var held := force.near(at, v.length() * sec + 20)
	t.tween_interval(far * .3 + .01)
	t.tween_method(func(s): var to: Vector3 = at + v * s - up * FALL * s * s / 2; n.position = force.outside(to) if held else to; n.basis = Basis(spin, turn * s) * b, 0.0, sec, sec)
	if puff: t.tween_callback(func(): _dust(p, n.position, Color(.5, .47, .43), 14, 6, 1.4, 3))
	t.tween_property(n, "scale", Vector3.ONE * .01, .7)
	t.tween_callback(n.queue_free)

# 飛ばされる物の [速さ, 回る軸, 回る速さ, 落ちるまでの秒]
const FALL := 26.0
static func _toss(mesh: Mesh, xf: Transform3D, from: Vector3, far: float, high: float) -> Array:
	var at := xf.origin; var up := at.normalized(); var out := (at - from).slide(up)
	out = out.normalized() if out.length() > .5 else up.cross(Vector3(randf() - .5, randf() - .5, randf() - .5)).normalized()
	var push := lerpf(1.0, .4, far); var size := mesh.get_aabb().size.length() * xf.basis.get_scale().x
	var v := (out * randf_range(.5, 1.3) + up * randf_range(.5, 1.2) + up.cross(out) * randf_range(-.35, .35)) * push * (12 + size * .9)
	var spin := Vector3(randf() - .5, randf() - .5, randf() - .5).normalized(); var turn := randf_range(1.0, 3.5) * push
	var rise := v.dot(up); return [v, spin, turn, (rise + sqrt(rise * rise + 2 * FALL * maxf(high, 0))) / FALL]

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
const MEND := {"rise": .2, "flock": Rebirth.GATHER, "build": Rebirth.BUILD, "end": Rebirth.END}   # 塵が浮く、集まる、組み上がる、終わる秒。見た目は Rebirth、音は spells.gd の mend が読む
func _regrow() -> String:
	if not g.near or not g.near.landable or g.alt > 300: return "地上の近くで使う魔法"
	var p := g.near
	const REACH := 1500.0   # 大技の壊す範囲に見合う広さ
	var at := _ground_ahead(80 + maxf(g.alt, 0))
	if at == Vector3.INF: at = _eye() + _look() * 40   # 視線が遠くへ抜けても、目の前を中心にする
	var back := p.broken_near(at, REACH)
	var filled := p.fill(at, REACH, Rebirth.GROUND_SEC, Rebirth.GROUND)   # 地面が先。木と岩はそのあと
	var more := p.healers.filter(func(h): return h.is_valid() and h.call(at, REACH, 0.0))   # つながれている物の側にも、戻す物があるか尋ねる
	if back.is_empty() and not filled and more.is_empty(): return "このあたりに壊れたものはない"
	for f in p.get_tree().get_nodes_in_group("fire"):   # 元に戻した木が燃えつづけないよう、火も静かに消える
		if f.get_parent() == p and f.position.distance_to(at) < REACH: f.remove_from_group("fire"); var out: Tween = f.create_tween(); out.tween_property(f, "scale", Vector3.ONE * .01, 2.0); out.tween_callback(f.queue_free)
	const RING := 140.0   # 陣の半径
	# 陣は地面に沿わせず、平らな円のまま少し浮かせる (沿わせると起伏ででこぼこに歪む)。地面や物に隠されずに描くので、丘があっても円が欠けない
	var low := minf(at.length(), (g.walker.pos - p.position).length()) if g.on_foot() else at.length()   # 足もとが低ければそこへ合わせる。目より上に来ると、円ではなく空を横切る線に見える
	Fx.circle(p, at.normalized() * (low + .5), at.normalized(), RING, Color(.3, 1, .65), 1.6, 1.6, 8)
	p.mend(at, REACH, 4.0, Rebirth.GROUND + 2.0)
	for f in back: p.scars.mark(f.id, false)   # 記録の上では、もう戻り終わっている。見た目は Rebirth がゆっくり戻す
	Rebirth.begin(p, at, REACH, back, func() -> Vector3: return g.cam.position - p.position, more)
	g.sound.spells.mend(at, p, MEND)
	g.hud.say("時を忘れた大地が、息を吹き返す", 3)
	g.progress.save_soon()
	return ""

# 隕石の形。球を大きなうねりと細かな凹凸で崩す。地面の岩の形を拡大すると、平らな面と直線の縁が見えてしまう
static func _asteroid() -> ArrayMesh:
	var n := FastNoiseLite.new(); n.seed = 9; n.frequency = .7; n.fractal_octaves = 2
	var arr := Shape.ball(1, 2, 96).get_mesh_arrays(); var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]; var nor := PackedVector3Array()
	var f := func(q: Vector3) -> Vector3: return q * (1.0 + n.get_noise_3dv(q * 1.4) * .45 + n.get_noise_3dv(q * 3.0) * .1) * Vector3(1.2, .9, 1)
	for i in v.size():
		var q := v[i].normalized(); var a := q.cross(Vector3.UP if absf(q.y) < .9 else Vector3.RIGHT).normalized(); var b := q.cross(a)
		var c: Vector3 = f.call(q); var ca: Vector3 = f.call((q + a * .02).normalized()); var cb: Vector3 = f.call((q + b * .02).normalized())
		nor.append((ca - c).cross(cb - c).normalized()); v[i] = c
	arr[Mesh.ARRAY_VERTEX] = v; arr[Mesh.ARRAY_NORMAL] = nor
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr); return m

# 補助の技の合図: 足もとに陣が開き、輪が広がり、光の粒が散って、あたりを照らす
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

static func _fade(n: MeshInstance3D, a: float) -> void:
	if n.material_override is ShaderMaterial: Fx.put(n, "fade", a)
	else: n.material_override.albedo_color.a = a

static func _flash(to: Node3D, at: Vector3, col: Color, r: float, sec: float) -> void:
	_swell(to, _glow(Shape.ball(1, 2, 40), col, 1), at, Basis(), r, sec, maxf(Settings.flash, .15))

static func _ring(to: Node3D, at: Vector3, col: Color, r: float, sec: float) -> void:
	var o := TorusMesh.new(); o.inner_radius = .9; o.outer_radius = 1; o.rings = 64
	var up := at.normalized() if at.length() > 1 else Vector3(.2, 1, .1).normalized()
	var n := MeshInstance3D.new(); n.mesh = o; n.material_override = Shape.shader("flash", {"col": col}); n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_swell(to, n, at, Basis(Quaternion(Vector3.UP, up)), r, sec)

static func _swell(to: Node3D, n: MeshInstance3D, at: Vector3, b: Basis, r: float, sec: float, bright := 1.0) -> void:
	to.add_child(n)
	n.position = at
	var t := n.create_tween()
	t.tween_method(func(k): n.basis = b.scaled(Vector3.ONE * r * k); _fade(n, pow(1 - k, 1.5) * bright), .02, 1.0, sec).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	t.tween_callback(n.queue_free)

static func _dust(to: Node3D, at: Vector3, col: Color, n: int, speed: float, sec: float, big := 1.0) -> void:
	Shape.spray(to, at, col, n, speed, sec, at.normalized(), big)
