class_name Close
# 閉じた場所の中だけで使える、三つの小回りの利く技。魔法陣も爆発もなく、その場の床と、湿り気と、壁を使う
#   こだま: 床を打った震えが敷石を順に跳ね上げて走り、壁で返り、狙った相手の足もとで重なる  /  水の糸: 集めた水が柱を回り込み、継ぎ目に染みて凍り、内から割る  /  かけらの刃: 足もとからはがした三枚が、低く速く走って切る
# 床の材と、壁や柱までの隔たりは nook.gd に尋ねる。石・氷・水の動きはシェーダー (close.gdshader) が受け持ち、ここは始まりの並びと、当たる時だけを決める
const WAVE := 22.0                          # 震えの走る速さ (m/s)
const FAR := 32.0; const BACK := 15.0       # 前と後ろへ、震えの届く所
const REST := {"こだま": 1.5, "水の糸": 1.1, "かけらの刃": .6}   # 次の技までの秒
const MIGHT := {"こだま": 190.0, "重なり": 190.0, "水の糸": 380.0, "かけらの刃": 56.0}   # 一つの当たりの強さ。刃は三枚
const STALE := .6                           # 同じ技を続けた時の強さ。番人の殻や洞窟の敵には、続けた二度目から「一度で大きく効く」分もなくなる (by を渡さない)

var g: Game; var magic: Magic
var _wait := 0.0
func _init(game: Game, m: Magic) -> void: g = game; magic = m
func ready() -> bool: return _wait <= 0
func tick(dt: float) -> void: _wait -= dt

# --- 当てる相手 --- [敵, 当たる所, 面の向き]。星の座標。いなければ、見ている先の壁か床 (敵は null)
func aim(n: Nook, wide: float, hidden := false) -> Array:
	var eye := magic._eye(); var look := magic._look(); var best := []; var score := wide
	var hand := eye + g.cam.basis * Vector3(.46, -.34, -1.25)   # 水の糸は手もとから走るので、かげの敵への道もここから測る
	hidden = hidden and n.clear(eye, hand, 0)   # 壁ぎわで、手が壁の向こうへ出ていない時だけ
	for f: Monsters.Foe in g.monsters.list:
		if f.dying >= 0 or f.debut or not n.p.shut(f.heart()): continue
		var q := f.face_at(eye, look); var d: Vector3 = q[0] - eye; var off := look.angle_to(d); if q.size() > 2: off = minf(off, look.angle_to(q[2] - eye))
		if off > score or d.length() > 60: continue
		if n.clear(eye, q[0], f.big() * .5 + .6) or hidden and f.beside(eye) and (n.clear(hand, q[0] + q[1] * .4) or not n.around(hand, q[0] + q[1] * .4, eye).is_empty()): score = off; best = [f, q[0], q[1]]
	return best if best else [null] + _wall(n, eye, look)
# 見ている先の岩や壁 [当たる所, 面の向き]
static func _wall(n: Nook, eye: Vector3, look: Vector3) -> Array:
	var far := n.reach(eye, look, 40.0); var at := eye + look * (far - .05); var side := look.cross(eye.normalized()).normalized() * .4; var up := side.cross(look)   # 面の向きは、そばの三点から
	var a := eye + (look * far + side).normalized() * n.reach(eye, (look * far + side).normalized(), 50); var b := eye + (look * far + up).normalized() * n.reach(eye, (look * far + up).normalized(), 50); var nor := (a - at).cross(b - at).normalized()
	return [at, -look if nor.length() < .5 or far > 39 else nor if nor.dot(look) < 0 else -nor]
func _hurt(f: Variant, kind: String, cast: Array, crush := false) -> void:
	if not is_instance_valid(f) or f.dying >= 0: return   # 待つ間に消えた敵も来るので、型は決めない
	g.monsters._hit(f, MIGHT[kind] * (.44 if f is Denizen else .66 if f is Ward else 1.0) * cast[1] * (STALE if cast[2] else 1.0), -1 if cast[2] else cast[0], crush and not cast[2])
# 閉じた黒い塊のように、いま技を吸う相手か。石も水も、跡や氷を残さずに呑まれる
static func _deaf(f: Variant) -> bool: return is_instance_valid(f) and f is Denizen and f.soft() <= 0
# いま放った技の [何回目か, 連携の倍率, 続けて同じ技か]
func _cast(name: String) -> Array: _wait = REST[name]; return [magic.casts, 1 + .15 * magic.chain, magic.stale]

# --- 舞台 --- 技一つ分の物の置き場。秒を数え、時が来たら手順を呼び、終われば消える。上が +y
class Act extends Node3D:
	var now := 0.0; var end: float; var beats: Array = []; var each := Callable(); var skins: Array[ShaderMaterial] = []; var foe: Node3D; var _from := Vector3.ZERO; var _rest: Transform3D
	func _init(at: Transform3D, sec: float) -> void: transform = at; end = sec
	func at(t: float, what: Callable) -> void: beats.append([t, what])
	func cling(f: Monsters.Foe) -> void: if f: foe = f; _from = f.pos - position; _rest = f.transform.affine_inverse() * transform   # 敵に付いた跡は、敵と一緒に動く。番人なら、体の傾きにも付いていく
	func _process(dt: float) -> void:
		now += dt; for m in skins: m.set_shader_parameter("now", now)
		if is_instance_valid(foe):
			if foe is Ward: transform = foe.transform * _rest
			else: position = (foe as Monsters.Foe).pos - _from
		for b: Array in beats.duplicate(): if now >= b[0]: beats.erase(b); b[1].call()
		if each: each.call(now, dt)
		if now > end: queue_free()
func _act(n: Nook, at: Transform3D, sec: float, busy := true) -> Act:
	var a := Act.new(at, sec); n.p.add_child(a); if busy: a.add_to_group("spell")
	return a
