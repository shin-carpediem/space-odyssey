extends RefCounted
# 方角の矢印 (ui/pointer.gd)。洞窟、石室、外、鳥の上で、正面・背中側・見上げ・岩ごし。 スマホは PHONE=1 ARGS='TOUCH=1'、場面は ARGS='ONLY=洞,外'
var t: ShotStage; var g: Game; var p: Planet
func run(stage: ShotStage) -> void:
	t = stage; await t.start(); g = t.g; p = t.earth
	if t.arg("TOUCH"): for down in [true, false]: var e := InputEventScreenTouch.new(); e.position = Vector2(700, 200); e.pressed = down; Input.parse_input_event(e); await t.frames(2)
	if on("大"): await hall()
	if on("壁"): await wall()
	if on("石"): await crypt()
	if on("外"): await field()
	if on("鳥"): await fly()
	for c in p.caves: if on({"crystal_hall": "氷", "canyon": "峡"}.get(c.song, "-")): await gate(c)
	if on("桃"): await pink()
func on(k: String) -> bool: return t.arg("ONLY") == "" or k in t.arg("ONLY").split(",")
func sun(at: Vector3, high: float) -> void: var up := at.normalized(); var side := up.cross(Vector3.UP).normalized(); g.star.position = p.position + (up * sin(deg_to_rad(high)) + side * cos(deg_to_rad(high))) * 60000
# foot に立ち、to の向きから横へ turn 度、上へ tilt 度そらして見る。どれも星の座標
func see(name: String, foot: Vector3, to: Vector3, turn := 0.0, tilt := 0.0, sec := 1.2) -> void:
	g.walker.place(p.position + foot, g.walker.facing); await t.frames(2); await t.look(to)
	g.walker.facing = g.walker.facing.rotated(foot.normalized(), deg_to_rad(turn)); g.walker.pitch = clampf(g.walker.pitch + deg_to_rad(tilt), -1.4, 1.4)
	await t.secs(sec); await t.shot(name)
func hall() -> void:   # 水晶の大空洞
	var c: Cave = p.caves.filter(func(q): return q.node.get_meta("name") == Grotto.WHERE)[0]; var n := c.node; var tri: TriangleMesh = n.mesh.generate_triangle_mesh(); var spots: Dictionary = n.mesh.get_meta("spots"); var mid: Vector3 = spots.heart
	var on_floor := func(l: Vector3) -> Vector3: var h := tri.intersect_ray(l + Vector3.UP, Vector3.DOWN); return n.transform * (h.position if not h.is_empty() else l)
	var way := Curve3D.new(); for v in c.path.slice(0, -1): way.add_point(Vector3(v.x, v.y, v.z))
	sun(n.position, 38); await t.stand(c.mouth + c.out * 30); await t.secs(3)
	var goal := n.transform * (mid + Vector3.UP * 9)
	await see("大1通路の奥へ", on_floor.call(way.sample_baked(60)), n.transform * way.sample_baked(74), 0, 0, 2); await see("大2正面に見えている", on_floor.call(mid + Vector3(0, 1, -26)), goal)
	await see("大3背中側", on_floor.call(mid + Vector3(0, 1, -26)), goal, 172); await see("大4右にいる", on_floor.call(mid + Vector3(0, 1, -26)), goal, 80); await see("大5真上", on_floor.call(mid + Vector3(1, 1, 2)), n.transform * (mid + Vector3(10, 1, 20)))
func wall() -> void:   # 息をする壁
	var c: Cave = p.caves.filter(func(q): return q.song == "canyon")[0]; var n := c.node; var end := c.path[-1]; var back := Vector3(end.x, end.y, end.z)
	sun(n.position, 50); await t.stand(c.mouth + c.out * 20); await t.secs(3); var foot := func(l: Vector3) -> Vector3: var q := n.transform * l; return q.normalized() * (p.R + p.deck(q.normalized(), q.length()))
	var i := c.path.size() / 2; var mid := Vector3(c.path[i].x, c.path[i].y, c.path[i].z)
	await see("壁1道の途中", foot.call(mid), n.transform * (back + Vector3.UP * 3), 0, 0, 2); await see("壁2部屋の背中側", foot.call(back + Vector3(0, 0, 8)), n.transform * back, 165); await see("壁3部屋の奥を見る", foot.call(back + Vector3(0, 0, 8)), n.transform * back)
