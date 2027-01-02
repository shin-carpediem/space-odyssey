extends "res://tests/base.gd"
# 自然遺産に、歩いて登り、反対側へ下りる。見えている面と足がいつも合っていることを、一コマずつ確かめる
const STEP := 1 / 60.0
var frame := 0
var p: Planet

# 長いので 3 本に分ける。場所は並びの順に、偶数番目をここ、奇数番目を climb_odd.gd で歩くので、場所を足しても必ずどちらかに入る。climb_wedge.gd は「出っぱりの下」だけ
func part() -> int: return 0

# 見えている面。立つ面の仕組みとは別に、葉と水を除いたメッシュから直に作る
func seen_mesh(n: MeshInstance3D) -> TriangleMesh:
	var am := ArrayMesh.new()
	for i in n.mesh.get_surface_count():
		if not n.mesh.surface_get_material(i).shader.resource_path.get_file() in ["leaf.gdshader", "pool.gdshader"]: am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, n.mesh.surface_get_arrays(i))
	return am.generate_triangle_mesh()

func run() -> void:
	p = Planet.new(); p.setup(Galaxy.earth(), 1); p.position = Vector3.ZERO
	check(p.rocks.rocks.all(func(q): return q._mesh == null and q._job < 0), "星を作っただけでは、岩の面を読まない (tests/underfoot.gd)")
	Walker.clock = func() -> float: return frame * 1000.0 / 60   # 揺れもコマ数で進め、いつも同じ結果にする
	var kinds := {}; var walked := 0; var only := OS.get_environment("CLIMB")
	for n in p.wonders:
		var kind: String = Wonders.kind_of(n); if only != "" and not kind in only.split(",") and not n.get_meta("name") in only.split(","): continue
		kinds[kind] = true; if only == "" and p.wonders.find(n) % 2 != part(): continue
		walked += 1; title = "%s %s" % [kind, n.get_meta("name")]
		if OS.get_environment("LEDGES") != "1": cross(n, kind, false); cross(n, kind, true); fall(n); ram(n); clear(n)
		if kind == "滝" and OS.get_environment("LEDGES") != "0": ledges(n)   # 手元では二つに分けて動かせる
	if only == "" and part() < 2: check(kinds.size() == 14 and p.wonders.size() == 24 and walked == (24 + 1 - part()) / 2, "すべての種類と場所 (%d 種類、%d か所のうち %d か所)" % [kinds.size(), p.wonders.size(), walked])
	if only == "" and part() == 0 or only == "形が変わる": reshape()
	if only == "" and part() == 0 or only == "急に近づく": rush()
	if only == "" and part() == 0 or only == "谷": gorge()
	if only == "" and part() == 2 or only == "出っぱりの下": wedge()
	p.rocks.drop(); p.free()

# 高い所から落ちても、全力で走って飛び出しても、面を突き抜けない
func fall(n: MeshInstance3D) -> void:
	var tri := seen_mesh(n); var inv := n.transform.affine_inverse(); var deep := 0.0; var landed := 0; var x := n.basis.x; var up0 := n.position.normalized()
	for i in 12:
		var side := x.rotated(up0, i * 2.4); var dir := (n.position + side * i * 5).normalized(); var w := Walker.new(); w.place(dir * (n.position.length() + n.mesh.get_aabb().end.y + 40), side); w.grounded = false; w.rise = -60.0 if i & 1 else 0.0; w.vel = side * 15
		for f in 900:
			w.step(p, Vector2.ZERO, Vector2(0, 1 if i % 3 else -1), true, STEP)
			var up := w.pos.normalized(); var r := w.pos.length(); var hit := tri.intersect_ray(inv * (up * (r + 1.7)), inv.basis * -up)
			if not hit.is_empty(): deep = maxf(deep, ((n.transform * (hit.position as Vector3)).length() - r - (1.2 if Wonders.kind_of(n) in ["石灰棚", "熱水泉"] else 0.0)) * absf((n.basis * (hit.normal as Vector3)).dot(up)))
			if w.grounded: landed += 1; if f > 420: break
	check(landed > 12 and deep < .06, "落ちても、走って飛び出しても、面を突き抜けない (%.2f m)" % deep)

