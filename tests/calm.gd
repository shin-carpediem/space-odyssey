extends "res://tests/magic.gd"
# だれも攻めない: どの種類のものも、そばに長くいても、触れても、技を当てても、弱らせても、人・乗り物・宇宙船を傷つけず、押さず、はさまない。それでも技で倒せる。ここでは地を歩く巨体と、乗っているとき。星の獣と番兵は calm_star.gd、遺構の番人は calm_ward.gd (別に走らせて、早く済ませる)
var _at: Vector3; var _ship: Transform3D; var _worst := 0.0; var _slow := false; var _flash := 0.0

func run() -> void:
	var base := await field(); for k in ["懸層岩", "巨神", "山嶽"]: await beside(k, base)
	await riding(base)

func field() -> Vector3:
	await boot(); m = g.magic; earth = planet("地球"); spot = meadow(earth, Planet.latlon(50, 60)); await land(earth, spot); g.fauna.wait = 1e9; g.monsters.wait = 1e9
	await stand(here() + here().cross(Vector3.UP).normalized() * 80); await secs(1); return here()

# 何もせずに立っている人が、sec 秒のあいだに少しでも動かされたか、画面を光らされたか、時をゆるめられたか
func still(sec: float) -> void:
	_at = here(); _ship = g.ship.transform; _ship.origin -= earth.position; _worst = 0; _slow = false; _flash = 0; g.hud.flash = 0
	for i in int(sec * 60):
		await frames(1); _worst = maxf(_worst, here().distance_to(_at)); _slow = _slow or Engine.time_scale != 1; _flash = maxf(_flash, g.hud.flash)
func calm(what: String) -> void:
	check(_worst < .05 and g.mode == g.Mode.WALK and g.walker.grounded, "%s、人は動かされない %.3f m" % [what, _worst])
	check(_flash == 0 and not _slow, "%s、画面が光ったり、時がゆるんだりしない" % what)
	check((g.ship.position - earth.position).distance_to(_ship.origin) < .05 and g.ship.basis.is_equal_approx(_ship.basis), "%s、宇宙船は動かされない" % what)

func beside(k: String, base: Vector3) -> void:
	title = "攻めない " + k; await stand(base); g.hud.msgs.clear()
	var f := g.monsters.spawn(earth, k, (here() + g.walker.facing * 30).normalized() * earth.R, -g.walker.facing); f.rise = 0; f.held = 0; f.born = 9   # 山ほどの体なら、もう裾に触れている
	await still(20); check(is_instance_valid(f) and f.hp == f.row[5], "まだそばにいる"); calm("そばに 20 秒立っても")
	g.monsters.list.clear(); f.free(); f = g.monsters.spawn(earth, k, here(), g.walker.facing); f.rise = 0; f.held = 0; f.born = 9; await still(5); calm("体に触れていても")
	await stand(base); var from := here(); await hold([KEY_W], 2); check(here().distance_to(from) > 8, "そばでも、いつもの速さで歩いて離れられる %.1f m" % here().distance_to(from)); await stand(base); await secs(.5)
	for left in [.65, .35, .1]: f.hp = f.row[5] * left + 1; g.monsters._hit(f, 1); f.held = 0; f.down = 0; await still(8); calm("体力が %d 割でも" % int(left * 10 + .5))
	check(not g.hud.msgs.any(func(q): return "怒" in q[0] or "襲" in q[0]), "怒らない")
	f.hp = 1; g.monsters._hit(f, 10); check(f.dying >= 0, "技で倒せる"); Engine.time_scale = 1; await secs(1.5); check(g.monsters.list.is_empty(), "倒れたものは消える"); Engine.time_scale = 1; g.monsters.clear()

func riding(base: Vector3) -> void:
	title = "攻めない 乗っているとき"; await stand(base); var deer := Creature.new(Species.of("earth").filter(func(q): return q.plan == "deer")[0], here(), g.walker.facing, 1.2)
	earth.add_child(deer); g.mount = deer; deer.mount(); g.mode = g.Mode.RIDE
	for k in ["懸層岩", "巨神", "氷星嵐"]:
		await secs(1); g.monsters.clear(); var f := g.monsters.spawn(earth, k, (here() + g.walker.facing * 20).normalized() * earth.R, -g.walker.facing); f.held = 0; f.born = 9; var at := here(); g.hud.flash = 0
		var most := 0.0
		for i in 900: await frames(1); most = maxf(most, here().distance_to(at))
		check(g.mode == g.Mode.RIDE and most < .5 and g.hud.flash == 0, "%s のそばでも、乗った生き物は動かされない %.2f m" % [k, most])
	g.monsters.clear(); g.dismount(); await secs(1)
