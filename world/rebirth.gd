class_name Rebirth extends Node3D
# 壊れた街と大地が、塵と光の粒からゆっくり戻る流れ。星の子として置き、星の座標で働く。戻す技 (magic/magic.gd) が begin を呼ぶ。
# 記録 (Scars) は begin の前に消してあるので、途中でセーブしても戻り終わった扱いになる。ここが持つのは見た目と、当たりを付ける時だけ。
# 建物は、いつもの MultiMesh のまま、材質だけを一時的に戻る途中の姿 (shaders/rebirth.gdshaderinc) に替えて描く。終われば元の材質に返す。

# 流れの時刻。始まってからの秒 (音もここを読む)
const LIFT := 0.0            # 始まり: 瓦礫と塵が浮き上がる
const GROUND := .6           # 地面の穴が埋まりはじめる。GROUND_SEC かけて元の高さへ
const GROUND_SEC := 4.0
const GATHER := 2.0          # 集まる: 塵が建物のあった場所へ流れはじめる (swarm.gdshaderinc と同じ)
const BUILD := 4.6           # 組み上がる: 中心の建物から。WAVE 秒で外まで広がる
const WAVE := 3.6
const GREEN := 8.6           # 木と街灯
const END := 15.0            # 終わり: 最後の明かりがともり、残った塵が消える
const GROW := 3.0            # 木が育つ秒数
const CHIPS := 1800; const PLUMES := 130   # 舞うかけらと、塵の霞の数

class Item:
	var f: Fragile; var town: City; var start: float; var dur: float; var near: bool; var step := 0
var land: Planet
var held := {}               # まだ戻りきっていないものの id → Item
var guests: Callable
var now := 0.0; var _until := 0.0          # 時計と、すべてが済む時刻
var _built: Array[Item] = []; var _queue: Array[Item] = []; var _growing: Array[Item] = []; var _rising: Array[Item] = [];
var _worn := {}              # 材質を替えている形 → 元の材質
var _drawn := {}             # 戻る途中の具合を書きこんだ MultiMesh
var _spots: Array = []       # 確かめ直す範囲 [中心, 半径]
var _guided: Array = []      # 物の側に戻してもらう範囲 [中心, 半径, 始まった時刻, 受け口]
static var _shaders := {}

# 中心から q (0 中心、1 端) の所が、全体の割合 k のときに、どこまで戻っているか。建物と同じく、中心から外へ波のように進む
static func wave(k: float, q: float) -> float: return clampf((k * END - BUILD - WAVE * clampf(q, 0, 1)) / (END - BUILD - WAVE), 0, 1)

func _guide(all := false) -> void:
	for s in _guided:
		var k := 1.0 if all else clampf((now - s[2]) / END, 0, 1)
		for h: Callable in s[3]: if h.is_valid(): h.call(s[0], s[1], k)
		if k >= 1: s[3] = []
	_guided = _guided.filter(func(s): return not s[3].is_empty())

# p の、at から reach 以内の things を戻す。healers は、一緒に戻す物の側の受け口 (Planet.healers)。すでに戻している途中なら、そこへ足す。who は、建物の中に立っていないか確かめる相手 (星の座標。初めが見ている人) を返す
static func begin(p: Planet, at: Vector3, reach: float, things: Array[Fragile], who: Callable, healers: Array[Callable] = []) -> Rebirth:
	var r := p.reborn
	if r == null: r = Rebirth.new(); r.land = p; p.reborn = r; p.add_child(r)
	r.guests = who; r._add(at, things); if not healers.is_empty(): r._guided.append([at, reach, r.now, healers])
	return r

