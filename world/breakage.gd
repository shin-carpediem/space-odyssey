class_name Breakage extends Node3D
# 星一つの、大きな物の欠け。技は hit(所, 半径) と言うだけで、そこに何があるかを知らなくてよい。
# 山も滝の崖も遺構も、持ち主が add で一度載せれば、範囲にかかった所だけが欠け、当たりも合い、記録に残り、heal で戻る。
# 欠けの深さは、いつも無傷の形の表面から測り、そこの厚みの SHARE 倍まで。前に欠けた所は、当て直しても深くならない。だから何度当てても、芯と元の姿が残る
const SHARE := .36           # 厚みに対する、欠けの深さの上限
const CLEAN := .24           # 水晶の角の、同じ上限。両側から落ちても、太い芯が残る
const FLAKE := 2.4           # 深さに対する、欠けの広さの上限
const BITE := .35            # 技の半径に対する、欠け一つの半径
const SPOTS := 5             # 一度の当たりで、一つの物に付く欠けの数
const WORTH: Array[float] = [.3, .12, 0.0]   # 技に見合う大きさの、この割合より大きな欠けを、まず探す。無ければ次の割合で (細い木の林など)。最後の、どんな小傷でもよい時は一つだけ (上限を小傷で使い切らない)
const STEPS := 4             # 戻るときに、欠けが浅くなる段の数

class Host:
	var id: String; var at: Transform3D; var mesh: Mesh; var mid: Vector3; var reach: float   # 置き場所 (星の座標)、形、それを包む球
	var show: Callable        # 欠けた形を渡すと、無傷の形の代わりに見せる。null なら無傷に戻す
	var most := INF           # 欠け一つの半径の上限
	var limit := 24           # 欠けの数の上限
	var aim := true           # 狙いの線が当たるか
	var tall := 1.0           # 欠けを、物の縦の向きへ引き伸ばす倍率。太い幹は、木目に沿って縦に長く裂ける
	var flat := 1.0           # 欠けの深さの、広さに対する割合の上限 (1 なら半球)。山の斜面は、浅く広く崩れる
	var worn := false         # なだらかな山肌。くぼみの縁の二か所を崩す
	var hollow := false       # 中に洞窟がある
	var slim := false         # 細い脚や棒を組んだ物。端の面に当たると、長さを厚みと取り違えて断ち切るので、そこの太さに合わせて小さく欠けさせる
	var tide := 0.0           # 海に立つ物の、海面の高さ (星の中心から)。欠けは水面のすぐ上で止める。底が水をかぶると、海の色の透けた面に見える
	var bed := 0.0; var ground := func(_dir: Vector3) -> float: return -INF   # ふもとに薄い土砂を敷いた物。欠けは、地面 (Breakage.ground と同じ) からこの高さで止める。敷物に穴があくと、下の草地が見える
	var halls := []; var floors := PackedVector3Array()   # 中を歩ける道 [[まん中 (物の座標) と太さ], …] と、その床 (星の座標)。大きな欠けは、床のすぐ下で止める
	var low := 0.0            # えぐれた跡で、置き場所が元の地面より下がっている分
	var posts := []; var fell := 0   # 折れてよい柱 [足もと, 頂, 太さの半径] (物の座標) と、折れてよい本数
	var solid: Cut.Solid; var bites := []   # [星の座標の中心, 半径, 種, 平たさ]。平たさは、表面の向き × 深さの割合 (1 なら丸い)。薄い物は、突き抜けずに広く浅く剥がれる。種が負なら、-種-1 番の柱が、頂から半径の長さだけ折れて無くなった所
	var chunks: Array[Array] = []           # いま見えている欠けの塊 (星の座標)
	var now := []; var local := []          # 削りかけの形と、その塊 (物の座標)。次の当たりは、ここに足して削る
	var also: Grove           # 欠けと一緒に、まわりの枝も落ちる物 (巨木の森)
	var late := []            # 決まったが、まだ削っていない欠け。異物は一つ削るごとに見せる
	var hits := []; var task := -1; var made := {}; var stale := false   # 待っている当たり / 裏の糸の仕事とその結果 / 描き直しが要るか
	var level := 0; var full := []          # 戻る途中の段と、戻り始める前の欠け
	var from := Vector3.INF; var told := false   # どの所から唱えた流れで戻っているか / 塵と光を呼んだか

var hosts := {}              # id -> Host
var log := {}                # 記録: id -> [[x, y, z, 半径, 種, 平たさの向き x, y, z, 割合], …] (物の座標)。セーブに入れるのは持ち主 (scars.gd)
var noted := func(id: String, list: Array) -> void: log[id] = list   # 記録を書く先
var ground := func(_dir: Vector3) -> float: return -INF   # その向きの地面の、星の中心からの距離。裏の糸からも呼ぶ
var broke := Callable()      # 欠けた所を知らせる先: (中心, 外向き, 半径, 中身の材質)
var gather := Callable()     # 戻る欠けへ塵と光を集める先: ([[中心, 外向き, 半径, 流れの中心からの割合], …], k)
var _healing: Array[Host] = []
var _open := {}              # 欠けのある物。当たりは、これだけを調べる
var _solids := {}            # Mesh -> 中身の詰まった形。同じ形の物で分け合う
var _busy: Array[Host] = []
var _told: Array[Array] = []; var _lock := Mutex.new()   # 裏の糸が見つけた、これから欠ける所: [物, 欠け]。破片を先に飛ばす

# dress: 欠け方の決まりを h に持たせる。前のセーブの欠けは、載せるとすぐ裏の糸で削り始めるので、その前に呼ぶ
func add(id: String, mesh: Mesh, at: Transform3D, show: Callable, most := INF, limit := 24, posts := [], fell := 0, tall := 1.0, dress := Callable()) -> Host:
	var h := Host.new(); h.tall = tall; h.posts = posts; h.fell = fell; h.id = id; h.mesh = mesh; h.at = at; h.show = show; h.most = most; h.limit = limit
	var box := at * mesh.get_aabb(); h.mid = box.get_center(); h.reach = box.size.length() / 2; hosts[id] = h
	for b in log.get(id, []): if int(b[4]) >= -posts.size(): h.bites.append([at * Vector3(b[0], b[1], b[2]), float(b[3]), int(b[4]), (at.basis * Vector3(b[5], b[6], b[7])).normalized() * float(b[8])])
	if dress: dress.call(h)
	if not h.bites.is_empty(): h.stale = true; _start(h)
	return h
