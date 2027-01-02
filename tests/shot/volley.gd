extends RefCounted
# 光の矢の大群を、山の巨体へ放つ。歩きの続き絵 (出始め、最中、当たり、跡) と、鳥の背から。 ARGS='SET=歩,鳥,地,敵' tests/shot/run.sh volley 240   FAR=600 KIND=山嶽 (SET=敵 なら、KIND=石番兵 FAR=30 で小さい相手) FLASH=0   SPELL と TIMES (放ってからの秒) で、ほかの技も撮れる
func run(t: ShotStage) -> void:
	await t.start(); var g := t.g; await t.secs(2); var base := t.here(); var face: Vector3 = g.walker.facing; if t.arg("FLASH") != "": Settings.flash = float(t.arg("FLASH"))
	g.heavens.weather = false; if t.arg("SKY") == "": t.process_frame.connect(func(): g.heavens.dread = 0; g.heavens.rain = 0)   # 晴れた昼。SKY=曇 なら、巨体の気配で曇る、遊んでいる時の空
	var kind := t.arg("KIND", "山嶽"); var far := float(t.arg("FAR", "870")); var name := t.arg("SPELL", "光矢奔流")
	g.magic._break(t.earth, t.earth.things_near(base, 260).filter(func(q): return q.kind != Fragile.BUILDING), false); await t.secs(3)
	for how: String in t.arg("SET", "歩,鳥").split(","):
		for n in t.get_nodes_in_group("spell"): n.free()
		g.monsters.clear(); await t.stand(base); g.walker.facing = face; await t.secs(.3)
		var f: Monsters.Foe = null
		if how != "地":
			var d := (base + face * (float(t.arg("FAR", "110")) if how == "敵" else far)).normalized(); f = g.monsters.spawn(t.earth, t.arg("KIND", "懸層岩") if how == "敵" else kind, d * (t.earth.R + t.earth.ground(d)), -face); f.rise = 0; f.slam = 1e9; f.held = 1e9; await t.secs(12.0 if kind == "山嶽" and how != "敵" else 2.2); f.hp = float(t.arg("HP", "1e6"))
		if f is Lode: f.held = 0; await t.until(func(): return f.state == f.OUT and f._s > f._len * float(t.arg("AT", ".5")), 40)   # 地中を行く蛇は、弧を描いて飛び出した時に放つ。AT は、頭が弧のどこまで進んだ時か (.15 出たばかり、.6 高い弧、1.5 潜りかけ)
		var aim: Vector3 = f.pos + f.pos.normalized() * f.big() * f.tall * (.34 if how != "敵" else .45) if f and not f is Lode else f.heart() if f else base + face * 130
		if how == "鳥":
			g.bird.ride(); g.mode = Game.Mode.FLY; var up := base.normalized(); g.bird.position = t.earth.position + base + up * 130; g.bird.stop(); g.bird.basis = Basis.looking_at((aim - base - up * 130).normalized(), up); await t.secs(1.2)
			if f is Lode: g.bird.basis = Basis.looking_at((f.heart() + t.earth.position - g.bird.position).normalized(), up); await t.frames(2)   # 待つ間に蛇が動くので、放つ直前に狙い直す
		else: await t.look(aim)
		g.magic.current = g.magic.spells.filter(func(q): return q.name == name)[0]; await t.shot(how + "_0"); g.magic.cast(); var mark := Vector3.INF; var sec := 0.0; var i := 1
		for at in t.arg("TIMES", ".6,1.5,2,2.7,3.6,6").split_floats(","):
			while sec < at: await t.process_frame; sec += g.get_process_delta_time()
			for n: Node3D in t.get_nodes_in_group("spell"): mark = n.position
			t.paused = true; await t.shot("%s_%d" % [how, i]); t.paused = false; i += 1
		if how == "鳥": g.mode = Game.Mode.WALK
		if how == "地": g.magic._break(t.earth, t.earth.things_near(base + face * 130, 90).filter(func(q): return q.kind != Fragile.BUILDING), false); await t.secs(5); var up := base.normalized(); var at := t.earth.position + mark; t.paused = true; g.cam.global_transform = Transform3D(Basis.looking_at((face - up * .8).normalized(), up), at + up * 36 - face * 45); await t.shot("地_跡"); t.paused = false
	print("OK volley 1 件中 0 件失敗")