# 石と氷の描き方を、種類ごとの小さな物に分ける。一つのまま組み立てると、初めて描く時に 0.6 秒ほど止まる。計算は同じ
static func _stone(kind: int, q := {}) -> ShaderMaterial:
	var m := Shape.shader("close", q); m.shader = Fx._keep("close %d" % kind, func() -> Shader: return Prewarm._with(m.shader.code.replace("uniform int kind=0;", "const int kind=%d;" % kind), "")); return m
func _skin(a: Act, n: Nook, kind: int, more := {}) -> ShaderMaterial:
	var m := _stone(kind, n.stuff.look().merged({"into": n.hall.global_transform.affine_inverse() if n.hall else Transform3D(a.global_basis.orthonormalized(), a.global_position).affine_inverse()}).merged(more, true)); a.skins.append(m); return m
static func _many(to: Node3D, mesh: Mesh, skin: Material, rows: Array, count := 0) -> MultiMesh:   # rows: [形, 値, 色]
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.use_custom_data = true; mm.mesh = mesh; mm.instance_count = maxi(rows.size(), count); mm.visible_instance_count = rows.size()
	for i in rows.size(): _row(mm, i, rows[i])
	var m := MultiMeshInstance3D.new(); m.multimesh = mm; m.material_override = skin; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; m.custom_aabb = AABB(Vector3.ONE * -60, Vector3.ONE * 120); to.add_child(m); return mm
static func _row(mm: MultiMesh, i: int, q: Array) -> void: mm.set_instance_transform(i, q[0]); mm.set_instance_custom_data(i, q[1]); mm.set_instance_color(i, q[2])
# 砕けて飛ぶかけら。at から v の速さで、t 秒に。drop は床までの高さ
static func _bit(at: Vector3, v: Vector3, size: float, t: float, drop: float, life := 2.2, ice := 0.0) -> Array: return [Transform3D(Basis.from_scale(Vector3.ONE * size), at), Color(v.x, v.y, v.z, t), Color(randf(), maxf(drop, 0), life * randf_range(.7, 1.2), ice)]
static func _wild() -> Vector3: return Vector3(randf() - .5, randf() - .5, randf() - .5) * 2
func _mark(a: Node3D, n: Nook, kind: int, at: Vector3, b: Basis, size: Vector3, more := {}) -> ShaderMaterial:
	var m := MeshInstance3D.new(); m.mesh = Fx._keep("close_box", Shape.box.bind(1, 1, 1)); m.transform = Transform3D(b * Basis.from_scale(size), at); m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; m.sorting_offset = -4
	m.material_override = Shape.shader("close_mark", {"kind": kind, "size": size, "cut": n.stuff.scar(), "borrow": n.stuff.borrow, "glint": n.stuff.glint, "lamp": Vector3(.70, .82, .95) if n.hall else (n.stuff.high + n.stuff.key) * .5, "seed": randf() * 50}.merged(more, true)); a.add_child(m); return m.material_override
static func _facing(y: Vector3, x: Vector3) -> Basis:   # y を面の外へ、x を筋の向きへ
	y = y.normalized(); x = x.slide(y).normalized(); if x.length() < .5: x = Fx.toward(y).x
	return Basis(x, y, x.cross(y))

