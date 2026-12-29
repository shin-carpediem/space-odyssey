class_name Falls
# 地球の滝を星に置く。滝つぼの水面の高さを決め、そのまわりの地面を掘り、岸を地面になじませる。滝の形そのものは cascade.gd
class Site:   # 置いた滝一つ。地面を作る裏の糸でも読むので、節には尋ねず、ここに写した値を使う
	var node: MeshInstance3D
	var form: Cascade
	var dir: Vector3      # 滝つぼの中心の、星での向き
	var level: float      # 水面の高さ
	var near: float       # これより向きが近ければ、滝つぼか土手の上
	var inward: Basis     # 星の向きを滝の節の向きへ直す行列

static var _forms := {}
static func of(who: String) -> Cascade:   # その名の滝の形
	if not _forms.has(who): _forms[who] = Cascade.named(who)
	return _forms[who]

static func skin(n: String, more := {}) -> ShaderMaterial: return Shape.shader(n, {"tex": Planet.detail_tex}.merged(more))   # 模様は、地面と同じ画像から読む
static func disc(r: float) -> ArrayMesh:
	return Cascade.grid(40, 3, func(i: int, j: int) -> Array: return [Vector3(cos(TAU * j / 40), 0, -sin(TAU * j / 40)) * r * i / 3, Color.WHITE, Vector2.ZERO, Vector2.ZERO], true)
static func water(col := Vector3(.035, .15, .14), churn := 1.0, spout := Vector3(19, 29, 0)) -> ShaderMaterial:   # churn: 落ちる水の泡と波の輪。spout: 水の落ちる所の、幅の半分、z、曲がり
	var m := skin("pool", {"col": col, "falls": churn, "spout": spout}); m.render_priority = -2; return m

# 場所が決まった滝に、水と崖を付ける。高さの元を滝つぼの水面に置き直す
static func dress(p: Planet, n: MeshInstance3D) -> void:
	var form := of(n.get_meta("name")); var site := Site.new()
	var dir := n.position.normalized(); var lows := []
	for i in 60: var q := form.pool + Vector2.from_angle(i * 2.4) * 38 * sqrt(i / 60.0); lows.append(p._plain_height((n.transform * Vector3(q.x, 0, q.y)).normalized()))
	lows.sort(); var level := maxf(lows[20], p.sea + 2)   # 低い側は土手に、高い側は切り通しになる。海辺では海面より高く盛り、海の水を滝つぼに重ねない
	for i in n.mesh.get_surface_count():   # 崖の上と棚は、まわりの地面と同じ雪・土・草で覆う
		var m: ShaderMaterial = n.mesh.surface_get_material(i).duplicate(); m.set_shader_parameter("at", dir * (p.R + level))
		m.set_shader_parameter("arid", maxf(smoothstep(-.2, -.5, p.moisture(dir, p.lowness(level))), smoothstep(p.sea + 7, p.sea + 3, level))); n.set_surface_override_material(i, m)
	n.position = dir * (p.R + level)
	site.node = n; site.form = form; site.dir = (n.transform * Vector3(form.pool.x, 0, form.pool.y)).normalized(); site.level = level; site.near = cos((form.reach() + form.bank()) / p.R); site.inward = n.basis.inverse(); p.pools.append(site)
	var wet := form.water()
	for i in wet.size():
		var c := MeshInstance3D.new(); c.mesh = wet[i]; c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; c.sorting_offset = [20, 0, 40][i]; n.add_child(c)
		if i == 2: c.extra_cull_margin = 12; c.visibility_range_end = 900

# dir が滝つぼのまわりなら [岸から外へ何 m か, 水面の高さ, いちばん深い所の深さ, なじませる幅]。ほかは []
static func pool_at(p: Planet, dir: Vector3) -> Array[float]:
	for q: Site in p.pools:
		if dir.dot(q.dir) < q.near: continue
		var l := q.inward * dir; l *= (p.R + q.level) / l.y; var v := Vector2(l.x, l.z) - q.form.pool; return [v.length() - q.form.shore(v), q.level, q.form.deep, q.form.bank()]
	return []

# 滝つぼを掘る深さ。岸はなだらかな浜にして、土手や切り通しから元の地面へつなぐ
static func dug(p: Planet, dir: Vector3, gully := 0.0) -> float:   # gully: そこで水がもう削っている深さ
	var q := pool_at(p, dir)
	if q.is_empty() or q[0] > q[3]: return 0.0
	var e: float = q[0]; var h := p._plain_height(dir) - gully
	return (h - q[1] - (.1 * e - q[2] * smoothstep(0, -20, e) if e < 0 else .13 * e)) * (1 - smoothstep(8, q[3], e))

# 崖と大岩から押し戻す。pos は星の座標
static func push_out(p: Planet, pos: Vector3, margin: float) -> Vector3:
	for q: Site in p.pools:
		if pos.distance_squared_to(q.node.position) < 32400: var l := q.node.basis.inverse() * (pos - q.node.position); var to := q.form.push_out(l, margin); return q.node.position + q.node.basis * to if to != l else pos
	return pos