func _add(at: Vector3, things: Array[Fragile]) -> void:
	var far := 60.0; var from := now
	for f in things: if f.building: far = maxf(far, f.pos().distance_to(at))
	var built: Array[Item] = []
	for f in things:
		var it := Item.new(); it.f = f; var d := f.pos().distance_to(at); var q := minf(d / far, 1); held[f.id] = it
		if _solid(f): it.town = _town(f)
		match f.kind:
			Fragile.BUILDING: it.start = from + BUILD + WAVE * q; it.dur = clampf(2.5 + f.top * .035, 2.8, 5.0); built.append(it); _rising.append(it)
			Fragile.LAMP: it.start = from + GREEN + 2.4 * q; it.dur = 1.4
			Fragile.ROCK: it.start = from + GROUND + GROUND_SEC + 2.0 * randf(); it.dur = 1.6
			_: it.start = from + GREEN + (END - GROW - GREEN) * q; it.dur = GROW
		if _solid(f): _queue.append(it); _built.append(it)
		else: it.near = d < 140; _growing.append(it)
	_spots.append([at, things.reduce(func(m, f): return maxf(m, f.pos().distance_to(at)), 0.0)]); _until = from + END
	_scatter(at, built, from)

# 材質を替えて、下から組み上げるもの。木と、野の岩は大きさで育てる
func _town(f: Fragile) -> City: var up := f.at.origin.normalized(); return land.cities.reduce(func(a, b): return a if a.distance(up) <= b.distance(up) else b)
static func _solid(f: Fragile) -> bool: return f.kind == Fragile.BUILDING or f.kind == Fragile.LAMP

func _process(dt: float) -> void:
	now += dt; RenderingServer.global_shader_parameter_set("rebirth", now)
	for it in _queue.slice(0, 24): _show(it)   # 一コマに少しずつ。組み上がるまで間があるので、間に合う
	_queue = _queue.slice(24)
	_lift(); _grow(); _settle(); _guide(now > _until)
	if now > _until: _finish()

# 建物をいつもの場所に描きはじめる。組み上がるまでは、輪郭の光の粒だけが見える
func _show(it: Item) -> void:
	if held.get(it.f.id) != it: return
	_wear(it.f.mesh())
	for m: MultiMesh in it.f.slots: _drawn[m] = true; m.set_instance_custom_data(it.f.index, Color(it.start, it.dur, it.f.mesh().get_aabb().end.y, fmod(it.f.index * .37, 1)))
	it.f.draw(true)

# 瓦礫は静かに浮き上がりながら崩れ、建物が組み上がる前に消える
func _lift() -> void:
	var left: Array[Item] = []
	for i in _rising.size():
		var it := _rising[i]
		if held.get(it.f.id) != it: continue
		if i > 40 and (i + Engine.get_process_frames()) % 4: left.append(it); continue   # 遠いものは飛び飛びに動かす
		var c := it.town; var n: Node3D = c._rubble.get(it.f.id); if n == null: continue
		if not n.has_meta("rest"): n.set_meta("rest", n.scale); n.set_meta("foot", n.position)
		var from := it.start - BUILD; var up := smoothstep(.3, 4.0, now - from); var k := 1 - smoothstep(1.2, it.start - from + .6, now - from)
		if k <= .01: c.clear_rubble(it.f.id); continue
		n.scale = n.get_meta("rest") * Vector3(lerpf(.7, 1, k), k, lerpf(.7, 1, k)); n.position = n.get_meta("foot") + n.position.normalized() * up * 1.5
		left.append(it)
	_rising = left

func _grow() -> void:
	const STEPS := 8   # 遠い木は、この段数で育つ
	var left: Array[Item] = []
	for it in _growing:
		if held.get(it.f.id) != it: continue
		var k := (now - it.start) / it.dur
		if k < 0: left.append(it); continue
		if k >= 1: _release(it); continue
		if it.near: it.f.grow(maxf(smoothstep(0, 1, k), .01))
		elif int(k * STEPS) >= it.step: it.step = int(k * STEPS) + 1; it.f.grow(smoothstep(0, 1, float(it.step) / STEPS))
		left.append(it)
	_growing = left

# 建ち終わったものから当たりを付ける。中に誰かがいれば、出るまで待つ
func _settle() -> void:
	if Engine.get_process_frames() % 6: return
	var who: Array = guests.call(); var left: Array[Item] = []
	for it in _built:
		if held.get(it.f.id) != it: continue
		if now > it.start + it.dur and not (it.f.building and who.any(func(q): return it.f.building.holds(q, 1.2))): _release(it)
		else: left.append(it)
	_built = left
	if _spots.all(func(s): return s[0].distance_to(who[0]) > 3000): hurry()   # 遠くへ離れた