# まとめて描いている中の i 番目を載せる。欠けている間だけ、一つ抜き出して別に描く
func add_one(id: String, mm: MultiMesh, i: int, at: Transform3D, most := INF, limit := 24, posts := [], fell := 0, to: Node3D = self) -> Host:
	var own: Array[MeshInstance3D] = [null]
	return add(id, mm.mesh, at, func(m):
		if (m != null) != (own[0] != null): mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 1e-4), at.origin) if m else at)
		if m == null:
			if own[0]: own[0].queue_free(); own[0] = null
			return
		if own[0] == null: own[0] = MeshInstance3D.new(); own[0].transform = at; to.add_child(own[0])
		own[0].mesh = m, most, limit, posts, fell)
# 回りつづける物の置き場所を、いまの向きに合わせる。欠けも一緒に回す。裏で削っている間は動かさない
func move(h: Host, at: Transform3D) -> void:
	if h.task >= 0 or h.at == at: return
	var by := at * h.at.affine_inverse(); h.at = at; h.mid = by * h.mid
	for list: Array in [h.bites, h.full]: for i in list.size(): var b: Array = list[i]; list[i] = [by * b[0], b[1], b[2], by.basis * b[3]]
	for c: Array[Plane] in h.chunks: for i in c.size(): c[i] = by * c[i]
func drop(id: String) -> void:
	var h: Host = hosts.get(id)
	if h == null: return
	_finish(h, false); hosts.erase(id); _healing.erase(h); _open.erase(h)

# --- 壊す ---
# at から r 以内にかかった物を、かかった所だけ欠けさせる。safe(向き) が真の所は守られている
func hit(at: Vector3, r: float, safe := Callable()) -> void:
	for h: Host in hosts.values():
		if h.mid.distance_to(at) > h.reach + r or (safe and safe.call(h.mid.normalized())): continue
		if h.hits.size() < 6: h.hits.append([at, r])   # 続けざまの技は、まとめて一度に描き直す
		_start(h)

func _start(h: Host) -> void:
	if h.task >= 0: return
	if h.solid == null:
		if not _solids.has(h.mesh):
			var s := Cut.read(h.mesh, core_of); _solids[h.mesh] = s
			for q in s.parts: if q[2] is Material and q[2].has_meta("tuft"): s.tufts[q[1]] = PackedInt32Array(); q[2] = null
		h.solid = _solids[h.mesh]
	if h.also: h.also.wood = h.solid.parts[0][0]; h.also.bark = h.solid.parts[0][1]; h.also.read(not h.bites.is_empty() or not h.hits.is_empty())
	var hits := h.hits; h.hits = []; h.stale = false
	h.task = WorkerThreadPool.add_task(_work.bind(h, h.bites.duplicate(), hits, h.now, h.chunks.duplicate(), h.local.duplicate(), h.late)); h.late = []; _busy.append(h)

# 裏の糸で: 当たった所を探し、新しい欠けだけをくり抜く。戻る途中など、now が空なら、無傷の形から削り直す。
# now、chunks、local は、始める時に表の糸が渡す。h から読むと、その間に heal が差し替えて、エンジンごと落ちる
func _work(h: Host, bites: Array, hits: Array, now: Array, chunks: Array, local: Array, late: Array) -> void:
	h.solid.mold(); _pave(h); var fresh := []; var add: bool = not now.is_empty(); var had := bites.size() if add else 0   # 今の形に、もう入っている欠けの数
	for q: Array in hits:   # 型については、cut.gd のはじめを参照
		for find: Callable in [_snaps, _spots]:
			var got: Array = find.call(h, bites + late, q[0], q[1]); fresh.append_array(got)
			for f: Array in got: var b: Array = f[0]; if b.size() > 2: late.append(b)
	_lock.lock(); _told.append([h, fresh]); _lock.unlock()
	var once := 1 if h.solid.closed else late.size(); var struck := not late.is_empty(); bites.append_array(late.slice(0, once)); late = late.slice(once)
	var into := h.at.affine_inverse(); var parts: Array = now if add else h.solid.parts
	if not add: chunks = []; local = []
	for b: Array in bites.slice(had):
		var own: Array[Array] = []
		for one: Array in _chunks(h, b):
			var c: Array[Plane] = one; var m: Array[Plane] = []
			for f in c: m.append(into * f)
			own.append(m); chunks.append(c)
		var split := Cut.aside(parts, h.solid, own); parts = split[0]
		for one: Array in own:
			var m: Array[Plane] = one
			parts = Cut.carve(parts, h.solid, m, local, clampf(_wide(h, b) / (14.0 if h.solid.soft else 7.0), .12, 2.4 if h.solid.steps else 4.0) / h.at.basis.get_scale().length() * sqrt(3)); local.append(m)
		Cut.rejoin(parts, split[1])
	var seen := Cut.tidy(parts); var also := []
	if h.also and not bites.is_empty(): also = h.also.shear(seen, bites.map(func(b: Array) -> Array: var at: Vector3 = b[0]; return [into * at, b[1]])); seen = also[0]
	h.made = {"now": parts, "local": local, "parts": seen, "also": also, "bites": bites, "chunks": chunks, "struck": struck, "late": late}

static func _wide(h: Host, b: Array) -> float:   # 割れ口の細かさを決める、欠けの幅
	var r: float = b[1]; var sd: int = b[2]
	if sd < 0: r = h.posts[-sd - 1][2]; r *= 2 * h.at.basis.get_scale().x   # 柱の太さは物の座標
	return r
# 欠け一つをくり抜く塊。大きな一つのふちに、小さなものを重ねる。一つだけだと、ふちが定規で切ったようにまっすぐになる
const LOBES := 3
static func _chunks(h: Host, b: Array) -> Array[Array]:
	var out: Array[Array] = [_chunk(h, b)]; var sd: int = b[2]; var r: float = b[1]; var mid: Vector3 = b[0]; var lay: Vector3 = b[3]
	if sd < 0 or h.solid.smooth: return out
	if h.solid.soft: return _slides(h, b)
	var rng := RandomNumberGenerator.new(); rng.seed = sd; var n := lay.normalized(); var x := n.cross(Vector3(.21, .32, .93)).normalized()
	for i in LOBES: out.append(_chunk(h, [mid + _long(h, x.rotated(n, (i + rng.randf_range(-.3, .3)) * TAU / LOBES), h.tall) * r * rng.randf_range(.55, .72), r * rng.randf_range(.3, .48), sd + i + 1, lay], r))
	return out