# --- こだま ---
func echo(n: Nook) -> void:
	var cast := _cast("こだま"); var p := n.p; var eye := magic._eye(); var up := eye.normalized(); var down := n.reach(eye, -up, 30); var foot := eye - up * down
	var xf := n.hall.transform if n.hall else Transform3D(_facing(up, magic._look()), foot); var a := _act(n, xf, 5.6); var inv := xf.affine_inverse(); var o := inv * foot; var ahead := ((inv.basis * magic._look()) * Vector3(1, 0, 1)).normalized()
	var goal := aim(n, .9); var foe: Monsters.Foe = goal[0]; var to := inv * (goal[1] as Vector3)
	if foe == null: var run := minf(n.reach(eye, (xf.basis * ahead), 16.0) - 1.5, 13); to = o + ahead * maxf(run, 2)
	to -= ((to - o) * Vector3(1, 0, 1)).normalized() * 1.6   # 体の手前の、見える所で突き上げる
	if ((to - o) * Vector3(1, 0, 1)).length() < 3: to = o + ahead * 3
	var fy := _floor(n, xf, to.x, to.z, maxf(to.y, o.y + 2)); var focus := Vector3(to.x, o.y if is_nan(fy) else fy, to.z); var tall := clampf((to.y - focus.y) * 1.3, 3.5, 9); var peak := clampf(o.distance_to(focus) * .19, 1.6, 4.2)
	# 壁までの隔たり。輪はここまで走って、返る
	const WAYS := 48; var wall := PackedFloat32Array(); var tours: Array[float] = []
	for i in WAYS:
		var d := Vector3(sin(i * TAU / WAYS), 0, cos(i * TAU / WAYS)); var far := n.reach(xf * (o + Vector3.UP * 1.3), xf.basis * d, 46); wall.append(far); if far < 45: tours.append(far + (o + d * far).distance_to(focus))
	tours.sort(); var t0 := .22; var meet := t0 + clampf(tours[tours.size() / 2] / WAVE if tours else 1.6, maxf(1.0, o.distance_to(focus) / WAVE + .55), 2.3)
	var tile := n.stuff.tile; var cells: Array = []   # [隔たり, 中心, 向き]
	for r in range(floori((o.z - FAR) / tile.y), ceili((o.z + FAR) / tile.y)):
		if n.stuff.loose: break
		var slip := .5 * posmod(r, 2) + (Stuff.hash13(Vector3(r, 2, 1)) * .35 if n.stuff.square else 0.0)   # 石室の床の割り付け (crypt.gdshader) と同じ
		for c in range(floori((o.x - FAR) / tile.x), ceili((o.x + FAR) / tile.x) + 1):
			var q := Vector3((c + .5 - slip) * tile.x, 0, (r + .5) * tile.y); var d := Vector3(q.x - o.x, 0, q.z - o.z); var far := d.length(); var w := wall[posmod(roundi(atan2(d.x, d.z) / TAU * WAYS), WAYS)]
			if far < 1.6 or far > (FAR if d.dot(ahead) > 0 else BACK) or far > w - tile.x * .5: continue
			cells.append([far, q, clampf((c + 20) * 41 + r + 20, 0, 1680)])   # 三つめは、角を隣と分け合うための番号
	cells.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0])
	var thick := .30 if n.stuff.hall else .24; var slabs := _many(a, Fx._keep("close_slab" if n.stuff.square else "close_shard", _slab if n.stuff.square else _shard), _skin(a, n, 0), [], cells.size()); var dust := _many(a, Fx._keep("close_rock", _rock), _skin(a, n, 1, {"base": n.stuff.base.lerp(n.stuff.cut, .4)}), [], cells.size() * 3 + 48 * 4 + 110 + (1400 if n.stuff.loose else 0))
	if n.stuff.loose: _sand(a, n, xf, o, focus, Vector4(t0, meet, peak, WAVE), wall, ahead, dust)
	var i_ := [0, dust.visible_instance_count, 0]
	var lay := func(row: Array) -> void:
		var q: Vector3 = row[1]; var far: float = row[0]; var y := _floor(n, xf, q.x, q.z, o.y + 2.4); if is_nan(y) or absf(y - o.y) > 1.5 + far * .6: return
		var d := Vector3(q.x - o.x, 0, q.z - o.z); var e := Vector3(focus.x - q.x, 0, focus.z - q.z); var near := e.length(); var t1 := t0 + far / WAVE; var t2 := meet - near / WAVE
		var high := .78 * clampf(1.15 - far / 46, .45, 1) * smoothstep(1.0, 4.5, far); var again := (.42 + peak * exp(-near * near / 22.0) + .35 * exp(-near / 6)) if t2 > t1 + .12 else 0.0
		_row(slabs, i_[0], [Transform3D(Basis.from_scale(Vector3(tile.x, thick, tile.y) * (Vector3(.985, 1, .985) if n.stuff.square else Vector3.ONE)), Vector3(q.x, y, q.z)), Color(t1, high, t2, again), Color(randf(), fposmod(atan2(d.x, d.z) / TAU, 1), fposmod(atan2(e.x, e.z) / TAU, 1), row[2])]); i_[0] += 1; slabs.visible_instance_count = i_[0]
		if far > 22: return
		for k in 3:   # 落ちた石の継ぎ目から、細かなほこりが細く噴く
			var side := Vector3(randf() - .5, 0, .5 * (1 if k % 2 else -1)) * Vector3(tile.x, 0, tile.y); _row(dust, i_[1], _bit(Vector3(q.x, y + .03, q.z) + side, Vector3(0, randf_range(3.0, 6.5), 0) + _wild() * .5, randf_range(.018, .045), t1 + sqrt(8 * high / 26.0) + randf() * .06, .05, 1.2)); i_[1] += 1; dust.visible_instance_count = i_[1]
	for i in range(0, WAYS):   # 壁に届いた所で、石がこぼれる
		var d := Vector3(sin(i * TAU / WAYS), 0, cos(i * TAU / WAYS)); if wall[i] > FAR or d.dot(ahead) < -.3: continue
		for k in 4: var hit := o + d.rotated(Vector3.UP, randf_range(-.06, .06)) * (wall[i] - .35) + Vector3.UP * randf_range(.6, 4.5); _row(dust, i_[1], _bit(hit, -d * randf_range(1, 4) + Vector3.UP * randf_range(0, 3), randf_range(.05, .17), t0 + wall[i] / WAVE, hit.y - o.y, 2.4)); i_[1] += 1
	for k in 110:   # 重なる所から、相手の高さまで、割れた石が噴き上がる
		var v := Vector3.UP * sqrt(2 * 26 * tall) * randf_range(.55, 1.12) + _wild() * Vector3(4.5, 0, 4.5); _row(dust, i_[1], _bit(focus + _wild() * Vector3(2.4, 0, 2.4), v, randf_range(.03, .03 + .14 * randf()) * peak * (.3 if n.stuff.loose else 1.0), meet + randf() * .05, .05, 2.6)); i_[1] += 1
	dust.visible_instance_count = i_[1]
	a.each = func(_now: float, _dt: float) -> void:   # 床の高さは、輪が届く前に、近い所から少しずつ調べる
		var t := Time.get_ticks_usec(); while i_[2] < cells.size() and (Time.get_ticks_usec() - t < 1200): lay.call(cells[i_[2]]); i_[2] += 1
	var tone := n.stuff.tone; var s := g.sound.spells; var at := xf * focus
	s.hit("push", foot, p, .5, .5 * tone)
	a.at(t0, func():
		s.hit("impact", foot, p, .8, .62 * tone); g.shake = maxf(g.shake, .5); if n.cave: n.cave.rippled.emit(foot, WAVE))
	a.at(t0 + (wall[posmod(roundi(atan2(ahead.x, ahead.z) / TAU * WAYS), WAYS)]) / WAVE, func(): s.hit("crumble", foot + xf.basis * ahead * 14, p, .55, .8 * tone))
	var prey := [foe]; a.at(meet, func():
		s.hit("heave", at, p, 1.1, .8 * tone); s.hit("crumble", at, p, .8, .9 * tone); g.shake = maxf(g.shake, 1.1); if n.cave: n.cave.rippled.emit(at, WAVE)
		for f: Monsters.Foe in g.monsters.list.duplicate(): if f == prey[0] or not f.debut and p.shut(f.heart()) and f.within(at, 5.0) and n.clear(at + up, f.face_at(at + up, (f.heart() - at - up).normalized())[0], f.big() * .5 + .6): _hurt(f, "重なり", cast); _reel(f, at))
	for f: Monsters.Foe in g.monsters.list: if f.dying < 0 and not f.debut and p.shut(f.heart()): var far := foot.distance_to(f.heart()); if far < FAR and n.clear(eye, f.face_at(eye, magic._look())[0], f.big() * .5 + .6): var one := [f]; a.at(t0 + far / WAVE, func(): _hurt(one[0], "こだま", cast))
