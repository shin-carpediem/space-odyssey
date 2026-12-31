extends "res://tests/shot/beside.gd"
# 敵のいる場面に留まりつづける。重さを ab.mjs で交互に測るため (支度が済んだら READY)。check.mjs では動かさない。 ?scene=beaststay&TOUCH=1&K=鉱脈蛇&H=昼&DO=攻め
# K は種類か土地の姿か なし。DO: 立つ (いるだけ) / 予兆 / 攻め (飛び出し、間近の突進。土煙が出つづける) / 素通り (人から 70 m より遠く、土煙の出ない所の突進) / 転がり / 擦り (転がりのうち、背をこすりつけて土煙の出る間) / 跡 (溝が残り、敵はいない)。番が来るたび (window.__turn) に、その所をやり直す。測るのは、番の 0.9〜2.2 秒あと
# FAR=40: 立つ敵を、目から見ている先へ 40 m の所に置く (省くと、降りた所から 75 m)。間近の突進と、画面の同じ広さを覆わせて比べる
# ab.mjs の フォルダ#印 で動かすと、体が画面を覆う割合を COVER と出す。SWEEP=20,30,40 なら、FAR を番ごとに変えて出す
# SIDE=1: 攻めの場面と同じ、脇へよけた所に立つ。鉱脈蛇と泥甲獣のない版とも比べられるよう、その名と中身は、型を付けずに読む
var base: Vector3; var face: Vector3; var side: Vector3; var f; var k: String; var act: String

