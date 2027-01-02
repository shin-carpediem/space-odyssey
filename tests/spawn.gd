extends "res://tests/play.gd"
# 野のモンスターに出会う回数: 同じ種・同じ道のり・同じ時間で、一日じゅう歩いて数える。攻めや土ぼこりは数に関わらないので止める
# 一つの種だけでは 2 割ほどぶれるので、TIMES 通りの種の平均で見る。前の版でも走る。HOURS=時間 (星ごと) で長く数えられる
const TIMES := 3
const SEC := .5                       # 一歩ぶんの秒
const BEFORE := {"金星": 164, "地球": 83, "火星": 161, "エウロパ": 109, "トリトン": 151}   # 出現を、半分、さらに半分にする前の回数 (同じ種と道のり、2 時間)。夜に早く出た頃の数なので、夜のない今は、4分の1より少し減る

func run() -> void:
	await boot(); await land(planet("地球"), Planet.latlon(20, 30)); title = "野で出会う回数"; var hours := float(OS.get_environment("HOURS")) if OS.get_environment("HOURS") else 2.0; var sum := [0, 0]; g.monsters.clear(); g.set_process(false); g.set_physics_process(false)
	for name: String in BEFORE:
		var p := planet(name)
		var all := range(TIMES).map(func(i: int) -> int: return walk(p, int(hours * 3600 / SEC), i)); var n := roundi(all.reduce(func(a: int, b: int) -> int: return a + b) / float(TIMES)); print("%s %d 回 %s (%d)" % [p.body.name, n, all, BEFORE[p.body.name]]); await process_frame
		sum[0] += BEFORE[p.body.name]; sum[1] += n; check(n > BEFORE[p.body.name] * .07 and n < BEFORE[p.body.name] * .37, "%s で出会うのは、はじめのおよそ5分の1 %d → %d 回" % [p.body.name, BEFORE[p.body.name], n])
	check(sum[1] > sum[0] * .15 and sum[1] < sum[0] * .27, "どの星も合わせて、はじめの5分の1ほど %d → %d 回" % sum)

func walk(p: Planet, steps: int, dice: int) -> int:
	seed(p.body.name.hash() + dice); var mo := g.monsters; mo.clear(); mo.planet = p; mo.wait = 18; var d := Vector3(.35, .3, .85).normalized(); var to := d.cross(Vector3.UP).normalized(); var count := 0; var known := {}; var was := p.get_children()
	for i in steps:
		var ax := d.cross(to).normalized(); d = d.rotated(ax, 7.0 * SEC / p.R).normalized(); to = ax.cross(d).normalized().rotated(d, sin(i * .003) * .004)   # ゆるく曲がりながら歩く
		if mo.ripe == "" and mo.wait < Monsters.AHEAD: mo.ripe = Haunts.pick(p, d)   # 数だけを見るので、描き方の支度は頼まない
		mo._need = []; mo.tick(p, d * (p.R + p.ground(d)), SEC)
		for f in mo.list:
			for k in ["slam", "bite"]: f.set(k, 1e9)
			f.held = 0; f.rise = 0
			if f.ward == "" and not known.has(f.get_instance_id()): known[f.get_instance_id()] = 1; count += 1
		if i % 40 == 0:
			var used := []
			for f in mo.list:
				if f is Lode: used.append_array(f._mouths); used.append_array(f._dust); used.append_array([f._ridge, f._mark])
				elif f is Loam: used.append_array([f._dust, f._plow])   # まだ動かしている割れ目と土煙は残す
			for n in p.get_children(): if n not in was and n not in p.ruins and not n is Monsters.Foe and n not in used: n.free()
	mo.clear(); return count
