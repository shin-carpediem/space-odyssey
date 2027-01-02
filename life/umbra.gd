class_name Umbra extends Denizen
# キリマンジャロの奥の部屋に浮く、光を返さない黒い塊。閉じている間は、技を吸い込む。面に波紋が広がり、音が消える。近づくと、面の向きだけが人の方へそろい、割れて、すき間によその空と黒い日が見える。
# 割れている間だけ、技が深く効く。床に落ちた影の線が、先の曲がった方へゆっくり部屋をなぞる。反対側へ回れば当たらない。傷つくと閉じきらなくなり、かけらが離れて回り、最後は内側へ折り畳まれて消える
const SIZE := Vector3(3.1, 3.8, 2.7); const GAP := 1.35        # 塊の半分の大きさと、いっぱいに開いた時の隔たり
const RED := Vector2(-.55, 1.9); const SPIN := 3.0             # 影がなぞる角度 [人のいる向きから、始まりと終わり] (なぞる向きを正に) と、かける秒
const SPOT := [Vector3(.55, .42, .72), Vector3(-.64, .12, .76), Vector3(.7, -.38, .6), Vector3(-.5, -.6, .62), Vector3(-.76, .52, -.39)]   # かけらの抜ける向き (umbra.gdshader と同じ)
const FOLD := 1.4; const EACH := 1.35                          # 倒れてから、畳まれはじめるまでの秒 / 一度の折りの秒 (初めの七割で折れ、残りは止まる)
const HEAVY := 1.6                                             # 影に触れて、体が重い秒
var halves: Array[ShaderMaterial] = []; var _rocks: Array; var _film: MeshInstance3D; var _folds := 0
var _gape := 0.0; var _face := 0.0; var _way := 1.0; var _from := 0.0; var _sun := Vector2(0, 12); var _ripple := -1.0; var _touch := Vector3.BACK; var _heavy := 0.0; var _dim := 0.0; var _shade := 0.0
var quench := 0.0   # 登場の場面 (intro_void.gd) で、部屋の明かりが飲まれた度合い。終わると、ひとりでに戻る
var _in: Transform3D; var _me := Vector3.ZERO

func _init(game: Game, planet: Planet, c: Cave, key: String) -> void:
	super(game, planet, c, key); near = 7; warn_sec = 2.8; quiet = .05; strike_sec = SPIN; open_sec = 1.6; rest_sec = 4; gone = 9
	var n: MeshInstance3D = c.node; _in = n.transform.affine_inverse(); home = n.transform * (Lava.HALL + Vector3.UP * 5.3); pos = home; position = home; basis = n.basis; _rocks = [n.mesh.surface_get_material(0), Breakage.core_of(n.mesh.surface_get_material(0))]   # 部屋の岩と、その割れ口
	var body := _egg(64, 40)
	for part in 3: _piece(body, part).scale = Vector3.ONE * (.93 if part == 2 else 1.0)
	for i in SPOT.size(): _piece(body, 3).visible = false; halves[-1].set_shader_parameter("bit", i)
	var sheet := PlaneMesh.new(); sheet.orientation = PlaneMesh.FACE_Z; sheet.size = Vector2(6.7, 8.2); sheet.subdivide_width = 63; sheet.subdivide_depth = 63; _film = _piece(sheet, 4)
	# 技で欠けた岩の継ぎ目に、画素一つほどのすき間が残り、外の空が白い点に見える。部屋をひとまわり大きな暗い面で包む
	var room := SphereMesh.new(); room.radius = 1; room.height = 2; var wrap := MeshInstance3D.new(); wrap.mesh = room; wrap.material_override = Shape.shader("umbra", {"part": 5}); wrap.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(wrap); wrap.transform = Transform3D(Basis.from_scale(Vector3(18.5, 14.5, 17.5)), Vector3.DOWN * 2.3)
	ready_by(kit)
static func _egg(round_: int, rings: int) -> ArrayMesh:
	var egg := SphereMesh.new(); egg.radius = 1; egg.height = 2; egg.radial_segments = round_; egg.rings = rings; var a := egg.get_mesh_arrays(); var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; for i in v.size(): v[i] *= SIZE
	a[Mesh.ARRAY_VERTEX] = v; var out := ArrayMesh.new(); out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); return out
