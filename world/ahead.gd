class_name Ahead
# ほかの星や、星の裏側の遺構は、初めて視野に入った一コマで、描き方が何十種類もいちどに作られ、画面が何秒も止まる。
# そこで、星系にある物の描き方を、見えない小ささの板で 1 種類ずつ、間をあけて先に作る。
# 太陽やほかの星、遠くで光る物 (水晶) は、画面が出たらすぐに。光らない小さな物 (遺構、自然遺産、木) は、近づいて見え始めた時に。それまでは描かないので、行かない星の分は作らずにすむ
const FAR := 1000.0          # 板を置く奥行き。始まりに立つ所からこれより近い物は、もう描いているので、支度しない
const SPECK := .01           # 見かけの大きさ (差し渡し / 隔たり)。これより小さければ、描かなくても気づかれない
const PLAIN := .04           # これより大きければ、支度を急ぐ。裏で地面を作っていても待たない
const HOLD := .12            # これより大きければ、支度がすまなくても描く。差し渡し 130 m の遺構なら 1100 m 手前。ふつうは、そこへ着くより何秒も前に支度がすむ
const HEAD := 2500            # 裏に頼んでから、本物を描くまでの ms。混んだ機械では、でき上がりに 1 秒を超える。できる前に描くと、残りを待たされる
const SOAK := 900             # 一気に移る時に、裏に頼んでから描くまでの ms。画面を隠しているので、ふつう (HEAD) ほどは待たない
const LAYER := 1 << 19        # 板だけの層。地図の後ろでは、カメラがこの層だけを描く
const LOOKS := 12            # 一コマに、星ごとに見直す物の数
static var busy := true       # 隕石と氷の支度 (magic/crash.gd) を待たせるか。始めてすぐ見回すのがいちばん多いので、空が先
static var _made := {}       # 作った描き方: 材質 (捨てると描き方も捨てられる)
var _todo := {}              # まだない描き方。鍵: [材質, すぐ作るか]。すぐ作る物が先に並ぶ
var _held := {}              # 星: [その星でいちばん大きい差し渡し, 描き方のそろわない物の列 [節, 元の層, 要る描き方の鍵, 差し渡し, 中心 (星から見た所。群れなら null), いっしょに出す [節, 元の層] の列]]。小さな物は隠してある
var _late := 0               # 一気に移った後の、残りのコマ数。大きく見える物も、描き方ができるまで描かない
var _due := {}               # 見え始めた物の、まだない描き方の鍵: 見かけの大きさ
var _half := {}              # 色だけを先に描いた描き方の鍵: その写し。本物を描くまで抱えておく
var _asked := {}             # 裏に頼んだ描き方の鍵: 頼んだ時刻 (ms)
static var _plate: Node3D    # いま描いている板。星系を移っても、次の支度が片づける
var _pace := Fx.Pace.new(); var _turn := 0; var _shown := 0   # 次に見直す所 / いまの板を描いたコマ数

func _init(planets: Array[Planet], star: Node3D, eye: Vector3) -> void:   # eye は世界の座標
	var sky := {}; var rest := {}
	for root: Node3D in [star] + planets:
		var p := root as Planet; var all := []   # [節, 描き方をそろえて待つ節の列, いっしょに出す節の列]
		for c in root.get_children():
			if c is City: continue   # 街の人や車は、小さくて数が多いので、対象にしない
			var kin := ([c] + c.find_children("*", "", true, false)).filter(func(n): return n is GeometryInstance3D and n.visibility_range_end == 0 and _mesh(n) and not (p and n.material_override == p.mat))   # 近くでしか描かない物は、もともといちどには出ない。地面は決して隠さない。始めに描いてもいる
			var set_ := []   # 自然遺産は、幹と葉、崖と水が別の節。そろってから、同じコマで出す
			for n in kin: all.append([n, kin, set_] if p and c in p.wonders and not Shape.glows(n) else [n, [n], []])   # 滝の霧や火口の煙は、遠くから見せる。崖や水まで、いっしょに始まりへ急がせない
		for one: Array in all:
			var n: GeometryInstance3D = one[0]; var lead: GeometryInstance3D = one[1][0]
			var big := _span(lead); var at: Variant = null if lead is MultiMeshInstance3D else lead.global_transform * _mesh(lead).get_aabb().get_center() - root.global_position; var small := p != null and _look(root, big, at, eye) < SPECK and not _shines(n)   # 光る物は、遠くから人を誘う。小さくても隠さない
			if not small and p and big < p.R and (at == null or eye.distance_to(root.global_position + at) < FAR): continue   # 近くの物は、もう描いている
			var keys := []
			for part: GeometryInstance3D in one[1]: for q in _mats(part):
				var k := _key(q, not part is MeshInstance3D)
				if _made.has(k) or k in keys: continue
				keys.append(k); (rest if small else sky)[k] = q
			if keys:
				var own: Array = _held.get_or_add(root, [0.0, []]); own[0] = maxf(own[0], big); own[1].append([n, n.layers, keys, big, at, one[2]]); one[2].append([n, n.layers])
				if small: n.layers = 0
	for k in sky: _todo[k] = [sky[k], true]
	for k in rest: if not sky.has(k): _todo[k] = [rest[k], false]

