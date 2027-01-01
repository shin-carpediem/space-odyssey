class_name Upland
# 滝の崖の後ろと両脇の土地: 崖の高さまで地面を上げて、まわりの斜面へ下ろす。どこから先を上げないか (街・遺構・あけておく所・ほかの遺産) も受け持つ。
# 崖の正面のすぐ奥では上げない。遠くの地面は目が粗く、上げた角が滝の前へはみ出す。そこは cascade.gd の岩がふさぐ
const HIDE := Vector2(26, 44)   # 崖の縁から奥へ、上げ始める所と、上げきる所

# v は滝の節の (x, z)、h は滝つぼの水面から見た元の高さ。上げたあとの高さを返す
static func raised(form: Cascade, keep: Array, v: Vector2, h: float) -> float:
	var rel := v - form.heart; var r := rel.length()
	if r > form.span_out(): return h
	var a := atan2(rel.x, rel.y); var side := form.side(a); var wall := form.face(a, form.lip); var out := form.edge(a) + form.table.x
	r += 26 * Cascade._noise(Vector3(v.x, 3, v.y) * .016) * smoothstep(0, .35, side) * smoothstep(1, .75, r / form.span_out())   # 山肌に、尾根と沢の出入り。崖との境もまっすぐにしない
	var w := 1 - smoothstep(lerpf(wall - HIDE.y, out, side * side), lerpf(wall - HIDE.x, out + form.table.y, pow(side, .9)), r)   # 両脇では、裾を先に広げてから、上の平らな所を広げる
	if w <= 0: return h
	for q: Vector3 in keep: w *= smoothstep(q.z, q.z + 75, v.distance_to(Vector2(q.x, q.y)))
	var land := form.summit(v) + .5 * smoothstep(.1, .5, side); var bank := form.valley(v)
	return lerpf(h + maxf(land - h, 0) * w, land, (1 - bank) * w)   # 川筋だけは、元の地面が高くても掘る

# 上げてはならない所: [x, z, 半径]。あけておく所が決まってから集める
static func kept(p: Planet, n: Node3D) -> Array:
	var all := p.cities.map(func(c): return [c.center * p.R, c.radius + 15]) + p.ruins.map(func(q): return [q.position, 105.0]) + p.spared.map(func(q): return [q.origin, 9.0])
	for q in p.wonders: if q != n: all.append([q.position, q.get_meta("r") + 8.0])
	return all.filter(func(q): return q[0].distance_to(n.position) < 1000).map(func(q): var l: Vector3 = n.basis.inverse() * (q[0] - n.position); return Vector3(l.x, l.z, q[1]))