# 速く飛ぶ鳥が、どの向きから当たっても、岩の中へ入らない
func ram(n: MeshInstance3D) -> void:
	var tri := seen_mesh(n); var inv := n.transform.affine_inverse(); var top: float = n.mesh.get_aabb().end.y; var through := 0; var hits := 0
	for i in 40:
		var side := n.basis.x.rotated(n.basis.y, i * TAU / 40); var h := top * (.15 + .8 * (i % 5) / 5.0); var at := n.position + side * 220 + n.basis.y * h; var way := (-side * 220 - n.basis.y * h * .3).normalized()
		for f in 90:
			var to := p.rocks.glide(at, at + way * 5, 3.0)   # 秒速 300m
			if to.distance_to(at + way * 5) > .01: hits += 1
			if not tri.intersect_segment(inv * at, inv * to).is_empty(): through += 1
			at = to
	check(hits > 0 or top < 12, "鳥は岩に当たると止まるか、滑る"); check(through == 0, "速く飛んでも、岩を突き抜けない (%d)" % through)

# 獣は岩の上や中に現れず、草も木も岩に埋もれて立たない。足音は岩の音になる
func clear(n: MeshInstance3D) -> void:
	var box := n.mesh.get_aabb(); var tri := seen_mesh(n); var beasts := Species.of("earth").filter(func(s): return not s.flies()); var buried := []; var seen := 0; var hush := 0
	for i in 200:
		var l := Vector2.from_angle(i * 2.4) * sqrt(i / 200.0) * box.size.x * .45; var hit := tri.intersect_ray(Vector3(l.x, 400, l.y), Vector3.DOWN)
		if hit.is_empty(): continue
		var at: Vector3 = n.transform * (hit.position as Vector3); var up := at.normalized(); if at.length() < p.R + maxf(p.height(up), p.sea) + 3: continue
		seen += 1; if not p.sunken(up * (p.R + p.height(up))): buried.append("草木")
		if p.rocks.tread(up * p.rocks.under(up, at.length() + .1)) == "": hush += 1   # 湯の中では、膝まで沈んで立つ
		for s in beasts: if s.lives_at(p, up): buried.append(s.name)
	check(buried.is_empty() and hush == 0, "獣も草木も岩に埋もれず、足音は岩の音 (%d か所, %s, 音なし %d)" % [seen, buried.slice(0, 3), hush])

# 技で欠けるなどして mesh が替わると、立つ面も替わる。読み終えるまでは前の面に立ち、宙にも岩の中にも残らない
func reshape() -> void:
	title = "形が変わる"; var n: MeshInstance3D = p.wonders.filter(func(q): return q.get_meta("name") == "ウルル")[0]; var old := n.mesh; var up := n.position.normalized(); var w := Walker.new(); w.place(up * p.rocks.under(up), n.basis.x)
	for scale in [.5, 1.3]:
		var a := old.surface_get_arrays(0); var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		for i in v.size(): v[i].y *= scale
		a[Mesh.ARRAY_VERTEX] = v; var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); m.surface_set_material(0, old.surface_get_material(0)); n.mesh = m
		for f in 400: w.step(p, Vector2.ZERO, Vector2.ZERO, false, STEP); OS.delay_msec(1)
		var want := (n.transform * (seen_mesh(n).intersect_ray(Vector3(0, 400, 0), Vector3.DOWN).position as Vector3)).length()
		check(w.grounded and absf(w.pos.length() - want) < .1, "高さが %.1f 倍になった岩の上に立つ (%.2f m のずれ)" % [scale, w.pos.length() - want])
	n.mesh = old

