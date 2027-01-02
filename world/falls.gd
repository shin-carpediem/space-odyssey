class_name Falls
# 地球の滝を星に置く。滝つぼの水面の高さを決め、そのまわりの地面を掘り、岸を地面になじませる。滝の形そのものは cascade.gd
class Site:   # 置いた滝一つ。地面を作る裏の糸でも読むので、節には尋ねず、ここに写した値を使う
	var node: MeshInstance3D
	var form: Cascade
	var dir: Vector3      # 滝つぼの中心の、星での向き
	var level: float      # 水面の高さ
	var node_dir: Vector3 # 滝の節の、星での向き
	var near: float       # これより向きが近ければ、滝つぼか土手の上
	var land := 2.0       # これより向きが近ければ、上げた土地の上。あけておく所が決まるまでは、どこも上げない
	var keep: Array       # 上げない所 (upland.gd)
	var feet: Array       # 霧の立つ所 (cascade.gd の veil)。星の座標
	var might: float      # 滝の大きさ 0〜1
	var inward: Basis     # 星の向きを滝の節の向きへ直す行列

static var _forms := {}
static func of(who: String) -> Cascade:   # その名の滝の形
	if not _forms.has(who): _forms[who] = Cascades.named(who)
	return _forms[who]

static func skin(n: String, more := {}) -> ShaderMaterial: return Shape.shader(n, {"tex": Planet.detail_tex}.merged(more))   # 模様は、地面と同じ画像から読む
static func disc(r: float) -> ArrayMesh:
	return Cascade.grid(40, 3, func(i: int, j: int) -> Array: return [Vector3(cos(TAU * j / 40), 0, -sin(TAU * j / 40)) * r * i / 3, Color.WHITE, Vector2.ZERO, Vector2.ZERO], true)
static func water(col := Vector3(.035, .15, .14), churn := 1.0, spout := Vector3(19, 29, 0)) -> ShaderMaterial:   # churn: 落ちる水の泡と波の輪。spout: 水の落ちる所の、幅の半分、z、曲がり
	var m := skin("pool", {"col": col, "falls": churn, "spout": spout}); m.render_priority = -2; return m

# 描き方の支度 (Fx.glimpse)。近づくと、四つの描き方がいちどに作り直され、画面が止まる。その手前で、一つずつ間をあけて済ませる。先に四つとも裏で組み立てさせておく (prewarm.gd の marked)
static var _unready := ["cliff", "falls", "pool", "spray"]; static var _asked := false   # まだ支度していない描き方 / 裏に頼んだか
static var _pace := Fx.Pace.new()
static func prepare(p: Planet, eye: Vector3) -> void:   # eye は星の座標
	if _unready.is_empty() or p.pools.all(func(s: Site): return s.node.position.distance_to(eye) > 1800): return
	if not _pace.ready(p.get_process_delta_time()): return
	if not _asked: _asked = true; if Prewarm.able(): _unready = _unready.map(func(q): return q + Prewarm.AHEAD) + _unready
	var next: String = _unready.pop_front(); var sh := next.trim_suffix(Prewarm.AHEAD)
	var n := Fx.part(Fx.glimpse(p.get_viewport().get_camera_3d()), Fx._keep("quad", func(): return QuadMesh.new()), sh, Color.WHITE); n.scale = Vector3.ONE * 1e-5
	if sh == "cliff": n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON   # 影の分も
	if next != sh: n.material_override = Prewarm.marked(n.material_override)

