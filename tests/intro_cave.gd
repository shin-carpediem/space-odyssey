extends "res://tests/play.gd"
# 洞窟の相手の、登場の場面 (life/intro_canyon.gd、life/intro_void.gd): 歩いて近づくと始まり、カメラは岩の外にいて、見終えても、途中で飛ばしても、部屋の明かりと音と相手が、いつもの形に戻る
const PLACES := {"グランドキャニオン": [Vector3(-21, 5, -33), Vector3(-21, 5, -64)], "キリマンジャロ": [Vector3(-79, 15, 3.5), Vector3(-54, 15, -2)]}   # 遺産の節の座標の [立つ所, 向かう所]
var p: Planet; var n: MeshInstance3D; var c: Cave; var i: Intro; var who := ""

func run() -> void:
	await boot(); p = planet("地球"); i = g.intro; i.tied = false; Intro.shows = true; g.monsters.wait = 1e9
	who = where(); await arrive(); await waits(); await whole()
	for at: float in [.6, 2.3, 4.4, 5.9, 6.2]: await skip(at)
	await gone()
func where() -> String: return "グランドキャニオン"   # キリマンジャロは intro_lava.gd、浮いた街は intro_aloft.gd
func arrive() -> void:
	n = p.wonders.filter(func(w): return w.get_meta("name") == who)[0]; c = p.caves.filter(func(w): return w.node == n)[0]; await land(p, n.transform * (PLACES[who][0] as Vector3))
func foe() -> Denizen: var all := g.monsters.list.filter(func(f: Monsters.Foe) -> bool: return f is Denizen and f.cave == c); return all[0] if all else null
func put() -> void: var at: Vector3 = n.transform * PLACES[who][0]; var d := at.normalized(); g.walker.pos = p.position + d * p.rocks.under(d, at.length()); g.walker.halt(); g.walker.rise = 0; g.walker.grounded = true; g.walker.pitch = 0; g.walker.facing = ((n.transform * (PLACES[who][1] as Vector3)) - at).slide(d).normalized()
func stock() -> void: for s: Array in foe()._stock: g.prewarm._done[s[0]] = true
# 部屋の手前に立ってから、相手のそばまで歩く
func enter() -> void:
	put(); g.monsters._back.clear(); g.monsters.clear(); g.monsters.facing = null; g.monsters._known.clear(); await secs(.3); stock()
	press(KEY_W, true); await until(func() -> bool: return i.on, 6); press(KEY_W, false)
func eye() -> Transform3D: return g.cam.transform.translated(-p.position)
func in_stone(at: Vector3) -> bool: return c.into(at) < 0 or [n.basis.x, -n.basis.x, n.basis.y, -n.basis.y, n.basis.z, -n.basis.z].any(func(d: Vector3) -> bool: return p.rocks.reach(at, d.normalized(), 2) < .35)
# 体の面までの隔たり。壁の体は、ふくらんで動く岩の面そのもの
func _off(f: Denizen, at: Vector3) -> float:
	if f is Breather: var l := n.transform.affine_inverse() * at; return l.z - (f as Breather)._swollen(l.x, l.y)
	return f.gap(at)
# 借りた物が戻っているか
func tidy(name: String) -> void:
	for b in ["Out", "Step", "Spell"]: check(not AudioServer.is_bus_mute(AudioServer.get_bus_index(b)), "%s、音 (%s) が戻る" % [name, b])
	var f := foe(); check(not f.asleep and f.dying < 0 and f.visible, name + "、相手は起きている")
	if f is Umbra: near_eq((n.mesh.surface_get_material(0) as ShaderMaterial).get_shader_parameter("quench"), 0, .001, name + "、部屋の明かりが戻る")
	elif f is Lacquer: check(f._melt == 0 and absf(angle_difference(f._flip, 0)) < .01 and f.body.visible, name + "、朱の面を見せて立っている")
	else: check(not (f as Breather)._sand.emitting and (f as Breather)._sand.speed_scale == 1, name + "、砂の流れが戻る")

func waits() -> void:
	title = who + " 支度"; put(); g.monsters.clear(); g.monsters._known.clear(); g.monsters.facing = null; await secs(.3); var f := foe(); check(f != null and f.debut != null, "出会う前に、場面の用意がある"); if not f: return
	f._stock = [["まだ", Callable()]] + f._stock; press(KEY_W, true); await secs(2.5); press(KEY_W, false); check(not i.on and f.asleep and f.act == "", "支度が済むまでは、出会わず、襲われない")

func whole() -> void:
	title = who + " 終わりまで"; await enter(); check(i.on, "近づくと始まる"); if not i.on: return
	var f := foe(); var was := g.walker.eye(p).translated(-p.position); var t := 0.0; var bad := 0; var still := true; var near := INF; var dark := 0.0; var jump := 0.0; var last := eye().origin; var idle := true
	while i.on and t < 12:
		await frames(1); t += 1 / 60.0; var at := eye().origin; bad += int(in_stone(at)); idle = idle and Fx.Pace.calm < 2; near = minf(near, _off(f, at)); still = still and g.walker.vel.length() < .01 and f.act in ["", "wake"]
		if i._back > 0: jump = maxf(jump, last.distance_to(at))
		last = at; if AudioServer.is_bus_mute(AudioServer.get_bus_index("Out")): dark += 1 / 60.0
	check(t >= 5 and t <= 8.2, "長さは 5〜8 秒 (%.1f)" % t); eq(bad, 0, "どのコマも、カメラは岩の外"); check(near > .5, "相手の体にも入らない (%.1f m)" % near); check(still, "その間は攻めず、人は動かない"); check(idle, "その間は、次に出る物の支度を始めない"); check(jump < 1.6, "戻りはなめらか (%.2f m)" % jump)
	if f is Umbra: check(dark >= .25, "まっ暗な間は、場所の音も足音も黙る (%.2f 秒)" % dark)
	await frames(2); check(eye().origin.distance_to(was.origin) < .06 and eye().basis.z.distance_to(was.basis.z) < .01, "元の場所と向きに戻る (%.3f m)" % eye().origin.distance_to(was.origin)); await secs(.5); tidy("見終えると")
	var quiet := 0.0
	while f.act != "strike" and quiet < 14: await frames(1); quiet += 1 / 60.0
	check(quiet > 1 and f.act == "strike", "1 秒は襲われず、そのあとは攻めてくる (%.1f 秒)" % quiet)

func skip(at: float) -> void:
	title = "%s %.1f 秒で飛ばす" % [who, at]; await enter(); check(i.on, "始まる"); await until(func() -> bool: return i.t >= at, 8); i.leave(); check(i._back >= 0, "戻りはじめる"); await secs(Intro.BACK + .6); check(not i.on, "終わる"); tidy("飛ばすと")

# 場面の途中で、よそへ移る
func gone() -> void:
	title = who + " よそへ移る"; await enter(); await until(func() -> bool: return i.t >= 6.2, 8); i.drop(); check(not i.on, "すぐに終わる"); await secs(1.5); tidy("移ると")