# 傾いた氷の塔のすそのような、頭のつかえる所へ歩いて入っても、塔の上へ放り出されない。向きを変えれば出られる。前の形と、いまの形で
func wedge() -> void:
	title = "出っぱりの下"; var n: MeshInstance3D = p.wonders.filter(func(q): return q.get_meta("name") == "ロス・グラシアレス")[0]; var old := n.mesh; var r := RandomNumberGenerator.new(); r.seed = "氷河".hash(); var ice := Themes.mat(Color.WHITE); var parts := []
	for i in 18:   # 35m 放り出されていた並び。氷河の形を変えても、ここに残す
		var a := r.randf() * TAU; var at := Vector3(cos(a), 0, sin(a)) * sqrt(r.randf()) * 66; var h := r.randf_range(18, 55); var w := r.randf_range(5, 11); var tip := Vector3(r.randfn() * .2, r.randf() * 3, r.randfn() * .2); var most := .7 * atan(w * .8 / (h + 8)) / maxf(Vector2(tip.x, tip.z).length(), .001)
		if most < 1: tip.x *= most; tip.z *= most
		parts.append(Themes.C(.3, w, h + 8, at.x, 2, at.z, ice, 5, tip))
	var rock: Footing.Rock = p.rocks.rocks.filter(func(q): return q.node == n)[0]
	for mesh: Mesh in [Shape.merge(parts), old]:
		n.mesh = mesh; rock.read(true); var name_ := "いまの形" if mesh == old else "前の形"
		for run_ in [false, true]:
			var far := 97.0; var best := Vector3(0, -1e9, 0); for q in n.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]: if q.y > best.y: best = q
			var worst := 0.0; var back := 1e9
			for turn in 24:   # どの向きからでも
				var out := n.basis.x.rotated(n.basis.y.normalized(), turn * TAU / 24); var w := Walker.new(); var from := (n.position + out * far).normalized(); w.place(from * (p.R + p.wade(from)), -out); var goal := (n.transform * best).normalized()
				for f in 60 * (12 if run_ else 25):
					var was := w.pos.length(); w.facing = (goal * was - w.pos).slide(w.pos.normalized()).normalized(); w.step(p, Vector2.ZERO, Vector2(0, 1), run_, STEP); frame += 1; worst = maxf(worst, w.pos.length() - was)
				var at := w.pos; w.facing = out
				for f in 60 * 4: w.step(p, Vector2.ZERO, Vector2(0, 1), run_, STEP); frame += 1
				back = minf(back, at.distance_to(w.pos))
			check(worst < Footing.LIP + .05, "%s: %s、一コマで跳ね上がらない (%.2f m)" % [name_, "走っても" if run_ else "歩いても", worst]); check(back > 2, "%s: 引き返せる (%.1f m)" % [name_, back])

# グランドキャニオンの谷は、元の地面より高い床が、端から端まで続く。両側には、高い壁が立つ
func gorge() -> void:
	title = "谷"; var n: MeshInstance3D = p.wonders.filter(func(q): return q.get_meta("name") == "グランドキャニオン")[0]; var buried := 0; var low := INF; var wall := INF
	var h := func(x: float, z: float) -> float: var d := (n.transform * Vector3(x, 0, z)).normalized(); return p.rocks.under(d) - n.position.length()
	for x in range(-84, 85, 2):   # 谷を横切って、いちばん低い所を床とみなす
		var floor_ := INF; var at := 0.0; var most := -INF
		for z in range(-40, 41, 2):
			var y: float = h.call(x, z); most = maxf(most, y); if y < floor_: floor_ = y; at = z
		var dir := (n.transform * Vector3(x, 0, at)).normalized(); buried += int(p.R + p.height(dir) > p.rocks.under(dir)); low = minf(low, most - floor_)
		if absf(x) < 50: wall = minf(wall, most - floor_)
	check(buried == 0, "床は、元の地面に埋もれない (%d か所)" % buried); check(low > 8 and wall > 35, "谷の深さ (端まで %.0f m、中ほど %.0f m)" % [low, wall])

