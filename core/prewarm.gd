class_name Prewarm
# 初めて現れる物の描き方を、現れる前に、1つずつ間をあけて組み立てる。1つに 0.1〜0.4 秒かかり、途中では分けられない。
# 始まりの画面 (「触れて始める」) を見ている間に済ませ、触れたら、そこでやめる (また始まりの画面に戻れば、続きから)。あとは、次に出ると決まった物の分だけを、出る前に済ませる
const SETTLE := 6.0          # 画面が出てから、始めるまでの秒。始まりのなめらかさを先にする
const GAP := 1.2             # 遊んでいる間の、次の1つまでの秒
const EACH := GAP + .5        # 1つにみておく秒
const CALM := .3             # 立ち止まってから、始めるまでの秒
const AHEAD := " 先"; const SOON := .15   # 裏に頼むだけの支度の名に付ける印と、次の1つまでの秒
const APART := 12            # 並びの違う物を、次に描くまでのコマ数
const SHOWN := 4             # 1つを描いておくコマ数。影は、描かれないコマもある
var _later: Array = []       # 始まりの画面で済ませる物の、まだ開いていない分。呼ぶと、支度 [名, 作り方] の列を返す。作り方は、置き場を受け取って、描き方1つ分の物を置く
var _first: Array = []       # そのうち、開いた分
var _next: Array = []        # 次に出ると決まった物
var _side: Array = []        # 近づいている場所の物。次に出る物の分が済んでから
var _done := {}
var _wait := SETTLE
var _root: Node3D            # いま描いている置き場
var _left := 0; var _spent := 0.0; var _light := false   # 描いておく残りのコマ数 / 描き始めてからの秒 (次までの間に含める) / 裏に頼むだけの支度か
var _now := ""; var _more: Array = []   # いまの支度の名 / いまの支度のうち、まだ描いていない並びの組。並びごとに GPU が組み立てるので、一コマに重ねない
var _due := 0.0              # 次の物が出るまでの秒
var _still := 0.0            # 立ち止まって、見回してもいない秒
var _eye := Transform3D()
var _pace := Fx.Pace.new()   # 空や技の支度 (world/ahead.gd、magic/crash.gd) と、同じ間合いを分け合う

func _init(later: Array = []) -> void: _later = later

# sec 秒後に出る。それまでの、立ち止まっている間を選んで支度する。立ち止まらなければ、間に合うぎりぎりから進める
func want(steps: Array, sec := 0.0) -> void: _next = steps.filter(func(s): return not _done.has(s[0])); _due = sec

# 近づいている場所にある物。want と違い、後から頼んでも、前に頼んだ分は残る。歩いていても進める
# 先に、印 (AHEAD) を付けた写しを一通り描く。ブラウザは、それと同じ文の本物を裏で組み立て始め (export_presets.cfg の「先に頼む」)、あとで本物を描く時に、できた物を渡す。一つで 0.5 秒かかっていた分の、半分ほどが止まらずに済む。裏で組み立てられないブラウザでは頼まず、いままでどおり一つずつ支度する
func also(steps: Array) -> void:
	var some := steps.filter(func(s): return not _done.has(s[0])); if able(): _side.append_array(some.map(func(s): return [s[0] + AHEAD, _ask.bind(s[1])]))
	_side.append_array(some)

static func able() -> bool: return OS.has_feature("web") and JavaScriptBridge.eval("!!(window.lean&&lean.ahead)") == 1

func ready(steps: Array) -> bool: return steps.all(func(s): return _done.has(s[0]))   # もう済んでいるか

# also で頼んだうち、先に要る物を、列の前へ出す。先に並んだ場所の分が多いと、出番に間に合わない
func hurry(steps: Array) -> void:
	var names := steps.map(func(s): return s[0]); var mine := func(s): return s[0].trim_suffix(AHEAD) in names
	_side = _side.filter(mine) + _side.filter(func(s): return not mine.call(s))