static func _chunk(h: Host, b: Array, lid := 0.0) -> Array[Plane]:   # lid: 上へ開く高さ。小さなものも、大きな一つと同じ高さまで開く
	var mid: Vector3 = b[0]; var r: float = b[1]; var sd: int = b[2]; var lay: Vector3 = b[3]
	if sd >= 0 and h.solid.smooth: return _facets(h, mid, r, sd, lay)
	if sd >= 0:   # 氷の壁は平らで広いので、一枚の大きな面が、まっすぐな長いふちになって見える。面を細かくして、丸みのあるふちにする
		var c := Cut.chunk(Vector3.ZERO, r, sd, 28, .66) if h.bed > 0 else Cut.chunk(Vector3.ZERO, r, sd); var k := lay.length(); var n := lay.normalized(); var x := n.cross(Vector3(.21, .32, .93) if h.tall == 1 else h.at.basis.y).normalized(); var turn := Basis(x, n, x.cross(n)); var flat := Transform3D(turn * Basis.from_scale(Vector3(1, k, h.tall)) * turn.inverse(), mid); var laid: Array[Plane] = []
		var open := n.dot(mid.normalized()) > .6   # 上を向いた面のくぼみは、上へ開く。せり上がった縁に、くぐれない薄いひさしを残さない
		var down := (-mid.normalized()).slide(n).normalized(); var gap := down.rotated(n, 1.6 + sd * .37)   # なだらかな山肌では、縁の二か所をなだらかに崩す。まわりじゅうが切り立つと、皿を貼ったように見える
		for f in c:
			var rim := f.normal.slide(n).normalized()
			if h.worn and not open and (rim.dot(down) > .6 or rim.dot(gap) > .75): f = Plane((rim - n * 1.2).normalized(), r * .8 / sqrt(2.44))
			if open and f.normal.dot(n) > -.55: var out := f.normal.slide(n); f = Plane((out.normalized() - n * .7).normalized(), maxf(f.d, r * .55) * .82) if out.length() > .2 else Plane(n, maxf(r, lid) / k)
			laid.append(flat * f)
		if h.tide > 0: laid.append(Plane(-mid.normalized(), -.3 - h.tide))
		if h.bed > 0: laid.append(_bed(h, mid, maxf(r, lid)))
		if r > 1 and not h.floors.is_empty(): laid.append_array(_spare_floor(h, mid, maxf(r, lid)))   # 洞窟の中の技の跡は、これより小さく浅い
		if open or h.worn and h.hollow: laid.append(flat * Plane(n, maxf(r, lid) / k))   # 縁を崩した塊は外へ開くので、洞窟では向かいの壁まで届いてしまう
		return laid
	var post: Array = h.posts[-sd - 1]; var foot: Vector3 = post[0]; var top: Vector3 = post[1]; var w: float = post[2]; w *= h.at.basis.get_scale().x * 1.5; var y := (h.at.basis * (top - foot)).normalized(); var x := y.cross(Vector3(.21, .32, .93)).normalized(); var out: Array[Plane] = []
	for i in 6: out.append(Plane(x.rotated(y, i * TAU / 6), mid + x.rotated(y, i * TAU / 6) * w))
	out.append(Plane(y, mid + y * w)); out.append(Plane((-y + x * .3).normalized(), mid - y * r)); return out   # 折れ口は斜め

# 中の道の床を、初めに一度だけ測る
static func _pave(h: Host) -> void:
	if h.halls.is_empty() or not h.floors.is_empty(): return
	var into := h.at.affine_inverse().basis; var out := PackedVector3Array()
	for way: Array in h.halls: for i in way.size() - 1:
		var a: Vector4 = way[i]; var b: Vector4 = way[i + 1]; var long := ceili((Vector3(b.x, b.y, b.z) - Vector3(a.x, a.y, a.z)).length() / 1.5)
		for k in long:
			var q := a.lerp(b, float(k) / long); var c := Vector3(q.x, q.y, q.z); var up := (into * (h.at * c).normalized()).normalized(); var side := (Vector3(b.x, b.y, b.z) - Vector3(a.x, a.y, a.z)).cross(up).normalized()
			for s: float in [-.7, -.35, 0.0, .35, .7]: var from := c + side * q.w * s; var f := h.solid.first_face(from, from - up * q.w * 2); if not f.is_empty(): out.append(h.at * (f[0] as Vector3))
	h.floors = out
# 大きな欠けの端が、中の道にかかる時に、床を残す面。床が 1 m より深くえぐれると、中では壁を登れないので、歩いて通れなくなる
const SHALLOW := .6          # 床から、これより下は削らない (m)
static func _spare_floor(h: Host, mid: Vector3, r: float) -> Array[Plane]:
	var up := mid.normalized(); var top := -INF
	for q in h.floors: if (q - mid).slide(up).length_squared() < (r + 1) * (r + 1): top = maxf(top, q.dot(up))
	if top == -INF: return []
	return [Plane(-up, SHALLOW - top)] if mid.dot(up) > top - SHALLOW else [Plane(up, top - 2)]   # 床より下の崖の欠けは、床を 2 m 残して止める

# 敷いた土砂のすぐ上を、地面の傾きに沿って通る面。欠けは、その上だけ
static func _bed(h: Host, mid: Vector3, r: float) -> Plane:
	var up := mid.normalized(); var x := up.cross(Vector3(.21, .32, .93)).normalized(); var ground := h.ground; var at: Array[Vector3] = []
	for i in 17: var way := (mid + x.rotated(up, i * TAU / 8) * (0.0 if i == 16 else r * (1.25 if i < 8 else .6))).normalized(); var y: float = ground.call(way); at.append(way * (y + h.bed))   # 地面はうねるので、いちばん高い所に合わせる
	var n := (at[0] - at[4]).cross(at[2] - at[6]).normalized(); var top := -INF
	if n.dot(up) < 0: n = -n
	for q in at: top = maxf(top, n.dot(q))
	return Plane(-n, -top)