func _release(it: Item) -> void:
	held.erase(it.f.id)
	if it.f.kind == Fragile.BUILDING or it.f.kind == Fragile.LAMP: land.set_broken(it.f, false)
	else: it.f.shown = false; it.f.draw(land.stands(it.f))

# 穴が埋まって、また生えてくる木や岩。流れの終わりなら、その場で出す
func sprout(f: Fragile) -> void:
	if now >= _until: f.draw(true); return
	var it := Item.new(); it.f = f; it.dur = 2.0; it.start = clampf(_until - END + GREEN + randf() * 4, now, _until - it.dur); held[f.id] = it; _growing.append(it)

# 戻る途中のものが、また壊された
func drop(f: Fragile) -> void:
	if not held.has(f.id): return
	held.erase(f.id)
	if not _solid(f): return
	for m: MultiMesh in f.slots: m.set_instance_custom_data(f.index, Color(0, 0, 0, 0))
	_town(f).clear_rubble(f.id)

# いま、すべてを戻り終わったことにする (遠くへ離れた、など)
func hurry() -> void: now = maxf(now, _until)

# 済んだら、材質を一コマに一つの形ずつ返す。中に人が立っている建物だけは、当たりを付けずに待ち続ける
func _finish() -> void:
	for it in _growing: if held.get(it.f.id) == it: _release(it)
	_growing.clear()
	for s in _spots: land.recheck(s[0], s[1])   # 途中で読み直した地形の木も出す
	_spots.clear()
	for it in _queue: _show(it)
	_queue.clear()
	for n in get_children(): n.queue_free()
	for m: MultiMesh in _drawn.keys().slice(0, 4):
		_drawn.erase(m); for i in m.instance_count: m.set_instance_custom_data(i, Color(0, 0, 0, 0))
	if _drawn.is_empty() and not _worn.is_empty(): _bare(_worn.keys()[0])
	if _worn.is_empty() and held.is_empty(): land.reborn = null; queue_free()

func _exit_tree() -> void:
	_guide(true)
	for m in _worn.keys(): _bare(m)
	if land.reborn == self: land.reborn = null

# --- 材質 ---
func _wear(mesh: Mesh) -> void:
	if _worn.has(mesh): return
	var own := range(mesh.get_surface_count()).map(func(i): return mesh.surface_get_material(i)); _worn[mesh] = own
	for i in own.size(): mesh.surface_set_material(i, reborn(own[i], tints(land)))
func _bare(mesh: Mesh) -> void:
	for i in _worn[mesh].size(): mesh.surface_set_material(i, _worn[mesh][i])
	_worn.erase(mesh)

# 戻る途中の姿の材質。元の材質に覚えさせて使い回す
static func reborn(m: Material, tint: Array) -> Material:
	if m == null: return m
	if m.has_meta("reborn"): return m.get_meta("reborn")
	var out: ShaderMaterial
	if m is ShaderMaterial: out = m.duplicate(); out.shader = _shader(m.shader)
	else: out = Shape.shader("pane", {"col": m.albedo_color})
	out.set_shader_parameter("re_dust", tint[0]); out.set_shader_parameter("re_light", tint[1]); m.set_meta("reborn", out)
	return out
static func _shader(s: Shader) -> Shader:
	if not _shaders.has(s): var n := Shader.new(); n.code = s.code.replace('#include "res://shaders/', '#include "').replace('#include "', '#include "res://shaders/').replace("shader_type spatial;", "shader_type spatial;\n#define REBIRTH"); _shaders[s] = n
	return _shaders[s]

# その星の塵の色と、光の色。地球は灰とコンクリートの粉で、光は控えめ。ほかの星は、土と街の灯の色
static func tints(p: Planet) -> Array:
	if p.body.map: return [Vector3(.27, .25, .22), Vector3(.8, .6, .34)]
	var soil: Color = p.body.cols[0].srgb_to_linear(); var lit: Color = Themes.INFO[p.body.theme].get("line", p.body.atmo.lightened(.3)).srgb_to_linear()
	return [Shape.v3(soil.lerp(Color(.3, .3, .3), .25)), Shape.v3(lit) * 1.1]