# 重なりに足もとを突き上げられた敵は、よろめく
func _reel(f: Monsters.Foe, at: Vector3) -> void: if f.dying < 0: f.reeling = 4.0; f.stagger(at)
# 砂の床: 床の高さに沿う、ひと続きの面を敷く。畝も、立ち上がりも、風紋も、描く時に床の座標から出る (close.gdshader の dune)。頂からは砂がこぼれる
func _sand(a: Act, n: Nook, xf: Transform3D, o: Vector3, focus: Vector3, run: Vector4, wall: PackedFloat32Array, ahead: Vector3, dust: MultiMesh) -> void:
	var tile := n.stuff.tile; var cells: Array = []; var highs := {}
	for r in range(floori((o.z - FAR) / tile.y), ceili((o.z + FAR) / tile.y)): for c in range(floori((o.x - FAR) / tile.x), ceili((o.x + FAR) / tile.x)):
		var d := Vector3((c + .5) * tile.x - o.x, 0, (r + .5) * tile.y - o.z); var far := d.length(); if far < (FAR if d.dot(ahead) > 0 else BACK) and far < wall[posmod(roundi(atan2(d.x, d.z) / TAU * wall.size()), wall.size())] + tile.x * .7: cells.append([far, Vector2i(c, r)])
	cells.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0])
	var skin := _skin(a, n, 5, {"from": Vector2(o.x, o.z), "focus": Vector2(focus.x, focus.z), "run": run, "wall": wall}); var sheet := _many(a, Fx._keep("close_sheet", _sheet), skin, [], cells.size()); var i_ := [0, 0, 0]
	var high := func(k: Vector2i) -> float:
		if not highs.has(k): highs[k] = _floor(n, xf, k.x * tile.x, k.y * tile.y, o.y + 2.4)
		return highs[k]
	var lay := func(far: float, k: Vector2i) -> void:
		var y: Array[float] = []; for s: Vector2i in [Vector2i.ZERO, Vector2i(1, 0), Vector2i(0, 1), Vector2i.ONE]: var h: float = high.call(k + s); if not is_nan(h) and absf(h - o.y) < 1.5 + far * .6: y.append(h)
		if y.is_empty(): return
		var low: float = y.min(); var top: float = y.max(); var mid := (low + top) / 2; if y.size() < 4 or top - low > 2.2: y = [mid, mid, mid, mid]   # 壁ぎわ
		_row(sheet, i_[0], [Transform3D(Basis.from_scale(Vector3(tile.x, 1, tile.y)), Vector3((k.x + .5) * tile.x, 0, (k.y + .5) * tile.y)), Color(y[0], y[1], y[2], y[3]), Color()]); i_[0] += 1; sheet.visible_instance_count = i_[0]
		if far > 20 or far < 2: return
		for j in 9:   # 頂から、進む向きへこぼれる砂
			if i_[2] >= 1400: return
			var at := Vector3((k.x + randf()) * tile.x, mid, (k.y + randf()) * tile.y); var d := Vector3(at.x - o.x, 0, at.z - o.z); _row(dust, i_[2], _bit(at + Vector3.UP * randf_range(.45, .75), d.normalized() * randf_range(4, 9) + Vector3.UP * randf_range(.2, 1.8) + _wild() * .5, randf_range(.008, .022), run.x + (d.length() + 1.2) / WAVE, .6, .9)); i_[2] += 1
	dust.visible_instance_count = 1400
	for i in 1400: _row(dust, i, [Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO), Color(0, 0, 0, 99), Color()])
	var feed := Act.new(Transform3D(), a.end); a.add_child(feed); feed.each = func(_now: float, _dt: float) -> void: var t := Time.get_ticks_usec(); while i_[1] < cells.size() and Time.get_ticks_usec() - t < 1200: lay.call(cells[i_[1]][0], cells[i_[1]][1]); i_[1] += 1
# 床の高さ (舞台の座標)。from の高さから真下へ。床がなければ NAN
func _floor(n: Nook, xf: Transform3D, x: float, z: float, from: float) -> float:
	var far := n.reach(xf * Vector3(x, from, z), -xf.basis.y, 14); return from - far if far < 13.9 and far > .05 else NAN