# 砂のくぼみ。丸くなめらかなすり鉢
static func _slides(h: Host, b: Array) -> Array[Array]:
	var mid: Vector3 = b[0]; var r: float = b[1]; var lay: Vector3 = b[3]; var n := lay.normalized(); var out: Array[Array] = [_bowl(mid, n.cross(Vector3(.21, .32, .93)).normalized() * r * .8, n * r * .8 * lay.length(), r * .8)]
	return out
static func _bowl(mid: Vector3, long: Vector3, deep: Vector3, wide: float) -> Array[Plane]:   # 楕円体。long: 長い半径 / deep: 深さ / wide: 残りの半径
	var up := mid.normalized(); var turn := Basis(long.normalized(), deep.normalized(), long.cross(deep).normalized()); var size := Vector3(long.length(), deep.length(), wide); var out: Array[Plane] = []; const N := 40
	for i in N:
		var y := 1 - (i + .5) * 2 / N; var a := i * 2.399963; var q := Vector3(cos(a) * sqrt(1 - y * y), y, sin(a) * sqrt(1 - y * y)); var f := (turn * (q / size)).normalized(); var p := turn * (q * size); var side := f.slide(up)
		if f.dot(up) > -.6 and side.length() > .2: f = (side.normalized() - up * .7).normalized(); p = p.slide(up)   # 砂は張り出さない。上へ開いた、崩れた角度の斜面になる
		elif f.dot(up) > 0: continue
		out.append(Plane(f, mid + p))
	out.append(Plane(up, mid + up * wide * 2)); return out

static func _long(h: Host, d: Vector3, by: float) -> Vector3: var y := h.at.basis.y.normalized(); return d + y * d.dot(y) * (by - 1)
# 水晶の角を落とす塊。へき開に沿った大きな平らな面が、角を斜めに落として表へ抜け、もう一方の端は短い段で終わる。向きの違う面を何枚も並べると、丸くかじったように見える
static func _facets(h: Host, mid: Vector3, r: float, sd: int, lay: Vector3) -> Array[Plane]:
	var rng := RandomNumberGenerator.new(); rng.seed = sd; var out: Array[Plane] = []; var n := lay.normalized(); var k := lay.length(); var a := h.at.basis.y.cross(n).normalized(); var y := n.cross(a)
	if rng.randf() < .5: y = -y   # 段が下か、上か
	var foot := mid - y * r * .7 - n * r * k; var top := mid + y * r * rng.randf_range(.9, 1.1) + n * r * .05; var side := a * rng.randf_range(-.12, .12)
	for f: Vector3 in [((top - foot).normalized().cross(a) * signf((top - foot).normalized().cross(a).dot(-n)) + side).normalized(), (-y - n * .25 - side).normalized()]: out.append(Plane(f, foot))
	for f: Vector3 in [a, -a, y, n]: out.append(Plane(f, f.dot(mid) + r * (2.0 if absf(f.dot(a)) > .5 else 1.3)))
	return out

# 当たりの球が幹にかかった柱を折る。形は _spots と同じ
func _snaps(h: Host, bites: Array, at: Vector3, r: float) -> Array:
	var out := []; var rng := RandomNumberGenerator.new(); rng.seed = hash(at.snapped(Vector3.ONE * .1)) + 1; var gone: Array[int] = []
	for b: Array in bites: var sd: int = b[2]; if sd < 0: gone.append(-sd - 1)
	for i in h.posts.size():
		if gone.size() + out.size() >= h.fell: break
		var foot: Vector3 = h.posts[i][0]; var top: Vector3 = h.posts[i][1]; var thick: float = h.posts[i][2]; foot = h.at * foot; top = h.at * top; var near := Geometry3D.get_closest_point_to_segment(at, foot, top)
		if i in gone or near.distance_to(at) > r * .7 or r < thick * h.at.basis.get_scale().x: continue   # 幹より小さな技では、欠けるだけ
		var cut := foot.distance_to(top) * (1 - clampf(foot.distance_to(near) / foot.distance_to(top), .2, .6) * rng.randf_range(.8, 1.2)); out.append([[top, cut, -i - 1, Vector3.UP], (near - at).normalized(), h.solid.parts[0][2]])
	return out

# 当たりの球の中に見えている表面から、欠けの中心を選ぶ: [[中心, 半径, 種, 平たさ], 外向き, 中身の材質]
func _spots(h: Host, bites: Array, at: Vector3, r: float) -> Array:
	var rng := RandomNumberGenerator.new(); rng.seed = hash(at.snapped(Vector3.ONE * .1)); var into := h.at.affine_inverse(); var up := at.normalized(); var box := h.solid.box; var found := []; var many := 0
	for b: Array in bites: var sd: int = b[2]; if sd >= 0: many += 1
	for i in 36 if h.solid.cover.is_empty() else 300:   # 水のかかる所では、水の外の岩が見つかるまで多めに
		var from := at; var to := h.at * (box.position + box.size * Vector3(rng.randf(), rng.randf(), rng.randf()))   # 中心から物へ
		if posmod(i, 2) == 0: var d := Vector3(rng.randfn(), rng.randfn(), rng.randfn()).normalized(); from = at + (d if d.dot(up) > 0 else -d) * r; to = at   # 球の上の側から中心へ
		elif to.distance_to(at) > r: to = at + (to - at).normalized() * r
		var s := h.solid.first_face(into * from, into * to)
		if s.is_empty(): continue
		var p: Vector3 = s[0]; var n: Vector3 = s[1]; p = h.at * p; n = (into.basis.transposed() * n).normalized(); var land: float = ground.call(p.normalized())
		if p.length() > land + (h.bed + .4 if h.bed > 0 else -.5 - h.low) and p.length() > h.tide + .6: found.append([p, n, s[0], p.distance_to(at)])   # 土の中は欠けさせない
	var seen := found
	if h.solid.smooth: found = _corners(h, found, at, r)
	if h.solid.cover.size() > 0:   # 水の幕の裏や、水面の下は後まわし。欠けても外から見えない
		for f: Array in found: var n: Vector3 = f[1]; var l: Vector3 = f[2]; var far: float = f[3]; if h.solid.veiled(l, (h.at.basis.transposed() * n).normalized(), 14): f[3] = far + r
	found.sort_custom(func(a: Array, b: Array) -> bool: var c: float = a[3]; var d: float = b[3]; return c < d); var out := []
	for worth: float in WORTH:
		if out.is_empty() and (worth >= .3 or not h.solid.smooth): _pick(h, bites, found, r, worth, SPOTS if worth > 0 else 1, h.limit - many, rng, out)
	if out.is_empty() and not seen.is_empty(): var p: Vector3 = seen[0][0]; var n: Vector3 = seen[0][1]; var l: Vector3 = seen[0][2]; out.append([[p, minf(r * BITE, h.most) * .3], n, h.solid.parts[maxi(h.solid.inside(l - (into.basis * n).normalized() * .1), 0)][2]])   # もう欠ける所がなくても、当たれば、表面が砕けて散る
	return out