# 初めて使う瞬間に描き方の支度で止まらないよう、見えない大きさで描き続けておく (core/main.gd の見えない灯りと同じ)
static func warm(cam: Node3D) -> void:
	var tint := [Vector3.ONE * .3, Vector3.ONE * .3]; var parts := []
	for m: Material in [Themes.mat(Color.GRAY), Themes.win(Color.GRAY, Color.WHITE), Themes.glass(Color.WHITE)]: parts.append([Shape.box(1, 1, 1), Transform3D(), reborn(m, tint)])
	for n in [_many(Shape.merge(parts), 1, null), _many(_chip(), 1, _dyed("swarm", tint)), _many(QuadMesh.new(), 1, _dyed("plume", tint))]:
		n.multimesh.set_instance_transform(0, Transform3D(Basis.from_scale(Vector3.ONE * 1e-5), Vector3.ZERO)); n.multimesh.set_instance_custom_data(0, Color(0, 0, 0, 0)); n.position = Vector3(0, 0, -2); cam.add_child(n)

# --- 舞うかけらと塵 ---
static func _chip() -> Mesh: var m := PrismMesh.new(); m.size = Vector3(1, .7, .45); m.left_to_right = .3; return m
static func _dyed(n: String, tint: Array) -> ShaderMaterial: return Shape.shader(n, {"dust": tint[0], "light": tint[1]})
static func _many(mesh: Mesh, n: int, m: Material) -> MultiMeshInstance3D:
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true; mm.mesh = mesh; mm.instance_count = n
	var o := MultiMeshInstance3D.new(); o.multimesh = mm; o.material_override = m; o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; return o

# 建物ごとに、瓦礫から浮いて壁のどこかへはまるかけらを割りふる。近い建物ほど多く。いくらかは行き場がなく、最後に光りながら落ちる
func _scatter(at: Vector3, built: Array[Item], from: float) -> void:
	if built.is_empty(): return
	var eye: Vector3 = guests.call()[0]
	built = built.duplicate(); built.sort_custom(func(a, b): return a.f.pos().distance_squared_to(eye) < b.f.pos().distance_squared_to(eye))
	var share := built.map(func(it): return pow(30.0 + it.f.pos().distance_to(eye), -1.6)); var sum: float = share.reduce(func(a, b): return a + b); var tint := tints(land)
	for kind in 2:
		var n := CHIPS if kind == 0 else PLUMES; var o := _many(_chip() if kind == 0 else QuadMesh.new(), n, _dyed("swarm" if kind == 0 else "plume", tint)); var i := 0; var owed := 0.0; o.multimesh.visible_instance_count = 0; o.custom_aabb = AABB(at - Vector3.ONE * 700, Vector3.ONE * 1400); add_child(o)
		for j in built.size():
			var it := built[j]; owed += n * share[j] / sum; var base := it.f.xf.orthonormalized(); var tall := it.f.top; var wide := it.f.size
			while i < n and i < owed:
				var a := randf() * TAU; var h := randf(); var out := base.basis.x.rotated(base.basis.y, a); var rest := randf() < .2
				var to := base.origin + out * wide * (.85 if kind == 0 else .6) + base.basis.y * tall * h; var foot := base.origin + out.rotated(base.basis.y, randf_range(-.8, .8)) * (wide * randf_range(.3, 1.7) + randf_range(0, 25))
				var due := it.start + it.dur * (.1 + .8 * h) if not rest else maxf(it.start + it.dur, from + END - 5.5) + randf() * 2.0
				if rest: to += out * randf_range(1, 6); foot = to - base.basis.y * (tall * h - .3)
				var size := randf_range(.2, .9) * (1.0 if kind == 0 else 45.0) * (.5 if rest else 1.0)
				o.multimesh.set_instance_transform(i, Transform3D(Basis(foot - to, base.basis.y, base.basis.y * size), to)); o.multimesh.set_instance_custom_data(i, Color(due, randf(), 1.0 if rest else float(randf() < .25) * .7, float(rest))); i += 1
				if i % 90 == 0:   # 一コマに少しずつ並べる。唱えた瞬間に止まらない
					o.multimesh.visible_instance_count = i; await get_tree().process_frame
					if not is_instance_valid(o): return
		o.multimesh.visible_instance_count = i