# 初めて描く時に止まる物の見本: 殻とかけら、膜、部屋を包む面。描き方は同じで、頂点の並びが違う
static func kit() -> Node3D:
	var top := Node3D.new()
	for m: Mesh in [_egg(4, 1), PlaneMesh.new(), SphereMesh.new()]: var n := MeshInstance3D.new(); n.mesh = m; n.material_override = Shape.shader("umbra"); n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; top.add_child(n)
	return top
func _piece(m: Mesh, part: int) -> MeshInstance3D:
	var q := MeshInstance3D.new(); q.mesh = m; var s := Shape.shader("umbra", {"part": part}); q.material_override = s; halves.append(s); q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; q.extra_cull_margin = 3; add_child(q); return q

# --- 体 ---
func bodies() -> Array[Vector4]: return [Vector4(home.x, home.y, home.z, 3.4)]
func soft() -> float: return 1.0 if _gape > .45 else 0.0
func _bearing(me: Vector3) -> float: var l := _in * me - Lava.HALL; return atan2(l.z, l.x)   # 部屋のまん中から見た向き
# いま影のある向き。掃いていなければ、始まりの向き
func _line() -> float: return _from + _way * lerpf(RED.x, RED.y, smoothstep(0, 1, t / SPIN) if act == "strike" else 1.0 if act == "open" else 0.0)

# --- 動き ---
func enter(what: String) -> void:
	if what == "warn": _from = _bearing(_me); _way = -1.0 if randf() < .5 else 1.0; g.sound.spells.hit("pull", home, p, .7, .35)
	if what == "strike": g.sound.spells.hit("push", home, p, .8, .4)
func absorbed(_at: Vector3) -> void:   # 技を吸った。面に波紋が広がり、部屋の音も光も、ひととき沈む
	_ripple = 0; _touch = (basis.inverse() * (_me - home)).rotated(Vector3.UP, -_face).normalized(); _dim = 1; g.sound.music.hush(.7, .1, .05); g.sound.spells.hit("pull", home, p, .5, 1.6)
func wounded() -> void: g.shake = maxf(g.shake, .6); g.sound.spells.hit("crumble", home, p, 1.0, .5); if stage == 3: g.sound.music.hush(8, 0, .03)
# 影から、なぞる向きへ何 m 先にいるか。通り過ぎた後は負。l: 部屋のまん中からの位置
func ahead(l: Vector3) -> float: var far := Vector2(l.x, l.z).length(); return _way * angle_difference(_line() + _way * far * .035, atan2(l.z, l.x)) * far
func reach(me: Vector3) -> Vector3:
	if not g.walker.grounded or t < .15: return Vector3.ZERO
	var l := _in * me - Lava.HALL; if Vector2(l.x, l.z).length() < 1.5 or absf(ahead(l)) > .75: return Vector3.ZERO
	_heavy = HEAVY; return (cave.node.basis * Vector3(-l.z, 0, l.x).normalized() * _way) * 5.0