# 水晶は面のまん中ではなく角から欠ける。見えている所から厚みのまん中へ入り、横へ進んで、近い方のふちへ寄せる。面に沿って進むと、薄い板の表のゆるい稜を角と取り違え、板のまん中に窓があく
func _corners(h: Host, found: Array, at: Vector3, r: float) -> Array:
	var out := []
	for f: Array in found:
		var n: Vector3 = f[1]; var l: Vector3 = f[2]; var face := (h.at.basis.transposed() * n).normalized(); var d := Vector3.UP.cross(face).normalized()
		if d == Vector3.ZERO: continue
		var deep := h.solid.thick(l, -face)
		if deep == INF:   # 地面に置いた、底のない板。土から出ている分を厚みとみなす
			var q: Vector3 = f[0]; var land: float = ground.call(q.normalized()); deep = maxf(q.length() - land, 0) / h.at.basis.get_scale().x
			if deep > h.solid.box.size.x / 2: continue
		l -= face * deep / 2; var one := h.solid.thick(l, d); var two := h.solid.thick(l, -d)
		if one == INF or two == INF: continue
		var side := d if one < two else -d; l += side * minf(one, two) * .985; var p := h.at * l   # ちょうどふちの上からは、厚みを測れない
		var away := p.distance_to(at)
		if away < r: out.append([p, ((h.at.basis * side).normalized() + n * clampf(deep / (one + two) * .5, .0, .5)).normalized(), l, away])   # 薄い板では、板の幅の向きへ深く落とす
	return out

func _pick(h: Host, bites: Array, found: Array, r: float, worth: float, most_new: int, room: int, rng: RandomNumberGenerator, out: Array) -> void:
	var into := h.at.affine_inverse()
	for f: Array in found:
		var p: Vector3 = f[0]; var n: Vector3 = f[1]; var l: Vector3 = f[2]
		if out.size() >= mini(most_new, room): break
		var way: Vector3 = (into.basis * -n).normalized(); var deep := h.solid.thick(l, way, h.solid.box.size.length() * .012)
		if h.solid.smooth and deep == INF: continue
		var most := minf(h.most, INF if deep == INF else (h.at.basis * way * deep).length() * (CLEAN if h.solid.smooth else SHARE)); var size := minf(r * BITE * rng.randf_range(.8, 1.1) * (1.5 if h.solid.smooth else 1.0), minf(most * FLAKE, h.most))
		if h.slim: size = minf(size, _tip(h, l, way, deep) * SHARE)
		if size < maxf(minf(r * BITE, h.most) * worth, .2) or bites.any(_near.bind(h, p, size)) or out.any(func(o: Array) -> bool: return _near(o[0], h, p, size)): continue   # もう欠けている所は、深くしない
		var flat := minf(h.flat, most / size); var sd := posmod(rng.randi(), 100000); var tried := 0; var old := bites + out.map(func(o: Array) -> Array: return o[0])
		while tried < 3 and not h.solid.smooth and (_dries(h, [p, size, sd, n * flat]) or _severs(h, [p, size, sd, n * flat], old)): size *= .7; sd = posmod(sd + 7919, 100000); flat = minf(h.flat, most / size); tried += 1
		if tried == 3: continue
		var part := h.solid.inside(l + way * deep * .02 if deep < INF else l + way * .1)
		out.append([[p, size, sd, n * flat], n, h.solid.parts[maxi(part, 0)][2]])

# 欠け b を付けると、支えのない岩が宙に残るか。まわりを縦の柱に分け、柱ごとに中身の残る区間を求めて、隣どうしのつながりをたどる。
# 調べる広さの端か、もとの底まで続いていれば、支えがある。柱の間隔より細いかけらと、調べる広さ (半径の 1.7 倍) より大きな塊は、見つからない
func _severs(h: Host, b: Array, old: Array) -> bool:
	var mid: Vector3 = b[0]; var r: float = b[1]; var into := h.at.affine_inverse(); var all: Array[Array] = _chunks(h, b)
	for o: Array in old:
		var at: Vector3 = o[0]; var wide: float = o[1]
		if at.distance_to(mid) < (wide + r) * h.tall * 1.6: all.append_array(_chunks(h, o))
	var posts := clampi(ceili(r * 2.8), 18, 56); var step := r * 3.4 / h.at.basis.get_scale().x / posts; var c := into * mid; var cuts: Array[Array] = []; var near: Array[AABB] = []
	for one: Array in all:
		var m: Array[Plane] = []
		for f: Plane in one: m.append(into * f)
		var box := Cut.bounds(m, h.solid.box)
		if box.size != Vector3.ZERO: cuts.append(m); near.append(box)
	var top := h.solid.box.end.y + step; var end := h.solid.box.position.y - step
	var from: Array[int] = []; var low := PackedFloat32Array(); var high := PackedFloat32Array(); var held := PackedByteArray(); var hurt := PackedByteArray(); var root := PackedInt32Array()
	for i in posts * posts:   # 柱 i の区間は、from[i] から from[i + 1] の手前まで
		from.append(low.size()); var x := posmod(i, posts); var z := floori(i / float(posts)); var foot := Vector3(c.x + (x - posts / 2.0 + .513) * step, top, c.z + (z - posts / 2.0 + .487) * step)
		var side := x == 0 or z == 0 or x == posts - 1 or z == posts - 1; var spans := _spans(h.solid, foot, end); var base := spans[-1].x if spans.size() > 0 else 0.0
		for q: Vector2 in _less(spans, cuts, near, foot):
			var whole := spans.has(q)
			if q.y - q.x < step * .05: continue
			root.append(low.size()); low.append(q.x); high.append(q.y); held.append(1 if side or absf(q.x - base) < 1e-4 else 0); hurt.append(0 if whole else 1)
	from.append(low.size())
	var head := func(k: int) -> int:
		while root[k] != k: k = root[k]
		return k
	for i in posts * posts:
		for next: int in [i + 1 if posmod(i, posts) < posts - 1 else -1, i + posts if i + posts < posts * posts else -1]:
			if next < 0: continue
			for a in range(from[i], from[i + 1]):
				for d in range(from[next], from[next + 1]):
					if low[a] > high[d] + step * .1 or low[d] > high[a] + step * .1: continue
					var one: int = head.call(a); var two: int = head.call(d)
					if one == two: continue
					root[two] = one; held[one] = held[one] | held[two]; hurt[one] = hurt[one] | hurt[two]
	var tall := {}
	for k in low.size(): var one: int = head.call(k); var had: float = tall.get(one, 0.0); tall[one] = had + high[k] - low[k]
	for k: int in tall: var sum: float = tall[k]; if held[k] == 0 and hurt[k] == 1 and sum > step * .15: return true
	return false
