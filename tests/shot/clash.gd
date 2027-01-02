extends RefCounted
# 主な技が敵に当たる瞬間。大きさの釣り合いを見る。 ARGS='KINDS=巨神,懸層岩&SPELLS=天断大刃,万剣降臨&FAR=130' tests/shot/run.sh clash 200   SPELLS=無し なら、立っている姿だけ。LOOK は見る高さ (背丈の割合)
const WHEN := {"天断大刃": .85, "光矢奔流": 1.1, "万剣降臨": 2.6, "次元断裂": 1.3, "岩塊崩落": 3.3, "暗黒太陽崩壊": 1.8, "千樹縛鎖": 3.0, "巨星隕墜": 7.6}   # 技の時計での秒
func run(t: ShotStage) -> void:
	await t.start(); var g := t.g; await t.secs(3); g.magic._break(t.earth, t.earth.things_near(t.here(), 300).filter(func(q): return q.kind != Fragile.BUILDING), false); await t.secs(3)
	for k in t.arg("KINDS", "巨神,懸層岩").split(","): for s in t.arg("SPELLS", "天断大刃,光矢奔流,万剣降臨,岩塊崩落,暗黒太陽崩壊").split(","):
		var f := await t.pose(k, float(t.arg("FAR", "130"))); f.hp = 1e6; f.phase = .6; await t.look(f.pos + f.pos.normalized() * f.big() * f.tall * float(t.arg("LOOK", ".42")))
		if WHEN.has(s):
			var sec := 0.0; g.magic.current = g.magic.spells.filter(func(q): return q.name == s)[0]; g.magic.cast()
			while sec < WHEN[s] / Fx.PACE: await t.process_frame; sec += g.get_process_delta_time()   # 技はコマ落ちしても実時間で進む
		await t.shot("%s_%s" % [k, s])
		if WHEN.has(s): await t.secs(6)