# 裏の糸が地形づくりで埋まっていても、まだ読んでいない岩に急に近づいた時、列に並んで待たない
func rush() -> void:
	title = "急に近づく"; var n: MeshInstance3D = p.wonders.filter(func(q): return q.get_meta("name") == "グランドキャニオン")[0]; var up := n.position.normalized(); var want := p.rocks.under(up)
	var open := [false]; var late := [0]; var jam := func() -> void:   # 答えが返るまで、裏の糸をどれもふさいでおく。並んで待つと、3 秒たって late が増える。かかった ms で測ると、混んだ機械では、待たなくても遅い
		var till := Time.get_ticks_msec() + 3000
		while not open[0]:
			if Time.get_ticks_msec() > till: late[0] += 1; return
			OS.delay_msec(2)
	var busy := []; for i in OS.get_processor_count() * 2: busy.append(WorkerThreadPool.add_task(jam))
	var fresh := Footing.new([n], p.R); var t0 := Time.get_ticks_msec(); var got := fresh.under(up); var took := Time.get_ticks_msec() - t0; var waited: int = late[0]; open[0] = true
	check(waited == 0 and got == want, "待たずに答える (%d ms、ほどけた仕事 %d)" % [took, waited])
	for id in busy: WorkerThreadPool.wait_for_task_completion(id)
	OS.delay_msec(100); fresh.tick(n.position); check(fresh.under(up) == want and fresh.rocks[0]._job < 0, "頼んだ分も、あとで受け取る"); fresh.drop()

# 滝の縁から落ちて、途中の棚に引っかかっても、そこから上へも下へも行ける
func ledges(n: MeshInstance3D) -> void:
	var form := Falls.of(n.get_meta("name")); var caught := 0; var stuck := []; var brink := n.position.length() + form.lip
	for i in 8:
		var a := lerpf(-form.flank.x, form.flank.x, (i + .5) / 8); var out := (n.basis * Vector3(sin(a), 0, cos(a))).normalized(); var from := form.heart + Vector2(sin(a), cos(a)) * (form.face(a, form.lip) - 2); var w := Walker.new()
		var dir := (n.transform * Vector3(from.x, form.lip, from.y)).normalized(); w.place(dir * (p.R + p.wade(dir)), out); var air := 0
		for f in 600:   # 走って縁を飛び出し、はじめに足の着いた所まで
			w.step(p, Vector2.ZERO, Vector2(0, 1), air == 0, STEP); frame += 1
			if not w.grounded: air += 1
			elif air > 5: break
		var at := w.pos; if at.length() < n.position.length() + 3 or at.length() > brink - 2: continue   # 棚でなく、下まで落ちたか、まだ上にいる
		caught += 1
		for way in [-1, 1]:   # 上へは崖の奥へ、下へは滝つぼへ。まっすぐ進めなければ、横へ伝ってみる
			w.place(at, out * way); w.grounded = true; var gone := false; var last := at
			for f in 60 * 60:
				if f % 180 == 0: w.facing = (out * way if way < 0 else n.transform * Vector3(form.pool.x, 0, form.pool.y) - w.pos).slide(w.pos.normalized()).normalized().rotated(w.pos.normalized(), [0.0, .9, -.9][f / 180 % 3] if last.distance_to(w.pos) < 1 else 0.0); last = w.pos
				w.step(p, Vector2.ZERO, Vector2(0, 1), true, STEP); frame += 1; var r := w.pos.length()
				if r > brink - 1 if way < 0 else r < n.position.length() + 2: gone = true; break
			if not gone: stuck.append([i, "上" if way < 0 else "下", snappedf(at.length() - n.position.length(), .1), snappedf(w.pos.length() - n.position.length(), .1)])
	print("%s: 縁から落ちて棚に乗った %d / 8、動けない %s" % [title, caught, stuck]); check(stuck.is_empty(), "落ちた棚から、上へも下へも行ける (%d か所の棚、動けない %s)" % [caught, stuck])