# --- 水の糸 ---
const GATHER := .52
func thread(n: Nook) -> void:
	var cast := _cast("水の糸"); var p := n.p; var eye := magic._eye(); var up := eye.normalized(); var xf := Transform3D(_facing(up, magic._look()), eye); var a := _act(n, xf, 5.2); var inv := xf.affine_inverse(); var s := g.sound.spells
	var hold := func() -> Vector3: return inv * (magic._eye() + g.cam.basis * Vector3(.46, -.34, -1.25))
	var hand: Vector3 = hold.call()
	var beads := []; var down := n.reach(eye, -up, 6)
	for i in 420:   # 床と壁ぎわの湿り気が、粒になって浮き、手もとへ集まる
		var from := Vector3(randf_range(-1, 7), -down + randf() * randf() * 2.6, randf_range(-4.5, 4.5)); beads.append([Transform3D(Basis.from_scale(Vector3.ONE * randf_range(.006, .017)), Vector3.ZERO), Color(from.x - hand.x, from.y - hand.y, from.z - hand.z, randf() * .3), Color(randf(), 0, 0, 0)])
	_many(a, Fx._keep("close_rock", _rock), _skin(a, n, 4, {"ahead": Vector3.RIGHT}), beads); var mist: MultiMeshInstance3D = a.get_child(0)
	var gloom := float(n.stuff.line != Vector3.ZERO); var ball := _water(a, {"ball": .01, "gloom": gloom}); var flow := _water(a, {"head": .0, "gloom": gloom}); flow[0].hide(); var run := [0.0, INF, 0.0]   # 放った時、届く時、長さ
	s.hit("gather", eye + xf.basis * hand, p, .45, 1.5)
	var shot := func() -> void:
		var goal := aim(n, .7, true); var foe: Monsters.Foe = goal[0]; var at: Vector3 = goal[1]; var nor: Vector3 = goal[2]; var from := xf * (hold.call() as Vector3); var turn := n.around(from, at + nor * .4, magic._eye()); var ways: Array[Vector3] = [from, from.lerp(at, .33) + xf.basis * Vector3(0, .8, 1.5), from.lerp(at, .7) + xf.basis * Vector3(0, 1.3, 1.1), at]   # 脇へふくらんで走る。まっすぐだと、目の高さからは点にしか見えない
		
		if turn: var c: Vector3 = turn[0] * 2 - (from + at) / 2; ways[1] = from.lerp(c, .667); ways[2] = at.lerp(c, .667)   # 柱の脇を通る曲線
		var long := 0.0; var pts := PackedVector3Array(); for q in ways: pts.append(inv * q)
		var b: Vector3 = ways[0]; for i in range(1, 13): var t := i / 12.0; var e := 1 - t; var q := ways[0] * e * e * e + ways[1] * 3 * e * e * t + ways[2] * 3 * e * t * t + ways[3] * t * t * t; long += b.distance_to(q); b = q
		for k: String in ["way", "long"]: flow[1].set_shader_parameter(k, pts if k == "way" else long)
		ball[0].hide(); mist.hide(); flow[0].show(); run[0] = a.now; run[2] = long; run[1] = a.now + clampf(long / 36, .15, .6); s.hit("swing", from, p, .5, 1.5); s.hit("pull", from, p, .35, 1.6)
		var prey := [foe]; a.at(run[1], func(): if _deaf(prey[0]): _hurt(prey[0], "水の糸", cast) else: _soak(n, cast, prey[0], at, nor, eye, turn))   # 待つ間に敵が消えることもあるので、じかには捕まえない
	a.at(GATHER, shot)
	a.each = func(now: float, _dt: float) -> void:
		if run[0] == 0.0: hand = hold.call(); var w := PackedVector3Array([hand, hand, hand, hand]); ball[1].set_shader_parameter("way", w); ball[1].set_shader_parameter("ball", .01 + .14 * smoothstep(.12, GATHER, now)); mist.position = hand; return
		var head: float = (now - run[0]) / (run[1] - run[0]); var tail: float = (now - run[0] - .34) / (run[1] - run[0]) * .95; flow[0].visible = tail < 1; flow[1].set_shader_parameter("head", clampf(head, .01, 1)); flow[1].set_shader_parameter("tail", clampf(tail, 0, .99))