func pose(me: Vector3, dt: float) -> void:
	visible = cave.into(me) >= 0 and prepared()   # 道が曲がっているので、外からは見えない。支度が済むまでは、部屋に入っても待つ
	_me = me; var dead := dying >= 0; var ease := func(from: float, to: float, sec: float) -> float: return lerpf(from, to, 1 - exp(-dt / sec))
	var l := basis.inverse() * (me + me.normalized() * Walker.EYE - home)
	if not asleep and act != "strike": _face = lerp_angle(_face, atan2(l.x, l.z), 1 - exp(-dt / (1.1 if act == "wake" else .5)))
	_gape = ease.call(_gape, 0.0 if dead else 1.0 if act == "warn" or act == "strike" else [0.0, .22, .34, 1.0][stage], .55)
	var eye := l.rotated(Vector3.UP, -_face); var wish := Vector2(0, 12)
	if act == "warn": wish = Vector2(eye.x, eye.y) * (-90 / maxf(eye.z, 2.0)) * .9 + Vector2(0, 3)   # 黒い日が、人の正面へ来る
	if act != "strike": _sun = _sun.lerp(wish.clamp(Vector2(-40, 5), Vector2(40, 26)), 1 - exp(-dt / .7))
	if _ripple >= 0: _ripple += dt; if _ripple > 3: _ripple = -1
	_dim = ease.call(_dim, 0.0, .9); var bob := Vector3.UP * .12 * sin(born * .5); var turn := Basis(Vector3.UP, _face)
	# 倒れると、かけらが元の穴へ戻り、薄い膜になって、半分ずつ四度畳まれ、一本の線になって消える
	var late := dying - FOLD if dead else -1.0; var flat := clampf(late / .7, 0, 1); var k := (late - .7) / EACH; var now := clampi(floori(k), 0, 3); var leak := sin(clampf((k - now) / .7, 0, 1) * PI) if flat == 1 and k < 4 else 0.0
	var turns := Vector4.ZERO; for i in 4: turns[i] = smoothstep(0, 1, clampf((k - i) / .7, 0, 1)) if flat == 1 else 0.0
	var last := late - .7 - EACH * 4; _film.visible = flat == 1
	if flat == 1 and k < 4 and _folds == now: _folds += 1; g.sound.spells.hit("push", home, p, .35, 1.5 + now * .25)
	for i in halves.size():
		var q: MeshInstance3D = get_child(i); var m := halves[i]; q.transform = Transform3D(turn.scaled_local(Vector3.ONE * (.93 if i == 2 else 1.0)), bob)
		if i < 3: q.visible = flat < 1
		elif i < 3 + SPOT.size():   # 抜けた穴の前に浮いて、ゆっくり向きを変える
			var n := i - 3; q.visible = stage >= 2 and flat < .5; var d: Vector3 = SPOT[n].normalized(); var c := d / (d / SIZE).length(); var out := (.30 + .10 * sin(born * .7 + n * 2.1)) * (1 - smoothstep(0, FOLD, dying) if dead else 1.0)
			q.transform *= Transform3D(Basis(Vector3.UP, sin(born * .16 + n) * out * .9) * Basis(d.cross(Vector3.UP).normalized(), sin(born * .5 + n * 1.7) * out * 1.6), Vector3.ZERO); q.transform = Transform3D(q.basis, q.position + turn * (c * (1 + out)) - q.basis * c)
		m.set_shader_parameter("eye", q.transform.affine_inverse() * l); m.set_shader_parameter("open", _gape * GAP if i < 2 else _gape); m.set_shader_parameter("fold", flat * .1); m.set_shader_parameter("sun", _sun); m.set_shader_parameter("ripple", _ripple); m.set_shader_parameter("touch", _touch); m.set_shader_parameter("torn", float(stage >= 2 and flat == 0))
	for q in [["turns", turns], ["crease", now], ["leak", leak], ["thin", smoothstep(-.3, .35, last)], ["gone", smoothstep(.45, 1.1, last)]]: halves[-1].set_shader_parameter(q[0], q[1])
	_shade = ease.call(_shade, 1.0 if act == "warn" and t > .8 or act == "strike" else 0.0, .35)
	var c := Lava.HALL + Vector3.UP * 5.3; _cast("gleam", Vector4(c.x, c.y, c.z, maxf(_gape * (1 - flat), leak * .9) * 1.4))
	_cast("shade", Vector4(_line(), .85 if act == "strike" and t > .1 else .16, _shade * .96, _way)); _cast("hush", maxf(_dim, smoothstep(1, 3, dying) * (1 - smoothstep(gone - .7, gone, dying)) if dead else 0.0))
	quench = move_toward(quench, 0, dt * 8); _cast("quench", quench)
	if _heavy > 0: _heavy -= dt; if g.on_foot(): g.walker.vel *= exp(-dt * 2.5)   # 体が重い
func _cast(k: String, v: Variant) -> void: for m: ShaderMaterial in _rocks: m.set_shader_parameter(k, v)
func _exit_tree() -> void: _cast("quench", 0.0); for k in ["gleam", "shade"]: _cast(k, Vector4.ZERO)
