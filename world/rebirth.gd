class_name Rebirth extends Node3D
# 壊れた木、岩、大地が、塵と光の粒からゆっくり戻る流れ。星の子として置き、星の座標で働く。戻す技 (magic/magic.gd) が begin を呼ぶ。
# 記録 (Scars) は begin の前に消してあるので、途中でセーブしても戻り終わった扱いになる。ここが持つのは見た目だけ。
# 目の前の木と岩は、戻る間だけ一つずつ別に描き、下から組み上げる (shaders/rebirth.gdshaderinc)。遠いものは大きさで育てる。

# 流れの時刻。始まってからの秒 (音もここを読む)
const GROUND := .6           # 地面の穴が埋まりはじめる。GROUND_SEC かけて元の高さへ
const GROUND_SEC := 4.0
const GATHER := 2.0          # 集まる: 塵が、物のあった場所へ流れはじめる (swarm.gdshaderinc と同じ)
const BUILD := 4.6           # 組み上がる: 中心から外へ
const WAVE := 3.6            # つながれた物 (Planet.healers) へ、波が外まで届く秒
const END := 15.0            # 終わり: 残った塵が消える
const GROW := 4.5            # 一つが戻る秒数
const SOLO := 24             # 組み上がって見せる、目の前の木と岩の数
const HINT := 2.6            # 組み上がる前に、形を縁どる光の粒が見える秒 (rebirth.gdshaderinc と同じ)
const CHIPS := 1800; const PLUMES := 130   # 舞うかけらと、塵の霞の数

class Item:
	var f: Fragile; var start := INF; var dur := GROW; var near: bool; var close := false; var solo: MeshInstance3D; var step := 0
var land: Planet
var held := {}               # まだ戻りきっていないものの id → Item
var eye: Callable            # 見ている人の所 (星の座標)
var now := 0.0; var _until := 0.0          # 時計と、すべてが済む時刻
var _growing: Array[Item] = []
var _later: Array[Callable] = []   # 唱えたあと、一コマに一つずつ進める支度
var _spots: Array = []       # 確かめ直す範囲 [中心, 半径]
var _guided: Array = []      # 物の側に戻してもらう範囲 [中心, 半径, 始まった時刻, 受け口]
static var _shaders := {}

# 中心から q (0 中心、1 端) の所が、全体の割合 k のときに、どこまで戻っているか。中心から外へ波のように進む
static func wave(k: float, q: float) -> float: return clampf((k * END - BUILD - WAVE * clampf(q, 0, 1)) / (END - BUILD - WAVE), 0, 1)

func _guide(all := false) -> void:
	for s in _guided:
		var k := 1.0 if all else clampf((now - s[2]) / END, 0, 1)
		for h: Callable in s[3]: if h.is_valid(): h.call(s[0], s[1], k)
		if k >= 1: s[3] = []
	_guided = _guided.filter(func(s): return not s[3].is_empty())

# p の、at から reach 以内の things を戻す。healers は、一緒に戻す物の側の受け口 (Planet.healers)。すでに戻している途中なら、そこへ足す
static func begin(p: Planet, at: Vector3, reach: float, things: Array[Fragile], who: Callable, healers: Array[Callable] = []) -> Rebirth:
	var r := p.reborn
	if r == null: r = Rebirth.new(); r.land = p; p.reborn = r; p.add_child(r)
	r.eye = who; r._add(at, things); p.stumps.clear_near(at, reach); if not healers.is_empty(): r._guided.append([at, reach, r.now, healers])
	return r

# 戻す物をすぐに引き受け (隠れたままにする)、手間のかかる時刻決めと並べ替えは、次のコマから少しずつ。粒が集まりだすのは GATHER 秒後なので、間に合う
func _add(at: Vector3, things: Array[Fragile]) -> void:
	const STEP := 700   # 一コマに時刻を決める数
	var from := now; _until = from + END; var spot := [at, 0.0]; _spots.append(spot); var fresh: Array[Item] = []; var far := 60.0
	for f in things:
		if f.kind == Fragile.BUILDING or f.kind == Fragile.LAMP: land.set_broken(f, false); continue   # 街は技では壊れないので、流れには入れない
		var it := Item.new(); it.f = f; held[f.id] = it; fresh.append(it)
		if far < 400: far = minf(maxf(far, f.pos().distance_to(at)), 400)
	for i in range(0, fresh.size(), STEP): _later.append(_time.bind(fresh.slice(i, i + STEP), spot, from, far))
	_later.append(_gather.bind(fresh, at, from))