func _water(a: Act, q: Dictionary) -> Array: var m := MeshInstance3D.new(); m.mesh = Fx._keep("close_pipe", _pipe); m.material_override = Shape.shader("close_water", q); m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; m.custom_aabb = AABB(Vector3.ONE * -60, Vector3.ONE * 120); a.add_child(m); a.skins.append(m.material_override); return [m, m.material_override]
# 届いた水が染み、凍った柱が突き出し、内から割れる
func _soak(n: Nook, cast: Array, foe: Variant, at: Vector3, nor: Vector3, eye: Vector3, turn: Array) -> void:
	const SEEP := .34; const ICE := .30; const BREAK := SEEP + ICE + .12; var p := n.p; var s := g.sound.spells; var up := at.normalized(); var big := _span(eye, at); var xf := Transform3D(_facing(up, eye - at), at); var inv := xf.basis.inverse(); var a := _act(n, xf, 6.5); if is_instance_valid(foe): a.cling(foe)
	var tone := n.stuff.tone; var sheer: bool = is_instance_valid(foe) and foe.sheer()   # 染みる継ぎ目のない体には、氷だけが付く
	var out := (inv * nor).normalized(); var mine := (inv * (eye - at)).normalized(); var crack := _mark(a, n, 2, Vector3.ZERO, _facing(out, Vector3.UP), Vector3(big * 2.6, big * 1.8, big * 2.6), {"grow": 0.0, "lamp": Vector3(.20, .24, .28) if n.hall else n.stuff.high * .8})
	var face := _facing(out, Vector3.UP); var ice := []; var drop := clampf(n.reach(at + nor * .3, -up, 20), .2, 20)
	for i in 28:   # 割れ目に沿って、太さの違う柱
		var r := sqrt(randf()); var t := floorf(randf() * 5) * TAU / 5 + randf_range(-.16, .16) + .4; var spot := (face.x * cos(t) + face.z * sin(t)) * r * big * 1.05 - out * r * r * big * .28; var y := (out * 1.1 + (face.x * cos(t) + face.z * sin(t)) * r * .9 + _wild() * .28).normalized(); var long := big * lerpf(1.35, .5, r) * randf_range(.6, 1.15) * (1.4 if n.stuff.line != Vector3.ZERO else 1.0)   # 黒い所では、一回り大きく
		ice.append([Transform3D(Fx.toward(y) * Basis.from_scale(Vector3(.85, 1, .85) * long), spot - out * .12 * big), Color(SEEP + r * .12, ICE, BREAK, 0), Color(randf(), 0, 0, 1)])
	var edge := Vector3.INF
	if turn:   # 柱のかげなら、回り込んだ柱の縁にも氷が張り、こちらへ突き出す
		edge = inv * ((turn[1] as Vector3) - at); var off: Vector3 = (inv * ((turn[0] as Vector3) - turn[1])).slide(mine).normalized()
		for i in 20: ice.append([Transform3D(Fx.toward((off + mine * .6 + _wild() * .9).normalized()) * Basis.from_scale(Vector3(.8, 1, .8) * randf_range(.5, 1.9) * _span(eye, at + xf.basis * edge)), edge + _wild() * Vector3(.35, 1.3, .35) - off * .5), Color(SEEP * .5 + randf() * .25, ICE, 3.5 + randf(), 0), Color(randf(), 0, 0, 1)])
	if sheer:   # 継ぎ目のない輪には、当たった所から両側へ、霜の針が縁を伝って伸びる
		var q: Array[Vector3] = foe.face_at(eye, (at - eye).normalized()); if q.size() > 3:
			for i in 90: var far := randf() * 1.5 * (1 if i % 2 else -1); var arm := (at - q[2]).rotated(q[3], far); var y := (inv * (arm.normalized() + _wild() * .7)).normalized(); ice.append([Transform3D(Fx.toward(y) * Basis.from_scale(Vector3(.7, 1, .7) * randf_range(.16, .48) * (1.15 - absf(far) * .45)), inv * (q[2] + arm * 1.01 - at)), Color(absf(far) * .24, .12, BREAK + randf() * .1, 0), Color(randf(), 0, 0, 1)])
	var frost: ShaderMaterial = null; if edge != Vector3.INF: frost = _mark(a, n, 2, edge, _facing((mine + (inv * ((turn[0] as Vector3) - turn[1])).slide(mine).normalized() * .5).normalized(), Vector3.UP), Vector3(big * 2.4, big * 1.8, big * 2.0), {"grow": 0.0})
	_many(a, Fx._keep("close_spike", _spike), _skin(a, n, 2), ice)
	var bits := []
	for i in 120:   # 割れる。見ている側へ多く飛ぶ
		var cold := i % 3 != 0; var v := (out + mine * .8 + _wild() * .9).normalized() * randf_range(3, 11) + Vector3.UP * randf_range(0, 4); bits.append(_bit(out * big * randf_range(0, .6) + _wild() * big * .4, v, randf_range(.05, .2) * (.7 + big * .3), BREAK, drop + .2, 2.8, float(cold)))
	if edge != Vector3.INF: for i in 44: bits.append(_bit(edge + _wild() * .6, mine * randf_range(1, 5) + (inv * ((turn[0] as Vector3) - turn[1])).slide(mine).normalized() * randf_range(1, 4) + Vector3.UP * randf_range(0, 3), randf_range(.08, .24), BREAK + .05, clampf(n.reach(at + xf.basis * edge, -up, 20), .2, 20), 2.6, 1.0))
	_many(a, Fx._keep("close_rock", _rock), _skin(a, n, 1), bits)
	a.each = func(now: float, _dt: float) -> void:
		crack.set_shader_parameter("grow", 0.0 if sheer else 1.2 * sqrt(clampf(now / SEEP, 0, 1)));
		if frost: frost.set_shader_parameter("grow", 1.2 * sqrt(clampf(now / SEEP, 0, 1))); frost.set_shader_parameter("ice", smoothstep(SEEP * .7, SEEP + ICE, now)); frost.set_shader_parameter("fade", 1 - smoothstep(4.5, 6.3, now))
		crack.set_shader_parameter("ice", smoothstep(SEEP * .7, SEEP + ICE, now)); crack.set_shader_parameter("fade", 1 - smoothstep(4.5, 6.3, now))
	s.hit("push", at, p, .5, 1.3); a.at(SEEP, func(): s.hit("squeeze", at, p, .7, 1.4 * tone))
	var prey := [foe]; a.at(BREAK, func():
		s.hit("shatter", at, p, .9, 1.0 * tone); s.hit("crumble", at, p, .9, .75 * tone); g.shake = maxf(g.shake, .8); _struck(n, at, 2)
		_hurt(prey[0], "水の糸", cast, is_instance_valid(prey[0]) and prey[0].reeling > 0))   # こだまでよろめいた相手には、深く入る
static func _span(eye: Vector3, at: Vector3) -> float: return clampf(eye.distance_to(at) * .15, 1.0, 3.2)   # 跡の大きさ。遠くても、目の高さから読めるように
func _struck(n: Nook, at: Vector3, r: float) -> void: if n.cave: n.cave.struck.emit(at, r)