# 場所が決まった滝に、水と崖を付ける。高さの元を滝つぼの水面に置き直す
static func dress(p: Planet, n: MeshInstance3D) -> void:
	var form := of(n.get_meta("name")); var site := Site.new()
	n.basis = n.basis.rotated(n.basis.y, form.turn); var dir := n.position.normalized(); var lows := []
	for i in 60: var q := form.pool + Vector2.from_angle(i * 2.4) * 38 * sqrt(i / 60.0); lows.append(p._plain_height((n.transform * Vector3(q.x, 0, q.y)).normalized()))
	lows.sort(); var level := maxf(lows[20] - form.sink, p.sea + 2)   # 低い側は土手に、高い側は切り通しになる。海辺では海面より高く盛り、海の水を滝つぼに重ねない
	for i in n.mesh.get_surface_count():   # 崖の上と棚は、まわりの地面と同じ雪・土・草で覆う
		var m: ShaderMaterial = n.mesh.surface_get_material(i).duplicate(); m.set_shader_parameter("at", dir * (p.R + level))
		m.set_shader_parameter("arid", maxf(smoothstep(-.2, -.5, p.moisture(dir, p.lowness(level))), smoothstep(p.sea + 7, p.sea + 3, level)) * float(form.green == 0)); m.set_shader_parameter("lush", float(form.green > 0)); m.set_shader_parameter("velvet", float(form.lakes)); m.set_shader_parameter("R", p.R); n.set_surface_override_material(i, m)
	n.position = dir * (p.R + level)
	site.node = n; site.node_dir = dir; site.form = form; site.dir = (n.transform * Vector3(form.pool.x, 0, form.pool.y)).normalized(); site.level = level; site.near = cos((form.reach() + form.bank()) / p.R); site.inward = n.basis.inverse(); p.pools.append(site)
	var wet := form.water()
	for i in wet.size():
		var c := MeshInstance3D.new(); c.mesh = wet[i]; c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; c.sorting_offset = [20, 0, 40][i]; n.add_child(c)
		if i == 2: c.extra_cull_margin = 12; c.visibility_range_end = 900

	var feet := form.veil(); site.feet = feet.map(func(q: Vector3) -> Vector3: return n.transform * q); site.might = form.might(); n.add_child(Lava.plume(feet, 5, [60.0, .5] if form.lakes else [120.0, .95], 1, 0, 0, null if form.lakes else feet[2]))   # 滝の幅いっぱいの霧と、日を背にすると見える虹が、遠くから滝のありかを知らせる
	_plant(p, n, form.grove())

# 崖と岸に茂る木。形は地球の木と同じで、近くと遠くで使い分ける。飾りなので、番号も記録もない
static func _plant(p: Planet, n: Node3D, grove: Array) -> void:
	var near := 75.0 if of(n.get_meta("name")).lakes else NEAR   # 湖の滝では、低い茂みが崖の上に並ぶ。岸からは小さいので粗い形で足り、段に立てば細かい形になる
	for v in (p.tree_forms[0].size() if p.tree_forms else 0):
		var own := grove.filter(func(t): return Flora.form_of(t) == v)
		if own.is_empty(): continue
		for far in 2:
			var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = p.tree_forms[far][v]; mm.instance_count = own.size(); mm.custom_aabb = Planet.same_box(own, p.tree_forms[0][v], p.tree_forms[1][v])
			for i in own.size(): mm.set_instance_transform(i, own[i])
			var c := MultiMeshInstance3D.new(); c.multimesh = mm; c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; n.add_child(c)
			if far: c.visibility_range_begin = near; c.visibility_range_end = 900
			else: c.visibility_range_end = near
const NEAR := 130.0   # 滝の真ん中からの遠さ。箱が滝ぜんぶの大きさで、一度に切り替わる。滝つぼの岸では細かい形になる

# dir が滝つぼのまわりなら [岸から外へ何 m か, 水面の高さ, いちばん深い所の深さ, なじませる幅]。ほかは []
static func pool_at(p: Planet, dir: Vector3) -> Array[float]:
	for q: Site in p.pools:
		if dir.dot(q.dir) < q.near: continue
		var l := q.inward * dir; l *= (p.R + q.level) / l.y; var v := Vector2(l.x, l.z) - q.form.pool; var far := v.length(); var rim := q.form.shore(v)
		return [far - (rim if far > rim else q.form.shore(v, (far / rim) ** 2)), q.level, q.form.deep, q.form.bank()]   # 岸のくねりは、深い所へ行くほど消す。まん中まで続くと、底が星形の尾根になり、低い目からは、尾根の向こうで水の色がまっすぐに切れる
	return []