# 真上で当たった面が表を上に向けていれば、岩の中にいる。張り出しの裏なら、下を向いている
func _inside(faces: PackedVector3Array, hit: Dictionary) -> bool: var f: int = hit.face_index * 3; return (faces[f + 2] - faces[f]).cross(faces[f + 1] - faces[f]).y > 0

# ふもとから頂へ、頂から反対側のふもとへ
func cross(n: MeshInstance3D, kind: String, run_: bool) -> void:
	var tri := seen_mesh(n); var faces := tri.get_faces(); var box := n.mesh.get_aabb(); var far := maxf(maxf(box.end.x, box.end.z), -minf(box.position.x, box.position.z)) + 12; var inv := n.transform.affine_inverse()
	var tip := Vector3(0, -1e9, 0)
	for x in range(-120, 121, 3): for z in range(-120, 121, 3): var hit := tri.intersect_ray(Vector3(x, 400, z), Vector3.DOWN); if not hit.is_empty() and hit.position.y > tip.y: tip = hit.position
	var top_dir := (n.transform * tip).normalized(); var out := (n.basis * Vector3(tip.x, 0, tip.z)).normalized() if Vector2(tip.x, tip.z).length() > 5 else n.basis.x
	var from := (n.position + out * far).normalized(); var goal := (n.position - out * far).normalized(); var w := Walker.new(); w.place(from * (p.R + p.wade(from)), -out)
	var t := 0.0; var up_t := -1.0; var deep := 0.0; var hover := 0.0; var jerk := 0.0; var blind := 0; var air := 0; var stuck := 0.0; var last := w.pos; var seen_top := -1e9; var hidden := false; var from_eye := w.eye(p).origin
	while t < 420:
		var aim := top_dir if up_t < 0 else goal; var up := w.pos.normalized(); w.facing = (aim * w.pos.length() - w.pos).slide(up).normalized(); var was := w.pos
		w.step(p, Vector2.ZERO, Vector2(0, 1), run_, STEP); t += STEP; frame += 1; up = w.pos.normalized(); var r := w.pos.length()
		var hit := tri.intersect_ray(inv * (up * (r + 1.7)), inv.basis * -up); var top := (n.transform * (hit.position as Vector3)).length() if not hit.is_empty() else 0.0; var land := p.R + maxf(p.height(up), p.water(up) - p.sink(up)); var face := maxf(top, land); var tilt := (n.basis * (hit.normal as Vector3)).dot(up) if top > land else 1.0   # 面に垂直に測る。垂直に近い壁では、足が 1mm 離れただけでも、真下の面は何 cm も下にある
		var skim := maxf(face, p.R + p.water(up) + .05) if run_ and face > p.R + p.water(up) - .75 else face   # 走れば水の上に立つ
		var bath := 1.2 if kind in ["石灰棚", "熱水泉"] else 0.0   # 湯の深さ
		var sunk := (face - r - bath) * absf(tilt)
		if sunk > .06:   # 垂直な岩の角をかすめる光は、始める高さしだいで当たったり外れたりする。前後左右 3mm のどこでも埋まっている時だけ数える
			for e: Vector3 in [w.facing * .003, -w.facing * .003, w.facing.cross(up) * .003, -w.facing.cross(up) * .003]:
				var by := tri.intersect_ray(inv * (up * (r + 1.7) + e), inv.basis * -up); sunk = minf(sunk, (maxf((n.transform * (by.position as Vector3)).length() if not by.is_empty() else 0.0, land) - r - bath) * absf(tilt))
		deep = maxf(deep, sunk)
		if w.grounded and not w.grip:
			var gap := (r - skim - bath) * absf(tilt)
			if gap > .06:   # 角をかすめる光の外れは、埋まりと同じ見方で除く
				for e: Vector3 in [w.facing * .003, -w.facing * .003, w.facing.cross(up) * .003, -w.facing.cross(up) * .003]:
					var by := tri.intersect_ray(inv * (up * (r + 1.7) + e), inv.basis * -up); if not by.is_empty(): gap = minf(gap, maxf((r - maxf((n.transform * (by.position as Vector3)).length(), skim) - bath) * absf(tilt), 0))
			hover = maxf(hover, gap)
		if not w.grounded and not p.caves.any(func(c: Cave) -> bool: return c.node == n and c.mouth.distance_to(w.pos) < 14): air += 1   # 洞窟の口の上の縁からは、下の地面へ跳び下りる
		jerk = maxf(jerk, r - was.length())
		# 目が岩の外にあるか: 目から真上に、くぐれない面がない。前後左右 15cm も
		var eye := w.eye(p).origin
		# 体から目が見通せるか。体が薄い角の横を抜ける一コマだけは、前の目から岩を通らずに着いていればよい。二コマ続けば、壁の向こうに出ている
		var cut := not tri.intersect_segment(inv * (w.pos + up * 1.2), inv * eye).is_empty(); var past := cut and (hidden or not tri.intersect_segment(inv * from_eye, inv * eye).is_empty()); hidden = cut; from_eye = eye
		for q in [Vector3.ZERO, w.facing * .15, -w.facing * .15, w.facing.cross(up) * .2, -w.facing.cross(up) * .2]:
			var over := tri.intersect_ray(inv * (eye + q), inv.basis * up); if not over.is_empty() and kind != "巨木の森" and _inside(faces, over) or not tri.intersect_segment(inv * eye, inv * (eye + q * 1.001 + up * .001)).is_empty() or past: blind += 1; if OS.get_environment("V") != "" and blind % 40 == 1: print("  目 %.1fs 足 %s 目 %s 手 %s ずれ %s 上 %s" % [t, inv * w.pos, inv * (eye + q), inv.basis * w.grip, (inv.basis * w.lean).length(), over.get("position")])
		if up_t < 0: seen_top = maxf(seen_top, r)
		if up_t < 0 and up.angle_to(top_dir) * p.R < .4: up_t = t
		if up_t > 0 and (up.angle_to(goal) * p.R < 2 or (w.pos - n.position).dot(out) < -far + 3): break
		if fmod(t, 5) < STEP: stuck = last.distance_to(w.pos); last = w.pos; if t > 6 and stuck < .5: break
	var high := (n.transform * tip).length(); print("%s %s: 頂 %.0f m まで %.0f 秒、反対側まで %.0f 秒 / めり込み %.2f 浮き %.2f 一コマの上がり %.2f 目が岩の中 %d 宙 %d" % [title, "走る" if run_ else "歩く", tip.y, up_t, t, deep, hover, jerk, blind, air])
	check(up_t > 0 and seen_top > high - (16.0 if kind == "巨木の森" else 2.5), "頂上まで登れる (%.1f / %.1f)" % [seen_top - p.R, high - p.R])
	check(up_t > 0 and (w.pos - n.position).dot(out) < -far + 5, "反対側のふもとへ下りられる")
	check(deep < .06, "一度も埋まらない (%.2f m)" % deep); check(hover < .06, "一度も浮いて立たない (%.2f m)" % hover)
	check(jerk < Footing.LIP + .05, "一コマで跳ね上がらない (%.2f m)" % jerk); check(blind == 0, "目が岩の中に入らない (%d)" % blind)
	if not run_ and not kind in ["巨木の森", "滝"]: check(air == 0, "歩いて下りるあいだ、落ちない (%d コマ)" % air)   # 滝の崖は棚が張り出していて、縁から下の棚へ跳び下りる