func _time(some: Array[Item], spot: Array, from: float, far: float) -> void:
	for it in some:
		var d := it.f.pos().distance_to(spot[0]); spot[1] = maxf(spot[1], d); it.near = d < 140
		it.start = from + BUILD + (END - 1.5 - GROW - BUILD) * (sqrt(minf(d / far, 1)) * .7 + randf() * .3); _growing.append(it)   # 目の前でも、一つずつ間をおいて

func _gather(fresh: Array[Item], at: Vector3, from: float) -> void:
	var early := INF; var me: Vector3 = eye.call(); var dist := PackedFloat32Array()   # いちばん早い一つが、ちょうど BUILD から組み上がる。音と合わせるため
	for it in fresh: early = minf(early, it.start); dist.append(it.f.pos().distance_to(me))
	for it in fresh: it.start -= early - from - BUILD
	var seen: Array[Item] = []; var n := 0   # 見えている木と岩。粒は、目に近いものほど多く集まる
	for i in Planet.nearest(dist).slice(0, 160):
		if dist[i] >= 420: break
		var it := fresh[i]; seen.append(it)
		if n < SOLO and dist[i] < 220 and _fits(it.f.mesh()): it.close = true; n += 1
	_scatter(at, seen, land.craters.filter(func(c): return c.goal == 0), from, me)

func _process(dt: float) -> void:
	now += dt; RenderingServer.global_shader_parameter_set("rebirth", now)
	if not _later.is_empty(): _later.pop_front().call()
	_grow(); _guide(now > _until)
	if Engine.get_process_frames() % 6 == 0 and _spots.all(func(s): return s[0].distance_to(eye.call()) > 3000): hurry()   # 遠くへ離れた
	if now > _until: _finish()

func _grow() -> void:
	const STEPS := 8   # 遠い木は、この段数で育つ
	var left: Array[Item] = []
	for it in _growing:
		if held.get(it.f.id) != it: continue
		var k := (now - it.start) / it.dur
		if it.close: _single(it)
		if k < 0: left.append(it); continue
		if k >= 1: _release(it); continue
		if it.close: pass
		elif it.near: it.f.grow(maxf(smoothstep(0, 1, k), .01))
		elif int(k * STEPS) >= it.step: it.step = int(k * STEPS) + 1; it.f.grow(smoothstep(0, 1, float(it.step) / STEPS))
		left.append(it)
	_growing = left

# 目の前の木と岩。形を縁どる光の粒から、下から上へ組み上がる。その間は、いつもの MultiMesh の側は隠れたまま
func _single(it: Item) -> void:
	if now < it.start - HINT: return
	if it.solo == null:
		var mesh := it.f.mesh(); var box := mesh.get_aabb(); var tint := tints(land); it.solo = MeshInstance3D.new(); it.solo.mesh = mesh; add_child(it.solo)
		for i in mesh.get_surface_count():
			var m: ShaderMaterial = reborn(mesh.surface_get_material(i), tint).duplicate(); it.solo.set_surface_override_material(i, m)
			var own := {"re_one": Vector4(it.start, it.dur / 1.45, box.end.y, randf()), "re_dust": tint[0], "re_light": tint[1], "reach": 0.0, "dent_n": 0, "trench_n": 0}   # 葉は幹より遅れて育つので、その分だけ早く済ませる
			for k in own: m.set_shader_parameter(k, own[k])
	it.solo.transform = it.f.xf   # 地面が埋まる間は、一緒に上がる

func _release(it: Item) -> void:
	held.erase(it.f.id); if it.solo: it.solo.queue_free()
	it.f.shown = false; it.f.draw(land.stands(it.f)); land.root(it.f)

# 穴が埋まって、また生えてくる木や岩。流れの終わりなら、その場で出す
func sprout(f: Fragile) -> void:
	if now >= _until: f.draw(true); return
	var it := Item.new(); it.f = f; it.dur = 2.0; it.start = clampf(_until - END + BUILD + 4 + randf() * 4, now, _until - it.dur); held[f.id] = it; _growing.append(it)

# 戻る途中のものが、また壊された
func drop(f: Fragile) -> void:
	if not held.has(f.id): return
	if held[f.id].solo: held[f.id].solo.queue_free()
	held.erase(f.id)

# いま、すべてを戻り終わったことにする (遠くへ離れた、など)
func hurry() -> void: now = maxf(now, _until)

func _finish() -> void:
	while not _later.is_empty(): _later.pop_front().call()
	for it in _growing: if held.get(it.f.id) == it: _release(it)
	for s in _spots: land.recheck(s[0], s[1])   # 途中で読み直した地形の木も出す
	land.reborn = null; queue_free()