# 毎コマ呼ぶ。waiting は始まりの画面か。calm は、支度を重ねてよい時か (空の支度が済み、技も攻めもない)
func tick(cam: Node3D, waiting: bool, calm: bool, dt: float) -> void:
	var at := cam.transform; _due -= dt
	_still = 0.0 if at.origin.distance_to(_eye.origin) > .3 * dt or at.basis.z.distance_to(_eye.basis.z) > .03 * dt else _still + dt; _eye = at
	if _root:
		_left -= 1; _spent += minf(dt, .1)
		if _left <= 0 and not _more.is_empty(): _seen(_more.pop_front(), true); _rest(waiting); return
		if _left <= 0: _root.hide(); _root = null; _wait = 0.0 if waiting else SOON if _light else maxf(GAP - _spent, GAP / 2)   # 消さずに隠すのは、材質を抱えておくため。捨てると、支度した描き方も捨てられる
		return
	_wait -= minf(dt, .1)   # 読み込みの長い一コマは、画面が出てからの秒に数えない
	if _wait > 0 or not calm: return
	if waiting and _first.is_empty() and _later: _first = _later.pop_front().call(); return   # 体を読む一コマと、描く一コマを分ける
	var side := not waiting and ready(_next); var todo := _first if waiting else _side if side else _next
	while not todo.is_empty() and _done.has(todo[0][0]): todo.pop_front()
	if not waiting and not side and _still < CALM and _due > (todo.size() + 1) * EACH: return
	if todo.is_empty() or not _pace.ready(dt, 2 if waiting else 10): return
	var s: Array = todo.pop_front(); _now = s[0]; _spent = 0; _light = s[0].ends_with(AHEAD)
	_root = Node3D.new(); _root.position = Vector3(0, 0, -2); _root.scale = Vector3.ONE * 1e-5; cam.add_child(_root); s[1].call(_root)
	for n: GeometryInstance3D in _drawn(_root): if n.layers: n.layers = Shape.UNLIT   # 手もとの灯りを当てない。当たると描き方が別になり、夜、灯りの届かない所に現れる時の分が残る
	_more = _apart(_root); _more.pop_front(); for some: Array in _more: _seen(some, false)
	_rest(waiting)
func _rest(waiting: bool) -> void: _left = SHOWN if waiting or _light or _more.is_empty() else APART; if _more.is_empty(): _done[_now] = true
# 描く物を、頂点の並びごとに分ける
static func _apart(top: Node3D) -> Array:
	var by := {}
	for n: GeometryInstance3D in _drawn(top): if n.layers: by.get_or_add(layout(n) if _shape(n) else "", []).append(n)
	return by.values()
static func _shape(n: GeometryInstance3D) -> Mesh: return (n.multimesh.mesh if n.multimesh else null) if n is MultiMeshInstance3D else n.get("mesh")   # 形を外した物や、形を持たない物では null
static func _seen(some: Array, on: bool) -> void: for n: GeometryInstance3D in some: RenderingServer.instance_set_visible(n.get_instance(), on)   # hide() だと、付いている子まで消える

# make が作る体の、描き方の支度。体や飾りの中の描く物を実物から拾うので、種類や姿を足しても、ここは変えなくてよい。名はシェーダーの文から決めるので、同じ描き方は一度で済む。
# 一つを影 (落とす物だけ)・色・奥行きに分ける。ふつうに描くと三つが一コマに重なり、1 秒近く止まる。
# 色だけを描くには、奥行きを使わない写しで描く。シェーダーの文は同じになるので、ブラウザが組み立てた物を、本物も使い回せる
# 同じシェーダーでも、頂点の並び (色や UV の有無) が違えば、初めて描くコマで止まる。並びの違う物は、同じ一つの中で並べて描き、名にも並びを入れる
static func steps(make: Callable) -> Array:
	var top: Node3D = make.call(); var all := _drawn(top); var out := []; var kinds := {}   # シェーダー -> {並び: 番号}
	for i in all.size():
		var m := _skin(all[i]); if not m is ShaderMaterial: continue
		var n := "%x%s" % [m.shader.code.hash(), "" if all[i] is MeshInstance3D else " 束"]; var row: Dictionary = kinds.get_or_add(n, {}); var kind := layout(all[i]); if not row.has(kind): row[kind] = i
	for n: String in kinds:
		var row: Dictionary = kinds[n]; var name := n + " " + " ".join(row.keys())
		for how: String in [" 影", " 色", ""] if row.values().any(func(i): return all[i].cast_shadow) else [" 色", ""]: out.append([name + how, _put.bind(make, row.values(), how)])
	top.free(); return out