# 棒の端の面に当たった時の、そこの太さ。横腹や、広い所なら INF
static func _tip(h: Host, l: Vector3, way: Vector3, deep: float) -> float:
	var q := l + way * minf(deep, 2.5) * SHARE; var x := way.cross(Vector3(.21, .32, .93)).normalized(); var wide := 0.0
	for d: Vector3 in [x, x.cross(way)]: wide = maxf(wide, h.solid.thick(q, d) + h.solid.thick(q, -d))
	return wide if wide < deep * .7 else INF
# 欠け b が、上を流れる川の底や、幹の芯を抜くか
func _dries(h: Host, b: Array) -> bool:
	if h.solid.bed.is_empty(): return false
	var mid: Vector3 = b[0]; var r: float = b[1]; var all := _chunks(h, b)
	for q in h.solid.bed:
		var p := h.at * q
		if p.distance_to(mid) < r * 2 * h.tall and _within(all, p) and h.solid.inside(q) >= 0: return true
	return false
static func _within(all: Array[Array], p: Vector3) -> bool:
	for one: Array in all:
		var c: Array[Plane] = one
		if Cut.within(c, p): return true
	return false
# 真上の from から下へ、中身のある区間 (下の高さ, 上の高さ) を、上から順に
static func _spans(solid: Cut.Solid, from: Vector3, end: float) -> Array[Vector2]:
	var out: Array[Vector2] = []; var open: Array[int] = [0]; var top: Array[float] = [0.0]
	solid.walk(from, Vector3.DOWN, func(at: Vector3, _n: Vector3, way: int, _part: int) -> bool:
		var was := open[0]; open[0] = maxi(was - way, 0)
		if was == 0 and open[0] > 0: top[0] = at.y
		if was > 0 and open[0] == 0: out.append(Vector2(at.y, top[0]))
		return false)
	if open[0] > 0: out.append(Vector2(end, top[0]))   # 底の抜けた形
	return out
# spans から、塊 cuts のかかる所を除いた残り
static func _less(spans: Array[Vector2], cuts: Array[Array], near: Array[AABB], at: Vector3) -> Array[Vector2]:
	var left := spans
	for i in cuts.size():
		var b := near[i]; var one := cuts[i]
		if left.is_empty() or at.x < b.position.x or at.x > b.end.x or at.z < b.position.z or at.z > b.end.z: continue
		var lo := -INF; var hi := INF
		for f: Plane in one:
			var rest := f.d - f.normal.x * at.x - f.normal.z * at.z
			if absf(f.normal.y) < 1e-6:
				if rest < 0: lo = INF; break
			elif f.normal.y > 0: hi = minf(hi, rest / f.normal.y)
			else: lo = maxf(lo, rest / f.normal.y)
		if lo >= hi: continue
		var out: Array[Vector2] = []
		for q in left:
			if q.y <= lo or q.x >= hi: out.append(q); continue
			if q.x < lo: out.append(Vector2(q.x, lo))
			if q.y > hi: out.append(Vector2(hi, q.y))
		left = out
	return left

# 半径 size の欠けを p に付けると、前の欠け b と重なるか
static func _near(b: Array, h: Host, p: Vector3, size: float) -> bool:
	var mid: Vector3 = b[0]; var r: float = b[1]; var sd: int = b[2]
	return _long(h, p - mid, 1 / h.tall).length() < (r + size) * .8 if sd >= 0 else Cut.within(_chunk(h, b), p)

func _process(_dt: float) -> void: settle()
# 出来上がった形を見せる。一コマに一つずつ
func settle(all := false) -> void:
	_burst()
	for h: Host in _busy.duplicate():
		if not all and not WorkerThreadPool.is_task_completed(h.task): continue
		_finish(h, true)
		if not all: return
func _finish(h: Host, use: bool) -> void:
	if h.task < 0: return
	WorkerThreadPool.wait_for_task_completion(h.task); h.task = -1; _busy.erase(h)
	if not use: h.made = {}; return
	_burst()
	var struck: bool = h.made.struck; h.late = h.made.late
	if h.stale and not struck and h.bites.is_empty():   # 裏で削っている間に、戻り終わった
		h.stale = false; h.made = {}; _whole(h)
		if not h.hits.is_empty(): _start(h)
		return
	if h.also: h.also.show(h.made.also, struck)
	if h.stale and not struck:   # 裏で削っている間に、戻る段が進んだ。一つ前の段として見せてから、削り直す。捨てると、計算が遅い時に、終わりまで姿が変わらない
		h.chunks.assign(h.made.chunks); h.show.call(Cut.mesh(h.made.parts, true)); h.made = {}; h.now = []; _start(h); return
	h.stale = false; h.bites = h.made.bites; h.chunks.assign(h.made.chunks); h.now = h.made.now; h.local = h.made.local
	if h.chunks.is_empty(): _open.erase(h)
	else: _open[h] = true
	if struck: h.full = []; h.level = 0; _healing.erase(h); _note(h)   # 戻る途中でまた壊れたら、そこで止まる
	h.show.call(Cut.mesh(h.made.parts, true) if not h.bites.is_empty() else null); h.made = {}
	if not h.hits.is_empty() or not h.late.is_empty(): _start(h)