func _exit_tree() -> void:
	_guide(true)
	if land.reborn == self: land.reborn = null

# --- 材質 ---
# 戻る途中の姿の材質。元の材質に覚えさせて使い回す
static func reborn(m: ShaderMaterial, tint: Array) -> ShaderMaterial:
	if m.has_meta("reborn"): return m.get_meta("reborn")
	var out: ShaderMaterial = m.duplicate(); out.shader = _shader(m.shader)
	out.set_shader_parameter("re_dust", tint[0]); out.set_shader_parameter("re_light", tint[1]); m.set_meta("reborn", out)
	return out
static func _shader(s: Shader) -> Shader:
	if not _shaders.has(s): var n := Shader.new(); n.code = s.code.replace('#include "res://shaders/', '#include "').replace('#include "', '#include "res://shaders/').replace("shader_type spatial;", "shader_type spatial;\n#define REBIRTH"); _shaders[s] = n
	return _shaders[s]

# 組み上げて見せられる形か (水晶の星の岩などは、大きさで育てる)
static func _fits(mesh: Mesh) -> bool: return range(mesh.get_surface_count()).all(func(i): var m := mesh.surface_get_material(i) as ShaderMaterial; return m != null and "REBIRTH" in m.shader.code)

# その星の塵の色と、光の色。地球は腐葉土と木の粉、若葉の光。ほかの星は、土の色
static func tints(p: Planet) -> Array:
	if p.body.map: return [Vector3(.2, .145, .085), Vector3(.34, .36, .13)]
	var soil: Color = p.body.cols[0].srgb_to_linear()
	return [Shape.v3(soil.lerp(Color(.12, .12, .12), .4)), Shape.v3(soil.lerp(Color.WHITE, .3)) * .5]

# 描き方の支度 (Fx.glimpse)
static func warm(cam: Node3D) -> void:
	var root := Fx.glimpse(cam); var tint := [Vector3.ONE * .3, Vector3.ONE * .3]
	for m: Material in [Themes.mat(Color.GRAY), Flora.leaf(Color.GREEN)]: var o := MeshInstance3D.new(); o.mesh = Shape.box(1, 1, 1); o.material_override = reborn(m, tint); o.scale = Vector3.ONE * 1e-5; root.add_child(o)   # 影を描く版の支度も要るので、影も落とす
	for n in [_many(_chip(), 1, _dyed("swarm", tint)), _many(QuadMesh.new(), 1, _dyed("plume", tint))]:
		n.multimesh.set_instance_transform(0, Transform3D(Basis.from_scale(Vector3.ONE * 1e-5), Vector3.ZERO)); n.multimesh.set_instance_custom_data(0, Color(0, 0, 0, 0)); root.add_child(n)
	Fx.circle(root, Vector3.ZERO, Vector3.BACK, 1e-5, Color.BLACK, 0, 1e9)   # 陣

# --- 舞うかけらと塵 ---
# 大きな物の欠け (Breakage.gather) へ、外の宙から塵と光を集める。spots は [中心, 外向き, 半径, 流れの中心からの割合]。欠けが段ごとに浅くなる間ずっと、かけらがはまりつづける
func gather(spots: Array, k: float) -> void:
	var from := now - k * END; var tint := tints(land); var box := AABB(spots[0][0], Vector3.ZERO)
	for s in spots: box = box.expand(s[0])
	for kind in 2:
		var n := mini(spots.size() * (60 if kind == 0 else 6), CHIPS / 2 if kind == 0 else PLUMES / 2); var o := _many(_chip() if kind == 0 else QuadMesh.new(), n, _dyed("swarm" if kind == 0 else "plume", tint)); o.multimesh.visible_instance_count = 0; o.custom_aabb = box.grow(120); add_child(o)
		for i in n:
			var s: Array = spots[i % spots.size()]; var r: float = s[2]; var up := Vector3(s[0]).normalized(); var any := Vector3(randf() - .5, randf() - .5, randf() - .5) * 2; var to: Vector3 = s[0] + any * r * .7; var off: Vector3 = s[1] * r * randf_range(.8, 2.0) + any.cross(s[1]) * r - up * r * randf() + s[1] * 3
			var size := randf_range(.2, .9) * .45 * clampf(r / 4, 1, 4) if kind == 0 else randf_range(.5, 1) * clampf(r * 2, 8, 30); var rest := randf() < .15
			var due := from + BUILD + WAVE * float(s[3]) + randf() * (END - BUILD - WAVE) if not rest else from + END - 5.5 + randf() * 2
			o.multimesh.set_instance_transform(i, Transform3D(Basis(off, up, up * size), to)); o.multimesh.set_instance_custom_data(i, Color(due, randf(), 1.0 if rest else float(randf() < .3) * .7, float(rest)))
			if i % 90 == 89:   # 一コマに少しずつ (_scatter と同じ)
				o.multimesh.visible_instance_count = i + 1; await get_tree().process_frame
				if not is_instance_valid(o): return
		o.multimesh.visible_instance_count = n