# 崖の上の川の水面の高さ。川でなければ -INF
static func brook(p: Planet, dir: Vector3) -> float:
	for s: Site in p.pools:
		if dir.dot(s.node_dir) < s.land: continue
		var l := s.inward * dir; var f := s.form; l *= (p.R + s.level) / l.y; var rel := Vector2(l.x, l.z) - f.heart; var r := f._river(l.z)
		if f.front() - l.z < f.stream.x * Cascade.SPRING and absf(l.x - r.x) < f._reach(l.z) and (l.z < f.heart.y or rel.length() < f.face(atan2(rel.x, rel.y), f.lip)): return s.level + r.z
	return -INF

# 滝のまわりの地面を下げる深さ (上げる所では負)。滝つぼを掘り、岸はなだらかな浜にして元の地面へつなぎ、崖の後ろと両脇は崖の高さまで上げる
static func dug(p: Planet, dir: Vector3, gully := 0.0) -> float:   # gully: そこで水がもう削っている深さ
	var q := pool_at(p, dir); var cut := 0.0
	if not q.is_empty() and q[0] <= q[3]:
		var e: float = q[0]; var h := p._plain_height(dir) - gully
		cut = (h - q[1] - (.1 * e - q[2] * smoothstep(0, -20, e) if e < 0 else .13 * e)) * (1 - smoothstep(8, q[3], e))
	for s: Site in p.pools:
		if dir.dot(s.node_dir) < s.land: continue
		var l := s.inward * dir; l *= (p.R + s.level) / l.y; var h := p._plain_height(dir) - gully - cut - s.level
		cut += h - Upland.raised(s.form, s.keep, Vector2(l.x, l.z), h)
	return cut

# 滝つぼとその岸を、掘り下げた深さ。草と花の生え方は、木と岩と同じに、掘る前の地面で決める。低く据えた滝の岸だけが湿って、草と花だらけにならない
static func dredged(p: Planet, dir: Vector3) -> float: return 0.0 if pool_at(p, dir).is_empty() else maxf(dug(p, dir, p.worn(dir)), 0.0)
# 滝のために、崖の後ろの土地を上げた高さ。森か雪かは、雪の色 (terrain.gdshader) と同じに、上げる前の高さで決まる
static func raised(p: Planet, dir: Vector3) -> float: return maxf(-dug(p, dir, p.worn(dir)), 0.0) if p.pools.any(func(s: Site) -> bool: return dir.dot(s.node_dir) >= s.land) else 0.0

# あけておく所が決まったら、崖の後ろの土地を上げる。あけておく所・街・遺構・ほかの遺産の地面は動かさない
static func settle(p: Planet) -> void:
	for s: Site in p.pools: s.keep = Upland.kept(p, s.node)
	var wet := p.pools.filter(func(s): return s.form.green > 0 or absf(s.node_dir.y) > .9).map(func(s): return Vector4(s.node_dir.x, s.node_dir.y, s.node_dir.z, 1 if s.form.green > 0 else -1))
	p.mat.set_shader_parameter("oasis", wet)   # 数は terrain.gdshader の oasis と同じ 3。極地の滝は、雪の野に
	for s: Site in p.pools: s.land = cos((s.form.span_out() + absf(s.form.heart.y)) / p.R)

# しぶきで湿り、草の青い所 (緑の濃い滝のまわり)。色だけに使い、何が生えるかは変えない。pos は星の座標
static func lush(p: Planet, pos: Vector3) -> float:
	var wet := 0.0
	for s: Site in p.pools: if s.form.green > 0: wet = maxf(wet, smoothstep(420, 220, pos.normalized().distance_to(s.node_dir) * p.R))
	return wet
