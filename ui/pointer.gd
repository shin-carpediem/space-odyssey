class_name Pointer
# 方角を示す小さな矢印。画面の真ん中を囲む見えない輪の上に出て、向ければよいほうを指す。相手が画面の中ほどにあれば、その真上から下を指す
# 指すのは、いつも一つだけ。閉じた場所 (洞窟、別世界、石室) の中では、そこにいる敵 (Monsters.quarry)。外では、怪物の棲む場所のうち、まだ倒されていない、いちばん近い所の入口 (Monsters.lairs)。みな倒されていれば出さない。街の中でも出さない。はっきり見えている間は消える
# 新しい閉じた場所: 敵が Denizen を継ぎ、Planet.dwellers に入っていれば、中の矢印も外の矢印も、何も足さなくてよい。継いでいなければ、敵に lead() を書く (life/foe.gd)
enum Goal { NONE, BEAST, LAIR }
const RING := .27        # 輪の半径 (画面の短い辺に対して)。触る操作のボタンと、野の敵の三角 (Hud._threat) の内側
const SIZE := 18.0       # 場所を取る四角の、半分の幅
const PHONE := 1.3       # 触る操作の小さな画面では、ここまで大きくする。雪の上で見落とさないように
const COL := {Goal.BEAST: Color(1, .60, .42), Goal.LAIR: Color(.84, .93, 1)}
const DOOR := 150.0      # 入口が見えたとみなす隔たり (m)
const SILL := 15.0       # 入口にこれより近づいたら、もう指さない (m)。くぐる時に、頭の上の入口を指してしまう
const KEEP := .9         # いま指している所より、この割合まで近い所があれば、そちらへ移る。同じくらいの隔たりで、行ったり来たりしない
# 右を向いた形。敵は塗った矢じり、場所は開いた山形。色だけに頼らずに見分ける
const FORM := {Goal.BEAST: [[Vector2(16, 0), Vector2(-11, -10), Vector2(-5, 0), Vector2(-11, 10)]],
	Goal.LAIR: [[Vector2(13, 0), Vector2(-5, -14), Vector2(-9, -9), Vector2(3, 0), Vector2(-9, 9), Vector2(-5, 14)]]}
var goal := Goal.NONE; var lit := 0.0    # いま出している矢印と、その濃さ
var at := Vector2.ZERO; var turn := 0.0   # 画面の中の場所と、指す向き
var _side := 1.0; var _clear := false; var _foe: Object; var _hid := false; var _door := Vector3.INF; var _seen := Vector3.INF   # 真後ろの相手へ回る側 / 岩にさえぎられていないか (ときどき調べる)、その相手 / 見えたので消しているか / いま指している入口 / 見えた入口

# 指す相手 [種類, 場所 (星の座標), 敵か、入口から外への向き]
func seek(g: Game) -> Array:
	var p := g.near; if p == null or not p.landable: return [Goal.NONE]
	var me := (g.walker.pos if g.on_foot() else g.cam.position) - p.position
	if g.on_foot():
		var f := g.monsters.quarry(me); if f: return [Goal.BEAST, f.lead(me), f]
	if p.cave_at(me) or p.gloom_at(me) > 0 or g.magic.hush > 0: return [Goal.NONE]
	var best := []; var gap := INF
	for q: Array in g.monsters.lairs(p): var far: float = q[0].distance_to(me) * (KEEP if q[0] == _door else 1.0); if far < gap: gap = far; best = q
	if best.is_empty(): return [Goal.NONE]
	_door = best[0]; var off := me - _door; if off.length() < SILL and off.dot(best[1]) > -4: return [Goal.NONE]   # -4: 石室の暗がりが始まるまでの、敷居の奥行き
	return [Goal.LAIR, best[0], best[1]]

# 目 eye から見た向き。地平の下へ隠れた入口は、星の中を突き抜けずに、地平の上を指す
static func way(p: Planet, eye: Vector3, to: Vector3) -> Vector3:
	var up := eye.normalized(); var d := (to - eye).normalized(); var dip := -acos(minf(p.R / eye.length(), 1)); var flat := d.slide(up)
	return d if asin(clampf(d.dot(up), -1, 1)) >= dip or flat.length() < .001 else flat.normalized() * cos(dip) + up * sin(dip)

# 画面の外の相手へ、どちらへ回ればよいか (画面の向き)。左右は回る角、上下は見上げる角の差なので、真後ろでも上下を取り違えない
func bearing(cam: Basis, up: Vector3, d: Vector3) -> Vector2:
	var look := -cam.z; var f := look.slide(up); if f.length() < .05: f = cam.y.slide(up) * -signf(look.dot(up))
	f = f.normalized(); var high := asin(clampf(d.dot(up), -1, 1)); var yaw := atan2(d.dot(f.cross(up)), d.dot(f))
	if absf(yaw) > 2.6: yaw = absf(yaw) * _side   # 真後ろを行き来しても、左右に跳ねない
	else: _side = -1.0 if yaw < 0 else 1.0
	var v := Vector2(yaw * cos(high), asin(clampf(look.dot(up), -1, 1)) - high); var tip := cam.inverse() * up
	return v.normalized().rotated(atan2(tip.x, tip.y)) if Vector2(tip.x, tip.y).length() > .05 else v.normalized()   # 鳥の背が傾けば、一緒に傾ける