# 一気に別の所へ移った時 (core/travel.gd) に呼ぶ。いちどに見える物を一コマで作らず、大きく見える物から一つずつ出す。地面は隠さない
func hop(p: Planet, at: Vector3) -> void:   # at は、移った先の目 (世界の座標)
	_gather(p, at); _late = 30; Fx.Pace.calm = 0   # 移った先を初めて描く一コマは、それだけで長い。支度の板を重ねない
	for own in _held.values(): for h in own[1]: if is_instance_valid(h[0]) and h[2].any(func(k): return not _made.has(k)): h[0].layers = 0

# 滝の水煙のように近くでしか描かない物も、一気に移ると、着いたコマにいちどに出る。そこで見える分を、支度を待つ物の列に足す
var _near := {}              # 足した節
func _gather(p: Planet, at: Vector3) -> void:
	for c in p.wonders:
		if (p.position + c.position).distance_to(at) > 3000: continue
		for n in [c] + c.find_children("*", "GeometryInstance3D", true, false):
			if not n is GeometryInstance3D or n.visibility_range_end == 0 or _near.has(n) or _mesh(n) == null: continue
			var mid: Vector3 = n.global_transform * _mesh(n).get_aabb().get_center(); if mid.distance_to(at) > n.visibility_range_end + _span(n): continue
			_near[n] = true; var keys := []
			for q in _mats(n):
				var k := _key(q, not n is MeshInstance3D); if _made.has(k) or k in keys: continue
				keys.append(k); _todo.get_or_add(k, [q, false])
			if keys: var own: Array = _held.get_or_add(p, [0.0, []]); own[0] = maxf(own[0], _span(n)); own[1].append([n, n.layers, keys, _span(n), null if n is MultiMeshInstance3D else mid - p.global_position, [[n, n.layers]]])

static func _shines(n: GeometryInstance3D) -> bool:
	return Shape.glows(n) or _mats(n).any(func(m): return m.emission_enabled if m is BaseMaterial3D else _bright(m.shader) and m.get_shader_parameter("emit") != 0)
static var _brights := {}    # シェーダー: 自分で光る式があるか
static func _bright(s: Shader) -> bool:
	if not _brights.has(s): _brights[s] = s.code.contains("EMISSION=")
	return _brights[s]

static func _mats(n: GeometryInstance3D) -> Array:
	if n.material_override: return [n.material_override]
	var m := _mesh(n)
	return range(m.get_surface_count()).map(func(i): return n.get_active_material(i) if n is MeshInstance3D else m.surface_get_material(i)).filter(func(q): return q != null) if m else []
static func _mesh(n: GeometryInstance3D) -> Mesh: return n.multimesh.mesh if n is MultiMeshInstance3D and n.multimesh else n.mesh if n is MeshInstance3D or n is CPUParticles3D else null

static func _key(m: Material, many: bool) -> Array:   # many: 束で描くか
	if m is ShaderMaterial: return [m.shader, many]
	return [m.transparency, m.shading_mode, m.cull_mode, m.vertex_color_use_as_albedo, m.emission_enabled, m.normal_enabled, m.albedo_texture != null, many]