static func _chip() -> Mesh: var m := PrismMesh.new(); m.size = Vector3(1, .7, .45); m.left_to_right = .3; return m
static func _dyed(n: String, tint: Array) -> ShaderMaterial: return Shape.shader(n, {"dust": tint[0], "light": tint[1]})
static func _many(mesh: Mesh, n: int, m: Material) -> MultiMeshInstance3D:
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true; mm.mesh = mesh; mm.instance_count = n
	var o := MultiMeshInstance3D.new(); o.multimesh = mm; o.material_override = m; o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; return o

# 戻る物ごとに、足もとから浮いて、その形のどこかへはまるかけらを割りふる。近い物ほど多く。いくらかは行き場がなく、最後に光りながら落ちる。pits は埋まっていく穴で、まわりの土が流れこむ
func _scatter(at: Vector3, items: Array[Item], pits: Array, from: float, me: Vector3) -> void:
	if items.is_empty() and pits.is_empty(): return
	var share := items.map(func(it): return pow(30.0 + it.f.pos().distance_to(me), -1.6)); var sum: float = share.reduce(func(a, b): return a + b, 0.0); var tint := tints(land)
	for kind in 2:
		var n := CHIPS if kind == 0 else PLUMES; var o := _many(_chip() if kind == 0 else QuadMesh.new(), n, _dyed("swarm" if kind == 0 else "plume", tint)); var i := 0; o.multimesh.visible_instance_count = 0; o.custom_aabb = AABB(at - Vector3.ONE * 700, Vector3.ONE * 1400); add_child(o)
		var soil := 0 if pits.is_empty() else n if items.is_empty() else n / 3; var owed := float(soil); var j := -1; var it: Item; var base: Transform3D; var tall := 0.0; var wide := 0.0
		while i < n:
			var size := randf_range(.2, .9) * (.45 if kind == 0 else 25.0); var to: Vector3; var foot: Vector3; var up: Vector3; var due: float; var rest := false
			if i < soil:
				var c: Planet.Crater = pits.pick_random(); up = me.normalized() + me.normalized().cross(Vector3(.3, .8, .52)).normalized().rotated(me.normalized(), randf() * TAU) * randf() * 160 / land.R
				var core := c.core(up); up = (core + (up - core).limit_length(c.r * .95 / land.R)).normalized(); to = up * (land.R + land.natural_height(up)); foot = to + (to - core * to.length()).normalized() * randf_range(8, 40); due = from + randf_range(3.4, GROUND + GROUND_SEC + 1)
			else:
				while j < items.size() - 1 and i >= owed:
					j += 1; it = items[j]; owed += (n - soil) * share[j] / sum; base = it.f.xf.orthonormalized()
					var box := it.f.mesh().get_aabb(); var k := it.f.at.basis.get_scale().x; tall = box.end.y * k; wide = box.size.x * .4 * k
				var a := randf() * TAU; var h := randf(); var out := base.basis.x.rotated(base.basis.y, a); up = base.basis.y; rest = randf() < .2
				to = base.origin + out * wide * (.85 if kind == 0 else .6) + up * tall * h; foot = base.origin + out.rotated(up, randf_range(-.8, .8)) * (wide * randf_range(.3, 1.7) + randf_range(0, 25))
				due = it.start + it.dur * (.1 + .8 * h) if not rest else maxf(it.start + it.dur, from + END - 5.5) + randf() * 2.0
				if rest: to += out * randf_range(1, 6); foot = to - up * (tall * h - .3); size *= .5
			o.multimesh.set_instance_transform(i, Transform3D(Basis(foot - to, up, up * size), to)); o.multimesh.set_instance_custom_data(i, Color(due, randf(), 1.0 if rest else float(randf() < .25) * .7, float(rest))); i += 1
			if i % 90 == 0:   # 一コマに少しずつ並べる。唱えた瞬間に止まらない
				o.multimesh.visible_instance_count = i; await get_tree().process_frame
				if not is_instance_valid(o): return
		o.multimesh.visible_instance_count = i