# 頂点の並び。面ごとの並びと、束ねて描く時の一つずつの値 (色、番号) の有無
static func layout(n: GeometryInstance3D) -> String:
	if n is MultiMeshInstance3D: return "%s-%d%d" % [form(n.multimesh.mesh), int(n.multimesh.use_colors), int(n.multimesh.use_custom_data)]
	return form(n.mesh) + ("-粒" if n is CPUParticles3D else "")
static func form(m: Mesh) -> String:
	if not m is ArrayMesh: return m.get_class()
	var out := {}; for i in m.get_surface_count(): out["%x" % m.surface_get_format(i)] = true
	return "+".join(out.keys())
# 飛ぶ粒の支度に置く、動かない一粒
static func grain(mesh: Mesh, m: Material) -> CPUParticles3D:
	var s := CPUParticles3D.new(); s.mesh = mesh; s.material_override = m; s.amount = 1; s.local_coords = true; s.gravity = Vector3.ZERO; s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; return s
static func _drawn(top: Node3D) -> Array: return ([top] if top is GeometryInstance3D else []) + top.find_children("*", "GeometryInstance3D", true, false)
static func _skin(n: GeometryInstance3D) -> Material:
	if n.material_override: return n.material_override
	return n.get_active_material(0) if n is MeshInstance3D else n.multimesh.mesh.surface_get_material(0) if n is MultiMeshInstance3D else null
static func _put(to: Node3D, make: Callable, on: Array, how: String) -> void:
	var top: Node3D = make.call(); var all := _drawn(top)
	for i in all.size():
		var m: GeometryInstance3D = all[i]; if i not in on:   # この描き方の物だけを描く。層を 0 にするだけでは、組み立てられてしまう。粒は、形を外すと毎コマ誤りを出すので、隠す
			m.layers = 0
			if m is CPUParticles3D: m.hide()
			else: m.set("multimesh" if m is MultiMeshInstance3D else "mesh", null)
			continue
		m.custom_aabb = AABB(-Vector3.ONE * 100, Vector3.ONE * 200)   # 置き場所を入れていない束は、大きさ 0 と見なされて一度も描かれず、名前だけが済む
		if how == " 影": m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		if how == " 色": m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; m.material_override = _tint(_skin(m))
	to.add_child(top)
# 色だけを描く写し。奥行きを使わない物は、透ける物として描かれる。透けない物は、混ぜ方も本物に合わせる。違うと、GPU が本物の分をもう一度組み立てる
static func _tint(m: ShaderMaterial) -> ShaderMaterial:
	var c := m.shader.code; var clear := c.contains("blend_") or c.contains("ALPHA") and not c.contains("ALPHA_SCISSOR") and not c.contains("ALPHA_HASH")
	return _copy(m, "render_mode depth_test_disabled%s;" % ("" if clear else ",blend_disabled"))
static func _ask(to: Node3D, step: Callable) -> void:
	step.call(to)
	for n: GeometryInstance3D in _drawn(to): if n.layers and _skin(n) is ShaderMaterial: n.material_override = marked(_skin(n))
static func marked(m: ShaderMaterial) -> ShaderMaterial: return _copy(m, "const int AHEAD=0;")   # 本物を裏に頼むための写し
static func _copy(m: ShaderMaterial, add: String) -> ShaderMaterial:   # 一行を足した写し。同じ文は一つを使い回す。別々に作ると、裏で組み立てた物は一度しか渡されず、残りをその場で組み立てて止まる
	var out: ShaderMaterial = m.duplicate(); out.shader = Fx._keep("prewarm %s%x" % [add, m.shader.code.hash()], _with.bind(m.shader.code, add)); return out
static func _with(code: String, add: String) -> Shader:
	var sh := Shader.new()
	sh.code = code.replace("shader_type spatial;", "shader_type spatial;\n" + add).replace("#include \"", "#include \"res://shaders/").replace("res://shaders/res://shaders/", "res://shaders/"); return sh