func run(stage: ShotStage) -> void:
	t = stage; await t.start(); g = t.g; p = t.earth; Controls.touch = t.arg("TOUCH") == "1"; if Controls.touch: g._fit_scale()
	g.ship.position = p.position - t.here().normalized() * p.R * 1.5; base = t.here(); face = g.walker.facing; side = face.cross(base.normalized()).normalized(); k = t.arg("K", "鉱脈蛇"); act = t.arg("DO", "立つ")
	if act not in ["立つ", "転がり", "擦り"] or t.arg("SIDE") == "1": await t.stand(base + side * 45)   # 当たる所の外。飛ばされると、立つ所が毎回変わる
	for i in 2:
		await t.until(func(): return p.pending.is_empty() and p.done.is_empty(), 10); g.magic._break(p, p.things_near(base, 260).filter(func(q): return q.kind != Fragile.BUILDING), false); await t.secs(1)
	sun(t.arg("H") == "夜"); g.monsters.clear(); g.fauna.clear(); g.fauna.wait = 1e9; g.monsters.wait = 1e9
	if act == "跡": Trench.carve(p, Trench.fit(p, (base + face * 100).normalized(), (base - face * 85).normalized(), 21.0), 13.0, 4.0); await t.until(p.still, 10)
	elif k != "なし": f = g.monsters.spawn(p, k, on(base + face * 75), -face); f.slam = 1e9
	eyed = t.here(); far = float(t.arg("FAR", "0")); mark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; mark.albedo_color = Color(1, 0, 1); mark.disable_fog = true; mark.cull_mode = BaseMaterial3D.CULL_DISABLED
	for i in 2:   # 一度目は、描き方の支度を済ませるため
		begin()
		for j in 60: calm(); await eye(); await t.process_frame
	print("READY"); var turn := 0; var steps := t.arg("SWEEP").split_floats(",", false)
	while true:
		var now := int(str(JavaScriptBridge.eval("window.__turn||0"))) if OS.has_feature("web") else turn
		if now != turn:
			if not seen.is_empty(): print("COVER %s %s FAR %.0f: %.2f %% (%s)" % [k, act, far, seen.reduce(func(a, b): return a + b) / seen.size(), ", ".join(seen.map(func(q): return "%.1f" % q))])
			seen.clear(); turn = now; since = g.clock; looked = .9; if not steps.is_empty(): far = steps[now % steps.size()]
			begin()
			print("COUNT %s %s %d: 描く回数 %d / 三角 %d" % [k, act, now, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
		calm(); await eye(); await t.process_frame
		if OS.has_feature("web") and f and str(JavaScriptBridge.eval("window.__cut||''")) == "印": count()

# 測る間 (ゲームの時計で、番の 0.9〜2.2 秒あと) に、印の色の点が画面に占める割合。遅れても終わりまで数えられるように、ON=6000 を付けて動かす
func count() -> void:
	g.hud.visible = false
	var s: float = g.clock - since   # ゲームの時計。数えると遅くなり、動きも遅れるので、本当の時刻では測らない
	if s < looked or s > 2.2: return
	looked += .25; var im := g.get_viewport().get_texture().get_image(); im.convert(Image.FORMAT_RGB8); im.resize(im.get_width() / 6, im.get_height() / 6, Image.INTERPOLATE_NEAREST); var d := im.get_data(); var n := 0
	for i in range(0, d.size(), 3): if d[i] > 150 and d[i + 2] > 150 and d[i + 1] < 90: n += 1
	seen.append(300.0 * n / d.size())

func on(at: Vector3) -> Vector3: return at.normalized() * (p.R + p.ground(at.normalized()))
func eye() -> void: await t.look(on(base + face * 70) + base.normalized() * 18)

func begin() -> void:
	if not f: return
	if act != "立つ": p.scars.trenches.clear(); p.call("_reshape", .01)   # 前の番の溝は、すぐ消す。ゆっくり埋めると、本編では起きない埋め戻しの重さが、測る間に入る
	match f.row[1]:
		"lode":
			if f.state == f.OUT: f._close(); f.state = f.UNDER
			if act == "立つ": f._set_arc((base + face * 150).normalized(), side); f._burst(p); f._s = f._len * .6; return
			f.pos = on(base + face * 40); f._circle(p, on(base + face * 40), Vector3.ZERO); f._way = 0.0 if act == "予兆" else f._trip - .5   # 攻めは、すぐ後に、輪の中から飛び出す
		"loam":
			if act == "立つ": return
			f._drop_aim(); if f.act == "rush": f._halt()
			f.act = ""; f.held = 0; f.shed = 0; f._goal = 0; f._groove = null; f.fwd = -face
			f._loud = 0.0
			if act in ["転がり", "擦り"]: f.pos = on(base + face * 60 - side * 25); f._t = .04 if act == "転がり" else .24; f._side = 1; f._from = f.pos.normalized(); f._to = (f.pos + side * 50).normalized(); f.act = "roll"; return
			f.pos = on(base + face * (60 if act == "攻め" else 130 if act == "素通り" else 90)); f.hunt(g, p, base); f._t = 0.0 if act == "予兆" else f.WARN - .3   # 攻めは、すぐ後に、溝を鋤きながら突き進む

# 重さの元を探す時に、ab.mjs の フォルダ#部品 で消すもの: 体 / 肌 (一色で塗る) / 影 (体の影) / 半分 (同じ体を半分の大きさに) / 骨 (形はそのまま、骨で動かさない) / 煙 / 粒 / 跡 (泥の跡と塊) / 溝 (地面を掘らない)
var plain := StandardMaterial3D.new(); var mark := StandardMaterial3D.new(); var eyed: Vector3; var far := 0.0; var seen: Array[float] = []; var since := 0.0; var looked := 0.0
func cut(what: String) -> void:
	f.get_child(0).scale = Vector3.ONE * (.5 if what == "半分" else 1.0)
	for n: MeshInstance3D in f.find_children("*", "MeshInstance3D", true, false):
		n.visible = what != "体"; n.skeleton = NodePath() if what == "骨" else n.get_path_to(f._skel); n.material_override = plain if what == "肌" else mark if what == "印" else null
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if what == "影" else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	for n in p.get_children():
		if n is CPUParticles3D: n.visible = what != ("粒" if n.one_shot else "煙")
		elif n is MultiMeshInstance3D and (n.has_method("jolt") or n.material_override is ShaderMaterial and n.material_override.get_shader_parameter("flat_") != null): n.visible = what != "跡"

func calm() -> void:
	if not f: return
	if OS.has_feature("web"): cut(str(JavaScriptBridge.eval("window.__cut||''")))
	f.born = minf(f.born, 30); f.leaving = false; f.slam = 1e9
	if OS.has_feature("web") and act in ["攻め", "素通り"] and not p.scars.trenches.is_empty() and str(JavaScriptBridge.eval("window.__cut||''")) == "溝": p.scars.trenches.clear(); p.call("_reshape"); f._groove = null
	if act == "素通り": f._loud = 1e9   # 予兆の間に0へ戻るので、毎コマ入れる
	if f.row[1] == "lode":
		if act == "立つ": f._s = f._len * .6
	elif act == "立つ" or f.row[1] != "loam": f.pos = on(eyed + (base + face * 70 - eyed).normalized() * far) if far > 0 else on(base + face * 75); f.set("_tired", 1e9); f.pause = true; f.timer = 1e9