func _whole(h: Host) -> void:
	_healing.erase(h); h.bites = []; h.now = []; h.local = []; h.full = []; h.level = 0; h.chunks.clear(); _open.erase(h); h.show.call(null)
	if h.also: h.also.show([], false)
# 破片と土煙は、欠ける所が決まりしだい飛ばす。くり抜くのに時間のかかる物でも、当たってすぐに壊れ始め、形の変わる瞬間は煙の中になる
func _burst() -> void:
	_lock.lock(); var told := _told; _told = []; _lock.unlock()
	for q in told: for f in q[1]:
		if not broke: return
		var h: Host = q[0]
		if f[0].size() < 3 or f[0][2] >= 0: broke.call(f[0][0], f[1], f[0][1], f[2]); continue
		var post: Array = h.posts[-f[0][2] - 1]; var down: Vector3 = (h.at.basis * (post[0] - post[1])).normalized()   # 折れた柱は、長さに沿って胴ごとに砕け落ちる
		for i in 3: broke.call(f[0][0] + down * f[0][1] * (i + .5) / 3, f[1], post[2] * h.at.basis.get_scale().x * 2.5, f[2])
func _exit_tree() -> void: for h in _busy.duplicate(): _finish(h, false)

func _note(h: Host) -> void:
	var into := h.at.affine_inverse()
	noted.call(h.id, h.bites.map(func(b): var p: Vector3 = into * b[0]; var d: Vector3 = into.basis * b[3].normalized(); return [p.x, p.y, p.z, b[1], b[2], d.x, d.y, d.z, b[3].length()].map(func(x): return snappedf(x, 1e-4) if x is float else x)))

# --- 戻す --- Planet.healers の約束どおり: k = 0 で記録を消し、戻す物があれば true。k が 1 へ進むあいだ、中心に近い物から順に、欠けが浅くなる
func heal(at: Vector3, reach: float, k: float, wave := func(q: float, _far: float) -> float: return q) -> bool:
	if k <= 0:
		var woke := false
		for h: Host in hosts.values():
			if h.mid.distance_to(at) > reach + h.reach: continue
			_finish(h, true); h.hits = []; h.late = []; _finish(h, false)
			if h.bites.is_empty() or h in _healing: continue
			h.full = h.bites.duplicate(true); h.level = 0; h.from = at; h.told = false; _healing.append(h); log.erase(h.id); woke = true
		return woke
	var mine := _healing.filter(func(h: Host) -> bool: return h.from == at); var spots := []   # 重ねて唱えても、よその流れの物は進めない
	for h: Host in mine:
		if h.told or k >= 1: continue
		h.told = true; var far := clampf(h.mid.distance_to(at) / maxf(reach, 1), 0, 1)
		for b: Array in h.full: spots.append([b[0], b[3].normalized() if b[2] >= 0 else Vector3(b[0]).normalized(), b[1], far])
	if gather and not spots.is_empty(): gather.call(spots, k)
	for h: Host in mine:
		var q: float = 1.0 if k >= 1 else wave.call(k, clampf(h.mid.distance_to(at) / maxf(reach, 1), 0, 1)); var to := int(q * STEPS)
		if to <= h.level: continue
		h.level = to; h.bites = h.full.map(func(b): return [b[0], b[1] * (1 - float(to) / STEPS), b[2], b[3]]) if to < STEPS else []
		h.now = []
		if to >= STEPS:
			if h.task >= 0: h.stale = true   # 裏の計算を待つと、画面が止まる。出来しだい、無傷に戻す (_finish)
			else: _whole(h)
		elif h.task >= 0: h.stale = true
		else: _start(h)
	return true

# --- 当たり ---
# 壁が pos を to へ押し出そうとしている。欠けた塊の中なら押さない。塊の面のほうが近ければ、そちらへ出す
func slip(pos: Vector3, to: Vector3, margin: float) -> Vector3:
	var up := pos.normalized(); var best := to
	for h: Host in _open:
		if h.mid.distance_to(pos) > h.reach + margin: continue
		for c: Array[Plane] in h.chunks:
			if Cut.within(c, pos, -margin): return pos
			var q := pos
			for i in 6:   # いちばん食い込んでいる面から、横へ離す
				var deep := -INF; var n := Vector3.ZERO
				for f in c: var d := f.distance_to(q) + margin; if d > deep: deep = d; n = f.normal
				if deep <= 0: break
				n = n.slide(up)
				if n.length() < .2: q = Vector3.INF; break
				q -= n.normalized() * (deep / n.length() + .01)
			if q != Vector3.INF and q.distance_to(pos) < best.distance_to(pos) and Cut.within(c, q, -margin + .02): best = q.normalized() * pos.length()
	return best

# from から dir へ far までの間に、初めて当たる所。形の支度ができていない物は素通りする。なければ INF
func ray(from: Vector3, dir: Vector3, far: float) -> Vector3:
	var best := Vector3.INF
	for h: Host in hosts.values():
		var t := (h.mid - from).dot(dir)
		if not h.aim or h.solid == null or h.solid._tri == null or h.task >= 0 or t < -h.reach or t > far + h.reach or (h.mid - from - dir * t).length() > h.reach: continue
		var into := h.at.affine_inverse(); var s := h.solid.first_face(into * from, into * (from + dir * far))
		if s.is_empty(): continue
		var p: Vector3 = h.at * s[0]
		for c in h.chunks:   # 欠けた所を通り抜けて、割れ口へ当たる
			if Cut.within(c, p, .05): p += dir * maxf(_through(c, p, dir), 0)
		if p.distance_to(from) <= far and (best == Vector3.INF or p.distance_to(from) < best.distance_to(from)): best = p
	return best

# 置き場所 at の物の、立てる面の上の点 top を、そこが欠けていれば、割れ口の底まで下ろす
func sag(top: Vector3, at: Transform3D) -> Vector3:
	var down := -top.normalized(); var p := top
	for h: Host in _open:
		if h.at != at: continue
		for c: Array[Plane] in h.chunks: if Cut.within(c, p, .05): p += down * maxf(_through(c, p, down), 0)
	return p
