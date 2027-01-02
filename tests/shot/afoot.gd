extends RefCounted
# 山の巨体を、本物の探し方で選んだ所に立たせ、人の目の高さから撮る。 ARGS='WHO=東京&SEED=1' tests/shot/run.sh afoot   COAST=1 なら、裾が岸の海に浸かる所だけ
func run(t: ShotStage) -> void:
	await t.start(); t.g.hud.visible = false; var p := t.earth; var mo := t.g.monsters; mo.clear(); mo.wait = 1e9; var who := t.arg("WHO", "東京").uri_decode(); var at := Whorl.spot(who); var up := at; var c := at; seed(int(t.arg("SEED", "1")))
	for i in 400:
		up = (at + at.cross(Vector3(.3, .7, .64)).normalized().rotated(at, randf() * TAU) * randf_range(330, 800) / p.R).normalized(); if p.height(up) < p.sea + 2 or p.in_city(up, 20): continue
		mo._look = 0
		while not mo._scout(p, up): pass
		if mo._site == Vector3.ZERO: continue
		c = (up + mo._site * mo._afar / p.R).normalized(); var out := c.cross(up).normalized() * Monsters.SKIRT / p.R
		if t.arg("COAST", "") == "" or Monsters._soaked(p, c, out, 24) > 7: break
	var to := c - up; await t.stand(up * p.R); await t.settled(p); var f := mo.spawn(p, Monsters.VAST, c * (p.R + p.ground(c)), -to.slide(c).normalized()); print("AFOOT %s 隔たり %.0f m、海に入る裾 %d/24" % [who, up.angle_to(c) * p.R, Monsters._soaked(p, c, c.cross(up).normalized() * Monsters.SKIRT / p.R, 24)])
	await t.secs(5); await t.look(f.pos + f.pos.normalized() * 250); await t.shot("盛り上がる"); await t.secs(8); await t.look(f.pos + f.pos.normalized() * 300); await t.shot("立つ")
	t.paused = true; var back := (up - to.normalized() * 260 / p.R).normalized(); var e := p.to_global(back * (p.R + p.ground(back) + 130)); t.g.cam.global_transform = Transform3D(Basis(), e).looking_at(p.to_global(f.pos + f.pos.normalized() * 60), p.global_basis * up); await t.frames(10); await t.shot("上から"); t.paused = false