# --- かけらの刃 ---
const SPEED := 56.0
func flakes(n: Nook) -> void:
	var cast := _cast("かけらの刃"); var p := n.p; var eye := magic._eye(); var up := eye.normalized(); var xf := Transform3D(_facing(up, magic._look()), eye - up * n.reach(eye, -up, 6)); var inv := xf.affine_inverse(); var a := _act(n, xf, 4.4, false); var s := g.sound.spells; var tone := n.stuff.tone
	var skin := _skin(a, n, 3); var bits := []; var foe: Monsters.Foe
	for i in 3:
		var foot := Vector3([2.3, 2.9, 2.5][i], 0, [.95, .1, -.85][i]); var y := _floor(n, xf, foot.x, foot.z, 1.5); foot.y = 0.0 if is_nan(y) else clampf(y, -1, 1); var turn := Basis(Vector3.UP, randf_range(-.5, .5)); var late := i * .06; var go := .30 + i * .10
		var dent := _mark(a, n, 1, foot, turn, Vector3(1.5, .9, .72), {"fade": 0.0, "cut": n.stuff.base * 1.3 + n.stuff.line * .4}); skin.set_shader_parameter("home", n.p.global_transform * (xf * Vector3(2.5, 0, 0))); var m := MeshInstance3D.new(); _many(m, Fx._keep("close_flake", _flake), skin, [[Transform3D(), Color(), Color(randf(), 0, 0, 0)]]); a.add_child(m); m.hide()
		for k in 9: bits.append(_bit(foot + turn * Vector3(randf_range(-.6, .6), 0, randf_range(-.28, .28)), Vector3(randf_range(.5, 2.5), randf_range(1.5, 4), randf_range(-1, 1)), randf_range(.02, .06), late + randf() * .04, .03, 1.4))
		var seat := foot + Vector3(.5, .42, 0); var lie := turn; var bank := Basis(Vector3.RIGHT, [.9, .15, -.7][i]); var hit := [INF, Vector3.ZERO, Vector3.ZERO]   # [当たる時刻, 所, 道の曲がる所]
		a.at(late, func(): m.show(); dent.set_shader_parameter("fade", 1.0); s.hit("stab", xf * foot, p, .35, 1.3 * tone))
		a.at(go, func():   # 放つ時の狙い。動いた敵にも、向きを変えた人にも合わせる
			var q := aim(n, .42); foe = q[0]; var side: Vector3 = xf.basis.z; var thin: float = eye.distance_to(q[1]) if foe and foe.sheer() and n.reach(magic._eye(), magic._look(), 40.0) < 39 else 0.0; if thin: q = [foe] + _wall(n, magic._eye(), magic._look())   # 細い輪や光の体は切り抜けて、うしろの岩に跡を残す
			var b := _facing(q[2], side); hit[1] = inv * (q[1] as Vector3 + (b.x * [.15, -.45, .30][i] + b.z * [-.62, .04, .66][i]) * _span(eye, q[1])); var end: Vector3 = hit[1]; hit[2] = Vector3(lerpf(seat.x, end.x, .6), seat.y + [.3, .2, 1.5][i], lerpf(seat.z, end.z, .6) + [3.4, 2.2, 3.0][i]); hit[0] = go + maxf(seat.distance_to(hit[1]) / SPEED, .05); s.hit("swing", xf * seat, p, .45, 1.5 + i * .12)   # どれも横から回り込むが、高さが違う。来た向きが、そのまま切り跡の向きになる
			var prey := [foe]; if thin: prey = [null]; var cut := [foe]; a.at(minf(go + thin / SPEED, hit[0]), func(): _hurt(cut[0], "かけらの刃", [cast[0] if i == 0 else -1, cast[1], cast[2]]))
			a.at(hit[0], func(): m.hide(); _slash(n, cast, prey[0], xf * (hit[1] as Vector3), q[2], i, xf.basis * (hit[1] - hit[2] as Vector3))))
		a.set_meta("f%d" % i, func(now: float) -> void:
			var k := clampf((now - late) / (go - late), 0, 1); k = k * k * (3 - 2 * k)
			if now < go or hit[0] == INF: m.transform = Transform3D(lie.slerp(bank, k), foot.lerp(seat, k) + Vector3.UP * sin(k * PI) * .12)
			else:
				var u := clampf((now - go) / (hit[0] - go), 0, 1); var end: Vector3 = hit[1]; var c: Vector3 = hit[2]; var d := ((c - seat) * (1 - u) + (end - c) * u).normalized()   # 床すれすれに走り、当たる手前で跳ね上がる
				var x := d; var z := (bank.z).slide(x).normalized(); m.transform = Transform3D(Basis(x, z.cross(x), z) * Basis.from_scale(Vector3(1.0 + 1.1 * sin(u * PI), 1, 1) * (1 + u * 1.4)), seat * (1 - u) * (1 - u) + c * 2 * u * (1 - u) + end * u * u))
	_many(a, Fx._keep("close_rock", _rock), _skin(a, n, 1), bits)
	a.each = func(now: float, _dt: float) -> void:
		for i in 3: (a.get_meta("f%d" % i) as Callable).call(now)
		for m in a.get_children(): if m is MeshInstance3D and m.material_override: m.material_override.set_shader_parameter("fade", (1 - smoothstep(3.0, 4.3, now)) if now > .1 else m.material_override.get_shader_parameter("fade"))
# 一枚が当たった。かけらは少なく、飛んで来た向き (way) に、長さも深さも違う切り跡を長く残す
func _slash(n: Nook, cast: Array, foe: Variant, at: Vector3, nor: Vector3, i: int, way: Vector3) -> void:
	if _deaf(foe): _hurt(foe, "かけらの刃", [cast[0] if i == 0 else -1, cast[1], cast[2]]); return
	var up := at.normalized(); var big := _span(magic._eye(), at); var xf := Transform3D(_facing(up, nor), at); var inv := xf.basis.inverse(); var a := _act(n, xf, 20, false); if is_instance_valid(foe): a.cling(foe)
	var out := (inv * nor).normalized(); var across := (inv * way).slide(out).normalized(); if across.length() < .5: across = (out.cross(Vector3.UP) + Vector3.UP * .55).normalized()
	var skin := _mark(a, n, 0, Vector3.ZERO, _facing(out, across), Vector3(big * [3.5, 2.1, 2.8][i], big * 1.3, big * [.62, .36, .48][i]), {"grow": 0.0, "hard": [1.0, .6, .8][i], "air": is_instance_valid(foe) and (foe.sheer() or foe is Umbra)}); var bits := []; var drop := clampf(n.reach(at + nor * .3, -up, 20), .2, 20)
	for k in 12: bits.append(_bit(across * randf_range(-.8, .8) * big, out * randf_range(2, 6) + across * randf_range(1, 5) + _wild() * 1.5, randf_range(.03, .09), 0.0, drop, 1.8))
	_many(a, Fx._keep("close_rock", _rock), _skin(a, n, 1), bits)
	a.each = func(now: float, _dt: float) -> void: skin.set_shader_parameter("grow", minf(now / .09, 1.05)); skin.set_shader_parameter("fade", 1 - smoothstep(17, 20, now))
	g.sound.spells.hit("last_stab" if i == 2 else "stab", at, n.p, .7, n.stuff.tone * (.8 + i * .1)); g.shake = maxf(g.shake, .3); if i == 0: _struck(n, at, 1)
	_hurt(foe, "かけらの刃", [cast[0] if i == 0 else -1, cast[1], cast[2]])