# 塊 c の中の p から、dir へ抜けるまでの長さ
static func _through(c: Array[Plane], p: Vector3, dir: Vector3) -> float:
	var out := INF
	for f in c: if f.normal.dot(dir) > 1e-4: out = minf(out, -f.distance_to(p) / f.normal.dot(dir))
	return out

# 近くの物を、狙いの線と当たりに備えて支度しておく。時々呼ぶ。一度に一つ
func ready_near(at: Vector3, far: float) -> void:
	for h: Host in hosts.values():
		if h.solid == null and h.mid.distance_to(at) < far + h.reach: _start(h); return

# --- 中身の材質 --- 欠けた面に見せる。null は、葉や水のような、中身のないもの
static var _cores := {}
static var _wood: Material
const WOOD := Color(.58, .45, .32)
static func core_of(m: Material) -> Material:
	if not _cores.has(m):
		var c := _core(m); _cores[m] = c
		if c is Material and not is_same(c, m): c.set_shader_parameter("vivid", true); c.set_shader_parameter("fresh", 1.0)   # 濃淡は、割れ口の頂点の色が持つ (cut.gd の _shade)
	return _cores[m]
static func _frozen(c: Color) -> Material: return Themes.mat(c.lerp(Color(.45, .62, .72), .35), 0, 0, .3, 7)   # 氷は、奥ほど青い
static func _core(m: Material) -> Material:
	if not m is ShaderMaterial: return m
	var rock := func(c: Color) -> Material: var o := Themes.mat(c, 0, 0, .95, 7); o.set_shader_parameter("moss", 0.0); return o
	var tuft := func(o: Material) -> Material: o.set_meta("tuft", true); return o
	var file: String = "works_rock" if m == Pamukkale.inner else m.shader.resource_path.get_file().get_basename()
	if m.has_meta("thin"): return tuft.call(rock.call(Color(.6, .55, .45)))
	if Footing.hollow(m) or m.has_meta("water"): return null   # water: 水面を、水ではない材質で描いた所 (礁湖)
	if m.has_meta("vein"): var o: ShaderMaterial = rock.call(m.get_shader_parameter("base")); o.set_shader_parameter("vein", 1.2); return o   # 黒い中に、光の筋が細く走る
	if m.has_meta("sand"): var o := m.duplicate(); return o   # 砂は、中まで同じ砂 (cut.gd の soft)
	match file:
		"surface":
			var c: Color = m.get_shader_parameter("base"); var kind: int = m.get_shader_parameter("kind")
			var emit: float = m.get_shader_parameter("emit")
			if emit > .5: return Themes.mat(c.darkened(.5), 0, 0, .3, 9)
			match kind:
				1, 6 when m.has_meta("grain"): var o := Themes.mat(WOOD, 0, 0, .9, 13); o.set_meta("grain", true); return o   # 巨木。はがれた樹皮の下に、縦の繊維が見える
				1, 6:   # 木の芯。どの木も同じ物を使うと、飛んだかけらをまとめて描ける。色を頂点が持つ木は、中身の色が一つずつ決まる (cut.gd の _tone) ので分ける
					var own: Variant = m.get_shader_parameter("vivid")
					if own is bool and own: return Themes.mat(WOOD, 0, 0, .9, 6)
					if _wood == null: _wood = Themes.mat(WOOD, 0, 0, .9, 6)
					return _wood
				7:
					var o := m.duplicate()
					var got: Variant = m.get_shader_parameter("crag"); var crag := 0.0; if got is float: crag = got   # 決めていない材質も、0 を返す
					if crag > 0.0: o.set_meta("light", true); o.set_shader_parameter("crag", 1.45)   # 名のある山。奥まで、まわりと同じひびが読める明るさに
					if not m.has_meta("deep"): o.set_shader_parameter("moss", 0.0)   # 火山の肌の細かな粒は、中まで続ける
					o.set_shader_parameter("base", c * Cut.FRESH); return o   # 地層も割れ目も、そのまま中へ続く
				4, 8: return Themes.mat(c.darkened(.35), 0, .1, .6, 4)
				9, 11, 12: return _frozen(c) if c.get_luminance() > .7 and c.b > c.r * .9 else rock.call(c.darkened(.1))   # 雪と氷は、奥ほど青い
			if c.g > maxf(c.r, c.b) * 1.3: return tuft.call(Themes.mat(c.darkened(.3), 0, 0, .95, kind))   # 茂みは、中まで緑
			return Themes.mat(c.lerp(Color(.5, .47, .43), .15), 0, 0, .95, 7)
		"canyon", "karst": var o := m.duplicate(); o.set_shader_parameter("base", (m.get_shader_parameter("base") as Color) * (Cut.FRESH if m.shader.resource_path.contains("canyon") else .62)); return o   # 地層は、そのまま中へ続く
		"cliff": var o := m.duplicate(); o.set_meta("bare", true); return o
		"grotto", "grotto_gem": var o := m.duplicate(); o.set_shader_parameter("fresh_cut", true); return o   # 氷河の奥の水晶も、中まで同じ石
		"works_rock": var o := m.duplicate(); o.shader = Works.ROCK; o.set_shader_parameter("raw", 1.0); return o   # 丘の中の岩 (pamukkale.gd)。外の光が届かない
		"gem": m.set_meta("gem", true); return m   # 水晶は、中まで同じ石
		"lava" when m.has_meta("hole"): return m.duplicate()   # 中に洞窟のある火山。割れ口も、洞窟の明かりで見せる
		"lava": var o := Themes.mat(Color(.2, .18, .17), 0, 0, .95, 7); o.set_meta("deep", true); o.set_shader_parameter("moss", 0.0); return o   # 皮の下は、冷えた黒い岩
		"ice": return _frozen(Color(.42, .7, .86))   # 氷河の肌は、頂点の色で雪と土砂を分けるので、割れ口にはそのまま使えない
		"coral": return rock.call(Color(.62, .58, .49))   # 珊瑚の下は、白っぽい石灰
		"relic": return rock.call(Color(.43, .42, .39))   # 風化して黒ずんだ表面より、少しだけ明るい
		"falls", "spray", "water": return null
	return m
