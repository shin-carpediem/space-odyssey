class_name Prewarm
# 初めて現れる物の描き方を、現れる前に、1つずつ間をあけて組み立てる。1つに 0.1〜0.4 秒かかり、途中では分けられない。
# 始まりの画面 (「触れて始める」) を見ている間に済ませ、触れたら、そこでやめる (また始まりの画面に戻れば、続きから)。あとは、次に出ると決まった物の分だけを、出る前に済ませる
const SETTLE := 6.0          # 画面が出てから、始めるまでの秒。始まりのなめらかさを先にする
const GAP := 1.2             # 遊んでいる間の、次の1つまでの秒
const EACH := GAP + .5        # 1つにみておく秒
const CALM := .3             # 立ち止まってから、始めるまでの秒
const SHOWN := 4             # 1つを描いておくコマ数。影は、描かれないコマもある
var _later: Array = []       # 始まりの画面で済ませる物の、まだ開いていない分。呼ぶと、支度 [名, 作り方] の列を返す。作り方は、置き場を受け取って、描き方1つ分の物を置く
var _first: Array = []       # そのうち、開いた分
var _next: Array = []        # 次に出ると決まった物
var _side: Array = []        # 近づいている場所の物。次に出る物の分が済んでから
var _done := {}
var _wait := SETTLE
var _root: Node3D            # いま描いている置き場
var _left := 0
var _due := 0.0              # 次の物が出るまでの秒
var _still := 0.0            # 立ち止まって、見回してもいない秒
var _eye := Transform3D()
var _pace := Fx.Pace.new()   # 空や技の支度 (world/ahead.gd、magic/crash.gd) と、同じ間合いを分け合う

func _init(later: Array = []) -> void: _later = later

# sec 秒後に出る。それまでの、立ち止まっている間を選んで支度する。立ち止まらなければ、間に合うぎりぎりから進める
func want(steps: Array, sec := 0.0) -> void: _next = steps.filter(func(s): return not _done.has(s[0])); _due = sec

# 近づいている場所にある物。want と違い、後から頼んでも、前に頼んだ分は残る。歩いていても進める
func also(steps: Array) -> void: _side.append_array(steps.filter(func(s): return not _done.has(s[0])))

func ready(steps: Array) -> bool: return steps.all(func(s): return _done.has(s[0]))   # もう済んでいるか

# 毎コマ呼ぶ。waiting は始まりの画面か。calm は、支度を重ねてよい時か (空の支度が済み、技も攻めもない)
func tick(cam: Node3D, waiting: bool, calm: bool, dt: float) -> void:
	var at := cam.transform; _due -= dt
	_still = 0.0 if at.origin.distance_to(_eye.origin) > .3 * dt or at.basis.z.distance_to(_eye.basis.z) > .03 * dt else _still + dt; _eye = at
	if _root:
		_left -= 1
		if _left <= 0: _root.hide(); _root = null; _wait = 0.0 if waiting else GAP   # 消さずに隠すのは、材質を抱えておくため。捨てると、支度した描き方も捨てられる
		return
	_wait -= minf(dt, .1)   # 読み込みの長い一コマは、画面が出てからの秒に数えない
	if _wait > 0 or not calm: return
	if waiting and _first.is_empty() and _later: _first = _later.pop_front().call(); return   # 体を読む一コマと、描く一コマを分ける
	var side := not waiting and ready(_next); var todo := _first if waiting else _side if side else _next
	while not todo.is_empty() and _done.has(todo[0][0]): todo.pop_front()
	if not waiting and not side and _still < CALM and _due > (todo.size() + 1) * EACH: return
	if todo.is_empty() or not _pace.ready(dt, 2 if waiting else 10): return
	var s: Array = todo.pop_front(); _done[s[0]] = true; _left = SHOWN
	_root = Node3D.new(); _root.position = Vector3(0, 0, -2); _root.scale = Vector3.ONE * 1e-5; cam.add_child(_root); s[1].call(_root)
	for n: GeometryInstance3D in _drawn(_root): if n.layers: n.layers = Shape.UNLIT   # 手もとの灯りを当てない。当たると描き方が別になり、夜、灯りの届かない所に現れる時の分が残る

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
		var m: GeometryInstance3D = all[i]; if i not in on: m.layers = 0; continue   # この描き方の物だけを描く
		if how == " 影": m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		if how == " 色": m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; m.material_override = _flat(_skin(m))
	to.add_child(top)
static func _flat(m: ShaderMaterial) -> ShaderMaterial:
	var out: ShaderMaterial = m.duplicate(); var sh := Shader.new(); out.shader = sh
	sh.code = m.shader.code.replace("shader_type spatial;", "shader_type spatial;\nrender_mode depth_test_disabled;").replace("#include \"", "#include \"res://shaders/").replace("res://shaders/res://shaders/", "res://shaders/"); return out