# --- 形 --- どれも頂点の位置だけ。面の向きは、描く時に出す。並びがそろうので、描き方の支度が少なくて済む
static func _solid(faces: Array, v: Array) -> ArrayMesh:
	var all := PackedVector3Array(); for f: Array in faces: for k in range(1, f.size() - 1): all.append(v[f[0]]); all.append(v[f[k]]); all.append(v[f[k + 1]])
	var arr := []; arr.resize(Mesh.ARRAY_MAX); arr[Mesh.ARRAY_VERTEX] = all; var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr); return m
static func _rings(rows: Array, sides: int) -> ArrayMesh:   # rows: [半径, 高さ] を下から
	var v := []; var f := []
	for r: Array in rows: for i in sides: var a := i * TAU / sides; v.append(Vector3(cos(a) * r[0], r[1], sin(a) * r[0]))
	for j in rows.size() - 1: for i in sides: var k := (i + 1) % sides; f.append([j * sides + i, j * sides + k, (j + 1) * sides + k, (j + 1) * sides + i])
	return _solid(f, v)
static func _rock() -> ArrayMesh:
	var t := 1.618; var v := [Vector3(-1, t, 0), Vector3(1, t, 0), Vector3(-1, -t, 0), Vector3(1, -t, 0), Vector3(0, -1, t), Vector3(0, 1, t), Vector3(0, -1, -t), Vector3(0, 1, -t), Vector3(t, 0, -1), Vector3(t, 0, 1), Vector3(-t, 0, -1), Vector3(-t, 0, 1)].map(func(q: Vector3) -> Vector3: return q.normalized())
	return _solid([[0, 11, 5], [0, 5, 1], [0, 1, 7], [0, 7, 10], [0, 10, 11], [1, 5, 9], [5, 11, 4], [11, 10, 2], [10, 7, 6], [7, 1, 8], [3, 9, 4], [3, 4, 2], [3, 2, 6], [3, 6, 8], [3, 8, 9], [4, 9, 5], [2, 4, 11], [6, 2, 10], [8, 6, 7], [9, 8, 1]], v)
static func _spike() -> ArrayMesh: return _rings([[.17, 0.0], [.19, .35], [.15, .76], [.001, 1.0]], 6)
static func _sheet() -> ArrayMesh:
	const N := 12; var v := []; var f := []
	for r in N + 1: for c in N + 1: v.append(Vector3(float(c) / N - .5, 0, float(r) / N - .5))
	for r in N: for c in N: var i := r * (N + 1) + c; f.append([i, i + 1, i + N + 2, i + N + 1])
	return _solid(f, v)
static func _shard() -> ArrayMesh:   # 六角形の板。角の位置は、描く時に隣と分け合ってずらす。まん中の点から扇に開く
	var v := []; var f := []; const WAY := [Vector2(-.5, -.5), Vector2(0, -.5), Vector2(.5, -.5), Vector2(.5, .5), Vector2(0, .5), Vector2(-.5, .5)]
	for q: Array in [[.95, 0.0], [1.0, -.18], [.97, -.7], [.84, -1.0], [1.0, 1.0]]: for c: Vector2 in WAY: v.append(Vector3(c.x * q[0], q[1], c.y * q[0]))
	v.append(Vector3.ZERO); v.append(Vector3(0, 1, 0))
	for i in 6: var k := (i + 1) % 6; f.append([30, i, k]); f.append([31, 24 + i, 24 + k]); for j in 3: f.append([j * 6 + i, (j + 1) * 6 + i, (j + 1) * 6 + k, j * 6 + k])
	return _solid(f, v)
static func _slab() -> ArrayMesh:   # 角の欠けた敷石と、その下の暗がりの板 (y = 1)
	var v := []; for q: Array in [[.47, 0.0], [.5, -.16], [.49, -.7], [.43, -1.0]]: for c: Vector2 in [Vector2(-1, -.9), Vector2(-.92, -1), Vector2(.1, -1), Vector2(.9, -1), Vector2(1, -.93), Vector2(1, .15), Vector2(1, .9), Vector2(.93, 1), Vector2(-.15, 1), Vector2(-.9, 1), Vector2(-1, .92), Vector2(-1, -.1)]: v.append(Vector3(c.x * q[0], q[1], c.y * q[0]))
	var f := [range(12)]; for j in 3: for i in 12: var k := (i + 1) % 12; f.append([j * 12 + i, (j + 1) * 12 + i, (j + 1) * 12 + k, j * 12 + k])
	for c: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]: v.append(Vector3(c.x * .5, 1, c.y * .5))
	f.append([48, 49, 50, 51]); return _solid(f, v)
static func _flake() -> ArrayMesh:   # 割り肌の薄い石。先は尖り、縁ほど薄い。x が進む向き
	var rim := [Vector3(.72, 0, 0), Vector3(.35, .01, .17), Vector3(-.05, -.01, .25), Vector3(-.42, .01, .19), Vector3(-.58, 0, .02), Vector3(-.40, -.01, -.20), Vector3(0, .01, -.26), Vector3(.38, 0, -.15)]; var v := rim.duplicate(); for y: float in [.05, -.05]: for q: Vector3 in rim: v.append(q * .58 + Vector3(0, y, 0))
	var f := [range(8, 16), range(16, 24)]; for i in 8: var k := (i + 1) % 8; f.append([i, k, 8 + k, 8 + i]); f.append([i, k, 16 + k, 16 + i])
	return _solid(f, v)
static func _pipe() -> ArrayMesh: return _rings(range(41).map(func(i: int) -> Array: return [1.0, i / 40.0]), 14)

# 初めて放つ時に止まらないための見本 (prewarm.gd)。石と氷は、種類ごとに描き方が違う。形の並びはどれも同じ
static func kit() -> Node3D:
	var top := Node3D.new(); for kind in 6: _many(top, _rock(), _stone(kind), [[Transform3D(), Color(), Color()]])
	for q: Array in [[BoxMesh.new(), "close_mark"], [_pipe(), "close_water"]]: var m := MeshInstance3D.new(); m.mesh = q[0]; m.material_override = Shape.shader(q[1]); m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; top.add_child(m)
	return top
