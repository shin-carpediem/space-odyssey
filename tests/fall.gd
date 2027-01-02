extends "res://tests/magic.gd"
# 倒れた体: 割れ石に置きかわって崩れ、地面に積もり、しばらくして消える (life/fall.gd)
func run() -> void:
	await boot(); m = g.magic; earth = planet("地球"); spot = meadow(earth, Planet.latlon(50, 60)); await land(earth, spot); g.fauna.wait = 1e9; g.monsters.wait = 1e9
	for k: String in ["懸層岩", Monsters.VAST, "石番兵"]: await crumbles(k, 600 if k == Monsters.VAST else 110)
	title = "地面の下"; var low := await foe("石番兵", 60); low.position -= low.pos.normalized() * 1000; check(Fall.make(earth, low, Color.GRAY) == null and piles().is_empty(), "見える所がない体は、塊を作らない"); g.monsters.clear(); await frames(2)
	title = "鉱脈蛇"; var f := await foe("鉱脈蛇", 170); g.monsters._hit(f, 1e9); Engine.time_scale = 1; check(piles().is_empty(), "自分の節ばらけ方で崩れる"); g.monsters.clear()
	await lies_down()

# 捲土は砕けず、端から順に伏せて草原に戻る。割れ石は出ず、伏せきるまで体が消えない
func lies_down() -> void:
	title = "捲土"; var l: PeelSheet.Land = load("res://tests/peel.gd").roomy(earth, spot); if not l: check(false, "出られる所がある"); return
	await fly_at(earth, l.up, 40); await stand(l.at(0, 300, 0)); await settled(earth); l.fill(1 << 30)
	var f: Peel = g.monsters.spawn(earth, Peel.KIND, l.up * l.base, l.fwd); f.settle(l); f.slam = 1e9; check(await until(func(): return f.act == "go", 9), "立ち上がる")
	g.monsters._hit(f, 1e9); check(f.dying >= 0, "倒れる"); var stones := 0; var gone := 0; var seen := 0; var low := 0.0
	while is_instance_valid(f) and f.dying < Peel.DOWN - .2: stones += piles().size(); gone += int(not f.is_visible_in_tree() or not f.sheet.is_visible_in_tree()); seen += 1; low = f.sheet.low; await frames(1)
	check(seen > 60 and low > .9, "伏せきるまで見た (%d コマ、%.2f)" % [seen, low]); eq(stones, 0, "割れ石は出ない"); eq(gone, 0, "体は途中で消えない"); g.monsters.clear()

func piles() -> Array: return earth.get_children().filter(func(n): return n is Fall and not n.is_queued_for_deletion())
func crumbles(k: String, far: float) -> void:
	title = k; var f := await foe(k, far); f.rise = 0; f.held = 1e9; f.slam = 1e9; await secs(2.2); g.monsters._hit(f, 1e9); await frames(2); Engine.time_scale = 1; await frames(1)
	var all := piles(); check(all.size() == 1, "割れ石は一組"); if all.is_empty(): return
	var n: Fall = all[0]; var above := func(i: int) -> float: return n._at[i].length() - earth.R - earth.ground(n._at[i].normalized())
	var top: float = range(n._at.size()).map(above).max(); check(top > f.big() * .5, "初めは体の高さにある %.1f" % top); await secs(.3); check(not is_instance_valid(f) or not f.visible, "体は割れ石に替わる")
	await secs(n._last); check(range(n._at.size()).all(func(i): return n._down[i] == 1 and absf(above.call(i)) < n._size[i] + 1), "どれも地面に積もる")
	await secs(1); check(is_instance_valid(n), "しばらく残る"); check(await until(func(): return not is_instance_valid(n), 8), "やがて消える")