func crypt() -> void:
	var n: Node3D = p.ruins[0]; g.monsters._back.clear(); sun(n.position, 45); await t.stand(n.position + n.basis.z * 60); await t.secs(2)
	var heart := n.position + n.basis.y * 8
	for q in [["石1正面", 0, 0], ["石2背中側", 175, 0], ["石3左にいる", -70, 0], ["石4見上げ", 0, -70], ["石5見下ろし", 0, 70]]: await see(q[0], n.position + n.basis.z * 25, heart, q[1], q[2])
func field() -> void:
	var n: Node3D = p.ruins[0]; var up := n.basis.y; sun(n.position, 45)
	await see("外1草原の遠く", n.position + n.basis.z * 700 + n.basis.x * 200, n.position + up * 60, 0, 6, 4); await see("外2草原の右", n.position + n.basis.z * 700 + n.basis.x * 200, n.position, 75, 15, 2)
	await see("外3石室のうら", n.position - n.basis.z * 75, n.position + up * 8, 0, 0, 3); await see("外4着いた", n.position + n.basis.z * 90, n.position + up * 8, 0, 0, 2); await see("外5着いて背中側", n.position + n.basis.z * 90, n.position + up * 8, 160)
	var d := t.meadow(p, Vector3(.45, .88, .1).normalized()); sun(d, 60); var to := Pointer.way(p, d * (p.R + p.ground(d) + 2), nearest(d)); await see("外6雪", d * (p.R + p.ground(d)), d * (p.R + p.ground(d) + 1.7) + to * 50, 60, -12, 5); await see("外7雪の正面", d * (p.R + p.ground(d)), d * (p.R + p.ground(d) + 1.7) + to * 50, 0, -6, 2)
	var q: City = p.cities[0]; d = q.center; await see("外8街の中", d * (p.R + p.ground(d)), d * p.R * 1.01 + d.cross(Vector3.UP) * 300, 0, 0, 5)
func pink() -> void:   # 桃色に光る背景で読めるか
	var n: Node3D = p.ruins[0]; var far := n.position + n.basis.z * 400; var back := ColorRect.new(); back.color = Color(1, .45, .78); g.hud.add_child(back); g.hud.move_child(back, 0); back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await see("桃1遺構", far, n.position, 90); await see("桃2敵", n.position + n.basis.z * 25, n.position, 120); back.free()
func nearest(d: Vector3) -> Vector3: return g.monsters.lairs(p).reduce(func(a, b): return a if a[0].normalized().dot(d) > b[0].normalized().dot(d) else b)[0]
func gate(c: Cave) -> void:   # 洞窟の入口のそと。離れて正面、離れて横、うら、着いた所
	var k: String = {"crystal_hall": "氷", "canyon": "峡"}[c.song]; sun(c.mouth, 50); var foot := func(far: float) -> Vector3: var d := (c.mouth + c.out * far).normalized(); return d * (p.R + p.wade(d))
	await t.stand(foot.call(300.0)); await t.secs(4); await see(k + "1離れて正面", foot.call(300.0), c.mouth, 0, 0, 3); await see(k + "2離れて横を向く", foot.call(300.0), c.mouth, 70); await see(k + "3うら", foot.call(-220.0), c.mouth, 0, 0, 3); await see(k + "4着いた", foot.call(28.0), c.mouth, 0, 0, 3)
func fly() -> void:
	var n: Node3D = p.ruins[0]; var d := (n.position + n.basis.z * 1500).normalized(); sun(d, 45); await t.land(p, d) if g.mode == Game.Mode.FLY else t.stand(d * p.R); await t.boarded()
	for q in [["鳥1前の遠く", 0.0], ["鳥2左", -80.0], ["鳥3背中側", 170.0]]:
		await t.fly_at(p, d, 260); var up := d; var f := (n.position - d * p.R).slide(up).normalized().rotated(up, deg_to_rad(q[1])); g.bird.basis = Basis.looking_at((f - up * .12).normalized(), up); await t.secs(2.5); await t.shot(q[0])