# eye から見た、差し渡し big、中心 at の物の見かけの大きさ。星の丸みの向こうにあれば 0。群れは、星のいちばん近い所にあるとみなす
static func _look(p: Node3D, big: float, at: Variant, eye: Vector3) -> float:
	var R := _round(p); var from := eye - p.global_position; var up := maxf(from.length() - R, 1)
	if at == null: return big / up
	var to := maxf(from.distance_to(at), 1)
	return 0.0 if to > sqrt(up * (up + 2 * R)) + sqrt(big * (big + 2 * R)) + big else big / to

static func _round(p: Node3D) -> float: return p.R if p is Planet else 0.0
static func _span(n: GeometryInstance3D) -> float:
	if n is MultiMeshInstance3D: return 1e4   # 束は、星のあちこちに散らばる。一つの形の大きさでは測れない
	var size := _mesh(n).get_aabb().size; return maxf(size.length(), (n.global_basis * size).length())   # 遠くで縮めてある物も、元の大きさで測る。縮んだまま測ると、近づいても点にも見えないとみなして、消えたままになる

func tick(cam: Camera3D, planets: Array[Planet], dt: float) -> void:
	var eye := cam.global_position; _turn += LOOKS
	for p: Node3D in _held.keys():
		var own: Array = _held[p][1]
		if own.is_empty() or not is_instance_valid(p): _held.erase(p); continue
		var off := eye.distance_to(p.global_position) - _round(p); if _held[p][0] < SPECK * off or off > cam.far: continue   # 遠い星は、どれも点にもならない。光の街の中からは、下の地上も見えない
		for i in own.size() if _late else mini(LOOKS, own.size()):   # 一気に移った後は、全部を毎コマ見て、描き方のできた物をすぐ出す
			if own.is_empty(): break
			var j := (_turn + i) % own.size(); var h: Array = own[j]; var n = h[0]; var look := _look(p, h[3], h[4], eye)
			if not is_instance_valid(n): own[j] = own[-1]; own.pop_back(); continue
			if n.layers and h[4] != null and look > SPECK and n.is_visible_in_tree():   # もう画面で描いた物は、支度もすんでいる
				var at: Vector3 = p.global_position + h[4]
				if at.distance_to(eye) > FAR and cam.is_position_in_frustum(at): for k in h[2]: if _todo.has(k): _made[k] = _todo[k][0]; _todo.erase(k)
			var lack: Array = h[2].filter(func(k): return not _made.has(k))
			if lack.is_empty() or look > HOLD and _late == 0: for q in h[5]: if is_instance_valid(q[0]) and q[0].layers != q[1]: q[0].layers = q[1]
			if lack.is_empty(): own[j] = own[-1]; own.pop_back(); continue
			if look > SPECK: for k in lack: _due[k] = maxf(look, _due.get(k, 0.0))
	_wane()
	for k in _due.keys(): if not _todo.has(k): _due.erase(k)
	if _late and _due.is_empty(): _late -= 1
	busy = not _todo.is_empty() and (not _due.is_empty() or _todo[_todo.keys()[0]][1])
	if not busy or Crash.rush and _late == 0: return   # 技のあいだは、技の支度だけ。一気に移った先の物は、消えたままにしない
	if _due and _ask(cam, _due.keys() if _late == 0 else _wanting(_due.keys()).slice(0, 1)): return   # 一気に移る時は、頼むのも一つずつ。まとめると、頼むだけで 1 秒を超える
	var k: Array = _due.find_key(_due.values().max()) if _due else _todo.keys()[0]
	if _late and _due:   # 先に頼んだ物から。できる前に描くと、画面が止まって待たされる
		if Prewarm.able() and not _wanting(_due.keys()).is_empty(): return
		k = _due.keys().reduce(func(a: Array, b: Array) -> Array: return b if _asked.get(b, 0) < _asked.get(a, 0) else a)
		if Time.get_ticks_msec() - _asked.get(k, -HEAD) < SOAK: return
	if _late == 0 and Time.get_ticks_msec() - _asked.get(k, -HEAD) < HEAD: return
	if not Planet.haste and _due.get(k, 0.0) < PLAIN and planets.any(func(p): return not p._crew.is_empty()) or not _pace.ready(dt, 2 if _late else 5 if _todo[k][1] else 10): return   # 始まりの地面が先
	if not _todo[k][1] and _todo[k][0] is ShaderMaterial and not _half.has(k): _half[k] = Prewarm._copy(_todo[k][0], "render_mode depth_test_disabled;"); _put(cam, [k], func(_m): return _half[k]); return   # 色と奥行きを一コマで組み立てると、1 秒を超える
	_lay(cam, [k]); _half.erase(k)