func draw(h: Hud) -> void:
	var g := h.g; var now := seek(g); var sz := h.c.size
	if lit == 0 and goal != now[0]: goal = now[0]; _hid = false
	if goal == Goal.NONE: return
	var fresh := lit == 0; var show: bool = now[0] == goal
	if show:
		var p := g.near; var eye := g.cam.position - p.position; var to: Vector3 = now[1]; var d := way(p, eye, to) if goal == Goal.LAIR else (to - eye).normalized()
		var spot := g.cam.position + d * eye.distance_to(to); var mid := sz / 2; var r := minf(sz.x, sz.y) * RING
		var off := g.cam.unproject_position(spot) - mid if not g.cam.is_position_behind(spot) else Vector2.INF
		_hid = Rect2(Vector2.ZERO, sz).grow(0.0 if _hid else -.06 * sz.y).has_point(off + mid) and _visible(now, eye, p); show = not _hid
		var v := off.normalized() if off.length() < sz.y and off.length() > .01 else bearing(g.cam.global_basis, eye.normalized(), d)
		var k := smoothstep(.5, 1, off.length() / r) if off.is_finite() else 1.0
		var put := mid + (v * r if k == 1 else off + Vector2.UP * 26 * big() * (1 - k)); var to_turn := lerp_angle(PI / 2, v.angle(), k)
		for i in 36:   # 板・ボタン・案内に重なるなら、輪に沿って、いちばん近いあいた所へずれる。指す向きは変えない
			if not h.taken.any(func(t: Rect2) -> bool: return t.intersects(_box(put))): break
			put = mid + v.rotated(deg_to_rad(5) * (i / 2 + 1) * (1 if i % 2 else -1)) * r
		var ease := 1.0 if fresh else 1 - exp(-20 * h._dt); at = at.lerp(put, ease); turn = lerp_angle(turn, to_turn, ease)
	lit = move_toward(lit, 1.0 if show else 0.0, h._dt * 3)
	if lit <= 0: return
	h.taken.append(_box(at)); h.c.draw_mesh(_shape(goal), null, Transform2D(turn, Vector2.ONE * big(), 0, at), Color(COL[goal], lit * .95))
static func big() -> float: return PHONE if Controls.touch else 1.0
static func _box(p: Vector2) -> Rect2: return Rect2(p - Vector2.ONE * SIZE * big(), Vector2.ONE * SIZE * big() * 2)

func _visible(now: Array, eye: Vector3, p: Planet) -> bool:
	if now[0] == Goal.LAIR:   # 入口の正面の側へ回って、近づいた。岩ごしでなく一度見えたら、柱のかげに入っても、離れるまでは見えたまま
		var to: Vector3 = eye - now[1]; var z := to.dot(now[2]); var side := to.slide(eye.normalized()).slide(now[2]).length()
		if z < 0 or side > z + 8 or to.length() > DOOR: _seen = Vector3.INF
		elif _seen != now[1] and Engine.get_process_frames() % 10 == 0 and p.rocks.reach(eye, -to.normalized(), to.length()) > to.length() - 2: _seen = now[1]
		return _seen == now[1]
	if _foe != now[2] or Engine.get_process_frames() % 10 == 0: _foe = now[2]; _clear = now[2].in_sight(eye, now[1])
	return _clear

# 形は一度だけ作って置く (わけは hud.gd の fresh)。暗い縁を、外へ薄めて重ねる。明るい空でも雪でも、縁が形を見せる
static var _made := {}
static func _shape(k: Goal) -> ArrayMesh:
	if _made.has(k): return _made[k]
	var v := PackedVector2Array(); var col := PackedColorArray(); var ix := PackedInt32Array()
	for q in [[3.6, Color(0, 0, 0, .16)], [2.8, Color(0, 0, 0, .3)], [2.0, Color(0, 0, 0, .55)], [.5, Color(1, 1, 1, .5)], [0.0, Color.WHITE]]:
		for form in FORM[k]: for poly: PackedVector2Array in Geometry2D.offset_polygon(PackedVector2Array(form), q[0], Geometry2D.JOIN_ROUND):
			for i in Geometry2D.triangulate_polygon(poly): ix.append(v.size() + i)
			for p in poly: v.append(p); col.append(q[1])
	var all := []; all.resize(Mesh.ARRAY_MAX); all[Mesh.ARRAY_VERTEX] = v; all[Mesh.ARRAY_COLOR] = col; all[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, all); _made[k] = m; return m
