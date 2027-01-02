extends "res://tests/power.gd"
# 捲土に、9つの技が、歩きからも鳥の背からも当たること。倒すまでの発数を、山の巨体と並べて表にする
var home: PeelSheet.Land
func run() -> void:
	await boot(); m = g.magic; earth = planet("地球"); spot = meadow(earth, Planet.latlon(50, 60)); await land(earth, spot); g.fauna.wait = 1e9; g.monsters.wait = 1e9
	home = load("res://tests/peel.gd").roomy(earth, spot); check(home != null, "場所がある"); var half := OS.get_environment("HALF")   # 手元で二つに分けて並べて走らせる時だけ
	for bird in [false, true]: if half in ["", str(int(bird))]: await table(bird)

func raise(bird: bool) -> Peel:
	g.monsters.clear(); earth.fill(home.up * earth.R, 5000); await until(earth.still, 5)
	if not bird: await stand(home.at(0, 230, 0))
	var f: Peel = g.monsters.spawn(earth, Peel.KIND, home.up * home.base, home.fwd); var l := PeelSheet.Land.new(earth, home.up, home.fwd, home.from, Vector2(232, Peel.RUN + 110), 8); l.fill(1 << 30); f.settle(l); f.slam = 1e9; f.held = 1e9; m.chain = 0; m._chain_t = 0; m._last = null; m.imbue = 0
	f.tick(earth, home.at(0, 230, 0), 8); f.held = 1e9; f._t = -1e9; return f
# 鳥の背では、後ろの上空から放つ。地面から 400 m を越えると、ゲームが敵を片づける
func aim(f: Monsters.Foe, bird: bool) -> void:
	if not bird: await look(f.heart()); return
	var at := home.at(40, -260, 150) if f is Peel else f.pos.normalized() * (f.pos.length() + 200) - f.fwd * 800; var up := at.normalized(); g.bird.position = earth.position + at; g.bird.stop(); f.tick(earth, at, 0); g.bird.basis = Basis.looking_at((f.heart() - at).normalized(), up); await frames(3); g.cam.look_at(earth.position + f.heart(), up)
func table(bird: bool) -> void:
	title = "鳥の背" if bird else "歩き"; if bird: await fly_at(earth, home.up, 60)
	elif g.mode != g.Mode.WALK: await land(earth, home.up)
	else: await fly_at(earth, home.up, 40); await stand(home.at(0, 230, 0)); await settled(earth)
	for s in m.spells:
		if s.name == "万象再生": continue
		var got := []
		if bird and g.mode != g.Mode.FLY: await boarded()   # 出してから乗ると、離れすぎて消える
		for k: String in [Peel.KIND, Monsters.VAST]:
			var f: Monsters.Foe = await raise(bird) if k == Peel.KIND else await hill(bird); var full: float = f.row[5]; f.hp = 1e6; await aim(f, bird); await cast(s.name); await quiet(); await secs(.3); var one: float = 1e6 - f.hp
			var shots := 1 if s.name == "暗黒太陽崩壊" else 2 if one >= full else ceili(full / maxf(one, 1)); got += [one, shots]
		check(got[0] > 500, "%s が捲土に当たる (%.0f)" % [s.name, got[0]]); print("表 %s\t%s\t捲土 %.0f → %d 発\t山の巨体 %.0f → %d 発" % [title, s.name, got[0], got[1], got[2], got[3]])
func hill(bird: bool) -> Monsters.Foe:
	if not bird: return await put(Monsters.VAST, 600)
	g.monsters.clear(); var f := g.monsters.spawn(earth, Monsters.VAST, home.up * home.base, home.fwd); f.rise = 0; f.slam = 1e9; f.held = 1e9; m.chain = 0; m._chain_t = 0; m._last = null; m.imbue = 0; return f