# 見え始めた物の描き方を、ブラウザの裏で組み立てさせる (prewarm.gd の also と同じ仕組み)。大きく見えるまでは隠してあるので、その間にできあがる。頼んだコマなら真
func _wanting(keys: Array) -> Array: return keys.filter(func(k): return not _asked.has(k) and _todo.has(k) and _todo[k][0] is ShaderMaterial)
func _ask(cam: Camera3D, keys: Array) -> bool:
	var some := _wanting(keys); if some.is_empty() or is_instance_valid(_plate): return false
	if not Prewarm.able():
		for k: Array in some: _asked[k] = -HEAD
		return false
	_put(cam, some, Prewarm.marked); _shown = 2; for k: Array in some: _asked[k] = Time.get_ticks_msec()   # 頼むだけなら、一度描けばよい
	return true

# まだ行かない所 (at、世界の座標) で見える物を、先に頼んでおく。地図で指している間に、毎コマ呼ぶ。見える物を集めるのは、行き先が変わった時だけ
var _bound := Vector3.INF; var _wish := []   # その行き先 / そこで見える物の、まだ頼んでいない描き方
func soon(cam: Camera3D, p: Planet, at: Vector3) -> void:
	if at != _bound:
		_bound = at; _wish = []; _gather(p, at)
		if _held.has(p): for h: Array in _held[p][1]: if _look(p, h[3], h[4], at) > SPECK: _wish.append_array(h[2])
	if _wish.is_empty() or is_instance_valid(_plate): return
	_wish = _wanting(_wish).filter(func(k: Array) -> bool: return not _made.has(k)); _ask(cam, _wish.slice(0, 1))
static func asking() -> bool: return is_instance_valid(_plate)   # 板を描いている間か
func _wane() -> void:   # 描き終わった板を片づける。毎コマ呼ぶ
	if is_instance_valid(_plate): _shown += 1; if _shown > 3: _plate.queue_free()

# 始まりに必ず使う分 (空、遠くで光る物) は、読み込みの画面の下で描かれる初めの一コマに、まとめて描く。始まってから作ると、最初の6秒に短い停止が並ぶ。元の文は先に頼んである (web/first.gz) ので、読み込みは延びない
func open(cam: Camera3D) -> void: _lay(cam, _todo.keys().filter(func(k): return _todo[k][1]))

func _lay(cam: Camera3D, keys: Array) -> void:
	_put(cam, keys, func(m): return m); for k: Array in keys: _made[k] = _todo[k][0]; _todo.erase(k)
func _put(cam: Camera3D, keys: Array, skin: Callable) -> void:   # skin は、材質から、板に着せる材質を作る
	if is_instance_valid(_plate): _plate.queue_free()
	_plate = Node3D.new(); cam.add_child(_plate); _shown = 0
	for k: Array in keys: var n := _board(k); n.material_override = skin.call(n.material_override); _plate.add_child(n)
func _board(k: Array) -> GeometryInstance3D:
	var quad := QuadMesh.new()
	var n: GeometryInstance3D = Shape.speck(quad) if k[-1] else MeshInstance3D.new()
	if not k[-1]: n.mesh = quad
	n.material_override = _todo[k][0]; n.layers |= LAYER; n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; n.transform = Transform3D(Basis.from_scale(Vector3.ONE * (1.0 if k[-1] else 1e-5)), Vector3(0, 0, -FAR))
	return n
